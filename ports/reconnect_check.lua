-- Native EdgeTX CRSF queues and timer. Only the peer, time and user input
-- are simulated. Drive the unmodified release with the same event sequence.
-- include peer
local expectedWrites=0
local enter,back,plus=EVT_VIRTUAL_ENTER,EVT_VIRTUAL_EXIT,EVT_VIRTUAL_NEXT
local send,read=crossfireTelemetryPush,crossfireTelemetryPop
local scenario,trace,lateUntil,observed="",{},0,false
local fault,kind,at=nil,nil,nil
local function check(ok,msg)
  if ok then return end
  local u=live.ui
  local where=u and (u.view.." "..(u.dialog and u.dialog.lines[1] or u.note or "")) or "release"
  error(scenario..": "..msg.." at "..now.." ("..where..") MSP "..table.concat(trace,","))
end
function observeReconnect(s)
  if s=="Reconnecting..." then observed=true end
end
function crossfireTelemetryPush(k,d)
  check(k==0x7A,"Unexpected SET or EEPROM write")
  local cmd=d[5]
  trace[#trace+1]=cmd
  if cmd==fault then
    at=at or #trace
    if kind=="late" then lateUntil=now+90 else drop=cmd end
    if kind~="persistent" then fault=nil end
  end
  local accepted=send(k,d)
  drop=nil
  return accepted
end
function crossfireTelemetryPop()
  if now>=lateUntil then return read() end
end
local function key(event,n,touch)
  for i=1,n or 1 do
    now=now+5
    check(tool.run(event or 0,touch)==0,"Unexpected exit")
  end
end
local function expect(v)
  if live.ui then check(live.ui.view==v,"Expected "..v) end
end
local function snap(name)
  capture("offline-reconnect-"..name)
end
local function inject(cmd,mode)
  fault,kind,at,observed=cmd,mode,nil,false
end
local function awaitFault()
  for i=1,40 do if at then return end key() end
  check(false,"Did not send "..tostring(fault))
end
local function count(cmd)
  local n=0
  for i=at+1,#trace do if trace[i]==cmd then n=n+1 end end
  return n
end
local function boot(name)
  scenario,trace,fault,lateUntil=name,{},nil,0
  db[150][7]=0
  nativeFM("LINK",true)
  tool.init() key() key(plus,2)
end
local function draft(name)
  boot(name)
  key(enter) key(nil,preloadSteps) expect("list")
  key(enter) key(plus) expect("edit")
  if live.ui then
    local u=live.ui
    check(u.edit~=u.fields[u.index].value,"Expected an uncommitted edit")
    return u.edit
  end
end
local function recovered()
  if live.ui then check(observed,"Reconnecting... was not rendered") end
  local pairs,uid=0,false
  for i=at+1,#trace do
    local cmd=trace[i]
    if cmd==160 then uid=true
    elseif cmd==150 and uid then pairs,uid=pairs+1,false
    elseif cmd==111 or cmd==112 or cmd==140 then break end
  end
  check(pairs>=2,"Expected fresh identity and arm checks before loading settings")
end

-- Cold open goes through MSP_STATUS_EX. The next page uses a single
-- MSP_MULTIPLE_MSP read. Never repeat that combined request on recovery.
for _,mode in ipairs({"late","lost"}) do
  boot("cold 150 "..mode)
  inject(150,mode)
  key(enter) awaitFault() key(nil,200)
  expect("list") recovered()
  snap("cold-"..mode)
  key(back) key(nil,4) expect("home")
  scenario="warm 230 "..mode
  inject(230,mode)
  key(enter) awaitFault() key(nil,120)
  expect("list") recovered()
  check(count(230)==0,"Repeated combined read")
  snap("warm-"..mode)
  key(back) key(nil,4) expect("home")
end

-- Attempt both wheel and touch edits during a missing idle poll. The
-- exact draft must come back. A later isolated loss gets a fresh budget.
local value=draft("edit 150 drop")
snap("draft")
for _,mode in ipairs({"lost","late"}) do
  scenario="edit 150 "..mode
  inject(150,mode)
  awaitFault()
  key(nil,16) expect("busy")
  if mode=="lost" then snap("retry") end
  key(plus) key(enter)
  if LCD_W~=320 then
    key(EVT_TOUCH_TAP,1,{x=math.floor(435*LCD_W/480),y=math.floor(138*LCD_H/320),tapCount=1})
  end
  key(nil,90) expect("edit") recovered()
  if live.ui then check(live.ui.edit==value,"Draft changed during recovery") end
end
snap("resumed")

-- Permanent loss must stop at a visible, non-actionable error. A healthy
-- peer appearing later cannot apply the old draft or start an endless loop.
scenario="persistent timeout"
inject(150,"persistent")
awaitFault() key(nil,180) expect("dialog")
if live.ui then
  local d=live.ui.dialog
  check(observed and d.alert and d.title=="FC check stopped" and not d.go,"Expected a terminal alert")
end
check(count(150)==1,"Expected one bounded retry after a missed poll")
snap("failed")
local stopped=#trace
fault=nil
key(nil,90) expect("dialog")
check(#trace==stopped,"Unexpected background retry")
key(back) expect("home")

-- Replace identity or active profile without any detectable radio gap.
-- Even on a cold sync the first valid UID must bind the recovery.
for _,case in ipairs({"cold UID","edit UID","edit profile"}) do
  local cold=case=="cold UID"
  if cold then boot(case) else draft(case) end
  inject(150,"lost")
  if cold then key(enter) end
  awaitFault()
  local profile=case=="edit profile"
  local data,index=profile and db[150] or db[160],profile and 11 or 1
  data[index]=data[index]+1
  key(nil,120) expect("dialog")
  if live.ui then
    local d=live.ui.dialog
    local why=profile and "Active profiles changed" or "Aircraft ID changed"
    check(d.alert and not d.go and d.lines[1]==why,"Expected "..why)
  end
  if case=="edit UID" then snap("changed") end
  data[index]=data[index]-1
  key(back) expect("home")
  if live.ui then check(not live.ui.edit and not live.ui.fields,"Retained old aircraft data") end
end

draft("cancel reconnect")
inject(150,"lost") awaitFault()
key(nil,16) expect("busy") key(back) expect("home")
key(nil,90) expect("home")
if live.ui then check(not live.ui.edit and not live.ui.fields,"Cancelled check reopened stale edits") end

-- An unsafe sample can arrive after the 750 ms deadline, while the
-- previous response is draining. Keep the unsafe flag on this one frame
-- only. Subsequent disarmed replies must not reopen an interrupted edit.
for _,case in ipairs({"cold","warm","idle","retry"}) do
  if case=="cold" or case=="warm" then
    boot(case.." late unsafe")
    if case=="warm" then
      key(enter) key(nil,preloadSteps) expect("list")
      key(back) key(nil,4) expect("home")
    end
  else
    draft(case.." late unsafe")
    if case=="retry" then
      inject(150,"lost") awaitFault() key(nil,16) expect("busy")
    end
  end
  inject(case=="warm" and 230 or 150,"late")
  db[150][7]=(case=="warm" or case=="retry") and 16 or 1
  if case=="warm" or case=="cold" then key(enter) end
  awaitFault()
  db[150][7]=0
  key(nil,38) expect("flight")
  key(plus) key(enter) expect("flight")
  snap("unsafe-"..case)
end

-- ARM or FAILSAFE asserted on the second fresh sample still wins.
for _,item in ipairs({{1,"armed"},{16,"failsafe"}}) do
  draft(item[2])
  inject(150,"lost") awaitFault()
  for i=1,100 do if count(150)==1 then break end key() end
  check(count(150)==1,"Missing first recovery check")
  db[150][7]=item[1]
  for i=1,80 do if count(150)==2 then break end key() end
  check(count(150)==2,"Missing second recovery check")
  key(nil,2) expect("flight")
  key(plus) key(enter) expect("flight")
  snap(item[2])
end
check(#writes==0,"Recovery wrote settings")

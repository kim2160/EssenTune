-- One outstanding reply on the RF link. Radio and FC stay powered.
-- include peer
local expectedWrites=0
local enter,back,plus,minus=EVT_VIRTUAL_ENTER,EVT_VIRTUAL_EXIT,EVT_VIRTUAL_NEXT,EVT_VIRTUAL_PREV
local function key(e,n)
  for i=1,n or 1 do
    now=now+5
    assert(tool.run(e or 0)==0)
  end
end
local function expect(name)
  if not live.ui then return end
  local u=live.ui
  assert(u.view==name,"Expected "..name..", got "..u.view.." "..(u.dialog and u.dialog.lines[1] or ""))
end
local send,read=crossfireTelemetryPush,crossfireTelemetryPop
local due,delay,counts=0,0,{}
local armOn
function crossfireTelemetryPush(kind,data)
  assert(not frames[1],"New request before previous reply drained")
  local cmd=data[5]
  if cmd==230 then cmd=150 end -- one state sample inside the combined read
  counts[cmd]=(counts[cmd] or 0)+1
  if cmd==150 and counts[cmd]==armOn then db[150][7]=1 end
  due=now+delay
  return send(kind,data)
end
function crossfireTelemetryPop()
  if now>=due then return read() end
end
local function pending(cmd)
  for i=1,120 do
    if frames[1] and frames[1][5]==cmd then return end
    key()
  end
  error("Missing request "..cmd)
end
local function rates()
  nativeFM("LINK",true)
  tool.init() key() key(plus,2) key(enter)
  pending(111) key() expect("list")
end
rates()
delay=20
for i=1,80 do
  pending(150) key(back) expect("home")
  key(i%2==1 and plus or minus) key(enter)
  pending(i%2==1 and 140 or 111)
  key(nil,4) expect("list")
end
assert(counts[1]==1 and #writes==0)
capture("offline-repeat")
print("PASS 80 rapid exits with MSP 150 still in flight")

-- Lose one idle poll in the editor. Lock all input until two fresh
-- UID + status pairs have returned. A draft must not auto-apply.
delay=0
key(enter) key(plus) expect("edit")
local draft=live.ui and live.ui.edit
if live.ui then assert(draft~=live.ui.fields[live.ui.index].value) end
local ids=counts[160]
drop=150
local checks=counts[150]
for i=1,15 do key() if counts[150]~=checks then break end end
assert(counts[150]==checks+1)
drop=nil
key(nil,17) expect("busy")
capture("offline-recheck")
key(enter) key(plus) expect("busy")
key(nil,40) expect("edit")
assert(counts[160]==ids+2 and #writes==0)
if live.ui then assert(live.ui.edit==draft) end
key(back) key(back) expect("home")

-- A status response on the Profiles page is itself an ARM observation.
-- A warm entry now reuses the just validated profile from STATUS_EX.
armOn=counts[150]+1
key(minus) key(enter) key(nil,24) expect("flight")
assert(#writes==0 and counts[150]==armOn)
armOn=nil
db[150][7]=0
rates()
now=now+150
key(enter) expect("busy")
db[150][7]=1
key(nil,15) expect("flight")
assert(#writes==0)
print("PASS idle loss, locked revalidation, draft retained, ARM during Profiles and recheck")

-- The radio's outgoing CRSF buffer is busy for 350 ms. The FC replies
-- 450 ms after the request actually leaves, within the 750 ms window.
db[150][7]=0
rates()
local blocked=0
_G.crossfireTelemetryPush=function(kind,data)
  if data and data[5]==150 and blocked<7 then blocked=blocked+1 return false end
  return push(kind,data)
end
delay=45
ids=counts[160]
pending(150)
key(nil,9) expect("list")
assert(blocked==7 and counts[160]==ids and #writes==0)
_G.crossfireTelemetryPush=push
print("PASS TX queue wait excluded from STATUS_EX response deadline")

-- A longer TX stall must still freeze input at the overall idle limit.
-- A poll stuck in the TX queue cannot extend an old disarm observation.
delay=0
rates()
ids=counts[160]
_G.crossfireTelemetryPush=function(kind,data)
  if data and data[5]==150 then return false end
  return push(kind,data)
end
key(nil,27) expect("busy")
if live.ui then assert(live.ui.note=="Reconnecting...") end
_G.crossfireTelemetryPush=push
key(enter) key(nil,35) expect("list")
assert(counts[160]==ids+2 and #writes==0)

-- A Save confirmed while a lost poll is in flight must never be resumed.
delay=0
key(enter) key(plus) key(enter) key(minus) key(enter) expect("dialog")
drop=150
checks=counts[150]
for i=1,15 do key() if counts[150]~=checks then break end end
drop=nil
key(plus) key(enter) expect("busy")
key(nil,65) expect("dialog")
if live.ui then assert(live.ui.dialog.alert and not live.ui.dialog.go) end
assert(#writes==0)
print("PASS no automatic write after lost status during Save")

-- Open an unsupported feature before the automatic sync would start.
-- Its rejection must not throw away a successful sync of the other pages.
tool.init() key() key(EVT_VIRTUAL_NEXT_PAGE) key(enter)
pending(135)
frames[1][3]=frames[1][3]+128
key() expect("dialog")
if live.ui then assert(live.ui.dialog.title=="Feature unavailable") end
key(back) key(back) expect("home")
local discoveries=counts[1]
key(plus,2) key(enter) key(nil,6) expect("list")
assert(counts[1]==discoveries and #writes==0)
-- A cancel during a live page refresh also keeps the connection.
key(back) key(plus) key(enter) pending(140)
delay=20
due=now+delay
key(back) expect("home")
key(enter) key(nil,20) expect("list")
assert(counts[1]==discoveries and #writes==0)
delay=0
key(back)
print("PASS unsupported first menu and refresh cancel keep sync")

-- The profile page uses STATUS_EX itself. Catch a single armed sample
-- during the preflight even when the next sample would be disarmed.
local function profileDraft()
  rates() key(back) key(minus) key(enter)
  pending(230) key() expect("list")
  key(enter) key(plus) key(enter) key(minus) key(enter) expect("dialog")
end
profileDraft()
armOn=counts[150]+2
key(plus) key(enter)
for i=1,40 do key() if counts[150]==armOn then break end end
db[150][7]=0 armOn=nil
key(nil,45) expect("flight") assert(#writes==0)
profileDraft()
armOn=counts[150]+7
key(plus) key(enter) key(nil,80)
expect("flight")
assert(counts[150]==armOn and #writes==2 and writes[1]==210 and writes[2]==250)
expectedWrites=2
print("PASS ARM in profile preflight and readback prevents success")

-- Delays are in hundredths of a second. The live tool still uses EdgeTX's
-- native TX and RX queues. Only the peer and the SD stall are simulated.
-- include peer
local enter,plus,minus=EVT_VIRTUAL_ENTER,EVT_VIRTUAL_NEXT,EVT_VIRTUAL_PREV
local send,receive,source,sd=crossfireTelemetryPush,crossfireTelemetryPop,getSourceValue,io
local scenario,due,stale,stall,expectedWrites,fragments="",0,0,false,0,0
local backed,block,verified
local function note()
  local u=live.ui
  return scenario.." @ "..now.." writes "..table.concat(writes,",").." "..
    (u and (u.view.." "..(u.dialog and (u.dialog.title.." "..tostring(u.dialog.lines[1])) or "")) or "release")
end
function getSourceValue(id)
  local value,ok,fresh=source(id)
  if type(value)=="string" and now<stale then return value,ok,false end
  return value,ok,fresh
end
function crossfireTelemetryPush(kind,data)
  if kind==0x28 then return true end -- unrelated traffic filling the TX slot
  local count=#writes
  local ok=send(kind,data)
  if kind==0x7A then
    if backed and scenario=="queue-full" and tx[2]==150 then block=now+230 end
    if tx[2]==111 and fragments>0 then verified=true end
  end
  if kind==0x7C then
    fragments=fragments+1
    if scenario=="mid-frame" and fragments==1 then now=now+85 end
  end
  if #writes>count then
    local cmd=writes[#writes]
    if scenario=="late-set" and cmd==204 or scenario=="late-eeprom" and cmd==250 then
      due=now+95
    elseif cmd==250 and scenario=="brief-gap" then stale=now+95
    elseif cmd==250 and scenario=="expired" then stale=now+200
    elseif cmd==204 and scenario=="armed" then db[150][7]=1
    elseif cmd==204 and scenario=="failsafe" then db[150][7]=16
    end
  end
  return ok
end
function crossfireTelemetryPop()
  if now>=due then return receive() end
end
io={read=sd.read,close=sd.close,open=sd.open,write=function(...)
  if stall then
    stall,backed=false,true
    now=now+85
    if scenario=="sd-arm" then db[150][7]=1 end
    if scenario=="sd-uid" then db[160][1]=99 end
  end
  return sd.write(...)
end}
local function step(event,n,touch)
  for i=1,n or 1 do
    now=now+5
    if now<block then assert(push(0x28,{0,0xEA})) end
    assert(tool.run(event or 0,touch)==0,note())
  end
end
local function tap(x)
  step(EVT_TOUCH_TAP,1,{x=math.floor(x*LCD_W/480+.5),y=math.floor(285*LCD_H/320+.5),tapCount=1})
end
local function expect(view,title)
  local u=live.ui
  if u then assert(u.view==view and (not title or u.dialog.title==title),note()) end
end
local function test(name,amount)
  scenario,due,stale,stall,drop,fragments=name,0,0,false,nil,0
  backed,block,verified=false,0,false
  db[150][7],db[160][1],db[111][1]=0,1,7
  nativeFM(withFM and "AIR*" or "LINK",not withFM)
  local base=#writes
  tool.init() step(nil,preloadSteps) expect("home")
  step(plus,2) step(enter) step(nil,6) expect("list")
  step(enter) step(plus) step(enter)
  if name=="touch" then
    tap(430) tap(431) expect("dialog","Save Rates?")
    step(nil,6)
    tap(300) tap(301) expect("busy")
  else
    step(minus) step(enter) expect("dialog","Save Rates?")
    stall=name=="sd-arm" or name=="sd-uid" or name=="queue-full"
    if name=="lost-ack" then drop=250 end
    if name=="lost-set" then drop=204 end
    step(plus) step(enter)
  end
  step(nil,145)
  assert(not stall and #writes==base+amount,note())
  if amount>=1 then assert(writes[base+1]==204 and db[111][1]==8,note()) end
  if amount==2 then assert(writes[base+2]==250,note()) end
  if name=="lost-ack" or name=="lost-set" or name=="mid-frame" then
    expect("dialog","Check the aircraft")
    if name=="mid-frame" then assert(fragments==1,note()) end
  elseif name=="expired" or name=="armed" or name=="failsafe" or name=="sd-arm" then
    if live.ui then assert(live.ui.view=="flight" or live.ui.dialog and live.ui.dialog.alert,note()) end
  elseif name=="queue-full" then
    expect("dialog")
    assert(block>0 and fragments==0,note())
    if live.ui then assert(live.ui.dialog.alert and not live.fc.lock,note()) end
  elseif name=="sd-uid" then
    expect("dialog")
    if live.ui then assert(live.ui.dialog.lines[1]=="Aircraft ID changed",note()) end
  else
    expect("dialog","Saved and checked")
    assert(verified,note())
  end
  if live.fc and (name=="lost-ack" or name=="lost-set" or name=="mid-frame"
      or name=="expired" or name=="armed" or name=="failsafe") then
    assert(live.fc.lock,note())
  end
  expectedWrites=expectedWrites+amount
  capture("offline-save-"..name)
end
test("late-set",2)
test("late-eeprom",2)
if withFM then test("brief-gap",2) test("expired",2)
else test("mid-frame",0) end
test("sd-uid",0)
test("sd-arm",0)
test("queue-full",0)
test("armed",1)
test("failsafe",1)
test("lost-set",1)
test("lost-ack",2)
if LCD_W~=320 then test("touch",2) end

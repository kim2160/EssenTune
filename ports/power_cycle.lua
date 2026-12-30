-- Keep one running tool and SD card for the full sequence. Drop both the
-- radio link and in-flight peer data to model a receiver/FC power cut.
-- include peer
local expectedWrites=1
local u,fc=live.ui,live.fc
local enter,back=EVT_VIRTUAL_ENTER,EVT_VIRTUAL_EXIT
local plus,minus=EVT_VIRTUAL_NEXT,EVT_VIRTUAL_PREV
local send=crossfireTelemetryPush
local reads,cut,stage={},false,"boot"
local function expect(name)
  if u then
    assert(u.view==name,stage.." expected "..name..", got "..u.view.." "..(u.dialog and u.dialog.title or ""))
  end
end
function crossfireTelemetryPush(kind,data)
  assert(not cut,stage.." sent while offline")
  if data[3]>=0x30 then
    local cmd=data[5]
    if kind==0x7C then
      assert(stage=="interrupted" and cmd==204 and #writes==0,"Unexpected SET or EEPROM during "..stage)
    else reads[cmd]=(reads[cmd] or 0)+1 end
  end
  return send(kind,data)
end
local function step(event,n)
  for i=1,n or 1 do
    now=now+5
    assert(tool.run(event or 0)==0,"Unexpected exit "..stage)
  end
end
local function powerOff(n,event,locked)
  local before=requests
  cut,frames,tx=true,{},nil
  nativeFM("")
  step(event)
  expect(locked and "flight" or "home")
  step(nil,n-1)
  expect(locked and "flight" or "home")
  assert(requests==before)
  if u then
    assert(not fc.uid and not fc.cache and not fc.slot and not fc.version and not fc.ready)
    assert(not fc.next and not fc.pending and not fc.direct and not fc.readOnly and not fc.recovering)
    assert(not u.edit and not u.fields and not u.slots and not u.dialog and not u.more)
    assert(u.craftName=="CRAFT_NAME" and not live.bus.busy())
  end
end
local function powerOn()
  cut,reads=false,{}
  if withFM then nativeFM("AIR*") else nativeFM("LINK",true) end
end
local function connect(name)
  db[10]={string.byte(name,1,#name)}
  powerOn()
  step(nil,preloadSteps)
  expect("home")
  assert(reads[1]==1 and reads[119]==1 and reads[160] and reads[150] and reads[111]==1)
  if u then assert(u.craftName==name and fc.ready and fc.cache.verified) end
end
local function rates()
  step(plus,2) step(enter) step(nil,6) expect("list")
  if u then
    assert(u.pageId==2 and u.fields[2].value==db[111][1] and u.fields[2].start==db[111][1])
  end
end
local function confirm()
  step(enter) step(plus) step(enter) step(minus) step(enter) expect("dialog")
  if u then assert(u.dialog.title=="Save Rates?") end
  step(plus)
end
-- This is the only initialization. No reboot of the transmitter between tests.
nativeFM("") tool.init() step()
connect("Delta 1")
stage="radio left on"
for i=1,12 do
  powerOff(i%3==0 and 1 or 45)
  db[160][1]=i+3
  db[111][1]=db[111][1]+1
  connect("Quad "..i)
  rates() step(back) expect("home")
  assert(#writes==0,"Unexpected write after reconnect")
end
powerOff(5)
db[160][1]=1
connect("Delta 1")
stage="quick swap in edit"
rates() step(enter) step(plus) expect("edit")
powerOff(1)
capture("offline-power-quick")
db[111][1]=db[111][1]+5
connect("Delta 1")
rates() -- same UID, new values, no resumption of the old edit
stage="other aircraft on confirmation"
confirm() powerOff(95,enter)
db[160][1]=2
db[111][1]=db[111][1]+4
connect("Delta 2")
capture("offline-power-second")
rates()
stage="confirmed save preflight"
confirm() step(enter) expect("busy")
powerOff(4) connect("Delta 2")
assert(#writes==0)
stage="during initial sync"
powerOff(5) powerOn()
step(nil,14) expect("busy")
powerOff(4) connect("Delta 2")
stage="during reconnect"
drop=withFM and 230 or 150
if withFM then
  step(plus,2) step(enter) step(nil,41)
else
  rates() step(enter) step(plus) step(nil,27)
end
expect("busy")
if u then assert(fc.recovering and u.note=="Reconnecting...",u.note) end
capture("offline-power-rechecking")
powerOff(75) drop=nil
connect("Delta 2")
stage="after repeated timeout"
drop=150
if withFM then
  powerOff(3) powerOn()
else
  rates()
end
step(nil,170) expect("dialog")
if u then assert(u.dialog.alert and not u.dialog.go) end
powerOff(2) drop=nil
connect("Delta 2")
assert(#writes==0)
stage="interrupted"
rates() confirm() step(enter)
for i=1,120 do if #writes>0 then break end step() end
assert(#writes==1 and writes[1]==204)
powerOff(95,nil,true)
powerOn() step(nil,preloadSteps)
assert(#writes==1 and not next(reads),"Automatic traffic after an interrupted SET")
if withFM then expect("dialog") else expect("flight") end
if u then
  assert(fc.lock and not fc.ready)
  if withFM then assert(u.dialog.title=="Interrupted write") end
end
capture("offline-power-locked")
print("PASS power cycles, same/different UID, preflight, recheck, alert, interrupted SET")

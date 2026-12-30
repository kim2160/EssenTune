-- Reproduce a long read followed by a perfectly valid, slower STATUS_EX.
-- include peer
local expectedWrites=2
local enter,back,plus=EVT_VIRTUAL_ENTER,EVT_VIRTUAL_EXIT,EVT_VIRTUAL_NEXT
local delays={[140]=110,[84]=110,[94]=110,[150]=30}
local delayed,untilTime,reads,checks=nil,0,{},0
local popFrame=crossfireTelemetryPop
function crossfireTelemetryPop()
  local frame=frames[1]
  if frame and frame~=delayed then
    delayed=frame
    local id=frame[3]>=0x30 and frame[5]
    if id then
      if id==150 or id==230 then checks=checks+1 end
      reads[id]=(reads[id] or 0)+1
    end
    untilTime=now+(delays[id==230 and 150 or id] or 0)
  end
  if now>=untilTime then return popFrame() end
end
local function key(event,n)
  for i=1,n or 1 do
    now=now+5
    assert(tool.run(event or 0)==0)
  end
end
local function expect(name)
  if not live.ui then return end
  local u=live.ui
  assert(u.view==name,"Expected "..name..", got "..u.view.." "..
    (u.dialog and u.dialog.title.." / "..u.dialog.lines[1] or ""))
end
local function open(slot)
  nativeFM("LINK",true)
  tool.init() key()
  key(plus,slot-1) key(enter)
end
for _,case in ipairs({{4,140,"tuning"},{6,84,"osd"},{7,94,"pids"}}) do
  reads,checks={},0
  open(case[1])
  key(nil,320)
  expect("list")
  assert(reads[case[2]]==1 and checks>=4 and #writes==0)
  capture("offline-slow-"..case[3])
  key(enter) expect("edit") key(back) expect("list") key(back) expect("home")
end
-- Even a read longer than the old idle expiry must finish with a new
-- disarm check. Never show edits if the aircraft arms during that read.
delays[84]=165
open(6) key(nil,320) expect("list") key(back)
open(6)
for i=1,320 do key() if delayed and delayed[5]==84 then break end end
assert(delayed and delayed[5]==84)
db[150][7]=1
key(nil,54) expect("flight")
db[150][7]=0
-- The duration of a page read is independent of the arm reply deadline.
-- A genuinely late STATUS_EX during editing still has to lock the action.
delays[84]=110
open(4) key(nil,320) expect("list")
delays[150]=90
key(nil,70) expect("dialog")
assert(#frames==0)
if live.ui then
  assert(live.ui.dialog.alert and not live.ui.dialog.go)
  assert(string.find(live.ui.dialog.lines[2],"MSP 150"))
end
capture("offline-poll-failed")
assert(#writes==0)
print("PASS slow Tuning, OSD, PIDs and arming during OSD read")

-- An initial sync must fetch every page. A subsequent entry on the same
-- receiver must check identity, arm state and fresh values, not use the
-- previous preview as the edit baseline. No ENTER during preview may edit.
delays,reads={},{}
open(3)
key(nil,30) expect("busy") capture("offline-loading")
key(nil,100) expect("list")
for _,cmd in ipairs({1,2,3,10,119,112,94,111,140,92,84,88}) do
  assert(reads[cmd]==1,"Initial MSP count for "..cmd)
end
assert(reads[137]==5)
key(back) expect("home")
local original=db[140][2]
db[140][2]=original+5
reads,delays={}, {[140]=110}
key(plus) key(enter)
for i=1,90 do key() if reads[140] then break end end
assert(reads[140]==1 and not reads[1] and not reads[10] and reads[230]==1 and not reads[160] and not reads[150])
expect("busy")
if live.ui then
  assert(live.ui.preview and live.ui.fields[2].value==original)
end
capture("offline-preview")
key(enter) expect("busy")
key(nil,45) expect("list")
if live.ui then
  local f=live.ui.fields[2]
  assert(not live.ui.preview and f.value==original+5 and f.start==f.value)
end
key(back) expect("home")
db[140][2]=original
-- Radio stays on. Disconnect, change UID and attach a second aircraft.
nativeFM("") key(nil,50) expect("home")
local oldUID=db[160][1]
db[160][1]=oldUID+1
reads,delays={},{}
nativeFM("LINK",true) key(nil,preloadSteps) expect("home")
assert(reads[1]==1 and reads[119]==1 and reads[137]==5 and #writes==0)
reads={}
key(plus,3) key(enter) key(nil,6) expect("list")
assert(not reads[1] and reads[140]==1 and reads[230]==1 and not reads[160] and not reads[150])
key(back)
-- Swapping a receiver without a detectable gap must not expose a preview.
db[160][1]=oldUID
reads={}
key(enter) key(nil,50) expect("dialog")
assert(reads[230]==1 and not reads[140] and #writes==0)
if live.ui then assert(not live.ui.preview and live.ui.dialog.lines[1]=="Aircraft ID changed") end
print("PASS prefetch, locked preview, fresh Orig and aircraft change")

-- A single lost frame must discard the cache, even if NO FM returns
-- immediately. An unavailable optional page must not block Rates.
drop=84
open(3) key(nil,200) expect("list")
drop=nil
nativeFM("") key() expect("home")
nativeFM("LINK",true) key() expect("home")
reads={}
key(plus,2) key(enter) key(nil,120) expect("list")
assert(reads[1]==1 and reads[84]==1 and reads[137]==5 and #writes==0)
key(back)
print("PASS optional preload failure and immediate reconnect")

-- Exercise a reordered, custom VTX table over actual EdgeTX CRSF queues.
delays={[150]=15,[137]=25}
bands[1],bands[5]=bands[5],bands[1]
bands[1][1],bands[5][1]=1,5
for k=1,8 do bands[3][k+2]=string.byte("PILOT   ",k) end
bands[3][11]=string.byte("X")
local prev=EVT_VIRTUAL_PREV
local function changeBand()
  open(5) key(nil,200) expect("list")
  if live.ui then
    local f=live.ui.fields[1]
    assert(f.choices[5]=="Boscam A" and f.choices[1]=="Raceband" and f.choices[3]=="PILOT")
    assert(table.concat(f.codes)=="RBXFA")
  end
  key(enter) key(prev,2) key(enter) expect("list")
  capture("offline-vtx-custom")
  key(prev) key(enter) expect("dialog")
  if live.ui then
    local msg=live.ui.dialog.lines
    local row=msg[#msg]
    assert(row[1]=="Band" and row[2]=="Boscam A" and row[3]=="PILOT")
  end
end
changeBand()
bands[3][14]=bands[3][14]+1
key(plus) key(enter) key(nil,90) expect("dialog")
if live.ui then assert(live.ui.dialog.lines[1]=="VTX table changed. Reload.") end
assert(#writes==0)
bands[3][14]=bands[3][14]-1
-- Optional table support can fail. Show neutral identifiers, never assume
-- that band 5 is Raceband. Still require valid arm status after a timeout.
drop=137
open(5) key(nil,200) expect("list")
if live.ui then assert(live.ui.fields[1].choices[5]=="Band 5") end
key(back) drop=nil
assert(#writes==0)
changeBand()
key(plus) key(enter) key(nil,155) expect("dialog")
assert(#writes==2 and writes[1]==89 and writes[2]==250)
assert(db[88][2]==3 and db[88][3]==1 and db[88][4]==1 and db[88][5]==0)
if live.ui then assert(live.ui.dialog.title=="Saved and checked") end
print("PASS custom VTX labels, Orig, missing table, changed table and numeric SET")

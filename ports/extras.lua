-- Run on a private virtual SD, with and without read-only test exports.
-- include peer
local expectedWrites=10
db[119][6]=46 -- MSP_BOXIDS advertises GPS Rescue on this synthetic FC
local enter,back=EVT_VIRTUAL_ENTER,EVT_VIRTUAL_EXIT
local plus,minus=EVT_VIRTUAL_NEXT,EVT_VIRTUAL_PREV
local ui=live.ui
local function step(event,n,touch)
  for i=1,n or 1 do
    now=now+5
    assert(tool.run(event or 0,touch)==0,"Unexpected exit on second home page")
  end
end
local function expect(view,id)
  if not ui then return end
  assert(ui.view==view,"Expected "..view..", got "..ui.view.." "..(ui.dialog and ui.dialog.title or ""))
  if id then
    local selected=view=="home" and ui.more or ui.pageId
    assert(selected==id,"Expected menu "..id..", got "..tostring(selected))
  end
end
local function open(id)
  expect("home",id)
  step(enter) step(nil,30) expect("list",id)
end
local function review(steps)
  step(enter) expect("edit")
  step(plus,steps) step(enter) expect("list")
  step(minus) step(enter) expect("dialog")
end
local send=crossfireTelemetryPush
local reads,readback={},{}
function crossfireTelemetryPush(kind,data)
  if kind==0x7A then
    local cmd=data[5]
    reads[cmd]=(reads[cmd] or 0)+1
    if writes[#writes]==250 then readback[cmd]=#writes end
  end
  return send(kind,data)
end

-- Read command, SET command, capture label, first field and expected byte changes.
local cases={
  {135,225,"rescue",0,{[22]=1}},
  {136,226,"gps-pids",20,{[1]=21}},
  {32,33,"battery",334,{[1]=34,[8]=79}},
  {75,76,"failsafe",1,{[8]=2}},
  {44,45,"receiver",1050,{[6]=27}},
}
nativeFM("AIR*")
tool.init() step(nil,preloadSteps) expect("home")
assert(requests==preloadReads and #writes==0)
step(EVT_VIRTUAL_NEXT_PAGE) expect("home",11)
capture("offline-more")
for _,c in ipairs(cases) do assert(not reads[c[1]],"On-demand page was prefetched") end

for n,c in ipairs(cases) do
  local id,cmd=n+10,c[1]
  if n>1 then step(plus) end
  local original={table.unpack(db[cmd])}
  -- Each confirmed write reads the other groups for its SD snapshot.
  -- Opening and reopening a page must still make two independent live GETs.
  local before=reads[cmd] or 0
  open(id)
  capture("offline-"..c[3])
  assert(reads[cmd]==before+1)
  step(back) expect("home",id)
  open(id)
  assert(reads[cmd]==before+2)
  if ui then
    assert(ui.index==1 and ui.fields[1].value==c[4] and ui.fields[1].start==c[4])
  end
  review(1)
  assert(#writes==2*(n-1))
  if ui then assert(ui.dialog.go and ui.dialog.option==1) end
  local ids,rescue=reads[119],reads[135]
  step(plus) step(enter) step(nil,115) expect("dialog")
  if id==14 then
    -- The backup read must not replace the independent GPS Rescue preflight.
    assert(reads[119]==ids+1 and reads[135]==rescue+2,"GPS Rescue capability not rechecked")
  end
  assert(#writes==2*n and writes[2*n-1]==c[2] and writes[2*n]==250)
  assert(reads[cmd]==before+4 and readback[cmd]==2*n,"Missing live comparison or readback")
  assert(#db[cmd]==#original)
  for k,v in ipairs(original) do
    assert(db[cmd][k]==(c[5][k] or v),"Unexpected byte "..k.." in MSP "..cmd)
  end
  if ui then
    assert(ui.dialog.title=="Saved and checked")
    if id>=13 then assert(string.find(ui.dialog.lines[3],"Power cycle")) end
  end
  step(enter) expect("home",id)
end
print("PASS second page, five SET + EEPROM pairs, protected bytes and readback")

-- A valid rescue table at startup cannot authorize a later failsafe change.
-- Change the FC capability only after the user has reviewed the draft.
step(minus) expect("home",14)
db[75][8]=1
for _,missingMode in ipairs({true,false}) do
  open(14) review(1)
  if ui then assert(ui.dialog.go and ui.dialog.option==1) end
  local ids,rescue=reads[119],reads[135]
  local tail=db[135][26]
  if missingMode then db[119][6]=nil else db[135][26]=nil end
  step(plus) step(enter) step(nil,80) expect("dialog")
  db[119][6],db[135][26]=46,tail
  if ui then assert(ui.dialog.alert and not ui.dialog.go) end
  assert(reads[119]==ids+1 and reads[135]==rescue+(missingMode and 1 or 2))
  assert(#writes==expectedWrites and db[75][8]==1,"Invalid rescue selection was applied")
  step(enter) expect("home",14)
end
print("PASS missing GPS Rescue mode and truncated GPS Rescue reply block failsafe SET")

-- Invalid battery threshold, malformed GPS PID, and read-only Rescue flags.
step(minus) open(13)
review(15) -- minimum 3.35 -> 3.50 V, equal to warning
if ui then assert(ui.dialog.alert and not ui.dialog.go) end
step(enter) expect("list")
step(back) step(plus) step(enter) expect("home",13)
step(minus)
db[136][2]=1
step(enter) step(nil,30) expect("dialog")
if ui then assert(ui.dialog.alert and not ui.dialog.go) end
db[136][2]=0
step(enter) expect("home",12)
if live.pages then
  local rescue=live.pages[11]
  for _,i in ipairs({13,14}) do
    local fields=assert(rescue.decode(db[135]))
    assert(fields[i].locked)
    fields[i].value=1
    assert(not rescue.encode(db[135],fields))
  end
  local fields=rescue.decode(db[135])
  fields[10].value=fields[11].value
  assert(not rescue.encode(db[135],fields))
  local fs,rx=live.pages[14],live.pages[15]
  fields=fs.decode(db[75])
  fields[3].value=0
  assert(not fs.encode(db[75],fields))
  fields=rx.decode(db[44])
  fields[1].value=fields[2].value
  assert(not rx.encode(db[44],fields))
  fields=rx.decode(db[44])
  fields[5].value=0
  local bytes=assert(rx.encode(db[44],fields))
  assert(#bytes==32 and bytes[32]==0 and bytes[25]==db[44][25])
  for k=1,31 do assert(bytes[k]==db[44][k]) end
end

-- Arming on the confirmation tick abandons the edit. No write on reconnect.
step(minus) open(11)
review(1) step(plus)
local count=requests
nativeFM("AIR") step(enter,3) expect("flight")
assert(requests==count and #writes==expectedWrites)
nativeFM("AIR*") step(nil,preloadSteps) expect("home")
assert(requests==count+preloadReads and #writes==expectedWrites)
if LCD_W~=320 then
  local function xy(x,y)
    return math.floor(x*LCD_W/480+.5),math.floor(y*LCD_H/320+.5)
  end
  local x,y=xy(60,150)
  local sx,sy=xy(420,150)
  step(EVT_TOUCH_SLIDE,1,{x=x,y=y,startX=sx,startY=sy,slideX=x-sx,slideY=0,swipeLeft=true})
  expect("home",11)
  local before=reads[135]
  x,y=xy(122,109)
  step(EVT_TOUCH_TAP,1,{x=x,y=y,tapCount=1}) step(nil,30) expect("list",11)
  assert(reads[135]==before+1)
  x,y=xy(45,25)
  step(EVT_TOUCH_TAP,1,{x=x,y=y,tapCount=1}) expect("home",11)
end
print("PASS validation, ARM guard and second-page touch navigation where supported")

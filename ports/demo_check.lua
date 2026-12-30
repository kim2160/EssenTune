-- Drive the installed tool through EdgeTX events. No MSP peer is attached.
-- Inspect the screen state but never call a demo handler or mutate the tool.
local live=tool
local ui=assert(live.ui)
local enter,back,long=EVT_VIRTUAL_ENTER,EVT_VIRTUAL_EXIT,EVT_VIRTUAL_ENTER_LONG
local plus,minus,page=EVT_VIRTUAL_NEXT,EVT_VIRTUAL_PREV,EVT_VIRTUAL_NEXT_PAGE
local ids={0,7,2,3,6,5,1,4,9,10,11,12,13,14,15}
local now=0
function getTime() return now end
nativeCRSF("init")
nativeFM("")
local txReady=crossfireTelemetryPush
local function step(event,n,touch)
  for i=1,n or 1 do
    now=now+5
    assert(live.run(event or 0,touch)==0,"Unexpected tool exit in "..ui.view)
    assert(txReady()==true,"Demo sent traffic to the physical CRSF queue")
  end
end
local function expect(name)
  local d=ui.dialog
  assert(ui.view==name,"Expected "..name..", got "..ui.view..
      (d and " "..d.title.." "..tostring(d.lines[1]) or ""))
end
local function settle(name)
  for n=1,200 do
    if ui.view~="busy" then break end
    step()
  end
  expect(name)
end
local function tap(x,y)
  step(EVT_TOUCH_TAP,1,{x=math.floor(x*LCD_W/480+.5),y=math.floor(y*LCD_H/320+.5),tapCount=1})
end
local function launch(byTouch)
  expect("home")
  assert(live.badge()~="DEMO" and not ui.more)
  step(long) step() step(enter) -- release of the held encoder must be consumed
  expect("design")
  assert(ui.appearance.index==1)
  if byTouch then
    tap(390,28)
  else
    step(enter) step(minus)
    assert(ui.appearance.index==7,"Wheel cannot reach demo")
    step(enter)
  end
  step(nil,90) settle("home")
  assert(live.badge()=="DEMO" and ui.craftName=="Nova 5" and live.pages.api==49,
         "Virtual aircraft was not loaded")
end
local function open(tile)
  expect("home")
  assert(live.badge()=="DEMO")
  if tile>10 and not ui.more or tile<=10 and ui.more then step(page) end
  local _,_,focus=live.controls()
  local from=ui.more or focus
  step(tile>from and plus or minus,math.abs(tile-from))
  local _,_,selected=live.controls()
  assert((ui.more or selected)==tile,"Wrong tile "..tile)
  step(enter)
  settle(tile==1 and "status" or (tile==9 or tile==10) and "slots" or "list")
  if ui.view=="list" then
    assert(ui.pageId==ids[tile] and not ui.preview,"Wrong demo page "..tile)
  end
end
local function confirm()
  settle("dialog")
  local d=ui.dialog
  assert(d.title=="Exit Demo?" or string.sub(d.title,1,11)=="DEMO   /   ","Missing demo label: "..d.title)
  assert(d.go and d.option==1 and d.page==1,"Unsafe default or missing review: "..d.title)
  step(plus)
  for n=1,math.ceil(#d.lines/5) do
    assert(ui.dialog==d and d.page==n and d.option==2)
    step(enter)
  end
  assert(ui.dialog~=d)
end
local function saved(expected)
  confirm() settle("dialog")
  assert(ui.dialog.title=="DEMO   /   "..(expected or "Changes applied")
         and not ui.dialog.alert and not ui.dialog.go,"Demo save failed: "..ui.dialog.title)
  step(enter) settle("home")
end
local function selectField(index)
  for n=1,#ui.fields+1 do
    if ui.index==index and not ui.review then break end
    step(plus)
  end
  assert(ui.index==index and not ui.review and not ui.fields[index].locked,"Bad focus "..index)
end
local function draft(tile,index)
  open(tile)
  selectField(index)
  local f=ui.fields[index]
  local old=f.value
  assert(old==f.start)
  step(enter) expect("edit")
  step(old+f.step<=f.max and plus or minus)
  step(enter) expect("list")
  assert(f.value~=old and f.start==old,"No draft for "..f.name)
  for n=1,#ui.fields+1 do if ui.review then break end step(minus) end
  assert(ui.review,"Missing review")
  step(enter) expect("dialog")
  return old,f.value
end
local function readback(tile,index,value)
  open(tile)
  local f=ui.fields[index]
  assert(f.value==value and f.start==value,"Readback failed for "..f.name)
  step(back) expect("home")
end
local function change(tile,index)
  local old,value=draft(tile,index)
  saved()
  readback(tile,index,value)
  return old,value
end
local function emptySlots()
  open(10)
  for i=1,5 do assert(ui.slots.state[i]=="empty","Inherited slot "..i) end
  step(back) expect("home")
end
local function backup(slot)
  open(9)
  assert(ui.slots.index==slot and ui.slots.state[slot]=="empty")
  step(enter) saved("Backup verified")
end
local function restore(slot,roll)
  open(10)
  for i=1,5 do assert(ui.slots.state[i]=="ready","Missing slot "..i) end
  if slot==2 then capture("demo-slots") end
  assert(ui.slots.index==1)
  step(plus,slot-1) step(enter) saved()
  readback(7,1,roll)
end

live.init() step()
expect("home") capture("demo-offline")
launch(false) capture("demo-home")
open(1) capture("demo-status") step(back)
emptySlots()

-- Give each slot a distinguishable Roll P and verify all five by restoring.
local initial,c1=change(7,1)
assert(initial==45)
backup(3)
local _,c2=change(7,1)
backup(4)
local _,c3=change(7,1)
backup(5)
local _,latest=change(7,1)
assert(initial<c1 and c1<c2 and c2<c3 and c3<latest)
restore(2,c3)
restore(3,c1)
restore(4,c2)
restore(5,c3)
restore(1,initial)

-- Exercise the remaining eleven settings pages, reopening each from home.
local firstRate=change(3,2)
change(4,2)
change(5,2)
change(6,1)
change(8,1)
change(11,1)
change(12,1)
change(13,4)
local initialScale=change(13,5)
assert(initialScale==110)
change(14,3)
change(15,7)
local firstProfile=change(2,1)
assert(firstProfile==1 and not ui.more)

step(back) expect("dialog")
assert(ui.dialog.go and ui.dialog.option==1)
step(enter) expect("home") assert(live.badge()=="DEMO")
step(back) confirm() settle("home")
assert(live.badge()~="DEMO" and ui.craftName~="Nova 5" and not ui.fields and not ui.slots)
capture("demo-exit")

-- No reinitialization between the two sessions. Touch launches on color
-- touchscreens, and the wheel-only PA01 must be able to start again too.
launch(LCD_W~=320)
readback(2,1,firstProfile)
readback(3,2,firstRate)
readback(7,1,initial)
readback(13,5,initialScale)
emptySlots()

-- A physical armed receiver takes precedence even on the final confirmation.
draft(7,1)
assert(ui.dialog.go and ui.dialog.option==1)
step(plus) capture("demo-review")
nativeFM("AIR")
step(enter) step(nil,12)
assert(live.badge()~="DEMO" and ui.view=="flight" and not ui.fields and not ui.dialog)
assert(ui.craftName~="Nova 5" and not live.bus.busy())
capture("demo-interrupt")
print("PASS demo 12 settings pages, verified readbacks, five restores, fresh session, physical link interrupt")

-- Run once per theme and touchscreen radio, with a private virtual SD card.
-- include peer
local ui = tool.ui
local floor = math.floor
assert(EVT_TOUCH_TAP and EVT_TOUCH_SLIDE, "Touch events unavailable")
local function xy(x,y)
  return floor(x*LCD_W/480+.5), floor(y*LCD_H/320+.5)
end
local function step(event,touch,exit)
  now=now+5
  assert(tool.run(event or 0,touch)==(exit and 1 or 0),"Unexpected tool exit state")
  if event==EVT_VIRTUAL_ENTER_LONG then step() step(EVT_VIRTUAL_ENTER) end
end
local function tap(x,y,exit)
  local px,py=xy(x,y)
  step(EVT_TOUCH_TAP,{x=px,y=py,tapCount=1},exit)
end
local function slide(x0,y0,x1,y1,swipe)
  local x,y=xy(x1,y1)
  local sx,sy=xy(x0,y0)
  step(EVT_TOUCH_SLIDE,{x=x,y=y,startX=sx,startY=sy,slideX=x-sx,slideY=y-sy,
    swipeLeft=swipe and x<sx,swipeRight=swipe and x>sx})
end
local function expect(view,title)
  for i=1,150 do
    if ui.view~="busy" then break end
    step()
  end
  assert(ui.view==view,"Expected "..view..", got "..ui.view.." "..(ui.dialog and ui.dialog.title or ""))
  if title then assert(ui.dialog.title==title,"Expected "..title..", got "..ui.dialog.title) end
end
local function land()
  local before=requests
  nativeFM("AIR*")
  for i=1,preloadSteps do step() end
  expect("home")
  assert(requests==before+preloadReads,"Incomplete disarmed preload")
end
local function tile(i)
  expect("home")
  local controls=tool.controls()
  local b=assert(controls[i],"Missing home tile "..i)
  tap(b[1]+floor(b[3]/2),b[2]+floor(b[4]/2),i==12)
end
local function done()
  tap(232,289) expect("home")
end
local function confirm(title)
  local pages=math.ceil(#ui.dialog.lines/5)
  assert(ui.dialog.go and ui.dialog.page==1)
  for i=1,pages do
    assert(ui.dialog.page==i)
    tap(397,288)
  end
  expect("dialog",title)
  done()
end

nativeFM("AIR")
tool.init()
step()
tap(230,120) tap(95,234)
expect("flight")
assert(#writes==0 and requests==0)
land()
local _,style=tool.controls()
assert(style==testTheme)
local idle=requests
tile(1) expect("status")
assert(tool.tele.state=="DISARMED" and tool.tele.lq==98)
tap(425,295) expect("home")
tile(11) expect("design")
tap(345,90) assert(ui.appearance.style==style)
tap(430,90) assert(ui.appearance.style==style)
local swatch=25+33*(style%14)
tap(swatch,143)
assert(ui.appearance.style==style%14+1 and ui.appearance.index==1 and not ui.appearance.edit)
slide(swatch,143,25+33*((style+1)%14),143)
assert(ui.appearance.style==(style+1)%14+1)
tap(45,25) expect("home")
local _,afterCancel=tool.controls()
assert(style==afterCancel and requests==idle)

-- Second home page. Select every new field by touch, change it and
-- restore Orig. Neither browsing nor a local draft may send a SET.
tap(455,289) expect("home") assert(ui.more==11)
local modified=0
for id=11,15 do
  tap(122+(id-11)%2*236,90+floor((id-11)/2)*73)
  expect("list") assert(ui.pageId==id)
  for n,g in ipairs(ui.groups) do
    if n>1 then tap(450,26) end
    assert(ui.group==n)
    for j,i in ipairs(g.ids) do
      local f=ui.fields[i]
      if i~=ui.index then
        local h=math.min(60,floor(192/#g.ids))
        tap(68,57+(j-1)*h+floor(h/2))
      end
      assert(ui.index==i)
      if not f.locked then
        local dir=f.start+f.step<=f.max and 1 or -1
        tap(dir==1 and 278 or 36,285) assert(f.value==f.start+dir*f.step,f.name)
        tap(356,282) assert(f.value==f.start,f.name)
        modified=modified+1
      end
    end
  end
  tap(44,28) expect("home") assert(ui.more==id)
end
assert(modified==38 and #writes==0)
slide(62,154,419,154,true) expect("home") assert(not ui.more)

-- All eight settings/status tiles plus both snapshot actions, no keyboard.
local pageForSlot={0,7,2,3,6,5,1,4}
for i=2,8 do
  tile(i) expect("list")
  assert(ui.pageId==pageForSlot[i],"Wrong menu for tile "..i)
  if i==3 then
    tap(268,27) assert(ui.group==3)
    tap(220,106) expect("dialog","Change rate type?")
    tap(114,286) expect("list") assert(ui.fields[1].value==3)
    tap(220,106) tap(390,286) expect("list") assert(ui.fields[1].value==1)
    tap(350,284) tap(390,286) expect("list") assert(ui.fields[1].value==3)
  elseif i==6 then
    tap(361,127) expect("position")
    tap(82,99) assert(ui.pos.x==6 and ui.pos.y==3)
    slide(82,99,138,123,false) assert(ui.pos.x==11 and ui.pos.y==5)
    tap(417,287) expect("list") assert(ui.fields[1].xy==171)
    tap(349,284) assert(ui.fields[1].xy==33)
  elseif i==4 then
    -- A drag on a gain track adjusts the setting instead of paging.
    slide(254,114,350,114,false)
    assert(ui.group==1 and ui.fields[2].value>=155 and ui.fields[2].start==100)
    tap(50,121) assert(ui.fields[2].value==100)
  end
  tap(46,27) expect("home")
end
tile(9) expect("slots")
assert(not ui.slots.restore)
tap(228,82) tap(228,130) expect("slots") -- protected automatic entries
tap(228,226) expect("dialog","Save to Custom 2?")
confirm("Backup verified")
assert(#writes==0)

tile(7) expect("list")
slide(396,70,108,70,true) assert(ui.group==2)
slide(108,70,396,70,true) assert(ui.group==1)
tap(120,100) expect("edit")
tap(435,137) assert(ui.edit==46)
tap(231,287) assert(ui.edit==45)
tap(435,137) tap(413,289) expect("list")
assert(ui.fields[1].value==46)
tap(198,160) tap(282,283)
assert(ui.fields[5].value==85)
tap(433,284) expect("dialog","Save PIDs?")
tap(94,290) expect("list") assert(#writes==0 and ui.fields[1].value==46)
tap(433,284) expect("dialog","Save PIDs?")
confirm("Saved and checked")
assert(#writes==2 and writes[1]==202 and writes[2]==250)
assert(db[112][1]==46 and db[112][5]==85)

tile(10) expect("slots")
local s=ui.slots
assert(s.restore and s.state[1]=="ready" and s.state[2]=="ready")
assert(s.state[3]=="empty" and s.state[4]=="ready" and s.state[5]=="empty")
tap(228,226) expect("dialog","Restore Custom 2?")
assert(#ui.dialog.lines>5)
confirm("Saved and checked")
assert(#writes==4 and writes[3]==202 and writes[4]==250)
assert(db[112][1]==45 and db[112][5]==84)

-- Arming on a live confirmation must consume the tap without sending a SET.
tile(7) expect("list")
tap(282,283) tap(433,284) expect("dialog","Save PIDs?")
local before=requests
nativeFM("AIR")
tap(367,288) expect("flight")
tap(96,225) tap(282,283) slide(396,70,108,70,true)
assert(not ui.fields and not ui.dialog and requests==before and #writes==4)
assert(db[112][1]==45 and db[112][5]==84)
land()
-- Walk all editable controls and round trip 21 saves through real LCD
-- coordinates using the existing T22 regression cases.
do
  local view,settle=expect,expect
  local enter,back=EVT_VIRTUAL_ENTER,EVT_VIRTUAL_EXIT
  local nextKey,prev,pg=EVT_VIRTUAL_NEXT,EVT_VIRTUAL_PREV,EVT_VIRTUAL_NEXT_PAGE
  local slotForPage={7,3,4,8,6,5,2,7}
  local function option() step(nextKey) step(enter) end
  local function nav(i) tile(slotForPage[i]) expect("list") end
  -- include ui_inputs
end
tile(0)
local _,cycled=tool.controls()
assert(cycled==style%14+1)
tile(12)
print("PASS touch tiles, status, appearance, slider, swipe, PID save, Custom 2 restore and ARM lock")

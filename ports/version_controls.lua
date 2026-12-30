-- One native LCD + theme per process. Only the peer and input events vary.
-- include peer
-- include firmware_fixture
local ui,expectedWrites=live.ui,0
local touch=LCD_W~=320
local enter,back,long=EVT_VIRTUAL_ENTER,EVT_VIRTUAL_EXIT,EVT_VIRTUAL_ENTER_LONG
local plus,minus,page=EVT_VIRTUAL_NEXT,EVT_VIRTUAL_PREV,EVT_VIRTUAL_NEXT_PAGE
local api,version
local text={}
function observeLabel(x,y,s,width)
  assert(x>=0 and x+width<=(touch and 480 or 320) and y>=0 and y<(touch and 320 or 240),
         version.." out of bounds: "..tostring(s))
  text[#text+1]=tostring(s)
end
local function visible(s)
  for _,label in ipairs(text) do if string.find(label,s,1,true) then return end end
  error(version.." missing "..s.." on "..table.concat(text," / "))
end
local function step(event,t)
  now=now+5
  text={}
  assert(tool.run(event or 0,t)==0,version.." unexpected exit")
  assert(#writes==0,version.." unexpected write")
  if event==long then step(enter) end -- EdgeTX also delivers the release
end
local function key(event,n)
  for i=1,n or 1 do step(event) end
end
local function tap(x,y)
  assert(touch)
  step(EVT_TOUCH_TAP,{x=math.floor(x*LCD_W/480+.5),y=math.floor(y*LCD_H/320+.5),tapCount=1})
end
local function view(name)
  for i=1,65 do if ui.view~="busy" then break end step() end
  assert(ui.view==name,version.." expected "..name..", got "..ui.view..
         (ui.dialog and " "..ui.dialog.title.." "..tostring(ui.dialog.lines[1]) or ""))
end
local function open(slot,id)
  view("home")
  local controls,theme,focus=live.controls()
  assert(theme==testTheme)
  if touch then
    local r=slot>10 and ui.moreHits[slot] or controls[slot]
    tap(r[1]+math.floor(r[3]/2),r[2]+math.floor(r[4]/2))
  else
    if slot>10 then key(plus,(slot-ui.more)%5) else key(plus,(slot-focus)%10) end
    key(enter)
  end
  view(id==0 and "status" or "list")
  if id~=0 then assert(ui.pageId==id,version.." wrong tile "..slot) end
end
local function close()
  if touch then tap(45,25) else key(back) end
  view("home")
end
local function nextGroup(n)
  if touch then tap(449,27) else key(page) end
  view("list") assert(ui.group==n)
end
local function exercise(index,name,n,x,y,displayed)
  -- Reach the field via wheel. Check the value in the detail editor, the
  -- draft on the list and both long-press Orig controls.
  key(plus,n)
  local f=ui.fields[index]
  assert(ui.index==index and f.name==name and not f.locked,version.." focus "..name)
  local start=f.start
  local dir=start+f.step<=f.max and 1 or -1
  local delta=dir==1 and plus or minus
  local goal=start+dir*f.step
  key(enter) view("edit") visible(name)
  if displayed then visible(displayed) end
  key(delta) assert(ui.edit==goal,name)
  key(long) view("edit") assert(ui.edit==start)
  key(delta) key(enter) view("list")
  assert(f.value==goal and f.start==start,name)
  visible("Orig")
  key(long) view("list") assert(f.value==start and f.start==start)
  if touch then
    -- Select the visible field itself, then edit and reset using touch only.
    -- Coordinates below use the design grid and are scaled to the native LCD.
    if n>0 then key(minus,n) end
    if ui.index~=index then tap(x,y) end
    assert(ui.index==index,version.." touch focus "..name)
    tap(x,y) view("edit")
    tap(dir==1 and 436 or 44,135) assert(ui.edit==goal)
    tap(416,287) view("list") assert(f.value==goal,name)
    tap(350,285) view("list") assert(f.value==start and f.start==start)
  end
end

for minor=46,49 do
  api,version=minor,firmwareFixture(minor)
  local modern=api>=47
  local count=modern and 6 or 4
  if modern then db[150][25]=count end
  db[150][15]=count-2 -- the last profile must be reachable
  if api>=48 then db[150][27]=2 end -- third battery profile
  nativeFM("AIR*")
  tool.init() key(nil,preloadSteps) view("home")
  assert(live.pages.api==api and live.tele.safe)
  open(1,0) visible("BF "..version) visible("API 1."..api)
  if touch then tap(430,293) else key(back) end

  open(2,7)
  key(plus)
  local rate=ui.fields[2]
  assert(rate.start==count-1 and rate.max==count)
  visible(tostring(count))
  key(enter) key(plus) key(enter) view("list") assert(rate.value==count)
  key(long) assert(rate.value==rate.start)
  if touch then
    tap(121+math.floor(355/count)*(count-.5),192) assert(rate.value==count)
    tap(350,285) assert(rate.value==rate.start)
  end
  close()

  open(3,2) nextGroup(2)
  assert(#ui.groups[2].ids==(modern and 5 or 4))
  if modern then
    visible("Hover")
    exercise(15,"Throttle hover",4,48,224,string.format("%.2f",db[111][24]/100))
  else exercise(14,"Limit percent",3,48,224,"100 %") end
  close()
  open(4,3) nextGroup(2)
  exercise(7,modern and "D max gain" or "D max",1,53,127)
  close()
  open(5,6)
  exercise(2,"Channel",1,52,124)
  close()

  open(6,5) visible("PAL P1")
  local field=ui.fields[1]
  assert(field.xy==33 and field.value==1)
  key(enter) key(plus) key(page) view("position")
  key(plus) key(page) key(plus) key(enter) view("list")
  assert(field.xy==66 and field.value==2)
  key(long) assert(field.xy==33 and field.value==1)
  if touch then
    tap(357,216) assert(field.value==3)
    tap(358,126) view("position") tap(82,99) tap(417,286) view("list")
    assert(field.xy==102 and field.value==3)
    tap(350,285) assert(field.xy==33 and field.value==1)
  end
  close()

  open(7,1)
  visible("D max")
  if not modern then visible("D min") end
  exercise(3,modern and "Roll D" or "Roll D max",2,270,109)
  exercise(13,modern and "Roll D max" or "Roll D min",1,352,109)
  nextGroup(2)
  exercise(16,modern and "D max gain" or "D min gain",0,50,72)
  close()
  open(8,4) exercise(1,"Gyro LPF 1",0,50,80) close()

  if touch then tap(380,283) else key(page) end
  assert(ui.more==11)
  open(11,11)
  exercise(3,api>=48 and "AP max angle" or "Max angle",2,55,149)
  nextGroup(2) nextGroup(3)
  exercise(11,modern and "AP hover" or "Throttle hover",1,55,146)
  close()
  open(12,12)
  local last=api>=49 and 6 or 7
  assert(#ui.fields==last and #ui.groups[2].ids==last-3)
  exercise(1,modern and "Altitude P" or "Throttle P",0,54,84)
  nextGroup(2)
  exercise(4,api>=48 and "Position P" or "Velocity P",0,53,80)
  exercise(last,api>=49 and "Position D" or "Yaw P",last-4,54,206)
  key(plus) assert(ui.group==1 and ui.index==1)
  close()
  open(13,13)
  visible(api>=48 and "Battery profile 3" or "Per cell")
  exercise(1,"Cell min",0,58,76,"3.34 V")
  exercise(5,"VBAT Scale",4,58,225,"110")
  close()
  open(14,14) nextGroup(2)
  exercise(6,modern and "Landing time" or "Motor off delay",1,55,145,modern and "60 s" or "1.0 s")
  close()
  open(15,15) nextGroup(2)
  exercise(7,modern and "Thr cutoff" or "FF cutoff",2,51,171,modern and "55 Hz" or "Auto")
  close()
  key(back) view("home") assert(not ui.more and #writes==0 and #frames==0)
  print("PASS controls API 1."..api.." theme "..testTheme.." wheel"..(touch and " and touch" or ""))
end

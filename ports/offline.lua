-- Run once with read-only test exports and once with the unchanged release.
-- Both runs start without a model telemetry table or a style file.
-- include peer
local ui=tool.ui
local enter,back,long=EVT_VIRTUAL_ENTER,EVT_VIRTUAL_EXIT,EVT_VIRTUAL_ENTER_LONG
local nextKey,pg,prevPg=EVT_VIRTUAL_NEXT,EVT_VIRTUAL_NEXT_PAGE,EVT_VIRTUAL_PREV_PAGE
local function step(event,n)
  for i=1,n or 1 do
    now=now+5
    assert(tool.run(event or 0)==0,"Unexpected exit")
  end
end
local function view(name)
  if ui then assert(ui.view==name,"Expected "..name..", got "..ui.view) end
end
local function theme(n)
  if not ui then return end
  local _,actual=tool.controls()
  assert(actual==n,"Expected theme "..n..", got "..actual)
end
local function appearance()
  step(long) step() step(enter) -- physical encoder release after a long press
  view("design")
  if ui then assert(ui.appearance.index==1) end
end
local function noTraffic()
  assert(requests==0 and #writes==0,"Unexpected MSP while offline")
  if ui then assert(not tool.bus.busy()) end
end
local function locked()
  view("dialog")
  if ui then assert(not ui.dialog.go and not ui.fields and not ui.slots) end
  noTraffic()
end
local function tap(x,y,exit)
  now=now+5
  local p={x=math.floor(x*LCD_W/480+.5),y=math.floor(y*LCD_H/320+.5),tapCount=1}
  assert(tool.run(EVT_TOUCH_TAP,p)==(exit and 1 or 0))
end
local function tile(i)
  local b=assert(tool.controls()[i])
  tap(b[1]+b[3]/2,b[2]+b[4]/2,i==12)
end

nativeFM("")
tool.init()
step(nil,90) view("home") theme(1)
if ui then assert(tool.tele.state=="NO LINK") end
capture("offline-home")
step(enter) view("status") capture("offline-status")
step(back) view("home")
for i=2,10 do
  step(nextKey) step(enter) locked()
  if i==3 then capture("offline-locked") end
  step(enter) view("home")
end
step(nextKey) step(pg) theme(1)
if ui then assert(ui.more==11) end
step(enter) locked() step(back) view("home")
step(prevPg) theme(1)
if ui then assert(not ui.more) end
noTraffic()
assert(tool.run(back)==1)

-- On touch targets, hit-test the actual rendered controls across all themes.
if ui and LCD_W~=320 then
  tool.init() step()
  for i=1,14 do
    theme(i)
    tile(1) view("status") tap(431,295) view("home")
    for j=2,10 do tile(j) locked() tap(239,289) view("home") end
    tile(11) view("design")
    tap(25+33*(i%14),143) assert(ui.appearance.style==i%14+1)
    tap(49,27) view("home") theme(i)
    tile(0)
  end
  theme(1) tile(12) noTraffic()
end

-- Change the theme and all four letters with only the encoder. Relaunch.
tool.init() step() appearance()
step(nextKey) step(enter) step(nextKey)
for i=2,5 do step(enter) step(nextKey) step(enter) step(nextKey) end
step(enter) view("home") theme(2)
tool.init() step() appearance()
if ui then assert(ui.appearance.style==2 and ui.appearance.letter=="BDSP") end
step(long) step() step(enter)
if ui then assert(ui.appearance.style==1 and ui.appearance.letter=="ACRO") end
step(nextKey,5) step(enter) view("home") theme(1)
noTraffic()

-- A powered receiver can supply battery and link data before FM is available.
local read=getSourceValue
function getSourceValue(id)
  local v,valid,fresh=read(id)
  if type(v)~="string" then return v,valid,fresh end
end
nativeFM("AIR*") step(nil,80) view("home")
if ui then assert(tool.tele.state=="NO FM" and tool.tele.lq==98 and tool.tele.v>3.7) end
capture("offline-no-fm")
noTraffic()
getSourceValue=read

-- No restart. Once disarmed, enter Rates via the third tile and cancel the edit.
step(nil,preloadSteps) view("home")
assert(requests==preloadReads and #writes==0)
step(nextKey,2) step(enter) step(nil,40) view("list")
if ui then assert(ui.pageId==2 and not ui.fields[ui.index].locked) end
capture("offline-rates")
step(enter) view("edit") step(nextKey)
if ui then assert(ui.edit~=ui.fields[ui.index].value) end
capture("offline-edit")
step(back) view("list") step(back) view("home")
assert(#writes==0)

for _,mode in ipairs({"AIR","!FS!"}) do
  nativeFM("") tool.init() step() appearance()
  local before=requests
  nativeFM(mode) step() view("flight")
  step(nextKey) step(enter) step(long) step(enter) view("flight")
  nativeFM("") step(nil,45) view("flight")
  if ui then assert(not ui.appearance and not ui.fields) end
  assert(requests==before and #writes==0)
  assert(tool.run(back)==1)
end

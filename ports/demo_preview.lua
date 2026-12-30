-- Replay the same physical events and elapsed times on the probe and release.
local ui,now=tool.ui,0
local enter,back=EVT_VIRTUAL_ENTER,EVT_VIRTUAL_EXIT
local plus,minus=EVT_VIRTUAL_NEXT,EVT_VIRTUAL_PREV
function getTime() return now end
local function step(event,n)
  for i=1,n or 1 do
    now=now+5
    assert(tool.run(event or 0)==0,"Unexpected tool exit")
    assert(crossfireTelemetryPush()==true,"Unexpected CRSF traffic")
  end
end
nativeFM("")
nativeCRSF("init")
tool.init()
step()
step(EVT_VIRTUAL_ENTER_LONG) step() step(enter) -- consume encoder release
step(enter) step(minus)
if ui then
  assert(ui.view=="design" and ui.appearance.index==7 and ui.appearance.style==testTheme)
end
step(enter) step(nil,90)
if ui then
  assert(ui.view=="home" and not ui.more and ui.craftName=="Nova 5" and tool.pages.api==49)
end
capture("demo-home")

-- EXIT defaults to Cancel, so ENT must keep the same virtual aircraft.
step(back)
if ui then
  local d=ui.dialog
  assert(ui.view=="dialog" and d.title=="Exit Demo?" and d.option==1 and d.yes=="Exit Demo")
end
capture("demo-exit")
step(enter) step(EVT_VIRTUAL_NEXT_PAGE)
if ui then assert(ui.view=="home" and ui.more==11 and ui.craftName=="Nova 5") end
capture("demo-more")

step(plus,2) step(enter) step(nil,30)
step(plus,4) step(enter) step(plus) step(enter)
if ui then
  assert(ui.view=="list" and ui.pageId==13 and ui.index==5)
  local f=ui.fields[5]
  assert(f.name=="VBAT Scale" and f.start==110 and f.value==111)
end
capture("demo-battery")
print("PASS Nova 5 home, exit confirmation, second page and VBAT Scale")

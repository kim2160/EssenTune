local widget=tool.ui
assert(widget.name=="ACRO" and widget.create and widget.refresh)
assert(widget.translate(widget.name,"EN")=="BF Telemetry")
local function checked(fn,...)
  budgetStart()
  local result=fn(...)
  local count=budgetEnd()
  assert(count<20000,"Widget callback exceeded budget")
  return result
end
nativeFM("AIR")
local zone={w=460,h=240,x=0,y=0}
local state=checked(widget.create,zone,{})
local function show(name,w,h,event)
  zone.w,zone.h=w,h
  lcd.clear(lcd.RGB(0x081420))
  checked(widget.refresh,state,event)
  capture(name)
end
show("wide",460,240)
show("full",460,240,0)
show("medium",228,240)
show("small",224,115)
show("short",100,45)
show("thin",240,29)
nativeFM("AIR*")
show("disarmed",480,320)
nativeFM("!FS!")
show("failsafe",460,240)
nativeFM("")
show("lost",480,320)

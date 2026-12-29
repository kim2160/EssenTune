assert(tool.name=="ACRO" and tool.translate(tool.name,"KO")=="BF Telemetry")
local now=0
function getTime() return now end
function crossfireTelemetryPush() error("Widget attempted MSP TX") end
function crossfireTelemetryPop() error("Widget attempted MSP RX") end
nativeFM("AIR")
local w=tool.create({x=0,y=0,w=LCD_W,h=LCD_H})
tool.refresh(w,0)
capture("widget")
for _,mode in ipairs({"AIR*","!FS!",""}) do
  nativeFM(mode)
  now=now+20
  tool.refresh(w,0)
  for _,size in ipairs({{LCD_W,LCD_H-40},{155,80},{177,112},{94,38},{62,19}}) do
    w.zone.w,w.zone.h=size[1],size[2]
    tool.refresh(w,nil)
  end
end
print("PASS passive widget, ARM, disarm, failsafe, loss and reduced zones")

local ok,back,inc,dec=EVT_VIRTUAL_ENTER,EVT_VIRTUAL_EXIT,EVT_VIRTUAL_NEXT,EVT_VIRTUAL_PREV
local plus,minus=EVT_VIRTUAL_NEXT_PAGE,EVT_VIRTUAL_PREV_PAGE
assert(LCD_W==320 and LCD_H==240 and ok and back and inc and dec and plus and minus)
local function key(e,n)
  for i=1,n or 1 do assert(tool.run(e)==0,"unexpected tool exit") end
end
function crossfireTelemetryPush() error("No RF requests allowed in demo") end
tool.init()
key(0)
for j=1,14 do
  local theme=(10+j)%14+1
  local function shot(name) capture("t"..theme.."-"..name) end
  shot("home")
  -- Traverse every home tile and return to PIDs. Only PIDs is interactive.
  for i=1,10 do key(inc) end
  key(ok)
  shot("base")
  key(ok) key(plus) key(back) shot("cancel")
  key(ok) key(inc) key(ok) key(inc,6)
  key(ok) key(plus) key(EVT_VIRTUAL_ENTER_LONG) key(inc)
  shot("detail")
  key(ok)
  shot("pid")
  key(plus)
  shot("review")
  key(back) key(EVT_VIRTUAL_ENTER_LONG) key(dec,6) key(EVT_VIRTUAL_ENTER_LONG)
  shot("reset")
  key(back) key(minus) key(plus)
  shot("return")
  key(plus)
end
assert(tool.run(back)==1)
print("PASS PA01 key events across 14 themes")

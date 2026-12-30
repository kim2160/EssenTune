-- The peer's two functions are scoped to this chunk. The production tool
-- continues to use the original Lua bindings supplied by EdgeTX.
local live, push, pop = tool, crossfireTelemetryPush, crossfireTelemetryPop
local crossfireTelemetryPush, crossfireTelemetryPop
local tool = {init = live.init}
local sent, received = 0, 0
nativeCRSF("init")
assert(push() == true and pop() == nil)
nativeCRSF("rx", 0x7B, {0xEA, 0xC8, 0x30, 0, 1}, true)
assert(pop() == nil, "bad CRC reached the Lua queue")

-- Deliver at most one reply fragment on each subsequent 50 ms tick.
function tool.run(event, touch)
  local kind, data = crossfireTelemetryPop()
  if kind then
    nativeCRSF("rx", kind, data)
    received = received + 1
  end
  local result = live.run(event, touch)
  if push() == false then
    kind, data = nativeCRSF("tx")
    assert(push() == true and crossfireTelemetryPush(kind, data))
    sent = sent + 1
  end
  return result
end

-- include release
assert(sent >= requests and received > 0 and #writes == (expectedWrites or 6))
assert(push() == true and pop() == nil and #frames == 0)
print("PASS EdgeTX CRSF TX/RX queues, CRC rejection, " .. sent .. " TX / " .. received .. " RX")

-- Betaflight 4.5.1 fc/rc.c, apply*Rates and processRcCommand.
-- x is the magnitude of stick deflection AFTER deadband. The graph represents
-- the commanded rate before smoothing, not measured aircraft motion.
local function angularRate(fields,raw,axis,x)
  if type(fields)~="table" or type(raw)~="table" or #raw~=23
      or (axis~=1 and axis~=2 and axis~=3) or type(x)~="number"
      or not (x>=0 and x<=1) then return nil end

  -- Each triplet in pages[2] contains the editable, unscaled wire values.
  local i=3*axis
  local mode=fields[1].value
  local rc,rate,expo=fields[i-1].value,fields[i].value,fields[i+1].value/100
  local limit=raw[15+2*axis]+256*raw[16+2*axis]
  local speed
  if mode==0 then
    local gain=rc/100
    if gain>2 then gain=gain+14.54*(gain-2) end
    local curve=x*(1-expo+expo*x*x*x)
    speed=200*gain*curve/math.max(0.01,1-x*rate/100)
  elseif mode==1 then
    -- Firmware uses the original deflection for Acro+, even with expo.
    local curve=x*(1-expo+expo*x*x)
    speed=10*rc*curve*(1+x*rate/100)
  elseif mode==2 then
    local curve=x*(1-expo+expo*x*x)
    speed=math.min(1998,2*rc*curve/math.max(0.01,1-x*rate/100))
  elseif mode==3 then
    local curve=x*x*(1-expo+expo*x*x*x*x)
    speed=10*(rc*x+math.max(0,rate-rc)*curve)
  elseif mode==4 then
    -- MSP_RC_TUNING omits quickrates_rc_expo. With zero expo the two
    -- firmware paths coincide. Otherwise omit the entire ambiguous curve.
    if expo~=0 or rc==0 then return nil end
    local center=2*rc
    local factor=1-center/math.max(10*rate,center)
    speed=math.min(1998,center*x/math.max(0.01,1-x*factor))
  else
    return nil
  end
  return math.min(limit,speed)
end

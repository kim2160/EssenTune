-- Betaflight fc/rc.c, apply*Rates and processRcCommand (API 1.46-1.49).
-- x is the magnitude of stick deflection AFTER deadband. The graph represents
-- the commanded rate before smoothing, not measured aircraft motion.
local function angularRate(fields,raw,axis,x)
  if type(fields)~="table" or type(raw)~="table" or (#raw~=23 and #raw~=24)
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

-- Normalized throttle after stick calibration, before mixer corrections.
-- Rebuild the FC's lookup table only when its inputs change. The graph
-- assumes the RPM limiter is inactive (flight/mixer.c, applyThrottleLimit).
local throttlePoints={}
local function throttleCurve(fields,raw,x)
  if type(fields)~="table" or type(raw)~="table" or (#raw~=23 and #raw~=24)
      or type(x)~="number" or not (x>=0 and x<=1) then return nil end
  local modern=#raw==24
  if #fields~=(modern and 15 or 14) then return nil end
  local floating=modern and pages.api>=49
  local mid,expo=fields[11].value,fields[12].value
  local hover=modern and fields[15].value or nil
  local steps=modern and 11 or 10
  local lut=throttlePoints
  local floor=math.floor
  if lut.mid~=mid or lut.expo~=expo or lut.hover~=hover or lut.floating~=floating then
    lut.mid,lut.expo,lut.hover,lut.floating=mid,expo,hover,floating
    for i=0,steps do
      if modern then
        -- Both quadratic Bezier segments place the control point exactly
        -- halfway along x, so their parameter is linear in stick position.
        local u,m,h,e=i/steps,mid/100,hover/100,expo/100
        local y
        if u<=m then
          local t=m>0 and u/m or 0
          y=h*t*(1+e*(1-t))
        else
          local t=(u-m)/(1-m)
          y=h+(1-h)*t*(1-e*(1-t))
        end
        lut[i]=floating and y or floor(1000*y+0.5)
      else
        -- API 1.46 uses integer arithmetic, truncating toward zero.
        local d=10*i-mid
        local width=d>0 and 100-mid or d<0 and mid or 1
        local delta=d*(100-expo+floor(expo*d*d/(width*width)))/10
        lut[i]=10*mid+(delta<0 and math.ceil(delta) or floor(delta))
      end
    end
  end
  local unit=floating and 1 or 1000
  local scaled=(floating and x or floor(x*unit+0.5))*steps
  local i=math.min(steps-1,floor(scaled/unit))
  local delta=(scaled-i*unit)*(lut[i+1]-lut[i])/unit
  local value=(lut[i]+(floating and delta or floor(delta)))/unit
  local mode,limit=fields[13].value,fields[14].value/100
  if mode==1 then value=value*limit
  elseif mode==2 then value=math.min(value,limit) end
  return value
end

local rgb, fill, drawText = lcd.RGB, lcd.drawFilledRectangle, lcd.drawText
local floor, sin, cos, sqrt = math.floor, math.sin, math.cos, math.sqrt
local small,bold,mid,tiny=SMLSIZE,BOLD,MIDSIZE,TINSIZE
-- Keep the visual order separate from the MSP codec ids. Status is local.
local menu={
  {"Status","status",0}, {"Profiles","profiles",7},
  {"Rates","rates",2},   {"Tuning","tuning",3},
  {"VTX","vtx",6},       {"OSD","osd",5},
  {"PIDs","pid",1},      {"Filters","filter",4},
  {"Back up","copy",9},  {"Restore","restore",10},
  {"GPS Rescue","Return path",11}, {"GPS PIDs","Rescue gains",12},
  {"Battery","Cells and capacity",13}, {"Failsafe","Signal loss",14},
  {"Receiver","Sticks and smoothing",15}
}
local title,icons={},{}
for i,entry in ipairs(menu) do title[i],icons[i]=entry[1],entry[2] end
local voltsText,qualityText,backupText
local unnamed="CRAFT_NAME" -- Betaflight OSD placeholder for an empty MSP_NAME.
local tele,ui={},{}
local letter, style, focus, dirty, controls, art
local render, palettes = {}, {}
local function round(x) return floor(x+0.5) end
-- Keep spokes and needles on their circular dials across aspect ratios.
local dialScale=LCD_W==320 and 1 or (LCD_H/320)/(LCD_W/480)

local function blend(a, b, k)
  local function channel(n)
    local u,v = floor(a/n)%256, floor(b/n)%256
    return floor(u+(v-u)*k+0.5)*n
  end
  return channel(65536) + channel(256) + channel(1)
end

local function ramp(base, colors)
  local p = {}
  for i,c in ipairs(colors) do
    for j=1,5 do p[#p+1] = rgb(blend(base,c,j/5)) end
  end
  return p
end

local function setColors(base,accent)
  return ramp(base,{accent,blend(base,accent,0.55),blend(base,accent,0.25)})
end

-- The A-Z logo font and menu icons are embedded in this file.
local function stamp(name,x,y,p)
  local s,byte = art[name],string.byte
  for i=1,#s,4 do
    local dx,dy,n,index = byte(s,i,i+3)
    fill(x+dx-40,y+dy-40,n-40,1,p[index-40])
  end
end

local function label(x,y,s,c,font)
  if scaledLCD then drawText(x,y,s,rgb(c),font or 0)
  else drawText(x,y,s,rgb(c)+(font or 0)) end
end

local function centered(x,y,s,c,font)
  local w = lcd.sizeText(s,font or 0)
  label(x-floor(w/2),y,s,c,font)
end


local function right(x,y,s,c,font)
  label(x-lcd.sizeText(s,font or 0),y,s,c,font)
end

local function box(x,y,w,h,c)
  fill(x,y,w,h,rgb(c))
end
local function line(x,y,xx,yy,c)
  lcd.drawLine(round(x),round(y),round(xx),round(yy),SOLID,rgb(c))
end
local function dot(x,y,r,c)
  lcd.drawFilledCircle(x,y,r,rgb(c))
end
local function panel(x,y,w,h,r,c)
  local f=rgb(c)
  if h>r*2 then fill(x,y+r,w,h-r*2,f) end
  for i=0,r-1 do
    local d=round(r-sqrt(r*r-(r-i-.5)^2))
    fill(x+d,y+i,w-2*d,1,f)
    fill(x+d,y+h-1-i,w-2*d,1,f)
  end
end
local function fade(x,y,w,h,r,top,bottom)
  for i=0,h-1 do
    local j=math.min(i,h-1-i)
    local d=j>=r and 0 or round(r-sqrt(r*r-(r-j-.5)^2))
    box(x+d,y+i,w-d*2,1,blend(top,bottom,i/(h-1)))
  end
end
local function glyph(name,x,y,base,fg)
  local p=palettes[base]
  if not p then p={} palettes[base]=p end
  if not p[fg] then p[fg]=setColors(base,fg) end
  stamp(name,x,y,p[fg])
end
local function gauge(x,y,r,c)
  -- Read-only instruments. Match the regular and compact icon extents.
  lcd.drawAnnulus(x,y,r-3,r,230,130,rgb(c))
  for i=0,4 do
    local a=(145+i*55)*math.pi/180
    line(x+dialScale*(r-5)*cos(a),y+(r-5)*sin(a),x+dialScale*(r-3)*cos(a),y+(r-3)*sin(a),c)
  end
  local d=round(r*.5)
  for n=-1,1 do line(x+n,y,x+d+n,y-d,c) end
  dot(x,y,3,c)
end
local function fit(s,w,font)
  if lcd.sizeText(s,font or 0)<=w then return s end
  local n=#s
  repeat
    n=n-1
    while n>0 and floor(string.byte(s,n+1)/64)==2 do n=n-1 end
  until n==0 or lcd.sizeText(string.sub(s,1,n).."..",font or 0)<=w
  return string.sub(s,1,n)..".."
end
local function cycle(dir)
  style=(style-1+dir)%#render+1
  focus,dirty,palettes=1,true,{}
end
local function contains(i,x,y)
  local b=controls[i]
  if not b then return false end
  local dx,dy=x-b[1],y-b[2]
  if style==14 and i>0 and i<=8 then
    return math.abs(dx-51)<=51 and math.abs(dy-48)<=48-round(math.abs(dx-51)*21/51)
  elseif style==14 and (i==9 or i==10) then
    dx=dx+10-floor((43-dy)*.48)
    return dy>=0 and dy<43 and dx>=0 and dx<141
  end
  return dx>=0 and dx<b[3] and dy>=0 and dy<b[4]
end

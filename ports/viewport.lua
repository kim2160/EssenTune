-- EdgeTX chooses native fonts per board. Draw using physical coordinates,
-- keep the shared menu bounds and slider maths in 480 x 320 design units.
local compactLCD=LCD_W==320 and LCD_H==240
local scaledLCD=(LCD_W==480 and LCD_H==272) or (LCD_W==800 and LCD_H==480)
if not (compactLCD or scaledLCD or (LCD_W==480 and LCD_H==320)) then
  -- Leave unsupported displays before opening the SD card or polling the FC.
  return {run=function() return 1 end}
end
local function virtualTouch(t)
  if not compactLCD then return t end
end
local physical=lcd
local lcd=physical
if scaledLCD then
  lcd={RGB=physical.RGB,clear=physical.clear}
  local sx,sy=LCD_W/480,LCD_H/320
  local floor,max=math.floor,math.max
  local function x(v) return floor(v*sx+.5) end
  local function y(v) return floor(v*sy+.5) end
  local function radius(r) return max(1,y(r)) end
  local fill=physical.drawFilledRectangle
  function lcd.drawFilledRectangle(a,b,w,h,c)
    if w<=0 or h<=0 then return end
    local l,t=floor(a*sx+.5),floor(b*sy+.5)
    local r,d=floor((a+w)*sx+.5),floor((b+h)*sy+.5)
    -- Adjacent fills must meet. Keep one-pixel hairlines visible on 272 rows.
    fill(l,t,r-l,d==t and 1 or d-t,c)
  end
  function lcd.drawLine(a,b,u,v,p,c) physical.drawLine(x(a),y(b),x(u),y(v),p,c) end
  function lcd.drawFilledTriangle(a,b,u,v,m,n,c)
    physical.drawFilledTriangle(x(a),y(b),x(u),y(v),x(m),y(n),c)
  end
  function lcd.drawAnnulus(a,b,r,R,u,v,c) physical.drawAnnulus(x(a),y(b),radius(r),radius(R),u,v,c) end
  function lcd.drawFilledCircle(a,b,r,c) physical.drawFilledCircle(x(a),y(b),radius(r),c) end

  -- The top coordinate of a native font is not its baseline. Center its
  -- line box on the same row as the reference font in the design layout.
  local offset={}
  for font,h in pairs({[TINSIZE]=12,[SMLSIZE]=17,[0]=21,[BOLD]=20,[MIDSIZE]=29,[DBLSIZE]=40}) do
    local _,actual=physical.sizeText("Mg",font)
    offset[font]=floor((h*sy-actual)/2+.5)
  end
  function lcd.sizeText(s,font)
    local w,h=physical.sizeText(s,font)
    return math.ceil(w/sx),floor((h+2*(offset[font] or 0))/sy+.5)
  end
  function lcd.drawText(a,b,s,c,font)
    physical.drawText(x(a),y(b)+(offset[font] or 0),s,c+font)
  end
  local function unscale(v,k) if v then return floor(v/k+.5) end end
  function virtualTouch(t)
    if not t then return end
    return {x=unscale(t.x,sx),y=unscale(t.y,sy),startX=unscale(t.startX,sx),startY=unscale(t.startY,sy),
      swipeUp=t.swipeUp,swipeDown=t.swipeDown,swipeLeft=t.swipeLeft,swipeRight=t.swipeRight}
  end
end

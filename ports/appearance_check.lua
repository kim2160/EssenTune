-- No flight controller. Replay the same keys and native-scaled touches on
-- the distribution and a read-only probe of the rendered labels and focus.
local ui,touch=tool.ui,LCD_W~=320
local enter,back,long=EVT_VIRTUAL_ENTER,EVT_VIRTUAL_EXIT,EVT_VIRTUAL_ENTER_LONG
local plus,minus=EVT_VIRTUAL_NEXT,EVT_VIRTUAL_PREV
local pg,prev=EVT_VIRTUAL_NEXT_PAGE,EVT_VIRTUAL_PREV_PAGE
local now,pageText=0,nil
local nextTheme,prevTheme=testTheme%14+1,(testTheme-2)%14+1
function getTime() return now end
function observeAppearance(x,y,s,font,w,h)
  if ui.view=="home" and string.match(s,"^PAGE [12]/2$") then
    assert(not pageText,"Duplicate PAGE label")
    assert(font==(touch and MIDSIZE or BOLD),"Small PAGE font")
    local first=s=="PAGE 1/2"
    local lo=first and (touch and 316 or 216) or 0
    local hi=first and (touch and 437 or 296) or (touch and 225 or 160)
    assert(x>=lo and x+w<=hi and y>=(touch and 260 or 198)
           and y+h<=(touch and 320 or 240),"PAGE bounds "..x..","..y.." "..w.."x"..h)
    pageText=s
  elseif ui.view=="design" and y>35 and y<120 then
    assert(not string.match(s,"^[<> ]+$"),"Old theme arrows still visible")
  end
end
local function step(event,t)
  now=now+5
  pageText=nil
  assert(tool.run(event or 0,t)==0,"Unexpected exit")
  assert(crossfireTelemetryPush()==true,"Unexpected CRSF traffic")
end
local function xy(x,y)
  return math.floor(x*LCD_W/480+.5),math.floor(y*LCD_H/320+.5)
end
local function tap(x,y)
  local a,b=xy(x,y)
  step(EVT_TOUCH_TAP,{x=a,y=b,tapCount=1})
end
local function slide(from,to,y)
  local sx,sy=xy(from,y)
  local x,h=xy(to,y)
  step(EVT_TOUCH_SLIDE,{x=x,y=h,startX=sx,startY=sy,slideX=x-sx,slideY=h-sy,
                        swipeLeft=x<sx,swipeRight=x>sx})
end
local function page(n,theme)
  if not ui then return end
  assert(ui.view=="home" and (ui.more or 1)==(n==1 and 1 or 11),"Wrong home page")
  assert(pageText=="PAGE "..n.."/2","Expected PAGE "..n.."/2, got "..tostring(pageText))
  local _,style=tool.controls()
  assert(style==(theme or testTheme),"Wrong applied theme")
end
local function draft(theme,index,logo)
  if not ui then return end
  local a=ui.appearance
  assert(ui.view=="design" and a and a.style==theme and a.index==(index or 1),
         "Expected theme "..theme.." focus "..(index or 1))
  if logo then assert(a.letter==logo,"Unexpected logo "..a.letter) end
end
local function hold(theme,logo)
  step(long) step() step(enter) -- encoder release follows the long press
  draft(theme,1,logo)
  if ui then assert(ui.appearance.browse and not ui.appearance.edit) end
end
local function swatch(n) return 25+33*(n-1) end

nativeFM("")
nativeCRSF("init")
tool.init() step() page(1)
if cancelOnly then
  capture("home")
  step(pg) page(2) capture("more")
  step(prev) page(1)
  step(prev) page(2) step(back) page(1)
  if touch then
    for _,point in ipairs({{316,260,0,279},{395,289,112,298},{455,289,20,298},{479,319,224,319}}) do
      tap(point[1],point[2]) page(2)
      tap(point[3],point[4]) page(1)
    end
    slide(380,160,190) page(2)
    slide(160,380,190) page(1)
  end
  hold(testTheme,"ACRO") capture("browse")
  step(plus) draft(nextTheme) capture("wheel")
  step(minus) draft(testTheme) step(minus) draft(prevTheme)
  step(pg) draft(testTheme) step(prev) draft(prevTheme)
  step(back) page(1) capture("canceled")
  if touch then
    hold(testTheme,"ACRO")
    tap(345,90) draft(testTheme) capture("old-left")
    tap(430,90) draft(testTheme) capture("old-right")
    tap(10,120) draft(1)
    tap(469,165) draft(14)
    tap(swatch(nextTheme),143) draft(nextTheme)
    slide(swatch(nextTheme),swatch(prevTheme),143) draft(prevTheme)
    slide(swatch(prevTheme),swatch(nextTheme),143) draft(nextTheme)
    tap(55,286) page(1) capture("tap-canceled")
  end
else
  hold(testTheme,"ACRO")
  step(plus) draft(nextTheme)
  step(enter) draft(nextTheme,1)
  if ui then assert(not ui.appearance.browse and not ui.appearance.edit) end
  step(minus) draft(nextTheme,7) capture("demo-focus")
  step(plus) draft(nextTheme,1)
  for i=2,5 do
    step(plus) draft(nextTheme,i)
    step(enter) step(plus) step(enter)
  end
  step(plus) draft(nextTheme,6,"BDSP") capture("save-focus")
  step(enter) page(1,nextTheme) capture("saved")
  tool.init() step() page(1,nextTheme) capture("reloaded")
  hold(nextTheme,"BDSP")
  if touch then
    tap(swatch(prevTheme),143) draft(prevTheme)
    slide(swatch(prevTheme),swatch(testTheme),143) draft(testTheme)
    tap(393,287) page(1,testTheme) capture("tap-saved")
    tool.init() step() page(1,testTheme) capture("tap-reloaded")
    hold(testTheme,"BDSP")
  end
end
print("PASS Appearance "..(cancelOnly and "cancel" or "save").." theme "..testTheme)

local function key(x,y,w,h,text,hot,off)
  panel(x,y,w,h,radius,hot and accent or card)
  centered(x+floor(w/2),y+floor((h-20)/2),text,hot and on or off and sub or fg,bold)
end
local function top(name,info)
  lcd.clear(rgb(bg))
  key(10,9,77,39,"< Back")
  label(101,13,fit(name,219,mid),fg,mid)
  right(468,20,info,second,small)
  box(12,56,456,1,edge)
end
local function headData()
  voltsText=num(tele.v,"%.1f").."V"
  qualityText=num(tele.lq).."%"
  ui.badge=fc.badge()
  ui.homeName=fc.cold and not fc.ready and "Appearance" or ui.craftName
  ui.storage=fc.notice()
end
local function flight()
  local status=ui.view=="status"
  local state=demo.active and "DEMO" or fc.guard or tele.state
  local armed=state=="ARMED"
  local waiting=state=="DISARMED" and not status
  local fail=state=="FAILSAFE"
  local c=fail and 0xE61731 or accent
  lcd.clear(rgb(bg))
  logo(12,10,bg,accent,second)
  label(85,10,fit(fc.cold and not fc.ready and "Connection" or ui.craftName,222,mid),fg,mid)
  local detail=status and fc.ready and ("BF "..fc.version.." / API 1."..pages.api)
    or "CRSF   /   "..(state=="NO FM" and (tele.hasFM and "FM: no data" or "FM: not found")
    or fit(tele.fm or "--",70,small).."   /   READ ONLY")
  label(86,43,fit((status and VERSION.." / " or "")..detail,234,small),sub,small)
  panel(325,13,143,48,radius,c)
  if armed then dot(346,37,5,on) end
  centered(armed and 405 or 396,23,waiting and "SYNC" or state,fail and 0xFFFFFF or on,
      #state>8 and bold or mid)
  local function hero(x,which,titleText,v,unit,a)
    panel(x,78,224,78,radius,card)
    glyph(which,x+13,91,card,a)
    label(x+47,90,titleText,sub,small)
    label(x+15,111,v,fg,DBLSIZE)
    right(x+208,118,unit,a,mid)
  end
  hero(12,"cell","VOLTAGE",num(tele.v,"%.1f"),"V",accent)
  hero(244,"link","LINK QUALITY",num(tele.lq),"%",second)
  local function stat(i,name,v,unit)
    local x,y=12+(i-1)%3*155,164+floor((i-1)/3)*54
    label(x+5,y+2,name,sub,small)
    label(x+5,y+20,v,fg,mid)
    right(x+141,y+27,unit,second,small)
    if i<=3 then box(x+4,y+52,137,1,edge) end
  end
  local signal=tele.rssi
  if signal and signal~=0 then signal=-math.abs(signal) else signal=nil end
  stat(1,"Current",num(tele.amps,"%.1f"),"A")
  stat(2,"Used",num(tele.mah),"mAh")
  stat(3,"RX RSSI 1",num(signal),"dBm")
  stat(4,"TX power",num(tele.mw),"mW")
  stat(5,"RX SNR",num(tele.snr),"dB")
  stat(6,tele.alt and "Baro alt" or "GPS alt",num(tele.alt or tele.gpsalt,"%.1f"),"m")
  panel(12,277,366,36,radius,card)
  if not fc.uncertain and (armed or status and state=="DISARMED") then
    label(23,287,"GPS",second,small)
    label(65,284,num(tele.sats).." sats",fg,bold)
    box(154,285,1,20,edge)
    label(170,287,"Speed",sub,small)
    right(362,284,num(tele.speed).." km/h",fg,bold)
  else
    local msg=fc.linkHint() or fail and "Failsafe detected" or waiting and "Checking flight mode" or
      "Flight status unknown. Settings locked."
    label(23,285,msg,fg,lcd.sizeText(msg,bold)>344 and small or bold)
  end
  key(386,277,82,36,status and "< Back" or "Exit")
end
local function slotScreen()
  local s=ui.slots
  local pair=backupSlot(s.pair)
  if demo.active then top(s.restore and "Restore" or "Back up","DEMO   /   "..pair)
  else top(s.restore and "Restore from SD" or "Back up to SD",string.sub(fc.uid,17).." / "..pair) end
  for i,name in ipairs(slotNames) do
    local y=60+48*(i-1)
    local hot,selectable=s.index==i,s.restore or i>2
    local ready,bad=s.state[i]=="ready",s.state[i]=="bad"
    local face=hot and accent or selectable and card or blend(bg,card,.54)
    local ink=hot and on or selectable and fg or sub
    local mark=hot and on or selectable and accent or sub
    panel(10,y,460,44,radius,face)
    if i==1 then
      dot(34,y+18,7,mark)
      dot(34,y+18,4,face)
      panel(25,y+19,18,13,3,mark)
      box(33,y+23,3,5,face)
    elseif i==2 then
      dot(34,y+22,10,mark)
      dot(34,y+22,8,face)
      box(33,y+16,2,7,mark)
      box(33,y+21,6,2,mark)
    else
      box(27,y+13,14,19,mark)
      for n=0,4 do box(33-n,y+28+n,2+2*n,1,face) end
    end
    label(56,y+11,name,ink,bold)
    local hint=i==1 and "Auto  /  Before first save" or i==2 and "Auto  /  Before last save"
      or s.restore and "Manual backup" or (ready or bad) and "Replace backup" or "Save here"
    label(160,y+14,hint,hot and on or sub,small)
    local status=bad and "Check SD" or ready and "Saved" or "Empty"
    local tint=hot and on or ready and accent or bad and second or sub
    panel(348,y+9,84,26,math.min(radius,10),blend(face,tint,.14))
    centered(390,y+14,status,tint,small)
    if selectable then centered(451,y+11,">",ink,bold) end
  end
  centered(240,300,s.restore and "<    PAGE   /   Browse profiles   /   Active "..fc.slot.."    >"
    or "All available settings   /   Active profile",s.restore and accent or sub,small)
end
local function dialogScreen()
  local d=ui.dialog
  lcd.clear(rgb(bg))
  if d.alert then
    local red,white=0xBD243B,0xFFFFFF
    panel(12,12,456,48,radius,red)
    dot(39,36,14,white)
    box(37,27,4,11,red)
    dot(39,43,2,red)
    label(65,20,d.title,white,mid)
    panel(12,76,456,56,radius,card)
    local reason=d.lines[1]
    local font=lcd.sizeText(reason,mid)<=424 and mid or bold
    label(27,font==mid and 88 or 93,reason,fg,font)
    for i=2,#d.lines do
      local s=d.lines[i]
      label(25,149+(i-2)*35,s,i==2 and fg or sub,lcd.sizeText(s,bold)<=432 and bold or small)
    end
    key(10,267,460,45,d.back==listing and "Back to edits" or
      d.back==showSlots and "Back to slots" or "Back to home",true)
    return
  end
  panel(12,12,456,48,radius,accent)
  label(26,20,fit(d.title,425,mid),on,mid)
  local n=math.ceil(#d.lines/5)
  for i=1,5 do
    local s=d.lines[5*(d.page-1)+i]
    local y=77+(i-1)*35
    if type(s)=="table" then
      panel(13,y-5,454,31,6,card)
      label(24,y,fit(s[1],177,bold),fg,bold)
      right(315,y+2,"Orig "..s[2],sub,small)
      centered(333,y,">",sub,bold)
      right(454,y,s[3],accent,bold)
    elseif s then label(24,y,fit(s,434,bold),i==1 and second or fg,bold) end
  end
  if n>1 then
    key(10,267,46,45,"<",false,d.page==1)
    centered(91,279,d.page.."/"..n,sub,small)
    key(126,267,46,45,">",false,d.page==n)
  end
  if d.go then
    local x=n>1 and 183 or 10
    key(x,267,231-floor(x/2),45,"Cancel",d.option==1)
    x=x+240-floor(x/2)
    key(x,267,470-x,45,d.page<n and "Next" or d.yes,d.option==2)
  else
    key(10,267,460,45,"OK",true)
  end
end
draw=function()
  pick()
  if ui.view=="home" and ui.more then desk.more()
  elseif ui.view=="home" then headData() render[style]()
  elseif ui.view=="flight" or ui.view=="status" then flight()
  elseif ui.view=="slots" then slotScreen()
  elseif ui.view=="list" then desk.draw()
  elseif ui.view=="edit" then desk.detail()
  elseif ui.view=="position" then desk.position()
  elseif ui.view=="dialog" then dialogScreen()
  elseif ui.view=="busy" and ui.preview then
    desk.draw()
    box(0,252,480,68,bg)
    panel(10,261,331,50,radius,card)
    label(21,265,"PREVIEW   /   READ ONLY",second,small)
    label(21,283,demo.active and "DEMO   /   Nova 5" or "Checking live values...",fg,bold)
    key(350,261,120,50,"Cancel")
  elseif ui.view=="busy" then
    lcd.clear(rgb(bg))
    centered(240,104,demo.active and "DEMO   /   Nova 5" or ui.note,fg,mid)
    panel(100,156,280,6,3,edge)
    if ui.progress then
      panel(100,156,35*ui.progress,6,3,accent)
      centered(240,182,"Initial sync   /   "..ui.progress.." of 8",sub,bold)
    elseif ui.readGroup then
      panel(100,156,floor(280*ui.readGroup/#group),6,3,accent)
      centered(240,182,"Settings   /   "..ui.readGroup.." of "..#group,sub,bold)
    else
      panel(100+floor(getTime()/2)%211,156,70,6,3,accent)
      centered(240,182,demo.active and "Virtual aircraft" or fc.writing and "Keep power on. Do not arm." or "MSP   /   CRSF",sub,bold)
    end
    if not fc.writing then key(145,257,190,48,"Cancel") end
  end
end

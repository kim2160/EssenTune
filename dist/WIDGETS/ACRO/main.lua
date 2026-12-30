local tele={}
-- EdgeTX returns physical units. Use CRSF id + instance even when a user renames a sensor.
do
  local keys={
    [0x2100]={"fm",UNIT_TEXT},[0x0800]={"v",UNIT_VOLTS},[0x0801]={"amps",UNIT_AMPS},
    [0x0802]={"mah",UNIT_MAH},[0x1400]={"rssi",UNIT_DBM},[0x1401]={"rssi2",UNIT_DBM},
    [0x1402]={"lq",UNIT_PERCENT},[0x1403]={"snr",UNIT_DB},[0x1406]={"mw",UNIT_MILLIWATTS},
    [0x0202]={"speed",UNIT_KMH},[0x0204]={"gpsalt",UNIT_METERS},[0x0205]={"sats",UNIT_RAW},
    [0x0900]={"alt",UNIT_METERS},[0x0700]={"vspeed",UNIT_METERS_PER_SECOND}
  }
  local modes={ACRO=true,AIR=true,STAB=true,HOR=true,MANU=true,RTH=true,
    ANGL=true,PASS=true,ALTH=true,POSH=true,CHIR=true}
  local refs,last,stable,lastScan,linked
  function tele.discover()
    refs,last,stable,lastScan={},{},nil,getTime()
    tele.hasFM=false
    for _,k in pairs(keys) do tele[k[1]]=nil end
    if not model.getSensor or not getSourceValue then return end
    for i=0,(MAX_SENSORS or 60)-1 do
      local s=model.getSensor(i)
      if s and s.type==0 and s.id and s.instance then
        local spec=keys[s.id*256+s.instance]
        if spec and s.unit==spec[2] and not refs[spec[1]] then
          local info=getFieldInfo("telem"..(i+1))
          if info then refs[spec[1]]=info.id end
        end
      end
    end
    tele.hasFM=refs.fm~=nil
  end
  function tele.update(now)
    local link=getRSSI and getRSSI()>0
    if now<lastScan or (not refs.fm and (now-lastScan>300 or (link and not linked))) then tele.discover() end
    linked=link
    for k,id in pairs(refs) do
      local v,valid,fresh
      if link then v,valid,fresh=getSourceValue(id) end
      if k=="fm" and type(v)=="string" and v~="" then tele.seenFM=true end
      if not valid or type(v)~=(k=="fm" and "string" or "number") then
        last[k]=nil
      elseif fresh then last[k]=now end
      local age=last[k] and now-last[k]
      if age and age>=0 and age<=(k=="fm" and 135 or 180) then tele[k]=v else tele[k]=nil end
    end
    local f=tele.fm or ""
    -- Since API 1.47 CRSF also marks disarmed modes with ! (arming
    -- disabled) or ? (GPS Rescue unavailable). STATUS_EX remains mandatory.
    local m,mark=string.match(f,"^([A-Z]+)([*!?]?)$")
    tele.extended=mark=="!" or mark=="?"
    local state="NO FM"
    if not link or tele.lq==0 then state="NO LINK"
    elseif string.match(f,"^!FS![*!?]?$") then state="FAILSAFE"
    elseif m and (modes[m] or (m=="WAIT" and mark=="*")) then
      state=mark=="" and "ARMED" or "DISARMED"
    elseif f~="" then state="UNKNOWN" end
    if state=="DISARMED" then stable=stable or now else stable=nil end
    tele.mode=m or "--"
    tele.state=state
    tele.safe=stable~=nil and now-stable>=35
    tele.recent=tele.safe and last.fm and now-last.fm<=75
  end
end

-- Passive CRSF view. Coordinates are local to the widget's clipping zone.
-- SPDX-License-Identifier: GPL-3.0-only
-- EssenTune | https://github.com/kim2160/EssenTune
local rgb,fill,floor = lcd.RGB,lcd.drawFilledRectangle,math.floor
local bg,card,fg,hot = rgb(0x210C22),rgb(0x3C1733),rgb(0xFFFAF8),rgb(0xFF63AC)
local light,muted,rule = rgb(0xFFB9DC),rgb(0xDFBDD3),rgb(0x633550)
local function value(v,decimal)
  if v==nil then return "--" end
  return string.format(decimal and "%.1f" or "%.0f",v)
end
local function text(x,y,w,h,s,color,font,align)
  local sw,sh = lcd.sizeText(s,font)
  if sw>w or sh>h then
    font=SMLSIZE
    sw,sh=lcd.sizeText(s,font)
  end
  if sw>w or sh>h then
    font=TINSIZE
    sw,sh=lcd.sizeText(s,font)
  end
  if sw<=w and sh<=h then
    lcd.drawText(x+floor((w-sw)*(align or 0)),y+floor((h-sh)/2),s,color+font)
  end
end
local function panel(x,y,w,h,c)
  fill(x,y+4,w,h-8,c)
  fill(x+1,y+2,w-2,h-4,c)
  fill(x+2,y+1,w-4,h-2,c)
  fill(x+4,y,w-8,h,c)
end
local function hero(x,y,w,h,voltage)
  local c=voltage and hot or light
  local pad=w>=150 and 13 or 7
  panel(x,y,w,h,card)
  local offset=0
  if w>=150 and h>=53 then
    local px,py=x+pad,y+floor(h*.23)
    if voltage then
      lcd.drawRectangle(px,py-5,18,11,c,1)
      fill(px+19,py-2,2,5,c)
      if tele.v then fill(px+2,py-3,10,7,c) end
    else
      for i=0,3 do
        fill(px+5*i,py+3-3*i,3,3+3*i,tele.lq and tele.lq>i*25 and c or rule)
      end
    end
    offset=28
  end
  local title=voltage and (w<96 and "BATT" or "VOLTAGE") or (w<150 and "LQ" or "LINK QUALITY")
  local top=floor(h*.42)
  text(x+pad+offset,y+2,w-2*pad-offset,top,title,muted,SMLSIZE)
  local n=voltage and value(tele.v,true) or value(tele.lq)
  local big=w>=142 and h>=70
  local unit=voltage and "V" or "%"
  if w<125 then n=n..unit end
  text(x+pad,y+top-1,w-2*pad-(w>=125 and 26 or 0),h-top,n,fg,
    big and DBLSIZE or (w>=95 and h>=50 and MIDSIZE or BOLD))
  if w>=125 then
    text(x+w-pad-26,y+top-1,26,h-top,unit,c,big and MIDSIZE or BOLD,1)
  end
end
local function stat(x,y,w,h,label,n,unit)
  local pad=math.min(12,floor(w/14))
  local top=floor(h*.40)
  text(x+pad,y,w-pad*2,top,label,muted,SMLSIZE)
  local unitW=lcd.sizeText(unit,SMLSIZE)
  text(x+pad,y+top-1,w-2*pad-unitW-4,h-top,n,fg,h>=49 and MIDSIZE or BOLD)
  text(x+pad,y+top-1,w-pad*2,h-top,unit,light,SMLSIZE,1)
end
local function create(zone)
  tele.discover()
  return {zone=zone,name=model.getInfo().name}
end
local function refresh(widget,event)
  -- EdgeTX supplies a non-nil event only when the widget is fullscreen.
  local w,h=widget.zone.w,widget.zone.h
  if event~=nil then w,h=LCD_W,LCD_H end
  if w<1 or h<1 then return end
  tele.update(getTime())
  fill(0,0,w,h,bg)
  local state=tele.state
  local alert=state=="FAILSAFE" or state=="NO LINK"
  local statusColor=alert and rgb(0xFF845E) or state=="ARMED" and hot or light
  if w<158 or h<82 then
    local n=value(tele.v,true).."V   "..value(tele.lq).."%"
    if h>=38 then
      text(0,0,w,floor(h/2),state,statusColor,BOLD,.5)
      text(0,floor(h/2),w,floor(h/2),n,fg,BOLD,.5)
    elseif w>=164 then
      text(0,0,w,h,state.."    "..n,statusColor,BOLD,.5)
    else
      text(0,0,w,h,state,statusColor,SMLSIZE,.5)
    end
    return
  end

  local wide=w>=345 or LCD_W==320 and w>=310
  local roomy=wide and h>=212
  local pad=roomy and 10 or 5
  local gap=roomy and 8 or 4
  local top=roomy and math.min(70,floor(h*.22)) or math.min(40,floor(h*.32))
  local badge=roomy and 123 or 88
  local bH=math.min(40,top-6)
  local bx=w-pad-badge
  panel(bx,floor((top-bH)/2),badge,bH,statusColor)
  text(bx,0,badge,top,state,bg,roomy and MIDSIZE or BOLD,.5)
  local brand=roomy and h>=268
  local name=wide and widget.name or tele.mode
  if not name or name=="" then name="Telemetry" end
  fill(pad,7,3,top-14,hot)
  text(pad+10,brand and 3 or 0,bx-pad-12,brand and top-23 or top,name,fg,roomy and MIDSIZE or BOLD)
  if brand then text(pad+11,top-23,bx-pad-12,18,"CRSF   /   "..tele.mode,muted,SMLSIZE) end

  local hw=floor((w-2*pad-gap)/2)
  local available=h-top-pad
  local cols=wide and 3 or 2
  local foot=roomy and math.min(38,floor(h*.135)) or 0
  local area=available-(foot>0 and foot+gap or 0)
  local rows=math.min(wide and 2 or 3,math.max(0,floor((area-48)/42)))
  local hh=math.min(area-rows*42,math.max(50,floor(area*.43)))
  if rows==0 then hh=area end
  hero(pad,top,hw,hh,true)
  hero(w-pad-hw,top,hw,hh,false)
  if rows>0 then
    local sh,sw=floor((area-hh)/rows),floor((w-2*pad)/cols)
    local function metric(i,label,v,u,dec)
      if i>rows*cols then return end
      local x=pad+((i-1)%cols)*sw
      local row=floor((i-1)/cols)
      local y=top+hh+sh*row
      if row>0 then fill(x+5,y,sw-10,1,rule) end
      stat(x,y+2,sw,sh-2,label,value(v,dec),u)
    end
    local rx=tele.rssi
    metric(1,"Current",tele.amps,"A",true)
    metric(2,"Used",tele.mah,"mAh")
    metric(3,"RX RSSI 1",rx and rx~=0 and -math.abs(rx) or nil,"dBm")
    metric(4,"TX power",tele.mw,"mW")
    metric(5,"RX SNR",tele.snr,"dB")
    metric(6,tele.alt and "Baro alt" or "GPS alt",tele.alt or tele.gpsalt,"m",true)
  end
  if foot>0 then
    local y=h-pad-foot
    panel(pad,y,w-2*pad,foot,card)
    if alert or state=="NO FM" or state=="UNKNOWN" then
      local msg=state=="NO LINK" and "Waiting for CRSF telemetry" or
        state=="NO FM" and "Check FM in Discover new sensors" or
        state=="FAILSAFE" and "Failsafe detected" or "Flight status unknown"
      text(pad,y,w-2*pad,foot,msg,fg,BOLD,.5)
    else
      local col=floor((w-2*pad)/3)
      for i=1,2 do fill(pad+i*col,y+7,1,foot-14,rule) end
      text(pad,y,col,foot,brand and "GPS" or tele.mode,light,BOLD,.5)
      text(pad+col,y,col,foot,value(tele.sats).." sats",fg,BOLD,.5)
      text(pad+2*col,y,col,foot,value(tele.speed).." km/h",fg,BOLD,.5)
    end
  end
end
-- Model files persist the internal widget name. Translate only its display label.
local function translate(key)
  if key=="ACRO" then return "EssenTune" end
  return key
end
return {name="ACRO",translate=translate,options={},create=create,refresh=refresh}

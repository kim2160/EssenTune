-- toolName = TNS|Betaflight Tuner|TNE
-- SPDX-License-Identifier: GPL-3.0-only
-- Betaflight Tuner by kim2160. Independent color UI based on the Betaflight
-- TX Lua Scripts 1.8.0 project and Betaflight 4.5.1. See NOTICE.md.
-- https://github.com/kim2160/edgetx_betaflight_tuner_colorlcd
local LOGO = "ACRO"  -- Default only. Choose any four A-Z letters in Appearance.
local THEME = 11     -- Pick 1 to 14. Use PAGE or tap the logo to cycle.

-- EdgeTX color radios / CRSF - Betaflight 4.5.x. Remove props for setup.
-- Flight view is passive. Standalone tools pause Lua mixer/function scripts.
-- 01 Pulse  02 Swiss  03 Apex  04 Orbit  05 Terrain
-- 06 Blueprint  07 Sorbet  08 Alloy  09 Dusk  10 Black Dial
-- 11 Hot Pink  12 V-Fin  13 Brick  14 Violet Sync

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

local rgb, fill, drawText = lcd.RGB, lcd.drawFilledRectangle, lcd.drawText
local floor, sin, cos, sqrt = math.floor, math.sin, math.cos, math.sqrt
local small,bold,mid,tiny=SMLSIZE,BOLD,MIDSIZE,TINSIZE
-- Keep the visual order separate from the MSP codec ids. Status is local.
local menu={
  {"Status","status",0}, {"Profiles","profiles",7},
  {"Rates","rates",2},   {"Tuning","tuning",3},
  {"VTX","vtx",6},       {"OSD","osd",5},
  {"PIDs","pid",1},      {"Filters","filter",4},
  {"Back up","copy",9},  {"Restore","restore",10}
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
  local refs,last,stable,lastScan
  function tele.discover()
    refs,last,stable,lastScan={},{},nil,getTime()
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
  end
  function tele.update(now)
    if now<lastScan or (not refs.fm and now-lastScan>300) then tele.discover() end
    local link=getRSSI and getRSSI()>0
    for k,id in pairs(refs) do
      local v,valid,fresh
      if link then v,valid,fresh=getSourceValue(id) end
      if not valid or type(v)~=(k=="fm" and "string" or "number") then
        last[k]=nil
      elseif fresh then last[k]=now end
      local age=last[k] and now-last[k]
      if age and age>=0 and age<=(k=="fm" and 135 or 180) then tele[k]=v else tele[k]=nil end
    end
    local f=tele.fm or ""
    local m,mark=string.match(f,"^([A-Z]+)([*]?)$")
    local state="NO FM"
    if not link or tele.lq==0 then state="NO LINK"
    elseif f=="!FS!" or f=="!FS!*" then state="FAILSAFE"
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

-- MSPv1 over CRSF. One transaction at a time, with no automatic retransmits.
local bus = {}
do
  local FC, RADIO = 0xC8, 0xEA
  local REQ, RESP, WRITE = 0x7A, 0x7B, 0x7C
  local seq, pending = 0, nil

  function bus.busy() return pending ~= nil end
  function bus.reset() pending = nil end

  local function byte(n)
    return type(n) == "number" and n >= 0 and n <= 255 and n % 1 == 0
  end

  -- nil means a read. An empty table is a write with zero data (EEPROM).
  function bus.send(cmd, payload)
    if pending or not byte(cmd) or (payload ~= nil and type(payload) ~= "table") then
      return false
    end
    local n = payload and #payload or 0
    if n > 192 then return false end -- BF 4.5.1 MSP_TLM_INBUF_SIZE
    if payload then
      for k in pairs(payload) do
        if not byte(k) or k < 1 or k > n then return false end
      end
    end
    local body, xor = {n, cmd}, bit32.bxor(n, cmd)
    for i = 1, n do
      local v = payload[i]
      if not byte(v) then return false end
      body[i+2], xor = v, bit32.bxor(xor, v)
    end
    body[n+3] = xor -- match the Betaflight TX Lua request framing
    pending = {cmd=cmd, kind=payload and WRITE or REQ, body=body, pos=1}
    return true
  end

  local function finish(data, err)
    local cmd = pending.cmd
    pending = nil
    return cmd, data, err
  end

  -- EdgeTX verifies and strips the outer CRC. BF's MSPv1 responses have
  -- no inner XOR. Count the declared bytes only, ignoring final padding.
  local function receive(p, d, now)
    local h = d[3]
    if not byte(h) or #d > 60 then return finish(nil, "MSP frame") end
    if bit32.band(h, 0x60) ~= 0x20 then return end
    local i, s = 4, h % 16
    if bit32.btest(h, 0x10) then
      if not byte(d[4]) or not byte(d[5]) then return finish(nil, "MSP header") end
      if d[5] ~= p.cmd then return end
      if p.rx then return finish(nil, "MSP restart") end
      p.rx, p.size, i = {}, d[4], 6
      if p.size == 255 then -- MSPv1 jumbo reply
        if not byte(d[6]) or not byte(d[7]) then return finish(nil, "MSP length") end
        p.size, i = d[6] + 256*d[7], 8
        if p.size < 255 or p.size > 320 then return finish(nil, "MSP length") end
      end
    elseif not p.rx then
      return -- continuation of an old reply
    elseif s ~= p.nextSeq then
      return finish(nil, "MSP sequence")
    end
    if h >= 128 then return finish(nil, "FC rejected") end
    if i > #d and #p.rx < p.size then return finish(nil, "MSP short") end
    for j = i, math.min(#d, i + p.size - #p.rx - 1) do
      if not byte(d[j]) then return finish(nil, "MSP byte") end
      p.rx[#p.rx+1] = d[j]
    end
    if #p.rx == p.size then return finish(p.rx) end
    p.nextSeq, p.last = (s+1) % 16, now
  end

  function bus.tick(now)
    local p = pending
    if not p then return end
    if not crossfireTelemetryPush or not crossfireTelemetryPop then
      return finish(nil, "No CRSF")
    end
    p.last = p.last or now
    if now - p.last >= 200 or now < p.last then
      return finish(nil, p.rx and "Incomplete MSP reply" or "MSP timeout")
    end

    -- Drain stale responses before starting, then wait until the whole
    -- request is queued. Limit work per radio frame, even on a noisy bus.
    if p.pos == 1 or not p.body then
      for k = 1, 6 do
        local kind, d = crossfireTelemetryPop()
        if not kind then break end
        if not p.body and kind == RESP and type(d) == "table"
            and d[1] == RADIO and d[2] == FC then
          local cmd, data, err = receive(p, d, now)
          if cmd then return cmd, data, err end
        end
        if k == 6 then return end
      end
    end
    if not p.body then return end
    local frame = {FC, RADIO, (p.pos == 1 and 0x30 or 0x20) + seq}
    local stop = math.min(p.pos + 6, #p.body)
    for i = p.pos, stop do frame[#frame+1] = p.body[i] end
    local queued = crossfireTelemetryPush(p.kind, frame)
    if queued == nil then return finish(nil, "No CRSF") end
    if queued then
      seq, p.pos, p.last = (seq+1) % 16, stop+1, now
      if stop == #p.body then p.body = nil end
    end
  end
end

-- Betaflight 4.5 / MSP API 1.46 only. Offsets below are one-based.
-- Wire format: betaflight/4.5.1 src/main/msp/msp.c. Exposed controls are
-- a subset of betaflight-tx-lua-scripts/1.8.0 src/SCRIPTS/BF/PAGES.
local pages = {}
do
  local floor = math.floor
  local axes = {"Roll", "Pitch", "Yaw"}
  local toggle = {[0]="Off","On"}
  local function uint(n,max)
    return type(n)=="number" and n>=0 and n<=max and n%1==0
  end
  local function bytes(raw,size)
    if type(raw)~="table" or (size and #raw~=size) or #raw>320 then return false end
    for i=1,#raw do if not uint(raw[i],255) then return false end end
    return true
  end
  local function u16(r,i) return r[i]+256*r[i+1] end

  -- Derive offsets, limits and locks again from the original FC reply on save.
  -- For symmetric SET commands, patch a copy so untouched bytes survive.
  local function page(name,read,write,size,define,pack)
    local p={name=name,read=read,write=write,reboot=false}
    function p.decode(r)
      if not bytes(r,size) then return nil,"Invalid MSP reply" end
      local fields={}
      local function add(label,pos,lo,hi,opts)
        local f=opts or {}
        f.name,f.pos,f.min,f.max=label,pos,lo,hi
        f.step,f.scale=f.step or 1,f.scale or 1
        if f.value==nil then f.value=f.word and u16(r,pos) or r[pos] end
        if f.value<lo or f.value>hi then f.locked=true end
        fields[#fields+1]=f
      end
      local err=define(r,add)
      if err then return nil,err end
      return fields
    end
    function p.encode(r,edits)
      local original,err=p.decode(r)
      if not original then return nil,err end
      if type(edits)~="table" or #edits~=#original then return nil,"Invalid edit" end
      local out,changed={},nil
      for i=1,#r do out[i]=r[i] end
      for i,f in ipairs(original) do
        local v=type(edits[i])=="table" and edits[i].value
        if v~=f.value then
          if f.locked then return nil,"Read only: "..f.name end
          if not uint(v,f.max) or v<f.min or (f.choices and not f.choices[v]) then
            return nil,"Out of range: "..f.name
          end
          if p.single and changed then return nil,"Change one item per save" end
          changed=i
          if not p.single then
            out[f.pos]=v%256
            if f.word then out[f.pos+1]=floor(v/256) end
          end
        end
      end
      if pack then return pack(out,edits,changed,original) end
      return out
    end
    return p
  end

  pages[1]=page("PIDs",112,202,15,function(r,add)
    for i,axis in ipairs(axes) do
      add(axis.." P",3*i-2,0,250)
      add(axis.." I",3*i-1,0,250)
      add(axis.." D max",3*i,0,250)
    end
    -- LEVEL and MAG are part of the payload but not editable here.
  end)
  pages[1].checkD=function(pid,advanced)
    if not bytes(pid,15) or not bytes(advanced,61) then return nil,"Check PID and D min" end
    for i,axis in ipairs(axes) do
      if advanced[39+i]>pid[3*i] then return nil,axis.." D min exceeds D max" end
    end
    return true
  end

  -- Rates type is fixed. Changing it would also require changing all nine
  -- rate coefficients and their units. A scale of 0.1 means 10 deg/s per byte.
  local rates={[0]="Betaflight","RaceFlight","KISS","Actual","Quick"}
  pages[2]=page("Rates",111,204,23,function(r,add)
    local t=r[23]
    if not rates[t] then return "Unknown rate type" end
    local rf,actual,quick=t==1,t==3,t==4
    local center={1,13,12}
    local expo={2,14,11}
    local speed=actual or rf
    local maximum=actual or quick
    add("Rate type",23,0,4,{locked=true,choices=rates})
    for i,axis in ipairs(axes) do
      add(axis..(actual and " center" or rf and " rate" or " RC rate"),
          center[i],t==0 and 0 or 1,speed and 200 or 255,
          {scale=speed and 0.1 or 100,unit=speed and "deg/s" or nil})
      add(axis..(maximum and " max" or rf and " Acro+" or t==2 and " rate" or " super"),
          2+i,0,maximum and 200 or t==2 and 99 or 100,
          {scale=maximum and 0.1 or rf and 1 or 100,unit=maximum and "deg/s" or nil})
      add(axis..(t==2 and " curve" or " expo"),expo[i],0,100,{scale=rf and 1 or 100})
    end
    add("Throttle mid",7,0,100,{scale=100})
    add("Throttle expo",8,0,100,{scale=100})
    add("Throttle limit",15,0,2,{choices={[0]="Off","Scale","Clip"}})
    add("Limit percent",16,25,100,{unit="%"})
  end)

  -- Writing 141 recalculates all enabled groups. The caller must validate
  -- the current slider state (145) before committing to avoid losing manual edits.
  pages[3]=page("Tuning",140,141,53,function(r,add)
    if r[1]>2 or r[18]>1 or r[36]>1 then return "Unknown slider mode" end
    add("PID tuning",1,0,2,{choices={[0]="Off","RP","RPY"}})
    local labels={"Master","Pitch / Roll D","I gain","D gain","P and I gain",
                  "D max","Feedforward","Pitch / Roll PI + FF"}
    for i,label in ipairs(labels) do add(label,i+1,0,200,{scale=100,step=5}) end
    add("Gyro tuning",36,0,1,{choices=toggle})
    add("Gyro multiplier",37,10,200,{scale=100,step=5})
    add("D-term tuning",18,0,1,{choices=toggle})
    add("D-term multiplier",19,10,200,{scale=100,step=5})
  end)
  pages[3].validate=145

  local filterType={[0]="PT1","Biquad","PT2","PT3"}
  pages[4]=page("Filters",92,93,49,function(r,add)
    local function hz(label,pos,hi,lo)
      add(label,pos,lo or 0,hi or 1000,{word=true,unit="Hz"})
    end
    local function lpf(label,pos,kind)
      hz(label,pos)
      add(label.." type",kind,0,3,{choices=filterType})
    end
    lpf("Gyro LPF 1",21,25)
    lpf("Gyro LPF 2",23,26)
    lpf("D-term LPF 1",2,18)
    lpf("D-term LPF 2",27,29)
    hz("Yaw lowpass",4,500)
    -- API 1.46 always carries these four words, including when disabled.
    -- Keep their positions stable across SET, readback and old SD snapshots.
    hz("Gyro dynamic min",30)
    hz("Gyro dynamic max",32)
    hz("D-term dynamic min",34)
    hz("D-term dynamic max",36)
    hz("Gyro notch 1",6)
    hz("Notch 1 cutoff",8)
    hz("Gyro notch 2",14)
    hz("Notch 2 cutoff",16)
    hz("D-term notch",10)
    hz("D-term cutoff",12)
    if u16(r,40)>0 then
      add("Dyn notch count",49,0,5)
      add("Dyn notch Q",40,1,1000,{word=true})
      hz("Dyn notch min",42,250,60)
      hz("Dyn notch max",46,1000,200)
    end
    if r[45]>0 then
      add("RPM harmonics",44,0,3)
      add("RPM minimum",45,50,200,{unit="Hz"})
    end
  end,function(out)
    for _,pos in ipairs({6,10,14}) do
      local center,cutoff=u16(out,pos),u16(out,pos+2)
      if center>0 and cutoff>=center then return nil,"Cutoff must be below notch" end
    end
    if u16(out,30)>u16(out,32) or u16(out,34)>u16(out,36)
        or u16(out,42)>u16(out,46) then return nil,"Check filter min and max" end
    out[1]=out[21] -- legacy 8-bit gyro LPF 1 mirror
    return out
  end)

  -- SD OSD profile visibility. Keep the existing position and type bits.
  -- MSP_SET_OSD_CONFIG updates just one element, addressed from zero.
  local osdItems={{1,"Battery"},{22,"Cell voltage"},{46,"Link quality"},
    {55,"RSSI dBm"},{7,"Flight mode"},{8,"Craft name"},{5,"Timer 1"},
    {6,"Timer 2"},{9,"Throttle"},{10,"VTX channel"},{11,"Current"},
    {12,"mAh used"},{2,"Crosshairs"},{3,"Horizon"},{20,"PID / rate"},
    {14,"GPS satellites"},{15,"Altitude"},{31,"Home distance"}}
  local visible={[0]="Off","P1","P2","P1 + P2","P3","P1 + P3","P2 + P3","All"}
  pages[5]=page("OSD",84,85,nil,function(r,add)
    if #r<10 or r[1]%2==0 or r[2]>2 then return "SD OSD unavailable" end
    local stats=11+2*r[8]
    if not r[stats] then return "Missing OSD positions" end
    local timers=stats+1+r[stats]
    if not r[timers] then return "Missing OSD stats" end
    local profiles=timers+1+2*r[timers]+7
    local count=r[profiles]
    if profiles+6~=#r or (count~=1 and count~=3) or r[8]<56 then
      return "Invalid OSD config"
    end
    local mask=count==1 and 2 or 8
    for _,item in ipairs(osdItems) do
      local pos=11+2*item[1]
      add(item[2],pos,0,mask-1,{choices=count==1 and toggle or visible,
          value=floor(u16(r,pos)/2048)%mask})
    end
  end,function(r,edits,i,original)
    if not i then return nil,"Select an OSD item" end
    local f=original[i]
    local value=u16(r,f.pos)+(edits[i].value-f.value)*2048
    return {osdItems[i][1],value%256,floor(value/256)}
  end)
  pages[5].single=true

  -- The FC owns the VTX table. Indices are not frequencies or mW.
  local vtxType={[1]="RTC6705",[3]="SmartAudio",[4]="Tramp",[5]="MSP",[255]="None"}
  pages[6]=page("VTX",88,89,15,function(r,add)
    local bands,channels,powers=r[13],r[14],r[15]
    if r[8]~=1 or not vtxType[r[1]] or r[1]==255 then return "VTX not ready" end
    if r[12]~=1 or bands>8 or channels>8 or powers>8
        or r[2]<1 or r[2]>bands or r[3]<1 or r[3]>channels
        or r[4]<1 or r[4]>powers or r[5]>1 then return "Check VTX table" end
    add("Band index",2,1,bands)
    add("Channel",3,1,channels)
    add("Power index",4,1,powers)
    add("Pit mode",5,0,1,{choices=toggle,locked=r[1]==1})
    add("Current freq",6,0,65535,{word=true,unit="MHz",locked=true})
    add("Protocol",1,0,255,{choices=vtxType,locked=true})
  end,function(out)
    -- The 4-byte form intentionally omits all VTX table modification fields.
    return {(out[2]-1)*8+out[3]-1,0,out[4],out[5]}
  end)

  pages[7]=page("Profiles",150,210,nil,function(r,add)
    -- 1.46 STATUS_EX ends with a variable flight-mode extension and CPU temp.
    if #r<24 or r[16]>15 or #r~=24+r[16] or r[14]<1 or r[14]>4
        or r[11]>=r[14] or r[15]>=4 then return "Invalid profile status" end
    add("PID profile",11,1,r[14],{value=r[11]+1})
    add("Rate profile",15,1,4,{value=r[15]+1})
  end,function(r,edits,i)
    if not i then return nil,"Select a profile" end
    if r[7]%2~=0 then return nil,"Disarm first" end
    return {(i==2 and 128 or 0)+edits[i].value-1}
  end)
  pages[7].single=true

  pages[8]=page("Advanced PID",94,95,61,function(r,add)
    for i,axis in ipairs(axes) do add(axis.." FF",31+2*i,0,2000,{word=true}) end
    for i,axis in ipairs(axes) do add(axis.." D min",39+i,0,250) end
    add("D min gain",43,0,100)
    add("D min advance",44,0,200)
    add("Anti-gravity",22,0,250,{word=true,scale=10})
    add("Angle limit",18,10,90,{unit="deg"})
    add("I-term rotation",26,0,1,{choices=toggle})
    add("TPA mode",58,0,1,{choices={[0]="PD","D"}})
    add("TPA rate",59,0,100,{scale=100})
    add("TPA breakpoint",60,750,2250,{word=true})
  end)
end

-- EdgeTX SD snapshots. The file stores MSP reply bytes, never executable Lua.
local backup = {}
do
  local dirName = "/ACRO"
  local pack, unpackData, byte = string.pack, string.unpack, string.byte
  local match, sub = string.match, string.sub
  -- Custom 1 retains the original ACRO1 filename and header for existing cards.
  -- Slot suffixes are also covered by the checksum, not just the filename.
  local suffix = {"_O","_P","","_2","_3"}
  local function keyFor(uid, version, slot, index)
    if not suffix[index] then return nil,"Invalid backup slot" end
    if type(uid) ~= "string" or #uid ~= 24 or not match(uid,"^[A-F0-9]+$")
      or match(uid,"^0+$") or match(uid,"^F+$") then return nil, "Invalid FC UID" end
    if type(version) ~= "string" or #version > 14 or not match(version,"^%d+%.%d+%.%d+$")
      or type(slot) ~= "string" or not match(slot,"^P%d%d?R%d%d?$") then
      return nil, "Invalid FC version or profile"
    end
    return uid .. "_" .. version .. "_" .. slot .. suffix[index]
  end

  -- Adler-32 covers the format, FC, firmware, profiles, revision and records.
  local function check(s, n)
    local a, b = 1, 0
    for i=1,n do
      a = (a + byte(s,i)) % 65521
      b = (b + a) % 65521
    end
    return pack("<I2I2", a, b)
  end

  local function encode(records)
    if type(records) ~= "table" then return end
    local ids = {}
    for id, data in pairs(records) do
      if #ids >= 12 or type(id) ~= "number" or id < 1 or id > 65535 or id % 1 ~= 0
        or type(data) ~= "table" or #data < 1 or #data > 320 then return end
      local n = 0
      for k,v in pairs(data) do
        if type(k) ~= "number" or k < 1 or k > #data or k % 1 ~= 0
          or type(v) ~= "number" or v < 0 or v > 255 or v % 1 ~= 0 then return end
        n = n + 1
      end
      if n ~= #data then return end
      ids[#ids+1] = id
    end
    if #ids == 0 then return end
    table.sort(ids)
    for i,id in ipairs(ids) do
      local data = records[id]
      ids[i] = pack("<I2I2", id, #data) .. string.char(table.unpack(data))
    end
    return string.char(#ids) .. table.concat(ids)
  end

  -- The entire largest valid file is under 4 KiB. Never trust a size from SD.
  local function read(path)
    local f = io.open(path, "r")
    -- An existing but unreadable file must never look like an empty Original.
    if not f then return fstat(path) and "" or nil end
    local s = io.read(f, 4097)
    io.close(f)
    return s or ""
  end

  local function parse(s, header, out)
    if not s or #s > 4096 or #s < #header+14 or sub(s,1,#header) ~= header then return end
    local last = #s-4
    if check(s,last) ~= sub(s,last+1) then return end
    local revision, count, pos = unpackData("<I4B", s, #header+1)
    if revision < 1 or revision > 2147483647 or count < 1 or count > 12 then return end
    local prev = 0
    for i=1,count do
      if pos+3 > last then return end
      local cmd,len = unpackData("<I2I2", s, pos)
      pos = pos+4
      if cmd <= prev or len < 1 or len > 320 or pos+len-1 > last then return end
      if out then out[cmd] = {byte(s,pos,pos+len-1)} end
      prev, pos = cmd, pos+len
    end
    if pos == last+1 then return revision end
  end

  -- Only expand the winning snapshot into Lua tables. The other copy stays
  -- untouched until the next save, including if the current write is torn.
  local function latest(key)
    local path = dirName .. "/" .. key
    local header = "ACRO1:" .. key .. ":"
    local a,b = read(path..".A"), read(path..".B")
    local ra,rb = parse(a,header) or 0, parse(b,header) or 0
    if ra > rb then return a,ra,path..".B",header,rb end
    return b or a,rb,path..".A",header,ra
  end

  local function writeVerified(path,s)
    local f = io.open(path,"w")
    if not f then return nil,"Cannot open backup" end
    local ok = io.write(f,s)
    io.close(f)
    if not ok or read(path) ~= s then return nil,"SD write not verified" end
    return true
  end

  local function prepare(records)
    local payload = encode(records)
    if not payload then return nil,"Invalid backup data" end
    local rc = mkdir(dirName)
    if rc ~= 0 and rc ~= 8 then return nil,"SD folder unavailable" end
    return payload
  end
  local function record(header,rev,payload)
    local s = header .. pack("<I4",rev) .. payload
    return s .. check(s,#s)
  end
  local function rotate(key,payload,expected)
    local s,rev,path,header = latest(key)
    if expected and expected ~= (s and rev or -1) then return nil,"Backup changed. Reopen slots." end
    if rev >= 2147483647 then return nil,"Backup limit reached" end
    return writeVerified(path,record(header,rev+1,payload))
  end
  function backup.state(uid,version,slot,index)
    local key = keyFor(uid,version,slot,index)
    if not key then return "bad" end
    local s,rev = latest(key)
    if not s then return "empty",-1 end
    return rev>0 and "ready" or "bad",rev
  end
  function backup.save(uid,version,slot,records,index,expected)
    if index~=3 and index~=4 and index~=5 then return nil,"Select a Custom slot" end
    local key,err = keyFor(uid,version,slot,index)
    if not key then return nil,err end
    local payload,why = prepare(records)
    if not payload then return nil,why end
    return rotate(key,payload,expected)
  end

  -- Only the pre-write guard may create Original or rotate Previous. Never
  -- rebuild an existing Original from today's FC values, even after SD damage.
  function backup.protect(uid,version,slot,records)
    local original,err = keyFor(uid,version,slot,1)
    if not original then return nil,err end
    local previous = keyFor(uid,version,slot,2)
    local payload,why = prepare(records)
    if not payload then return nil,why end
    local s,rev,path,header,other = latest(original)
    if rev==0 then
      if s or latest(previous) then return nil,"Original unavailable. Check SD." end
      s = record(header,1,payload)
      local ok,msg = writeVerified(path,s)
      if not ok then return nil,msg end
      path = dirName .. "/" .. original .. ".B"
    end
    if other==0 then
      -- Mirror the first snapshot, or repair ONLY a failed copy from its twin.
      local ok,msg = writeVerified(path,s)
      if not ok then return nil,msg end
    end
    return rotate(previous,payload)
  end

  function backup.load(uid, version, slot, index)
    local key,err = keyFor(uid,version,slot,index)
    if not key then return nil,err end
    local s,rev,_,header = latest(key)
    if not s then return nil,"No matching backup" end
    local records = {}
    if rev == 0 or not parse(s,header,records) then return nil,"Invalid backup file" end
    return records
  end
end

-- Non-blocking MSP controller. All configuration writes are initiated from
-- the review dialog. Never queue writes for a later disarm or reconnection.
local fc={}
local slotNames={"Original","Previous","Custom 1","Custom 2","Custom 3"}
local MSP_NAME=10
local function readName(data)
  if not data or #data==0 or #data>64 then return unnamed end
  local text=string.char(table.unpack(data))
  text=string.gsub(text,"%z.*$","")
  text=string.gsub(text,"%c"," ")
  return string.match(text,"^%s*(.-%S)%s*$") or unnamed
end
local function view(v)
  ui.view,dirty=v,true
end
local function home()
  ui.pageId=nil
  ui.appearance,ui.slots=nil,nil
  ui.adv,ui.layout,ui.groups,ui.targets=nil,nil,nil,nil
  ui.fields,ui.raw,ui.dialog,ui.edit,ui.index,ui.job=nil,nil,nil,nil,nil,nil
  view("home")
end
local function dialog(titleText,lines,action,yes,back)
  ui.dialog={title=titleText,lines=lines,go=action,yes=yes or "OK",back=back or home,option=1,page=1}
  view("dialog")
end
local function alert(titleText,lines,back)
  dialog(titleText,lines,nil,nil,back)
  ui.dialog.alert=true
end
local function listing()
  ui.dialog,ui.edit=nil,nil
  view("list")
end
local function waitFor(text)
  ui.note=text
  view("busy")
end
local function valueText(f,n)
  local v=n or f.value
  if f.choices and f.choices[v] then return tostring(f.choices[v]) end
  local k=f.scale or 1
  local format=k==1000 and "%.3f" or k==100 and "%.2f" or k==10 and "%.1f" or "%g"
  return string.format(format,v/k)..(f.unit and " "..f.unit or "")
end
local function changed(fields)
  local n=0
  for _,f in ipairs(fields) do if f.value~=f.start then n=n+1 end end
  return n
end
local function remember(fields)
  for _,f in ipairs(fields) do f.start=f.value end
  return fields
end
local function summary(fields,lines)
  for _,f in ipairs(fields) do
    if f.value~=f.start then
      lines[#lines+1]={f.name,valueText(f,f.start),valueText(f)}
    end
  end
end
local function reject(reason)
  bus.reset()
  fc.next,fc.delay,fc.pending=nil,nil,nil
  local warn=fc.writing
  fc.writing=nil
  if warn then fc.uncertain,fc.lock=true,true end
  if warn then
    return alert("Check the aircraft",{reason or "Missing response",
      "A change may already be active.","Verify in Configurator before use.",
      "Writes locked until this tool closes."})
  end
  local hint="Check the FC and try again."
  if reason=="Aircraft ID changed" or reason=="Active profiles changed" then
    hint="Reconnect the correct FC and profile."
  elseif reason=="MSP timeout" or reason=="Incomplete MSP reply" or reason=="No CRSF" then
    hint="Check the telemetry link and FC power."
  elseif reason=="Manual tuning detected" then
    hint="Check slider settings in Configurator."
  end
  alert("Action stopped",{reason or "Missing response","No settings were sent.",hint})
end
local function request(cmd,cb,payload)
  if not tele.safe or (payload and not tele.recent) then return reject("Flight status expired") end
  if not bus.send(cmd,payload) then return reject("MSP request unavailable") end
  if payload then fc.writing=true end
  fc.next,fc.pending=cb,cmd
end
local function getUID(data)
  if #data~=12 then return end
  local uid=""
  for _,n in ipairs(data) do uid=uid..string.format("%02X",n) end
  if not string.match(uid,"^0+$") and not string.match(uid,"^F+$") then return uid end
end
local function checkUID(nextStep)
  request(160,function(data)
    if getUID(data)~=fc.uid then
      fc.ready=false
      ui.craftName=unnamed
      backupText="--"
      return reject("Aircraft ID changed")
    end
    nextStep()
  end)
end
local function status(data)
  if #data<24 or data[16]>15 or #data~=24+data[16] or data[14]<1 or data[14]>4 or data[11]>=data[14] or data[15]>=4 then return end
  return "P"..(data[11]+1).."R"..(data[15]+1)
end
-- MSP modes follow the order advertised by MSP_BOXIDS, not permanent IDs.
local function unsafe(data)
  if data[7]%2~=0 then return true end
  local bit=fc.failsafe
  if not bit then return false end
  local index=floor(bit/8)
  if index>=4+data[16] then return true end
  local value=data[index<4 and 7+index or 13+index]
  return floor(value/2^(bit%8))%2~=0
end
local function checkState(nextStep,expected)
  request(150,function(data)
    if not status(data) or unsafe(data) then
      fc.blocked=getTime()
      return
    end
    if status(data)~=(expected or fc.slot) then
      fc.ready=false
      backupText="--"
      return reject("Active profiles changed")
    end
    nextStep(data)
  end)
end
local function updateBackup()
  local state,rev,count,bad={},{},0,false
  for i=1,#slotNames do
    state[i],rev[i]=backup.state(fc.uid,fc.version,fc.slot,i)
    if state[i]=="ready" then count=count+1 end
    if state[i]=="bad" then bad=true end
  end
  backupText=bad and "Check SD" or count.." / 5 saved"
  return state,rev
end
local function showSlots()
  local s=ui.slots
  s.state,s.rev=updateBackup()
  if not s.index then
    s.index=s.restore and 1 or 3
    local preferred=s.restore and "ready" or "empty"
    for i=s.index,5 do
      if s.state[i]==preferred then s.index=i break end
    end
  end
  ui.dialog=nil
  view("slots")
end
local function sdFailure(why)
  updateBackup()
  local back=ui.fields and listing or ui.slots and showSlots or home
  alert("SD backup failed",{why,"No settings were sent.",
    "Check the SD card and free space.",
    ui.fields and "Your draft is still available." or "Check the selected slot before retrying."},back)
end
local function identify(nextStep)
  fc.ready=false
  ui.craftName=unnamed
  waitFor("Checking Betaflight")
  request(1,function(api)
    if #api~=3 or api[2]~=1 or api[3]~=46 then return reject("Requires MSP API 1.46") end
    request(2,function(id)
      if #id~=4 or string.char(id[1],id[2],id[3],id[4])~="BTFL" then return reject("Betaflight required") end
      request(3,function(ver)
        if #ver~=3 or ver[1]~=4 or ver[2]~=5 then return reject("Requires Betaflight 4.5.x") end
        fc.version="4.5."..ver[3]
        request(160,function(data)
          fc.uid=getUID(data)
          if not fc.uid then return reject("Invalid aircraft ID") end
          request(119,function(ids)
            if ids[1]~=0 then return reject("ARM flag unavailable") end
            fc.failsafe=nil
            for i,v in ipairs(ids) do if v==27 then fc.failsafe=i-1 end end
            request(150,function(d)
              fc.slot=status(d)
              if not fc.slot then return reject("Unknown flight status") end
              if unsafe(d) then fc.blocked=getTime() return end
              request(MSP_NAME,function(bytes)
                ui.craftName=readName(bytes)
                fc.ready=true
                updateBackup()
                nextStep()
              end)
            end)
          end)
        end)
      end)
    end)
  end)
end
-- Only settings with independently reproducible round trips are included.
-- Do not restore profiles, VTX, OSD or sliders as a side effect of this set.
local group={1,2,4,8}
local function collect(ids,cb)
  local data={}
  local function read(i)
    if not ids[i] then return cb(data) end
    local page=pages[ids[i]]
    waitFor("Reading "..page.name)
    request(page.read,function(raw)
      local fields,err=page.decode(raw)
      if not fields then return reject(err) end
      data[page.read]=raw
      read(i+1)
    end)
  end
  read(1)
end
local function snapshot(index,revision)
  collect(group,function(records)
    checkUID(function()
      checkState(function()
        local ok,err=backup.save(fc.uid,fc.version,fc.slot,records,index,revision)
        if not ok then return sdFailure(err) end
        updateBackup()
        dialog("Backup verified",{"Aircraft  "..string.sub(fc.uid,17).."    /    "..fc.slot,
          "PIDs, rates, filters and advanced PID",slotNames[index].." saved on the SD card."})
      end)
    end)
  end)
end
local function same(a,b)
  if not a or not b or #a~=#b then return false end
  for i=1,#a do if a[i]~=b[i] then return false end end
  return true
end
local function jobEntry(i,raw,fields)
  if changed(fields)==0 then return end
  local p=pages[i]
  local bytes,err=p.encode(raw,fields)
  if not bytes then return nil,err or "Unsupported setting" end
  return {id=i,p=p,bytes=bytes,fields=fields,raw=raw}
end
local function afterSlot(item)
  if item.id~=7 then return fc.slot end
  return "P"..item.fields[1].value.."R"..item.fields[2].value
end
local function checkReadback(job,index)
  local item=job[index]
  if not item then
    fc.writing=nil
    fc.uncertain=nil
    local reboot=false
    for _,j in ipairs(job) do if j.p.reboot then reboot=true end end
    if job[1].id==7 then
      fc.slot=afterSlot(job[1])
    end
    updateBackup()
    dialog("Saved and checked",{"Aircraft  "..string.sub(fc.uid,17).."    /    "..fc.slot,
       "The FC returned the requested values.",
       reboot and "Power cycle the FC before use." or "Settings verified."})
    return
  end
  waitFor("Verifying "..item.p.name)
  request(item.p.read,function(raw)
    local fields,err=item.p.decode(raw)
    if not fields then return reject(err) end
    for i,f in ipairs(item.fields) do
      if f.value~=f.start and (not fields[i] or fields[i].name~=f.name or fields[i].value~=f.value) then
        return reject("Mismatch: "..f.name)
      end
    end
    checkReadback(job,index+1)
  end)
end
local function apply(job,reviewed)
  if fc.lock then return reject("Writes locked. Check FC.") end
  local before
  local function sendNext(i)
    local item=job[i]
    waitFor(item and ("Applying "..item.p.name) or "Saving to the FC")
    checkUID(function()
      checkState(function()
        if item then
          -- Exactly once per confirmed job, after all comparisons and safety
          -- checks. This also makes a restore reversible, even from Previous.
          if i==1 then
            if not tele.recent then return reject("Flight status expired") end
            local ok,why=backup.protect(fc.uid,fc.version,fc.slot,before)
            before=nil
            if not ok then return sdFailure(why) end
          end
          request(item.p.write,function() sendNext(i+1) end,item.bytes)
        else
          request(250,function()
            fc.delay=getTime()+150
            fc.next=function()
              checkUID(function() checkState(function() checkReadback(job,1) end,afterSlot(job[1])) end)
            end
          end,{})
        end
      end,item and fc.slot or afterSlot(job[1]))
    end)
  end
  -- Re-read each edited page and check for concurrent edits before the first SET.
  local function preflight(i)
    local item=job[i]
    if item then
      local function validate(raw)
        if item.id~=7 and not same(raw,item.raw) then return reject("Values changed. Reload page.") end
        if item.p.validate then
          return request(item.p.validate,function(v)
            if v[1]~=1 or v[2]~=1 or v[3]~=1 then return reject("Manual tuning detected") end
            preflight(i+1)
          end)
        end
        preflight(i+1)
      end
      if before[item.p.read] then return validate(before[item.p.read]) end
      return request(item.p.read,validate)
    end
    local pid,adv
    for _,j in ipairs(job) do
      if j.id==1 then pid=j.bytes elseif j.id==8 then adv=j.bytes end
    end
    if pid or adv then
      local ok,why=pages[1].checkD(pid or before[112],adv or before[94])
      if not ok then return reject(why) end
    end
    sendNext(1)
  end
  waitFor("Preparing automatic backup")
  checkUID(function()
    checkState(function()
      collect(group,function(records)
        -- A restore review covers all four groups, including those that
        -- happened to match when its comparison was drawn.
        if reviewed then
          for cmd,bytes in pairs(reviewed) do
            if not same(records[cmd],bytes) then return reject("Values changed. Review again.") end
          end
        end
        before=records
        preflight(1)
      end)
    end)
  end)
end
local function review()
  local job={}
  local function add(i,raw,fields)
    local entry,err=jobEntry(i,raw,fields)
    if entry then job[#job+1]=entry end
    return err
  end
  local err
  local id=ui.pageId
  if id==1 then
    local basic,adv={},{}
    for i=1,9 do basic[i]=ui.fields[i] end
    for i=10,#ui.fields do adv[i-9]=ui.fields[i] end
    err=add(1,ui.raw,basic) or add(8,ui.adv,adv)
  else err=add(id,ui.raw,ui.fields) end
  if id==1 and not err then
    local pid,adv=ui.raw,ui.adv
    for _,item in ipairs(job) do
      if item.id==1 then pid=item.bytes else adv=item.bytes end
    end
    local ok,why=pages[1].checkD(pid,adv)
    if not ok then err=why end
  end
  if err or #job==0 then
    return alert("Check edits",{err or "Nothing changed.","No settings were sent.",
      "Review the highlighted edits and retry."},listing)
  end
  local msg={"Remove props. Keep ARM off."}
  if id==6 then msg[#msg+1]="Video may cut out immediately." end
  if id==3 then
    msg[#msg+1]="Sliders recalculate PID and filters."
    msg[#msg+1]="Slider positions are not backed up."
  elseif id==5 or id==6 or id==7 then
    msg[#msg+1]="Backup covers tuning values only."
  end
  summary(ui.fields,msg)
  dialog("Save "..pages[id].name.."?",msg,function() apply(job) end,"Save to FC",listing)
end
local function restore(index)
  local records,err=backup.load(fc.uid,fc.version,fc.slot,index)
  if not records then return reject(err) end
  collect(group,function(current)
    local job,msg={},{"Remove props. Keep ARM off.","FC  "..string.sub(fc.uid,17).."    /    "..fc.slot}
    for _,id in ipairs(group) do
      local p=pages[id]
      local raw=current[p.read]
      local old=records[p.read]
      if not old or #old~=#raw then return reject("Incomplete backup") end
      local saved=p.decode(old)
      local edit=remember(p.decode(raw))
      if not saved or #saved~=#edit then return reject("Incompatible backup") end
      for k,f in ipairs(edit) do
        local goal=saved[k]
        if goal.name~=f.name or (f.locked and f.value~=goal.value) then return reject("Different "..f.name) end
        if not f.locked then f.value=goal.value end
      end
      local entry,why=jobEntry(id,raw,edit)
      if why then return reject(why) end
      if entry then
        job[#job+1]=entry
        msg[#msg+1]=p.name.."   /   "..changed(edit)..(changed(edit)==1 and " change" or " changes")
        summary(edit,msg)
      end
    end
    if #job==0 then return dialog("Already matched",{"No changes needed.","The FC matches "..slotNames[index].."."},nil,nil,showSlots) end
    msg[#msg+1]="Current tuning will become Previous."
    dialog("Restore "..slotNames[index].."?",msg,function() apply(job,current) end,"Restore",showSlots)
  end)
end
function fc.chooseSlot(i)
  local s=ui.slots
  local state=s.state[i]
  if s.restore then
    if state~="ready" then
      local hint=i<3 and "Created automatically before saving." or "Use Back up to save a snapshot."
      if state=="bad" then
        return alert(slotNames[i].." unavailable",{"Backup verification failed.",
          "No settings were sent.","Check the SD card and backup files."},showSlots)
      end
      return dialog(slotNames[i].." is empty",{hint},nil,nil,showSlots)
    end
    waitFor("Checking aircraft")
    return checkUID(function() checkState(function() restore(i) end) end)
  end
  if i<3 or i>5 then return end
  local replace=state~="empty"
  local lines={"Aircraft  "..string.sub(fc.uid,17).."    /    "..fc.slot,
    "PIDs, rates, filters and advanced PID",
    replace and "This replaces the selected SD backup." or "Save current FC settings to this slot.",
    "Original and Previous stay unchanged."}
  dialog((replace and "Replace " or "Save to ")..slotNames[i].."?",lines,function()
    waitFor("Checking aircraft")
    checkUID(function() checkState(function() snapshot(i,s.rev[i]) end) end)
  end,replace and "Replace" or "Back up",showSlots)
end
function fc.open(slot)
  local i=menu[slot][3]
  focus=slot
  if i==0 then return view("status") end
  if fc.lock then
    return alert("Settings locked",{"A previous write could not be verified.",
      "Check the FC in Configurator.","Close this tool before trying again."})
  end
  ui.pageId=i
  local function openReady()
    if i==9 or i==10 then
      ui.slots={restore=i==10}
      return showSlots()
    end
    local p=pages[i]
    waitFor("Reading "..p.name)
    request(p.read,function(data)
      local fields,err=p.decode(data)
      if not fields or #fields==0 then return reject(err or "Page unavailable") end
      local function ready()
        ui.raw,ui.fields,ui.index,ui.first=data,remember(fields),1,1
        listing()
      end
      if i~=1 then return ready() end
      -- The FC keeps FF and D min in PID_ADVANCED, separate from P/I/D.
      request(94,function(advanced)
        local extra,reason=pages[8].decode(advanced)
        if not extra then return reject(reason) end
        ui.adv=advanced
        for k=1,#extra do fields[#fields+1]=extra[k] end
        ready()
      end)
    end)
  end
  if fc.ready then
    waitFor("Checking aircraft")
    checkUID(function() checkState(openReady) end)
  else identify(openReady) end
end
function fc.reset()
  bus.reset()
  if fc.writing then fc.uncertain,fc.lock=true,true end
  fc.ready,fc.pending,fc.next,fc.writing,fc.delay=false,nil,nil,nil,nil
  fc.uid,fc.slot=nil,nil
  backupText="--"
  home()
end
function fc.tick(now)
  if tele.state=="NO LINK" or tele.state=="NO FM" or tele.state=="UNKNOWN" then
    ui.craftName=unnamed
  end
  if fc.blocked and now-fc.blocked>=250 then fc.blocked=nil end
  if not tele.safe or fc.blocked then
    if ui.view~="flight" then fc.reset() view("flight") end
    return
  end
  if ui.view=="flight" then
    focus=1
    if fc.uncertain then
      fc.uncertain=nil
      return alert("Interrupted write",{"FC settings may be partially changed.",
        "Check in Configurator before use.","Writes locked until this tool closes."})
    end
    return identify(home)
  end
  if fc.writing and not tele.recent then return reject("Flight status expired") end
  if fc.delay then
    if now>=fc.delay then
      local done=fc.next
      fc.delay,fc.next=nil,nil
      done()
    end
    return
  end
  local cmd,data,err=bus.tick(now)
  if cmd then
    local cb=fc.next
    -- A missing display name never substitutes for a required identity or safety check.
    if (not data and cmd~=MSP_NAME) or cmd~=fc.pending or not cb then return reject(err or "Unexpected reply") end
    fc.next,fc.pending=nil,nil
    cb(data)
    if fc.blocked then fc.reset() view("flight") end
  end
end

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

-- Shared visual language for focus, editing, review and passive instruments.
local colors={
  {0x0B101A,0x182332,0xF4F8FF,0x45E6CD,0x68B7FF,0x072730},
  {0xF5F3EA,0xE5E2D9,0x151718,0xC42913,0x282928,0xFFFFFF},
  {0x0D0F0D,0x212421,0xF4F7EB,0xD1FF2B,0xD1FF2B,0x11150E},
  {0x15122B,0x2D264B,0xFFFAFF,0xFFB5DB,0x9CCFFF,0x271B40},
  {0xE8E7DA,0xFAFAF0,0x17372B,0x20513C,0x8B441D,0xFAFAF0},
  {0x1039AF,0x2048C2,0xFFFFFF,0x76F8FD,0xFFFFFF,0x0A2472},
  {0xFFF8ED,0xF2E6D9,0x252035,0xB33119,0x7332BD,0xFFFFFF},
  {0xD3D4D0,0xF8F9F4,0x202120,0xAD3705,0x242524,0xFFFFFF},
  {0x221728,0x40293A,0xFFF5EA,0xFFAB81,0xFD99BA,0x32182A},
  {0x090A0B,0x222120,0xF5EFDF,0xFFC16C,0xF4EBD7,0x231604},
  {0x210C22,0x3C1733,0xFFFAF8,0xFF63AC,0xFFB9DC,0x240B20},
  {0x101C32,0x1C3357,0xF4F8FF,0xFFCE38,0x70DAFF,0x10203A},
  {0x14263D,0x274466,0xFFFEF6,0xFFCC08,0x6DE7B2,0x101C2B},
  {0x0E0B18,0x301A4D,0xF9F4FF,0xB1FF3A,0xC19BFF,0x150E21}
}
local bg,card,fg,accent,second,on,sub,edge,radius
local function pick()
  local c=colors[style]
  bg,card,fg,accent,second,on=c[1],c[2],c[3],c[4],c[5],c[6]
  sub,edge=blend(fg,card,.27),blend(fg,card,.82)
  radius=(style==2 or style==3 or style==6 or style==12) and 2 or (style==11 and 13 or 8)
end
local function num(n,fmt)
  if n==nil then return "--" end
  return string.format(fmt or "%.0f",n)
end

local desk={}
-- One focus model feeds the rotary encoder, touch targets and the detail editor.
do
  local function group(name,kind,ids)
    if #ids>0 then ui.groups[#ui.groups+1]={name=name,kind=kind,ids=ids} end
  end
  function desk.setup()
    ui.groups,ui.group,ui.review={},1,false
    local id=ui.pageId
    if id==1 then
      group("Gains","pid",{1,2,3,13,10,4,5,6,14,11,7,8,9,15,12})
      group("Control","sliders",{16,17,18,19,20})
      group("TPA","sliders",{21,22,23})
    elseif id==2 then
      group("Response","rates",{2,3,4,5,6,7,8,9,10})
      group("Throttle","throttle",{11,12,13,14})
    elseif id==3 then
      group("Gains","sliders",{1,2,5,6,4})
      group("Balance","sliders",{3,7,8,9})
      group("Filters","sliders",{10,11,12,13})
    elseif id==4 then
      local function subset(name,kind,pos)
        local ids={}
        for _,p in ipairs(pos) do
          for i,f in ipairs(ui.fields) do if f.pos==p then ids[#ids+1]=i end end
        end
        group(name,kind,ids)
      end
      subset("Gyro LPF","sliders",{21,25,23,26})
      subset("D-term LPF","sliders",{2,18,27,29,4})
      subset("Dynamic","sliders",{30,32,34,36})
      subset("Notches","tiles",{6,8,14,16,10,12})
      subset("Dyn notch","sliders",{49,40,42,46})
      subset("RPM filter","sliders",{44,45})
    elseif id==5 then
      for i=1,#ui.fields,5 do
        local ids={}
        for j=i,math.min(i+4,#ui.fields) do ids[#ids+1]=j end
        group("Visibility","osd",ids)
      end
    elseif id==6 then group("Video","vtx",{1,2,3,4})
    elseif id==7 then group("Profiles","profiles",{1,2}) end
    ui.index=ui.groups[1].ids[1]
  end
  function desk.page(dir)
    local n=#ui.groups
    ui.group=(ui.group-1+dir)%n+1
    ui.index=ui.groups[ui.group].ids[1]
    ui.review,dirty=false,true
  end
  function desk.move(dir)
    local g=ui.groups[ui.group]
    local index=1
    for k,id in ipairs(g.ids) do if id==ui.index then index=k end end
    local n=#ui.groups
    if ui.review then
      desk.page(0)
      ui.group=dir>0 and 1 or n
      local ids=ui.groups[ui.group].ids
      ui.index=dir>0 and ids[1] or ids[#ids]
    elseif g.ids[index+dir] then ui.index=g.ids[index+dir]
    elseif changed(ui.fields)>0 and ((ui.group==1 and dir<0) or (ui.group==n and dir>0)) then
      ui.review=true
    else
      desk.page(dir)
      local ids=ui.groups[ui.group].ids
      if dir<0 then ui.index=ids[#ids] end
    end
    dirty=true
  end
end

-- Appearance only touches the radio SD card. It never enters the MSP queue.
local design={}
do
  local path="/ACRO/STYLE.TXT"
  local names={"Pulse","Swiss","Apex","Orbit","Terrain","Blueprint","Sorbet",
    "Alloy","Dusk","Black Dial","Hot Pink","V-Fin","Brick","Violet Sync"}
  design.names=names
  function design.read()
    local f=io.open(path,"r")
    if not f then return end
    local text=io.read(f,24)
    io.close(f)
    if text then
      local n,l=string.match(text,"^ACRO1 (%d%d?) ([A-Z][A-Z][A-Z][A-Z])$")
      if n and names[tonumber(n)] then return tonumber(n),l end
    end
  end
  local function save(a)
    local r=mkdir("/ACRO")
    local f=(r==0 or r==8) and io.open(path,"w")
    if f then
      io.write(f,"ACRO1 "..a.style.." "..a.letter)
      io.close(f)
      local s,l=design.read()
      if s==a.style and l==a.letter then
        style,letter,palettes=s,l,{}
        return home()
      end
    end
    alert("SD card error",{"The theme could not be saved.","Check the SD card and free space."})
  end
  function design.start()
    ui.appearance={style=style,letter=letter,index=1}
    view("design")
  end
  local function modify(a,index,delta)
    if index==1 then a.style=(a.style-1+delta)%14+1
    elseif index<=5 then
      local k=index-1
      local v=(string.byte(a.letter,k)-65+delta)%26
      a.letter=string.sub(a.letter,1,k-1)..string.char(65+v)..string.sub(a.letter,k+1)
    end
    dirty=true
  end
  function design.input(back,enter,scroll,page,pressed,x,y,reset)
    local a=ui.appearance
    if pressed(10,9,77,39) or pressed(10,267,152,44) then return home() end
    if back then
      if a.edit then a.style,a.letter,a.edit=a.oldStyle,a.oldLetter,nil dirty=true
      else home() end
    elseif pressed(318,267,152,44) or enter and a.index==6 then save(a)
    elseif reset or pressed(170,267,140,44) then
      a.style,a.letter,a.index,a.edit=11,"ACRO",1,nil dirty=true
    elseif scroll~=0 then
      if a.edit then modify(a,a.index,scroll)
      else a.index=(a.index-1+scroll)%6+1 dirty=true end
    elseif enter then
      a.oldStyle,a.oldLetter,a.edit=a.style,a.letter,not a.edit dirty=true
    elseif page~=0 then modify(a,1,page)
    elseif pressed(311,66,70,56) or pressed(397,66,73,56) then
      a.index,a.edit=1,nil modify(a,1,x<387 and -1 or 1)
    elseif pressed(10,133,460,30) then
      a.index,a.edit=1,nil a.style=math.min(14,1+floor((x-10)/33)) dirty=true
    elseif pressed(10,185,460,59) then
      local i=floor((x-10)/116)
      local dx=(x-10)%116
      a.index,a.edit=i+2,nil
      if dx<40 or dx>69 and dx<109 then modify(a,a.index,dx<40 and -1 or 1) end
      dirty=true
    end
  end
end

local draw
if compactLCD then

art = {
  A=[==[.(),/(.--))*.)/-5))*-*)+.*/-5*)+-+),.+/-5+),6+)),,))-,1-6,)*,-)*--,-1-*,3-+-6-)+,.),-.+-0.),1.)*2.),3.,-+/)),/,-0/),2/)+3/,-7/)*+0)*,0,-00)*20))30,-70)++1),,1,-01))31,-71),81))*2))+2,-/2),02))32),42,-82))*3)*+3,-/3),03+*33),43,-83)+*4),+46-)5))*5),+56-95)))6)**67-96)*)7)+*7--/7),07,+47--97),:7))(8)))8),*8,-.8),48)+58--:8))(9)*)9--.9)*49))59--:9)+(:),):--.:))5:--::),]==],
  B=[==[((6-6(),7())()8-8))+(*9-9*)*(+9-9+),(,---,)+.,-)3,)*4,),5,,-9,),:,))(-----)*4-)*5-,-9-),:-))(.---.)*4.)+5.,-9.),:.))(/---/),./.*4/),5/,-9/)+(09-90))(18-81),91))(29-92)+(3---3),.3.*43)+53--:3)*(4---4)*54--:4),(5---5)*55.-(6---6)+.6.)46)+56.-(7:-:7),(8:-:8)*(99-99)+(:7-7:),8:)*]==],
  C=[==[-()).()+/(),0(+-3(*,5())+))),))+-)1-6)),7))***)*+*5-8*)*)+))*+7-9+)*),)+*,.-0,,,4,--9,),:,))(-)))---.-),/-))3-))4-),5---:-)*(.)+).--..)*4.))5.--:.)+(/),)/,--/),./))5/.*(0---0),(1---1),(2---2),(3),)3,--3),.3))53))63,*:3))(4),)4--.4))54--:4),(5)))5--.5),/5))35))45)+55--:5)*)6),*6--/6),06++36),46--96),:6)))7)**77-97)**8)*+85-88)++9)*,9),-91-69),79)*,:))-:)*.:*,0:+-3:*,5:)*6:))]==],
  D=[==[((4-4(),5())()6-6)),7)))(*8-8*)*(+9-9+))(,.-.,-,3,.-9,),:,))(-----)+3-)*4-),5---:-)*(.---.)+4.)*5.--:.),(/---/)+5/),6/--(0---0)+50),60--(1---1)+51),61--(2---2)+52),62--(3---3)+53),63--(4---4)+44))54--:4),(5---5)+35))45),55--:5)*(6---6),.6,+26),36.-96),:6))(79-97)*(88-88)+(96-69),79)*(:4-4:),5:)*6:))]==],
  E=[==[((;-();-(*;-(+;-(,---,),.,5+(-----),(.---.),(/---/),./)+//1*8/))(08-80)*(18-81)*(28-82)*(3.-.3),/31+83))(4---4),(5---5),(6---6),.65*(7;-(8;-(9;-(:;-]==],
  F=[==[((;-();-(*;-(+;-(,.-.,5,(-----),(.---.),(/---/),./2)(0/-/01,80))(17-71),81))(27-72),82))(37-73),83))(4.-.41,74)+84))(5---5),(6---6),(7---7),(8---8),(9---9),(:---:),]==],
  G=[==[-()).()+/(),0(+-3(*,5())+))),))+-)1-6)),7))***)*+*5-8*)*)+))*+7-9+)*),)+*,.-0,,,4,--9,),:,))(-)))---.-),/-))3-))4-),5---:-)*(.)+).--..)*4.))5.-,:.)+(/),)/,--/),./))(0---0),201)(1---1),11)*211-(2---2),12)*221-(3),)3,--3),.3))13)*231-(4),)4--.4))14))24+*54.-(5)))5--.5),/5))35))45)+55.-)6),*6--/6),06++36),46/-)7)**79-*8)*+87-:8)++9)*,9),-91-69*,89)*,:))-:)*.:*,0:+-3:*,5:)*6:*)]==],
  H=[==[((---(),5()+6(--()---)),5))+6)--(*---*),5*)+6*--(+---+),5+)+6+--(,---,),5,)+6,--(-----),5-)+6---(.---.),../)5.)+6.--(/.-.//,5/.-(0;-(1;-(2;-(3;-(4---4),.4)*/4.)54)+64--(5---5),55)+65--(6---6),56)+66--(7---7),57)+67--(8---8),58)+68--(9---9),59)+69--(:---:),5:)+6:--]==],
  I=[==[((;-();-(*;-(+;-(,/,/,--4,/,.-)+/---4-),..)+/.--4.),./)+//--4/),.0)+/0--40),.1)+/1--41),.2)+/2--42),.3)+/3--43),.4)+/4--44),.5)+/5--45),(6.+.6),/6--46),56.+(7;-(8;-(9;-(:;-]==],
  J=[==[*(),+(8-*)),+)8-**),+*8-*+),++8-*,)*+,1+4,--9,),:,)+3-))4-),5-,-9-)+3.))4.),5.,-9.)+3/))4/),5/,-9/)+30))40),50,-90)+31))41),51,-91)+(2-)32))42),52,-92)+(3---3)+33))43),53,-93)+(4),)4,--4),34))44--94)+(5)+)5--.5)+/5))25))35),45--95)*(6)))6.-/6),06)+16*,36.-)7)+*76-87)**8),+84-78)++9)+,91-59),69)+,:))-:)+.:),/:,-3:),4:)+5:))]==],
  K=[==[((---()+3()*4(.-:()+()---))+2)))3).-9))+(*---*)+1*)*2*),3*--8*)+(+---+)+0+))1+),2+--7+),(,---,)+/,))0,),1,--6,),(-----)+.-))/-),0---5-),6-))(.---.*+/..-5.))(/3-3/),4/))(03-30)+(13-31),41)*(24-42),(35-53)+(4/-/4),04.-64)*(5.-.5)*05),15.-75))(6---6)+06))16.-76)+(7---7)+17)*27.-87)+(8---8)+28)+38.-98))(9---9)+39),49--99),:9))(:---:)+3:)*4:.-::)+]==],
  L=[==[((---(),.())()---)),.)))(*---*),.*))(+---+),.+))(,---,),.,))(-----),.-))(.---.),..))(/---/),./))(0---0),.0))(1---1),.1))(2---2),.2))(3---3),.3))(4---4),.4))(5---5),.55)(6.-.65,(7;-(8;-(9;-(:;-]==],
  M=[==[((.-.())5(),6(--().-.))+4))*5).-(*.-.*),/*))4*),5*.-(+/-/+)*3+))4+),5+.-(,/-/,)+3,)+4,/-(-0-0-))3-0-(.0-0.)+2.)*3.0-(/0-0/),1/))2/),3/0-(01-10),201-(1---1),.15-(2---2),.2/-52*,72,-(3---3)*.3),/3.-53)*63),73,-(4---4)*.4),/4.-54))64),74,-(5---5**/5--45)+55))65),75,-(6---6)*.6))/6--46*)66),76,-(7---7)*/7)+07+-37),57))67),77,-(8---8)*/8)*08+,38)*58))68),78,-(9---9)*59))69),79,-(:---:)*5:))6:),7:,-]==],
  N=[==[((---(),.())5()*6(--().-.))*5))*6)--(*/-/*)*5*)*6*--(+/-/+),0+))5+)*6+--(,0-0,),1,))5,)*6,--(-1-1-)+2-))5-)*6---(.2-2.),5.)*6.--(/3-3/)*5/)*6/--(04-40**60--(1---1)+.1),/1.-51)+61--(2---2**/24-(3---3)*/3)*033-(4---4)*04)+142-(5---5)*15),251-(6---6)*16))26),360-(7---7)*27))370-(8---8)*38)*48/-(9---9)*49)*59.-(:---:)*5:),6:--]==],
  O=[==[-()).()+/(),0(+-3(*,5())+))),))+-)1-6)),7))***)*+*5-8*)*)+))*+7-9+)*),)+*,.-0,,,4,--9,),:,))(-)))---.-),/-))3-))4-),5---:-)*(.)+).--..)*4.))5.--:.),(/),)/,--/),./))5/),6/,-:/),(0---0),50)+60--(1---1),51)+61--(2---2),52)+62--(3),)3,--3),.3))53),63,-:3),(4),)4--.4))54--:4),(5)))5--.5),/5))35))45)+55--:5)*)6),*6--/6),06++36),46--96),:6)))7)**77-97)**8)*+85-88)++9)*,9),-91-69),79)*,:))-:)*.:*,0:+-3:*,5:)*6:))]==],
  P=[==[((5-5(),6()*()7-7)),8)))(*9-9*))(+9-9+)+(,---,),.,.+4,--9,),:,))(-----)+4-)*5---:-)*(.---.)+4.))5.--:.)*(/---/)+4/))5/--:/)*(0---0)+.0.)40),50--:0))(1.-.1-,31.-91),(29-92)*(38-83)*(46-64),74)*(5---5),.5)*/5.)(6---6)+(7---7)+(8---8)+(9---9)+(:---:)+]==],
  Q=[==[-()).()+/(),0(+-3(*,5())+))),))+-)1-6)),7))***)*+*5-8*)*)+))*+7-9+)*),)+*,.-0,,,4,--9,),:,))(-)))---.-),/-))3-))4-),5---:-)*(.)+).--..)*4.))5.--:.),(/),)/,--/),./))5/),6/,-:/),(0---0),50)+60--(1---1),51)+61--(2---2),52)+62--(3),)3,--3),.3))13))23++53),63,-:3),(4),)4--.4))14))24),34/-:4),(5)))5--.5),/5))25)*35/-:5)*)6),*6--/6),06++36.-96),:6)))7)**77-97)**8)*+86-98)++9)*,9),-95-:9)),:))-:)*.:*,0:+-3:*,5:)+6:,-::),]==],
  R=[==[((5-5(),6()*()7-7)),8)))(*9-9*))(+9-9+)+(,---,),.,.+4,--9,),:,))(-----)+4-)*5---:-)*(.---.)+4.))5.--:.)*(/---/)+4/))5/--:/)*(0---0)+.0.)40),50--:0))(1.-.1-,31.-91),(29-92)*(38-83)*(47-74)*(5---5),.5)*/5))05)+15.-75)*(6---6)+16),26--76),86))(7---7)+17))27),37--87),(8---8)+28))38.-98)*(9---9)+39)+49--99),:9))(:---:)+3:))4:),5:--::)+]==],
  S=[==[,())-()*.()+/(,-3(*,5()*6())*)))+))+,)),-)2-7))*)*))**),+*5-8*),)+)+*+7-9+)+(,))),),*,,-.,),/,**1,))2,)*3,)+4,--9,),:,))(-)))---.-)*4-)*5---:-)*(.)*).--..),/.*)5.-*(/)))/),*/.-0/),1/*+3/**)0)**03-50),60)+70))*1)*+1),,14-81),91))+2)*,2),-24-92)+.3))/3)+03*,230-:3)*(4)))4-*14*)34)*44),54--:4)+(5)+)5--.5))55--:5)+(6)*)6--.6),/6)+06+)36)*46)+56--:6)+)7),*77-97),:7)))8))*87-98)+*9))+9)+,93-79),89)*,:))-:)+.:),/:--4:),5:)+6:)*7:))]==],
  T=[==[((;-();-(*;-(+;-(,.,.,/-5,.,(-.).-)+/---4-)+5-.)..)*/.--4.)+./)*//--4/)+.0)*/0--40)+.1)*/1--41)+.2)*/2--42)+.3)*/3--43)+.4)*/4--44)+.5)*/5--45)+.6)*/6--46)+.7)*/7--47)+.8)*/8--48)+.9)*/9--49)+.:)*/:--4:)+]==],
  U=[==[((---(),5()+6(--()---)),5))+6)--(*---*),5*)+6*--(+---+),5+)+6+--(,---,),5,)+6,--(-----),5-)+6---(.---.),5.)+6.--(/---/),5/)+6/--(0---0),50)+60--(1---1),51)+61--(2---2),52)+62--(3---3),.3))53),63--(4),)4--.4)*44))54.-(5)*)5.-/5)*05))25))35)*45),55--:5)+(6)))6),*6.-06+,36/-:6)))7)**77-97)+*8)++85-88),+9)*,9),-92-79)+,:))-:)+.:),/:.-5:)+6:))]==],
  V=[==[((),)(--.())5(--:(),())*))--.))*4)))5)--:))+(*)))*),**,-.*)+4*)+5*--:*)))+),*+,-.+),4+),5+,-9+),:+))),)**,--/,)*3,))4,),5,,-9,)+)-))*-),+-,-/-)*3-)*4---9-))*.),+.,-/.),3.)+4.--*/)*+/,-//),0/))3/),4/,-8/)+*0))+0--00)*20))30--80)*+1),,1,-01)+21)*31,-71),81))+2)+,2,-02),22)+32,-72),+3)),3--13)*23),33,-73)*,4),-4,-14),24--,5)+-51-65),,6))-61-66)*,7))-7),.7/-57),67))-8)+.8/-58),-9)*.9/-59)*-:)).:),/:.-5:))]==],
  W=[==[((,-,(),-())6(),7(,-()),)),--)))5)))6)),7)+-:)),(*)*)*,--*)*0*))1***5*))6*),7*+-:*)+(+)*)+,--+)*0+),1+*-5+))6+,-:+)*(,))),,--,)*/,))0,+-3,)*5,)*6,,-:,)*(-)))-),*-+---)+/-)*0-+-3-)+5-)*6-+-9-),:-))).),*.+--.)+/.)+0.+-3.),5.)+6.+-9.),:.)))/)+*/+--/),./))//),0/+-3/),4/))5/)+6/+-9/),)0)**0+--0),.0))/0--40)*50),60+-90)+)1)**1,-.1)+/1--41)+51,-91)*)2)**2,-.2),/2--42),52,-92)*)3))*3),+36-93))*4),+4.-14),24/-*5),+5.-15)*25),35--85),*6)++6--06),26)+36--86),*7)*+7--07)+27)*37--87)+*8))+8--08)*28)*38--88)**9))+9--09))39--89)**:))+:),,:+-/:),0:))3:),4:+-7:),8:))]==],
  X=[==[(()+)(--.(),/())4(),5(--:()+()))))),*)--/))+3))*4)--9)),:))))*)***.-0*)*2*))3*.-9*)+*+)+++--0+),1+))2+)+3+--8+),*,))+,),,,--1,),2,.-8,))+-)*,-3-7-)*,.)+-.1-6.),,/))-/),./0-6/)*-0)*.0/-50)+.1),/1.-51))-2)*.2/-52)*,3))-3),.30-63)),4)+-41-64),+5)*,53-75)*+6),,63-76),86))*7)++7--07),17))27),37--87),)8)**8.-08)*28))38.-98)*)9),*9--/9)+39)*49--99),:9))(:)*):--.:),/:))3:))4:),5:--::)+]==],
  Y=[==[((),)(--.()*4())5(--:(),()))))),*),-.)),4))+5)--:))*)*)+**--/*)*3*))4*),5*,-9*),)+))*+),++,-/+),3+)+4+--9+))*,)*+,--0,))3,--8,)++-),,-,-0-),2-)+3-,-7-),8-))+.)*,.,-0.),1.)*2.),3.,-7.)+,/),-/,-1/),2/--,0)*-01-60)*-1)+.1/-51),-2)*.2/-52)*.3),/3--43),.4)*/4--44)+.5)*/5--45)+.6)*/6--46)+.7)*/7--47)+.8)*/8--48)+.9)*/9--49)+.:)*/:--4:)+]==],
  Z=[==[((;-();-(*;-(+;-(,3,3,/-:,)+1-)*2-),3-.-9-)+0.)*1./-8.)+//)*0//-7/)+.0)*/0/-60)+-1)*.1/-51)+,2)*-2),.2.-42)++3)*,3/-33)+*4)*+4/-24)+)5)**5/-15)*(6)*)6/-06),162+(7;-(8;-(9;-(:;-]==],
  pid=[==[1)**3)))0*))1**-3*),0+)+1++-/,))0,)-1,),2,)+3,)-4,)*/-)*0-)-1-*)3-*,/.)+0.)-3.)+4.),5.))*/)../))//*,1/).3/)*4/)-5/)*8/).9/*);/+*>/)+?/)))0)/*0)1+0).-0)0.0)1/0)-00),10)120)/30))40)-50)160*.80)090),:0--?0)*.1)*/1)-01)*41)-51),81))91)-:1),;1)*<1))=1)*>1)+?1)).2)+/2)-02))42*,62))82)+92)-:2)).3*,03))43)*53)-63)+73)*83)-93)+.4)-/4),54)+64*-84),.5)-/5)+55))65**85))-6)).6)-/6)**7+)-7)+.7)-/7)))8)+*8+,-8)-.8),/8)))9)**9,,.9))]==],
  rates=[==[;))*<))+=)))***.:*));*),<*)-=*),>*))*+)/++)0:+));+*-=+),>+))*,)/+,)09,)3:,)5;,)-<,),=,)**-)/+-)08-)39-)6:-),;-)-<-)**.)/+.)07.)48.)59.)3:.)-;.),*/)/+/)06/)47/)58/)39/)*:/)-;/)**0)/+0)050)460)580))90*,*1)/+1)041)551)481)+91)-:1))*2)/+2)022)332)542)452))62)*72)+82)-92)+*3)/+3)013)323)533)353)*63*-83),*4)/+4)004)414)524)354)+64*-84)+*5)/+5)0/5)405)535))45)+55*,75)+85))*6)/+6)0.6)5/6)416))26)*36),46)-56),66))*7)/+7)0,7))-7)6.7*+07+-37),47))*8)/+8*,-8+-08),18)+28)*38))*9)/+9+-.9*,09)0195/*:).+:;0>:).]==],
  tuning=[==[/)+).*)*/*),0*)-1*),2*)**+))++**-+)).+)-/+)+0+))1+*,3+))4+1*=+))*,)*+,*,-,)+.,)-/,)*1,)+2,),3,)+4,1,=,)+.-*,0-)+1-)-2-)+/.)*0.),1.)*60)*70)+80)*51)*61)-71+,*2)*+21,42*+62),82)*92)-:2)*;2*,=2)**3))+31+43)*53)+63),83)*93)-:3));3*+=3)*54))64),74*-94)+65))75**07)*17*-37),+8-)08),18)+28)*38),48)*581)*9)*+9,-/9)+09)-19))39)+49*,69/-=9)++:-)0:*,2:)+3:)-4:)*6:/)0;)*1;*,3;)+]==],
  filter=[==[**/))+))*+0-2+),3+))),))*,)*+,.+1,),2,)-3,),4,))2-))3-*,-.)/..)2/.).3.)*4.)-5.)+*/).+/)0,/).-/)/./)2//)/4/*,6/))*0)/+0)2,0*/.0)2/0)/00).10)/40)*50)-60)**1)/+1)2,1*/.1)2/1*/11)221)/51)+61)-71))*2)/+2)2,2*/.2)2/2*/12)222)/32).42)052)*62)-72),82))*3)/+3)2,3*/.3)2/3*/13)223*/43)253)/63)*73*-93,,=3)+>3))*4)/+4)2,4*/.4)2/4*/14)224*/44)254)/74))84)+94-,>4)**5)/+5)2,5*/.5)2/5*/15)225*/45)255)/65).75)085).:5,)*6)/+6)2,6*/.6)2/6*/16)226*/46)256*/76)286)/*7)/+7)2,7*/.7)2/7*/17)227*/47)257*/77)287*/:7)2;7).=7).*8)/+8)2,8*/.8)2/8*/18)228*/48)258*/78)288*/:8)2;8*/=8)2>8).*9)/+9)2,9).-9)/.9)2/9).09)/19)229).39)/49)259).69)/79)289).99)/:9)2;9).<9)/=9)2>9).]==],
  osd=[==[*+)*++,-/+),8+),9+,-=+)*),))*,*,,,,*8,,*<,),=,)->,)*)-))*-)-+-))<-))=-)->-)*).))*.)-+.))=.)->.)*)/))*/)-+/))1/).2/,06/).=/)->/)*)0))*0)+10).20,/60).=0)+>0)),2)*-2,,12)+22))52))62)+72,,;2)+,3)*-3,+13)-23),33*)53),63)-73,+;3)*14))24),34*-54),64)))5))*5),25))35)+45),55))=5),>5)*)6))*6)-+6))=6)->6)*)7))*7)-+7))=7)->7)*)8))*8)-+8)*<8))=8)->8)*)9))*9*,,9,+89)*99++<9*,>9))*:))+:,,/:)+8:)+9:,,=:))]==],
  vtx=[==[-*)*:*)*,+)+-+)-.+)*9+)):+)-;+),+,)*,,)--,),:,)+;,)-<,)*+-*,--))/-))0-)+7-)+8-)*;-*,*.))+.)-,.)+..))/.*,7.*,9.));.)*<.)-=.)**/)*+/)-,/)*./)*//)-0/)*2/))3/**5/))7/))8/),9/)+;/))</)-=/)+*0)++0),,0)).0*,20)+30*-50),80)+90),<0*,*1*,,1)).1)-/1),11))21),31+-61)*81)+91)-<1*,>1))*2)++2),,2)).2*,12))22),32*-52),62))82)+92)-<2*,*3)++3),,3)).3)+/3),03))23)*33*-53)*73))83*,;3))<3*,*4)*+4)-,4)*.4))/4*,24))34*-54)*74)+84)-94)*;4)*<4)-=4)*+5)-,5),/5)*05),15))25)*35*-55)+75),85)+;5)+<5)-+6)+,6)--6)*06))26*,46)+56),76)):6)*;6)-<6)+,7)+-7)-.7))17))27),37)*47))57)-67)*97)):7)-;7),<7)),8))-8)+.8))18)*28)-38*+58)-68)+98)):8),;8)*19*,39**59*,1:)-2:)*5:)*6:)-7:))1;)*2;))5;))6;)*]==],
  profiles=[==[3)*)1*))2*)+3*),4*)-5*)+6*))/+))0+)+1+.-7+)+8+))-,)).,)+/,),0,*-2,,76,*-8,),9,)+:,))+-)),-)+--),.-*-0-078-+-;-)+<-))).))*.)++.+-..47:.+-=.)+>.)))/))*/),+/*--/67;/+->/)**0))+0)+,0+-/02790+-<0),=0)),1))-1)+.1+-11.771+-:1)+;1)))2))*2),+2)*,2)).2))/2)+02),12*-32*752+-82)+92)*;2))<2)*=2),>2)*)3))*3),+3)-,3),-3)*03))13)+23,-63),73)):3)*;3),<3)-=3),>3))+4)),4)+-4*-/4)+04))24))34*+54))74))84)*94),:4)-;4),<4))*5))-5)*.5+,15)*25))55))65)*75+,:5)*;5))=5*))6))*6)-+6),,6)*/6))06),16)-26),36**56),66)-76),86)*;6))<6),=6)->6)**7))+7),,7)--7),.7)*17))27)+37*-57),67))97)*:7),;7)-<7),=7)*+8)),8)*-8),.8)-/8),08)*38**58))78)*88)+98*,;8)*<8)).9)*/9),09)-19),29)*59))69),79)-89),99)*0:))1:),2:)-3:*,5:)-6:),7:)*1;))2;)*3;*,5;)*6;))]==],
}

local function homeHeader()
  return ui.craftName,num(tele.v,"%.1f").." V",num(tele.lq).."%",
    fc.ready and "DISARMED" or "NOT READY",string.format("%02d/14",style),backupText
end

-- All drawing coordinates are native PA01 pixels. Wheel order follows the
-- reading order of each grid. No on-screen touch controls are required.
local names={"Status","Profiles","Rates","Tuning","VTX","OSD","PIDs","Filters","Back up","Restore"}
local marks={"gauge","profiles","rates","tuning","vtx","osd","pid","filter"}
local homeName,homeVolts,homeQuality,homeState,homeTag,homeBackup
local function icon(i,x,y,c,t)
  if i==1 then gauge(x+12,y+13,10,t) else glyph(marks[i],x,y,c,t) end
end
local function brand(x,y,b,c,d)
  for i=1,4 do glyph(string.sub(letter,i,i),x+(i-1)%2*20,y+floor((i-1)/2)*20,b,i<3 and c or d) end
end
local function stripe(x,y,w,h,c)
  for j=0,h-1 do box(x+floor((h-j)*.47),y+j,w,1,c) end
end
local function shell(x,y,w,h,k,c)
  for j=0,h-1 do
    local left=math.max(0,k-j)
    box(x+left,y+j,w-left-math.max(0,j+k+1-h),1,c)
  end
end
local function star(x,y,c)
  box(x-4,y,9,1,c) box(x,y-4,1,9,c) box(x-1,y-1,3,3,c)
end
local function instruments(x,y,t,a)
  panel(x,y+4,19,10,2,a)
  box(x+20,y+7,2,4,a) box(x+2,y+6,15,6,bg) box(x+3,y+7,11,4,a)
  for i=0,3 do box(x+2+i*5,y+31-3*i,3,3+i*3,a) end
  right(x+66,y,homeVolts,t,lcd.sizeText(homeVolts,bold)>42 and small or bold)
  right(x+66,y+19,homeQuality,t,bold)
end
local function mast(b,c,a,d)
  brand(8,6,b,a,d)
  label(56,4,fit(homeName,135,mid),c,mid)
  dot(60,36,3,a)
  label(68,29,homeState,c,small)
  label(136,29,"/  "..homeTag,c,small)
  instruments(245,6,fg,accent)
end
local function frame()
  lcd.clear(rgb(bg))
  mast(bg,fg,accent,second)
end
local function footer()
  box(8,198,304,1,edge)
  label(9,203,"SD BACKUPS",sub,tiny)
  label(9,216,homeBackup,fg,bold)
  for i=9,10 do
    local x=108+(i-9)*104
    local hot=focus==i
    local c=hot and accent or card
    local ink=hot and on or i==9 and accent or fg
    if style==12 or style==3 or style==14 then
      if style==12 and not hot and i==9 then c,ink=0xCF283B,0xFFFFFF end
      shell(x,205,100,29,6,c)
    else panel(x,205,100,29,radius,c) end
    if i==9 then
      box(x+12,221,2,5,ink) box(x+12,224,14,2,ink) box(x+24,221,2,5,ink)
      box(x+18,212,2,10,ink)
      for q=0,4 do box(x+18-q,212+q,2,2,ink) box(x+18+q,212+q,2,2,ink) end
    else
      lcd.drawAnnulus(x+19,219,5,7,310,230,rgb(ink))
      for j=0,4 do box(x+12,211+j,1+j,1,ink) end
    end
    centered(x+61,210,names[i],ink,bold)
  end
end
local function slot(i)
  return 7+(i-1)%4*78,54+floor((i-1)/4)*72
end
local function pair(i)
  return 7+(i-1)%2*155,54+floor((i-1)/2)*36
end
local function tileLabel(i,x,y,c,t)
  icon(i,x+25,y+8,c,t)
  centered(x+37,y+38,names[i],t,bold)
end
local function arrow(x,y,c)
  for i=0,4 do box(x+i,y+i,2,2,c) box(x+i,y+8-i,2,2,c) end
end

-- Pulse. Small variations in tile color keep the active tile unambiguous.
render[1]=function()
  frame()
  local tones={accent,second,0xC2A4FF,0xFFB671,second,0xFFB671,accent,0xC3CCDA}
  for i=1,8 do
    local x,y=slot(i)
    local hot=focus==i
    local c=hot and accent or card
    panel(x,y,73,67,8,hot and 0xAEFFF5 or edge)
    panel(x+1,y+1,71,65,7,c)
    icon(i,x+25,y+8,c,hot and on or tones[i])
    centered(x+36,y+39,names[i],hot and on or fg,bold)
  end
end

-- Swiss
render[2]=function()
  frame()
  box(8,51,304,2,fg)
  for i=1,8 do
    local x,y=8+floor((i-1)/4)*155,54+(i-1)%4*36
    local hot=focus==i
    if hot then box(x,y,149,35,accent) else box(x,y+34,149,1,edge) end
    label(x+6,y+11,"0"..i,hot and on or accent,small)
    label(x+31,y+5,names[i],hot and on or fg,mid)
    arrow(x+133,y+12,hot and on or accent)
  end
end

-- Apex
render[3]=function()
  lcd.clear(rgb(bg))
  box(0,0,194,49,accent) stripe(191,0,14,49,accent)
  stripe(209,0,4,49,accent) stripe(216,0,2,49,accent)
  mast(accent,on,on,on)
  for i=1,8 do
    local x,y=slot(i)
    local hot=focus==i
    local c=hot and accent or card
    shell(x,y,73,67,7,c)
    icon(i,x+6,y+8,c,hot and on or accent)
    for j=0,2 do stripe(x+49+j*5,y+9,2,8,hot and on or edge) end
    label(x+6,y+41,i==7 and names[i] or string.upper(names[i]),hot and on or fg,bold)
  end
end

-- Orbit
render[4]=function()
  frame()
  fade(0,50,320,72,0,bg,0x432861)
  fade(0,122,320,72,0,0x432861,bg)
  for i=1,55 do
    local x,y=(71*i+i*i*13)%317,55+(i*41+i*i*23)%135
    if i%14==0 then star(x,y,second) else box(x,y,1,1,accent) end
  end
  for i=1,8 do
    local x,y=slot(i)
    local a=({accent,second,0xD3B6FF,0xFDCCA2,0x9EF5DB,accent,0xA9AAFF,0x9EDEFF})[i]
    local c=focus==i and a or blend(a,bg,.8)
    dot(x+36,y+23,22,focus==i and fg or blend(bg,a,.5))
    dot(x+36,y+23,21,c)
    icon(i,x+24,y+11,c,focus==i and on or a)
    centered(x+36,y+46,names[i],focus==i and a or fg,bold)
  end
end

-- Terrain
render[5]=function()
  lcd.clear(rgb(bg))
  box(0,0,104,197,accent)
  for n=0,14 do
    for x=0,103 do
      local y=round(14*n+9*sin(x*.08+n*.3)+6*cos(x*.03-n*.41))
      if y>=0 and y<196 then box(x,y,1,1,0x3D6757) end
    end
  end
  brand(31,15,accent,0xF6E8BE,0xABEDCF)
  centered(52,69,fit(homeName,98,small),on,small)
  centered(52,89,homeState,0xFFDB9A,small)
  box(21,114,62,1,0x86B3A5)
  centered(52,124,homeVolts,on,bold)
  centered(52,144,"LQ   "..homeQuality,on,small)
  centered(52,176,homeTag,0xF6E8BE,tiny)
  for i=1,8 do
    local x,y=111+((i-1)%2)*103,6+floor((i-1)/2)*48
    local c,t=focus==i and accent or card,focus==i and on or fg
    panel(x,y,98,43,7,c) icon(i,x+4,y+9,c,t)
    label(x+32,y+12,names[i],t,bold)
  end
end

-- Blueprint
render[6]=function()
  frame()
  for k=0,4 do box(8+k*76,54,1,140,0x5586DB) end
  for k=0,2 do
    box(8,54+k*70,305,1,0x5586DB)
    for j=0,4 do
      local x,y=8+j*76,54+k*70
      box(x-2,y,5,1,fg) box(x,y-2,1,5,fg)
    end
  end
  for i=1,8 do
    local x,y=10+(i-1)%4*76,56+floor((i-1)/4)*70
    if i==focus then box(x,y,73,67,fg) end
    icon(i,x+24,y+8,i==focus and fg or bg,i==focus and bg or accent)
    centered(x+36,y+39,names[i],i==focus and bg or fg,bold)
  end
end

-- Sorbet
render[7]=function()
  frame()
  local tones={0xFF926F,0xCDBBFF,0xFFDB82,0xA8DEE1,0xF3C1D8,0xAFE3CD,0xB9CEF8,0xECE1DD}
  for i=1,8 do
    local x,y=pair(i)
    local c=tones[i]
    if i==focus then panel(x,y,150,32,10,fg) end
    panel(x+2,y+2,146,28,8,c)
    label(x+13,y+7,names[i],fg,bold)
    icon(i,x+114,y+4,c,fg)
    if i==focus then arrow(x+99,y+11,fg) end
  end
end

-- Alloy
render[8]=function()
  frame()
  for x=0,4 do for y=0,5 do dot(198+7*x,8+y*6,2,0x757B7E) end end
  for i=1,8 do
    local x,y=slot(i)
    local hot=focus==i
    local c=hot and 0xFF8424 or 0xEFECE9
    panel(x,y,73,68,6,0x3B3B39)
    panel(x+1,y+1,71,65,5,hot and 0xB64312 or 0x959491)
    panel(x+1,y+1,71,60,5,c)
    box(x+4,y+2,65,1,on)
    tileLabel(i,x,y,c,fg)
    box(x+5,y+7,8,2,hot and 0x952F04 or 0xB4B4B2)
  end
end

-- Dusk
render[9]=function()
  fade(0,0,320,80,0,0x241733,0xE78066)
  mast(0x442139,fg,0xFFE3B0,accent)
  dot(203,59,17,0xFFE6A0)
  for x=0,319 do
    local y=round(62+4*sin(x*.12)+5*cos(x*.044)+1.5*sin(x*.82))
    box(x,y,1,80-y,0x77405A)
    y=round(68+4*sin(x*.089)+2*cos(x*.3))
    box(x,y,1,80-y,bg)
  end
  for i=1,8 do
    local x,y=7+(i-1)%4*78,75+floor((i-1)/4)*60
    local c=focus==i and card or bg
    if focus==i then panel(x,y,73,57,10,accent) panel(x+1,y+1,71,55,9,c) end
    icon(i,x+25,y+5,c,i<=4 and accent or second)
    centered(x+37,y+33,names[i],focus==i and accent or fg,bold)
  end
end

-- Black Dial
render[10]=function()
  frame()
  local x,y=160,124
  dot(x,y,57,0x3B342A) dot(x,y,55,card) dot(x,y,42,bg)
  for i=0,59 do
    local a=i*math.pi/30
    local r=i%5==0 and 45 or 49
    line(x+r*cos(a),y+r*sin(a),x+52*cos(a),y+52*sin(a),i%5==0 and accent or sub)
  end
  local a=(focus-1)*36
  lcd.drawAnnulus(x,y,54,57,(a+344)%360,(a+16)%360,rgb(accent))
  if focus<=8 then icon(focus,x-12,y-31,bg,accent) end
  centered(x,y-3,names[focus],fg,bold)
  centered(x,y+19,string.format("%02d / 10",focus),accent,tiny)
  for i=1,8 do
    local u,v=i<=4 and 6 or 222,54+(i-1)%4*36
    if focus==i then panel(u,v,92,31,4,accent) else box(u,v+31,92,1,card) end
    label(u+6,v+9,"0"..i,focus==i and on or sub,tiny)
    label(u+26,v+6,names[i],focus==i and on or fg,bold)
  end
end

-- Hot Pink
render[11]=function()
  local pink,ink,pale=0xFF248D,0x260925,0xFFE5F6
  box(0,0,320,197,pink)
  for x=0,319 do
    local y=round(70+27*sin(x*.027))
    box(x,y,1,197-y,0xF60675) box(x,y,1,3,0xFF78BE)
    y=round(151+25*sin(x*.025))
    box(x,y,1,197-y,0xFF67AD)
  end
  brand(8,6,pink,fg,ink)
  label(56,4,fit(homeName,173,mid),ink,mid)
  label(57,29,homeState.."   /   "..homeTag,ink,small)
  instruments(245,6,ink,ink)
  for i=1,8 do
    local x,y=pair(i)
    local t,c=focus==i and fg or ink,focus==i and ink or pale
    panel(x,y,150,32,16,ink)
    panel(x+1,y+1,148,30,15,c)
    icon(i,x+9,y+4,c,focus==i and accent or 0xDC0366)
    label(x+42,y+7,names[i],t,bold)
    if focus==i then
      dot(x+120,y+13,5,pink) dot(x+128,y+13,5,pink)
      lcd.drawFilledTriangle(x+115,y+14,x+133,y+14,x+124,y+23,rgb(pink))
      star(x+132,y+8,fg)
    else arrow(x+129,y+11,ink) end
  end
end

-- V-Fin
render[12]=function()
  local white,blue,red=0xF0F5FF,0x1947C7,0xD72C3D
  box(0,0,207,49,white) stripe(182,0,25,49,white)
  box(0,0,45,49,blue) stripe(25,0,24,49,blue)
  box(0,48,207,2,red) stripe(209,0,4,50,red) stripe(216,0,3,50,accent)
  brand(6,5,blue,white,accent)
  label(70,4,fit(homeName,129,mid),bg,mid)
  label(70,28,homeState.."   /   "..homeTag,blue,small)
  instruments(245,6,fg,accent)
  shell(111,66,98,102,12,0x6791EB) shell(112,67,96,100,11,blue)
  for j=-1,1,2 do for k=-1,1,2 do
    dot(160+39*j,117+40*k,3,bg) dot(160+39*j,117+40*k,2,white)
  end end
  dot(160,117,43,bg) dot(160,117,40,white) dot(160,117,34,bg)
  for j=0,11 do
    local a=j*math.pi/6
    local function pt(r,d) return round(160+r*cos(a+d)),round(117+r*sin(a+d)) end
    local x1,y1=pt(32,0)
    local x2,y2=pt(32,.4)
    local x3,y3=pt(11,.91)
    local x4,y4=pt(11,.59)
    lcd.drawFilledTriangle(x1,y1,x2,y2,x3,y3,rgb(0xA0BBDD))
    lcd.drawFilledTriangle(x1,y1,x3,y3,x4,y4,rgb(0x52698B))
  end
  dot(160,117,15,bg) dot(160,117,13,red) dot(160,117,9,bg)
  dot(160,117,6,0x03DAD7) dot(160,117,4,0xC1FFFB)
  local a=36*(focus-1)
  lcd.drawAnnulus(160,117,35,41,(a+343)%360,(a+17)%360,rgb(accent))
  shell(112,174,96,15,4,0x081326)
  for j=0,10 do stripe(116+7*j,176,4,11,accent) end
  box(198,176,6,11,red)
  for i=1,8 do
    local x,y=i<=4 and 5 or 216,55+((i-1)%4)*36
    local c,t=focus==i and blue or white,focus==i and white or bg
    shell(x,y,99,32,6,0x7A99B9) shell(x,y,99,30,6,c)
    box(x+87,y+3,8,2,focus==i and accent or red)
    icon(i,x+4,y+3,c,focus==i and accent or blue)
    label(x+32,y+6,names[i],t,bold)
  end
end

-- Brick
local bricks={0xD92337,0xFEC900,0x0467C4,0x008755,0x029151,0x1166B6,0xDC2033,0xFAC606}
local function studs(x,y,c)
  for j=0,1 do
    local xx=x+9+j*37
    panel(xx,y+2,18,8,4,blend(c,0x080D20,.32))
    panel(xx,y,18,7,3,blend(c,0xFFFFFF,.19))
    box(xx+4,y+1,10,1,blend(c,0xFFFFFF,.62))
  end
end
render[13]=function()
  panel(6,4,45,43,3,bricks[1])
  brand(9,6,bricks[1],fg,fg)
  panel(54,4,159,43,3,accent)
  label(64,4,fit(homeName,144,mid),bg,mid)
  label(65,28,homeState.."   /   "..homeTag,bg,small)
  instruments(245,6,fg,accent)
  box(5,51,310,144,0x384A60)
  for i=1,8 do
    local x,y=slot(i)
    local c=bricks[i]
    local t=(i==2 or i==8) and bg or fg
    panel(x,y+4,73,62,3,focus==i and fg or blend(c,bg,.48))
    local d=focus==i and 3 or 1
    panel(x+d,y+4+d,73-d*2,62-d*2,2,c)
    studs(x,y,c)
    icon(i,x+24,y+13,c,t)
    centered(x+36,y+39,names[i],t,bold)
    if focus==i then star(x+59,y+18,fg) end
  end
end

-- Violet Sync
local function hex(x,y,r,c)
  for n=-r,r do
    local d=math.max(0,math.abs(n)-floor(r*.58))
    local k=r-round(d*2.3)
    box(x-k,y+n,2*k+1,1,c)
  end
end
render[14]=function()
  frame()
  box(0,48,320,1,second)
  for i=1,8 do
    local x,y=37+(i-1)%4*70+floor((i-1)/4)*35,87+floor((i-1)/4)*72
    local c,t=focus==i and accent or card,focus==i and bg or fg
    hex(x,y,33,focus==i and accent or 0x8653C8)
    hex(x,y,31,bg) hex(x,y,30,c)
    icon(i,x-12,y-22,c,focus==i and bg or second)
    centered(x,y+3,names[i],t,bold)
  end
  for i=1,6 do
    stripe(274+i*5,61,3,13,accent)
    stripe(4+i*5,171,3,13,0xFF692C)
  end
end
local function homeScreen()
  pick()
  homeName,homeVolts,homeQuality,homeState,homeTag,homeBackup=homeHeader()
  lcd.clear(rgb(bg))
  render[style]()
  footer()
end

do
  local names=design.names
  function design.draw()
    local a=ui.appearance
    local savedStyle,savedLetter=style,letter
    style,letter=a.style,a.letter
    pick()
    lcd.clear(rgb(bg))
    label(10,4,"Appearance",fg,mid)
    right(309,10,"SD CARD",second,small)
    panel(9,34,302,57,7,card)
    brand(17,43,card,accent,second)
    local hot=a.index==1
    label(70,41,string.format("THEME    %02d / 14",style),sub,small)
    label(69,57,names[style],hot and accent or fg,mid)
    if hot then
      box(9,41,3,43,accent)
      right(300,54,a.edit and "<  >" or "ENT",accent,bold)
    end
    for i,c in ipairs(colors) do
      local x=7+(i-1)*22
      if style==i then panel(x,96,20,19,3,fg) end
      panel(x+2,98,16,15,2,c[1])
      box(x+5,102,10,7,c[4])
    end
    label(10,122,"LOGO",sub,small)
    right(309,122,a.edit and "Turn to change   /   ENT to finish" or "Hold ENT   Default",second,small)
    for i=1,4 do
      local x,selected=9+(i-1)*77,a.index==i+1
      panel(x,142,71,45,6,selected and accent or card)
      centered(x+35,147,string.sub(letter,i,i),selected and on or fg,DBLSIZE)
      if selected and a.edit then box(x+20,181,31,2,on) end
    end
    label(10,205,a.edit and "RTN   Undo" or "RTN   Cancel",sub,bold)
    panel(163,196,148,35,7,a.index==6 and accent or card)
    centered(237,204,"Save",a.index==6 and on or fg,bold)
    style,letter=savedStyle,savedLetter
  end
end

-- Native PA01 instrument panels. The shared controller owns drafts, write
-- checks and navigation. In particular, a highlighted cell is not a saved edit.
do
  local axes={"Roll","Pitch","Yaw"}
  local pageIcon={7,3,4,8,6,5,2}
  local function textIn(x,y,w,h,s,c,font,align)
    -- Keep unfamiliar values, names and units legible on small displays.
    if font==DBLSIZE and lcd.sizeText(s,font)>w then font=mid end
    if font==mid and lcd.sizeText(s,font)>w then font=bold end
    if font==bold and lcd.sizeText(s,font)>w then font=small end
    if font==small and lcd.sizeText(s,font)>w then font=tiny end
    if lcd.sizeText(s,font)>w then s=fit(s,w,font) end
    local height=font==DBLSIZE and 33 or font==mid and 23 or font==bold and 17 or font==small and 14 or 10
    local yy=y+floor((h-height)/2)-1
    if align==1 then right(x+w,yy,s,c,font)
    elseif align==0 then centered(x+floor(w/2),yy,s,c,font)
    else label(x,yy,s,c,font) end
  end
  local function axisColor(row)
    local light=style==2 or style==5 or style==7 or style==8
    return (light and {0xAC263D,0x056851,0x1150B7} or {0xFF899D,0x61E9BC,0x89C3FF})[row]
  end
  local function band(titleText,caption,which)
    lcd.clear(rgb(bg))
    local c,t=card,fg
    if style==2 or style==3 or style==5 or style==11 or style==12 or style==14 then c,t=accent,on end
    if style==12 then c,t=0x164ACD,fg end
    if style==11 then c,t=0xFF288D,0x200C22 end
    if style==13 then c,t=bricks[1],fg end
    box(0,0,320,35,c)
    if style==9 then fade(0,0,320,35,0,0x321E43,0xA54960) end
    if style==12 then
      stripe(168,0,9,35,0xFFCB30) stripe(181,0,5,35,0xE13438)
      stripe(189,0,12,35,0xEAF2FF) box(201,0,119,35,0xEAF2FF)
    elseif style==13 then
      box(0,32,112,3,accent) box(112,32,102,3,0x238AEA) box(214,32,106,3,0x1BBD75)
    elseif style==14 or style==3 then
      for j=0,3 do stripe(168+6*j,0,3,35,bg) end
    elseif style==6 then
      for i=0,3 do box(160+i*12,0,1,35,edge) box(155,i*10,47,1,edge) end
    elseif style==11 then star(171,13,fg) star(186,22,fg)
    elseif style==4 then
      for i=1,12 do dot(158+i*4,6+(i*37)%22,i%4==0 and 2 or 1,second) end
    elseif style==10 then
      for i=0,13 do box(151+i*4,1,1,i%4==0 and 10 or 5,accent) end
    else box(0,33,320,2,accent) end
    if which then icon(which,7,5,c,t) end
    textIn(which and 38 or 10,0,which and 110 or 138,35,titleText,t,mid)
    textIn(211,0,100,35,caption,style==12 and bg or t,bold,1)
  end
  local function hint(left,centerText,rightText)
    box(8,211,304,1,edge)
    label(9,219,left,sub,small)
    centered(160,219,centerText,accent,small)
    right(311,219,rightText,sub,small)
  end
  local function hot(i) return not ui.review and ui.index==i end
  local function clean(f,v)
    local s=valueText(f,v)
    if f.unit then s=string.sub(s,1,-#f.unit-2) end
    return s
  end
  local function tile(i,x,y,w,h)
    local active=hot(i)
    local b,c=active and accent or card,active and on or fg
    panel(x,y,w,h,math.min(6,radius),b)
    local f=ui.fields[i]
    if f.value~=f.start then box(x,y+4,3,h-8,active and on or accent) end
    return b,c
  end
  local function matrix(g)
    local pid=g.kind=="pid"
    local n=pid and 5 or 3
    local t=ui.fields[1].value
    local terms=pid and {"P","I","D max","D min","FF"}
      or t==3 and {"Center","Max","Expo"} or t==1 and {"Rate","Acro+","Expo"}
      or t==4 and {"RC rate","Max","Expo"} or t==2 and {"RC rate","Rate","Curve"} or {"RC rate","Super","Expo"}
    local left,width=pid and 55 or 44,pid and 52 or 54
    for j,term in ipairs(terms) do
      textIn(left+(j-1)*width,36,width-3,22,term,sub,pid and bold or small,0)
    end
    for k,axis in ipairs(axes) do
      local y=59+(k-1)*34
      local a=axisColor(k)
      panel(6,y+5,3,20,1,a)
      textIn(13,y,left-15,30,axis,a,pid and bold or small)
      for j=1,n do
        local i=g.ids[(k-1)*n+j]
        local f=ui.fields[i]
        local x,w=left+(j-1)*width,width-3
        local b,c=hot(i) and accent or card,hot(i) and on or fg
        if style==12 or style==14 or style==3 then shell(x,y,w,30,4,b)
        else panel(x,y,w,30,math.min(9,radius),b) end
        textIn(x+1,y,w-2,30,clean(f),c,mid,0)
        if f.value~=f.start then box(x+12,y+26,w-24,2,hot(i) and on or accent) end
      end
    end
  end
  local function graph(titleText,caption)
    textIn(209,36,105,22,titleText,second,bold,0)
    panel(209,59,105,77,math.min(7,radius),card)
    for i=1,3 do
      box(213+24*i,63,1,69,edge)
      box(213,63+17*i,97,1,edge)
    end
    textIn(209,137,105,21,caption,fg,small,0)
  end
  local function plot(fn,steps,limit,c,strong)
    local px,py
    for i=0,steps do
      local v=fn(i/steps)
      if not v then return end
      local x,y=214+94*i/steps,131-66*math.max(0,math.min(1,v/limit))
      if px then
        line(px,py,x,y,c)
        if strong then line(px,py-1,x,y-1,c) end
      end
      px,py=x,y
    end
    if strong then dot(round(px),round(py),3,c) end
  end
  local function rates()
    local axis=floor((ui.index-2)/3)+1
    local v=angularRate(ui.fields,ui.raw,axis,1)
    graph(valueText(ui.fields[1]),v and num(v).." deg/s" or "No curve")
    local limit=1
    for i=1,3 do limit=math.max(limit,angularRate(ui.fields,ui.raw,i,1) or 0) end
    for k=1,3 do
      local i=(axis-1+k)%3+1
      local c=axisColor(i)
      plot(function(x) return angularRate(ui.fields,ui.raw,i,x) end,28,limit,
        k==3 and c or blend(card,c,.58),k==3)
    end
  end
  local function throttle()
    local f=ui.fields
    local function sample(x)
      local m,e=f[11].value,f[12].value
      local d=round(100*x)-m
      local y=d>0 and 100-m or d<0 and m or 1
      local n=d*(100-e+floor(e*d*d/(y*y)))/10
      local v=10*m+(n<0 and math.ceil(n) or floor(n))
      if f[13].value==1 then v=v*f[14].value/100
      elseif f[13].value==2 then v=math.min(v,f[14].value*10) end
      return v
    end
    graph("Throttle","Nominal output")
    plot(sample,10,1000,accent,true)
  end
  local function rail(f,v,x,y,w,c,b,r)
    local function pos(n)
      return x+round(w*math.max(0,math.min(1,(n-f.min)/math.max(1,f.max-f.min))))
    end
    local endX=pos(v)
    box(x,y-1,w,3,blend(b,c,.25))
    if endX>x then box(x,y-1,endX-x,3,c) end
    if f.start~=v then box(pos(f.start)-1,y-r,2,r*2+1,c) end
    dot(endX,y,r,c)
    dot(endX,y,r-2,b)
  end
  local function rows(g)
    local osd=g.kind=="osd"
    local short=g.kind=="throttle"
    local tiles=g.kind=="tiles"
    local w=tiles and 152 or osd and 175 or short and 199 or 308
    local step=tiles and 40 or math.min(48,floor(120/#g.ids))
    local y0=40+floor((120-step*(tiles and 3 or #g.ids))/2)
    for k,i in ipairs(g.ids) do
      local x=tiles and 6+(k-1)%2*156 or 6
      local y=y0+(tiles and floor((k-1)/2) or k-1)*step
      local f,h=ui.fields[i],step-2
      local b,c=tile(i,x,y,w,h)
      local tone=hot(i) and on or second
      if tiles then
        textIn(x+8,y+1,w-16,16,f.name,c,small)
        textIn(x+8,y+16,w-16,h-16,valueText(f),tone,bold)
      else
        local titleWidth=short and 79 or osd and 103 or 144
        local titleText=short and ({"Midpoint","Expo","Mode","Limit"})[k] or f.name
        textIn(x+8,y,titleWidth,h,titleText,c,osd and small or bold)
        if not f.choices then
          local left=short and 87 or 158
          rail(f,f.value,x+left,y+floor(h/2),short and 47 or 69,tone,b,4)
        end
        local span=f.choices and w-titleWidth-20 or short and 51 or 68
        textIn(x+w-8-span,y,span,h,valueText(f),tone,osd and small or bold,1)
      end
    end
  end
  local function osdMap()
    local raw,f=ui.raw,ui.fields[ui.index]
    local count,profile=raw[#raw-6],raw[#raw-5]
    if profile<1 or profile>count then profile=1 end
    local rows=raw[2]==2 and 13 or 16
    local system=raw[2]==2 and "NTSC" or raw[2]==1 and "PAL" or "AUTO"
    local function active(v,k) return floor(v/2^(k-1))%2==1 end
    local function coord(item)
      local n=raw[item.pos]+256*raw[item.pos+1]
      return n%32+32*(floor(n/1024)%2),floor(n/32)%32
    end
    local X,Y=coord(f)
    textIn(187,39,127,18,system.." P"..profile.."   X"..X.." Y"..Y,sub,small,0)
    panel(186,59,128,74,math.min(5,radius),card)
    for j=1,3 do box(190+30*j,62,1,68,edge) end
    for j=1,2 do box(190,64+21*j,120,1,edge) end
    box(245,96,11,1,sub) box(250,91,1,11,sub)
    for i,item in ipairs(ui.fields) do
      local col,row=coord(item)
      if i~=ui.index and row<rows and col<30 and active(item.value,profile) then
        box(191+4*col,64+floor(62*row/(rows-1)),3,2,sub)
      end
    end
    if X<30 and Y<rows then
      local x,y=192+4*X,65+floor(62*Y/(rows-1))
      dot(x,y,5,accent) dot(x,y,2,active(f.value,profile) and on or card)
    else textIn(191,66,118,58,"Off screen",accent,bold,0) end
    local width=floor(131/count)
    for k=1,count do
      local x,enabled=186+(k-1)*width,active(f.value,k)
      panel(x,137,width-3,21,math.min(radius,5),enabled and accent or card)
      textIn(x,137,width-3,21,count==1 and valueText(f) or "P"..k,enabled and on or sub,small,0)
    end
  end
  local function segments(g)
    local profile=g.kind=="profiles"
    local step=profile and 56 or 30
    for k,i in ipairs(g.ids) do
      local f=ui.fields[i]
      local y=(profile and 44 or 40)+(k-1)*step
      local titleText=profile and (k==1 and "PID" or "Rate") or ({"Band","Channel","Power ID","Pit mode"})[k]
      local h=step-4
      local width=math.min(84,floor(232/(f.max-f.min+1)))
      if hot(i) then
        panel(6,y,73,h,math.min(radius,6),accent)
      elseif f.start~=f.value then box(6,y+4,3,h-8,accent) end
      textIn(10,y,65,h,titleText,hot(i) and on or fg,bold,0)
      for v=f.min,f.max do
        local x=85+(v-f.min)*width
        local selected=f.value==v
        local c=selected and on or fg
        panel(x,y,width-3,h,math.min(radius,6),selected and accent or card)
        textIn(x,y,width-3,profile and 34 or h,clean(f,v),c,profile and mid or bold,0)
        if profile and v==f.start then textIn(x,y+31,width-3,17,"Active",c,small,0) end
      end
    end
  end
  local function footer()
    local n=changed(ui.fields)
    if ui.review then
      panel(6,165,308,41,math.min(radius,8),accent)
      textIn(12,165,296,41,"Review "..n..(n==1 and " change" or " changes"),on,mid,0)
      return hint("RTN  Back","ENT  Review","Wheel  Move")
    end
    local f=ui.fields[ui.index]
    panel(6,165,308,41,math.min(radius,8),card)
    local compare=n>0 and 142 or 176
    textIn(14,166,compare-18,19,f.name,fg,bold)
    textIn(14,185,compare-18,19,"Orig "..valueText(f,f.start),sub,small)
    box(compare,172,1,27,edge)
    textIn(compare+4,165,(n>0 and 242 or 310)-compare-4,41,valueText(f),accent,mid,0)
    if n>0 then
      panel(246,171,62,29,math.min(radius,5),accent)
      textIn(246,171,62,29,n..(n==1 and " edit" or " edits"),on,bold,0)
    end
    local tip=n>0 and (ui.group==1 and "PAGE-  Review" or ui.group==#ui.groups and "PAGE+  Review" or "Wheel  Review") or #ui.groups>1 and "PAGE  Group" or "Wheel  Move"
    hint("RTN  Back",f.locked and "Read only" or "ENT  Edit",tip)
  end
  function desk.draw()
    if not ui.groups then desk.setup() end
    local g=ui.groups[ui.group]
    local id=ui.pageId
    local caption=#ui.groups>1 and g.name.."  "..ui.group.."/"..#ui.groups or "One per save"
    local titleText=pages[id].name
    if id==6 then
      titleText=titleText.." / "..valueText(ui.fields[6])
      caption=valueText(ui.fields[5])
    end
    band(titleText,caption,pageIcon[id])
    if g.kind=="pid" then matrix(g)
    elseif g.kind=="rates" then matrix(g) rates()
    elseif g.kind=="vtx" or g.kind=="profiles" then segments(g)
    else
      rows(g)
      if g.kind=="throttle" then throttle()
      elseif g.kind=="osd" then osdMap() end
    end
    footer()
  end
  function desk.detail()
    local f=ui.fields[ui.index]
    band(pages[ui.pageId].name,"Edit  /  "..fc.slot,pageIcon[ui.pageId])
    textIn(10,39,300,37,f.name,fg,mid,0)
    panel(14,78,292,55,radius,card)
    textIn(50,78,220,55,valueText(f,ui.edit),accent,DBLSIZE,0)
    centered(34,92,"-",ui.edit>f.min and fg or edge,mid)
    centered(286,92,"+",ui.edit<f.max and fg or edge,mid)
    if f.choices then
      local w=floor(296/(f.max-f.min+1))
      for v=f.min,f.max do
        local x=12+(v-f.min)*w
        panel(x,144,w-2,5,2,v==ui.edit and accent or edge)
      end
    else
      rail(f,ui.edit,21,147,278,accent,bg,6)
      label(15,156,clean(f,f.min),sub,small)
      right(305,156,clean(f,f.max),sub,small)
    end
    textIn(14,174,143,30,"Orig "..valueText(f,f.start),second,bold)
    textIn(161,174,145,30,"Hold ENT  Reset",sub,small,1)
    local many=not f.choices and f.max-f.min>10*f.step
    if many then
      local step=string.format("%g",10*f.step/f.scale)
      textIn(89,154,142,20,"PAGE  +/- "..step,second,small,0)
    end
    hint("RTN  Cancel","Wheel  Adjust","ENT  Done")
  end
  local function slots()
    local s=ui.slots
    band(s.restore and "Restore" or "Back up",string.sub(fc.uid,17).." / "..fc.slot)
    for i,name in ipairs(slotNames) do
      local active=s.index==i
      local auto=i<3
      local saved,bad=s.state[i]=="ready",s.state[i]=="bad"
      local y=42+30*(i-1)
      local c=active and on or auto and not s.restore and sub or fg
      local b=active and accent or card
      panel(6,y,308,27,math.min(radius,6),b)
      if i==1 then
        dot(21,y+10,5,c) dot(21,y+10,3,b)
        panel(14,y+11,14,10,2,c) box(20,y+14,2,4,b)
      elseif i==2 then
        dot(21,y+13,8,c) dot(21,y+13,6,b)
        box(20,y+8,2,6,c) box(20,y+13,5,2,c)
      else
        box(16,y+6,11,15,c)
        for j=0,3 do box(21-j,y+17+j,2*j+1,1,b) end
      end
      textIn(35,y,76,27,name,c,bold)
      local desc=i==1 and "Before first save" or i==2 and "Before last save"
        or s.restore and "Manual backup" or (saved or bad) and "Replace backup" or "Save here"
      textIn(117,y,114,27,desc,active and on or sub,small)
      local state=bad and "Check SD" or saved and "Saved" or "Empty"
      textIn(234,y,72,27,state,active and on or bad and second or saved and accent or sub,small,1)
    end
    textIn(6,189,308,22,"PIDs  /  Advanced PID  /  Rates  /  Filters",sub,small,0)
    hint("RTN  Back","ENT  Select","Wheel  Slot")
  end
  local function action(x,w,s,active)
    panel(x,179,w,28,math.min(radius,7),active and accent or card)
    textIn(x+5,179,w-10,28,s,active and on or fg,bold,0)
  end
  local function dialogView()
    local d=ui.dialog
    lcd.clear(rgb(bg))
    local n=math.ceil(#d.lines/5)
    if d.alert then
      local red,white=0xBD243B,0xFFFFFF
      box(0,0,320,38,red)
      dot(20,19,11,white) box(18,11,4,9,red) dot(20,25,2,red)
      textIn(39,0,273,38,d.title,white,mid)
      panel(6,45,308,39,math.min(radius,7),card)
      textIn(14,45,292,39,d.lines[1],fg,mid)
      for i=2,#d.lines do
        textIn(12,87+29*(i-2),296,29,d.lines[i],i==2 and fg or sub,bold)
      end
      action(6,308,d.back==listing and "Back to edits" or d.back==showSlots and "Back to slots" or "Back to home",true)
      return hint("","ENT  Acknowledge","")
    end
    box(0,0,320,36,accent)
    textIn(10,0,n>1 and 242 or 300,36,d.title,on,mid)
    if n>1 then textIn(255,0,55,36,d.page.." / "..n,on,bold,1) end
    -- The controller advances five lines at a time, including warning lines.
    -- Old values are explicitly labelled on every row of a multi-page review.
    for i=1,5 do
      local lineText=d.lines[5*(d.page-1)+i]
      local y=40+27*(i-1)
      if type(lineText)=="table" then
        panel(6,y,308,25,math.min(5,radius),card)
        textIn(12,y,121,25,lineText[1],fg,bold)
        textIn(137,y,85,25,"Orig "..lineText[2],sub,small,1)
        arrow(227,y+8,second)
        textIn(240,y,67,25,lineText[3],accent,bold,1)
      elseif lineText then
        textIn(10,y,300,25,lineText,i==1 and second or fg,bold)
      end
    end
    if d.go then
      action(6,151,"Cancel",d.option==1)
      action(163,151,d.page<n and "Next" or d.yes,d.option==2)
      hint("RTN  Back","ENT  Confirm",n>1 and "PAGE  More" or "Wheel  Select")
    else
      action(6,308,"OK",true)
      hint("","ENT  Continue","")
    end
  end
  local function flight()
    local status=ui.view=="status"
    local state=fc.blocked and "CHECK ARM" or tele.state
    local waiting=state=="DISARMED" and not status
    local fail=state=="FAILSAFE"
    local armed=state=="ARMED"
    lcd.clear(rgb(bg))
    brand(7,5,bg,accent,second)
    textIn(54,1,146,25,ui.craftName,fg,mid)
    textIn(54,25,146,19,"CRSF  /  "..tele.mode.."  /  READ ONLY",sub,small)
    panel(205,6,109,34,math.min(8,radius),fail and 0xBD243B or accent)
    textIn(208,6,103,34,waiting and "SYNC" or state,fail and 0xFFFFFF or on,bold,0)
    local function hero(x,name,v,unit,c)
      panel(x,49,152,56,math.min(8,radius),card)
      textIn(x+9,50,134,19,name,sub,small)
      textIn(x+8,67,105,36,v,fg,DBLSIZE)
      textIn(x+113,67,29,36,unit,c,mid,1)
    end
    hero(6,"VOLTAGE",num(tele.v,"%.1f"),"V",accent)
    hero(162,"LINK QUALITY",num(tele.lq),"%",second)
    local function stat(i,name,v,unit)
      local x=7+(i-1)%3*104
      local y=108+floor((i-1)/3)*40
      textIn(x+3,y,94,17,name,sub,small)
      textIn(x+3,y+15,94,23,v.." "..unit,fg,bold)
      if i<=3 then box(x+2,y+38,94,1,edge) end
    end
    local signal=tele.rssi
    if signal and signal~=0 then signal=-math.abs(signal) else signal=nil end
    stat(1,"Current",num(tele.amps,"%.1f"),"A")
    stat(2,"Used",num(tele.mah),"mAh")
    stat(3,"RX RSSI 1",num(signal),"dBm")
    stat(4,"TX power",num(tele.mw),"mW")
    stat(5,"RX SNR",num(tele.snr),"dB")
    stat(6,tele.alt and "Baro alt" or "GPS alt",num(tele.alt or tele.gpsalt,"%.1f"),"m")
    panel(6,190,308,23,math.min(radius,6),card)
    if armed or status then
      textIn(13,190,132,23,"GPS  "..num(tele.sats).." sats",second,small)
      textIn(148,190,159,23,"Speed  "..num(tele.speed).." km/h",fg,small,1)
    else
      local message=fail and "Failsafe detected" or state=="NO LINK" and "Waiting for CRSF telemetry" or
        state=="NO FM" and "Check FM in Discover new sensors" or waiting and "Checking flight mode" or
        "Flight status unknown. Settings locked."
      textIn(11,190,298,23,message,fg,bold,0)
    end
    textIn(7,214,306,25,status and "RTN  Back" or "RTN  Exit",accent,small,0)
  end
  local function busy()
    lcd.clear(rgb(bg))
    textIn(8,72,304,37,ui.note,fg,mid,0)
    panel(38,117,244,6,3,edge)
    panel(38+floor(getTime()/2)%189,117,56,6,3,accent)
    textIn(8,134,304,31,fc.writing and "Keep power on. Do not arm." or "MSP  /  CRSF",sub,bold,0)
    if not fc.writing then hint("","RTN  Cancel","") end
  end
  draw=function()
    pick()
    if ui.view=="home" then homeScreen()
    elseif ui.view=="flight" or ui.view=="status" then flight()
    elseif ui.view=="list" then desk.draw()
    elseif ui.view=="edit" then desk.detail()
    elseif ui.view=="slots" then slots()
    elseif ui.view=="busy" then busy()
    elseif ui.view=="dialog" then dialogView()
    elseif ui.view=="design" then design.draw() end
  end
end

else

local function icon(i,x,y,c,t)
  if icons[i]=="status" then gauge(x+20,y+21,16,t)
  else glyph(icons[i],x,y,c,t) end
end
local function hit(i,x,y,w,h)
  controls[i]={x,y,w,h}
  return focus==i
end
local function logo(x,y,base,top,lower)
  for i=1,4 do
    local col,row=(i-1)%2,floor((i-1)/2)
    glyph(string.sub(letter,i,i),x+30*col,y+30*row,base,row==0 and top or lower)
  end
  hit(0,x,y,58,58)
end
local function power(x,y,base,fg,volts,link)
  glyph("cell",x,y+3,base,volts)
  label(x+27,y,voltsText,fg,#voltsText>4 and small or bold)
  glyph("link",x+78,y+3,base,link)
  label(x+102,y,qualityText,fg,#qualityText>3 and small or bold)
end
local function nameButton(x,y,w,h,base,fg,accent,font)
  local r=(style==2 or style==3 or style==6 or style==12) and 3 or 11
  local face=blend(base,fg,.065)
  panel(x,y,w,h,r,blend(base,fg,.23))
  panel(x+1,y+1,w-2,h-2,r-1,face)
  local narrow=w<150
  local avail=w-(narrow and 8 or 44)
  local size=font or mid
  if lcd.sizeText(ui.craftName,size)>avail then size=bold end
  local s=fit(ui.craftName,avail,size)
  local _,th=lcd.sizeText(s,size)
  local cy=y+floor(h/2)
  if narrow then
    centered(x+floor(w/2),y+6,s,fg,size)
  else
    label(x+9,cy-floor(th/2),s,fg,size)
  end
  -- Settings symbol belongs to the same touch target as the whole name.
  local gx,gy=x+w-18,cy
  if narrow then gx,gy=x+floor(w/2),y+h-15 end
  for k=0,7 do
    local a=k*math.pi/4
    dot(round(gx+8*cos(a)),round(gy+8*sin(a)),2,accent)
  end
  dot(gx,gy,8,accent)
  dot(gx,gy,4,face)
  hit(11,x,y,w,h)
end
local function exitButton(x,y,base,ink)
  local r=(style==3 or style==6 or style==12 or style==14) and 3 or 8
  panel(x,y+3,46,28,r,blend(base,ink,.49))
  panel(x+1,y+4,44,26,r-1,blend(base,ink,.12))
  centered(x+23,y+9,"EXIT",ink,small)
  hit(12,x,y,46,35)
end
local function topbar(bg,fg,sub,a,b,ok,link)
  logo(12,10,bg,a,b)
  nameButton(79,12,227,52,bg,fg,a)
  exitButton(312,7,bg,fg)
  panel(364,12,104,25,11,blend(bg,ok,0.15))
  dot(377,24,3,ok)
  label(387,16,"DISARMED",ok,small)
  power(323,42,bg,fg,a,link or b)
end
local function action(i,x,y,w,h,r,bg,fg)
  hit(i,x,y,w,h)
  panel(x,y,w,h,r,bg)
  local dx=floor((w-lcd.sizeText(title[i],bold)-31)/2)
  icon(i,x+dx,y+floor(h/2)-12,bg,fg)
  label(x+dx+31,y+floor(h/2)-10,title[i],fg,bold)
end
local function footer(bg,fg,sub,btn,accent,onAccent,r)
  box(12,259,456,1,blend(bg,fg,.13))
  glyph("sd",10,273,bg,accent)
  label(50,267,"SD backups",sub,small)
  label(50,284,backupText,fg,bold)
  for i=9,10 do
    local active=focus==i
    local c=active and accent or (i==9 and blend(bg,accent,.15) or btn)
    local t=active and onAccent or (i==9 and accent or fg)
    action(i,198+135*(i-9),267,134-(i==9 and 7 or 0),44,r,c,t)
  end
end
local function arrow(x,y,c)
  box(x,y,10,2,c)
  box(x+8,y,2,10,c)
  line(x,y+9,x+8,y+1,c)
  line(x,y+10,x+8,y+2,c)
end


-- 01 / Pulse
render[1]=function()
  local bg,fg,sub,mint,ink=0x0B101A,0xF4F8FF,0xA1B1C8,0x45E6CD,0x072730
  local tones={mint,0x6DBAFF,0xB49AFE,0xFFBD6F,0x6DBAFF,0xFFBD6F,mint,0xBAC7DF}
  lcd.clear(rgb(bg))
  topbar(bg,fg,sub,mint,fg,0x68F4B4,0x6DBAFF)
  for i=1,8 do
    local x,y=12+((i-1)%4)*116,78+floor((i-1)/4)*89
    local hot=hit(i,x,y,108,81)
    local c=hot and mint or 0x1A2332
    panel(x,y,108,81,10,hot and 0x8EFFE0 or 0x293549)
    panel(x+1,y+1,106,79,9,c)
    icon(i,x+34,y+10,c,hot and ink or tones[i])
    centered(x+54,y+50,title[i],hot and ink or fg,bold)
  end
  footer(bg,fg,sub,0x1A2332,mint,ink,9)
end

-- 02 / Swiss
render[2]=function()
  local bg,fg,red,sub,hair=0xF5F3EA,0x151718,0xE83B20,0x565754,0xC5C5BC
  lcd.clear(rgb(bg))
  logo(12,10,bg,red,red)
  nameButton(80,11,227,55,bg,fg,red)
  exitButton(422,6,bg,fg)
  label(322,13,"DISARMED",fg,bold)
  power(323,43,bg,fg,red,fg)
  box(12,78,456,2,fg)
  for i=1,8 do
    local col,row=floor((i-1)/4),(i-1)%4
    local x,y=12+col*233,80+row*44
    local active=hit(i,x,y,223,44)
    local c=active and bg or fg
    if active then box(x,y,223,44,red) else box(x,y+43,223,1,hair) end
    label(x+9,y+13,"0"..i,active and bg or red,small)
    label(x+44,y+7,title[i],c,mid)
    arrow(x+198,y+16,c)
  end
  box(12,255,456,2,fg)
  label(13,268,"SD BACKUPS",sub,small)
  label(13,286,backupText,fg,bold)
  for i=9,10 do
    local x=172+(i-9)*151
    action(i,x,266,145,44,0,focus==i and red or (i==9 and fg or 0xDEDCD3),
        (focus==i or i==9) and bg or fg)
  end
end

-- 03 / Apex
local function cut(x,y,w,h,d,c)
  box(x,y,w,h-d,c)
  for k=1,d do box(x,y+h-d+k-1,w-k,1,c) end
end
local function stripe(x,y,w,h,c)
  for k=0,h-1 do box(x+floor((h-k)*.48),y+k,w,1,c) end
end
render[3]=function()
  local bg,ink,base,a,fg,sub=0x0D0F0D,0x11150E,0x222521,0xD1FF2B,0xF4F7EB,0xB3BCAB
  lcd.clear(rgb(bg))
  box(0,0,254,78,a)
  stripe(210,0,79,78,a)
  stripe(295,0,8,78,a)
  stripe(309,0,3,78,a)
  logo(12,10,a,ink,ink)
  nameButton(79,12,209,52,a,ink,ink)
  label(344,14,"DISARMED",a,small)
  exitButton(425,5,bg,a)
  power(329,40,bg,fg,a,a)
  for i=1,8 do
    local x,y=10+(i-1)%4*117,88+floor((i-1)/4)*82
    local active=hit(i,x,y,109,75)
    local c,t=active and a or base,active and ink or fg
    cut(x,y,109,75,11,c)
    box(x,y,109,1,active and 0xEDFF8C or 0x424633)
    icon(i,x+5,y+5,c,active and ink or a)
    for k=0,2 do stripe(x+79+k*7,y+10,4,10,active and ink or 0x4A5044) end
    label(x+10,y+46,title[i]=="PIDs" and title[i] or string.upper(title[i]),t,bold)
  end
  box(10,255,460,1,0x3B4039)
  label(11,264,"SD BACKUPS",sub,small)
  label(11,282,backupText,fg,bold)
  for i=9,10 do
    local x=182+(i-9)*148
    local t=focus==i and ink or (i==9 and a or fg)
    local c=focus==i and a or base
    hit(i,x,265,140,45)
    cut(x,265,140,45,10,c)
    icon(i,x+14,275,c,t)
    label(x+47,277,string.upper(title[i]),t,bold)
  end
end

-- 04 / Orbit
render[4]=function()
  local bg,fg,muted,pink=0x15122B,0xFFFAFF,0xC4B8E9,0xFFB5DB
  local tones={pink,0x9CCFFF,0xC7A1FF,0xFFC4A0,0x9EF5DB,0xFFAECA,0xA4A7FF,0xD2C6FF}
  lcd.clear(rgb(bg))
  topbar(bg,fg,muted,pink,0xB59BFF,0x7AE5CD)
  fade(0,76,480,90,0,bg,0x38245D)
  fade(0,166,480,90,0,0x38245D,bg)
  for x=0,479 do
    local y=round(224-x*.27+16*sin(x*.015))
    box(x,y,1,1,0x5D4088)
    box(x,y+6,1,1,0x493572)
  end
  for i=1,114 do
    local x,y=2+(i*137+i*i*31)%476,80+(i*63+i*i*19)%166
    local c=blend(bg,pink,.22+(i%4)*.07)
    if i%9==0 then box(x,y,1,5,c) box(x-2,y+2,5,1,c) else box(x,y,1,1,c) end
  end
  for i=1,8 do
    local x,y=63+118*((i-1)%4),110+floor((i-1)/4)*90
    local active=hit(i,x-53,y-32,106,85)
    local a=tones[i]
    local c=active and a or blend(bg,a,.19)
    dot(x,y+2,31,0x241A40)
    dot(x,y,31,active and 0xFFF0FC or blend(bg,a,.45))
    dot(x,y,30,c)
    icon(i,x-20,y-18,c,active and 0x231534 or a)
    centered(x,y+35,title[i],active and a or fg,bold)
  end
  footer(bg,fg,muted,0x302948,pink,0x261738,22)
end

-- 05 / Terrain
local function contours()
  for k=0,20 do
    local prev
    for x=0,151,2 do
      local t=k/20
      local y=round(10+275*t+24*sin(x*.039+t*8)+15*cos(x*.053-t*12))
      if prev and y>=0 and y<320 and prev>=0 and prev<320 then
        local edge = y<78 or (y>148 and y<257)
        line(x-2,prev,x,y,edge and (k%4==0 and 0x38564A or 0x2C4D41) or 0x244237)
      end
      prev=y
    end
  end
end
render[5]=function()
  local bg,rail,fg,sub,white,sand,orange=0xE8E7DA,0x1E3B30,0x17372B,0x496355,0xFAFAF0,0xD7DEB1,0xFFB35A
  lcd.clear(rgb(bg))
  box(0,0,152,320,rail)
  contours()
  box(8,7,66,66,rail)
  logo(12,11,rail,sand,white)
  exitButton(94,19,rail,white)
  nameButton(9,83,134,59,rail,white,sand,bold)
  panel(12,157,126,25,6,sand)
  dot(26,169,3,rail)
  label(39,161,"DISARMED",rail,small)
  glyph("cell",12,198,rail,orange)
  label(39,195,voltsText,white,small)
  glyph("link",83,198,rail,sand)
  label(105,195,qualityText,white,small)
  box(12,248,127,1,0x668579)
  label(12,262,"SD BACKUPS",sand,small)
  label(12,282,backupText,white,bold)
  for i=1,8 do
    local x,y=163+(i-1)%2*157,11+floor((i-1)/2)*61
    local active=hit(i,x,y,149,54)
    local col=active and rail or white
    panel(x,y+1,149,54,9,0xC8C9B9)
    panel(x,y,149,54,9,col)
    icon(i,x+10,y+9,col,active and orange or sub)
    label(x+59,y+17,title[i],active and white or fg,bold)
  end
  for i=9,10 do
    local c=focus==i and orange or (i==9 and 0xCBD7B8 or 0xDBDCCD)
    action(i,163+(i-9)*157,261,149,48,9,c,rail)
  end
end

-- 06 / Blueprint
local function guide(x,y,c)
  box(x-3,y,7,1,c)
  box(x,y-3,1,7,c)
end
render[6]=function()
  local bg,fg,soft,faint,a=0x1039AF,0xFFFFFF,0xA8D1FF,0x4168C7,0x76F8FD
  lcd.clear(rgb(bg))
  logo(12,10,bg,fg,fg)
  nameButton(79,12,227,52,bg,fg,a)
  exitButton(316,7,bg,fg)
  right(465,16,"DISARMED",a,small)
  power(323,42,bg,fg,a,a)
  local x0,y0=12,82
  for i=0,16 do box(x0+round(28.5*i),y0,1,172,0x2148B3) end
  for i=0,8 do box(x0,y0+round(21.5*i),456,1,0x2148B3) end
  for i=1,8 do
    local x,y=x0+(i-1)%4*114,y0+floor((i-1)/4)*86
    local active=hit(i,x,y,114,86)
    local c,t=active and fg or bg,active and bg or fg
    if active then box(x+4,y+4,107,79,c) end
    label(x+10,y+8,"0"..i,active and bg or soft,tiny)
    icon(i,x+37,y+14,c,active and bg or a)
    centered(x+57,y+54,title[i],t,bold)
  end
  for i=0,4 do box(x0+114*i,y0,1,172,faint) end
  for i=0,2 do box(x0,y0+86*i,456,1,faint) end
  for col=0,4 do for row=0,2 do guide(x0+114*col,y0+86*row,soft) end end
  label(13,268,"SD BACKUPS",soft,small)
  label(13,285,backupText,fg,bold)
  for i=9,10 do
    local x=184+145*(i-9)
    box(x,265,139,45,soft)
    local c=focus==i and a or (i==9 and 0x2453C8 or bg)
    action(i,x+1,266,137,43,0,c,focus==i and bg or fg)
  end
end

-- 07 / Sorbet
render[7]=function()
  local bg,fg,sub,accent=0xFFF8ED,0x252035,0x6B6071,0xEB512C
  local colors={0xFF845F,0xC7B0FC,0xF8D672,0xB4E3E7,0xE8C6DC,0xB4E1C2,0xBCCDF7,0xE7DFD3}
  lcd.clear(rgb(bg))
  topbar(bg,fg,sub,accent,fg,0x186542)
  for i=1,8 do
    local big=i<3
    local x=12+(big and (i-1)*231 or (i-3)%3*154)
    local y=79+(big and 0 or 75+floor((i-3)/3)*53)
    local w,h=big and 225 or 148,big and 69 or 47
    local hot=hit(i,x,y,w,h)
    local c=colors[i]
    if hot then panel(x,y,w,h,14,fg) end
    local b=hot and 3 or 0
    panel(x+b,y+b,w-2*b,h-2*b,14-b,c)
    if big then
      label(x+15,y+11,title[i],fg,mid)
      label(x+16,y+39,i==1 and "Telemetry" or "Switch setup",fg,small)
      icon(i,x+134,y+17,c,fg)
      arrow(x+197,y+15,fg)
    else
      icon(i,x+9,y+5,c,fg)
      label(x+56,y+13,title[i],fg,bold)
    end
  end
  label(14,267,"SD backups",sub,small)
  label(14,285,backupText,fg,bold)
  for i=9,10 do
    local c=focus==i and 0xF8946D or (i==9 and fg or 0xE8E3D9)
    action(i,180+147*(i-9),267,141,44,22,c,(i==9 and focus~=i) and bg or fg)
  end
end

-- 08 / Alloy
local function keycap(x,y,w,h,hot)
  panel(x,y,w,h,9,0x202123)
  panel(x+1,y+1,w-2,h-2,8,0x575858)
  local a=hot and 0xFF8F46 or 0xFAF9F4
  local b=hot and 0xEB4A08 or 0xC4C4C0
  panel(x+2,y+3,w-4,h-5,7,hot and 0x963607 or 0x8F908E)
  fade(x+2,y+1,w-4,h-7,7,a,b)
  fade(x+3,y+3,w-6,h-11,6,blend(a,b,.21),blend(a,b,.69))
  box(x+10,y+2,w-20,1,hot and 0xFFB787 or 0xFFFFFF)
  return blend(a,b,.43)
end
render[8]=function()
  local bg,fg,sub,orange,screen=0xCDCEC8,0x242424,0x454748,0xF45619,0x232421
  lcd.clear(rgb(bg))
  logo(13,10,bg,fg,fg)
  nameButton(80,11,173,54,bg,fg,fg,bold)
  for i=0,4 do
    for j=0,6 do
      local x,y=260+i*7,18+j*7
      dot(x,y+1,2,0xEFF0EB)
      dot(x,y,2,0x838582)
      dot(x,y,1,0x454642)
    end
  end
  panel(304,10,165,59,7,0xECEDE7)
  panel(304,9,165,58,7,0x555651)
  panel(306,11,161,54,6,screen)
  exitButton(313,9,screen,0xFFF2C8)
  dot(372,24,3,0xCCFA87)
  label(382,16,"DISARMED",0xCCFA87,small)
  power(316,38,screen,0xFFF2C8,0xFFAD5A,0xFFAD5A)
  box(0,78,480,182,0x4B4C4B)
  box(0,78,480,2,0x2E2F2E)
  for i=1,8 do
    local x,y=10+(i-1)%4*116,87+floor((i-1)/4)*83
    local hot=hit(i,x,y,112,81)
    local c=keycap(x,y,112,81,hot)
    icon(i,x+36,y+8,c,fg)
    centered(x+56,y+47,title[i],fg,bold)
    panel(x+11,y+11,10,4,2,hot and 0x69230D or 0xAEAFAB)
  end
  box(0,260,480,1,0xFCFCF9)
  glyph("sd",10,274,bg,fg)
  label(51,269,"SD backups",sub,small)
  label(51,286,backupText,fg,bold)
  for i=9,10 do
    local x=177+148*(i-9)
    hit(i,x,267,143,47)
    local c=keycap(x,267,143,47,focus==i)
    icon(i,x+20,276,c,fg)
    label(x+53,278,title[i],fg,bold)
  end
end

-- 09 / Dusk
local function landscape()
  fade(0,0,480,85,0,0x25193F,0xAF4E72)
  fade(0,71,480,34,0,0x9B466C,0xFFAC72)
  for j=-27,27 do
    local r=round(sqrt(27*27-j*j))
    if j<7 or j%5~=2 then
      box(305-r,76+j,2*r+1,1,blend(0xFFF6C7,0xFF7341,(j+27)/54))
    end
  end
  for i=1,3 do
    local x,y=243+i*12,57+(i%2)*3
    line(x-3,y-2,x,y,0x442443)
    line(x,y,x+3,y-2,0x442443)
  end
  for _,range in ipairs({
    {0xAA4863, {79,72,79,77,82,69,66,74,79,72,78,68,74,79,89,83,89,74,81,71,72,63,64,70,61}},
    {0x753955, {68,69,73,78,82,77,82,86,85,77,85,92,91,86,83,91,93,88,78,75,82,88,79,72,76}},
    {0x482748, {83,80,83,90,84,83,91,93,88,92,91,94,96,95,97,95,91,86,89,82,86,85,88,83,75}},
    {0x221728, {88,90,91,93,99,96,99,96,100,97,101,101,102,101,100,99,99,98,96,92,89,93,88,87,81}}
  }) do
    local points=range[2]
    for x=0,479 do
      local i,t=floor(x/20)+1,(x%20)/20
      local y=round(points[i]*(1-t)+points[i+1]*t+sin(x*.91)*.5+sin(x*.32)*1.15)
      box(x,y,1,106-y,range[1])
    end
  end
end
render[9]=function()
  local bg,fg,dim,orange=0x221728,0xFFF5EA,0xECC4C3,0xFFAB81
  lcd.clear(rgb(bg))
  landscape()
  logo(12,10,0x542B53,0xFFDEA1,0xFFF5F1)
  nameButton(79,8,227,44,0x421C3C,fg,orange)
  exitButton(316,1,0x421C3C,fg)
  right(466,11,"DISARMED",fg,small)
  power(324,34,0x68335A,fg,0xFFE3BA,0xFFE3BA)
  local hues={orange,0xFFCD85,0xFF9F93,0xFE91B9,0xE4B1E9,0xFD99BA,0xFFAF95,0xFFCDB1}
  for i=1,8 do
    local x,y=12+(i-1)%4*116,107+floor((i-1)/4)*75
    local active=hit(i,x,y,108,71)
    local c=active and 0x543243 or bg
    if active then
      panel(x,y,108,71,14,0xFFBD97)
      panel(x+1,y+1,106,69,13,c)
    end
    icon(i,x+34,y+6,c,hues[i])
    centered(x+54,y+44,title[i],active and orange or fg,bold)
  end
  footer(bg,fg,dim,0x422D43,orange,bg,13)
end

-- 10 / Black Dial
local function dial(i,fg,gold)
  local x,y=240,166
  dot(x,y,88,0x393834)
  dot(x,y,87,0x0E0F10)
  dot(x,y,70,0x3F3B34)
  dot(x,y,69,0x171717)
  dot(x,y,62,0x222120)
  dot(x,y,61,0x161616)
  for k=0,79 do
    local angle=math.pi*k/40
    local a,b=cos(angle)*dialScale,sin(angle)
    local len=k%8==0 and 11 or (k%4==0 and 7 or 4)
    local t=k%8==0 and fg or 0x746B5D
    line(x+83*a,y+83*b,x+(83-len)*a,y+(83-len)*b,t)
  end
  local ang=(i-1)*36
  lcd.drawAnnulus(x,y,81,86,(ang+346)%360,(ang+14)%360,rgb(gold))
  local a=(ang-90)*math.pi/180
  dot(round(x+dialScale*72*cos(a)),round(y+72*sin(a)),4,gold)
  if i<=8 then
    icon(i,x-20,y-38,0x161616,gold)
  else
    icon(i,x-12,y-32,0x161616,gold)
  end
  centered(x,y+1,title[i],fg,mid)
  centered(x,y+32,string.format("%02d / 10",i),gold,tiny)
end
render[10]=function()
  local bg,fg,muted,a=0x090A0B,0xF5EFDF,0xC4B699,0xFFC16C
  lcd.clear(rgb(bg))
  topbar(bg,fg,muted,a,fg,a)
  for i=1,8 do
    local x,y=i<=4 and 12 or 336,78+(i-1)%4*45
    local active=hit(i,x,y,132,41)
    local c,t=active and a or bg,active and bg or fg
    if active then panel(x,y,132,41,6,c)
    elseif (i-1)%4<3 then box(x,y+42,132,1,0x302D27) end
    label(x+8,y+12,"0"..i,active and bg or muted,small)
    label(x+38,y+10,title[i],t,bold)
  end
  dial(focus,fg,a)
  footer(bg,fg,muted,0x242321,a,bg,6)
end

-- 11 / Hot Pink
local function twinkle(x,y,r,c)
  for n=-r,r do
    local d=round(r*.38*(1-math.abs(n)/r)^3)
    box(x-d,y+n,2*d+1,1,c)
    box(x+n,y-d,1,2*d+1,c)
  end
end

render[11]=function()
  local pink,ink,milk,blush=0xFF248D,0x250B25,0xFFFAF8,0xFFCEE3
  lcd.clear(rgb(pink))
  for x=0,479,2 do
    local y=round(114+46*sin(x/89))
    box(x,y,2,320-y,0xFB0078)
    box(x,y+3,2,4,0xFF7DB5)
    local y2=round(238-47*sin(x/92))
    box(x,y2,2,320-y2,0xFF5CA8)
    box(x,y2+4,2,2,blush)
  end
  logo(13,12,pink,ink,ink)
  logo(11,9,pink,milk,milk)
  nameButton(79,12,227,52,pink,ink,ink)
  exitButton(313,6,pink,ink)
  panel(365,10,104,28,14,ink)
  dot(378,24,3,0xFF72BC)
  label(388,16,"DISARMED",milk,small)
  power(324,43,pink,ink,ink,ink)
  for i=1,8 do
    local x,y=11+(i-1)%2*234,79+floor((i-1)/2)*45
    local active=hit(i,x,y,224,40)
    local c,t=active and ink or 0xFFE7F3,active and milk or ink
    panel(x+1,y+3,224,39,19,0x9A084E)
    panel(x,y,224,39,19,ink)
    panel(x+1,y+1,222,37,18,c)
    if not active then box(x+19,y+1,186,2,milk) end
    icon(i,x+12,y+1,c,active and 0xFF72BB or 0xD80062)
    label(x+64,y+10,title[i],t,bold)
    if i==1 and active then
      stamp("heart",x+171,y+1,ramp(c,{0x871047,0xFFFFFF,0xFFBEDC,0xBF0061,0xFF0059,0xFF7DB9}))
      twinkle(x+175,y+6,4,milk)
    elseif active then
      twinkle(x+194,y+20,9,0xFF6BAE)
      twinkle(x+204,y+13,4,milk)
    else
      arrow(x+191,y+15,ink)
    end
  end
  panel(9,265,462,47,22,ink)
  label(28,269,"SD backups",0xFFACD6,small)
  label(28,285,backupText,milk,bold)
  for i=9,10 do
    local c=focus==i and milk or (i==9 and 0xFF78B4 or ink)
    action(i,187+(i-9)*142,269,137,39,19,c,c==ink and milk or ink)
  end
end

-- 12 / V-Fin
local function armor(x,y,w,h,k,c)
  box(x,y+k,w,h-k*2,c)
  for j=0,k-1 do
    box(x+k-j,y+j,w-k+j,1,c)
    box(x,y+h-j-1,w-k+j,1,c)
  end
end
local function turbine(x,y,blue,red,gold)
  local dark=0x101C32
  armor(x-73,y-70,146,140,15,0x08162B)
  armor(x-71,y-68,142,136,14,0x446EE4)
  armor(x-69,y-66,138,132,13,blue)
  for _,j in ipairs({-1,1}) do
    for _,k in ipairs({-1,1}) do
      local dx,dy=x+j*52,y+k*51
      dot(dx,dy,5,dark)
      dot(dx,dy,3,0xA9B7D2)
      line(dx-1,dy+2,dx+2,dy-1,dark)
    end
  end
  dot(x,y,59,0x0D1D38)
  dot(x,y,56,0x9BAEC9)
  dot(x,y,53,0xEBF2FA)
  dot(x,y,47,dark)
  for k=0,11 do
    local theta=k*math.pi/6
    local function pt(r,a)
      return round(x+dialScale*r*cos(theta+a)),round(y+r*sin(theta+a))
    end
    local x1,y1=pt(44,0)
    local x2,y2=pt(44,.39)
    local x3,y3=pt(18,.85)
    local x4,y4=pt(18,.51)
    lcd.drawFilledTriangle(x1,y1,x2,y2,x3,y3,rgb(0x7891B0))
    lcd.drawFilledTriangle(x1,y1,x4,y4,x3,y3,rgb(0x415775))
    line(x1,y1,x2,y2,0xBECEE0)
  end
  dot(x,y,23,0x0B1B39)
  dot(x,y,20,red)
  dot(x,y,15,0x90263A)
  dot(x,y,13,0x182241)
  dot(x,y,9,0x17CFCE)
  dot(x,y,6,0xAEFFF6)
  local angle=(focus-1)*36
  lcd.drawAnnulus(x,y,49,58,(angle+342)%360,(angle+18)%360,rgb(gold))
end
render[12]=function()
  local bg,ink,white,blue,red,gold=0x15243A,0x10203A,0xEEF4FD,0x1947C7,0xD82D39,0xFFCE38
  lcd.clear(rgb(bg))
  box(0,0,254,75,white)
  stripe(210,0,78,75,white)
  box(0,0,79,75,blue)
  stripe(40,0,26,75,blue)
  logo(10,8,blue,white,gold)
  nameButton(102,12,188,48,white,ink,blue)
  box(0,72,288,3,red)
  stripe(292,0,4,75,red)
  stripe(299,0,3,75,gold)
  exitButton(332,4,bg,white)
  dot(387,21,3,0x4AF1CC)
  label(396,13,"DISARMED",0x62F7D2,small)
  power(326,39,bg,white,gold,0x8CD9FF)
  turbine(240,151,blue,red,gold)
  armor(169,225,142,25,6,0x49617A)
  armor(171,227,138,21,5,0x081629)
  for n=0,12 do stripe(175+n*9,230,5,15,gold) end
  box(297,230,8,15,red)
  for i=1,8 do
    local x,y=i<=4 and 8 or 322,83+(i-1)%4*43
    local active=hit(i,x,y,150,39)
    local c,t=active and blue or white,active and white or ink
    armor(x,y,150,39,8,active and 0x84AAFF or 0x94A9C2)
    armor(x+1,y+1,148,35,7,c)
    icon(i,x+8,y+1,c,active and gold or 0x2144A1)
    label(x+54,y+8,title[i],t,bold)
    box(x+136,y+4,10,4,active and gold or red)
    box(x+136,y+10,10,1,active and 0xC4D1FA or 0x859AB4)
  end
  box(9,258,462,1,0x435270)
  glyph("sd",10,275,bg,gold)
  label(52,268,"SD backups",0xB3C8E2,small)
  label(52,285,backupText,white,bold)
  for i=9,10 do
    local x=184+(i-9)*147
    local c,t=focus==i and gold or (i==9 and red or 0x304563),focus==i and ink or white
    hit(i,x,268,141,43)
    armor(x,268,141,43,8,c)
    icon(i,x+17,277,c,t)
    label(x+52,279,title[i],t,bold)
  end
end

-- 13 / Brick
local function oval(x,y,rx,ry,c)
  for n=-ry,ry do
    local dx=round(rx*sqrt(1-(n/(ry+.22))^2))
    box(x-dx,y+n,2*dx+1,1,c)
  end
end
local function peg(x,y,c)
  local hi,lo=blend(c,0xFFFFFF,.56),blend(c,0x160F20,.44)
  oval(x+3,y+7,14,6,blend(c,0x171321,.26))
  oval(x,y+6,13,6,lo)
  box(x-13,y,27,7,lo)
  oval(x-1,y+5,12,6,c)
  box(x-12,y,4,8,blend(c,0xFFFFFF,.25))
  box(x+7,y,4,8,blend(c,0x140716,.21))
  oval(x,y,13,6,hi)
  oval(x,y+1,12,5,blend(c,0xFFFFFF,.19))
  box(x-7,y-4,9,1,hi)
end
local function brick(i,x,y,c,t,ink)
  local hot=hit(i,x,y,108,78)
  if hot then y=y-3 end
  panel(x+2,y+11,110,68,4,0x0F1926)
  if hot then panel(x-3,y+4,114,76,5,0xFFFFFF) end
  local slab=blend(c,0xFFFFFF,.15)
  panel(x,y+7,108,70,3,blend(c,0x0C1328,.42))
  panel(x,y+7,108,66,3,slab)
  box(x+3,y+8,102,1,blend(c,0xFFFFFF,.56))
  box(x+1,y+30,106,44,c)
  box(x+1,y+30,106,1,blend(c,0xFFFFFF,.64))
  box(x+1,y+31,2,42,blend(c,0xFFFFFF,.21))
  box(x+104,y+31,3,42,blend(c,ink,.20))
  box(x+3,y+73,101,2,blend(c,ink,.12))
  peg(x+27,y+12,c)
  peg(x+80,y+12,c)
  local distance=floor((108-37-lcd.sizeText(title[i],bold))/2)
  if icons[i]=="status" then gauge(x+distance+15,y+54,12,t)
  else glyph("mini"..icons[i],x+distance,y+38,c,t) end
  label(x+distance+37,y+42,title[i],t,bold)
end
render[13]=function()
  local base,ink,white,red,yellow,blue,green=0x374659,0x101C2B,0xFFFEF6,0xDE182A,0xFFCC08,0x0064BD,0x00884A
  local colors={red,yellow,blue,green,green,blue,red,yellow}
  lcd.clear(rgb(base))
  for y=82,262,20 do
    for x=10,470,20 do
      dot(x+1,y+2,6,0x253044)
      dot(x,y,6,0x536376)
      dot(x,y+1,5,0x405062)
    end
  end
  panel(8,6,465,69,4,0x131D29)
  panel(8,5,71,67,4,red)
  logo(16,11,red,ink,ink)
  logo(14,9,red,white,white)
  panel(81,5,224,67,3,0xD9990E)
  panel(81,5,224,63,3,yellow)
  box(84,6,218,2,0xFFE55B)
  nameButton(86,11,214,51,yellow,ink,ink)
  panel(308,5,164,67,3,0xB2C1D4)
  panel(308,5,164,63,3,white)
  exitButton(311,5,white,ink)
  panel(361,10,103,23,6,0x007540)
  centered(412,13,"DISARMED",white,small)
  power(319,39,white,ink,green,blue)
  for i=1,8 do
    brick(i,10+117*((i-1)%4),82+floor((i-1)/4)*86,colors[i],colors[i]==yellow and ink or white,ink)
  end
  panel(8,262,170,51,4,0x14202C)
  glyph("sd",15,271,0x14202C,yellow)
  label(54,266,"SD backups",0xC5D4E8,small)
  label(54,284,backupText,white,bold)
  for i=9,10 do
    local x=184+(i-9)*147
    local c=focus==i and yellow or (i==9 and blue or white)
    panel(x,263,140,50,4,blend(c,ink,.36))
    action(i,x,262,140,46,4,c,c==blue and white or ink)
    box(x+4,263,132,2,blend(c,white,.36))
  end
end

-- 14 / Violet Sync
local function hexCell(x,y,w,h,r,c)
  box(x-w,y-h+r,2*w+1,2*(h-r)+1,c)
  for j=0,r-1 do
    local dx=round((j+.5)*w/r)
    box(x-dx,y-h+j,1+2*dx,1,c)
    box(x-dx,y+h-j,1+2*dx,1,c)
  end
end

local function syncBars(x,y,count,total,on,off)
  for j=1,total do stripe(x+(j-1)*7,y,5,7,j<=count and on or off) end
end
render[14]=function()
  local bg,purple,green,orange,fg,ink=0x0E0B18,0xA36AFF,0xB1FF3A,0xFF6927,0xF9F4FF,0x150E21
  lcd.clear(rgb(bg))
  logo(11,8,bg,purple,green)
  nameButton(79,11,188,48,bg,fg,green)
  exitButton(274,3,bg,fg)
  for i=0,4 do stripe(275+i*8,36,4,21,orange) end
  glyph("cell",331,12,bg,green)
  label(358,9,voltsText,fg,small)
  glyph("link",405,12,bg,green)
  label(429,9,qualityText,fg,small)
  box(331,34,61,2,green)
  syncBars(405,32,round((tele.lq or 0)*.09),9,green,0x453361)
  stripe(327,45,134,20,orange)
  centered(399,47,"DISARMED",ink,small)
  box(0,72,480,1,0x643C97)
  box(0,71,161,3,purple)
  box(319,71,161,3,purple)
  for j=0,1 do
    local x,y=j==0 and 2 or 478,j==0 and 204 or 127
    local dir=j==0 and 1 or -1
    line(x,y-48,x+51*dir,y-27,0x4C316C)
    line(x+51*dir,y-27,x+51*dir,y+27,0x4C316C)
    line(x,y+48,x+51*dir,y+27,0x4C316C)
  end
  for i=1,8 do
    local col,row=(i-1)%4,floor((i-1)/4)
    local x,y=55+col*106+row*53,127+77*row
    local hot=hit(i,x-51,y-48,103,97)
    local face=hot and green or 0x342050
    hexCell(x,y,51,48,21,hot and green or 0x9461E2)
    hexCell(x,y,49,46,20,hot and ink or 0x45286F)
    hexCell(x,y,46,43,19,face)
    icon(i,x-20,y-31,face,hot and ink or 0xCFA5FF)
    centered(x,y+7,title[i]=="PIDs" and title[i] or string.upper(title[i]),hot and ink or fg,bold)
    box(x-8,y+31,16,2,hot and ink or green)
  end
  box(0,258,480,1,0x643C97)
  box(0,257,71,3,orange)
  label(12,267,"SD BACKUPS",orange,small)
  label(12,286,backupText,fg,bold)
  for i=9,10 do
    local x=155+147*(i-9)
    local hot=hit(i,x+10,268,145,43)
    local accent=i==9 and green or purple
    local c=hot and accent or (i==9 and 0x202430 or 0x362052)
    local t=hot and ink or (i==9 and green or fg)
    stripe(x,268,141,43,accent)
    stripe(x+2,270,137,39,c)
    icon(i,x+25,277,c,t)
    label(x+60,279,string.upper(title[i]),t,bold)
  end
end

-- Embedded scanline spans, 4 bytes per run. Subtract 40 for x, y, width and palette index.
art = {
  A=[==[1(2-0))*1)2-;))*0*),1*2-;*),0+4-/,)*0,4-<,)*/-)+0-4-<-)+/.6-./)*//.-5/*,7/.-=/)*.0)+/0.-50*+70.-=0)+.1/-51**71/--2)*.2/-72/->2)*-3)+.3.-43),73),83.->3)+-4/-44)*74)*84/-,5))-5/-45))75))85/-?5)),6)+-6/-86/-?6)+,7/-37)+87)+97/-+8)),8/-38)*88)*98/-@8))+9)+,9<-@9)++:>-*;))+;>-A;))*<)++<>-A<)+*=),+=>-A=),)>))*>@-B>)))?)+*?0-2?))9?)):?0-B?)+)@),*@/-1@),:@),;@/-B@),(A)))A0-1A)*:A)*;A0-CA))(B)+)B0-1B)):B));B0-CB)+(C),)C/-0C),;C),<C/-CC),]==],
  B=[==[((<-<(),=()+>())()?-?))+(*@-@*),(+A-A+)+(,B-(-B-B-)*(.0-0.))8.))9.),:.0-B.)+(/0-:/),;//-B/),(00-:0)+;0/-B0)+(10-:1),;1/-B1)+(20-92)*:20-B2))(30-031,930-A3),(4A-A4))(5@-@5)*(6A-A6)*(7B-B7))(80-082+:81-(90-:9));90-C9)*(:0-;:),<:/-C:),(;0-;;),<;0-(<0-:<));<1-(=0-0=2*:=2-(>C-C>),(?C-C?)*(@B-B@),(AB-BA))(B@-@B),AB))(C>->C),?C)*]==],
  C=[==[0())1()+2(*,4(,-8(*,:()+;()).))*/)),0)4-<)),=))*,*))-*),.*8->*),?*))++)),+<-@+))*,))+,>-A,))*-),+->-A-),).)**.3-5.*,7.3-B.)*)/),*/0-2/),3/))8/))9/),:/0-B/),(0)))00-10),:0),;00-C0))(1)+)10-11)):1));10-C1)+(2),)2/-02),;2)+<2/-C2)+(3),)3/-03)+(40-04)*(50-05)*(60-06)*(70-07)*(8),)8/-08)+(9),)9/-09),;9)+<9/-C9)+(:)+):0-1:))::));:0-C:)+(;)));0-1;),:;),;;0-C;)))<),*<0-2<),3<))8<))9<),:<0-B<),)=)**=3-5=*,7=3-B=)**>),+>>-A>),*?))+?>-A?))+@)),@<-@@)),A))-A),.A8->A),?A)).B)*/B),0B4-<B),=B)*0C))1C)+2C*,4C,-8C*,:C)+;C))]==],
  D=[==[((9-9(),:()+;())()<-<)),=))*(*>->*),(+@-@+))(,A-(-A-A-),(.B-B.)*(/0-0/))7/))8/)+9/1-B/),(00-00))90)):01-C0))(10-01)):1)*;10-C1)+(20-02));2),<2/-C2),(30-03));3)+<30-(40-04));4)+<40-(50-05));5)+<50-(60-06));6)+<60-(70-07));7)+<70-(80-08));8)+<80-(90-09));9),<9/-C9),(:0-0:))::)*;:0-C:)+(;0-0;))9;)):;1-C;))(<0-0<))7<))8<)+9<1-B<),(=B-B=)*(>A-A>),(?A-(@@-@@))(A>->A),(B<-<B),=B)*(C9-9C),:C)+;C))]==],
  E=[==[((D-()D-(*D-(+D-(,D-(-D-(.0-0.),1.;+(/0-0/)+(00-00)+(10-01)+(20-02)+(3@-(4@-(5@-(6@-(7@-(8@-(90-09)+(:0-0:)+(;0-0;)+(<0-0<)+(=0-0=),1=;+(>D-(?D-(@D-(AD-(BD-(CD-]==],
  F=[==[((D-()D-(*D-(+D-(,D-(-D-(.D-(/0-0/)+(00-00)+(10-01)+(20-02)+(30-03),136*?3))(4?-?4)+(5?-?5)+(6?-?6)+(7?-?7)+(8?-?8)+(9?-?9)+(:0-0:),1:6+?:)*(;0-0;)+(<0-0<)+(=0-0=)+(>0-0>)+(?0-0?)+(@0-0@)+(A0-0A)+(B0-0B)+(C0-0C)+]==],
  G=[==[0())1()+2(*,4(,-8(*,:()+;()).))*/)),0)4-<)),=))*,*))-*),.*8->*),?*))++)),+<-@+))*,))+,>-A,))*-),+->-A-),).)**.3-5.*,7.3-B.)*)/),*/0-2/),3/))8/))9/),:/0-B/),(0)))00-10),:0),;00-C0))(1)+)10-11)):1));10-C1)+(2),)2/-02),(3),)3/-03)+(40-04)*(50-05)*656-(60-06)*666-(70-07)*676-(8),)8/-08)+686-(9),)9/-09),696-(:)+):0-1:))::));:1-(;)));0-1;),:;),;;1-)<),*<0-2<),3<))8<))9<),:<2-)=)**=3-5=*,7=5-*>),+>A-*?))+?A-+@)),@>-B@)+C@)),A))-A),.A:-@A)+AA)).B)*/B),0B4-<B),=B)*>B)+0C))1C)+2C*,4C,-8C*,:C)+;C))]==],
  H=[==[((0-0()*;()*<(0-()0-0))*;))*<)0-(*0-0*)*;*)*<*0-(+0-0+)*;+)*<+0-(,0-0,)*;,)*<,0-(-0-0-)*;-)*<-0-(.0-0.)*;.)*<.0-(/0-0/)*;/)*</0-(00-00)*;0)*<00-(10-01)*;1)*<10-(20-024,<20-(3D-(4D-(5D-(6D-(7D-(8D-(90-094,<90-(:0-0:)*;:)*<:0-(;0-0;)*;;)*<;0-(<0-0<)*;<)*<<0-(=0-0=)*;=)*<=0-(>0-0>)*;>)*<>0-(?0-0?)*;?)*<?0-(@0-0@)*;@)*<@0-(A0-0A)*;A)*<A0-(B0-0B)*;B)*<B0-(C0-0C)*;C)*<C0-]==],
  I=[==[((D-()D-(*D-(+D-(,D-(-D-(.2,2.0-:.2,1/)+2/0-:/)+10)+200-:0)+11)+210-:1)+12)+220-:2)+13)+230-:3)+14)+240-:4)+15)+250-:5)+16)+260-:6)+17)+270-:7)+18)+280-:8)+19)+290-:9)+1:)+2:0-::)+1;)+2;0-:;)+1<)+2<0-:<)+(=2,2=0-:=2,(>D-(?D-(@D-(AD-(BD-(CD-]==],
  J=[==[+(A-+)A-+*A-++A-+,A-+-A-+.6+9.),:.0-B.*+9/)*:/0-90)*:00-91)*:10-92)*:20-93)*:30-94)*:40-95)*:50-96)*:60-(70)97)*:70-(80-98)*:80-(90-09))99)+:90-(:),):/-0:)+9:),::/-A:),(;)+);0-1;)*8;)+9;0-A;)+(<)))<1-2<)+3<))6<))7<),8<1-A<)))=),*=>-@=),)>)**>>-@>))*?)++?<-??)++@),,@:->@)+,A)+-A8-=A)+-B)*.B),/B4-;B),<B))/C))0C)+1C),2C.-8C),9C)+:C))]==],
  K=[==[((0-0())9(),:(1-C()*()0-0)))8)),9)1-B))+(*0-0*))7*)+8*1-A*)+(+0-0+))6+)+7+1-@+)+(,0-0,))5,)*6,1-?,)+(-0-0-))4-)*5-1->-),(.0-0.))3.))4.1-=.),(/0-0/))2/))3/1-</),(00-00))20),300-;0),(10-01))11),211-;1))(20-02),121-:2))(39-93))(48-84),(59-95)*(6:-:6))(7:-:7),(8;-;8)+(9<-<9)*(:2-2:)+3:),4:1-=:))(;1-1;)+3;))4;1-=;),(<0-0<)+4<)*5<1-><)+(=0-0=))5=),6=1-?=))(>0-0>))5>))6>2-(?0-0?))6?)*7?1-@?),(@0-0@))7@),8@1-A@)*(A0-0A))7A))8A2-BA))(B0-0B))8B)*9B1-BB),(C0-0C))9C),:C1-CC)+]==],
  L=[==[((0-0(),()0-0)),(*0-0*),(+0-0+),(,0-0,),(-0-0-),(.0-0.),(/0-0/),(00-00),(10-01),(20-02),(30-03),(40-04),(50-05),(60-06),(70-07),(80-08),(90-09),(:0-0:),(;0-0;),(<0-0<),1<;*(=D-(>D-(?D-(@D-(AD-(BD-(CD-]==],
  M=[==[((0-0(),;(),<(0-()1-1))*:))*;)1-(*1-1*),:*),;*1-(+2-2+))9+)):+2-(,2-2,)+9,)+:,2-(-2-2-),9-),:-2-(.3-3.)*8.)*9.3-(/3-3/),8/),9/3-(04-40))70))804-(14-41)+71)+814-(25-725-(35-53**735-(45-54*,745-(5D-(6/-/6)+064-<6)+=6/-(7/-/7)+07),172-;7),<7)+=7/-(8/-/8)+08)*182-;8)*<8)+=8/-(9/-/9)+09))192-;9))<9)+=9/-(:/-/:)+1:),2:0-::),<:)+=:/-(;/-/;)+1;)*2;0-:;)*<;)+=;/-(</-/<)+2<0-<<)+=</-(=/-/=)+2=),3=.-9=),<=)+==/-(>/-/>)+2>)*3>.-9>)*<>)+=>/-(?/-/?)+3?.-<?)+=?/-(@/-/@)+3@)+4@,,8@)+<@)+=@/-(A/-/A)+<A)+=A/-(B/-/B)+<B)+=B/-(C/-/C)+<C)+=C/-]==],
  N=[==[((0-0()*<(0-()1-1)))<)0-(*1-1*),<*0-(+2-2+),<+0-(,3-3,)+<,0-(-4-4-)*<-0-(.5-5.))<.0-(/5-5/),</0-(06-60),<00-(17-71)+<10-(28-82)*<20-(39-93))<30-(4:-<40-(50-05)+151-:5),<50-(60-16),261-;6)+<60-(70-27:-(80-28))389-(90-39)*498-(:0-4:)+5:7-(;0-5;),6;6-(<0-6<),7<5-(=0-6=))7=5-(>0-7>)*8>4-(?0-8?)+9?3-(@0-9@),:@2-(A0-:A),;A1-(B0-:B));B1-(C0-;C)*<C0-]==],
  O=[==[0())1()+2(*,4(,-8(*,:()+;()).))*/)),0)4-<)),=))*,*))-*),.*8->*),?*))++)),+<-@+))*,))+,>-A,))*-),+->-A-),).)**.3-5.*,7.3-B.)*)/),*/0-2/),3/))8/))9/),:/0-B/),(0)))00-10),:0),;00-C0))(1)+)10-11)):1));10-C1)+(2),)2/-02),;2),<2/-C2),(3),)3/-03)+;3)+<3/-C3),(40-04)*;4)*<40-(50-05)*;5)*<50-(60-06)*;6)*<60-(70-07)*;7)*<70-(8),)8/-08)+;8)+<8/-C8),(9),)9/-09),;9),<9/-C9),(:)+):0-1:))::));:0-C:)+(;)));0-1;),:;),;;0-C;)))<),*<0-2<),3<))8<))9<),:<0-B<),)=)**=3-5=*,7=3-B=)**>),+>>-A>),*?))+?>-A?))+@)),@<-@@)),A))-A),.A8->A),?A)).B)*/B),0B4-<B),=B)*0C))1C)+2C*,4C,-8C*,:C)+;C))]==],
  P=[==[((;-;(),<()+=())()>->))+(*@-@*))(+A-A+))(,A-A,),(-B-B-))(.0-0.1+9.1-B.)+(/0-0/))9/)):/),;/0-(00-00)):0)*;00-(10-01)):1));10-(20-02)):2));20-(30-03)):3)*;30-(40-04))94)):40-B4),(50-051,951-B5)*(6B-(7A-A7)*(8@-@8)*(9?-?9)*(:=-=:)+>:))(;0-0;)+1;2*;;))(<0-0<))(=0-0=))(>0-0>))(?0-0?))(@0-0@))(A0-0A))(B0-0B))(C0-0C))]==],
  Q=[==[0())1()+2(*,4(,-8(*,:()+;()).))*/)),0)4-<)),=))*,*))-*),.*8->*),?*))++)),+<-@+))*,))+,>-A,))*-),+->-A-),).)**.3-5.*,7.3-B.)*)/),*/0-2/),3/))8/))9/),:/0-B/),(0)))00-10),:0),;00-C0))(1)+)10-11)):1));10-C1)+(2),)2/-02),;2),<2/-C2),(3),)3/-03)+;3)+<3/-C3),(40-04)*;4)*<40-(50-05)*;5)*<50-(60-06)*;6)*<60-(70-07)*;7)*<70-(8),)8/-08)+68-*;8)+<8/-C8),(9),)9/-09),69),794-C9),(:)+):0-1:))6:)*7:4-C:)+(;)));0-1;),7;),8;3-C;)))<),*<0-2<),3<))7<))8<2-B<),)=)**=3-5=*,7=3-B=)**>),+>>-A>),*?))+?>-A?)*+@)),@>-,A))-A),.A<-BA)+.B)*/B),0B;-CB))0C))1C)+2C*,4C,-8C*,:C)+;C))<C),=C.-CC),]==],
  R=[==[((;-;(),<()+=())()>->))+(*@-@*))(+A-A+))(,A-A,),(-B-B-))(.0-0.1+9.1-B.)+(/0-0/))9/)):/),;/0-(00-00)):0)*;00-(10-01)):1));10-(20-02)):2));20-(30-03)):3)*;30-(40-04))94)):40-B4),(50-051,951-B5)*(6B-(7A-A7)*(8@-@8)*(9?-?9)*(:>->:))(;0-0;)+1;+*4;),5;1->;)*(<0-0<))5<2-?<))(=0-0=))5=))6=1-?=),(>0-0>))6>)+7>1-@>)*(?0-0?))7?),8?1-A?))(@0-0@))7@))8@1-A@),(A0-0A))8A)+9A1-BA)*(B0-0B))9B),:B1-(C0-0C))9C)):C1-CC)+]==],
  S=[==[/())0()*1()+2(),3(--8(*,:()+;()*<())-))*.)),/)6-=)),>)))+*)),*),-*:-?*)+*+))++=-@+),*,?-A,)+)-)+*-@-B-))).),*.0-2.)+3.)*4.))6.))7.)*8.)+9.1-B.)+)/0-1/)*:/),;//-B/),(0)))00-10)):0));00-(1)))10-11),21));10))23-42)+52)*62*))3)+*37-93),:3)+;3))*4;-=4)+>4))*5))+5<-?5),@5)),6)+-6<-A6)*-7)).7)+/7;-B7)*08))18)*28),388-49))59)*69)+79),893-C9)*(:)*):/+0:)*9:)*::),;:0-C:)*(;)+);/-0;),;;0-C;)+(<)*)<0-1<)+:<)*;<0-C<)*(=)))=2-3=)+4=)*5=+)8=)*9=)+:=1-C=)))>),*>@-B>),)?))*?@-B?)**@))+@>-A@)++A)),A),-A;-@A)*-B)*.B),/B7->B)+?B))/C))0C)*1C)+2C),3C.-9C),:C*+<C))]==],
  T=[==[((D-()D-(*D-(+D-(,D-(-D-(.D-(/1*1/)+2/0-:/)+;/1*10)*200-:0)*11)*210-:1)*12)*220-:2)*13)*230-:3)*14)*240-:4)*15)*250-:5)*16)*260-:6)*17)*270-:7)*18)*280-:8)*19)*290-:9)*1:)*2:0-::)*1;)*2;0-:;)*1<)*2<0-:<)*1=)*2=0-:=)*1>)*2>0-:>)*1?)*2?0-:?)*1@)*2@0-:@)*1A)*2A0-:A)*1B)*2B0-:B)*1C)*2C0-:C)*]==],
  U=[==[((0-0()*;()*<(0-()0-0))*;))*<)0-(*0-0*)*;*)*<*0-(+0-0+)*;+)*<+0-(,0-0,)*;,)*<,0-(-0-0-)*;-)*<-0-(.0-0.)*;.)*<.0-(/0-0/)*;/)*</0-(00-00)*;0)*<00-(10-01)*;1)*<10-(20-02)*;2)*<20-(30-03)*;3)*<30-(40-04)*;4)*<40-(50-05)*;5)*<50-(60-06)*;6)*<60-(70-07)*;7)*<70-(80-08)+;8)+<80-(90-09),;9),<90-(:),):0-1:)*::)*;:0-C:),(;)*);1-2;)*9;)*:;1-C;)*(<)))<2-3<),4<)*5<*)7<)*8<),9<2-C<)))=)+*=@-B=)+)>))*>@-B>))*?)*+?>-A?)*+@)*,@<-@@)*,A)*-A:-?A)*-B)).B)+/B6-=B)+>B))/C))0C)*1C),2C0-:C),;C)*<C))]==],
  V=[==[((),)(0-;(0-C(),())+))0-1))):)));)0-C))+(*)))*0-1*)*:*)*;*0-C*)))+),*+/-1+),:+),;+/-B+),),)+*,0-:,0-B,)+)-))*-0-2-)*9-)*:-0-B-))*.0-2.)+9.)+:.0-*/)++//-2/),9/),://-A/)+*0))+00-30))80))900-A0))+10-31)*81)*910-+2)+,2/-32)+82)+92/-@2)++3)*,30-830-@3)*,40-44))74))840-,5)+-5/-45)+75)+85/-?5)+,6)*-6/-46),76),86/-?6)*-70-770--8)+.8/-58**78/->8)+-9)*.9/-59*+79/->9)*.:/-5:*,7:/-.;),/;6-=;),.<)*/<6-=<)*/=6-/>),0>4-<>),/?)*0?4-<?)*/@))0@4-<@))0A),1A2-;A),0B)*1B2-;B)*0C))1C2-;C))]==],
  W=[==[((/-/())<())=(/-()),)).-/))*<))*=).-C)),(*)+)*.-/*)+<*)+=*.-C*)+(+)*)+.-/+)+4+))5+**7+))<+)+=+.-C+)*(,))),.-/,),4,,-<,),=,.-C,))(-)))-.-/-),3-))4-,-8-))<-),=-.-C-)))./-3.)+4.,-8.)+<./-)/),*/.-3/),4/,-8/),</.-B/),)0)+*0.-00))30.-;0))<0.-B0)+)1)**1.-01)*21))31.-91));1)*<1.-B1)*)2)**2.-02)*22)+32.-92)+;2)*<2.-B2)*)3))*3.-03)+23),33.-93),;3)+<3.-B3))*4.-04)+240-;4)+<4.-*5),+5--05),15))250-:5));5),<5--A5),*6)++6.-16)+260-:6)+;6.-A6)+*7)++7.-17),270-:7),;7.-A7)+*8)*+8>-A8)**9))+9>-A9))+:2-5:*,7:2-+;),,;1-5;*+7;1-@;),+<),,<1-5<*)7<1-@<),+=)+,=1-7=1-@=)++>)*,>0-4>),7>),8>0-@>)*+?)),?0-4?)+7?)+8?0-@?)),@0-4@)*7@)*8@0-,A0-8A0-,B),-B.-3B),8B),9B.-?B),,C)+-C.-3C)+8C)+9C.-?C)+]==],
  X=[==[(()+)(1-2())9()):(1-C()+))1-2)),9)),:)1-)*)***1-3*)*8*)*9*1-B*)**+),++1-4+))7+))8+1-A+),*,))+,1-4,),7,),8,1-A,))+-)*,-1-5-**7-1-@-)*,.),-.:-?.),,/))-/:-?/))-0)*.08->0)*.1),/16-=1),.2))/26-=2))/3)+034-<3)+04),142-;4),05))152-;5))06))162-;6))07),172-;7),/8)+084-<8)+.9))/96-=9)).:),/:6-=:),-;)*.;8->;)*,<))-<:-?<)),=),-=:-?=),+>)*,>1-5>**7>1-@>)**?))+?1-4?),7?),8?1-A?))*@),+@1-4@))7@))8@1-A@),)A)**A1-3A)*8A)*9A1-BA)*)B1-2B),9B),:B1-(C)+)C1-2C))9C)):C1-CC)+]==],
  Y=[==[((),)(0-1()):());(0-C(),()))))0-1)),:)),;)0-C))))*)+**0-2*))9*)):*0-B*)+)+))*+0-2+)+9+)+:+0-B+))*,)++,0-3,))8,))9,0-A,)++-0-3-)+8-)+9-0-+.)*,.0-8.0-@.)*,/),-//-4/)+7/)+8//-?/),,0)*-00-700-?0)*-1),.1/-51**71/->1),-2)).2/-52*,72/->2)).3),/36-=3),.4))/46-=4))/5)+054-<5)+064-07)+172-;7)+182-19)*290-:9)*1:)*2:0-::)*1;)*2;0-:;)*1<)*2<0-:<)*1=)*2=0-:=)*1>)*2>0-:>)*1?)*2?0-:?)*1@)*2@0-:@)*1A)*2A0-:A)*1B)*2B0-:B)*1C)*2C0-:C)*]==],
  Z=[==[((D-()D-(*D-(+D-(,D-(-D-(.8,8.3-C.)+6/))7/3-B/)+50))603-A0)+41))513-@1)+32))423-?2)+23))333->3)*14))243-=4)*05)*153-<5)*/6)*063-;6)*.7)*/73-:7))-8)*.83-98)),9)+-93-89))+:)+,:3-7:))*;)++;3-6;)))<)+*<3-5<))(=)+)=3-4=8,(>D-(?D-(@D-(AD-(BD-(CD-]==],
  pid=[==[7*))8**+:*))6+))7+,-;+))6,)+7,,-;,)+6---;-),5.)+6..-<.)*5/+-8/*+:/*-</),40)*50*-70)+:0+-41)+51*-71)):1)+;1*-=1))42+-:2)*;2*-=2)+33))43*-63)+:3));3*-=3),34)*44*-64)*;4+-G4-*L4*-N4)**5)/+5*1-5)/05)/15*135),45*-65)075*195)/;5)+<5*->5)1?5)/B5)/C5*1E5)+F51-*6)/+6*1-6)/06)/16*136+-66)/76*196)/;6)*<6*->6)2?6)/B6)/C6)1D6)2E62-37*-57),;7))<7*->7)+D7),E7*-G7)+H7,*L7*-N7)*28))38*-58)+<8+-C8)+D8*-F8),29)*39*-59)*<9)+=9*-?9)*B9))C9+-F9))2:)+3:*-5:)*<:)*=:*-?:),B:),C:*-E:)+2;)+3;*-5;))=;),>;*-@;*+B;*-D;),2<),3<*-=<))><.-D<))2=*-4=),>=)*?=,-C=)*1>))2>*-4>)+@>**1?)*2?*-4?)*1@)+2@*-4@))1A+-*B))+B-*0B)+1B*-3B)+)C))*C1-3C)*)D))*D0-2D),*E))+E/*]==],
  rates=[==[H*)*I**,K*)*G+)*H+,-L+)*,,*0G,),H,,-L,),,-*1G-),H-,-L-),,.*1G.),H.,-L.)*,/*1E/)3F/)6G/+-J/),K/)*,0*1D0)3E0)7F0)6G0+-,1*1C1)4D1)7E1)5F1)+G1*-I1)*,2*1B2)5C2)7D2)4F2+-,3*1A3)5B3)7C3)3E3)+F3*-H3)+,4*1?4)3@4*6B4)3E4+-,5*1>5)3?5*6D5)+E5*-G5)+,6*1=6)4>6)7?6)5C6))D6+-,7*1<7)4=7)7>7)4C7),D7*-F7)*,8*1;8)5<8)7=8)4B8)*C8*-E8),,9*1:9*6<9)3?9)*@9*,B9+-E9)),:*18:)39:*6;:)3>:)*?:--D:)*,;*17;)38;)79;)5>;),?;,-C;),,<*16<)47<)78<)5><),?<,-C<),,=*15=)56=)77=)4==))>=),?=,-C=)*,>*14>)65>)76>)3<>)+=>,-A>),B>)*,?*12?)33?*65?)3:?)*;?,-??),,@*11@)32@)73@)67@))8@)+9@-->@)*,A*10A)41A)72A)53A))4A)*5A),6A.-<A)+,B*1.B)*/B)+0B),1B1-:B)+;B)),C)1-C1-6C),7C)+8C)),D)1-D--2D),3D)+4D)*5D)),E)1-EG2LE)0,F)0-FG2LF)0]==],
  tuning=[==[5**)3+)*4+),5+*-7+),8+)*2,)*3,.-9,)*--,)2-),3-)-4-),5-*)7-),8-)-9-),;-8),.--1.))2.*-4.))7.))8.*-:.));.9-,/--1/))2/*-4/))7/))8/*-:/));/9--0,)20),30)-40),50*)70),80)-90),;08)21)*31.-91)*32)*42),52*-72),82)*53*)A5*)?6)*@6),A6*-C6),D6)*>7)*?7.-E7)*-88)>8),?8)-@8),A8*)C8),D8)-E8),G8,),99-=9))>9*-@9))C9))D9*-F9))G9--,:9-=:))>:*-@:))C:))D:*-F:))G:---;8)>;),?;)-@;),A;*)C;),D;)-E;),G;,)><)*?<.-E<)*?=)*@=),A=*-C=),D=)*A>*)8@*)6A)*7A),8A*-:A),;A)*5B)*6B.-<B)*-C/)5C),6C)-7C),8C*):C),;C)-<C),>C5),D0-4D))5D*-7D)):D));D*-=D))>D6-,E0-4E))5E*-7E)):E));E*-=E))>E6--F/)5F),6F)-7F),8F*):F),;F)-<F),>F5)5G)*6G.-<G)*6H)*7H),8H*-:H),;H)*8I*)]==],
  filter=[==[+,)),,3*7,))*-))+-6-9-)+*.))+.8-;.))+/)),/3*7/)+8/,-</))90)+:0+-:1)+;1*-=1)+12)022)232)0;2),<2*->2))13+2;3))<3*->3),,4)0-4)2.4)014+2<4),=4*-?4)),5+215+2<5))=5*-?5),,6+216+266)076)286)0=6),>6*-@6)),7+217+267+2=7))>7*-@7),,8+218+268+2>8)+?8*-A8)+,9+219+269+2;9)0<9)2=9)0?9+-B9)+,:+21:+26:+2;:+2?:))@:,-D:)+E:/*L:)),;+21;+26;+2;;+2@;))A;4-M;)),<+21<+26<+2;<+2B<)+C<2-M<)),=+21=+26=+2;=+2D=))E=/*L=)),>+21>+26>+2;>+2@>)0A>)2B>)0,?+21?+26?+2;?+2@?+2,@+21@+26@+2;@+2@@+2,A+21A+26A+2;A+2@A+2EA)0FA)2GA)0,B+21B+26B+2;B+2@B+2EB+2JB)0KB)2LB)0,C+21C+26C+2;C+2@C+2EC+2JC+2,D+21D+26D+2;D+2@D+2ED+2JD+2,E)0-E)2.E)01E)02E)23E)06E)07E)28E)0;E)0<E)2=E)0@E)0AE)2BE)0EE)0FE)2GE)0JE)0KE)2LE)0]==],
  osd=[==[-,0)C,0),-)*--0-5-))B-))C-0-K-)*+.)*,.1-5.))B.))C.1-L.)**/))+/+-./)*//.)C/.)I/)*J/+-M/))*0))+0*--0)*J0)*K0*-M0))*1))+1*--1))J1))K1*-M1))*2))+2*--2))J2))K2*-M2))*3))+3*--3))J3))K3*-M3))*4))+4*--4))84)194.2?4)1J4))K4*-M4))*5))+5*--5))85)195.2?5)1J5))K5*-M5))+6*)K6*)08/)A8/)/91-89)*?9)*@91-/:2-9:)+>:)+?:2-0;/)7;),8;*-:;),=;),>;*-@;),A;/)8<),9<*-;<*,=<*-?<),+=*)9=)+:=,->=)+K=*)*>))+>*-->)):>)*;>*-=>)*J>))K>*-M>))*?))+?*--?))J?))K?*-M?))*@))+@*--@))J@))K@*-M@))*A))+A*--A))JA))KA*-MA))*B))+B*--B))JB))KB*-MB))*C))+C*--C)*JC)*KC*-MC))*D))+D+-.D)*/D.)CD.)ID)*JD+-MD))+E)*,E1-5E))BE))CE1-LE)*,F)*-F0-5F))BF))CF0-KF)*-G0)CG0)]==],
  vtx=[==[0,)+1,),2,))E,))F,),G,)+/-)+0-*-2-)+E-)+F-*-H-)+..)*/.+-2.))E.))F.+-I.)*./+-1/)*F/)*G/+--0)+.0*-00)+50)*60))A0))B0)*G0)+H0*-J0)+-1+-41)*51*-71))@1))A1*-C1)*H1+-,2)*-2*-/2)+32))42+-72))@2))A2+-D2))H2)+I2*-K2)*,3),-3*-/3))33),43*-63))A3))B3*-D3),H3))I3*-K3),,4*-.4),24))34*-54)+:4)*;4*+=4)*B4)+C4*-E4))I4),J4*-+5)),5*-.5)+25)+35*-55))95)+:5,->5)+B5))C5*-E5)+I5)+J5*-L5))+6)),6*-.6)*26),36)-46),86)*96.-?6)*C6),D6)-E6),I6)*J6*-L6))+7)*,7*-.7)*27*-47),87)+97.-?7)+C7),D7*-I7)*J7*-L7)*+8)*,8*-.8)*28*-48),88)+98.-?8)+C8),D8*-I8)*J8*-L8)*+9)),9*-.9)*29),39)-49),89)*99.-?9)*C9),D9)-E9),I9)*J9*-L9))+:)),:*-.:)+2:)+3:*-5:))9:)+::,->:)+B:))C:*-E:)+I:)+J:*-L:)),;*-.;),2;))3;*-5;)+:;),;;*-=;),B;)+C;*-E;))I;),J;*-,<),-<*-/<))3<),4<*-6<)):<,-A<))B<*-D<),H<))I<*-K<),,=)*-=*-/=)+3=))4=+-7=))9=)*:=,->=)*@=))A=+-D=))H=)+I=*-K=)*->+-4>)*5>*-7>))9>)+:>,->>)+@>))A>*-C>)*H>+--?)+.?*-0?)+5?)*6?))9?*-;?*+=?*-A?))B?)*G?)+H?*-J?)+.@+-1@)*8@)*9@*-;@**=@*-?@)*F@)*G@+-.A)*/A+-2A))8A)+9A*-=A*-?A)+EA))FA+-IA)*/B)+0B*-2B)+8B*-:B)+=B)+>B*-EB)+FB*-HB)+0C)+1C),2C))7C))8C+-;C*,=C+-@C))EC))FC),GC)+7D)+8D*-:D,,>D*-@D)+7E),8E)-9E),>E),?E)-@E),6F))7F*-9F)*>F)*?F*-AF))6G))7G*-9G))>G))?G*-AG))7H*)?H*)]==],
  profiles=[==[;**)9+)):+)+;+*-=+)+>+))7,))8,)+9,.-?,)+@,))5-))6-)+7-2-A-)+B-))3.))4.)+5.--:.,7>.--C.)+D.))1/))2/)+3/--8/07@/--E/)+F/))/0))00)+10--6047B0--G0)+H0))-1)).1)+/1--4187D1--I1)+J1))+2)),2)+-2--22<7F2--K2)+L2))*3))+3--03@7H3--M3))*4))+4--04@7H4--M4))+5)),5)+-5--25<7F5--K5)+L5))-6)).6)+/6--4687D6--I6)+J6))/7))07)+17--6747B7--G7)+H7))+8*)18))28)+38--8807@8--E8)+F8))K8*)*9))+9*--9)+.9))39))49)+59--:9,7>9--C9)+D9))I9))J9)+K9*-M9))*:))+:,-/:)+0:))5:))6:)+7:2-A:)+B:))G:))H:)+I:,-M:))+;)),;)+-;,-1;)+2;))7;))8;)+9;.-?;)+@;))E;))F;)+G;,-K;)+L;))-<)).<)+/<,-3<)+4<))9<)):<)+;<*-=<)+><))C<))D<)+E<,-I<)+J<))/=))0=)+1=,-5=)+6=));=*)A=))B=)+C=,-G=)+H=))+>*)1>))2>)+3>,-7>)+8>))?>))@>)+A>,-E>)+F>))K>*)*?))+?*--?)+.?))3?))4?)+5?,-9?)+:?))=?))>?)+??,-C?)+D?))I?))J?)+K?*-M?))*@))+@,-/@)+0@))5@))6@)+7@,-;@*+=@,-A@)+B@))G@))H@)+I@,-M@))+A)),A)+-A,-1A)+2A))7A))8A)+9A.-?A)+@A))EA))FA)+GA,-KA)+LA))-B)).B)+/B,-3B)+4B))9B)):B)+;B*-=B)+>B))CB))DB)+EB,-IB)+JB))/C))0C)+1C,-5C)+6C));C*)AC))BC)+CC,-GC)+HC))1D))2D)+3D,-7D)+8D))?D))@D)+AD,-ED)+FD))3E))4E)+5E,-9E)+:E))=E))>E)+?E,-CE)+DE))5F))6F)+7F,-;F*+=F,-AF)+BF))7G))8G)+9G.-?G)+@G))9H)):H)+;H*-=H)+>H));I*)]==],
  more=[==[/,)*0,),1,.-7,),8,)*?,)*@,),A,.-G,),H,)*.-)*/-2-9-)*>-)*?-2-I-)*..),/.*-1..*7.*-9.),>.),?.*-A..7G.*-I.),./*-0/)*7/)*8/*->/*-@/07H/*-.0*-00)*70)*80*->0*-@007H0*-.1*-01)*71)*81*->1*-@107H1*-.2*-02)*72)*82*->2*-@207H2*-.3*-03)*73)*83*->3*-@307H3*-.4*-04)*74)*84*->4*-@407H4*-.5),/5*-15.*75*-95),>5),?5*-A5.7G5*-I5),.6)*/62-96)*>6)*?62-I6)*/7)*07),17.-77),87)*?7)*@7),A7.-G7),H7)*/<)*0<),1<.-7<),8<)*?<)*@<),A<.-G<),H<)*.=)*/=2-9=)*>=)*?=2-I=)*.>),/>*-1>.*7>*-9>),>>),?>*-A>.*G>*-I>),.?*-0?)*7?)*8?*->?*-@?)*G?)*H?*-.@*-0@)*7@)*8@*->@*-@@)*G@)*H@*-.A*-0A)*7A)*8A*->A*-@A)*GA)*HA*-.B*-0B)*7B)*8B*->B*-@B)*GB)*HB*-.C*-0C)*7C)*8C*->C*-@C)*GC)*HC*-.D*-0D)*7D)*8D*->D*-@D)*GD)*HD*-.E),/E*-1E.*7E*-9E),>E),?E*-AE.*GE*-IE),.F)*/F2-9F)*>F)*?F2-IF)*/G)*0G),1G.-7G),8G)*?G)*@G),AG.-GG),HG)*]==],
  copy=[==[3**)2+)*3+*-5+)*1,)*2,,-6,)*0-)*1-.-7-)*/.)*0.*-2.),3.*-5.),6.*-8.)*./)*//*-1/),2/))3/*-5/))6/),7/*-9/)*-0)).0*-00),20))30*-50))70),80*-:0))-1)).1)-/1),21))31*-51))81),91)-:1))22))32*-52))23))33*-53))24))34*-54))25))35*-55))+6*,26))36*-56));6*,+7*-27))37*-57));7*-+8*-38**;8*-+9*-;9*-+:*--:))::));:*-+;),,;)--;),.;4+:;),;;)-<;),+<)),<),-<6-;<),<<))-=6+]==],
  restore=[==[+**)++*-1+))2+)+3++,6+)+7+))+,*-/,))0,),1,/-8,),9,))+-*-.-)+/-*-1-),2-)*3-+)6-)*7-),8-*-:-)++.*--.)+..*-0.)*8.)*9.*-;.)*+/,-//))3/*,9/)):/*-</))+0/-20))30*-:0)+;0)-<0),+1),,1.-21))31*-;1*-=1))32*-;2)+<2)-=2)*33*-;3)*<3)-=3)+34*-54),64));4)*<4)-=4)+35)*45+-75)+;5)+<5)-=5)+56)+66*-86));6),<6)-=6)*,7))-7)+.7))67))77)*:7));7*-,8)*-8)-.8),:8),;8)-<8)+-9),.9)-/9)+99)+:9)-;9),-:)).:*-0:),1:))7:))8:),9:*-;:)).;))/;),0;*-2;),3;++6;),7;*-9;),:;))0<)*1<),2<--7<),8<)*2=))3=+*6=))]==],
  sd=[==[3+))4+),5+3-@+),A+))2,))3,),4,5-A,),1-))2-),3-*-5-37@-*-0.))1.),2.*-4.47@.*-//))0/),1/*-3/*75/*-7/*79/)-:/*7</*->/*7@/*-.0))/0),00*-20+750*-70*790)-:0*7<0*->0*7@0*-.1),/1*-11,751*-71*791)-:1*7<1*->1*7@1*-.2*-02-752*-72*792)-:2*7<2*->2*7@2*-.3*-03-753*-73*793)-:3*7<3*->3*7@3*-.4*-0487@4*-.5*-0587@5*-.6*-0687@6*-.7*-0787@7*-.8*-0847<8*->8*7@8*-.9*-0937;9+->9*7@9*-.:*-0:27::+-=:+7@:*-.;*-0;+73;*-5;,79;+-<;,7@;*-.<*-0<+73<+-6<*78<+-;<-7@<*-.=*-0=,74=.-:=.7@=*-.>*-0>-75>,-9>/7@>*-.?*-0?.76?*-8?07@?*-.@*-0@87@@*-.A*-0A87@A*-.B*-0B87@B*-.C*-0C87@C*-.D),/D:-AD),.E))/E),0E8-@E),AE))]==],
  cell=[==[))))*))*+)7+:))*;)))(*)*)*;-<*)*(+*-*+9*;+*-(,)-),)+;,),<,)-(-)-)-)++-)+,-2-6-));-),<-)->-*)(.)-).)++.),,.2-6.)*;.),<.)->.*-(/)-)/)++/),,/2-6/)*;/),</)->/*-(0)-)0)++0),,02-60)*;0),<0)->0*-(1)-)1)++1),,12-61)*;1),<1)->1*-(2)-)2)++2)+,22-62));2),<2)->2*)(3)-)3)+;3),<3)-(4*-*4)*+47):4)*;4*-(5)*)5;-<5)*)6))*6)*+67+:6)*;6))]==],
  link=[==[7())8()+9()*7)+-:))*7*+-:*)*7++-:+)*2,),3,*-5,))7,+-:,)*2-+-5-)*7-+-:-)*2.+-5.)*7.+-:.)*-/))./)+//)*2/+-5/)*7/+-:/)*-0+-00)*20+-50)*70+-:0)*-1+-01)*21+-51)*71+-:1)*-2+-02)*22+-52)*72+-:2)*(3),)3*-+3))-3+-03)*23+-53)*73+-:3)*(4+-+4)*-4+-04)*24+-54)*74+-:4)*(5+-+5)*-5+-05)*25+-55)*75+-:5)*(6),)6*-+6))-6),.6*-06))26),36*-56))76),86*-:6))]==],
  heart=[==[B*)/C*)1D*+2G*)1H*)0I*).@+)/A+)2B+.7H+*2J+)//,).0,)01,+14,)05,)/?,)0@,*7B,,<F,)FG,+7J,)2K,)0.-)0/-)20-/77-)/>-)0?-)7@-*<B-.2H-)FI-*7K-)2L-)/-.)1..)2/.*71.-<6.*78.)69.).=.)/>.)7?.*<A./2H.*FJ.*7L.)2M.)/,/)0-/)2./)7//*<1/-26/+<9/)7:/)/</).=/)7>/)<?/)A@/+2C/0FK/)7L/*2N/))+0)/,0)2-0)7.0*<00/270)F80*<:0)7;0)/<0)6=0)<>0)A?0+2B02FL0)7M0)2N0)++1)2,1)7-1*</10271*F91)A:1)<;1)7<1)<=1)A>1+2A13FL1)7M1)2N1)-*2)++2)2,2)7-2)<.2,2220F:2)A;2)<<2)A=2)F>2*2@24FL2)<M2)2N2)-O2)**3),+3)2,3)7-3)<.3+2132F;3*A=36FK3*<M3)2N3)-O3)+)4))*4)-+4)2,4*<.4+214BFK4)AL4)<M4)2N4)-O4)+)5)**5)-+5)2,5)<-5)F.5*205BFJ5*AL5)<M5)2N5)-O5)+)6)**6)-+6)2,6)<-6DFI6+AL6)<M6)2N6)-O6)+)7)+*7)-+7)2,7)<-7BFG7*2I7*AK7)<L7)7M7)2N7)-O7)*)8)**8)-+8)2,8)<-8)A.8+218=FF8)AG8*2I8*AK8)<L8*2N8)-O8)))9)**9)-+9)2,9)7-9)<.9)A/9*219;FD9+AG9*2I9*AK9)<L9)2M9*-):))*:)-+:*2-:)<.:+A1:9FB:,AF:,2J:)<K:)7L:)2M:)-N:)+*;),+;)-,;)2-;)<.;/A5;0F=;.AC;22M;)-N;)**<)++<)-,<*2.<)</<<AC<22M<)-*=))+=*--=)2.=)7/=)<0=>AF=.2L=)-M=)++>)+,>*-.>)2/>)<0>?AG>*2I>)7J>)2K>*-M>))+?)),?*-.?*20?)71?)<2?*F4?;AG?,2K?)-L?)+,@)*-@*-/@*21@)72@)<3@*F5@:AG@+2J@*-L@))-A)+.A*-0A*22A)73A)<4A+F7A7AFA*<HA)2IA*-KA)+.B)+/B+-2B*24B)75B)<6B+F9B5AFB)<GB*2IB*-/C)+0C+-3C*25C)76C*<8C+F;C2AEC)<FC)7GC)2HC*-JC)*0D)*1D,-5D*27D)78D*<:D+F=D/ADD)<ED)7FD*2HD)-ID),1E))2E),3E+-6E+29E)7:E*<<E*F>E-ACE*<EE*2GE*-IE))3F)+4F,-8F+2;F)7<F*<>F*F@F+ACF)<DF)7EF)2FF*-HF)+4G))5G),6G,-:G+2=G)7>G)<?G*FAG)ABG)<CG)7DG)2EG*-GG),6H)*7H),8H,-<H*2>H*7@H*<BH)7CH*2EH*-GH))8I)+9I,-=I+2@I*7BI*2DI*-FI)+9J)):J)+;J,-?J,2CJ*-EJ),;K))<K),=K,-AK)2BK+-EK))=L))>L),?L--DL))?M)*@M+-CM)+AN)*BN)+]==],
  minipid=[==[4*),5*)-6*),7*))3+)*4++-7+)+3,),4,+-7,),2-)*3---8-)*2.),3.)-4.)+6.)+7.)-8.),1/))2/*-4/))6/)*7/*-10)*20*-70*-90))11)+21)-31)+71),81)-91)*E1)*F1))*2*/,2)./2*/12),22)-32)+42*/72)+82)-92),:2)/=2+/@2)+A2+,D2+-*3*1,3)/.3)./3*113*-33)043*173)*83*-:3)1=3*1?30-G3))04))14*-74))84*-:4))>4)+?4*-A4)*B4*)D4)*E4),F4)*05)*15)-25),85),95)-:5)*=5))>5*-@5)*06)+16)-26),86)+96)-:6),=6),>6)-?6),07),17)-27)+87))97*-;7*+=7*-?7))08),18)-28)*98)+:8,->8)+09*-29)):9)*;9*,=9)*/:))0:*-/;)*0;)-1;),/<),0<)-1<)+)=))*=-,/=*-1=)))>)+*>.-0>),)?))*?-+/?)*]==],
  minirates=[==[B)*)A*)*B**-D*),++*/A+,-E+)*+,*1A,,-E,)*+-*1@-)4A-+-D-),+.*1?.)5@.)7A.*-C.)*+/*1>/)5?/)6@/)+A/)-B/),+0*1<0)3=0)6>0)5?0))@0*-B0)*+1*1;1)3<1)6=1)4?1)+@1)-A1),+2*1:2)4;2)7<2)3>2))?2*-A2)*+3*193)5:3)6;3)3>3),?3)-@3),+4*184)594)6=4)*>4*-@4))+5*165)375)685)5;5*)=5*-?5)++6*156)366)676)4:6)+;6,-+7*147)457)667)497)):7,->7)*+8*138)448)658)398)):8,->8))+9*129)539)649)389))99),:9+-=9)++:*11:)62:)57:)+8:+-;:)*<:))+;*1/;)30;)61;)54;))5;)+6;+-9;),:;))+<*1.<)3/<)70<)51<)*2<)+3<--8<)*+=)1,=)--=),.=/-5=),6=)*+>)1,>--1>),2>)+3>)*+?)1,?+2/?>1E?).+@)/,@A1E@).]==],
  minituning=[==[1*))2**+4*)*0+)*1+,-5+),+,)),,+*/,))0,*-2,)*3,))4,),5,)-6,6*D,))+-,-/-)*0-)-1-),4-)*5-)-6-)+7-),8-5-+.)*,.++/.))0.*-2.))4.)+5.)-6.**8.4+D.)*0/)*1/,-5/),10)*20*,40)+50)):3));3)+<3*,>3)*:4),;4,-?4)*+5)*,54+85**:5)-;5)+=5))>5*-@5))A5++D5)*+65-86),96)+:6)-;6)*>6),?6)-@6)*A6,-+7)),76*:7)-;7),<7))=7)*>7*-@7))A7+*D7)):8),;8,-?8)*;9)*<9*+>9))5;))3<)*4<+-7<)*2=))3=*-5=),6=*-8=)*+>)+,>-,1>)*2>)+3>)-4>)*6>))7>)-8>),9>)*:>2,D>)++?),,?--1?*+3?)-4?))7?)-8?),9?)*:?2-D?),,@.)2@)*3@)-4@),5@)*6@)+7@)-8@)+:@2)3A),4A+-7A),8A))4B)*5B)+6B)*]==],
  minifilter=[==[++2)*,),+,2-5,),6,)**-)++-1,4-+-7-)+5.)+6.*-8.)+6/)*7/*-9/))/0)000)210)/70)+80)-90),+1).,1)//1)101)211)071))81*-:1)*+2)1,2)2-2)0/2)102)212)082)+92)-:2),+3)1,3)2-3)0/3)103)213)033)/43)153).93*-;3)*+4)1,4)2-4)0/4)104)214)034)144)254)094)+:4*-+5)1,5)2-5)0/5)105)215)035)145)255)075).85)/95).:5),;5)-<5),+6)1,6)2-6)0/6)106)216)036)146)256)076)186)296)0:6));6*-=6),>6)*?6.)+7)1,7)2-7)0/7)107)217)037)147)257)077)187)297)0;7)*<71-E7)++8)1,8)2-8)0/8)108)218)038)148)258)078)188)298)0<8))=8)+>8/-E8)++9)1,9)2-9)0/9)109)219)039)149)259)079)189)299)0;9).<9)/@9-)+:)1,:)2-:)0/:)10:)21:)03:)14:)25:)07:)18:)29:)0;:)1<:)2=:)0+;)1,;)2-;)0/;)10;)21;)03;)14;)25;)07;)18;)29;)0;;)1<;)2=;)0+<)1,<)2-<)0/<)10<)21<)03<)14<)25<)07<)18<)29<)0;<)1<<)2=<)0?<)0@<)2A<)/D<).+=)1,=)2-=)0/=)10=)21=)03=)14=)25=)07=)18=)29=)0;=)1<=)2==)0?=)1@=)2A=)0C=)0D=)2E=)/+>)1,>)2->)0/>)10>)21>)03>)14>)25>)07>)18>)29>)0;>)1<>)2=>)0?>)1@>)2A>)0C>)1D>)2E>)0+?)0,?)2-?)//?)00?)21?)/3?)04?)25?)/7?)08?)29?)/;?)0<?)2=?)/??)0@?)2A?)/C?)0D?)2E?)/]==],
  miniosd=[==[,+.)>+.)+,)*,,.-2,)+=,)+>,.-D,)**-)*+-*----,2-))=-))>--,C-*-E-)**.),+.)-,.)+C.)+D.)-E.),*/),+/)-,/))C/))D/)-E/),*0),+0)-,0))C0))D0)-E0),*1),+1)-,1))51./C1))D1)-E1),*2),+2)-,2))42).52.2;2).C2))D2)-E2),*3))+3)*53..D3)*E3))-5)).5.+45)*;5)*<5.+B5))-6)+.6/-56)+:6)+;6/-B6)+.7.*47*-67),77*)97),:7*-<7.*48))58),68,-:8),;8))*9))+9)+69)+79*-99)+D9)+E9))*:),+:)-,:))7:**C:))D:)-E:),*;),+;)-,;))C;))D;)-E;),*<),+<)-,<))C<))D<)-E<),*=),+=)-,=))C=))D=)-E=),*>),+>)-,>)+C>)+D>)-E>),*?))+?/-2?)*=?)*>?/-E?))+@)),@.-2@)*=@)*>@.-D@))]==],
  minivtx=[==[.+))/+)+@+)+A+))-,)).,*-0,)*?,)*@,*-B,))--),.-)-/-),@-),A-)-B-),,.)*-.*-/.))@.))A.*-C.)*,/*-./)*2/),3/)-</)-=/),A/)*B/*-+0)*,0*-10)+20*-<0*->0)+B0*-D0)*+1)+,1)--1)+01))11*-31))71*)<1))=1*-?1))B1)+C1)-D1)++2),,2)--2)*02)+12)-22)+62),72*-92),=2)+>2)-?2)+B2)*C2)-D2),+3*--3))03),13)-23)*53)+63,-:3)+=3)*>3)-?3),B3))C3*-+4*--4))04*-24))54.-=4))>4*-B4))C4*-+5*--5))05),15)-25))55),65,-:5),=5))>5)-?5),B5))C5*-+6*--6))06),16)-26)*56)*66,-:6)*=6)*>6)-?6),B6))C6*-+7),,7)--7)*07)*17)-27),67)+77*-97)+=7),>7)-?7)*B7)*C7)-D7),+8)+,8)--8),18*-38)+68)+78*-98)+<8)+=8*-B8),C8)-D8)++9)),9*-.9))19)*29*-49))69,-;9))<9*->9)*A9))B9*-D9)),:),-:)-.:)+2:)*3:)+5:)*6:)-7:*,9:)-::)*<:)+=:)*A:)+B:)-C:),,;))-;*-/;)*5;)+6;)-7;**9;)-:;)+@;)*A;*-C;))-<)+.<*-0<))5<*-7<*)9<*-?<))@<*-B<)+.=),/=)-0=)*4=))5=*-7=*)9=*-;=))?=)*@=)-A=),/>))4>)+5>.-;>)+@>))4?),5?)-6?)*7?*)9?)*:?)-;?),3@))4@*-:@*-<@))4A),5A)*:A)*;A),]==],
  miniprofiles=[==[6*))7**+9*))4+))5+)+6+,-:+)+;+))2,))3,)+4,0-<,)+=,))0-))1-)+2-,-6-,7:-,->-)+?-))..))/.)+0.,-4.07<.,-@.)+A.)),/))-/)+./,-2/47>/,-B/)+C/))*0))+0)+,0,-0087@0,-D0)+E0))*1),+1+-.1<7B1+-E1),*2))+2),,2+-/2:7A2+-D2),E2)),3)*-3),.3+-1367?3+-B3),C3)*.4)*/4),04+-3427=4+-@4),A4)**5))+5)*05)*15),25+-55.7;5+->5),?5)*D5)*E5))*6),+6*--6)+26)*36),46+-76*796+-<6),=6)*B6)+C6*-E6),*7))+7)+,7+-/7)+47)*57),67,-:7),;7)*@7)+A7+-D7)+E7)),8))-8)+.8+-18)+68)*78*,98)*>8)+?8+-B8)+C8)).9))/9)+09+-39)+<9)+=9+-@9)+A9))*:)*+:),,:))0:))1:)+2:+-5:)+::)+;:+->:)+?:))C:))D:),E:)**;),+;*--;),.;))2;))3;)+4;+-7;*+9;+-<;)+=;))A;))B;),C;*-E;),+<)*,<+-/<),0<))4<))5<)+6<,-:<)+;<))?<))@<),A<+-D<)*-=)*.=+-1=),2=))6=))7=*+9=))==))>=),?=+-B=)*/>)*0>+-3>),4>));>))<>),=>+-@>)*1?)*2?+-5?),6?))9?)):?),;?+->?)*3@)*4@+-7@*,9@+-<@)*5A)*6A,-:A)*7B**]==],
  minimore=[==[.+)+/+-,4+)+5+)):+));+)+<+-,A+)+-,),.,/-5,),:,),;,/-B,),,-))--*-/--)4-),5-)-6-)*9-)*:-*-<--7A-*-C-)),.))-.)-..),4.)+5.)-6.)*9.)*:.*-<.-7A.*-C.)),/))-/)-./),4/)+5/)-6/)*9/)*:/*-</-7A/*-C/)),0))-0)-.0),40)+50)-60)*90)*:0*-<0-7A0*-C0)),1))-1)-.1),41)+51)-61)*91)*:1*-<1-7A1*-C1)),2))-2*-/2-)42),52)-62)*92)*:2*-<2-7A2*-C2))-3),.3/-53),:3),;3/-B3),.4)+/4-,44)+54)):4));4)+<4-,A4)+-8)).8),/8--48),58)):8));8),<8--A8),B8))-9),.9*-09+,39+-69))99)):9+-=9+,@9*-B9),,:))-:)-.:),4:),5:)-6:)*9:)*::)-;:),A:),B:)-C:)),;))-;)-.;),4;)+5;)-6;)*9;)*:;)-;;)+A;),B;)-C;)),<))-<)-.<),4<)+5<)-6<)*9<)*:<)-;<)+A<),B<)-C<)),=))-=)-.=),4=)+5=)-6=)*9=)*:=)-;=)+A=),B=)-C=)),>))->)-.>),4>)+5>)-6>)*9>)*:>)-;>)+A>),B>)-C>))-?*-/?)*0?+)3?)*4?),5?)-6?)*9?)*:?)-;?),<?)*=?+)@?)*A?*--@)+.@/-5@),:@),;@/-B@)+.A)*/A-+4A)*;A)*<A-+AA)*]==],
}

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
end
local function flight()
  local status=ui.view=="status"
  local state=fc.blocked and "CHECK ARM" or tele.state
  local armed=state=="ARMED"
  local waiting=state=="DISARMED" and not status
  local fail=state=="FAILSAFE"
  local c=fail and 0xE61731 or accent
  lcd.clear(rgb(bg))
  logo(12,10,bg,accent,second)
  label(85,10,fit(ui.craftName,222,mid),fg,mid)
  label(86,43,"CRSF   /   "..tele.mode.."   /   READ ONLY",sub,small)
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
  if armed or status then
    label(23,287,"GPS",second,small)
    label(65,284,num(tele.sats).." sats",fg,bold)
    box(154,285,1,20,edge)
    label(170,287,"Speed",sub,small)
    right(362,284,num(tele.speed).." km/h",fg,bold)
  else
    local msg=fail and "Failsafe detected" or state=="NO LINK" and "Waiting for CRSF telemetry" or
      state=="NO FM" and "Check FM in Discover new sensors" or waiting and "Checking flight mode" or
      "Flight status unknown. Settings locked."
    label(23,285,msg,fg,bold)
  end
  key(386,277,82,36,status and "< Back" or "Exit")
end
local function slotScreen()
  local s=ui.slots
  top(s.restore and "Restore from SD" or "Back up to SD","FC "..string.sub(fc.uid,17).."   /   "..fc.slot)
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
  centered(240,300,"PIDs   /   Advanced PID   /   Rates   /   Filters",sub,small)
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
  if ui.view=="home" then headData() render[style]()
  elseif ui.view=="flight" or ui.view=="status" then flight()
  elseif ui.view=="slots" then slotScreen()
  elseif ui.view=="list" then desk.draw()
  elseif ui.view=="edit" then desk.detail()
  elseif ui.view=="dialog" then dialogScreen()
  elseif ui.view=="busy" then
    lcd.clear(rgb(bg))
    centered(240,104,ui.note,fg,mid)
    panel(100,156,280,6,3,edge)
    panel(100+floor(getTime()/2)%211,156,70,6,3,accent)
    centered(240,182,fc.writing and "Keep power on. Do not arm." or "MSP   /   CRSF",sub,bold)
    if not fc.writing then key(145,257,190,48,"Cancel") end
  end
end

do
  local axes={"Roll","Pitch","Yaw"}
  local hues
  local function target(x,y,w,h,id,kind,value)
    ui.targets[#ui.targets+1]={x,y,w,h,id,kind,value}
  end
  local function clean(f,v)
    local s=valueText(f,v)
    if f.unit and #f.unit>0 then s=string.sub(s,1,-#f.unit-2) end
    return s
  end
  local function modified(f) return f.start~=f.value end
  local function hot(i) return not ui.review and ui.index==i end
  local function orig(i,x,y,w,h,ink,font)
    local f=ui.fields[i]
    centered(x+floor(w/2),y+floor((h-(font==tiny and 12 or 16))/2),
       "Orig "..clean(f,f.start),ink,font or small)
    target(x,y,w,h,i,"reset")
  end
  local function head(g)
    lcd.clear(rgb(bg))
    key(10,7,72,39,"< Back")
    label(94,11,pages[ui.pageId].name,fg,mid)
    if #ui.groups>1 then
      key(246,7,44,39,"<")
      key(426,7,44,39,">")
      centered(358,8,g.name,second,bold)
      local n=#ui.groups
      for k=1,n do
        box(358-10*n+20*(k-1),35,16,4,k==ui.group and accent or edge)
      end
    else
      local txt=ui.pageId==6 and valueText(ui.fields[6]).."   /   "..valueText(ui.fields[5])
        or "CHANGE ONE AT A TIME"
      right(465,18,txt,second,small)
    end
    box(10,51,460,1,edge)
  end
  local function footer()
    local f=ui.fields[ui.index]
    local n=changed(ui.fields)
    box(10,252,460,1,edge)
    key(10,261,48,50,"-",false,f.locked)
    key(258,261,48,50,"+",false,f.locked)
    local text=valueText(f)
    centered(158,262,fit(f.name,189,small),sub,small)
    centered(158,282,fit(text,187,bold),accent,bold)
    target(60,257,196,59,ui.index,"edit")
    if modified(f) then
      panel(314,261,76,50,8,card)
      centered(352,265,"Orig",sub,small)
      local s=clean(f,f.start)
      centered(352,283,fit(s,70,bold),second,bold)
      target(314,261,76,50,ui.index,"reset")
    end
    local x=modified(f) and 397 or 314
    key(x,261,470-x,50,n>0 and (n>9 and "Review" or "Review "..n) or "No changes",ui.review,n==0)
    if n>0 then
      target(x,261,470-x,50,0,"review")
      if not ui.review then panel(x+11,305,470-x-22,3,1,accent) end
    end
  end
  local function cell(i,x,y,w,h)
    local f=ui.fields[i]
    local active=hot(i)
    local color=active and on or fg
    local base=active and accent or card
    panel(x,y,w,h,math.min(9,radius),base)
    local text=clean(f)
    local font=lcd.sizeText(text,mid)<=w-4 and mid or bold
    target(x,y,w,h,i)
    if modified(f) then
      centered(x+floor(w/2),y+1,text,color,font)
      orig(i,x,y+h-22,w,22,active and on or second,w<=67 and tiny or small)
    else
      centered(x+floor(w/2),y+floor((h-28)/2)-2,text,color,font)
      if not f.choices then
        local p=(f.value-f.min)/math.max(1,f.max-f.min)
        local b=math.max(0,math.min(w-18,round((w-18)*p)))
        box(x+9,y+h-7,w-18,2,active and blend(accent,on,.22) or edge)
        if b>0 then box(x+9,y+h-7,b,2,active and on or second) end
      end
    end
  end
  local function matrix(g)
    local pid=g.kind=="pid"
    local n=pid and 5 or 3
    local x0,w=pid and 83 or 61,pid and 78 or 79
    local t=ui.fields[1].value
    local names=pid and {"P","I","D max","D min","FF"}
      or t==3 and {"Center","Max","Expo"} or t==1 and {"Rate","Acro+","Expo"}
      or t==4 and {"RC rate","Max","Expo"} or t==2 and {"RC rate","Rate","Curve"} or {"RC rate","Super","Expo"}
    for j=1,n do centered(x0+(j-1)*w+36,60,names[j],sub,bold) end
    for row,name in ipairs(axes) do
      local y=86+(row-1)*55
      panel(10,y+7,4,36,2,hues[row])
      label(19,y+15,name,hues[row],pid and bold or small)
      for col=1,n do cell(g.ids[(row-1)*n+col],x0+(col-1)*w,y,w-5,50) end
    end
  end
  local function graph(x,y,w,h)
    panel(x,y,w,h,9,card)
    for i=1,3 do
      box(x+floor(w*i/4),y+5,1,h-10,edge)
      box(x+5,y+floor(h*i/4),w-10,1,edge)
    end
  end
  local function plot(x,y,w,h,fn,steps,limit,color,thick)
    local px,py
    for i=0,steps do
      local v=fn(i/steps)
      if not v then return end
      local xx,yy=x+6+(w-12)*i/steps,y+h-6-(h-12)*math.min(1,math.max(0,v/limit))
      if px then
        line(px,py,xx,yy,color)
        if thick then line(px,py-1,xx,yy-1,color) end
      end
      px,py=xx,yy
    end
    if thick then dot(round(px),round(py),3,color) end
  end
  local function curve()
    local axis=floor((ui.index-2)/3)+1
    local maxRate=1
    for i=1,3 do maxRate=math.max(maxRate,angularRate(ui.fields,ui.raw,i,1) or 0) end
    centered(389,60,valueText(ui.fields[1]),second,bold)
    graph(304,86,166,126)
    for k=1,3 do
      local i=(axis-1+k)%3+1
      plot(304,86,166,126,function(x) return angularRate(ui.fields,ui.raw,i,x) end,36,maxRate,
         k==3 and hues[i] or blend(card,hues[i],.62),k==3)
    end
    local v=angularRate(ui.fields,ui.raw,axis,1)
    if v then
      label(306,221,axes[axis],hues[axis],bold)
      right(469,221,num(v).." deg/s",fg,bold)
    else centered(387,222,"Curve unavailable",sub,small) end
  end
  local function rail(f,v,x,y,w,c,base)
    local function xpos(n) return x+round(w*math.max(0,math.min(1,(n-f.min)/math.max(1,f.max-f.min)))) end
    local pos=xpos(v)
    box(x,y-2,w,4,blend(base,c,.25))
    if pos>x then box(x,y-2,pos-x,4,c) end
    for i=1,3 do box(x+floor(w*i/4),y-4,1,8,blend(base,c,.52)) end
    if v~=f.start then box(xpos(f.start)-1,y-7,3,14,c) end
    dot(pos,y,7,c)
    dot(pos,y,3,base)
  end
  local function sliders(g,short)
    local h=math.min(60,floor(192/#g.ids))
    local width=short and 287 or 460
    local x0=short and 111 or 190
    for index,i in ipairs(g.ids) do
      local y=57+(index-1)*h
      local f=ui.fields[i]
      local c,b=hot(i) and on or fg,hot(i) and accent or card
      panel(10,y,width,h-4,8,b)
      target(10,y,width,h-4,i)
      local name=short and ({"Midpoint","Expo","Mode","Limit %"})[index] or f.name
      label(21,y+floor((h-(modified(f) and 39 or 24))/2),fit(name,x0-34,bold),c,bold)
      -- A value change must never move the track beneath a finger.
      if modified(f) then
        local yy=y+floor((h-1)/2)
        label(21,yy,"Orig "..clean(f,f.start),c,small)
        target(12,yy,x0-18,h-4-(yy-y),i,"reset")
      end
      if f.choices then
        local n=f.max-f.min+1
        local ww=floor((width-x0-3)/n)
        for j=f.min,f.max do
          local x=x0+(j-f.min)*ww
          local active=j==f.value
          if active then panel(x,y+3,ww-3,h-10,6,c) end
          centered(x+floor((ww-3)/2),y+floor((h-20)/2),f.choices[j],active and b or c,small)
          target(x,y,ww,h-4,i,"set",j)
        end
      else
        local endX=width-(short and 62 or 84)
        if endX-x0>=32 then
          rail(f,f.value,x0,y+floor((h-4)/2),endX-x0,c,b)
          target(x0-5,y,endX-x0+10,h-4,i,"rail",x0)
        end
        right(width-2,y+floor((h-24)/2),valueText(f),c,bold)
      end
    end
  end
  local function throttle(g)
    sliders(g,true)
    local f=ui.fields
    local function sample(x)
      local m,e=f[11].value,f[12].value
      local d=round(100*x)-m
      local y=d>0 and 100-m or d<0 and m or 1
      local n=d*(100-e+floor(e*d*d/(y*y)))/10
      local v=10*m+(n<0 and math.ceil(n) or floor(n))
      if f[13].value==1 then v=v*f[14].value/100
      elseif f[13].value==2 then v=math.min(v,f[14].value*10) end
      return v
    end
    centered(387,65,"Throttle",second,bold)
    graph(305,94,165,119)
    plot(305,94,165,119,sample,10,1000,accent,true)
    centered(387,222,"Nominal output",sub,small)
  end
  local function tiles(g)
    for k,i in ipairs(g.ids) do
      local x,y=10+(k-1)%2*233,58+floor((k-1)/2)*64
      local f,c=ui.fields[i],hot(i) and on or fg
      panel(x,y,227,58,9,hot(i) and accent or card)
      label(x+12,y+5,f.name,c,small)
      label(x+11,y+21,valueText(f),c,mid)
      target(x,y,227,58,i)
      if modified(f) then orig(i,x+125,y+8,98,42,c) end
    end
  end
  local function osd(g)
    local raw=ui.raw
    local f=ui.fields[ui.index]
    local count=raw[#raw-6]
    local function active(v,k) return floor(v/2^(k-1))%2==1 end
    for k,i in ipairs(g.ids) do
      local y=58+(k-1)*38
      local field=ui.fields[i]
      local c=hot(i) and on or fg
      panel(10,y,227,35,7,hot(i) and accent or card)
      target(10,y,227,35,i)
      label(20,y+8,field.name,c,bold)
      right(228,y+(modified(field) and 1 or 10),clean(field),c,small)
      if modified(field) then
        box(11,y+6,3,23,hot(i) and on or accent)
        right(228,y+18,"Orig "..clean(field,field.start),c,small)
        target(133,y+17,100,18,i,"reset")
      end
    end
    local h=raw[2]==2 and 13 or 16
    local function coord(field)
      local n=raw[field.pos]+256*raw[field.pos+1]
      return n%32+32*(floor(n/1024)%2),floor(n/32)%32
    end
    local X,Y=coord(f)
    local profile=raw[#raw-5]
    if profile<1 or profile>count then profile=1 end
    local system=raw[2]==2 and "NTSC" or raw[2]==1 and "PAL" or "AUTO"
    label(252,58,system.."   /   P"..profile,sub,small)
    right(466,58,"X "..X.."     Y "..Y,second,small)
    panel(246,79,224,112,9,card)
    for j=1,4 do box(249+44*j,83,1,104,blend(card,fg,.08)) end
    for j=1,3 do box(251,80+27*j,214,1,blend(card,fg,.08)) end
    box(349,134,18,1,sub) box(358,126,1,17,sub)
    if raw[2]==0 then for j=0,20 do box(253+j*10,168,4,1,edge) end end
    for i,item in ipairs(ui.fields) do
      local col,row=coord(item)
      if i~=ui.index and row<h and col<30 and active(item.value,profile) then
        box(254+7*col,86+floor(97*row/(h-1)),6,3,sub)
      end
    end
    if X<30 and Y<h then
      local x,y=256+7*X,87+floor(97*Y/(h-1))
      dot(x,y,6,accent) dot(x,y,3,active(f.value,profile) and on or card)
      local text=fit(f.name,81,small)
      local tx=X<15 and x+9 or x-9-lcd.sizeText(text,small)
      local ty=math.max(81,math.min(170,y-9))
      panel(tx-3,ty,lcd.sizeText(text,small)+6,18,4,accent)
      label(tx,ty+1,text,on,small)
    end
    for k=1,count do
      local w=floor(231/count)
      local x=246+(k-1)*w
      key(x,198,w-7,46,count==1 and valueText(f) or "P"..k,active(f.value,k))
      target(x,198,w-7,46,ui.index,"toggle",k)
    end
  end
  local function segments(g,profile)
    for k,i in ipairs(g.ids) do
      local f=ui.fields[i]
      local x0,h=profile and 121 or 118,profile and 73 or 41
      local y=(profile and 70 or 59)+(k-1)*(profile and 91 or 47)
      local labelText=profile and (k==1 and "PID" or "Rate") or ({"Band","Channel","Power ID","Pit mode"})[k]
      label(20,y+floor((h-(modified(f) and 40 or 20))/2),labelText,hot(i) and accent or fg,bold)
      target(10,y,105,h,i)
      if hot(i) then panel(10,y+3,4,h-6,2,accent) end
      if modified(f) then orig(i,13,y+floor(h/2),98,floor(h/2),second) end
      local w=math.min(110,floor((476-x0)/(f.max-f.min+1)))
      for v=f.min,f.max do
        local x=x0+(v-f.min)*w
        local selected=f.value==v
        local c=selected and on or fg
        panel(x,y,w-5,h,math.min(radius,8),selected and accent or card)
        local cx=x+floor((w-5)/2)
        centered(cx,y+floor((h-(profile and 36 or 20))/2),clean(f,v),c,profile and DBLSIZE or bold)
        if profile and selected and not modified(f) then centered(cx,y+51,"Active",on,small) end
        if not f.locked then target(x,y,w-5,h,i,"set",v) end
      end
    end
  end
  function desk.draw()
    if not ui.groups then desk.setup() end
    local g=ui.groups[ui.group]
    ui.targets={}
    local bright=style==2 or style==5 or style==7 or style==8
    hues=bright and {0xB91F4E,0x00674D,0x2451B6} or {0xFF88AB,0x74E4C3,0x84BEFF}
    head(g)
    if g.kind=="pid" then matrix(g)
    elseif g.kind=="rates" then matrix(g) curve()
    elseif g.kind=="throttle" then throttle(g)
    elseif g.kind=="tiles" then tiles(g)
    elseif g.kind=="osd" then osd(g)
    elseif g.kind=="vtx" or g.kind=="profiles" then segments(g,g.kind=="profiles")
    else sliders(g,false) end
    footer()
  end
  function desk.detail()
    local f=ui.fields[ui.index]
    top(pages[ui.pageId].name,"DRAFT   /   "..fc.slot)
    centered(240,66,f.name,fg,mid)
    panel(88,105,304,71,radius,card)
    local text=valueText(f,ui.edit)
    centered(240,123,text,accent,lcd.sizeText(text,DBLSIZE)>296 and mid or DBLSIZE)
    key(10,105,69,71,"-",true)
    key(401,105,69,71,"+",true)
    local many=not f.choices and (f.max-f.min)>10*f.step
    if not f.choices then
      rail(f,ui.edit,105,208,270,accent,bg)
      label(96,226,clean(f,f.min),sub,small)
      right(385,226,clean(f,f.max),sub,small)
    else
      centered(240,203,"Use + or - to select",sub,bold)
    end
    if many then
      local amt=string.format("%g",10*f.step/f.scale)
      key(10,191,69,48,"-"..amt) key(401,191,69,48,"+"..amt)
    end
    key(10,267,118,45,"Cancel")
    key(136,267,208,45,"Orig  "..valueText(f,f.start))
    key(352,267,118,45,"Done",true)
  end
  function desk.value(f,x,x0,w)
    local p=math.max(0,math.min(1,(x-x0)/w))
    return math.min(f.max,f.min+round((f.max-f.min)*p/f.step)*f.step)
  end
end

do
  local names=design.names
  function design.draw()
    local a=ui.appearance
    local s,l=style,letter
    style,letter=a.style,a.letter
    pick()
    top("Appearance","SD CARD")
    logo(14,65,bg,accent,second)
    label(92,69,"THEME   "..a.style.." / 14",a.index==1 and accent or sub,small)
    label(91,88,names[a.style],fg,mid)
    key(311,68,70,52,"<",a.index==1)
    key(397,68,73,52,">",a.index==1)
    for i,c in ipairs(colors) do
      local x=10+(i-1)*33
      if a.style==i then panel(x,132,30,27,6,fg) end
      panel(x+2,134,26,23,5,c[1])
      panel(x+6,139,18,13,4,c[4])
    end
    label(13,164,"LOGO",sub,small)
    right(467,164,a.edit and "Turn to change   /   ENT to finish" or "A - Z",second,small)
    for i=0,3 do
      local x=10+i*116
      local hot=a.index==i+2
      panel(x,187,110,56,radius,hot and accent or card)
      local ink=hot and on or fg
      centered(x+18,204,"-",ink,bold)
      centered(x+55,199,string.sub(letter,i+1,i+1),ink,mid)
      centered(x+92,204,"+",ink,bold)
    end
    key(10,267,152,44,"Cancel")
    key(170,267,140,44,"Default")
    key(318,267,152,44,"Save",a.index==6)
    style,letter=s,l
  end
end

end

local function allowed(i)
  local f=ui.fields[i]
  if not f then return review() end
  if f.locked then
    return dialog("Read only",{f.name.."    "..valueText(f),"This value cannot be edited here."},nil,nil,listing)
  end
  if pages[ui.pageId].single and changed(ui.fields)>0 and f.start==f.value then
    return alert("One change per save",{"Save or reset the edited item first."},listing)
  end
  return true
end
local function startEdit(i)
  if not allowed(i) then return end
  ui.index,ui.review=i,false
  ui.edit=ui.fields[i].value
  view("edit")
end
local function stepValue(dir)
  local f=ui.fields[ui.index]
  local delta=dir*f.step
  local v=ui.edit+delta
  if f.choices then
    while v>=f.min and v<=f.max and not f.choices[v] do v=v+delta end
  end
  if v>=f.min and v<=f.max then ui.edit=v
  elseif not f.choices then ui.edit=math.max(f.min,math.min(f.max,v)) end
  dirty=true
end
local function inline(i,kind,n,t)
  if not allowed(i) then return end
  local f=ui.fields[i]
  ui.index,ui.review,dirty=i,false,true
  if kind=="adjust" then
    ui.edit=f.value stepValue(n) f.value=ui.edit ui.edit=nil
  elseif kind=="set" then f.value=n
  elseif kind=="toggle" then
    local mask=2^(n-1)
    f.value=f.value+(floor(f.value/mask)%2==1 and -mask or mask)
  elseif kind=="rail" then f.value=desk.value(f,n,t[7],t[3]-10) end
end
local function dispatch(event,touch)
  local tap=event==EVT_TOUCH_TAP and touch
  local x,y=tap and tap.x or -1,tap and tap.y or -1
  local function pressed(a,b,w,h) return tap and x>=a and x<a+w and y>=b and y<b+h end
  local scroll=event==EVT_VIRTUAL_NEXT and 1 or event==EVT_VIRTUAL_PREV and -1 or 0
  local swipe=event==EVT_TOUCH_SLIDE and touch
  local page=(event==EVT_VIRTUAL_NEXT_PAGE or swipe and (swipe.swipeLeft or swipe.swipeUp)) and 1
      or (event==EVT_VIRTUAL_PREV_PAGE or swipe and (swipe.swipeRight or swipe.swipeDown)) and -1 or 0
  local back,enter=event==EVT_VIRTUAL_EXIT,event==EVT_VIRTUAL_ENTER
  if ui.view=="flight" then
    if back or pressed(382,272,97,48) then return 1 end
  elseif ui.view=="status" then
    if back or pressed(382,272,97,48) then home() end
  elseif ui.view=="slots" then
    local s=ui.slots
    local first=s.restore and 1 or 3
    if back or pressed(10,9,77,39) then home()
    elseif scroll~=0 or page~=0 then
      s.index=first+(s.index-first+scroll+page)%(6-first)
      dirty=true
    elseif enter then fc.chooseSlot(s.index)
    elseif tap then
      for i=first,5 do
        if pressed(10,60+48*(i-1),460,44) then
          s.index=i
          fc.chooseSlot(i)
          break
        end
      end
    end
  elseif ui.view=="busy" then
    if not fc.writing and (back or pressed(145,257,190,48)) then fc.reset() end
  elseif ui.view=="design" then
    design.input(back,enter,scroll,page,pressed,x,y,event==EVT_VIRTUAL_ENTER_LONG)
  elseif ui.view=="home" then
    if back or tap and contains(12,x,y) then return 1 end
    if event==EVT_VIRTUAL_ENTER_LONG or tap and contains(11,x,y) then
      design.start()
    elseif page~=0 then cycle(page)
    elseif scroll~=0 then focus=(focus-1+scroll)%10+1 dirty=true
    elseif enter then fc.open(focus)
    elseif tap then
      for i=0,10 do
        if contains(i,x,y) then
          if i==0 then cycle(1) else fc.open(i) end
          break
        end
      end
    end
  elseif ui.view=="list" then
    if back or pressed(10,7,72,39) then
      if changed(ui.fields)>0 then
        dialog("Discard edits?",{"The FC has not been changed."},home,"Discard",listing)
      else home() end
    elseif event==EVT_VIRTUAL_ENTER_LONG then
      if not ui.review then ui.fields[ui.index].value=ui.fields[ui.index].start dirty=true end
    elseif scroll~=0 then desk.move(scroll)
    elseif enter then
      if ui.review then review() else startEdit(ui.index) end
    elseif pressed(10,261,48,50) then inline(ui.index,"adjust",-1)
    elseif pressed(258,261,48,50) then inline(ui.index,"adjust",1)
    elseif #ui.groups>1 and pressed(246,7,44,39) then desk.page(-1)
    elseif #ui.groups>1 and pressed(426,7,44,39) then desk.page(1)
    elseif tap or swipe then
      local sx,sy=tap and x or swipe.startX,tap and y or swipe.startY
      for k=#ui.targets,1,-1 do
        local t=ui.targets[k]
        if sx and sy and sx>=t[1] and sx<t[1]+t[3] and sy>=t[2] and sy<t[2]+t[4] then
          local i,kind,n=t[5],t[6],t[7]
          if swipe then
            if kind=="rail" and swipe.x and math.abs(swipe.y-sy)<26 then
              inline(i,kind,swipe.x,t) return 0
            end
          elseif kind=="reset" then
            ui.index,ui.review,dirty=i,false,true
            ui.fields[i].value=ui.fields[i].start
          elseif kind=="review" then review()
          elseif kind=="edit" then startEdit(i)
          elseif kind then inline(i,kind,kind=="rail" and x or n,t)
          elseif i==ui.index and not ui.review then startEdit(i)
          else ui.index,ui.review,dirty=i,false,true end
          break
        end
      end
      if page~=0 and #ui.groups>1 then desk.page(page) end
    elseif page~=0 then
      -- On the wheel-only display include Review at the end of the pages.
      if compactLCD and changed(ui.fields)>0 and not ui.review and
          ((page<0 and ui.group==1) or (page>0 and ui.group==#ui.groups)) then
        ui.review,dirty=true,true
      elseif ui.review and compactLCD then desk.move(page)
      elseif #ui.groups>1 then desk.page(page) end
    end
  elseif ui.view=="edit" then
    local f=ui.fields[ui.index]
    local many=not f.choices and (f.max-f.min)>10*f.step
    if back or pressed(10,9,77,39) or pressed(10,267,118,45) then listing()
    elseif enter or pressed(352,267,118,45) then f.value=ui.edit listing()
    elseif pressed(136,267,208,45) or event==EVT_VIRTUAL_ENTER_LONG then
      ui.edit=f.start dirty=true
    elseif scroll~=0 then stepValue(scroll)
    elseif pressed(10,105,69,71) then stepValue(-1)
    elseif pressed(401,105,69,71) then stepValue(1)
    elseif not f.choices and (pressed(91,185,298,52) or
        swipe and swipe.startY and swipe.startY>=185 and swipe.startY<237 and swipe.startX>=91 and swipe.startX<389) then
      ui.edit=desk.value(f,tap and x or swipe.x,105,270) dirty=true
    elseif many and page~=0 then stepValue(page*10)
    elseif many and pressed(10,191,69,48) then stepValue(-10)
    elseif many and pressed(401,191,69,48) then stepValue(10) end
  elseif ui.view=="dialog" then
    local d=ui.dialog
    local n=math.ceil(#d.lines/5)
    local left=n>1 and 183 or 10
    local right=left+240-floor(left/2)
    if back then d.back()
    elseif not d.go then
      if enter or pressed(10,267,460,45) then d.back() end
    elseif scroll~=0 then d.option=3-d.option dirty=true
    elseif n>1 and (page~=0 or pressed(10,267,46,45) or pressed(126,267,46,45)) then
      local dir=page~=0 and page or (x<56 and -1 or 1)
      d.page=math.max(1,math.min(n,d.page+dir)) dirty=true
    elseif enter and d.option==1 or pressed(left,267,right-left-9,45) then d.back()
    elseif enter and d.option==2 or pressed(right,267,470-right,45) then
      if d.page<n then d.page=d.page+1 dirty=true
      else local act=d.go ui.dialog=nil act() end
    end
  end
  return 0
end
local function init()
  letter=type(LOGO)=="string" and string.upper(LOGO) or ""
  if #letter~=4 or not string.match(letter,"^[A-Z]+$") then letter="ACRO" end
  style=render[THEME] and THEME or 1
  local saved,logoText=design.read()
  if saved then style,letter=saved,logoText end
  focus,dirty,controls=1,true,{}
  ui.craftName=unnamed
  ui.lastDraw,ui.state=-100,nil
  ui.held=nil
  fc.blocked,fc.lock,fc.uncertain=nil,nil,nil
  fc.reset()
  tele.discover()
  view("flight")
end
local function run(event,touch)
  local now=getTime()
  local old=ui.view
  tele.update(now)
  fc.tick(now)
  -- Color EdgeTX sends ENTER on release even after ENTER_LONG. The Lua
  -- killEvents API excludes ENTER. Consume only that release, even if a
  -- view transition occurred while the encoder was held down.
  if event==EVT_ENTER_FIRST then ui.held=nil
  elseif event==EVT_VIRTUAL_ENTER_LONG then ui.held=true
  elseif event==EVT_VIRTUAL_ENTER and ui.held then
    event,ui.held=0,nil
  end
  -- Never send the tap that opened a page to its first control.
  if ui.view==old and event~=0 and dispatch(event,virtualTouch(touch))==1 then return 1 end
  local since=now-ui.lastDraw
  local needs=(ui.view=="flight" or ui.view=="status") and (since>=20 or ui.state~=tele.state)
    or ui.view=="busy" and since>=10
    or ui.view=="home" and since>=50 and (ui.v~=tele.v or ui.lq~=tele.lq)
  if dirty or needs or since<0 then
    if ui.view=="design" then design.draw() else draw() end
    ui.lastDraw,ui.state,ui.v,ui.lq=now,tele.state,tele.v,tele.lq
    dirty=false
  end
  return 0
end

return {init=init,run=run}

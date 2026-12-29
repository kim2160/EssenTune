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

-- All drawing coordinates are native PA01 pixels. Wheel order follows the
-- reading order of each grid. No on-screen touch controls are required.
local names={"Status","Profiles","Rates","Tuning","VTX","OSD","PIDs","Filters","Back up","Restore"}
local marks={"gauge","profiles","rates","tuning","vtx","osd","pid","filter"}
local homeName,homeVolts,homeQuality,homeState,homeTag,homeBackup,homeHint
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
  if homeHint then desk.pager(false,homeBackup,fg,sub,accent)
  else
    label(9,203,"SD BACKUPS",sub,tiny)
    label(9,216,homeBackup,fg,bold)
  end
  for i=9,10 do
    local x=(homeHint and 8 or 108)+(i-9)*104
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
  homeName,homeVolts,homeQuality,homeState,homeTag,homeBackup,homeHint=homeHeader()
  lcd.clear(rgb(bg))
  render[style]()
  footer()
end

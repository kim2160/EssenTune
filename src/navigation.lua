local desk={}
-- Keep the page number and chevron together at the edge we travel toward.
function desk.pager(back,note,ink,muted,chevron)
  local mini=compactLCD
  local x=mini and 8 or 12
  local cy=mini and (back and 223 or 219) or (back and 298 or 289)
  local span,stroke=mini and 10 or 15,mini and 4 or 6
  local tip=back and x+3 or mini and 308 or style==11 and 452 or 461
  for k=0,span do
    local px=tip+(back and k or -k)
    box(px,cy-k-stroke/2,stroke,stroke,chevron)
    if k>0 then box(px,cy+k-stroke/2,stroke,stroke,chevron) end
  end
  local tx=back and x+(mini and 26 or 37) or mini and 225 or style==11 and 320 or 328
  label(tx,cy-(mini and (note and 15 or 9) or (note and 23 or 15)),
      back and "PAGE 2/2" or "PAGE 1/2",ink,mini and bold or mid)
  if note then label(tx,cy+(mini and 2 or 4),note,muted,small) end
end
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
      group("Throttle","throttle",ui.fields[15] and {11,12,13,14,15} or {11,12,13,14})
      group("Rate type","rtype",{1})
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
    elseif id==7 then group("Profiles","profiles",{1,2})
    elseif id==11 then
      group("Return","sliders",{1,2,3,4,5})
      group("Approach","sliders",{6,7,8,9})
      group("Throttle","sliders",{10,11,12})
      group("Read only","sliders",{13,14})
    elseif id==12 then
      group(pages.api>=47 and "Altitude" or "Throttle","sliders",{1,2,3})
      group(pages.api>=48 and "Position" or "Velocity","sliders",ui.fields[7] and {4,5,6,7} or {4,5,6})
    elseif id==13 then group(fc.battery and "Battery profile "..fc.battery or "Per cell","sliders",
      ui.fields[5] and {1,2,3,4,5} or {1,2,3,4})
    elseif id==14 then
      group("Stage 2","sliders",{1,2,3,4})
      group("Landing","sliders",{5,6})
    elseif id==15 then
      group("Sticks","sliders",{1,2,3,4})
      group("Smoothing","sliders",{5,6,7,8})
    end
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

-- Draw SD anchors, not text widths. The inset marks the valid range for
-- multi-cell elements. The active axis is shared by keys and touch.
function desk.position()
  local p,f=ui.pos,ui.fields[ui.index]
  local mini=compactLCD
  local left,top,cell=mini and 7 or 10,mini and 40 or 60,mini and 8 or 11
  local w,h=30*cell,p.rows*cell
  local _,profile=pages.osdProfiles(ui.raw)
  local function button(x,y,bw,bh,s,active)
    panel(x,y,bw,bh,math.min(radius,7),active and accent or card)
    centered(x+floor(bw/2),y+floor((bh-(mini and 18 or 20))/2),s,active and on or fg,bold)
  end
  lcd.clear(rgb(bg))
  label(left,mini and 6 or 11,"Move  /  "..f.name,fg,mini and bold or mid)
  local system=ui.raw[2]==1 and "PAL" or ui.raw[2]==2 and "NTSC" or "AUTO"
  right(mini and 313 or 470,mini and 9 or 18,(demo.active and "DEMO" or system).."   30 x "..p.rows,second,small)
  box(left,top,w,h,card)
  if p.lo>0 or p.hi<29 then
    box(left,top,w,h,blend(bg,card,.24))
    box(left+p.lo*cell,top,(p.hi-p.lo+1)*cell,(p.bottom+1)*cell,card)
  end
  local soft=blend(card,fg,.09)
  for i=0,30 do box(left+i*cell,top,1,h,i%5==0 and edge or soft) end
  for i=0,p.rows do box(left,top+i*cell,w,1,i%5==0 and edge or soft) end
  for i,item in ipairs(ui.fields) do
    local x,y=pages[5].coord(item.xy)
    if i~=ui.index and x<30 and y<p.rows and floor(item.value/2^(profile-1))%2==1 then
      box(left+x*cell+2,top+y*cell+2,cell-3,cell-3,sub)
    end
  end
  if p.x<30 and p.y<p.rows then
    local x,y=left+p.x*cell,top+p.y*cell
    local shade=blend(card,accent,.35)
    box(left,y+floor(cell/2),w,1,shade)
    box(x+floor(cell/2),top,1,h,shade)
    box(x,y,cell+1,cell+1,accent)
    box(x+3,y+3,cell-5,cell-5,on)
  end
  if mini then
    button(254,40,60,37,"X "..p.x,p.axis==1)
    button(254,84,60,37,"Y "..p.y,p.axis==2)
    label(8,178,"Return Orig  "..xyText(f.startXY),second,bold)
    right(312,178,"PAGE  X / Y",fg,bold)
    box(7,205,306,1,edge)
    label(8,213,"RTN  Cancel",sub,small)
    centered(160,213,"Wheel  Move",sub,small)
    right(312,213,"ENT  Done",accent,small)
  else
    button(350,60,120,48,"X     "..p.x,p.axis==1)
    button(350,114,120,48,"Y     "..p.y,p.axis==2)
    button(350,168,55,52,"-",false)
    button(413,168,57,52,"+",false)
    label(10,241,"Tap or drag an anchor",sub,small)
    right(470,241,"PAGE   X / Y",second,small)
    button(10,267,118,45,"Cancel",false)
    button(136,267,208,45,"Return Orig   "..xyText(f.startXY),false)
    button(352,267,118,45,"Done",true)
  end
end

-- Page two has its own focus. Never remap the ten home tiles or their
-- theme-specific hit boxes while a finger is moving across the screen.
do
  local function symbol(i,x,y,c,b)
    if i==11 then
      dot(x,y-3,10,c) dot(x,y-3,7,b) dot(x,y-3,3,c)
      for j=0,6 do box(x-6+j,y+5+j,13-2*j,1,c) end
      box(x-7,y+14,15,2,c)
    elseif i==12 then
      for j=-1,1 do
        local xx=x+j*9
        box(xx-1,y-11,2,24,c)
        dot(xx,y+(j==0 and -6 or j==1 and 2 or 6),4,c)
      end
    elseif i==13 then
      box(x-14,y-8,26,17,c) box(x-12,y-6,22,13,b)
      box(x+12,y-3,3,7,c)
      for j=0,2 do box(x-10+6*j,y-4,4,9,c) end
    elseif i==14 then
      box(x-11,y-11,23,15,c)
      for j=0,9 do box(x-10+j,y+4+j,21-2*j,1,c) end
      box(x-1,y-7,3,8,b) dot(x,y+5,2,b)
    else
      for j=0,3 do box(x-13+7*j,y+6-j*6,4,5+j*6,c) end
    end
  end
  function desk.more()
    local mini=compactLCD
    local w,h=mini and 320 or 480,mini and 240 or 320
    local pad,gap=mini and 6 or 10,mini and 8 or 12
    local tw=(w-2*pad-gap)/2
    local th=mini and 50 or 65
    local top=mini and 41 or 58
    lcd.clear(rgb(bg))
    if not mini then
      panel(10,8,80,39,radius,card)
      centered(50,17,"< Home",fg,bold)
    end
    label(mini and 8 or 103,mini and 7 or 13,"More settings",fg,mid)
    right(w-pad,mini and 11 or 17,fc.badge(),accent,bold)
    box(pad,top-9,w-2*pad,1,edge)
    ui.moreHits={}
    for i=11,#menu do
      local x=pad+(i-11)%2*(tw+gap)
      local y=top+floor((i-11)/2)*(th+(mini and 5 or 8))
      local width=(i==#menu and (i-11)%2==0) and w-2*pad or tw
      local active=ui.more==i
      local c,t,a=active and accent or card,active and on or fg,active and on or second
      panel(x,y,width,th,radius,c)
      ui.moreHits[i]={x,y,width,th}
      if mini then
        symbol(i,x+21,y+24,a,c)
        label(x+43,y+5,title[i],t,bold)
        label(x+43,y+26,fit(menu[i][2],width-47,small),a,small)
      else
        local face=blend(c,a,.11)
        panel(x+12,y+10,44,44,radius,face)
        symbol(i,x+34,y+32,a,face)
        label(x+68,y+5,title[i],t,mid)
        label(x+69,y+37,menu[i][2],active and on or sub,small)
      end
    end
    box(pad,h-(mini and 33 or 43),w-2*pad,1,edge)
    desk.pager(true,nil,fg,sub,accent)
    right(w-pad-3,h-(mini and 23 or 30),mini and "RTN  Home" or "Swipe for home",sub,small)
  end
end

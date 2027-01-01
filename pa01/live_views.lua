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
    if demo.active then
      panel(151,5,52,25,4,0x131D29)
      centered(177,10,"DEMO",0xFFFFFF,small)
    end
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
    if f.unit and s~="Auto" then s=string.sub(s,1,-#f.unit-2) end
    return s
  end
  local function tile(i,x,y,w,h)
    local active=hot(i)
    local b,c=active and accent or card,active and on or fg
    panel(x,y,w,h,math.min(6,radius),b)
    local f=ui.fields[i]
    if modified(f) then box(x,y+4,3,h-8,active and on or accent) end
    return b,c
  end
  local function matrix(g)
    local pid=g.kind=="pid"
    local n=pid and 5 or 3
    local t=ui.fields[1].value
    local terms=pid and (pages.api>=47 and {"P","I","D","D max","FF"} or {"P","I","D max","D min","FF"})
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
        if modified(f) then box(x+12,y+26,w-24,2,hot(i) and on or accent) end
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
    local function sample(x) return throttleCurve(ui.fields,ui.raw,x) end
    graph("Throttle","Nominal output")
    plot(sample,pages.api>=47 and 11 or 10,1,accent,true)
  end
  local function rail(f,v,x,y,w,c,b,r)
    local function pos(n)
      return x+round(w*math.max(0,math.min(1,(n-f.min)/math.max(1,f.max-f.min))))
    end
    local endX=pos(v)
    box(x,y-1,w,3,blend(b,c,.25))
    if endX>x then box(x,y-1,endX-x,3,c) end
    if not f.startField and f.start~=v then box(pos(f.start)-1,y-r,2,r*2+1,c) end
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
        local titleText=short and ({"Midpoint","Expo","Mode","Limit","Hover"})[k] or f.name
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
    local count,profile=pages.osdProfiles(raw)
    local rows=raw[2]==2 and 13 or 16
    local system=raw[2]==2 and "NTSC" or raw[2]==1 and "PAL" or "AUTO"
    local function active(v,k) return floor(v/2^(k-1))%2==1 end
    local function coord(item)
      return pages[5].coord(item.xy)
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
        textIn(x,y,width-3,profile and 34 or h,f.codes and f.codes[v] or clean(f,v),c,profile and mid or bold,0)
        if profile and v==f.start then textIn(x,y+31,width-3,17,"Active",c,small,0) end
      end
    end
  end
  local function footer()
    local n=changed(ui.fields)
    if ui.review then
      panel(6,165,308,41,math.min(radius,8),accent)
      textIn(12,165,296,41,"Change Review   /   "..n,on,mid,0)
      return hint("RTN  Back","ENT  Open","Wheel  Move")
    end
    local f=ui.fields[ui.index]
    panel(6,165,308,41,math.min(radius,8),card)
    local compare=n>0 and 142 or 176
    textIn(14,166,compare-18,19,f.name,fg,bold)
    local old=f.xy~=f.startXY and xyText(f.startXY) or valueText(f.startField or f,f.start)
    textIn(14,185,compare-18,19,"Return Orig "..old,sub,small)
    box(compare,172,1,27,edge)
    textIn(compare+4,165,(n>0 and 242 or 310)-compare-4,41,valueText(f),accent,mid,0)
    if n>0 then
      panel(246,171,62,29,math.min(radius,5),accent)
      textIn(246,171,62,29,n..(n==1 and " edit" or " edits"),on,bold,0)
    end
    local tip=n>0 and "Change Review" or #ui.groups>1 and "PAGE  Group" or "Wheel  Move"
    hint("RTN  Back",f.locked and "Read only" or "ENT  Edit",tip)
  end
  function desk.draw()
    if not ui.groups then desk.setup() end
    local g=ui.groups[ui.group]
    local id=ui.pageId
    local caption=#ui.groups>1 and g.name.."  "..ui.group.."/"..#ui.groups or id>=11 and g.name or "One per save"
    local titleText=pages[id].name
    if id==6 then
      titleText=titleText.." / "..valueText(ui.fields[6])
      caption=valueText(ui.fields[5])
    end
    band(titleText,caption,pageIcon[id])
    if g.kind=="pid" then matrix(g)
    elseif g.kind=="rates" then matrix(g) rates()
    elseif g.kind=="rtype" then
      local f=ui.fields[1]
      for v=0,4 do
        local x,y=6+104*(v%3),42+42*floor(v/3)
        local active=f.value==v
        panel(x,y,100,37,math.min(radius,6),active and accent or card)
        textIn(x+2,y,96,37,f.choices[v],active and on or fg,bold,0)
      end
      textIn(6,127,308,27,"Changing type resets all three axes",sub,small,0)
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
    textIn(14,174,143,30,"Return Orig "..valueText(f.startField or f,f.start),second,bold)
    textIn(161,174,145,30,ui.pageId==5 and "PAGE  Move XY" or "Hold ENT  Reset",sub,small,1)
    local many=not f.choices and f.max-f.min>10*f.step
    if many then
      local step=string.format("%g",10*f.step/f.scale)
      textIn(89,154,142,20,"PAGE  +/- "..step,second,small,0)
    end
    hint("RTN  Cancel","Wheel  Adjust","ENT  Done")
  end
  local function slots()
    local s=ui.slots
    band(s.restore and "Restore" or "Back up",string.sub(fc.uid,17).." / "..backupSlot(s.pair))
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
    textIn(6,189,308,22,s.restore and "< PAGE / Profiles / Active "..fc.slot.." >"
      or "All available settings / Active profile",s.restore and accent or sub,small,0)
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
    local state=demo.active and "DEMO" or fc.guard or tele.state
    local waiting=state=="DISARMED" and not status
    local fail=state=="FAILSAFE"
    local armed=state=="ARMED"
    lcd.clear(rgb(bg))
    brand(7,5,bg,accent,second)
    textIn(54,1,146,25,fc.cold and not fc.ready and "Connection" or ui.craftName,fg,mid)
    textIn(54,25,146,19,status and fc.ready and ("BF "..fc.version.."   API 1."..pages.api)
      or "CRSF  /  "..(state=="NO FM" and (tele.hasFM and "FM: no data" or "FM: not found")
      or (tele.fm or "--").."  /  READ ONLY"),sub,small)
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
    if not fc.uncertain and (armed or status and state=="DISARMED") then
      textIn(13,190,132,23,"GPS  "..num(tele.sats).." sats",second,small)
      textIn(148,190,159,23,"Speed  "..num(tele.speed).." km/h",fg,small,1)
    else
      local message=fc.linkHint() or fail and "Failsafe detected" or waiting and "Checking flight mode" or
        "Flight status unknown. Settings locked."
      textIn(11,190,298,23,message,fg,bold,0)
    end
    textIn(7,214,306,25,status and VERSION.."   /   RTN  Back" or "RTN  Exit",accent,small,0)
  end
  local function busy()
    if ui.preview then
      desk.draw()
      box(0,164,320,76,bg)
      panel(6,167,308,37,radius,card)
      textIn(10,167,300,37,demo.active and "DEMO   /   Nova 5" or "Preview  /  Checking live values...",second,bold,0)
      return hint("","RTN  Cancel","")
    end
    lcd.clear(rgb(bg))
    textIn(8,72,304,37,demo.active and "DEMO   /   Nova 5" or ui.note,fg,mid,0)
    panel(38,117,244,6,3,edge)
    if ui.progress then
      panel(38,117,floor(244*ui.progress/8),6,3,accent)
      textIn(8,134,304,31,"Initial sync  /  "..ui.progress.." of 8",sub,bold,0)
    elseif ui.readGroup then
      panel(38,117,floor(244*ui.readGroup/#group),6,3,accent)
      textIn(8,134,304,31,"Settings  /  "..ui.readGroup.." of "..#group,sub,bold,0)
    else
      panel(38+floor(getTime()/2)%189,117,56,6,3,accent)
      textIn(8,134,304,31,demo.active and "Virtual aircraft" or fc.writing and "Keep power on. Do not arm." or "MSP  /  CRSF",sub,bold,0)
    end
    if not fc.writing then hint("","RTN  Cancel","") end
  end
  draw=function()
    pick()
    if ui.view=="home" and ui.more then desk.more()
    elseif ui.view=="home" then homeScreen()
    elseif ui.view=="flight" or ui.view=="status" then flight()
    elseif ui.view=="list" then desk.draw()
    elseif ui.view=="edit" then desk.detail()
    elseif ui.view=="position" then desk.position()
    elseif ui.view=="slots" then slots()
    elseif ui.view=="busy" then busy()
    elseif ui.view=="dialog" then dialogView()
    elseif ui.view=="design" then design.draw() end
  end
end

do
  local axes={"Roll","Pitch","Yaw"}
  local hues
  local function target(x,y,w,h,id,kind,value)
    ui.targets[#ui.targets+1]={x,y,w,h,id,kind,value}
  end
  local function clean(f,v)
    local s=valueText(f,v)
    if f.unit and #f.unit>0 and s~="Auto" then s=string.sub(s,1,-#f.unit-2) end
    return s
  end
  local function hot(i) return not ui.review and ui.index==i end
  local function orig(i,x,y,w,h,ink,font)
    local f=ui.fields[i]
    local s="Orig "..clean(f.startField or f,f.start)
    if f.codes and lcd.sizeText(s,font or small)>w then s="Orig "..f.codes[f.start] end
    centered(x+floor(w/2),y+floor((h-(font==tiny and 12 or 16))/2),
       fit(s,w,font or small),ink,font or small)
    target(x,y,w,h,i,"reset")
  end
  local function head(g)
    lcd.clear(rgb(bg))
    key(10,7,72,39,"< Back")
    local name=pages[ui.pageId].name
    local compact=(demo.active or fc.direct) and lcd.sizeText(name,mid)>96
    label(94,compact and 15 or 11,name,fg,compact and bold or mid)
    if demo.active then right(238,18,"DEMO",accent,small)
    elseif fc.direct then right(232,18,"MSP",second,small) end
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
        or ui.pageId>=11 and g.name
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
      centered(352,265,"Return Orig",sub,lcd.sizeText("Return Orig",small)>72 and tiny or small)
      local s=f.xy~=f.startXY and xyText(f.startXY) or clean(f.startField or f,f.start)
      if f.codes and lcd.sizeText(s,bold)>70 then s=f.codes[f.start] end
      centered(352,283,fit(s,70,bold),second,bold)
      target(314,261,76,50,ui.index,"reset")
    end
    local x=modified(f) and 397 or 314
    if x==397 then
      panel(x,261,73,50,radius,ui.review and accent or card)
      local ink=ui.review and on or fg
      centered(433,264,"Change",ink,bold)
      centered(433,283,"Review "..n,ink,small)
    else
      key(x,261,470-x,50,n>0 and "Change Review "..n or "No changes",ui.review,n==0)
    end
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
    local names=pid and (pages.api>=47 and {"P","I","D","D max","FF"} or {"P","I","D max","D min","FF"})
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
    if not f.startField and v~=f.start then box(xpos(f.start)-1,y-7,3,14,c) end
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
      local name=short and ({"Midpoint","Expo","Mode","Limit %","Hover"})[index] or f.name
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
          centered(x+floor((ww-3)/2),y+floor((h-20)/2),fit(f.choices[j],ww-5,small),active and b or c,small)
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
    local function sample(x) return throttleCurve(ui.fields,ui.raw,x) end
    centered(387,65,"Throttle",second,bold)
    graph(305,94,165,119)
    plot(305,94,165,119,sample,pages.api>=47 and 11 or 10,1,accent,true)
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
    local count,profile=pages.osdProfiles(raw)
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
        local old=field.xy~=field.startXY and xyText(field.startXY) or clean(field,field.start)
        right(228,y+18,"Orig "..old,c,small)
        target(133,y+17,100,18,i,"reset")
      end
    end
    local h=raw[2]==2 and 13 or 16
    local function coord(field)
      return pages[5].coord(field.xy)
    end
    local X,Y=coord(f)
    local system=raw[2]==2 and "NTSC" or raw[2]==1 and "PAL" or "AUTO"
    label(250,58,system.." P"..profile.."  /  Move",accent,small)
    right(466,58,"X "..X.."     Y "..Y,second,small)
    panel(246,79,224,112,9,card)
    target(246,55,224,136,ui.index,"position")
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
        if f.codes then
          local name=clean(f,v)
          local font=lcd.sizeText(name,small)<=w-9 and small or tiny
          if lcd.sizeText(name,font)<=w-9 and name~=f.codes[v] and f.rows[v] then
            centered(cx,y+2,f.codes[v],c,bold)
            centered(cx,y+(font==tiny and 23 or 21),name,c,font)
          else
            centered(cx,y+10,f.codes[v],c,bold)
          end
        else
          centered(cx,y+floor((h-(profile and 36 or 20))/2),clean(f,v),c,profile and DBLSIZE or bold)
        end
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
    elseif g.kind=="rtype" then
      local f=ui.fields[1]
      label(12,57,"Select a response model",sub,small)
      right(468,57,"Orig   "..valueText(f,f.start),second,small)
      for v=0,4 do
        local x,y=10+(v%3)*156,82+floor(v/3)*60
        key(x,y,148,52,f.choices[v],f.value==v)
        target(x,y,148,52,1,"set",v)
      end
      centered(240,216,"Changing type resets roll, pitch and yaw.",sub,bold)
    elseif g.kind=="throttle" then throttle(g)
    elseif g.kind=="tiles" then tiles(g)
    elseif g.kind=="osd" then osd(g)
    elseif g.kind=="vtx" or g.kind=="profiles" then segments(g,g.kind=="profiles")
    else sliders(g,false) end
    footer()
  end
  function desk.detail()
    local f=ui.fields[ui.index]
    top(pages[ui.pageId].name,(demo.active and "DEMO" or "DRAFT").."   /   "..fc.slot)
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
    elseif ui.pageId==5 then
      key(92,190,296,48,"Move   /   PAGE    "..xyText(f.xy))
    else
      centered(240,203,"Use + or - to select",sub,bold)
    end
    if many then
      local amt=string.format("%g",10*f.step/f.scale)
      key(10,191,69,48,"-"..amt) key(401,191,69,48,"+"..amt)
    end
    key(10,267,118,45,"Cancel")
    local origText="Return Orig  "..valueText(f.startField or f,f.start)
    if lcd.sizeText(origText,bold)<=200 then key(136,267,208,45,origText)
    else
      panel(136,267,208,45,radius,card)
      centered(240,270,"Return Orig",sub,small)
      centered(240,287,fit(valueText(f.startField or f,f.start),198,bold),fg,bold)
    end
    key(352,267,118,45,"Done",true)
  end
  function desk.value(f,x,x0,w)
    local p=math.max(0,math.min(1,(x-x0)/w))
    return math.min(f.max,f.min+round((f.max-f.min)*p/f.step)*f.step)
  end
end

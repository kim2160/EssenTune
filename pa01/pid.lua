-- Keep the 15 gains in one view, with larger values in the focus strip.
local axes={"Roll","Pitch","Yaw"}
local terms={"P","I","D max","D min","FF"}
local state,idx,edit,reviewIndex
local original,values
local function resetGains()
  original={45,80,40,30,120,47,84,46,34,125,45,80,0,0,120}
  values={}
  for i,v in ipairs(original) do values[i]=v end
  idx,group,edit,reviewIndex=1,1,nil,1
end
local function which(i)
  return axes[1+floor((i-1)/5)].." "..terms[(i-1)%5+1]
end
local function changes()
  local ids={}
  for i,v in ipairs(values) do if v~=original[i] then ids[#ids+1]=i end end
  return ids
end
local function axisColor(row)
  local light=style==2 or style==5 or style==7 or style==8
  return (light and {0xAC263D,0x056851,0x1150B7} or {0xFF899D,0x61E9BC,0x89C3FF})[row]
end
local function band(titleText,caption)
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
  icon(7,7,5,c,t)
  label(38,5,titleText,t,mid)
  right(311,9,caption,style==12 and bg or t,bold)
end
local function hint(left,centerText,rightText)
  box(8,211,304,1,edge)
  label(9,219,left,sub,small)
  centered(160,219,centerText,accent,small)
  right(311,219,rightText,sub,small)
end
local function matrix()
  band("PIDs","GAINS   /   DEMO")
  local ids=changes()
  for j,term in ipairs(terms) do centered(79+(j-1)*52,38,term,sub,bold) end
  for k,axis in ipairs(axes) do
    local y=59+(k-1)*34
    local a=axisColor(k)
    panel(6,y+5,3,20,1,a)
    label(13,y+6,axis,a,bold)
    for j=1,5 do
      local i=(k-1)*5+j
      local hot=i==idx
      local x=55+(j-1)*52
      local b=hot and accent or card
      local ink=hot and on or fg
      if style==12 or style==14 or style==3 then shell(x,y,49,30,4,b)
      else panel(x,y,49,30,math.min(9,radius),b) end
      local large=values[i]<1000
      centered(x+24,y+(large and 2 or 5),tostring(values[i]),ink,large and mid or bold)
      if values[i]~=original[i] then
        box(x+12,y+26,24,2,hot and on or accent)
      end
    end
  end
  panel(6,165,308,41,math.min(8,radius),card)
  if idx<=15 then
    label(15,176,which(idx),fg,bold)
    box(99,174,1,22,edge)
    label(110,176,"Orig "..original[idx],sub,bold)
    arrow(177,181,second)
    centered(211,172,tostring(values[idx]),accent,mid)
    if #ids>0 then
      panel(239,171,69,29,5,accent)
      centered(273,177,#ids..(#ids==1 and " edit" or " edits"),on,bold)
    end
  else
    panel(6,165,308,41,5,accent)
    centered(160,176,"Review "..#ids.." changes",on,bold)
  end
  hint("RTN  Back",idx==16 and "ENT  Review" or "ENT  Edit",#ids>0 and "PAGE  Review" or "Wheel  Move")
end
local function detail()
  band("PIDs","EDIT   /   DEMO")
  local maximum=idx%5==0 and 2000 or 250
  centered(160,50,which(idx),fg,mid)
  panel(14,84,292,57,radius,card)
  centered(160,92,tostring(edit),accent,DBLSIZE)
  centered(42,98,"-",sub,mid) centered(278,98,"+",sub,mid)
  local x=19+round(282*edit/maximum)
  box(19,157,282,4,edge)
  box(19,157,x-19,4,accent)
  box(18+round(282*original[idx]/maximum),152,3,14,second)
  dot(x,159,6,accent)
  label(15,177,"Orig "..original[idx],second,bold)
  right(305,177,"PAGE  +/- 10",sub,bold)
  hint("RTN  Cancel","Wheel  +/- 1","ENT  Done")
end
local function review()
  local ids=changes()
  band("Review","LOCAL   /   DEMO")
  label(12,43,"GAIN",sub,small)
  right(194,43,"ORIG",sub,small)
  right(291,43,"NEW",accent,small)
  local start=1+4*floor((reviewIndex-1)/4)
  for k=start,math.min(start+3,#ids) do
    local i,y=ids[k],62+(k-start)*31
    panel(9,y,302,28,5,card)
    if k==reviewIndex then box(9,y+3,3,22,accent) end
    label(19,y+4,which(i),fg,bold)
    right(190,y+4,tostring(original[i]),sub,bold)
    arrow(217,y+9,second)
    right(290,y+4,tostring(values[i]),accent,bold)
  end
  centered(160,188,"Demo only. No data sent to the FC.",sub,small)
  hint("RTN  Edit",reviewIndex.." / "..#ids,"ENT  Finish")
end

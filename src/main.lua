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

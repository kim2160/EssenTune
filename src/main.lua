local function allowed(i)
  local f=ui.fields[i]
  if not f then return review() end
  if f.locked then
    return dialog("Read only",{f.name.."    "..valueText(f),"This value cannot be edited here."},nil,nil,listing)
  end
  if pages[ui.pageId].single and changed(ui.fields)>0 and not modified(f) then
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
-- A type switch changes the units and limits of all three axes together.
local function rateChange(t)
  local f=ui.fields[1]
  if t==f.value then return listing() end
  local restore=t==f.start
  dialog("Change rate type?",{
    valueText(f).."   >   "..valueText(f,t),
    restore and "Restore the original three axes?" or "Reset all axes to TX Lua defaults?",
    "Replaces edits to roll, pitch and yaw.",
    "Throttle stays. Review before saving."
  },function()
    local fields,why=pages[2].switch(ui.raw,ui.fields,t)
    if not fields then return alert("Check rates",{why},listing) end
    ui.fields=fields
    listing()
  end,"Change",listing)
end
local function resetField(i,detail)
  local f=ui.fields[i]
  if f.startField then return rateChange(ui.fields[1].start) end
  if detail then ui.edit=f.start
  elseif ui.pageId==2 and i==1 then return rateChange(f.start)
  else f.value,f.xy=f.start,f.startXY end
  dirty=true
end
local function moveOSD(detail)
  if not allowed(ui.index) then return end
  local f=ui.fields[ui.index]
  local lo,hi,bottom,rows=pages[5].bounds(ui.raw,ui.index)
  local x,y=pages[5].coord(f.xy)
  ui.pos={lo=lo,hi=hi,bottom=bottom,rows=rows,x=x,y=y,axis=1,detail=detail}
  view("position")
end
local function inline(i,kind,n,t)
  if not allowed(i) then return end
  local f=ui.fields[i]
  ui.index,ui.review,dirty=i,false,true
  if kind=="adjust" then
    ui.edit=f.value stepValue(n)
    if ui.pageId==2 and i==1 then return rateChange(ui.edit) end
    f.value=ui.edit ui.edit=nil
  elseif kind=="set" then
    if ui.pageId==2 and i==1 then return rateChange(n) end
    f.value=n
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
    elseif s.restore and (page~=0 or pressed(10,297,460,23)) then
      fc.browse(page~=0 and page or (x<240 and -1 or 1))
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
    if not fc.writing and (back or ui.preview and (pressed(10,7,72,39) or pressed(350,260,120,50))
        or not ui.preview and pressed(145,257,190,48)) then
      if ui.opening then
        bus.reset(true)
        fc.next,fc.pending,fc.delay,fc.optional=nil,nil,nil,nil
        home()
      else fc.reset(true) end
    end
  elseif ui.view=="design" then
    design.input(back,enter,scroll,page,pressed,x,y,event==EVT_VIRTUAL_ENTER_LONG,swipe)
  elseif ui.view=="home" then
    if ui.more then
      if back or page~=0 or pressed(5,4,91,48) or pressed(0,277,225,43) then
        ui.more,dirty=nil,true
      elseif scroll~=0 then ui.more,dirty=11+(ui.more-11+scroll)%(#menu-10),true
      elseif enter then fc.open(ui.more)
      elseif tap then
        for i=11,#menu do
          local r=ui.moreHits[i]
          if pressed(r[1],r[2],r[3],r[4]) then fc.open(i) break end
        end
      end
      return 0
    end
    if back or tap and contains(12,x,y) then
      if demo.active then return fc.leaveDemo() end
      return 1
    end
    if event==EVT_VIRTUAL_ENTER_LONG or tap and contains(11,x,y) then
      design.start()
    elseif page~=0 or pressed(316,260,164,60) then ui.more,dirty=11,true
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
      if not ui.review then resetField(ui.index) end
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
            resetField(i)
          elseif kind=="position" then moveOSD(false)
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
  elseif ui.view=="position" then
    local p,f=ui.pos,ui.fields[ui.index]
    if back or pressed(10,267,118,45) then
      ui.pos=nil
      if p.detail then view("edit") else listing() end
    elseif enter or pressed(352,267,118,45) then
      local xy=p.x%32+32*p.y+1024*floor(p.x/32)
      if xy~=f.startXY and (p.x<p.lo or p.x>p.hi or p.y>p.bottom) then
        return alert("Outside grid",{"Choose a position in the active area."},
          function() ui.dialog=nil view("position") end)
      end
      f.xy=xy
      if p.detail then f.value=ui.edit end
      listing()
    elseif event==EVT_VIRTUAL_ENTER_LONG or pressed(136,267,208,45) then
      p.x,p.y=pages[5].coord(f.startXY)
    elseif pressed(350,60,120,48) then p.axis=1
    elseif pressed(350,114,120,48) then p.axis=2
    elseif pressed(10,60,330,11*p.rows) or (swipe and swipe.startX and swipe.startY and
        swipe.startX>=10 and swipe.startX<340 and swipe.startY>=60 and swipe.startY<60+11*p.rows
        and swipe.x and swipe.y) then
      p.x=math.max(p.lo,math.min(p.hi,floor((touch.x-10)/11)))
      p.y=math.max(0,math.min(p.bottom,floor((touch.y-60)/11)))
    elseif page~=0 then p.axis=3-p.axis
    else
      local delta=scroll~=0 and scroll or pressed(350,168,55,52) and -1 or pressed(413,168,57,52) and 1 or 0
      if delta~=0 then
        if p.axis==1 then p.x=math.max(p.lo,math.min(p.hi,p.x+delta))
        else p.y=math.max(0,math.min(p.bottom,p.y+delta)) end
      end
    end
    dirty=true
  elseif ui.view=="edit" then
    local f=ui.fields[ui.index]
    local many=not f.choices and (f.max-f.min)>10*f.step
    if back or pressed(10,9,77,39) or pressed(10,267,118,45) then listing()
    elseif enter or pressed(352,267,118,45) then
      if ui.pageId==2 and ui.index==1 then rateChange(ui.edit)
      else f.value=ui.edit listing() end
    elseif ui.pageId==5 and (page~=0 or pressed(92,190,296,48)) then moveOSD(true)
    elseif pressed(136,267,208,45) or event==EVT_VIRTUAL_ENTER_LONG then
      resetField(ui.index,true)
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
  fc.stopDemo()
  letter=type(LOGO)=="string" and string.upper(LOGO) or ""
  if #letter~=4 or not string.match(letter,"^[A-Z]+$") then letter="ACRO" end
  style=render[THEME] and THEME or 1
  local saved,logoText=design.read()
  if saved then style,letter=saved,logoText end
  focus,dirty,controls=1,true,{}
  ui.craftName=unnamed
  ui.lastDraw,ui.state=-100,nil
  ui.held,ui.tapGuard=nil,nil
  fc.blocked,fc.lock,fc.uncertain=nil,nil,nil
  fc.cold,fc.guard,fc.inFlight=true,nil,nil
  fc.attempted,fc.linkSince=nil,nil
  tele.seenFM=nil
  fc.reset()
  tele.discover()
end
local function run(event,touch)
  local now=getTime()
  local old=ui.view
  sensors.update(now)
  if demo.active then
    -- A newly connected aircraft or a live flight takes priority. Never
    -- deliver a demo gesture to the real tool, even if both show Home.
    local state=sensors.state
    if state=="ARMED" or state=="FAILSAFE" or state=="UNKNOWN"
        or (state~="NO LINK")~=demo.linked or (sensors.seenFM and state=="NO FM") then
      fc.stopDemo()
      event,touch=0,nil
      if state=="ARMED" or state=="FAILSAFE" or state=="UNKNOWN" then fc.tick(now)
      else dialog("Demo ended",{"Radio link changed.","Virtual aircraft cleared.","No demo changes were sent."}) end
    else
      -- Bound local work on smaller radios, without simulating RF timing.
      for i=1,4 do
        fc.tick(now)
        if not fc.pending and not fc.delay then break end
      end
    end
  else fc.tick(now) end
  -- Color EdgeTX sends ENTER on release even after ENTER_LONG. The Lua
  -- killEvents API excludes ENTER. Consume only that release, even if a
  -- view transition occurred while the encoder was held down.
  if event==EVT_ENTER_FIRST then ui.held=nil
  elseif event==EVT_VIRTUAL_ENTER_LONG then ui.held=true
  elseif event==EVT_VIRTUAL_ENTER and ui.held then
    event,ui.held=0,nil
  end
  -- Never send the tap that opened a page to its first control.
  if ui.view==old and event~=0 then
    local t=virtualTouch(touch)
    local tap=event==EVT_TOUCH_TAP and t
    local g=ui.tapGuard
    -- Review overlaps Save, and Save overlaps the preflight Cancel key.
    -- Filter only rapid taps in the same spot across these transitions.
    if not (tap and g and g.view==old and now>=g.at and now-g.at<25
        and math.abs(t.x-g.x)<=18 and math.abs(t.y-g.y)<=18) then
      if dispatch(event,t)==1 then return 1 end
      if tap then
        ui.tapGuard=nil
        if old=="list" and ui.view=="dialog" and ui.dialog.go
            or old=="dialog" and ui.view=="busy" then
          ui.tapGuard={view=ui.view,at=now,x=t.x,y=t.y}
        end
      end
    end
    if old=="home" and ui.view=="busy" then fc.startRead() end
  end
  local since=now-ui.lastDraw
  local needs=(ui.view=="flight" or ui.view=="status") and (since>=20 or ui.state~=tele.state)
    or ui.view=="busy" and not ui.preview and not ui.progress and not ui.readGroup and since>=10
    or ui.view=="home" and (ui.state~=tele.state or since>=50 and (ui.v~=tele.v or ui.lq~=tele.lq))
  if dirty or needs or since<0 then
    if ui.view=="design" then design.draw() else draw() end
    ui.lastDraw,ui.state,ui.v,ui.lq=now,tele.state,tele.v,tele.lq
    dirty=false
  end
  return 0
end

return {init=init,run=run}

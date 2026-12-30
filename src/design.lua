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
    if demo.active then
      style,letter,palettes=a.style,a.letter,{}
      return home()
    end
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
    ui.appearance={style=style,letter=letter,index=1,browse=true}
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
  function design.input(back,enter,scroll,page,pressed,x,y,reset,swipe)
    local a=ui.appearance
    if pressed(10,9,77,39) or pressed(10,267,152,44) then return home() end
    if back then
      if a.edit then a.style,a.letter,a.edit=a.oldStyle,a.oldLetter,nil dirty=true
      else home() end
    elseif pressed(315,7,155,42) or enter and a.index==7 then
      if demo.active then return fc.leaveDemo() end
      return fc.launchDemo(a)
    elseif pressed(318,267,152,44) or enter and a.index==6 then save(a)
    elseif reset or pressed(170,267,140,44) then
      a.style,a.letter,a.index,a.edit,a.browse=THEME,LOGO,1,nil,nil dirty=true
    elseif scroll~=0 then
      if a.browse or a.edit then modify(a,a.index,scroll)
      else a.index=(a.index-1+scroll)%7+1 dirty=true end
    elseif enter and a.browse then
      a.browse=nil dirty=true
    elseif enter then
      a.oldStyle,a.oldLetter,a.edit=a.style,a.letter,not a.edit dirty=true
    elseif pressed(10,120,460,46) or (swipe and swipe.startX and swipe.startY and swipe.x
        and swipe.startY>=120 and swipe.startY<166 and swipe.startX>=10 and swipe.startX<470) then
      local n=math.max(1,math.min(14,1+floor(((swipe and swipe.x or x)-10)/33)))
      if a.style~=n or a.index~=1 or a.edit or a.browse then
        a.index,a.edit,a.browse,a.style=1,nil,nil,n dirty=true
      end
    elseif page~=0 then modify(a,1,page)
    elseif pressed(10,185,460,59) then
      local i=floor((x-10)/116)
      local dx=(x-10)%116
      a.index,a.edit,a.browse=i+2,nil,nil
      if dx<40 or dx>69 and dx<109 then modify(a,a.index,dx<40 and -1 or 1) end
      dirty=true
    end
  end
end

do
  local names=design.names
  function design.draw()
    local a=ui.appearance
    local savedStyle,savedLetter=style,letter
    style,letter=a.style,a.letter
    pick()
    lcd.clear(rgb(bg))
    label(10,4,"Appearance",fg,mid)
    panel(192,4,119,25,6,a.index==7 and accent or card)
    centered(251,8,demo.active and "Exit Demo" or "Start Demo",a.index==7 and on or fg,bold)
    panel(9,34,302,57,7,card)
    brand(17,43,card,accent,second)
    local hot=a.index==1
    label(70,41,string.format("THEME    %02d / 14",style),sub,small)
    label(69,57,names[style],hot and accent or fg,mid)
    if hot then
      box(9,41,3,43,accent)
      local browse=a.browse or a.edit
      right(300,42,browse and "Wheel  Preview" or "ENT  Browse",accent,small)
      right(300,63,browse and "ENT  Done" or "Wheel  Move",sub,small)
    end
    for i,c in ipairs(colors) do
      local x=7+(i-1)*22
      if style==i then panel(x,95,20,24,3,fg) end
      panel(x+2,97,16,20,2,c[1])
      box(x+4,100,12,14,c[4])
      if style==i then line(x+6,107,x+9,110,c[6]) line(x+9,110,x+14,104,c[6]) end
    end
    label(10,122,"LOGO",sub,small)
    right(309,122,a.edit and a.index>1 and "Turn to change   /   ENT to finish" or "Hold ENT   Default",second,small)
    for i=1,4 do
      local x,selected=9+(i-1)*77,a.index==i+1
      panel(x,142,71,45,6,selected and accent or card)
      centered(x+35,147,string.sub(letter,i,i),selected and on or fg,DBLSIZE)
      if selected and a.edit then box(x+20,181,31,2,on) end
    end
    label(10,205,a.edit and "RTN   Undo" or "RTN   Cancel",sub,bold)
    panel(163,196,148,35,7,a.index==6 and accent or card)
    centered(237,204,demo.active and "Apply in Demo" or "Save",a.index==6 and on or fg,bold)
    style,letter=savedStyle,savedLetter
  end
end

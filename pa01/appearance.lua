do
  local names=design.names
  function design.draw()
    local a=ui.appearance
    local savedStyle,savedLetter=style,letter
    style,letter=a.style,a.letter
    pick()
    lcd.clear(rgb(bg))
    label(10,4,"Appearance",fg,mid)
    right(309,10,"SD CARD",second,small)
    panel(9,34,302,57,7,card)
    brand(17,43,card,accent,second)
    local hot=a.index==1
    label(70,41,string.format("THEME    %02d / 14",style),sub,small)
    label(69,57,names[style],hot and accent or fg,mid)
    if hot then
      box(9,41,3,43,accent)
      right(300,54,a.edit and "<  >" or "ENT",accent,bold)
    end
    for i,c in ipairs(colors) do
      local x=7+(i-1)*22
      if style==i then panel(x,96,20,19,3,fg) end
      panel(x+2,98,16,15,2,c[1])
      box(x+5,102,10,7,c[4])
    end
    label(10,122,"LOGO",sub,small)
    right(309,122,a.edit and "Turn to change   /   ENT to finish" or "Hold ENT   Default",second,small)
    for i=1,4 do
      local x,selected=9+(i-1)*77,a.index==i+1
      panel(x,142,71,45,6,selected and accent or card)
      centered(x+35,147,string.sub(letter,i,i),selected and on or fg,DBLSIZE)
      if selected and a.edit then box(x+20,181,31,2,on) end
    end
    label(10,205,a.edit and "RTN   Undo" or "RTN   Cancel",sub,bold)
    panel(163,196,148,35,7,a.index==6 and accent or card)
    centered(237,204,"Save",a.index==6 and on or fg,bold)
    style,letter=savedStyle,savedLetter
  end
end

do
  local names=design.names
  function design.draw()
    local a=ui.appearance
    local s,l=style,letter
    style,letter=a.style,a.letter
    pick()
    top("Appearance","SD CARD")
    logo(14,65,bg,accent,second)
    label(92,69,"THEME   "..a.style.." / 14",a.index==1 and accent or sub,small)
    label(91,88,names[a.style],fg,mid)
    key(311,68,70,52,"<",a.index==1)
    key(397,68,73,52,">",a.index==1)
    for i,c in ipairs(colors) do
      local x=10+(i-1)*33
      if a.style==i then panel(x,132,30,27,6,fg) end
      panel(x+2,134,26,23,5,c[1])
      panel(x+6,139,18,13,4,c[4])
    end
    label(13,164,"LOGO",sub,small)
    right(467,164,a.edit and "Turn to change   /   ENT to finish" or "A - Z",second,small)
    for i=0,3 do
      local x=10+i*116
      local hot=a.index==i+2
      panel(x,187,110,56,radius,hot and accent or card)
      local ink=hot and on or fg
      centered(x+18,204,"-",ink,bold)
      centered(x+55,199,string.sub(letter,i+1,i+1),ink,mid)
      centered(x+92,204,"+",ink,bold)
    end
    key(10,267,152,44,"Cancel")
    key(170,267,140,44,"Default")
    key(318,267,152,44,"Save",a.index==6)
    style,letter=s,l
  end
end

do
  local names=design.names
  function design.draw()
    local a=ui.appearance
    local s,l=style,letter
    style,letter=a.style,a.letter
    pick()
    top("Appearance","")
    key(315,8,155,41,demo.active and "Exit Demo" or "Start Demo",a.index==7)
    logo(14,62,bg,accent,second)
    label(90,65,string.format("THEME    %02d / 14",style),a.index==1 and accent or sub,small)
    label(89,84,names[style],fg,mid)
    local browsing=a.browse or a.edit and a.index==1
    right(466,69,"Tap or slide to preview",sub,small)
    right(466,91,browsing and "Wheel   /   ENT to finish" or a.index==1 and "ENT to browse" or "",accent,small)
    for i,c in ipairs(colors) do
      local x=10+(i-1)*33
      if style==i then panel(x,123,30,39,6,fg) end
      panel(x+2,125,26,35,5,c[1])
      panel(x+5,129,20,27,4,c[4])
      if style==i then
        for n=0,1 do
          line(x+9,142+n,x+13,146+n,c[6])
          line(x+13,146+n,x+21,137+n,c[6])
        end
      end
    end
    label(13,164,"LOGO",sub,small)
    right(467,164,a.edit and a.index>1 and "Turn to change   /   ENT to finish" or "A - Z",second,small)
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
    key(318,267,152,44,demo.active and "Apply in Demo" or "Save",a.index==6)
    style,letter=s,l
  end
end

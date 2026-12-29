local desk={}
-- One focus model feeds the rotary encoder, touch targets and the detail editor.
do
  local function group(name,kind,ids)
    if #ids>0 then ui.groups[#ui.groups+1]={name=name,kind=kind,ids=ids} end
  end
  function desk.setup()
    ui.groups,ui.group,ui.review={},1,false
    local id=ui.pageId
    if id==1 then
      group("Gains","pid",{1,2,3,13,10,4,5,6,14,11,7,8,9,15,12})
      group("Control","sliders",{16,17,18,19,20})
      group("TPA","sliders",{21,22,23})
    elseif id==2 then
      group("Response","rates",{2,3,4,5,6,7,8,9,10})
      group("Throttle","throttle",{11,12,13,14})
    elseif id==3 then
      group("Gains","sliders",{1,2,5,6,4})
      group("Balance","sliders",{3,7,8,9})
      group("Filters","sliders",{10,11,12,13})
    elseif id==4 then
      local function subset(name,kind,pos)
        local ids={}
        for _,p in ipairs(pos) do
          for i,f in ipairs(ui.fields) do if f.pos==p then ids[#ids+1]=i end end
        end
        group(name,kind,ids)
      end
      subset("Gyro LPF","sliders",{21,25,23,26})
      subset("D-term LPF","sliders",{2,18,27,29,4})
      subset("Dynamic","sliders",{30,32,34,36})
      subset("Notches","tiles",{6,8,14,16,10,12})
      subset("Dyn notch","sliders",{49,40,42,46})
      subset("RPM filter","sliders",{44,45})
    elseif id==5 then
      for i=1,#ui.fields,5 do
        local ids={}
        for j=i,math.min(i+4,#ui.fields) do ids[#ids+1]=j end
        group("Visibility","osd",ids)
      end
    elseif id==6 then group("Video","vtx",{1,2,3,4})
    elseif id==7 then group("Profiles","profiles",{1,2}) end
    ui.index=ui.groups[1].ids[1]
  end
  function desk.page(dir)
    local n=#ui.groups
    ui.group=(ui.group-1+dir)%n+1
    ui.index=ui.groups[ui.group].ids[1]
    ui.review,dirty=false,true
  end
  function desk.move(dir)
    local g=ui.groups[ui.group]
    local index=1
    for k,id in ipairs(g.ids) do if id==ui.index then index=k end end
    local n=#ui.groups
    if ui.review then
      desk.page(0)
      ui.group=dir>0 and 1 or n
      local ids=ui.groups[ui.group].ids
      ui.index=dir>0 and ids[1] or ids[#ids]
    elseif g.ids[index+dir] then ui.index=g.ids[index+dir]
    elseif changed(ui.fields)>0 and ((ui.group==1 and dir<0) or (ui.group==n and dir>0)) then
      ui.review=true
    else
      desk.page(dir)
      local ids=ui.groups[ui.group].ids
      if dir<0 then ui.index=ids[#ids] end
    end
    dirty=true
  end
end

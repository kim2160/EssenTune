-- Run on a fresh, disarmed fixture. Each touch-only change is undone by
-- keys alone, including reopening from home and rereading the FC value.
do
  local function exercise(id,group,secondY,name,pos,delta)
    local page=tool.pages[id]
    local target=slotForPage[id]
    local raw=db[page.read]
    local before={}
    for n,v in ipairs(raw) do before[n]=v end
    local first
    for _,touch in ipairs({true,false}) do
      local n=#writes
      local label=name..(touch and " touch" or " keys")
      local function input(key,x,y)
        if touch then tap(x,y) else step(key) end
      end
      view("home")
      if touch then tile(target)
      else
        local _,_,focus=tool.controls()
        for k=1,(target-focus)%10 do step(nextKey) end
        step(enter)
      end
      settle("list")
      for k=2,group do input(pg,448,26) end
      if secondY then input(nextKey,48,secondY) end
      local f=ui.fields[ui.index]
      assert(ui.group==group and f.name==name,label.." field "..f.name)
      if touch then first=f.start else assert(f.start==first+f.step,label.." reload") end
      local expected=touch and first+f.step or first
      local function adjust() input(prev,435,140) end

      -- Verify both Orig controls and a cancelled review before committing.
      input(enter,151,283) view("edit")
      adjust() assert(ui.edit==expected,label)
      input(EVT_VIRTUAL_ENTER_LONG,229,286)
      assert(ui.edit==f.start,label.." detail Orig")
      adjust() input(enter,409,289) view("list")
      assert(f.value==expected,label.." draft")
      input(EVT_VIRTUAL_ENTER_LONG,350,285)
      assert(f.value==f.start,label.." list Orig")
      input(enter,151,283) adjust() input(enter,409,289)
      if not touch then
        for k=1,#ui.fields+1 do
          if ui.review then break end
          step(prev)
        end
        assert(ui.review,label.." review focus")
      end
      input(enter,434,285) view("dialog")
      local d=ui.dialog
      local change=d.lines[#d.lines]
      assert(d.go and d.option==1 and change[1]==name and change[2]~=change[3],label.." review")
      input(back,115,288) view("list")
      assert(#writes==n and f.value==expected,label.." cancel")
      input(enter,434,285) view("dialog")
      if touch then tap(385,287) else option() end
      settle("dialog")
      assert(ui.dialog.title=="Saved and checked",label.." "..ui.dialog.title.." "..ui.dialog.lines[1])
      assert(#writes==n+2 and writes[n+1]==page.write and writes[n+2]==250,label.." MSP")
      local actual=db[page.read]
      assert(#actual==#before,label.." reply length")
      for k,v in ipairs(before) do
        local want=v+((touch and k==pos) and (delta or 1) or 0)
        assert(actual[k]==want,label.." byte "..k.." expected "..want..", got "..actual[k])
      end
      input(enter,240,288) view("home")
    end
  end

  -- Page, tab, optional second-row tap, field name, wire offset, byte delta.
  exercise(1,1,nil,"Roll P",1)
  exercise(8,2,nil,"D min gain",43)
  exercise(8,3,139,"TPA rate",59)
  exercise(2,1,nil,"Roll center",1)
  exercise(2,2,nil,"Throttle mid",7)
  exercise(3,1,112,"Master",2,5)
  exercise(3,2,nil,"Pitch / Roll D",3,5)
  exercise(3,3,121,"Gyro multiplier",37,5)
  exercise(4,1,121,"Gyro LPF 1 type",25)
  exercise(4,2,nil,"D-term LPF 1",2)
  exercise(4,3,nil,"Gyro dynamic min",30)
  exercise(4,4,nil,"Gyro notch 1",6)
  exercise(4,5,nil,"Dyn notch count",49)
  exercise(4,6,139,"RPM minimum",45)
  -- OSD increments bits 11..13 only. Position and element flags must survive.
  exercise(5,1,nil,"Battery",14,8)
  exercise(5,2,nil,"Craft name",28,8)
  exercise(5,3,nil,"Current",34,8)
  exercise(5,4,nil,"GPS satellites",40,8)
  exercise(6,1,121,"Channel",3)
  exercise(7,1,nil,"PID profile",11)
  exercise(7,1,193,"Rate profile",15)
  print("PASS 21 cases x touch save and button-only reversal, all bytes checked")
end

-- Walk every editable control in the fixture with the encoder AND touch.
-- Select each field from its actual hit rectangle, exercise the detail editor,
-- then reset the draft and confirm the FC was never contacted for a write.
do
  local n,seen=#writes,0
  for id=1,7 do
    nav(id)
    local covered={}
    for gi,g in ipairs(ui.groups) do
      for _,i in ipairs(g.ids) do
        local f=ui.fields[i]
        assert(ui.group==gi and ui.index==i and not ui.review,"Wheel skipped "..f.name)
        assert(not covered[i])
        covered[i]=true
        if id==2 and i==1 then
          seen=seen+1
          step(enter) step(nextKey) step(enter) view("dialog")
          step(back) view("list") assert(f.value==f.start)
          tap(70,100) view("dialog") tap(390,286) view("list")
          assert(ui.fields[1].value==0)
          tap(350,284) view("dialog") tap(390,286) view("list")
          assert(ui.fields[1].value==f.start)
        elseif not f.locked and f.min<f.max then
          seen=seen+1
          local dir=f.start+f.step<=f.max and 1 or -1
          local goal=f.start+dir*f.step
          step(enter) view("edit")
          step(dir==1 and nextKey or prev) step(enter) view("list")
          assert(f.value==goal,"Encoder failed on "..f.name)
          step(EVT_VIRTUAL_ENTER_LONG)
          assert(f.value==f.start,"Long ENT failed on "..f.name)
          local target
          for _,tgt in ipairs(ui.targets) do
            assert(tgt[1]>=0 and tgt[2]>=0 and tgt[1]+tgt[3]<=480 and tgt[2]+tgt[4]<=320)
            if tgt[5]==i and not tgt[6] then target=tgt end
          end
          assert(target,"Missing hit rectangle: "..f.name)
          tap(target[1]+12,target[2]+14)
          view("edit") assert(ui.index==i)
          tap(dir==1 and 435 or 45,138) tap(408,287) view("list")
          assert(f.value==goal,"Touch failed on "..f.name)
          tap(345,283)
          assert(f.value==f.start,"Touch Orig failed on "..f.name)
        end
        step(nextKey)
      end
    end
    for i,f in ipairs(ui.fields) do assert(f.locked or covered[i],"Missing "..f.name) end
    assert(ui.index==ui.groups[1].ids[1] and #writes==n)
    step(back) view("home")
  end
  print("PASS "..seen.." editable fields x key and touch draft, reset and bounds")
end

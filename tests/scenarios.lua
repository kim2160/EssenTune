do
local bus=tool.bus
-- include transport
end

-- include peer
local ui,t=tool.ui,tool.tele
local enter,back,nextKey,prev,pg,up=EVT_VIRTUAL_ENTER,EVT_VIRTUAL_EXIT,EVT_VIRTUAL_NEXT,EVT_VIRTUAL_PREV,EVT_VIRTUAL_NEXT_PAGE,EVT_VIRTUAL_PREV_PAGE
assert(enter and back and nextKey and prev and pg and up and EVT_TOUCH_TAP)
local function step(e,touch)
  now=now+5
  assert(tool.run(e or 0,touch)==0,"Unexpected exit")
  if e==EVT_VIRTUAL_ENTER_LONG then step() step(enter) end
end
local function tap(x,y) step(EVT_TOUCH_TAP,{x=x,y=y,tapCount=1}) end
local function view(v)
  assert(ui.view==v,"Expected "..v..", got "..tostring(ui.view).." "..(ui.dialog and ui.dialog.title.." "..ui.dialog.lines[1] or ""))
end
local function settle(v)
  -- A multi-page restore checks the aircraft before each SET, then verifies
  -- all changes after one EEPROM write. Stop as soon as the result appears.
  for i=1,300 do
    if ui.view~="busy" then break end
    step()
  end
  view(v)
end
local function save(name) capture("acro-"..name) end
local function errorFrame(name)
  view("dialog")
  local d=ui.dialog
  assert(d.alert and not d.go and #d.lines<=4 and lcd.sizeText(d.title,MIDSIZE)<=395)
  for i,s in ipairs(d.lines) do
    assert(lcd.sizeText(s,i==1 and BOLD or SMLSIZE)<=424,"Clipped alert: "..s)
  end
  save("err-"..name)
end
local function switch(fm)
  nativeFM(fm) step()
end
local function land()
  local before=requests
  switch("AIR*")
  for i=2,preloadSteps do step() end
  view("home")
  assert(requests==before+preloadReads,"Incomplete disarmed preload")
end
local function center(i)
  local c=tool.controls()
  local b=assert(c[i],"Missing control "..i)
  return b[1]+math.floor(b[3]/2),b[2]+math.floor(b[4]/2)
end
local function tile(i)
  tap(center(i))
end
local function option()
  view("dialog")
  step(nextKey) step(enter)
end
local function openSlots(i)
  tile(i) settle("slots")
  assert(ui.slots.restore==(i==10))
end
local function row(i)
  tap(235,82+(i-1)*48)
  settle("dialog")
end
local function confirm()
  option()
  while ui.view=="dialog" and ui.dialog.go do step(enter) end
  settle("dialog")
end
local function stored(i)
  return tool.backup.load("010203040506070881C9330A","4.5.1","P1R1",i)
end
local function snapshotMatches(i)
  local records=assert(stored(i))
  for _,cmd in ipairs({112,111,92,94,140,84,135,136,32,56,75,44,88}) do
    local size=cmd==44 and 32 or #db[cmd]
    assert(records[cmd] and #records[cmd]==size,"Snapshot length MSP "..cmd)
    for k=1,size do
      assert(records[cmd][k]==db[cmd][k],"Snapshot mismatch MSP "..cmd.." byte "..k)
    end
  end
  local band,power=db[88][2],db[88][4]
  assert(table.concat(records[137],",")==table.concat(bands[band],","))
  assert(table.concat(records[138],",")==table.concat({power,power*10,0,3,80,48,48+power},","))
end
-- Keep MSP page numbers independent of the position of a home tile.
local slotForPage={7,3,4,8,6,5,2,7}
local pageForSlot={0,7,2,3,6,5,1,4}
local function nav(i)
  view("home")
  tile(slotForPage[i])
  settle("list")
  if i==8 then
    step(pg)
    assert(ui.group==2 and ui.index==16 and ui.fields[16].name=="D min gain")
  end
end
local function change(i,dir)
  nav(i)
  if i==2 or i==3 or i==6 then step(nextKey) end
  step(enter) view("edit")
  step(dir or nextKey) step(enter) view("list")
  tap(430,291) view("dialog")
end
nativeFM("AIR")
tool.init()
step()
view("flight") save("flight")
assert(t.state=="ARMED" and t.v>3.7 and t.lq==98 and t.alt==18.5)
for _,name in ipairs({"!FS!","!FS!*","!FS!?","!FS!!","WAIT","?","UNKNOWN*","AIR!!","AIR!?"}) do
  switch(name)
  for i=1,15 do step(enter) tap(55,104) step(pg) end
  view("flight") assert(requests==0 and not t.safe)
end
switch("") view("flight") save("lost")
assert(not t.v and not t.mah and t.state=="NO LINK")
land()
assert(ui.craftName=="CRAFT_NAME" and model.getInfo().name~=ui.craftName)
save("home")
assert(#writes==0)
-- Every touch control, wheel focus and page wrap for every theme.
if not testTheme or testTheme==11 then
local hitfile=assert(io.open("/hits.csv","w"))
for j=1,14 do
  local c,style,f=tool.controls()
  assert(style==(j-2+(testTheme or 1))%14+1 and f==1)
  save("theme"..style)
  for i=0,12 do
    assert(io.write(hitfile,style..","..i..","..table.concat(c[i],",").."\n"))
  end
  local idleRequests=requests
  tile(11) view("design") save("t"..style.."-design") step(back) view("home")
  local ex,ey=center(12)
  assert(tool.run(EVT_TOUCH_TAP,{x=ex,y=ey,tapCount=1})==1,"Exit touch "..style)
  assert(tool.run(back)==1,"Exit key "..style)
  assert(requests==idleRequests)
  for i=1,10 do
    local _,_,focus=tool.controls()
    assert(i==focus,"wheel focus")
    tile(i)
    if i==1 then
      view("status")
      save("t"..style.."-m1")
      if j==1 then save("menu1") end
      for k=1,8 do step() end
      assert(t.state=="DISARMED" and t.lq==98 and not tool.bus.busy())
      tap(425,295)
    elseif i<9 then
      settle("list")
      local _,_,which=tool.controls()
      assert(which==i,"tap "..style.."/"..i)
      local page=tool.pages[pageForSlot[i]]
      local fields=assert(page.decode(db[page.read]))
      assert(ui.fields[1].name==fields[1].name,"Wrong page "..style.."/"..i)
      save("t"..style.."-m"..i)
      if j==1 then save("menu"..i) end
      if i==3 then
        assert(#ui.groups==3 and ui.fields[1].value==3)
        tap(268,27)
        assert(ui.group==3 and ui.groups[3].name=="Rate type")
        save("t"..style.."-rate-type")
        for n=0,4 do
          if n~=ui.fields[1].value then
            tap(84+n%3*156,108+math.floor(n/3)*60)
            view("dialog")
            assert(ui.dialog.title=="Change rate type?" and ui.dialog.go)
            save("t"..style.."-rate-"..n)
            step(back) view("list")
            assert(ui.group==3 and ui.fields[1].value==3)
          end
        end
        tap(449,27) assert(ui.group==1)
      elseif i==6 then
        tap(358,135) view("position")
        save("t"..style.."-osd-position")
        tap(65,287) view("list")
      elseif i==7 then
        assert(#ui.groups==3 and #ui.fields==23)
        tap(449,27)
        assert(ui.group==2 and ui.index==16)
        save("t"..style.."-pid2")
        tap(449,27)
        assert(ui.group==3 and ui.index==21 and ui.fields[21].name=="TPA mode")
        save("t"..style.."-pid3")
        tap(449,27) assert(ui.group==1 and ui.index==1)
      end
      if j==1 then
        local total=#ui.groups
        for k=1,total do
          assert(ui.group==k)
          save("g"..i.."-"..k)
          step(pg)
        end
        assert(ui.group==1)
      end
      tap(46,27)
    else
      settle("slots")
      save("t"..style.."-m"..i)
      for k=1,5 do assert(ui.slots.state[k]=="empty") end
      if i==9 then
        tap(235,82) tap(235,130) view("slots")
        for k=1,3 do
          row(2+k)
          assert(ui.dialog.title=="Save to Custom "..k.."?")
          save("t"..style.."-custom"..k)
          step(back) view("slots")
        end
      else
        row(1) assert(ui.dialog.title=="Original is empty")
        step(enter) view("slots")
      end
      tap(46,27)
    end
    view("home")
    step(enter)
    settle(i==1 and "status" or i<9 and "list" or "slots")
    if i>=9 then
      step(prev) assert(ui.slots.index==5)
      step(nextKey) assert(ui.slots.index==(i==9 and 3 or 1))
      step(enter) view("dialog") step(back) view("slots")
    end
    step(back)
    view("home")
    if i==1 then assert(requests==idleRequests,"Status sent MSP requests") end
    step(nextKey)
  end
  local _,_,wrap=tool.controls()
  assert(wrap==1)
  -- The second home uses the same five tile bounds on every wide theme.
  -- Follow the actual tap and PAGE routes for every screenshot.
  local beforeMore=requests
  tap(454,290) view("home")
  assert(ui.more==11 and requests==beforeMore)
  save("t"..style.."-more")
  for id=11,15 do
    local r=assert(ui.moreHits[id])
    assert(r[1]==10+(id-11)%2*236 and r[2]==58+math.floor((id-11)/2)*73)
    assert(r[3]==(id==15 and 460 or 224) and r[4]==65)
    tap(r[1]+math.floor(r[3]/2),r[2]+32) settle("list")
    local count=({4,2,1,2,2})[id-10]
    assert(ui.pageId==id and #ui.groups==count)
    if id>=14 then
      local g1,g2=ui.groups[1],ui.groups[2]
      assert(g1.name==(id==14 and "Stage 2" or "Sticks") and g2.name==(id==14 and "Landing" or "Smoothing"))
      assert(table.concat(g1.ids,",")=="1,2,3,4" and table.concat(g2.ids,",")==(id==14 and "5,6" or "5,6,7,8"))
    end
    for k=1,count do
      assert(ui.group==k)
      save("t"..style.."-m"..id.."-"..k)
      if count>1 then
        if k%2==1 then tap(449,27) else step(pg) end
      end
    end
    assert(ui.group==1)
    tap(46,27) view("home")
    assert(ui.more==id)
  end
  tap(50,27) view("home") assert(not ui.more)
  step(pg) assert(ui.more==11)
  step(back) view("home") assert(not ui.more and #writes==0)
  step(EVT_VIRTUAL_ENTER_LONG) view("design") step(back)
  local beforeArm=requests
  tile(1) view("status")
  switch("AIR") view("flight") save("t"..style.."-armed")
  step(enter) view("flight") assert(requests==beforeArm)
  land()
  tile(0)
  local _,new=tool.controls()
  assert(new==style%14+1)
  step(up) step(pg)
end
io.close(hitfile)
end
local _,initialTheme=tool.controls()
assert(initialTheme==(testTheme or 1))
assert(#writes==0)
-- MSP_NAME is a separate, optional display label. Never derive it from the TX model.
switch("")
db[10]={32,77,105,99,114,111,32,88,32,0,70}
land() assert(ui.craftName=="Micro X")
save("named")
switch("AIR") assert(ui.craftName=="Micro X")
switch("") assert(ui.craftName=="CRAFT_NAME")
db[10]={32,32,32}
land() assert(ui.craftName=="CRAFT_NAME")
switch("") drop=10
land() assert(ui.craftName=="CRAFT_NAME")
switch("") drop=nil db[10]={}
land() assert(ui.craftName=="CRAFT_NAME" and #writes==0)
-- Drag twice across an active slider without moving the track. Undo from Orig.
nav(3)
tap(250,114)
step(EVT_TOUCH_SLIDE,{startX=250,startY=114,x=350,y=113,slideX=100,swipeLeft=false})
assert(ui.group==1 and ui.fields[2].value>150 and ui.fields[2].start==100)
save("tuning-edit")
tap(50,121) assert(ui.fields[2].value==100)
tap(282,285) step(EVT_VIRTUAL_ENTER_LONG) assert(ui.fields[2].value==100)
step(back)
nav(4) tap(268,130) assert(ui.fields[2].value==1)
save("filter-edit")
step(EVT_VIRTUAL_ENTER_LONG) step(back)
nav(5) tap(358,213) assert(ui.fields[1].value==3)
save("osd-edit")
tap(206,84) assert(ui.fields[1].value==1)
step(back)
nav(6) tap(271,122) assert(ui.fields[2].value==4)
save("vtx-edit") tap(351,287) step(back)
nav(7) tap(241,100) assert(ui.fields[1].value==2)
save("profile-edit") tap(241,201) view("dialog") step(back)
step(EVT_VIRTUAL_ENTER_LONG) step(back)
assert(#writes==0)
tile(11) view("design") save("appearance")
tap(25+33*(initialTheme%14),143) tap(102,212) tap(380,289)
view("home")
tool.init() land()
local _,customStyle=tool.controls()
assert(customStyle==initialTheme%14+1)
save("custom")
step(EVT_VIRTUAL_ENTER_LONG) view("design")
step(prev) step(enter)
step(nextKey) step(enter) step(prev) step(enter)
for i=1,4 do step(nextKey) end
step(enter) view("home")
tool.init() land()
local _,defaultStyle=tool.controls()
assert(defaultStyle==initialTheme)
save("reset")
-- Edit, cancel, page, swipe, discard and touch confirmation.
nav(2)
tap(451,22) assert(ui.group==2) save("throttle")
step(up) assert(ui.group==1)
step(EVT_TOUCH_SLIDE,{swipeUp=true}) assert(ui.group==2)
tap(265,27) assert(ui.group==1)
tap(281,279) tap(174,106) tap(281,279)
save("rates-edit")
step(back) option()
nav(1)
tap(120,100) view("edit") tap(428,137)
save("edit")
tap(46,224) tap(425,232)
assert(ui.edit==46)
tap(228,286) assert(ui.edit==45)
tap(433,130) tap(90,290) assert(ui.fields[1].value==45)
step(enter) step(nextKey) step(enter)
tap(281,279) tap(281,279)
assert(ui.fields[1].start==45 and ui.fields[1].value==48)
tap(350,282) assert(ui.fields[1].value==45)
tap(281,279)
tap(347,106) tap(281,279)
tap(198,161) tap(281,279)
save("orig")
assert(ui.fields[13].value==31 and ui.fields[5].value==85)
tap(434,283) view("dialog") save("review-orig") step(back) view("list")
tap(198,179) assert(ui.fields[5].value==84 and ui.fields[13].value==31)
step(EVT_VIRTUAL_ENTER_LONG)
step(back) view("dialog") step(enter) view("list")
step(back) option() view("home")
assert(#writes==0)
for i=1,5 do assert(not stored(i)) end
-- Invalid D gain pair returns to the draft. No write or automatic snapshot.
nav(1) step(nextKey) step(nextKey) step(enter) step(up) step(up) step(enter)
tap(430,282) assert(ui.dialog.lines[1]=="Roll D min exceeds D max")
errorFrame("input") tap(229,285) view("list")
step(EVT_VIRTUAL_ENTER_LONG) step(back) view("home")
assert(not stored(1) and #writes==0)
openSlots(9) row(3) save("backup")
tap(372,290) settle("dialog") assert(ui.dialog.title=="Backup verified",ui.dialog.lines[1]) step(enter)
view("home") save("saved")
assert(not stored(1) and not stored(2) and stored(3)[112][1]==45)
snapshotMatches(3)
openSlots(9) assert(ui.slots.index==4)
row(3) assert(ui.dialog.title=="Replace Custom 1?") save("replace")
step(enter) view("slots") step(back)
-- A card failure during the first automatic backup must prevent ALL FC writes.
-- Shadow the read-only EdgeTX I/O library only in the simulator environment.
local realIO=io
local function blockSD(pattern)
  io={read=realIO.read,close=realIO.close,write=realIO.write,
    open=function(path,mode)
      if mode=="w" and string.match(path,pattern) then return nil end
      return realIO.open(path,mode)
    end}
end
blockSD("_O%.A$")
change(1) confirm() assert(ui.dialog.title=="SD backup failed" and #writes==0)
errorFrame("sd")
io=realIO
step(enter) assert(not stored(1) and not stored(2))
view("list") assert(ui.fields[1].value==46)
step(EVT_VIRTUAL_ENTER_LONG) step(back)
-- One consolidated matrix edits both PID and PID_ADVANCED. One EEPROM commit.
nav(1)
tap(280,280) tap(420,108) tap(280,280)
tap(430,289) view("dialog") save("review-pid") option()
settle("dialog") assert(ui.dialog.title=="Saved and checked")
assert(#writes==3 and writes[1]==202 and writes[2]==95 and writes[3]==250)
assert(db[112][1]==46 and db[94][33]==121)
assert(stored(1)[112][1]==45 and stored(2)[112][1]==45 and stored(2)[94][33]==120)
step(enter)
for i=1,8 do
  change(i)
  if i==1 then save("review") end
  local count=#writes
  if i==1 then tap(371,287) else option() end
  settle("dialog")
  assert(ui.dialog.title=="Saved and checked","Save "..i.." "..ui.dialog.title.." "..ui.dialog.lines[1])
  assert(#writes==count+2 and writes[count+1]==tool.pages[i].write and writes[count+2]==250)
  if i==1 then assert(stored(1)[112][1]==45 and stored(2)[112][1]==46) end
  step(enter)
  if i==7 then
    openSlots(10)
    for k=1,5 do assert(ui.slots.state[k]=="empty") end
    step(back)
    change(7,prev) option() settle("dialog") step(enter)
  end
end
-- Buttons only. Still on PIDs after saving the nested advanced controls.
local _,_,pidFocus=tool.controls()
assert(pidFocus==slotForPage[1])
step(enter)
settle("list") step(enter) step(nextKey) step(enter) step(prev)
step(enter) view("dialog") option() settle("dialog")
assert(ui.dialog.title=="Saved and checked")
step(enter)
openSlots(10) save("restore-slots")
for i=1,5 do assert(ui.slots.state[i]==(i<4 and "ready" or "empty")) end
row(2) save("restore-previous") assert(ui.dialog.title=="Restore Previous?")
step(back) view("slots") row(3) save("restore-custom1") assert(ui.dialog.title=="Restore Custom 1?")
step(back) view("slots") row(1) save("restore")
assert(ui.dialog.title=="Restore Original?",ui.dialog.lines[1])
local before=#writes
local beforeRestore=db[112][1]
confirm() assert(ui.dialog.title=="Saved and checked",ui.dialog.lines[1])
-- Slider calculation comes first. VTX stays last and nothing is applied
-- without the one explicit EEPROM commit.
assert(table.concat(writes,",",before+1)=="141,202,204,93,95,85,89,250")
assert(db[112][1]==45 and db[111][1]==7 and db[94][33]==120)
snapshotMatches(1)
assert(stored(2)[112][1]==beforeRestore and stored(1)[112][1]==45)
step(enter)
openSlots(10) row(1) assert(ui.dialog.title=="Already matched") step(back) step(back)
assert(stored(2)[112][1]==beforeRestore)
-- Restoring Previous swaps the last two snapshots. The selection is pinned
-- before rotating, and neither retries nor custom snapshots affect Original.
openSlots(10) step(nextKey) step(enter) settle("dialog") confirm() step(enter)
assert(db[112][1]==beforeRestore and stored(2)[112][1]==45)
openSlots(9) step(enter) confirm() step(enter)
assert(stored(4)[112][1]==beforeRestore and stored(2)[112][1]==45)
openSlots(10) row(3) confirm() step(enter)
assert(db[112][1]==45 and stored(2)[112][1]==beforeRestore)
openSlots(9) row(5) confirm() step(enter)
assert(stored(5)[112][1]==45)
openSlots(10) row(4) confirm() step(enter)
assert(db[112][1]==beforeRestore and stored(2)[112][1]==45)
openSlots(9) row(4) assert(ui.dialog.title=="Replace Custom 2?") confirm() step(enter)
openSlots(10) row(5) confirm() step(enter)
assert(db[112][1]==45 and stored(1)[112][1]==45 and stored(2)[112][1]==beforeRestore)
openSlots(10) save("full-slots")
for i=1,5 do assert(ui.slots.state[i]=="ready") end
step(back)
-- Unchanged groups are still part of a restore review. No stale replay.
before=#writes
openSlots(10) row(2) db[112][2]=81
confirm() assert(ui.dialog.alert and ui.dialog.lines[1]=="Values changed. Review again.")
db[112][2]=80
tap(240,288) view("home")
assert(#writes==before and stored(2)[112][1]==beforeRestore)
-- SD full / short write: a failed overwrite preserves the other copy.
io={open=realIO.open,close=realIO.close,read=realIO.read,
  write=function(file,s) return realIO.write(file,string.sub(s,1,19)) end}
openSlots(9) row(3) confirm()
io=realIO
assert(ui.dialog.alert and ui.dialog.lines[1]=="SD write not verified")
step(enter) view("slots") step(back)
assert(stored(3)[112][1]==45 and #writes==before)
-- Unreadable files are visibly different from empty slots. Keep recovery
-- local to the slot list and require explicit confirmation before replacing.
local path="/ACRO/V2_010203040506070881C9330A_4.5.1_P1R1_3.A"
local broken=assert(io.open(path,"w"))
assert(io.write(broken,"broken")) io.close(broken)
openSlots(10) assert(ui.slots.state[5]=="bad")
row(5) assert(ui.dialog.alert and ui.dialog.title=="Custom 3 unavailable")
tap(226,285) view("slots") tap(42,26)
openSlots(9) row(5) assert(ui.dialog.title=="Replace Custom 3?")
confirm() assert(ui.dialog.title=="Backup verified" and #writes==before)
step(enter) assert(stored(5)[112][1]==45)
-- Protected snapshots survive restart. A failed Previous write stops a save.
tool.init() land()
before=#writes
blockSD("_P%.[AB]$")
change(1) confirm() assert(ui.dialog.title=="SD backup failed" and #writes==before)
io=realIO
tap(60,284) view("list") tap(346,282) tap(44,25)
assert(stored(2)[112][1]==beforeRestore and db[112][1]==45)
-- A change on another FC or an interrupted snapshot must not cross slots.
openSlots(10) db[160][1]=0 row(1)
assert(ui.dialog.lines[1]=="Aircraft ID changed" and #writes==before) errorFrame("uid") step(enter)
db[160][1]=1
openSlots(9) row(3) option() switch("AIR") view("flight") land()
assert(not ui.slots and #writes==before and stored(3)[112][1]==45)
change(1) drop=92 confirm() assert(ui.dialog.lines[1]=="MSP timeout" and #writes==before) errorFrame("timeout")
drop=nil step(enter)
assert(stored(2)[112][1]==beforeRestore)
-- Back out or go armed at any time, including the last confirmation.
before=#writes
change(1)
switch("AIR") view("flight") assert(not ui.fields and not ui.dialog)
local nrequests=requests
for i=1,30 do step(enter) tap(350,290) step(pg) end
assert(requests==nrequests and #writes==before)
land()
change(1) db[150][7]=1 option() settle("flight") assert(#writes==before)
db[150][7]=0
switch("AIR") now=now+300 land()
change(1) db[150][7]=16 option() settle("flight") assert(#writes==before)
db[150][7]=0
switch("AIR") now=now+300 land()
change(2) db[160][1]=0 option() settle("dialog") assert(ui.dialog.lines[1]=="Aircraft ID changed") step(enter)
db[160][1]=1
change(1) db[112][2]=81 option() settle("dialog") assert(ui.dialog.lines[1]=="Values changed. Reload page.") step(enter)
db[112][2]=80
change(1) db[150][15]=1 option() settle("dialog") assert(ui.dialog.lines[1]=="Active profiles changed") step(back)
db[150][15]=0
change(3) db[145][1]=0 option() settle("dialog") assert(ui.dialog.lines[1]=="Manual tuning detected") step(enter)
db[145][1]=1
partial=94 tile(slotForPage[8]) settle("dialog") assert(ui.dialog.lines[1]=="Incomplete MSP reply") step(enter) partial=nil
drop=112 tile(slotForPage[1]) settle("dialog") assert(ui.dialog.lines[1]=="MSP timeout") step(enter) drop=nil
assert(#writes==before)
print("PASS Original/Previous/Custom 1-3, SD failures, stale restores, cancellation, UID/profile changes and flight guards")
change(1) ignore=202 option() settle("dialog") assert(ui.dialog.title=="Check the aircraft") errorFrame("write") step(enter) ignore=nil
tile(slotForPage[1]) view("dialog") assert(ui.dialog.title=="Settings locked") errorFrame("locked") step(enter)
tool.init() land()
change(1) drop=202 option() settle("dialog") assert(ui.dialog.title=="Check the aircraft") step(enter) drop=nil
assert(#writes==before+3,"write replay")
switch("") view("flight")
local interrupted=requests
for i=1,45 do step() end
view("flight") -- An uncertain write must remain locked throughout link loss.
switch("AIR*") for i=1,12 do step() end
view("dialog") assert(ui.dialog.title=="Interrupted write")
assert(requests==interrupted,"Unexpected preload after interrupted write")
step(enter)
tool.init() land()
before=#writes
change(1) option()
for i=1,100 do if #writes>before then break end step() end
assert(#writes==before+1 and writes[#writes]==202)
switch("AIR") view("flight")
for i=1,42 do step() end
assert(#writes==before+1 and not tool.bus.busy())
interrupted=requests
switch("AIR*") for i=1,10 do step() end
assert(ui.dialog and ui.dialog.title=="Interrupted write")
assert(requests==interrupted,"Unexpected preload after interrupted write")
errorFrame("interrupted")
step(enter)
for cmd,data in pairs((function()
-- include pages
end)()) do db[cmd]=data end
tool.init() land()
-- include ui_inputs
switch("AIR")
local real=getSourceValue
function getSourceValue(id)
  local val,valid=real(id)
  return val,valid,false
end
now=now+201 step()
assert(t.state=="NO FM" and t.v==nil and t.lq==nil)
view("flight")
assert(tool.run(back)==1)
assert(tool.run(EVT_TOUCH_TAP,{x=435,y=295})==1)
do
local backup=tool.backup
-- include backup
end

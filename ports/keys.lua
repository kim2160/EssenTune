-- Native EdgeTX simulator, one theme per fresh SD. All UI transitions are
-- driven by the virtual keys. The tool's test exports are read only.
-- include peer
local ui=tool.ui
local enter,back,long=EVT_VIRTUAL_ENTER,EVT_VIRTUAL_EXIT,EVT_VIRTUAL_ENTER_LONG
local plus,minus=EVT_VIRTUAL_NEXT,EVT_VIRTUAL_PREV
local pg,rev=EVT_VIRTUAL_NEXT_PAGE,EVT_VIRTUAL_PREV_PAGE
local function key(event,n)
  for i=1,n or 1 do
    now=now+5
    assert(tool.run(event or 0)==0,"Unexpected tool exit in "..ui.view)
    if event==long then
      key(nil,2) key(enter)
    end
  end
end
local function view(v)
  local d=ui.dialog
  assert(ui.view==v,"Expected "..v..", got "..ui.view..
    (d and " "..d.title.." "..tostring(d.lines[1]) or ""))
end
local function settle(v)
  for i=1,220 do if ui.view~="busy" then break end key() end
  view(v)
end
local function title(s)
  settle("dialog")
  local d=ui.dialog
  assert(d.title==s,"Expected "..s..", got "..d.title.." "..tostring(d.lines[1]))
end
local function accept()
  view("dialog")
  local d=ui.dialog
  assert(d.go and d.option==1 and d.page==1,d.title)
  key(plus)
  assert(d.option==2)
  for page=1,math.ceil(#d.lines/5) do
    assert(ui.dialog==d and d.page==page)
    key(enter)
  end
  assert(ui.dialog~=d,d.title)
end
local function open(slot,expected)
  view("home")
  local _,_,focus=tool.controls()
  key(plus,(slot-focus)%10)
  local _,_,target=tool.controls()
  assert(target==slot)
  key(enter)
  settle(expected or (slot>=9 and "slots" or "list"))
end
local function review()
  view("list")
  for n=1,#ui.fields+1 do if ui.review then break end key(minus) end
  assert(ui.review,"Unreachable review")
  key(enter)
  view("dialog")
end
local function draft(name,direction)
  local f=ui.fields[ui.index]
  assert(f.name==name,"Expected "..name..", got "..f.name)
  key(enter) view("edit")
  key(direction or plus) key(enter) view("list")
  assert(f.value~=f.start,name)
end
local function land(expectedTheme)
  local before=requests
  nativeFM("AIR*")
  key(nil,preloadSteps)
  view("home")
  assert(requests==before+preloadReads,"Incomplete disarmed preload")
  local _,style,focus=tool.controls()
  assert(style==(expectedTheme or testTheme) and focus==1 and tool.tele.safe)
end

nativeFM("AIR")
tool.init()
key() view("flight") capture("armed")
key(enter) key(plus)
assert(requests==0 and tool.tele.state=="ARMED")
land()
capture("home")
key(long) view("design") assert(ui.appearance.index==1) capture("design")
key(plus) assert(ui.appearance.style==testTheme%14+1)
key(back) view("home")
key(long) view("design") assert(ui.appearance.style==testTheme)
key(long) assert(ui.appearance.style==1 and ui.appearance.letter=="ACRO" and not ui.appearance.edit)
key(back)
open(1,"status") capture("status") key(back)
assert(requests==preloadReads)

-- Every encoder stop, including group boundaries and both Orig shortcuts.
local ids={7,3,4,8,6,5,2,11,12,13,14,15}
local names={"pid","rate","tuning","filter","osd","vtx","profile","rescue","gps-pids","battery","failsafe","receiver"}
local seen,groups=0,0
for id,slot in ipairs(ids) do
  if slot>10 then
    if slot==11 then key(pg) capture("more") else key(plus) end
    assert(ui.more==slot)
    key(enter) settle("list")
  else open(slot) end
  assert(ui.pageId==(slot>10 and slot or id))
  if id==6 then
    local b=ui.fields[1]
    assert(b.choices[5]=="Raceband" and b.choices[4]=="FatShark")
    assert(table.concat(b.codes)=="ABEFR" and b.value==5)
  end
  local covered={}
  for gi,g in ipairs(ui.groups) do
    groups=groups+1
    capture(names[id]..(gi>1 and "-"..gi or id==1 and "-clean" or ""))
    for _,i in ipairs(g.ids) do
      local f=ui.fields[i]
      assert(not covered[i] and ui.group==gi and ui.index==i and not ui.review,f.name)
      covered[i]=true
      if not f.locked and f.min<f.max then
        seen=seen+1
        local start=f.start
        local dir=start+f.step<=f.max and 1 or -1
        local step=dir==1 and plus or minus
        local goal=start+dir*f.step
        key(enter) view("edit")
        key(step) assert(ui.edit==goal,f.name)
        key(long) assert(ui.edit==start,f.name.." detail Orig")
        key(step) key(enter)
        if id==2 and i==1 then title("Change rate type?") accept() f=ui.fields[1] end
        view("list")
        assert(f.value==goal and f.start==start,f.name.." draft")
        key(long)
        if id==2 and i==1 then title("Change rate type?") accept() f=ui.fields[1] end
        assert(f.value==start,f.name.." list Orig")
      end
      key(plus)
    end
  end
  for i,f in ipairs(ui.fields) do assert(covered[i] or f.locked,"Missing "..f.name) end
  assert(ui.index==ui.groups[1].ids[1] and not ui.review)
  key(rev) assert(ui.group==#ui.groups)
  key(pg) assert(ui.group==1)
  key(back) view("home")
end
key(back) view("home") assert(not ui.more)
assert(seen==137 and #writes==0,"Editable fields "..seen)
print("PASS keys "..seen.." fields, "..groups.." groups, detail and list Orig")

local function stored(index)
  return tool.backup.load("010203040506070881C9330A","4.5.1","P1R1",index)
end
local function same(a,b,name)
  assert(a and b and #a==#b,name)
  for k,v in ipairs(a) do assert(v==b[k],name.." byte "..k) end
end
-- A zero maximum disables a dynamic LPF. Save verification and restoration
-- must still address all fields by the same offsets, including later notches.
do
  local filters=tool.pages[4]
  local enabled=assert(filters.decode(db[92]))
  for _,range in ipairs({{30,33},{34,37},{30,37}}) do
    local raw={table.unpack(db[92])}
    for i=range[1],range[2] do raw[i]=0 end
    local disabled=assert(filters.decode(raw))
    assert(#enabled==#disabled,"Unstable filter field count")
    for i,f in ipairs(enabled) do
      assert(disabled[i].name==f.name and disabled[i].pos==f.pos,f.name)
    end
    same(filters.encode(raw,enabled),db[92],"Enable dynamic LPF")
    same(filters.encode(db[92],disabled),raw,"Disable dynamic LPF")
  end
end
local function snapshot()
  local result={}
  for _,cmd in ipairs({112,111,92,94}) do
    result[cmd]={table.unpack(db[cmd])}
  end
  return result
end
local function checkSnapshot(actual,expected)
  for cmd,data in pairs(expected) do
    if cmd==44 then same({table.unpack(actual[cmd],1,32)},data,"Receiver settings")
    elseif cmd==137 then same(bands[db[88][2]],data,"Active VTX band")
    elseif cmd==138 then assert(data[1]==db[88][4],"Active VTX power")
    else same(actual[cmd],data,"MSP "..cmd) end
  end
end
local function custom(n)
  local before=#writes
  open(9)
  local s=ui.slots
  assert(not s.restore and s.index==n+2)
  for i=1,3 do key(minus) assert(s.index>=3 and s.index<=5) end
  assert(s.index==n+2)
  key(enter) title("Save to Custom "..n.."?")
  accept() title("Backup verified")
  assert(#writes==before)
  checkSnapshot(stored(n+2),snapshot())
  key(enter) view("home")
end
local function commit(cmd)
  local n=#writes
  accept() title("Saved and checked")
  assert(#writes==n+2 and writes[n+1]==cmd and writes[n+2]==250,"MSP "..cmd)
  key(enter) view("home")
end
local function emptyRestore()
  open(10)
  assert(ui.slots.restore and ui.slots.index==1)
  for i=1,5 do assert(ui.slots.state[i]=="empty") end
  key(enter) title("Original is empty")
  key(back) view("slots") key(back)
end
emptyRestore()
local original=snapshot()
custom(1)
assert(not stored(1) and not stored(2))
open(7)
key(enter) key(pg) assert(ui.edit==55)
key(rev) assert(ui.edit==45)
key(plus) key(back) assert(ui.fields[1].value==45)
draft("Roll P")
if LCD_W==320 then
  key(rev) assert(ui.review)
  key(pg) assert(not ui.review and ui.index==1)
end
key(plus,6) assert(ui.fields[ui.index].name=="Pitch I")
key(enter) key(plus)
capture("edit")
key(enter)
capture("pid")
review()
local d=ui.dialog
assert(d.lines[2][1]=="Roll P" and d.lines[2][2]=="45" and d.lines[2][3]=="46")
assert(d.lines[3][1]=="Pitch I" and d.lines[3][2]=="84" and d.lines[3][3]=="85")
capture("review")
key(enter) view("list")
assert(ui.review and ui.fields[1].value==46 and #writes==0)

-- Losing the SD card before the first automatic backup must stop all SETs.
local realIO=io
io={read=realIO.read,close=realIO.close,write=realIO.write,open=function(path,mode)
  if mode~="w" then return realIO.open(path,mode) end
end}
review() accept() title("SD backup failed")
io=realIO
capture("sd-error")
key(back) view("list")
assert(ui.fields[5].value==85 and #writes==0 and not stored(1))
review() commit(202)
assert(db[112][1]==46 and db[112][5]==85)
checkSnapshot(stored(1),original)
checkSnapshot(stored(2),original)
custom(2)

-- Exercise every SET command. A successful page save includes the FC's
-- subsequent GET. Compare the entire reply byte array with the expected one.
local function save(id,group,skip,name,pos,delta)
  local page=tool.pages[id]
  local expected={table.unpack(db[page.read])}
  expected[pos]=expected[pos]+delta
  open(id==8 and 7 or ids[id])
  key(pg,group-1) key(plus,skip)
  draft(name,delta<0 and minus or plus)
  review()
  local lines=ui.dialog.lines
  assert(lines[#lines][1]==name and lines[#lines][2]~=lines[#lines][3])
  commit(page.write)
  same(db[page.read],expected,name)
end
save(8,2,0,"D min gain",43,1)
custom(3)
save(2,1,0,"Roll center",1,1)
save(3,1,1,"Master",2,5)
save(4,1,1,"Gyro LPF 1 type",25,1)
save(5,1,0,"Battery",14,8)
save(6,1,1,"Channel",3,1)
save(7,1,0,"PID profile",11,1)
emptyRestore()
save(7,1,0,"PID profile",11,-1)
save(7,1,1,"Rate profile",15,1)
emptyRestore()
save(7,1,1,"Rate profile",15,-1)
print("PASS MSP write, EEPROM and readback on eight pages, isolated PID and rate profiles")

tool.init() land()
open(10)
for i=1,5 do assert(ui.slots.state[i]=="ready") end
capture("slots")
key(minus) assert(ui.slots.index==5)
key(plus) assert(ui.slots.index==1)
key(back)
for i,name in ipairs({"Original","Previous","Custom 1","Custom 2","Custom 3"}) do
  local before,goal,n=snapshot(),stored(i),#writes
  open(10)
  key(plus,i-1) assert(ui.slots.index==i)
  key(enter) title("Restore "..name.."?")
  if i==1 then
    key(pg) assert(ui.dialog.page==2)
    key(rev) assert(ui.dialog.page==1)
    capture("restore")
    key(back) view("slots") assert(#writes==n)
    key(enter) title("Restore Original?")
  end
  accept() title("Saved and checked")
  assert(#writes>=n+2 and writes[#writes]==250)
  checkSnapshot(db,goal)
  checkSnapshot(stored(1),original)
  checkSnapshot(stored(2),before)
  key(enter)
end
open(9) key(enter) title("Replace Custom 1?")
key(back) view("slots") key(back)
checkSnapshot(stored(3),original)
print("PASS automatic Original and Previous, Custom 1-3, all five restores and replace cancellation")

local before=#writes
drop=112
open(7,"dialog")
assert(ui.dialog.alert and ui.dialog.lines[1]=="MSP timeout")
capture("error")
drop=nil key(back)
local function change()
  open(7) draft("Roll P") review()
end
local function stale(cmd,index,reason)
  change()
  local old=db[cmd][index]
  db[cmd][index]=old+1
  accept() title("Action stopped")
  assert(ui.dialog.alert and ui.dialog.lines[1]==reason and #writes==before)
  db[cmd][index]=old
  key(enter)
end
stale(160,1,"Aircraft ID changed")
stale(150,15,"Active profiles changed")
stale(112,2,"Values changed. Reload page.")
for _,mode in ipairs({"AIR","!FS!",""}) do
  change()
  local n=requests
  nativeFM(mode) key(enter)
  if mode=="" then
    view("home")
    assert(tool.tele.state=="NO LINK" and ui.craftName=="CRAFT_NAME")
  else
    view("flight")
    key(plus) key(pg) key(enter) key(long)
    view("flight")
  end
  assert(not ui.fields and not ui.dialog and requests==n)
  if mode=="" then
    capture("lost")
    key(nil,45) view("home")
    assert(requests==n and not ui.fields and not ui.dialog and not tool.bus.busy())
  end
  land()
end
-- Also guard against an armed or failsafe status in MSP while FM says safe.
for _,flag in ipairs({1,16}) do
  change() db[150][7]=flag
  accept() settle("flight")
  db[150][7]=0
  nativeFM("AIR") key(nil,55) land()
end
assert(#writes==before)
change() ignore=202
accept() title("Check the aircraft")
ignore=nil
capture("mismatch")
key(enter) open(7,"dialog") title("Settings locked")
capture("locked")
assert(#writes==before+2)
tool.init() land()
change() accept()
for i=1,60 do if #writes>before+2 then break end key() end
nativeFM("AIR") key(nil,40) view("flight")
assert(#writes==before+3 and writes[#writes]==202 and not tool.bus.busy())
local interrupted=requests
nativeFM("AIR*") key(nil,40) title("Interrupted write")
assert(requests==interrupted,"Unexpected preload after interrupted write")
capture("interrupted")
assert(#writes==before+3)
print("PASS timeout, SD error, stale UID/profile/data, armed, failsafe, link loss, mismatch and interrupted write")

-- Edit the theme and all four letters, reload the SD, then restore the style.
tool.init() land()
local function styleChange(step,expected,logo)
  key(long) view("design")
  key(step) assert(ui.appearance.style==expected)
  key(enter) assert(ui.appearance.index==1 and not ui.appearance.edit)
  key(plus)
  for i=2,5 do
    key(enter) key(step) key(enter) key(plus)
  end
  key(enter) view("home")
  tool.init() land(expected)
  key(long) view("design")
  assert(ui.appearance.style==expected and ui.appearance.letter==logo)
  key(back)
end
styleChange(plus,testTheme%14+1,"BDSP")
styleChange(minus,testTheme,"ACRO")
assert(tool.run(back)==1)
print("PASS theme "..testTheme.." keys only, appearance persistence and EXIT")

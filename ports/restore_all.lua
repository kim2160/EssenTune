-- A synthetic Betaflight peer, a real EdgeTX UI/CRSF stack and a private SD.
-- Only the peer changes data directly. No call into the tool injects settings.
-- include peer
-- include firmware_fixture
local enter,plus,minus,pg=EVT_VIRTUAL_ENTER,EVT_VIRTUAL_NEXT,EVT_VIRTUAL_PREV,EVT_VIRTUAL_NEXT_PAGE
local ui,expectedWrites=live.ui,0
local commands={[112]=202,[111]=204,[140]=141,[92]=93,[84]=85,[88]=89,[94]=95,
                [135]=225,[136]=226,[32]=33,[56]=57,[75]=76,[44]=45}
local elements={1,22,46,55,7,8,5,6,9,10,11,12,2,3,20,14,15,31}
local api,version,changedPower
local readAt={}
local respond,send=reply,crossfireTelemetryPush
function reply(cmd,data)
  if cmd==138 and changedPower and data[1]==2 then
    changedPower=changedPower+1
    data={table.unpack(data)}
    data[2]=(data[2]+1)%256
  end
  respond(cmd,data)
end
function crossfireTelemetryPush(kind,data)
  local n=requests
  local ok=send(kind,data)
  if requests>n then
    local cmd=tx[2]
    if kind==0x7A then
      readAt[cmd]=#writes
    elseif cmd==141 then
      -- Model the effect of active sliders on other groups. These are
      -- deliberately different from both the original and the custom tune.
      db[112][1],db[94][33]=39,115
      db[92][1],db[92][21]=245,245
    elseif cmd==89 then
      -- The physical VTX would also report its new frequency.
      local v=db[88]
      local row=bands[v[2]]
      local pos=14+2*(v[3]-1)
      v[6],v[7]=row[pos],row[pos+1]
    end
  end
  return ok
end
local function key(event,n)
  for i=1,n or 1 do
    now=now+5
    assert(tool.run(event or 0)==0,version.." unexpected exit")
  end
end
local function expect(view,title)
  if not ui then return end
  local d=ui.dialog
  assert(ui.view==view and (not title or d and d.title==title),
    version.." expected "..(title or view)..", got "..ui.view.." "..(d and d.title.." "..tostring(d.lines[1]) or ""))
end
local function snapshot()
  local records={}
  for cmd in pairs(commands) do records[cmd]={table.unpack(db[cmd])} end
  return records
end
local function check(records)
  for cmd,want in pairs(records) do
    local got=db[cmd]
    assert(#got==#want,"Unexpected length for "..cmd)
    for j,v in ipairs(want) do
      assert(got[j]==v,version.." MSP "..cmd.." byte "..j.." expected "..v.." got "..got[j])
    end
  end
end
local function confirm(ticks)
  expect("dialog")
  if ui then assert(ui.dialog.go and ui.dialog.option==1,"Cancel must be selected") end
  key(pg,32) -- reach the last page on both display sizes
  key(plus)
  assert(#writes==expectedWrites,"Write before confirmation")
  key(enter) key(nil,ticks)
end
local function connect()
  if withFM then nativeFM("AIR*") else nativeFM("LINK",true) end
  tool.init() key(nil,preloadSteps) expect("home")
end
local function disconnect()
  nativeFM("") key(nil,55) expect("home")
  assert(#frames==0 and #writes==expectedWrites,"Traffic pending after disconnect")
end
local function saveRate()
  key(plus,2) key(enter) key(nil,40) expect("list")
  key(enter) key(plus) key(enter) key(minus) key(enter)
  expect("dialog","Save Rates?")
  confirm(165) expect("dialog","Saved and checked")
  assert(writes[expectedWrites+1]==204 and writes[expectedWrites+2]==250)
  expectedWrites=expectedWrites+2
  key(enter) expect("home")
end
local function custom()
  key(plus,6) key(enter) key(nil,40) expect("slots")
  key(enter) expect("dialog","Save to Custom 1?")
  confirm(155) expect("dialog","Backup verified")
  assert(#writes==expectedWrites,"Custom backup changed the aircraft")
  key(enter) expect("home")
end
local function review(slot,record)
  -- On every new connection focus starts on Status, one click from Restore.
  connect()
  key(minus) key(enter) key(nil,40) expect("slots")
  key(plus,slot-1) key(enter) key(nil,150)
  local name=({"Original","Previous","Custom 1"})[slot]
  expect("dialog","Restore "..name.."?")
  if record then capture("api"..api.."-restore"..slot) end
end
local function restore(slot,goal,slidersOnly)
  review(slot,not slidersOnly)
  confirm(490) expect("dialog","Saved and checked")
  local count={}
  for i=expectedWrites+1,#writes do
    local cmd=writes[i]
    count[cmd]=(count[cmd] or 0)+1
  end
  assert(count[250]==1 and writes[#writes]==250,"Expected one final EEPROM_WRITE")
  local expected=slidersOnly and {[140]=141,[112]=202,[94]=95,[92]=93} or commands
  assert(#writes-expectedWrites==(slidersOnly and 5 or 13+#elements),"Unexpected number of writes")
  for get,set in pairs(expected) do
    assert(count[set]==(get==84 and #elements or 1),version.." wrong SET count for "..set)
    assert(readAt[get]==#writes,version.." missing post-EEPROM GET "..get)
  end
  expectedWrites=#writes
  check(goal)
  key(enter) expect("home")
  disconnect()
end
local function externalEdits()
  -- Simulate another configurator changing the rest of the settings after
  -- the first write. Custom must fetch the FC, never the old preview cache.
  db[112][1],db[94][33]=db[112][1]+2,126
  db[140][2]=105
  db[92][1],db[92][21]=251,251
  for _,id in ipairs(elements) do
    local i=11+2*id
    db[84][i]=71 -- x7, y2
    db[84][i+1]=math.floor(db[84][i+1]/64)*64+16 -- P2, preserving the type bits
  end
  local v=db[88]
  v[2],v[3],v[4],v[5],v[6],v[7]=1,2,2,1,bands[1][16],bands[1][17]
  db[135][3],db[136][1]=55,24
  db[32][1],db[32][8],db[56][5]=34,79,117
  db[75][8]=2 -- GPS Rescue on this fixture, with valid rescue settings
  db[44][27]=db[44][27]+1
end
for minor=46,49 do
  api,version=minor,firmwareFixture(minor)
  db[84][17]=37 -- safe horizon anchor x5, y1
  if minor>=48 then db[150][27]=1 end
  local initial=snapshot()
  connect() saveRate()
  assert(db[111][1]==initial[111][1]+1)
  externalEdits()
  local saved=snapshot()
  custom() check(saved)
  disconnect()

  -- A later receiver bind is never part of a restore.
  db[44][33],initial[44][33],saved[44][33]=99,99,99
  restore(1,initial)
  restore(3,saved)
  restore(2,initial)

  review(3)
  db[56][5]=114 -- the ADC scale drifted after reviewing the planned restore
  confirm(185)
  assert(#writes==expectedWrites,"Stale voltage meter accepted")
  db[56][5]=initial[56][5]
  check(initial) disconnect()

  review(3)
  changedPower=0 -- change only the target row, not the current power
  confirm(185)
  assert(changedPower>0 and #writes==expectedWrites,"VTX power table not rechecked")
  changedPower=nil
  check(initial) disconnect()

  if api>=48 then
    review(3)
    db[150][27]=0 -- another battery profile becomes active after confirmation review
    confirm(185)
    assert(#writes==expectedWrites,"Different battery profile accepted")
    db[150][27]=1
    check(initial) disconnect()
  end

  -- Even when all other settings matched at review, SET 141 can change
  -- PID, feedforward and filter values. Reapply the reviewed values.
  db[140][2]=105
  restore(1,initial,true)
  local function blocked(reason)
    connect()
    key(minus) key(enter) key(nil,40) expect("slots")
    key(enter) key(nil,150) expect("dialog")
    if ui then
      assert(ui.dialog.alert and ui.dialog.lines[1]==reason,ui.dialog.title.." "..ui.dialog.lines[1])
    end
    assert(#writes==expectedWrites)
    disconnect()
  end
  -- A reprogrammed table row can change meaning even with no index change.
  local row=bands[db[88][2]]
  row[14]=row[14]+1
  blocked("VTX table changed. Reload.")
  row[14]=row[14]-1
  db[56][5],db[56][6]=116,12
  blocked("VBAT divider changed")
  db[56]={table.unpack(initial[56])}
  if api>=48 then
    db[135][13],db[135][14]=0,0
    blocked("Incompatible AP hover")
    db[135]={table.unpack(initial[135])}
  end
  check(initial)
  print("PASS restore-all API 1."..api.." "..version)
end

-- Inactive profiles must never be copied into the current one. Select the
-- saved P1R1 pair from P2R2, cancel once, then confirm only the switch.
db[150][11],db[150][15]=1,1
connect()
key(minus) key(enter) key(nil,40) expect("slots")
for i=1,5 do
  if LCD_W==320 or not withFM then key(EVT_VIRTUAL_PREV_PAGE)
  else
    now=now+5
    assert(tool.run(EVT_TOUCH_TAP,{x=math.floor(LCD_W*.23),y=math.floor(LCD_H*.955),tapCount=1})==0)
  end
end
if ui then assert(ui.slots.pair=="P1R1" and ui.slots.state[1]=="ready") end
key(enter) key(nil,40) expect("dialog","Switch profiles?")
key(EVT_VIRTUAL_EXIT) expect("slots")
assert(#writes==expectedWrites and db[150][11]==1 and db[150][15]==1)
key(enter) key(nil,40) expect("dialog","Switch profiles?")
confirm(170) expect("dialog","Saved and checked")
assert(#writes==expectedWrites+3 and writes[#writes]==250 and writes[#writes-1]==210
  and writes[#writes-2]==210 and db[150][11]==0 and db[150][15]==0)
expectedWrites=#writes
key(enter) expect("home")
disconnect()
print("PASS separate profile selection and cancellation")

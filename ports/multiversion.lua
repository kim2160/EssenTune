-- Real EdgeTX input, LCD, CRSF queues and SD. Only time, sensors and the FC
-- peer are synthetic. Keep this flow identical with or without test exports.
-- include peer
-- include firmware_fixture
local expectedWrites=0
local enter,back,plus,minus=EVT_VIRTUAL_ENTER,EVT_VIRTUAL_EXIT,EVT_VIRTUAL_NEXT,EVT_VIRTUAL_PREV
local pg=EVT_VIRTUAL_NEXT_PAGE
local ui=live.ui
local send=crossfireTelemetryPush
local reads,readback={},{}
local api,version,focus
local pagesByTile={0,7,2,3,6,5,1,4,9,10,11,12,13,14,15}
local commands={112,111,140,92,84,88,150,94,0,0,135,136,32,75,44}
local setters={202,204,141,93,85,89,210,95,0,0,225,226,33,76,45}
local group={1,2,4,8}

function crossfireTelemetryPush(kind,data)
  if kind==0x7A then
    local cmd=data[5]
    reads[cmd]=(reads[cmd] or 0)+1
    if writes[#writes]==250 then readback[cmd]=#writes end
  end
  return send(kind,data)
end
local function step(event,count)
  for i=1,count or 1 do
    now=now+5
    assert(tool.run(event or 0)==0,version.." unexpected EXIT")
  end
end
local function expect(view,title)
  if not ui then return end
  local d=ui.dialog
  assert(ui.view==view and (not title or d and d.title==title),
    version.." expected "..(title or view)..", got "..ui.view.." "..(d and d.title.." "..tostring(d.lines[1]) or ""))
end
local function captureView(name)
  capture("api"..api.."-"..name)
end
local function selectTile(tile)
  expect("home")
  if tile>10 and focus<=10 then step(pg) focus=11 end
  if focus>10 then assert(tile>10) end
  step(tile>focus and plus or minus,math.abs(tile-focus))
  focus=tile
  if ui then
    local _,_,main=live.controls()
    assert((ui.more or main)==tile,version.." wheel focus "..tile)
  end
  local id=pagesByTile[tile]
  local read=commands[id]
  local fresh=id==7 and 230 or read
  local n=reads[fresh] or 0
  step(enter) step(nil,40)
  expect(read==0 and "slots" or "list")
  if ui then assert(ui.pageId==id,version.." wrong page "..id) end
  if read~=0 then
    assert((reads[fresh] or 0)>n,version.." missing live GET "..fresh)
    captureView("page"..id)
    if ui then
      local f=ui.fields
      if id==1 then
        assert(f[3].name==(api>=47 and "Roll D" or "Roll D max"))
        assert(f[13].name==(api>=47 and "Roll D max" or "Roll D min"))
      elseif id==2 then
        assert(#f==(api>=47 and 15 or 14))
      elseif id==12 then
        assert(#f==(api>=49 and 6 or 7))
        assert(f[1].name==(api>=47 and "Altitude P" or "Throttle P"))
        assert(f[4].name==(api>=48 and "Position P" or "Velocity P"))
      elseif id==14 then
        assert(f[6].scale==(api>=47 and 1 or 10))
      elseif id==15 then
        assert(f[7].name==(api>=47 and "Thr cutoff" or "FF cutoff"))
      end
    end
  end
  assert(#writes==expectedWrites,version.." write on page entry")
end
local function edit(direction)
  step(enter) expect("edit")
  step(direction or plus) step(enter) expect("list")
end
local function confirm()
  expect("dialog")
  if ui then assert(ui.dialog.go and ui.dialog.option==1,version.." unsafe default action") end
  step(pg,5) -- visit the last page even for multi-record restore summaries
  step(plus)
  assert(#writes==expectedWrites,version.." write before confirmation")
  step(enter) step(nil,125)
end
local function checkBytes(cmd,want)
  local data=db[cmd]
  assert(#data==#want,version.." length changed for MSP "..cmd)
  for i,v in ipairs(want) do
    assert(data[i]==v,version.." unexpected byte "..i.." of MSP "..cmd..": "..data[i].." vs "..v)
  end
end
local function saved(ids)
  confirm() expect("dialog","Saved and checked")
  for _,id in ipairs(ids) do
    expectedWrites=expectedWrites+1
    assert(writes[expectedWrites]==setters[id],version.." expected SET "..setters[id])
  end
  expectedWrites=expectedWrites+1
  assert(#writes==expectedWrites and writes[#writes]==250,version.." expected one EEPROM_WRITE")
  for _,id in ipairs(ids) do
    assert(readback[commands[id]]==expectedWrites,version.." no post-EEPROM GET "..commands[id])
  end
  step(enter) expect("home")
end
local function saveEdit(tile,moves,changes,direction)
  selectTile(tile)
  local id=pagesByTile[tile]
  local cmd=commands[id]
  local want={table.unpack(db[cmd])}
  for k,v in pairs(changes) do want[k]=v end
  step(plus,moves)
  edit(direction)
  step(minus,moves+1) step(enter)
  saved({id})
  checkBytes(cmd,want)
end
local function tuning()
  local result={}
  for _,id in ipairs(group) do
    local cmd=commands[id]
    result[cmd]={table.unpack(db[cmd])}
  end
  return result
end
local function backup(slot)
  selectTile(9)
  if ui then assert(ui.slots.index==slot,version.." expected empty Custom "..(slot-2)) end
  step(enter) expect("dialog","Save to Custom "..(slot-2).."?")
  confirm() expect("dialog","Backup verified")
  assert(#writes==expectedWrites,version.." backup sent FC writes")
  step(enter) expect("home")
  return tuning()
end
local function restore(slot,goal,ids)
  selectTile(10)
  if ui then assert(ui.slots.index==1 and ui.slots.state[slot]=="ready") end
  step(plus,slot-1) step(enter) step(nil,45)
  local name=({"Original","Previous","Custom 1","Custom 2","Custom 3"})[slot]
  expect("dialog","Restore "..name.."?")
  saved(ids)
  for cmd,want in pairs(goal) do checkBytes(cmd,want) end
end

local function exercise()
  -- Prove the same UID starts with a new set of slots after a firmware change.
  selectTile(10)
  if ui then for _,state in ipairs(ui.slots.state) do assert(state=="empty") end end
  step(back)
  local original=tuning()
  selectTile(7) -- PIDs and advanced feedforward in one transaction
  edit()
  step(plus,4) edit() step(minus,5) step(enter)
  saved({1,8})
  local pid,advanced={table.unpack(original[112])},{table.unpack(original[94])}
  pid[1],advanced[33]=pid[1]+1,advanced[33]+1
  checkBytes(112,pid) checkBytes(94,advanced)
  local c1=backup(3)
  saveEdit(3,0,{[1]=db[111][1]+1})
  local c2=backup(4)
  saveEdit(8,0,{[1]=251,[21]=251})
  local c3=backup(5)
  saveEdit(3,0,{[1]=db[111][1]+1})
  restore(2,c3,{2})
  restore(3,c1,{2,4})
  restore(4,c2,{2})
  restore(5,c3,{4})
  restore(1,original,group)

  -- Changing type replaces the angular coefficients only. The new hover
  -- byte must round-trip both when untouched and when explicitly edited.
  selectTile(3)
  local quick={table.unpack(db[111])}
  step(EVT_VIRTUAL_PREV_PAGE)
  step(enter) step(plus) step(enter) expect("dialog","Change rate type?")
  step(plus) step(enter) expect("list")
  step(plus) step(enter)
  saved({2})
  quick[1],quick[12],quick[13],quick[23]=100,100,100,4
  checkBytes(111,quick)
  restore(2,original,{2})
  if api>=47 then
    saveEdit(3,13,{[24]=db[111][24]+1})
    restore(2,original,{2})
  end

  -- The remaining settings are outside the tuning snapshots. Test their
  -- independent SET and GET payloads, including both directions of profile change.
  saveEdit(4,0,{[1]=1},minus)
  saveEdit(5,2,{[4]=2})
  selectTile(6)
  local osd={table.unpack(db[84])}
  step(enter) step(plus) step(pg) expect("position")
  step(plus) step(pg) step(plus) step(enter) expect("list")
  step(minus) step(enter) saved({5})
  osd[13],osd[14]=66,80 -- P2, x2 y2, original type bit retained
  checkBytes(84,osd)
  saveEdit(2,0,{[11]=1})
  saveEdit(2,0,{[11]=0},minus)
  saveEdit(11,0,{[22]=1})
  saveEdit(12,0,{[1]=21})
  saveEdit(13,0,{[1]=34,[8]=79})
  saveEdit(14,5,{[2]=db[75][2]+1})
  saveEdit(15,6,{[27]=db[44][27]+1})
  step(back) expect("home")
  -- Return the primary wheel focus from Profiles to Status before a swap.
  step(minus)
  if live.controls then
    local _,_,item=live.controls()
    assert(item==1 and not ui.more)
  end
  for cmd,want in pairs(original) do checkBytes(cmd,want) end
end

-- Keep one Lua instance and one virtual SD while the peer changes firmware.
-- No call into the tool can select the MSP API or inject decoded preferences.
for i,minor in ipairs(versions) do
  api,version,focus=minor,firmwareFixture(minor),1
  reads,readback={},{}
  if withFM then nativeFM("AIR*") else nativeFM("LINK",true) end
  if i==1 then tool.init() end
  step(nil,preloadSteps) expect("home")
  assert(reads[1] and reads[2] and reads[3] and reads[160] and reads[119] and reads[150] and reads[230],
    version.." missing automatic identity/status checks")
  if ui then
    assert(live.pages.api==api,version.." wrong negotiated API")
    assert(live.tele.hasFM==withFM or not withFM and not live.tele.hasFM)
  end
  captureView("connected")
  local first=expectedWrites
  exercise()
  print("PASS "..version.." API 1."..minor.." "..(withFM and "FM" or "MSP-only")..
        ", 12 pages, "..(expectedWrites-first).." verified write commands, all five restore slots")
  nativeFM("") step(nil,55) expect("home")
  assert(#frames==0 and #writes==expectedWrites,version.." pending traffic after disconnect")
end

-- Non-blocking MSP controller. All configuration writes are initiated from
-- the review dialog. Never queue writes for a later disarm or reconnection.
-- The radio sensor functions retain the real tele upvalue. Only the UI
-- and the controller below can see the simulated instruments and adapters.
local radioBus,radioBackup,sensors=bus,backup,tele
local bus,backup,tele=radioBus,radioBackup,sensors
local fc={}
function fc.badge()
  if demo.active then return "DEMO" end
  if fc.lock then return "LOCKED" end
  if fc.ready and tele.state=="NO FM" and not tele.seenFM then return "MSP" end
  if tele.state=="DISARMED" and not tele.safe then return "SYNC" end
  return tele.state
end
function fc.notice()
  if demo.active then return compactLCD and "RTN to exit" or "EXIT ends demo" end
  if fc.lock then return "FC locked" end
  if fc.ready then return backupText end
  if fc.cold then
    if tele.state=="NO FM" and not tele.seenFM then return "MSP check" end
    return "FC locked"
  end
  return backupText
end
function fc.linkHint()
  if fc.uncertain then return "Write interrupted. Verify FC settings!" end
  if tele.state=="NO LINK" then return "Check receiver power and CRSF link" end
  if tele.state=="NO FM" then
    if not fc.cold or tele.seenFM then return "FM lost. Check telemetry and exit." end
    if fc.ready then return "Synced  /  ARM checked via MSP" end
    return "Select a menu to check via MSP"
  end
end
local slotNames={"Original","Previous","Custom 1","Custom 2","Custom 3"}
local MSP_NAME=10
local function readName(data)
  if not data or #data==0 or #data>64 then return unnamed end
  local text=string.char(table.unpack(data))
  text=string.gsub(text,"%z.*$","")
  text=string.gsub(text,"%c"," ")
  return string.match(text,"^%s*(.-%S)%s*$") or unnamed
end
local function view(v)
  -- Only initial sync and opening a page install a read-only continuation.
  -- It must expire before a dialog, edit, backup or save can be entered.
  if v~="busy" then fc.readOnly,fc.recovering=nil,nil end
  ui.view,dirty=v,true
end
local function home()
  -- Keep read-only data for this connection, never a write permit or poll.
  if fc.direct then
    bus.reset(true)
    fc.direct,fc.pending,fc.next,fc.delay=nil,nil,nil,nil
  end
  ui.preview,ui.progress,ui.opening,ui.readGroup=nil,nil,nil,nil
  ui.pageId,ui.pos=nil,nil
  ui.appearance,ui.slots=nil,nil
  ui.adv,ui.meter,ui.layout,ui.groups,ui.targets=nil,nil,nil,nil,nil
  ui.fields,ui.raw,ui.dialog,ui.edit,ui.index,ui.job=nil,nil,nil,nil,nil,nil
  view("home")
end
local function dialog(titleText,lines,action,yes,back)
  if demo.active and titleText~="Exit Demo?" then titleText="DEMO   /   "..titleText end
  ui.dialog={title=titleText,lines=lines,go=action,yes=yes or "OK",back=back or home,option=1,page=1}
  view("dialog")
end
local function alert(titleText,lines,back)
  dialog(titleText,lines,nil,nil,back)
  ui.dialog.alert=true
end
local function listing()
  ui.dialog,ui.edit,ui.pos=nil,nil,nil
  view("list")
end
local function waitFor(text)
  ui.note=fc.recovering and "Reconnecting..." or text
  view("busy")
end
local function valueText(f,n)
  local v=n or f.value
  if f.auto and v==0 then return "Auto" end
  if f.choices and f.choices[v] then return tostring(f.choices[v]) end
  local k=f.scale or 1
  local format=k==1000 and "%.3f" or k==100 and "%.2f" or k==10 and "%.1f" or "%g"
  return string.format(format,v/k)..(f.unit and " "..f.unit or "")
end
local function xyText(xy)
  local x,y=pages[5].coord(xy)
  return "X"..x.." Y"..y
end
local function modified(f)
  return f.value~=f.start or f.xy~=f.startXY or f.startField~=nil
end
local function changed(fields)
  local n=0
  for _,f in ipairs(fields) do if modified(f) then n=n+1 end end
  return n
end
local function remember(fields)
  for _,f in ipairs(fields) do f.start=f.value end
  return fields
end
local function summary(fields,lines)
  for _,f in ipairs(fields) do
    if f.value~=f.start or f.startField then
      lines[#lines+1]={f.name,valueText(f.startField or f,f.start),valueText(f)}
    end
    if f.xy~=f.startXY then
      lines[#lines+1]={f.name.." XY",xyText(f.startXY),xyText(f.xy)}
    end
  end
end
local function reject(reason)
  bus.reset(true)
  ui.opening=nil
  local direct,cmd=fc.direct,fc.pending or fc.reply
  fc.cache,fc.optional,ui.progress,ui.preview=nil,nil,nil,nil
  fc.direct=nil
  fc.next,fc.delay,fc.pending=nil,nil,nil
  local warn=fc.writing
  fc.writing,fc.sending,ui.readGroup=nil,nil,nil
  if warn then fc.uncertain,fc.lock=true,true end
  if warn then
    return alert("Check the aircraft",{reason or "Missing response",
      "A change may already be active.","Verify in Configurator before use.",
      "Writes locked until this tool closes."})
  end
  local hint="Check the FC and try again."
  if reason=="Aircraft ID changed" or reason=="Active profiles changed" then
    hint="Reconnect the correct FC and profile."
  elseif reason=="MSP timeout" or reason=="Incomplete MSP reply" or reason=="No CRSF" then
    hint="Check the telemetry link and FC power."
  elseif reason=="Manual tuning detected" then
    hint="Check slider settings in Configurator."
  end
  if direct then
    fc.ready,fc.uid,fc.slot,backupText=false,nil,nil,"--"
    ui.craftName=unnamed
    local page=pages[ui.pageId]
    local context=VERSION.."   /   "..(page and page.name or "FC")
    if cmd then context=context.."   /   MSP "..cmd end
    home()
    alert("FC check stopped",{reason or "Missing response",
      context,"No settings sent.",hint})
    ui.dialog.fcCheck=true
    return
  end
  alert("Action stopped",{reason or "Missing response","No settings were sent.",hint})
end
local function recent(now)
  local d=fc.direct
  if not d then return tele.recent end
  return d.valid and tele.state=="NO FM" and not tele.seenFM and
    now>=d.checked and now-d.sampleStart<=75
end
local function request(cmd,cb,payload,band)
  local d=fc.direct
  if d then
    if tele.state~="NO FM" or tele.seenFM then return reject("Flight status expired") end
    -- Only discovery, identity and state reads may run before two valid
    -- disarm samples. Every SET (including EEPROM) needs its own STATUS_EX.
    if not d.valid and cmd~=1 and cmd~=2 and cmd~=3 and cmd~=160 and cmd~=119 and cmd~=150 and cmd~=230 and cmd~=MSP_NAME then
      return reject("Disarm not confirmed")
    end
    if d.poll then
      if d.after or payload then return reject("FC check busy") end
      d.after=function() request(cmd,cb,nil,band) end
      return
    end
    if payload then
      if not d.permit or not recent(getTime()) then return reject("Flight status expired") end
      d.permit=nil
    end
    -- Start the response clock only once EdgeTX accepts the request.
    d.started=nil
  elseif not tele.safe or (payload and not tele.recent) then return reject("Flight status expired") end
  if not bus.send(cmd,payload,band) then return reject("MSP request unavailable") end
  if payload then fc.sending=true end
  fc.next,fc.pending=cb,cmd
end
local function getUID(data)
  if #data~=12 then return end
  local uid=""
  for _,n in ipairs(data) do uid=uid..string.format("%02X",n) end
  if not string.match(uid,"^0+$") and not string.match(uid,"^F+$") then return uid end
end
local function matchesUID(data)
  if fc.uid and getUID(data)==fc.uid then return true end
  fc.ready=false
  ui.craftName=unnamed
  backupText="--"
  reject("Aircraft ID changed")
end
local function checkUID(nextStep)
  request(160,function(data) if matchesUID(data) then nextStep() end end)
end
-- MSP modes follow the order advertised by MSP_BOXIDS, not permanent IDs.
local function unsafe(data)
  if data[7]%2~=0 then return "ARMED" end
  local bit=fc.failsafe
  if not bit then return false end
  local index=floor(bit/8)
  if index>=4+data[16] then return "CHECK ARM" end
  local value=data[index<4 and 7+index or 13+index]
  if floor(value/2^(bit%8))%2~=0 then return "FAILSAFE" end
end
local function disarmed(data)
  local why=unsafe(data)
  if why then
    fc.blocked,fc.guard=getTime(),why
    return false
  end
  local d=fc.direct
  if d then
    local now=getTime()
    if not fc.failsafe or not d.started or now<d.started or now-d.started>75 then
      if d.started and now-d.started>75 and fc.reconnect() then return false end
      reject("Missing or late arm check")
      return false
    end
    d.checked,d.sampleStart=now,d.started
  end
  return true
end
local function acceptState(data,nextStep,expected,readOnly)
    local slot,battery,rates,count=pages.status(data)
    if not slot then
      fc.ready=false
      return reject("Invalid flight status")
    end
    if not disarmed(data) then return end
    if slot~=(expected or fc.slot) or rates~=fc.rateCount or data[14]~=fc.pidCount
        or battery~=fc.battery or count~=fc.batteryCount then
      fc.ready=false
      backupText="--"
      return reject("Active profiles changed")
    end
    local d=fc.direct
    if d and not readOnly then d.permit=true end
    nextStep(data)
    if d then d.permit=nil end
end
local function checkState(nextStep,expected)
  request(150,function(data) acceptState(data,nextStep,expected) end)
end
-- Fetch both samples in the same FC transaction for read-only navigation.
-- No 230 reply can authorize a write. Discovery and writes keep separate
-- samples. If the peer explicitly rejects 230, use the two ordinary GETs.
local function pageCheck(nextStep)
  local function separate()
    checkUID(function() checkState(nextStep) end)
  end
  if fc.singleReads then return separate() end
  request(230,function(data)
    if not data then
      fc.singleReads=true
      return separate()
    end
    if #data<38 or #data>56 or data[1]~=12 or data[14]~=#data-14 then
      fc.singleReads=true
      return reject("Invalid combined reply")
    end
    if matchesUID({table.unpack(data,2,13)}) then
      acceptState({table.unpack(data,15)},nextStep,nil,true)
    end
  end)
end
-- An uninterrupted connection needs one new ID and state pair per page.
-- Initial sync and recovery still require two disarm samples.
-- No cached record ever grants a permit to send a SET.
local function validateEntry(ready,warm)
  if warm then
    return pageCheck(function(data)
      if fc.direct then fc.direct.valid=true end
      ready(data)
    end)
  end
  checkUID(function() checkState(function(data)
    if not fc.direct then return ready(data) end
    fc.delay=fc.direct.checked+35
    fc.next=function() checkUID(function() checkState(function(fresh)
      fc.direct.valid=true
      ready(fresh)
    end) end) end
  end) end)
end
-- A slow read (especially OSD or PID_ADVANCED) occupies the only MSP
-- transaction slot. Refresh identity and the arm state before exposing
-- the result. Only a validated STATUS_EX reply renews the sample.
local function afterRead(nextStep)
  local d=fc.direct
  if d and d.valid and getTime()-d.checked>=50 then
    waitFor("Checking flight status")
    -- No editor, write or SD operation is available during the first
    -- read-only sync. Recheck the UID at its boundary, not on every row.
    if ui.progress then return checkState(function() nextStep() end) end
    if ui.opening then return pageCheck(function() nextStep() end) end
    return checkUID(function() checkState(function() nextStep() end) end)
  end
  nextStep()
end
local function readBands(fields,ready,firstRow)
  local band=fields[1]
  local labels,codes,rows={},{},{}
  band.choices,band.codes,band.rows=labels,codes,rows
  for v=1,band.max do labels[v],codes[v]="Band "..v,"#"..v end
  local function fetch(v)
    if v>band.max then
      for i=1,band.max do if not rows[i] then return ready() end end
      if fc.cache then
        fc.cache.bands={choices=labels,codes=codes,rows=rows,channels=fields[2].max}
      end
      return ready()
    end
    local function process(row)
      -- Some FC builds do not expose band names. Preserve access to
      -- the original indexed controls without guessing standard order.
      if not row then return ready() end
      local name,code=pages.bandInfo(row,v,fields[2].max)
      if name then labels[v],codes[v],rows[v]=name,code,row end
      if v==band.max then return fetch(v+1) end
      afterRead(function() fetch(v+1) end)
    end
    if firstRow and v==band.value then return process(firstRow) end
    waitFor("Reading VTX bands  "..v.." / "..band.max)
    request(137,process,nil,v)
  end
  fetch(1)
end
local function knownBands(fields)
  local b=fc.cache and fc.cache.bands
  local f=fields[1]
  if b and #b.rows==f.max and b.channels==fields[2].max then
    f.choices,f.codes,f.rows=b.choices,b.codes,b.rows
    return true
  end
end
-- The cache is only a preview. Never supply these records to the backup,
-- comparison before SET, or write/readback paths.
local function preload(ready)
  if fc.lock then return ready() end
  local cache={uid=fc.uid,slot=fc.slot}
  fc.cache=cache
  local ids={2,1,8,3,4,5,6}
  local function read(n)
    local id=ids[n]
    ui.progress=n
    if not id then
      waitFor("Checking aircraft")
      return pageCheck(function(data)
        cache[7]=data
        cache.verified=true
        ui.progress=nil
        ready(data)
      end)
    end
    -- The requested entry is read live immediately after the final check.
    if id==ui.pageId or id==8 and ui.pageId==1 then return read(n+1) end
    local p=pages[id]
    waitFor("Loading "..p.name)
    fc.optional=p.read
    request(p.read,function(raw)
      local fields=raw and p.decode(raw)
      if fields then cache[id]=raw end
      local function more() read(n+1) end
      if not ids[n+1] and not fields then return more() end
      afterRead(function()
        if id==6 and fields then readBands(fields,more) else more() end
      end)
    end)
  end
  read(1)
end
local function backupSlot(pair)
  return (pair or fc.slot)..(fc.battery and "B"..fc.battery or "")
end
local function updateBackup(pair)
  local state,rev,count,bad={},{},0,false
  for i=1,#slotNames do
    state[i],rev[i]=backup.state(fc.uid,fc.version,backupSlot(pair),i)
    if state[i]=="ready" then count=count+1 end
    if state[i]=="bad" then bad=true end
  end
  if not pair or pair==fc.slot then backupText=bad and "Check SD" or count.." / 5 saved" end
  return state,rev
end
local function showSlots()
  local s=ui.slots
  s.state,s.rev=updateBackup(s.pair)
  if not s.index then
    s.index=s.restore and 1 or 3
    local preferred=s.restore and "ready" or "empty"
    for i=s.index,5 do
      if s.state[i]==preferred then s.index=i break end
    end
  end
  ui.dialog=nil
  view("slots")
end
-- Browse profiles on the SD card without changing the aircraft. Keep the
-- active battery profile fixed: this tool cannot switch battery profiles.
function fc.browse(direction)
  local s=ui.slots
  local pid,rate=string.match(s.pair or fc.slot,"^P(%d)R(%d)$")
  local n=((tonumber(pid)-1)*fc.rateCount+tonumber(rate)-1+direction)%(fc.pidCount*fc.rateCount)
  s.pair="P"..(1+floor(n/fc.rateCount)).."R"..(1+n%fc.rateCount)
  s.index=nil
  showSlots()
end
local function sdFailure(why)
  updateBackup()
  local back=ui.fields and listing or ui.slots and showSlots or home
  alert("SD backup failed",{why,"No settings were sent.",
    "Check the SD card and free space.",
    ui.fields and "Your draft is still available." or "Check the selected slot before retrying."},back)
end
local function readFirmware(nextStep,verify)
  local function incompatible(reason)
    fc.ready,fc.cache,fc.uid,fc.slot,fc.version,fc.battery=false,nil,nil,nil,nil,nil
    ui.craftName,backupText=unnamed,"--"
    if verify then return reject("Firmware changed. Reconnect.") end
    fc.direct=nil
    alert("Unsupported firmware",{reason,VERSION.." supports MSP 1.46-1.49",
      "Check the FC version. No settings sent."})
  end
  request(1,function(api)
    if #api~=3 then return reject("Invalid MSP API reply") end
    if not pages.supported(api) then
      return incompatible("FC reports MSP API "..api[2].."."..api[3])
    end
    request(2,function(id)
      if #id~=4 or string.char(id[1],id[2],id[3],id[4])~="BTFL" then
        return incompatible("Betaflight required")
      end
      request(3,function(ver)
        local version=pages.firmware(api[3],ver)
        if not version or (verify and (version~=fc.version or api[3]~=pages.api)) then
          return incompatible("Check firmware for API 1."..api[3])
        end
        if api[3]==46 and tele.extended then return reject("Unexpected flight mode") end
        pages.api,fc.version=api[3],version
        nextStep()
      end)
    end)
  end)
end
local function identify(nextStep,expectedUID)
  fc.ready,fc.cache,fc.version,fc.uid,fc.slot,fc.battery=false,nil,nil,nil,nil,nil
  ui.craftName=unnamed
  fc.readOnly=nextStep
  waitFor("Checking Betaflight")
  readFirmware(function()
    request(160,function(data)
      fc.uid=getUID(data)
      if not fc.uid then return reject("Invalid aircraft ID") end
      if expectedUID and fc.uid~=expectedUID then return reject("Aircraft ID changed") end
      request(119,function(ids)
        if ids[1]~=0 then return reject("ARM flag unavailable") end
        fc.failsafe=nil
        for i,v in ipairs(ids) do
          if (v==0 and i~=1) or (v==27 and fc.failsafe) then
            return reject("Ambiguous flight flags")
          end
          if v==27 then fc.failsafe=i-1 end
        end
        if not fc.failsafe then return reject("Failsafe flag unavailable") end
        request(150,function(d)
          fc.slot,fc.battery,fc.rateCount,fc.batteryCount=pages.status(d)
          if not fc.slot then return reject("Unknown flight status") end
          fc.pidCount=d[14]
          if not disarmed(d) then return end
          local function ready()
            if fc.direct then fc.direct.valid=true end
            fc.ready=true
            if ui.pageId~=9 and ui.pageId~=10 then updateBackup() end
            preload(nextStep)
          end
          request(MSP_NAME,function(bytes)
            ui.craftName=readName(bytes)
            if not fc.direct then return ready() end
            fc.delay=fc.direct.checked+35
            fc.next=function() checkUID(function() checkState(ready) end) end
          end)
        end)
      end)
    end)
  end)
end
-- One bounded retry for a missing read-only status check. Never reuse
-- fc.next: even a GET can be the last step before an SD or FC write.
function fc.reconnect()
  local d,open,previous=fc.direct,fc.readOnly,ui.view
  if fc.recovering or fc.writing or fc.lock or fc.uncertain or fc.inFlight or fc.blocked
      or fc.sending or demo.active or (d and (d.after or d.done)) then return false end
  if not open and (not d or previous=="busy" or not d.valid) then return false end
  bus.reset(true)
  fc.pending,fc.next,fc.delay,fc.optional=nil,nil,nil,nil
  fc.direct=d and {} or nil
  fc.recovering=true
  ui.preview,ui.progress,ui.opening=nil,nil,nil
  waitFor("Reconnecting...")
  if not fc.ready then
    identify(open,fc.uid)
  else
    validateEntry(function(data)
      if not open then
        if ui.dialog then ui.dialog.option=1 end
        view(previous)
      elseif fc.cache and not fc.cache.verified then
        preload(open)
      else
        open(data)
      end
    end)
  end
  return true
end
-- A reflash can keep the same UID. Revalidate the version before a
-- snapshot, restore or write, without adding traffic to ordinary page opens.
local function verifySession(nextStep)
  readFirmware(function()
    checkUID(function() checkState(nextStep) end)
  end,true)
end
-- The first four records are required. Optional peripherals vary by build.
-- Restore slider calculations before raw gains, Rescue before Failsafe,
-- and the potentially disruptive VTX last.
local group={1,2,4,8,3,5,11,12,13,16,14,15,6}
local restoreOrder={3,1,2,4,8,5,11,12,13,16,14,15,6}
local function collect(cb,heading)
  local data,missing={},{}
  waitFor(heading or "Reading settings")
  local function read(i)
    local id=group[i]
    if not id then
      ui.readGroup=nil
      waitFor("Checking aircraft")
      return cb(data,missing)
    end
    local p=pages[id]
    local function more()
      if not data[p.read] then missing[#missing+1]=p.name end
      read(i+1)
    end
    if id==16 and (not data[32] or data[32][6]~=1) then return more() end
    ui.readGroup,dirty=i,true
    if i>4 then fc.optional=p.read end
    request(p.read,function(raw)
      local fields,err=p.decode(raw)
      if not fields then
        if i<=4 then return reject(err or "Invalid snapshot") end
        return more()
      end
      if id~=6 then data[p.read]=raw return more() end
      -- These are the exact rows referenced by the active config, not a
      -- presumed standard band order or an inferred numeric power level.
      request(137,function(row)
        if not row or not pages.bandInfo(row,raw[2],raw[14]) then return more() end
        fc.optional=138
        request(138,function(level)
          if level and #level==7 and level[1]==raw[4] and level[4]==3 then
            data[88],data[137],data[138]=raw,row,level
          end
          more()
        end,nil,raw[4])
      end,nil,raw[2])
    end)
  end
  read(1)
end
local function archived(live)
  -- Keep receiver pairing data off the card and out of any restore payload.
  local records={}
  for cmd,r in pairs(live) do
    records[cmd]=cmd==44 and {table.unpack(r,1,32)} or r
  end
  return records
end
local function coverage(missing)
  return (#group-#missing).." / "..#group.." setting groups saved"
end
local function snapshot(index,revision)
  collect(function(records,missing)
    checkUID(function()
      checkState(function()
        local slot=backupSlot()
        local ok,err=backup.save(fc.uid,fc.version,slot,archived(records),index,revision)
        if not ok then return sdFailure(err) end
        updateBackup()
        local lines={"Aircraft  "..string.sub(fc.uid,17).."    /    "..slot,coverage(missing),
          slotNames[index]..(demo.active and " saved until demo ends." or " saved on the SD card.")}
        if #missing>0 then
          lines[4]="Skipped: "..table.concat(missing,", ",1,math.min(3,#missing))
          if #missing>3 then lines[5]=table.concat(missing,", ",4) end
        end
        dialog("Backup verified",lines)
      end)
    end)
  end)
end
local function same(a,b)
  if not a or not b or #a~=#b then return false end
  for i=1,#a do if a[i]~=b[i] then return false end end
  return true
end
-- Render a locked copy only after checking the current UID and profiles.
-- All drawing fields are decoded again so a draft cannot mutate the cache.
local function preview(id)
  local c=fc.cache
  if not c or c.uid~=fc.uid or c.slot~=fc.slot or not c[id] then return end
  local fields=pages[id].decode(c[id])
  if not fields then return end
  if id==1 then
    local extra=c[8] and pages[8].decode(c[8])
    if not extra then return end
    for _,f in ipairs(extra) do fields[#fields+1]=f end
  elseif id==6 and not knownBands(fields) then return end
  ui.preview,ui.raw,ui.fields=true,c[id],remember(fields)
end
local function jobEntry(i,raw,fields,force)
  if not force and changed(fields)==0 then return end
  local p=pages[i]
  local bytes,err=p.encode(raw,fields)
  if not bytes then return nil,err or "Unsupported setting" end
  return {id=i,p=p,bytes=bytes,fields=fields,raw=raw}
end
local function afterSlot(item)
  if item.id~=7 then return fc.slot end
  return "P"..item.fields[1].value.."R"..item.fields[2].value
end
local function checkReadback(job,index)
  local item=job[index]
  if not item then
    if not fc.direct and not tele.recent then return reject("Flight status expired") end
    fc.writing=nil
    fc.uncertain=nil
    local reboot=false
    for _,j in ipairs(job) do if j.p.reboot then reboot=true end end
    if job[1].id==7 then
      fc.slot=afterSlot(job[#job])
      fc.cache={uid=fc.uid,slot=fc.slot,verified=true}
    end
    updateBackup()
    if demo.active then
      return dialog("Changes applied",{"Nova 5    /    "..fc.slot,
        "Saved to the virtual aircraft only.","Exiting Demo clears all practice data."})
    end
    dialog("Saved and checked",{"Aircraft  "..string.sub(fc.uid,17).."    /    "..fc.slot,
       "The FC returned the requested values.",
       job.switch and "Open Restore to review this profile." or
         reboot and "Power cycle the FC before use." or "Settings verified."})
    return
  end
  waitFor("Verifying "..item.p.name)
  local function verified(raw)
    local fields,err=item.p.decode(raw)
    if not fields then return reject(err) end
    -- One OSD reply covers every anchor in this job. Compare the packed
    -- position, visibility and preserved type bits for each SET.
    if item.id==5 then
      local cursor=index
      while job[cursor] and job[cursor].id==5 do
        local bytes=job[cursor].bytes
        local pos=11+2*bytes[1]
        if raw[pos]~=bytes[2] or raw[pos+1]~=bytes[3] then return reject("Mismatch: OSD") end
        cursor=cursor+1
      end
      if fc.cache then fc.cache[5]=raw end
      return checkReadback(job,cursor)
    end
    if item.id==15 then
      for i=33,#item.raw do
        if raw[i]~=item.raw[i] then return reject("Receiver ID changed") end
      end
    end
    for i,f in ipairs(item.fields) do
      if modified(f) and (not fields[i] or fields[i].name~=f.name or fields[i].value~=f.value
          or fields[i].xy~=f.xy or (f.xy and raw[f.pos+1]~=item.bytes[3])) then
        return reject("Mismatch: "..f.name)
      end
    end
    -- Symmetric commands must preserve the unedited bytes as well. Slider
    -- writes recompute filter values. OSD, VTX and profile SETs are partial.
    if item.id==16 then
      local pos=item.fields[1].pos
      if #raw~=#item.raw then return reject("Voltage meters changed") end
      for i,v in ipairs(item.raw) do
        if raw[i]~=(i==pos and item.bytes[2] or v) then return reject("Voltage meters changed") end
      end
    elseif item.id==1 or item.id==2 or item.id==4 or item.id==8 or item.id>=11 then
      for i,v in ipairs(item.bytes) do
        if raw[i]~=v then return reject("Unexpected "..item.p.name.." change") end
      end
    end
    local c=fc.cache
    if c then
      -- A profile switch invalidates all tuning data. Changes to the
      -- simplified sliders may also recompute PID and filter values.
      if item.id==7 then fc.cache=nil
      else
        if item.id==3 then c[1],c[4],c[8]=nil,nil,nil
        elseif item.id==1 or item.id==4 or item.id==8 then c[3]=nil end
        c[item.id]=raw
      end
    end
    checkReadback(job,index+1)
  end
  if item.id==7 then
    -- A two-profile selection was checked between SETs. Recheck both
    -- indices together using the final STATUS_EX, not the first target.
    return checkState(function() checkReadback(job,#job+1) end,afterSlot(job[#job]))
  end
  request(item.p.read,verified)
end
local function apply(job,reviewed)
  if fc.lock then return reject("Writes locked. Check FC.") end
  local before
  local function sendNext(i)
    local item=job[i]
    waitFor(item and ("Applying "..item.p.name) or "Saving to the FC")
    checkUID(function()
      checkState(function()
        if item then
          -- Exactly once per confirmed job, after all comparisons and safety
          -- checks. This also makes a restore reversible, even from Previous.
          if i==1 then
            if not recent(getTime()) then return reject("Flight status expired") end
            local records=archived(before)
            local ok,why=backup.protect(fc.uid,fc.version,backupSlot(),records,records)
            before=nil
            if not ok then return sdFailure(why) end
            -- SD I/O can block the radio. Recheck the UID, profiles and
            -- actual arm flags in both modes even if FM still says AIR*.
            return checkUID(function() checkState(function()
              request(item.p.write,function() sendNext(i+1) end,item.bytes)
            end) end)
          end
          request(item.p.write,function() sendNext(i+1) end,item.bytes)
        else
          request(250,function()
            waitFor("Waiting for the FC")
            fc.delay=getTime()+(demo.active and 0 or 150)
            fc.next=function()
              checkUID(function() checkState(function() checkReadback(job,1) end,afterSlot(job[#job])) end)
            end
          end,{})
        end
      end,i==1 and fc.slot or afterSlot(job[i-1]))
    end)
  end
  -- Re-read each edited page and check for concurrent edits before the first SET.
  local function preflight(i)
    local item=job[i]
    if item then
      local function validate(raw)
        if item.id~=7 and not same(raw,item.raw) then return reject("Values changed. Reload page.") end
        if item.id==6 then
          local band=item.fields[1]
          if item.band then
            return request(137,function(row)
              if not same(row,item.band) then return reject("VTX table changed. Reload.") end
              request(138,function(level)
                if not same(level,item.power) then return reject("VTX power table changed") end
                preflight(i+1)
              end,nil,item.fields[3].value)
            end,nil,band.value)
          end
          local expected=band.rows and band.rows[band.value]
          if expected then
            return request(137,function(row)
              if not same(row,expected) then return reject("VTX table changed. Reload.") end
              preflight(i+1)
            end,nil,band.value)
          end
        end
        if item.id==14 and item.bytes[8]==2 then
          -- BOXGPSRESCUE must be active on this build and craft. Never
          -- switch on GPS as a side effect of editing the loss procedure.
          return request(119,function(ids)
            local supported=false
            for _,v in ipairs(ids) do if v==46 then supported=true end end
            if not supported then return reject("GPS Rescue unavailable") end
            request(135,function(rescue)
              if not same(rescue,before[135]) or not pages[11].check(job.rescue or rescue) then
                return reject("Check GPS Rescue config")
              end
              preflight(i+1)
            end)
          end)
        end
        if item.p.validate then
          return request(item.p.validate,function(v)
            -- MSP 145 reports PID, gyro, D-term. SET 141 recalculates
            -- only enabled groups, so a manual group may be switched off.
            if #v~=3 or v[1]>1 or v[2]>1 or v[3]>1 then return reject("Invalid tuning status") end
            -- Restores explicitly reapply all three dependent records after
            -- the sliders. A normal slider edit still protects manual gains.
            if not job.reapply and ((item.bytes[1]~=0 and v[1]~=1) or (item.bytes[36]~=0 and v[2]~=1)
                or (item.bytes[18]~=0 and v[3]~=1)) then return reject("Manual tuning detected") end
            preflight(i+1)
          end)
        end
        preflight(i+1)
      end
      if item.id==7 then return checkState(validate) end
      if item.id==16 and (not before[32] or before[32][6]~=1 or
          not same(before[32],reviewed and reviewed[32] or ui.raw)) then
        return reject("Battery source changed")
      end
      if not before[item.p.read] then return reject("No backup: "..item.p.name) end
      return validate(before[item.p.read])
    end
    local pid,adv
    for _,j in ipairs(job) do
      if j.id==1 then pid=j.bytes elseif j.id==8 then adv=j.bytes end
    end
    if pid or adv then
      local ok,why=pages[1].checkD(pid or before[112],adv or before[94])
      if not ok then return reject(why) end
    end
    sendNext(1)
  end
  waitFor("Preparing automatic backup")
  verifySession(function()
    collect(function(records)
      -- The restore review covers every group, even an unchanged one.
      if reviewed then
        for cmd,bytes in pairs(reviewed) do
          if not same(records[cmd],bytes) then return reject("Values changed. Review again.") end
        end
      end
      before=records
      preflight(1)
    end,"Preparing backup")
  end)
end
local function benchHint()
  if demo.active then return "Practice only. No radio or SD writes." end
  return fc.direct and "MSP only. Props off. Keep ARM off." or "Remove props. Keep ARM off."
end
local function review()
  local job={}
  local function add(i,raw,fields)
    local entry,err=jobEntry(i,raw,fields)
    if entry then job[#job+1]=entry end
    return err
  end
  local err
  local id=ui.pageId
  if id==1 then
    local basic,adv={},{}
    for i=1,9 do basic[i]=ui.fields[i] end
    for i=10,#ui.fields do adv[i-9]=ui.fields[i] end
    err=add(1,ui.raw,basic) or add(8,ui.adv,adv)
  elseif id==13 and ui.fields[5] then
    err=add(13,ui.raw,{table.unpack(ui.fields,1,4)}) or add(16,ui.meter,{ui.fields[5]})
  else err=add(id,ui.raw,ui.fields) end
  if id==1 and not err then
    local pid,adv=ui.raw,ui.adv
    for _,item in ipairs(job) do
      if item.id==1 then pid=item.bytes else adv=item.bytes end
    end
    local ok,why=pages[1].checkD(pid,adv)
    if not ok then err=why end
  end
  if err or #job==0 then
    return alert("Check edits",{err or "Nothing changed.","No settings were sent.",
      "Review the highlighted edits and retry."},listing)
  end
  local msg={benchHint()}
  if id==13 then
    if fc.battery and job[1].id==13 then msg[#msg+1]="Cells and capacity: profile "..fc.battery end
    if job[#job].id==16 then
      msg[#msg+1]="VBAT Scale affects all profiles."
      msg[#msg+1]="Check voltage with a meter."
    end
  end
  if (id==11 or id==12) and pages.api>=47 then
    msg[#msg+1]="Shared autopilot values affect hold modes."
  end
  if demo.active then
    if id==3 then msg[#msg+1]="Demo does not recalculate gains." end
  elseif id==14 then msg[#msg+1]="Verify link loss behavior before flight."
  elseif id==15 then msg[#msg+1]="Verify all stick inputs before flight."
  elseif id==11 or id==12 then msg[#msg+1]="Verify Rescue settings before flight." end
  if id==6 and not demo.active then msg[#msg+1]="Video may cut out immediately." end
  if id==3 then
    if not demo.active then msg[#msg+1]="Sliders recalculate PID and filters." end
    msg[#msg+1]="Sliders and gains will be backed up."
  end
  summary(ui.fields,msg)
  dialog("Save "..pages[id].name.."?",msg,function() apply(job) end,demo.active and "Save in Demo" or "Save to FC",listing)
end
-- Build SET payloads with the same limits, locks and preservation rules as
-- an interactive edit. Stored packets are never forwarded as SET packets.
local function restoreItems(id,raw,old,job)
  local p=pages[id]
  if p.restore then return p.restore(raw,old) end
  if id==15 then
    if #old~=32 then return nil,"Invalid receiver backup" end
    for i=33,#raw do old[i]=raw[i] end
  end
  if #old~=#raw and id~=16 then return nil,"Incompatible "..p.name end
  local saved=p.decode(old)
  local edit=remember(p.decode(raw))
  if not saved or #saved~=#edit then return nil,"Incompatible "..p.name end
  if id==16 and edit[1].value~=saved[1].value then
    local a,b=edit[1].pos,saved[1].pos
    if raw[a+1]~=old[b+1] or raw[a+2]~=old[b+2] then
      return nil,"VBAT divider changed"
    end
  end
  if id==2 and saved[1].value~=edit[1].value then
    edit=p.switch(raw,edit,saved[1].value)
    if not edit then return nil,"Incompatible rate type" end
  end
  for k,f in ipairs(edit) do
    local goal=saved[k]
    if goal.name~=f.name then return nil,"Different "..f.name end
    if f.value~=goal.value and (not f.locked or not goal.locked) then
      if f.locked or goal.locked then return nil,"Incompatible "..f.name end
      f.value=goal.value
    end
  end
  -- SET 141 recalculates gains even when they matched during review.
  -- Reassert their reviewed values before the single EEPROM write.
  local force=job.reapply and (id==1 or id==8 or id==4)
  local entry,why=jobEntry(id,raw,edit,force)
  if why then return nil,why end
  if entry and id==3 then job.reapply=true end
  if entry and id==11 then job.rescue=entry.bytes end
  return {entry}
end
local function restore(index)
  local slot=backupSlot()
  local records,err=backup.load(fc.uid,fc.version,slot,index)
  if not records then return reject(err) end
  collect(function(current)
    local job,msg={},{benchHint(),"FC  "..string.sub(fc.uid,17).."    /    "..slot}
    local skipped={}
    for _,id in ipairs(restoreOrder) do
      local p=pages[id]
      local raw,old=current[p.read],records[p.read]
      if raw and old then
        -- Identical indices can refer to different channels or power
        -- levels if the FC table was edited outside this tool.
        if id==6 and ((raw[2]==old[2] and not same(records[137],current[137]))
            or (raw[4]==old[4] and not same(records[138],current[138]))) then
          return reject("VTX table changed. Reload.")
        end
        local items,why=restoreItems(id,raw,old,job)
        if not items then return reject(why) end
        if #items>0 then
          if id==6 then
            local item=items[1]
            item.band,item.power=records[137],records[138]
            if not item.band or not item.power then return reject("Missing VTX table") end
            msg[#msg+1]="Video may cut out immediately."
          elseif id==3 then msg[#msg+1]="Reapply PID and filters after sliders."
          elseif id==16 then msg[#msg+1]="Scale affects all battery profiles."
          elseif id==14 then msg[#msg+1]="Verify link loss behavior before flight."
          elseif id==15 then msg[#msg+1]="Verify all stick inputs before flight."
          elseif id==11 or id==12 then msg[#msg+1]="Check Rescue and hold settings." end
          local count=id==5 and #items or changed(items[1].fields)
          if count>0 then
            msg[#msg+1]=p.name.."   /   "..count..(count==1 and " change" or " changes")
          end
          for _,item in ipairs(items) do
            job[#job+1]=item
            summary(item.fields,msg)
          end
        end
      elseif id==1 or id==2 or id==4 or id==8 then return reject("Incomplete backup")
      elseif old or raw then
        skipped[#skipped+1]="Skip "..p.name..(old and " (unavailable)" or " (not saved)")
      end
    end
    afterRead(function()
      if #job==0 then
        if #skipped>0 then
          return alert("Some settings unavailable",{"No changes sent.",skipped[1],
            "Check device and saved groups."},showSlots)
        end
        return dialog("Already matched",{"No changes needed.","The FC matches "..slotNames[index].."."},nil,nil,showSlots)
      end
      for _,s in ipairs(skipped) do msg[#msg+1]=s end
      msg[#msg+1]="Current settings will become Previous."
      dialog("Restore "..slotNames[index].."?",msg,function() apply(job,current) end,"Restore",showSlots)
    end)
  end)
end
-- Profile selection changes the basis for every subsequent comparison.
-- Show that change separately. Never write an inactive profile's settings
-- to the active one or resume a restore automatically across a switch.
local function switchPair(pair,index,status)
  local key=backupSlot(pair)
  if not backup.load(fc.uid,fc.version,key,index) then return reject("Invalid backup file") end
  local pid,rate=string.match(pair,"^P(%d)R(%d)$")
  local job={switch=true}
  local lines={benchHint(),slotNames[index].."   /   "..backupSlot().." > "..key}
  for i,target in ipairs({tonumber(pid),tonumber(rate)}) do
    local fields=remember(pages[7].decode(status))
    if fields[i].value~=target then
      fields[i].value=target
      local entry,why=jobEntry(7,status,fields)
      if not entry then return reject(why) end
      job[#job+1]=entry
      summary(fields,lines)
      status={table.unpack(status)}
      status[i==1 and 11 or 15]=target-1
    end
  end
  if #job==0 then return showSlots() end
  lines[#lines+1]="Switch only. Reopen Restore to apply."
  dialog("Switch profiles?",lines,function() apply(job) end,"Switch",showSlots)
end
function fc.chooseSlot(i)
  local s=ui.slots
  local state=s.state[i]
  if s.restore then
    if state~="ready" then
      local hint=i<3 and "Created automatically before saving." or "Use Back up to save a snapshot."
      if state=="bad" then
        return alert(slotNames[i].." unavailable",{"Backup verification failed.",
          "No settings were sent.","Check the SD card and backup files."},showSlots)
      end
      return dialog(slotNames[i].." is empty",{hint},nil,nil,showSlots)
    end
    waitFor("Checking aircraft")
    if s.pair and s.pair~=fc.slot then
      return verifySession(function(status) switchPair(s.pair,i,status) end)
    end
    return verifySession(function() restore(i) end)
  end
  if i<3 or i>5 then return end
  local replace=state~="empty"
  local lines={"Aircraft  "..string.sub(fc.uid,17).."    /    "..backupSlot(),
    "All available settings on this profile",
    demo.active and (replace and "Replace this demo backup." or "Temporary backup for this demo.")
      or replace and "This replaces the selected SD backup." or "Save current FC settings to this slot.",
    "Original and Previous stay unchanged."}
  dialog((replace and "Replace " or "Save to ")..slotNames[i].."?",lines,function()
    waitFor("Checking aircraft")
    verifySession(function() snapshot(i,s.rev[i]) end)
  end,replace and "Replace" or "Back up",showSlots)
end
function fc.open(slot)
  local i=menu[slot][3]
  if slot<=10 then focus=slot else ui.more=slot end
  if i==0 then return view("status") end
  if fc.lock then
    return alert("Settings locked",{"A previous write could not be verified.",
      "Check the FC in Configurator.","Close this tool before trying again."})
  end
  if not tele.safe then
    if not fc.cold or fc.blocked or tele.state~="NO FM" or tele.seenFM then
      if tele.state=="NO FM" and tele.seenFM then
        return dialog("Flight mode expired",{"Settings locked. No request sent.",
          "Check the FM sensor in Telemetry.",
          "Wait for fresh disarmed data."})
      end
      return dialog(tele.state=="DISARMED" and "Checking flight mode" or "Aircraft offline",
        {"Connect the aircraft to open "..title[slot]..".",
        "Check receiver power and the CRSF link.",
        "Status shows the connection details.",
        "Hold ENT for themes and your logo."})
    end
    fc.attempted,fc.direct=true,{}
  end
  ui.pageId=i
  local function openReady(statusData)
    if i==9 or i==10 then
      ui.opening=nil
      ui.slots={restore=i==10}
      return showSlots()
    end
    local p=pages[i]
    ui.opening=true
    waitFor("Reading "..p.name)
    preview(i)
    local function loaded(data)
      local fields,err=p.decode(data)
      if not fields or #fields==0 then return reject(err or "Page unavailable") end
      local function ready()
        afterRead(function()
          local c=fc.cache
          if c and c.uid==fc.uid and c.slot==fc.slot then
            if not same(c[i],data) then c[i]=data end
            if i==1 and not same(c[8],ui.adv) then c[8]=ui.adv end
          end
          ui.preview,ui.groups,ui.targets,ui.opening=nil,nil,nil,nil
          ui.raw,ui.fields,ui.index,ui.first=data,remember(fields),1,1
          listing()
        end)
      end
      if i==6 then
        if not knownBands(fields) then return readBands(fields,ready) end
        local f=fields[1]
        return request(137,function(row)
          if same(row,f.rows[f.value]) then return ready() end
          fc.cache.bands=nil
          readBands(fields,ready,row)
        end,nil,f.value)
      end
      if i==13 and data[6]==1 then
        -- Optional ADC calibration only on Battery. An unsupported meter
        -- never blocks the four independent battery profile settings.
        fc.optional=56
        return request(56,function(raw)
          local extra=raw and pages[16].decode(raw)
          if extra then ui.meter,fields[5]=raw,extra[1] end
          ready()
        end)
      end
      if i~=1 then return ready() end
      -- The FC keeps FF and D min in PID_ADVANCED, separate from P/I/D.
      request(94,function(advanced)
        local extra,reason=pages[8].decode(advanced)
        if not extra then return reject(reason) end
        ui.adv=advanced
        for k=1,#extra do fields[#fields+1]=extra[k] end
        ready()
      end)
    end
    -- The validated STATUS_EX already contains both active profiles.
    if i==7 then return loaded(statusData) end
    request(p.read,loaded)
  end
  if fc.ready then
    fc.readOnly=openReady
    waitFor("Checking aircraft")
    local c=fc.cache
    ui.opening=c and c.verified and c.uid==fc.uid and c.slot==fc.slot
    validateEntry(openReady,ui.opening)
  else identify(openReady) end
end
function fc.reset(keepReply)
  bus.reset(keepReply)
  ui.more=nil
  fc.cache,fc.optional,fc.failsafe=nil,nil,nil
  fc.singleReads=nil
  fc.direct,fc.sending=nil,nil
  if fc.writing then fc.uncertain,fc.lock=true,true end
  fc.ready,fc.pending,fc.next,fc.writing,fc.delay=false,nil,nil,nil,nil
  fc.uid,fc.slot,fc.version,fc.battery=nil,nil,nil,nil
  fc.pidCount,fc.rateCount,fc.batteryCount=nil,nil,nil
  backupText="--"
  home()
end
-- A demo session owns its draft, appearance and simulated backups. Clear
-- its continuations before reconnecting the real transport on exit.
function fc.launchDemo(a)
  if demo.active or fc.writing or fc.lock or fc.uncertain or fc.inFlight then
    return alert("Demo unavailable",{"Finish the current FC check first."})
  end
  local selected,mark=a.style,a.letter
  fc.reset()
  demo.start()
  demo.style,demo.letter,demo.api=style,letter,pages.api
  demo.linked=sensors.state~="NO LINK"
  style,letter,palettes=selected,mark,{}
  bus,backup=demo.bus,demo.backup
  tele={state="DISARMED",safe=true,recent=true,hasFM=true,fm="AIR*",mode="AIR",
    v=16.4,lq=99,rssi=-58,mw=100,amps=1.2,mah=47,alt=0,sats=14,speed=0}
  fc.cold,fc.attempted,fc.linkSince=nil,nil,nil
  ui.craftName,focus="Nova 5",1
  identify(home)
end
function fc.stopDemo()
  if not demo.active then return end
  fc.writing=nil
  fc.reset()
  style,letter,pages.api,palettes=demo.style,demo.letter,demo.api,{}
  demo.stop()
  bus,backup,tele=radioBus,radioBackup,sensors
  fc.cold,fc.attempted,fc.linkSince=true,nil,nil
  fc.lock,fc.uncertain,fc.guard,fc.blocked,fc.inFlight=nil,nil,nil,nil,nil
  ui.craftName,ui.held,focus=unnamed,nil,1
end
function fc.leaveDemo()
  if not demo.active then return end
  local fromDesign=ui.view=="design"
  dialog("Exit Demo?",{"Nova 5   /   Virtual aircraft",
    "Demo settings and backups will be cleared.",
    "Your aircraft and SD backups stay unchanged."},fc.stopDemo,"Exit Demo",
    fromDesign and function() ui.dialog=nil view("design") end or home)
end
-- Start one GET in the same frame as the input or preceding response.
-- Never push a SET early or drain a second response in this frame.
function fc.startRead()
  if not fc.pending or fc.sending or fc.writing or fc.delay then return end
  local failed,_,why=bus.tick(getTime())
  if failed then return reject(why or "Unexpected reply") end
  if fc.direct and (fc.pending==150 or fc.pending==230) then fc.direct.started=bus.sentAt() end
end
local function flightLock()
  fc.cold=nil
  if ui.view~="flight" then
    fc.reset()
    view("flight")
  end
end
function fc.tick(now)
  local state=tele.state
  local d=fc.direct
  if state=="NO LINK" then
    fc.attempted,fc.linkSince=nil,nil
    ui.craftName=unnamed
    -- A lost radio link ends the session even on a quick battery swap.
    -- Never treat a known flight, failsafe or uncertain write as bench use.
    if fc.inFlight or fc.lock or fc.uncertain or fc.blocked or fc.writing then
      return flightLock()
    end
    if not fc.cold or d or fc.ready or fc.pending or (ui.dialog and ui.dialog.fcCheck) then
      fc.cold,focus=true,1
      fc.reset()
    end
    return
  end
  if state=="ARMED" or state=="FAILSAFE" or state=="UNKNOWN" or fc.blocked then fc.inFlight=true
  elseif tele.safe then fc.inFlight=nil end
  if not d and (state=="NO FM" and not fc.ready or state=="UNKNOWN") then
    ui.craftName=unnamed
  end
  if fc.blocked and now-fc.blocked>=250 then fc.blocked,fc.guard=nil,nil end
  if fc.blocked or state=="ARMED" or state=="FAILSAFE" or state=="UNKNOWN" then
    return flightLock()
  end
  if tele.extended and fc.version and pages.api==46 then return flightLock() end
  if d then
    if state~="NO FM" or tele.seenFM then return flightLock() end
    if d.done then return end
    if d.valid and ui.view~="busy" then
      if now<d.checked then return reject("Clock changed") end
      -- Even a poll waiting in the TX queue cannot extend the idle limit.
      if now-d.checked>135 then
        if not fc.reconnect() then reject("No fresh arm status") end
        return
      end
      if not fc.pending and now-d.checked>=50 then
        checkState(function()
          local resume=d.after
          d.poll,d.after=nil,nil
          if resume then resume() end
        end)
        d.poll=true
      end
    end
  elseif fc.cold then
    -- The first home is local. Do not interrupt a logo/theme edit or a
    -- local message when the aircraft connects in the background.
    if state=="NO FM" and not tele.hasFM and not tele.seenFM and not fc.attempted
        and not fc.ready and not fc.inFlight and not fc.lock and not fc.uncertain then
      fc.linkSince=fc.linkSince or now
      if ui.view=="home" and now-fc.linkSince>=50 then
        fc.attempted,fc.direct=true,{}
        identify(home)
        return fc.startRead()
      end
      return
    end
    fc.linkSince=nil
    if not tele.safe or ui.view~="home" then return end
    fc.cold=nil
    focus=1
    identify(home)
    return fc.startRead()
  elseif not tele.safe then
    return flightLock()
  end
  if ui.view=="flight" then
    focus=1
    if fc.uncertain then
      fc.uncertain=nil
      return alert("Interrupted write",{"FC settings may be partially changed.",
        "Check in Configurator before use.","Writes locked until this tool closes."})
    end
    identify(home)
    return fc.startRead()
  end
  -- Require a fresh disarm sample for every outgoing fragment. Once the
  -- entire packet is queued, only wait for its ACK. The bus still enforces
  -- its timeout. Every subsequent SET needs a new UID and STATUS_EX.
  if fc.sending and not recent(now) then return reject("Flight status expired") end
  if fc.delay then
    if now>=fc.delay then
      -- A brief FM gap during flash programming must not abort the quiet
      -- period. A lost link, expired mode or ARM still locks above.
      if fc.writing and not d and not tele.recent then return end
      local done=fc.next
      fc.delay,fc.next=nil,nil
      done()
      fc.startRead()
    end
    return
  end
  local cmd,data,err,old,late=bus.tick(now)
  if fc.sending then
    if not fc.writing and (demo.active or bus.writeStarted()) then
      fc.writing,dirty=true,true
    end
    if cmd or bus.sentAt() then fc.sending=nil end
  end
  if fc.recovering and late and (old==150 or old==230) then
    if old==230 then
      if late[1]~=12 or late[14]~=#late-14 then return reject("Invalid combined reply") end
      if not matchesUID({table.unpack(late,2,13)}) then return end
      late={table.unpack(late,15)}
    end
    if not pages.status(late) then return reject("Invalid flight status") end
    local why=unsafe(late)
    if why then
      fc.blocked,fc.guard=now,why
      return flightLock()
    end
  end
  if d and (fc.pending==150 or fc.pending==230) and not d.started then d.started=bus.sentAt() end
  -- Process any arriving ARM or FAILSAFE indication first, including late
  -- replies. If still waiting, drain the old GET before the new UID check.
  if not cmd and d and d.started and now-d.started>75 and (d.poll or fc.readOnly)
      and not fc.recovering then
    if not fc.reconnect() then reject("No fresh arm status") end
    return
  end
  if cmd then
    local cb=fc.next
    -- Discovery and optional peripheral reads can be unavailable. An
    -- edited group must still exist at preflight before any write.
    local optional=cmd==fc.optional or cmd==MSP_NAME or cmd==137 or cmd==230 and err=="FC rejected"
    if cmd==230 and not data then fc.singleReads=true end
    fc.optional=nil
    if not data and cmd==fc.pending and (err=="MSP timeout" or err=="Incomplete MSP reply")
        and (cmd==150 or cmd==230 or cmd==160 or not fc.ready and
          (cmd==1 or cmd==2 or cmd==3 or cmd==119))
        and fc.reconnect() then return end
    if not data and err=="FC rejected" and ui.pageId and ui.pageId>=11
        and cmd==fc.pending and cmd==pages[ui.pageId].read and not fc.writing and ui.opening then
      fc.next,fc.pending,ui.opening,ui.preview=nil,nil,nil,nil
      if d then d.done=true end
      return alert("Feature unavailable",{pages[ui.pageId].name.." not supported",
        VERSION.."   /   MSP "..cmd,"No settings sent.","Check the FC firmware options."})
    end
    if (not data and not optional) or cmd~=fc.pending or not cb then return reject(err or "Unexpected reply") end
    fc.next,fc.pending,fc.reply=nil,nil,cmd
    cb(data)
    fc.reply=nil
    if d and ui.view=="dialog" and not ui.dialog.go and ui.dialog.back==home then
      d.done=true
    end
    if fc.blocked then return flightLock() end
    fc.startRead()
  end
end

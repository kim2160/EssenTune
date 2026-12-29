-- Non-blocking MSP controller. All configuration writes are initiated from
-- the review dialog. Never queue writes for a later disarm or reconnection.
local fc={}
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
  ui.view,dirty=v,true
end
local function home()
  ui.pageId=nil
  ui.appearance,ui.slots=nil,nil
  ui.adv,ui.layout,ui.groups,ui.targets=nil,nil,nil,nil
  ui.fields,ui.raw,ui.dialog,ui.edit,ui.index,ui.job=nil,nil,nil,nil,nil,nil
  view("home")
end
local function dialog(titleText,lines,action,yes,back)
  ui.dialog={title=titleText,lines=lines,go=action,yes=yes or "OK",back=back or home,option=1,page=1}
  view("dialog")
end
local function alert(titleText,lines,back)
  dialog(titleText,lines,nil,nil,back)
  ui.dialog.alert=true
end
local function listing()
  ui.dialog,ui.edit=nil,nil
  view("list")
end
local function waitFor(text)
  ui.note=text
  view("busy")
end
local function valueText(f,n)
  local v=n or f.value
  if f.choices and f.choices[v] then return tostring(f.choices[v]) end
  local k=f.scale or 1
  local format=k==1000 and "%.3f" or k==100 and "%.2f" or k==10 and "%.1f" or "%g"
  return string.format(format,v/k)..(f.unit and " "..f.unit or "")
end
local function changed(fields)
  local n=0
  for _,f in ipairs(fields) do if f.value~=f.start then n=n+1 end end
  return n
end
local function remember(fields)
  for _,f in ipairs(fields) do f.start=f.value end
  return fields
end
local function summary(fields,lines)
  for _,f in ipairs(fields) do
    if f.value~=f.start then
      lines[#lines+1]={f.name,valueText(f,f.start),valueText(f)}
    end
  end
end
local function reject(reason)
  bus.reset()
  fc.next,fc.delay,fc.pending=nil,nil,nil
  local warn=fc.writing
  fc.writing=nil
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
  alert("Action stopped",{reason or "Missing response","No settings were sent.",hint})
end
local function request(cmd,cb,payload)
  if not tele.safe or (payload and not tele.recent) then return reject("Flight status expired") end
  if not bus.send(cmd,payload) then return reject("MSP request unavailable") end
  if payload then fc.writing=true end
  fc.next,fc.pending=cb,cmd
end
local function getUID(data)
  if #data~=12 then return end
  local uid=""
  for _,n in ipairs(data) do uid=uid..string.format("%02X",n) end
  if not string.match(uid,"^0+$") and not string.match(uid,"^F+$") then return uid end
end
local function checkUID(nextStep)
  request(160,function(data)
    if getUID(data)~=fc.uid then
      fc.ready=false
      ui.craftName=unnamed
      backupText="--"
      return reject("Aircraft ID changed")
    end
    nextStep()
  end)
end
local function status(data)
  if #data<24 or data[16]>15 or #data~=24+data[16] or data[14]<1 or data[14]>4 or data[11]>=data[14] or data[15]>=4 then return end
  return "P"..(data[11]+1).."R"..(data[15]+1)
end
-- MSP modes follow the order advertised by MSP_BOXIDS, not permanent IDs.
local function unsafe(data)
  if data[7]%2~=0 then return true end
  local bit=fc.failsafe
  if not bit then return false end
  local index=floor(bit/8)
  if index>=4+data[16] then return true end
  local value=data[index<4 and 7+index or 13+index]
  return floor(value/2^(bit%8))%2~=0
end
local function checkState(nextStep,expected)
  request(150,function(data)
    if not status(data) or unsafe(data) then
      fc.blocked=getTime()
      return
    end
    if status(data)~=(expected or fc.slot) then
      fc.ready=false
      backupText="--"
      return reject("Active profiles changed")
    end
    nextStep(data)
  end)
end
local function updateBackup()
  local state,rev,count,bad={},{},0,false
  for i=1,#slotNames do
    state[i],rev[i]=backup.state(fc.uid,fc.version,fc.slot,i)
    if state[i]=="ready" then count=count+1 end
    if state[i]=="bad" then bad=true end
  end
  backupText=bad and "Check SD" or count.." / 5 saved"
  return state,rev
end
local function showSlots()
  local s=ui.slots
  s.state,s.rev=updateBackup()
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
local function sdFailure(why)
  updateBackup()
  local back=ui.fields and listing or ui.slots and showSlots or home
  alert("SD backup failed",{why,"No settings were sent.",
    "Check the SD card and free space.",
    ui.fields and "Your draft is still available." or "Check the selected slot before retrying."},back)
end
local function identify(nextStep)
  fc.ready=false
  ui.craftName=unnamed
  waitFor("Checking Betaflight")
  request(1,function(api)
    if #api~=3 or api[2]~=1 or api[3]~=46 then return reject("Requires MSP API 1.46") end
    request(2,function(id)
      if #id~=4 or string.char(id[1],id[2],id[3],id[4])~="BTFL" then return reject("Betaflight required") end
      request(3,function(ver)
        if #ver~=3 or ver[1]~=4 or ver[2]~=5 then return reject("Requires Betaflight 4.5.x") end
        fc.version="4.5."..ver[3]
        request(160,function(data)
          fc.uid=getUID(data)
          if not fc.uid then return reject("Invalid aircraft ID") end
          request(119,function(ids)
            if ids[1]~=0 then return reject("ARM flag unavailable") end
            fc.failsafe=nil
            for i,v in ipairs(ids) do if v==27 then fc.failsafe=i-1 end end
            request(150,function(d)
              fc.slot=status(d)
              if not fc.slot then return reject("Unknown flight status") end
              if unsafe(d) then fc.blocked=getTime() return end
              request(MSP_NAME,function(bytes)
                ui.craftName=readName(bytes)
                fc.ready=true
                updateBackup()
                nextStep()
              end)
            end)
          end)
        end)
      end)
    end)
  end)
end
-- Only settings with independently reproducible round trips are included.
-- Do not restore profiles, VTX, OSD or sliders as a side effect of this set.
local group={1,2,4,8}
local function collect(ids,cb)
  local data={}
  local function read(i)
    if not ids[i] then return cb(data) end
    local page=pages[ids[i]]
    waitFor("Reading "..page.name)
    request(page.read,function(raw)
      local fields,err=page.decode(raw)
      if not fields then return reject(err) end
      data[page.read]=raw
      read(i+1)
    end)
  end
  read(1)
end
local function snapshot(index,revision)
  collect(group,function(records)
    checkUID(function()
      checkState(function()
        local ok,err=backup.save(fc.uid,fc.version,fc.slot,records,index,revision)
        if not ok then return sdFailure(err) end
        updateBackup()
        dialog("Backup verified",{"Aircraft  "..string.sub(fc.uid,17).."    /    "..fc.slot,
          "PIDs, rates, filters and advanced PID",slotNames[index].." saved on the SD card."})
      end)
    end)
  end)
end
local function same(a,b)
  if not a or not b or #a~=#b then return false end
  for i=1,#a do if a[i]~=b[i] then return false end end
  return true
end
local function jobEntry(i,raw,fields)
  if changed(fields)==0 then return end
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
    fc.writing=nil
    fc.uncertain=nil
    local reboot=false
    for _,j in ipairs(job) do if j.p.reboot then reboot=true end end
    if job[1].id==7 then
      fc.slot=afterSlot(job[1])
    end
    updateBackup()
    dialog("Saved and checked",{"Aircraft  "..string.sub(fc.uid,17).."    /    "..fc.slot,
       "The FC returned the requested values.",
       reboot and "Power cycle the FC before use." or "Settings verified."})
    return
  end
  waitFor("Verifying "..item.p.name)
  request(item.p.read,function(raw)
    local fields,err=item.p.decode(raw)
    if not fields then return reject(err) end
    for i,f in ipairs(item.fields) do
      if f.value~=f.start and (not fields[i] or fields[i].name~=f.name or fields[i].value~=f.value) then
        return reject("Mismatch: "..f.name)
      end
    end
    checkReadback(job,index+1)
  end)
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
            if not tele.recent then return reject("Flight status expired") end
            local ok,why=backup.protect(fc.uid,fc.version,fc.slot,before)
            before=nil
            if not ok then return sdFailure(why) end
          end
          request(item.p.write,function() sendNext(i+1) end,item.bytes)
        else
          request(250,function()
            fc.delay=getTime()+150
            fc.next=function()
              checkUID(function() checkState(function() checkReadback(job,1) end,afterSlot(job[1])) end)
            end
          end,{})
        end
      end,item and fc.slot or afterSlot(job[1]))
    end)
  end
  -- Re-read each edited page and check for concurrent edits before the first SET.
  local function preflight(i)
    local item=job[i]
    if item then
      local function validate(raw)
        if item.id~=7 and not same(raw,item.raw) then return reject("Values changed. Reload page.") end
        if item.p.validate then
          return request(item.p.validate,function(v)
            if v[1]~=1 or v[2]~=1 or v[3]~=1 then return reject("Manual tuning detected") end
            preflight(i+1)
          end)
        end
        preflight(i+1)
      end
      if before[item.p.read] then return validate(before[item.p.read]) end
      return request(item.p.read,validate)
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
  checkUID(function()
    checkState(function()
      collect(group,function(records)
        -- A restore review covers all four groups, including those that
        -- happened to match when its comparison was drawn.
        if reviewed then
          for cmd,bytes in pairs(reviewed) do
            if not same(records[cmd],bytes) then return reject("Values changed. Review again.") end
          end
        end
        before=records
        preflight(1)
      end)
    end)
  end)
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
  local msg={"Remove props. Keep ARM off."}
  if id==6 then msg[#msg+1]="Video may cut out immediately." end
  if id==3 then
    msg[#msg+1]="Sliders recalculate PID and filters."
    msg[#msg+1]="Slider positions are not backed up."
  elseif id==5 or id==6 or id==7 then
    msg[#msg+1]="Backup covers tuning values only."
  end
  summary(ui.fields,msg)
  dialog("Save "..pages[id].name.."?",msg,function() apply(job) end,"Save to FC",listing)
end
local function restore(index)
  local records,err=backup.load(fc.uid,fc.version,fc.slot,index)
  if not records then return reject(err) end
  collect(group,function(current)
    local job,msg={},{"Remove props. Keep ARM off.","FC  "..string.sub(fc.uid,17).."    /    "..fc.slot}
    for _,id in ipairs(group) do
      local p=pages[id]
      local raw=current[p.read]
      local old=records[p.read]
      if not old or #old~=#raw then return reject("Incomplete backup") end
      local saved=p.decode(old)
      local edit=remember(p.decode(raw))
      if not saved or #saved~=#edit then return reject("Incompatible backup") end
      for k,f in ipairs(edit) do
        local goal=saved[k]
        if goal.name~=f.name or (f.locked and f.value~=goal.value) then return reject("Different "..f.name) end
        if not f.locked then f.value=goal.value end
      end
      local entry,why=jobEntry(id,raw,edit)
      if why then return reject(why) end
      if entry then
        job[#job+1]=entry
        msg[#msg+1]=p.name.."   /   "..changed(edit)..(changed(edit)==1 and " change" or " changes")
        summary(edit,msg)
      end
    end
    if #job==0 then return dialog("Already matched",{"No changes needed.","The FC matches "..slotNames[index].."."},nil,nil,showSlots) end
    msg[#msg+1]="Current tuning will become Previous."
    dialog("Restore "..slotNames[index].."?",msg,function() apply(job,current) end,"Restore",showSlots)
  end)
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
    return checkUID(function() checkState(function() restore(i) end) end)
  end
  if i<3 or i>5 then return end
  local replace=state~="empty"
  local lines={"Aircraft  "..string.sub(fc.uid,17).."    /    "..fc.slot,
    "PIDs, rates, filters and advanced PID",
    replace and "This replaces the selected SD backup." or "Save current FC settings to this slot.",
    "Original and Previous stay unchanged."}
  dialog((replace and "Replace " or "Save to ")..slotNames[i].."?",lines,function()
    waitFor("Checking aircraft")
    checkUID(function() checkState(function() snapshot(i,s.rev[i]) end) end)
  end,replace and "Replace" or "Back up",showSlots)
end
function fc.open(slot)
  local i=menu[slot][3]
  focus=slot
  if i==0 then return view("status") end
  if fc.lock then
    return alert("Settings locked",{"A previous write could not be verified.",
      "Check the FC in Configurator.","Close this tool before trying again."})
  end
  ui.pageId=i
  local function openReady()
    if i==9 or i==10 then
      ui.slots={restore=i==10}
      return showSlots()
    end
    local p=pages[i]
    waitFor("Reading "..p.name)
    request(p.read,function(data)
      local fields,err=p.decode(data)
      if not fields or #fields==0 then return reject(err or "Page unavailable") end
      local function ready()
        ui.raw,ui.fields,ui.index,ui.first=data,remember(fields),1,1
        listing()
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
    end)
  end
  if fc.ready then
    waitFor("Checking aircraft")
    checkUID(function() checkState(openReady) end)
  else identify(openReady) end
end
function fc.reset()
  bus.reset()
  if fc.writing then fc.uncertain,fc.lock=true,true end
  fc.ready,fc.pending,fc.next,fc.writing,fc.delay=false,nil,nil,nil,nil
  fc.uid,fc.slot=nil,nil
  backupText="--"
  home()
end
function fc.tick(now)
  if tele.state=="NO LINK" or tele.state=="NO FM" or tele.state=="UNKNOWN" then
    ui.craftName=unnamed
  end
  if fc.blocked and now-fc.blocked>=250 then fc.blocked=nil end
  if not tele.safe or fc.blocked then
    if ui.view~="flight" then fc.reset() view("flight") end
    return
  end
  if ui.view=="flight" then
    focus=1
    if fc.uncertain then
      fc.uncertain=nil
      return alert("Interrupted write",{"FC settings may be partially changed.",
        "Check in Configurator before use.","Writes locked until this tool closes."})
    end
    return identify(home)
  end
  if fc.writing and not tele.recent then return reject("Flight status expired") end
  if fc.delay then
    if now>=fc.delay then
      local done=fc.next
      fc.delay,fc.next=nil,nil
      done()
    end
    return
  end
  local cmd,data,err=bus.tick(now)
  if cmd then
    local cb=fc.next
    -- A missing display name never substitutes for a required identity or safety check.
    if (not data and cmd~=MSP_NAME) or cmd~=fc.pending or not cb then return reject(err or "Unexpected reply") end
    fc.next,fc.pending=nil,nil
    cb(data)
    if fc.blocked then fc.reset() view("flight") end
  end
end

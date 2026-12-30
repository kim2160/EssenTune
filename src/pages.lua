-- Betaflight MSP API 1.46-1.49, one-based offsets in src/main/msp/msp.c.
-- Compare tags 4.5.1, 2025.12.5, 2026.6.2 and 2026.12.2. Controls are
-- a subset of betaflight-tx-lua-scripts/1.8.0 src/SCRIPTS/BF/PAGES.
local pages = {api=46}
do
  local floor = math.floor
  local axes = {"Roll", "Pitch", "Yaw"}
  local toggle = {[0]="Off","On"}
  local function uint(n,max)
    return type(n)=="number" and n>=0 and n<=max and n%1==0
  end
  local function bytes(raw,size)
    if type(raw)~="table" or (size and #raw~=size) or #raw>320 then return false end
    for i=1,#raw do if not uint(raw[i],255) then return false end end
    return true
  end
  local function u16(r,i) return r[i]+256*r[i+1] end

  -- A session selects its formats only after a matching API, variant and
  -- FC version. Never select by payload length or interpolate newer versions.
  local families={[46]={4,5},[47]={25,12},[48]={26,6},[49]={26,12}}
  function pages.supported(api)
    return bytes(api,3) and api[1]==0 and api[2]==1 and families[api[3]]~=nil
  end
  function pages.firmware(minor,r)
    local pair=families[minor]
    if not pair or not bytes(r) or #r<3 or r[1]~=pair[1] or r[2]~=pair[2] then return end
    if minor==46 then
      if #r==3 then return "4.5."..r[3] end
      return
    end
    -- MSP over CRSF gets the full length-prefixed CalVer string. The
    -- 3-byte compatibility response for legacy VTX ports is not used here.
    local version=(2000+r[1]).."."..r[2].."."..r[3]
    if r[4]==#version and #r==4+#version and string.char(table.unpack(r,5))==version then
      return version
    end
  end

  -- STATUS_EX has 0..15 extension bytes *before* the version-specific
  -- suffix. Validate profile counts once for both arm checks and the UI.
  function pages.status(r)
    if not bytes(r) or #r<24 or r[16]>15 then return end
    local base=24+r[16]
    if #r~=base+(pages.api>=48 and 3 or pages.api==47 and 1 or 0) then return end
    local rates=pages.api>=47 and r[base+1] or 4
    if r[14]<1 or r[14]>4 or r[11]>=r[14] or rates<1 or rates>6 or r[15]>=rates then return end
    local battery,count
    if pages.api>=48 then
      count,battery=r[base+2],r[base+3]+1
      if count<1 or count>3 or battery>count then return end
    end
    return "P"..(r[11]+1).."R"..(r[15]+1),battery,rates,count
  end

  -- Derive offsets, limits and locks again from the original FC reply on save.
  -- For symmetric SET commands, patch a copy so untouched bytes survive.
  local function page(name,read,write,size,define,pack)
    local p={name=name,read=read,write=write,reboot=false}
    function p.decode(r)
      if not bytes(r,size) then return nil,"Invalid MSP reply" end
      local fields={}
      local function add(label,pos,lo,hi,opts)
        local f=opts or {}
        f.name,f.pos,f.min,f.max=label,pos,lo,hi
        f.step,f.scale=f.step or 1,f.scale or 1
        if f.value==nil then f.value=f.word and u16(r,pos) or r[pos] end
        if f.value<lo or f.value>hi then f.locked=true end
        fields[#fields+1]=f
      end
      local err=define(r,add)
      if err then return nil,err end
      return fields
    end
    function p.encode(r,edits)
      local original,err=p.decode(r)
      if not original then return nil,err end
      if type(edits)~="table" or #edits~=#original then return nil,"Invalid edit" end
      local out,changed={},nil
      for i=1,#r do out[i]=r[i] end
      for i,f in ipairs(original) do
        local v=type(edits[i])=="table" and edits[i].value
        if v~=f.value then
          if f.locked then return nil,"Read only: "..f.name end
          if not uint(v,f.max) or v<f.min or (f.choices and not f.choices[v]) then
            return nil,"Out of range: "..f.name
          end
          if p.single and changed then return nil,"Change one item per save" end
          changed=i
          if not p.single then
            out[f.pos]=v%256
            if f.word then out[f.pos+1]=floor(v/256) end
          end
        end
      end
      if pack then return pack(out,edits,changed,original) end
      return out
    end
    return p
  end

  -- API 1.47 moved the dynamic D ceiling from PID to PID_ADVANCED.
  -- Both payloads kept their lengths, but the direction of the check changed.
  local function modernD() return pages.api>=47 end
  pages[1]=page("PIDs",112,202,15,function(r,add)
    for i,axis in ipairs(axes) do
      add(axis.." P",3*i-2,0,250)
      add(axis.." I",3*i-1,0,250)
      add(axis..(modernD() and " D" or " D max"),3*i,0,250)
    end
    -- LEVEL and MAG are part of the payload but not editable here.
  end,function(out)
    if pages.api==49 then
      -- Even an unrelated edit sends all five triplets. RC adjustments
      -- can leave LEVEL.D below the MSP setter's minimum of 10.
      if out[10]>200 or out[11]>100 or out[12]<10 or out[12]>200 then
        return nil,"Check Angle / Horizon gains"
      end
      for i=1,15 do
        if out[i]>250 then return nil,"Check PID gains" end
      end
    end
    return out
  end)
  pages[1].checkD=function(pid,advanced)
    if not bytes(pid,15) or not bytes(advanced,61) then return nil,"Check PID and D limits" end
    for i,axis in ipairs(axes) do
      local base,extra=pid[3*i],advanced[39+i]
      if modernD() then
        if extra~=0 and extra<base then return nil,axis.." D max below D" end
      elseif extra>base then return nil,axis.." D min exceeds D max" end
    end
    return true
  end

  -- A scale of 0.1 means 10 deg/s per byte.
  local rates={[0]="Betaflight","RaceFlight","KISS","Actual","Quick"}
  local center,expo={1,13,12},{2,14,11}
  local function ratesSize() return pages.api>=47 and 24 or 23 end
  pages[2]=page("Rates",111,204,nil,function(r,add)
    if #r~=ratesSize() then return "Invalid rates reply" end
    local t=r[23]
    if not rates[t] then return "Unknown rate type" end
    local rf,actual,quick=t==1,t==3,t==4
    local speed=actual or rf
    local maximum=actual or quick
    add("Rate type",23,0,4,{choices=rates})
    for i,axis in ipairs(axes) do
      add(axis..(actual and " center" or rf and " rate" or " RC rate"),
          center[i],t==0 and #r==23 and 0 or 1,speed and 200 or 255,
          {scale=speed and 0.1 or 100,unit=speed and "deg/s" or nil})
      add(axis..(maximum and " max" or rf and " Acro+" or t==2 and " rate" or " super"),
          2+i,0,maximum and 200 or t==2 and 99 or 100,
          {scale=maximum and 0.1 or rf and 1 or 100,unit=maximum and "deg/s" or nil})
      add(axis..(t==2 and " curve" or " expo"),expo[i],0,100,{scale=rf and 1 or 100})
    end
    add("Throttle mid",7,0,100,{scale=100})
    add("Throttle expo",8,0,100,{scale=100})
    add("Throttle limit",15,0,2,{choices={[0]="Off","Scale","Clip"}})
    add("Limit percent",16,25,100,{unit="%"})
    if #r==24 then add("Throttle hover",24,0,100,{scale=100}) end
  end,function(out)
    if pages.api==49 then
      -- Rate limits are unscaled degrees/second, including in 1.49.
      for i=1,3 do
        local limit=u16(out,15+2*i)
        if limit<200 or limit>1998 then return nil,"Check "..axes[i].." rate limit" end
        if out[center[i]]<1 or out[expo[i]]>100 then return nil,"Check "..axes[i].." rates" end
      end
      if out[7]>100 or out[8]>100 or out[16]<25 or out[16]>100 or out[24]>100 then
        return nil,"Check throttle values"
      end
    end
    return out
  end)

  do
    -- TX Lua 1.8.0 RATETABLES defaults converted to MSP bytes for one
    -- axis (center, rate, expo). The FC factory defaults can differ.
    local defaults={[0]={100,70,0},{37,80,50},{100,70,0},{20,67,54},{100,67,0}}
    local p=pages[2]
    local encode=p.encode
    local function setType(out,t,restore)
      local d=defaults[t]
      out[23]=t
      for i=1,3 do
        out[center[i]]=restore and restore[center[i]] or d[1]
        out[2+i]=restore and restore[2+i] or d[2]
        out[expo[i]]=restore and restore[expo[i]] or d[3]
      end
    end

    function p.encode(r,edits)
      if not bytes(r,ratesSize()) or not rates[r[23]] then return nil,"Invalid rates reply" end
      local f=type(edits)=="table" and edits[1]
      local t=type(f)=="table" and f.value
      if not uint(t,4) then return nil,"Unknown rate type" end
      if t==r[23] and not f.switchedTo then return encode(r,edits) end
      if t~=f.switchedTo or t==r[23] then return nil,"Confirm rate type change" end
      -- Validate edits against the destination limits, including when
      -- the old coefficients would be out of range in the new format.
      local basis={}
      for i=1,#r do basis[i]=r[i] end
      setType(basis,t)
      return encode(basis,edits)
    end

    -- Called only after confirmation. Never mutate the FC reply or draft.
    function p.switch(r,edits,t)
      if not uint(t,4) then return nil,"Unknown rate type" end
      local draft,err=p.encode(r,edits)
      if not draft then return nil,err end
      if draft[23]~=t then setType(draft,t,t==r[23] and r) end
      local original,fields=p.decode(r),p.decode(draft)
      for i,f in ipairs(fields) do
        f.start=original[i].value
        if t~=r[23] and i>=2 and i<=10 then f.startField=original[i] end
      end
      if t~=r[23] then fields[1].switchedTo=t end
      return fields
    end
  end

  -- Writing 141 recalculates all enabled groups. The caller must validate
  -- the current slider state (145) before committing to avoid losing manual edits.
  pages[3]=page("Tuning",140,141,53,function(r,add)
    if r[1]>2 or r[18]>1 or r[36]>1 then return "Unknown slider mode" end
    add("PID tuning",1,0,2,{choices={[0]="Off","RP","RPY"}})
    local labels={"Master","Pitch / Roll D","I gain","D gain","P and I gain",
                  modernD() and "D max gain" or "D max","Feedforward","Pitch / Roll PI + FF"}
    for i,label in ipairs(labels) do add(label,i+1,0,200,{scale=100,step=5}) end
    add("Gyro tuning",36,0,1,{choices=toggle})
    add("Gyro multiplier",37,10,200,{scale=100,step=5})
    add("D-term tuning",18,0,1,{choices=toggle})
    add("D-term multiplier",19,10,200,{scale=100,step=5})
  end,function(out)
    if pages.api==49 then
      -- SET also reads the existing four filter frequencies in each
      -- group before deciding which sliders should recalculate them.
      for _,start in ipairs({19,37}) do
        if out[start]<10 or out[start]>200 then return nil,"Check filter multiplier" end
        for pos=start+1,start+7,2 do
          if u16(out,pos)>1000 then return nil,"Check tuning frequencies" end
        end
      end
    end
    return out
  end)
  pages[3].validate=145

  local filterType={[0]="PT1","Biquad","PT2","PT3"}
  pages[4]=page("Filters",92,93,nil,function(r,add)
    if #r~=(pages.api>=48 and 56 or 49) then return "Invalid filter reply" end
    local function hz(label,pos,hi,lo)
      add(label,pos,lo or 0,hi or 1000,{word=true,unit="Hz"})
    end
    local function lpf(label,pos,kind)
      hz(label,pos)
      add(label.." type",kind,0,3,{choices=filterType})
    end
    lpf("Gyro LPF 1",21,25)
    lpf("Gyro LPF 2",23,26)
    lpf("D-term LPF 1",2,18)
    lpf("D-term LPF 2",27,29)
    hz("Yaw lowpass",4,500)
    -- All supported APIs carry these four words, including when disabled.
    -- Keep their positions stable across SET, readback and old SD snapshots.
    hz("Gyro dynamic min",30)
    hz("Gyro dynamic max",32)
    hz("D-term dynamic min",34)
    hz("D-term dynamic max",36)
    hz("Gyro notch 1",6)
    hz("Notch 1 cutoff",8)
    hz("Gyro notch 2",14)
    hz("Notch 2 cutoff",16)
    hz("D-term notch",10)
    hz("D-term cutoff",12)
    if u16(r,40)>0 then
      add("Dyn notch count",49,0,pages.api>=47 and 7 or 5)
      add("Dyn notch Q",40,1,1000,{word=true})
      hz("Dyn notch min",42,250,20)
      hz("Dyn notch max",46,1000,200)
    end
    if r[45]>0 then
      add("RPM harmonics",44,0,3)
      add("RPM minimum",45,30,200,{unit="Hz"})
    end
  end,function(out)
    -- API 1.48 appends RPM fade range, Q and three weights. Preserve the
    -- entire extension. The FC checks it only after applying earlier fields.
    if #out==56 then
      local fade,q=u16(out,50),u16(out,52)
      local rpm=out[45]~=0 or out[44]~=0 or fade+q+out[54]+out[55]+out[56]~=0
      if rpm and (fade>1000 or q<250 or q>3000 or out[54]>100 or out[55]>100 or out[56]>100) then
        return nil,"Check RPM filter settings"
      end
      if pages.api==49 then
        if rpm and (out[44]>3 or out[45]<30 or out[45]>200) then return nil,"Check RPM filter settings" end
        local notch,lo,hi=u16(out,40),u16(out,42),u16(out,46)
        if notch+lo+hi+out[49]~=0 and (notch<1 or notch>1000 or lo<20 or lo>250
            or hi<200 or hi>1000 or out[49]>7) then return nil,"Check dynamic notch" end
        if u16(out,4)>500 or out[48]>10 then return nil,"Check yaw LPF / D expo" end
        for _,pos in ipairs({2,10,12,27,30,32,34,36}) do
          if u16(out,pos)>1000 then return nil,"Check filter frequencies" end
        end
      end
    end
    for _,pos in ipairs({6,10,14}) do
      local center,cutoff=u16(out,pos),u16(out,pos+2)
      if center>0 and cutoff>=center then return nil,"Cutoff must be below notch" end
    end
    if u16(out,30)>u16(out,32) or u16(out,34)>u16(out,36)
        or u16(out,42)>u16(out,46) then return nil,"Check filter min and max" end
    out[1]=out[21] -- legacy 8-bit gyro LPF 1 mirror
    return out
  end)

  -- SD OSD visibility and anchor. The low 11 bits encode the coordinates.
  -- MSP_SET_OSD_CONFIG updates just one element, addressed from zero.
  local osdItems={{1,"Battery"},{22,"Cell voltage"},{46,"Link quality"},
    {55,"RSSI dBm"},{7,"Flight mode"},{8,"Craft name"},{5,"Timer 1"},
    {6,"Timer 2"},{9,"Throttle"},{10,"VTX channel"},{11,"Current"},
    {12,"mAh used"},{2,"Crosshairs"},{3,"Horizon"},{20,"PID / rate"},
    {14,"GPS satellites"},{15,"Altitude"},{31,"Home distance"}}
  local visible={[0]="Off","P1","P2","P1 + P2","P3","P1 + P3","P2 + P3","All"}
  function pages.osdProfiles(r)
    local p=#r-(pages.api>=47 and 8 or 6)
    return r[p],r[p+1]
  end
  local function osdPayload(r,i,f,edit)
    if edit.xy~=f.xy then
      local lo,hi,bottom=pages[5].bounds(r,i)
      if not uint(edit.xy,1023) or edit.xy%32<lo or edit.xy%32>hi or floor(edit.xy/32)>bottom then
        return nil,"Outside OSD canvas"
      end
    end
    -- Keep live type bits and any unused profile flags outside the editor.
    local value=u16(r,f.pos)+(edit.value-f.value)*2048+edit.xy-f.xy
    return {osdItems[i][1],value%256,floor(value/256)}
  end
  pages[5]=page("OSD",84,85,nil,function(r,add)
    if #r<10 or r[1]%2==0 or r[2]>2 then return "SD OSD unavailable" end
    local stats=11+2*r[8]
    if not r[stats] then return "Missing OSD positions" end
    local timers=stats+1+r[stats]
    if not r[timers] then return "Missing OSD stats" end
    local profiles=timers+1+2*r[timers]+7
    local count=r[profiles]
    if profiles+(pages.api>=47 and 8 or 6)~=#r or (count~=1 and count~=3) or r[8]<56
        or r[profiles+1]<1 or r[profiles+1]>count then
      return "Invalid OSD config"
    end
    local mask=count==1 and 2 or 8
    for _,item in ipairs(osdItems) do
      local pos=11+2*item[1]
      local xy=u16(r,pos)%2048
      add(item[2],pos,0,mask-1,{choices=count==1 and toggle or visible,
          xy=xy,startXY=xy,value=floor(u16(r,pos)/2048)%mask})
    end
  end,function(r,edits,i,original)
    for j,f in ipairs(original) do
      if edits[j].xy~=f.xy then
        if i and i~=j then return nil,"Change one item per save" end
        i=j
      end
    end
    if not i then return nil,"Select an OSD item" end
    return osdPayload(r,i,original[i],edits[i])
  end)
  pages[5].single=true
  pages[5].bounds=function(r,i)
    -- AUTO can switch to NTSC. Restrict new placements to common rows.
    local rows=r[2]==1 and 16 or 13
    local id=osdItems[i][1]
    if id==3 then return 4,25,rows-10,rows end
    return 0,id==2 and 27 or 29,rows-1,rows
  end
  pages[5].coord=function(xy)
    return xy%32+32*floor(xy/1024),floor(xy/32)%32
  end
  pages[5].restore=function(raw,old)
    local p=pages[5]
    local live,err=p.decode(raw)
    if not live then return nil,err end
    local saved,why=p.decode(old)
    if not saved then return nil,why end
    if #raw~=#old or raw[1]~=old[1] or raw[2]~=old[2] or raw[8]~=old[8]
        or pages.osdProfiles(raw)~=pages.osdProfiles(old) then
      return nil,"Different OSD layout"
    end
    -- The word contains all profiles' visibility, independent of which one
    -- is selected. Decode once and reuse unchanged fields across commands.
    local jobs={}
    for _,f in ipairs(live) do f.start=f.value end
    for i,f in ipairs(live) do
      local goal=saved[i]
      if f.value~=goal.value or f.xy~=goal.xy then
        local data,msg=osdPayload(raw,i,f,goal)
        if not data then return nil,msg end
        local fields={table.unpack(live)}
        goal.start,goal.startXY=f.value,f.xy
        fields[i]=goal
        jobs[#jobs+1]={id=5,p=p,bytes=data,fields=fields,raw=raw}
      end
    end
    return jobs
  end

  -- The FC owns the VTX table. Indices are not frequencies or mW.
  local vtxType={[1]="RTC6705",[3]="SmartAudio",[4]="Tramp",[5]="MSP",[255]="None"}
  pages[6]=page("VTX",88,89,15,function(r,add)
    local bands,channels,powers=r[13],r[14],r[15]
    if r[8]~=1 or not vtxType[r[1]] or r[1]==255 then return "VTX not ready" end
    if r[12]~=1 or bands>8 or channels>8 or powers>8
        or r[2]<1 or r[2]>bands or r[3]<1 or r[3]>channels
        or r[4]<1 or r[4]>powers or r[5]>1 then return "Check VTX table" end
    add("Band",2,1,bands)
    add("Channel",3,1,channels)
    add("Power index",4,1,powers)
    add("Pit mode",5,0,1,{choices=toggle,locked=r[1]==1})
    add("Current freq",6,0,65535,{word=true,unit="MHz",locked=true})
    add("Protocol",1,0,255,{choices=vtxType,locked=true})
  end,function(out)
    -- The 4-byte form intentionally omits all VTX table modification fields.
    return {(out[2]-1)*8+out[3]-1,0,out[4],out[5]}
  end)
  pages[6].restore=function(raw,old)
    local p=pages[6]
    local fields,err=p.decode(raw)
    if not fields then return nil,err end
    local saved,why=p.decode(old)
    if not saved then return nil,why end
    -- The controller separately verifies the target band and power rows.
    if raw[1]~=old[1] or raw[13]~=old[13] or raw[14]~=old[14] or raw[15]~=old[15] then
      return nil,"Different VTX device or table"
    end
    local changed=false
    for i,f in ipairs(fields) do
      f.start=f.value
      if not f.locked and f.value~=saved[i].value then
        f.value=saved[i].value
        changed=true
      end
    end
    if not changed then return {} end
    local data,msg=p.encode(raw,fields)
    if not data then return nil,msg end
    return {{id=6,p=p,bytes=data,fields=fields,raw=raw}}
  end

  -- Betaflight 4.5: index, 8-byte name, letter, factory flag, channel
  -- count and little-endian frequencies. Custom tables may reorder rows.
  local pretty={["BOSCAM A"]="Boscam A",["BOSCAM B"]="Boscam B",
    ["BOSCAM E"]="Boscam E",FATSHARK="FatShark",RACEBAND="Raceband"}
  function pages.bandInfo(row,index,channels)
    if not bytes(row,13+channels*2) or row[1]~=index or row[2]~=8 or
        row[12]>1 or row[13]~=channels then return end
    local name=string.char(table.unpack(row,3,10))
    name=string.gsub(name,"%z.*$","")
    if string.find(name,"[^ -~]") then return end
    name=string.match(name,"^%s*(.-)%s*$")
    name=pretty[string.gsub(string.upper(name),"_"," ")] or name
    local letter=string.char(row[11])
    if not string.match(letter,"^[%a%d]$") then letter=nil end
    if name=="" and not letter then return end
    return name~="" and name or "Band "..letter,letter or string.sub(name,1,1)
  end

  pages[7]=page("Profiles",150,210,nil,function(r,add)
    local slot,_,rates=pages.status(r)
    if not slot then return "Invalid profile status" end
    add("PID profile",11,1,r[14],{value=r[11]+1})
    add("Rate profile",15,1,rates,{value=r[15]+1})
  end,function(r,edits,i)
    if not i then return nil,"Select a profile" end
    if r[7]%2~=0 then return nil,"Disarm first" end
    return {(i==2 and 128 or 0)+edits[i].value-1}
  end)
  pages[7].single=true

  pages[8]=page("Advanced PID",94,95,61,function(r,add)
    local d=modernD() and "D max" or "D min"
    for i,axis in ipairs(axes) do add(axis.." FF",31+2*i,0,1000,{word=true}) end
    for i,axis in ipairs(axes) do add(axis.." "..d,39+i,0,250) end
    add(d.." gain",43,0,100)
    add(d.." advance",44,0,200)
    add("Anti-gravity",22,0,250,{word=true,scale=10})
    add("Angle limit",18,10,modernD() and 80 or 85,{unit="deg"})
    add("I-term rotation",26,0,1,{choices=toggle})
    add("TPA mode",58,0,1,{choices={[0]="PD","D"}})
    add("TPA rate",59,0,100,{scale=100})
    add("TPA breakpoint",60,1000,2000,{word=true})
  end,function(out)
    if pages.api==49 then
      -- Validate the full SET, not just the visible edits. In particular,
      -- RC adjustments allow FF up to 2000, but MSP caps it at 1000.
      for i=1,3 do
        if u16(out,31+2*i)>1000 then return nil,"Check "..axes[i].." FF (max 1000)" end
        if out[39+i]>250 then return nil,"Check "..axes[i].." D max" end
      end
      if out[43]>100 or out[44]>200 or u16(out,22)>250 or out[26]>1 or out[59]>100
          or out[18]<10 or out[18]>80 or u16(out,14)>500 or u16(out,16)>500 then
        return nil,"Check advanced PID settings"
      end
      -- An absent optional feature is reported as zero. The auto profile
      -- cell count is signed, with 255 on the wire meaning -1.
      if out[48]<1 or out[48]>100 or (out[49]>8 and out[49]~=255) or out[50]>200 then
        return nil,"Check motor / cell settings"
      end
      if out[9]>100 or out[51]>3 or out[52]>95 or out[53]>50 or out[54]>200 or out[55]>20 then
        return nil,"Check feedforward settings"
      end
      if out[28]>4 or out[29]>1 or out[31]>100 or (out[32]>0 and out[32]<10) or out[32]>80
          or out[47]>50 or out[56]>150 or out[57]>150 then return nil,"Check PID options" end
    end
    return out
  end)

  -- Rescue keeps its wire layout across 1.46-1.49. The throttle settings
  -- become shared autopilot controls in 1.47, then the tilt limit in 1.48.
  -- Never change initial climb, sanity checks or permission to arm without fix.
  local function checkRescue(r,fields)
    for _,f in ipairs(fields) do
      if f.value<f.min or f.value>f.max then return nil,"Check "..f.name end
    end
    if pages.api>=49 and u16(r,25)>100 then return nil,"Check initial climb" end
    local lo,hover,hi=u16(r,9),u16(r,13),u16(r,11)
    if lo>=hi or hover~=0 and (lo>=hover or hover>=hi) then return nil,"Use min < hover < max" end
    return true
  end
  pages[11]=page("GPS Rescue",135,225,26,function(r,add)
    if r[15]>2 or r[21]>1 or r[22]>2 then return "Unknown rescue mode" end
    local ap,shared=pages.api>=47,pages.api>=48
    add("Altitude mode",22,0,2,{choices={[0]="Maximum","Fixed","Current"}})
    add("Return altitude",3,5,1000,{word=true,unit="m"})
    add(shared and "AP max angle" or "Max angle",1,shared and 10 or 30,shared and 70 or 60,{word=true,unit="deg"})
    add("Ground speed",7,pages.api>=49 and 200 or 0,3000,{word=true,scale=100,unit="m/s",step=5})
    add("Descent distance",5,shared and 5 or 10,500,{word=true,unit="m"})
    add("Ascend rate",17,50,2500,{word=true,scale=100,unit="m/s",step=5})
    add("Descend rate",19,25,500,{word=true,scale=100,unit="m/s",step=5})
    add("Min satellites",16,5,50)
    add("Min start dist",23,shared and 5 or 10,30,{word=true,unit="m"})
    add(ap and "AP throttle min" or "Throttle min",9,ap and 1050 or 1000,ap and 1400 or 2000,{word=true})
    if shared and u16(r,13)==0 then
      -- Zero requests automatic hover capture, not a PWM value.
      add("AP hover",13,0,0,{word=true,locked=true,choices={[0]="Auto"}})
    else
      add(ap and "AP hover" or "Throttle hover",13,ap and 1100 or 1000,ap and 1700 or 2000,{word=true})
    end
    add(ap and "AP throttle max" or "Throttle max",11,ap and 1400 or 1000,2000,{word=true})
    add("Sanity checks",15,0,2,{locked=true,choices={[0]="Off","On","FS only"}})
    add("Arm w/o fix",21,0,1,{locked=true,choices=toggle})
  end,function(out,_,_,original)
    local ok,err=checkRescue(out,original)
    if not ok then return nil,err end
    -- In 1.49 MSP_SET_GPS_RESCUE clamps 0 to 2, disabling auto capture.
    if pages.api>=49 and u16(out,13)==0 then
      return nil,"Cannot preserve auto hover"
    end
    return out
  end)
  -- Failsafe needs to validate the existing configuration without sending 225.
  pages[11].check=function(r)
    local fields,err=pages[11].decode(r)
    if not fields then return nil,err end
    return checkRescue(r,fields)
  end

  -- MSP 136/226 always carries seven words. The last one is unused in 1.49.
  pages[12]=page("GPS PIDs",136,226,14,function(r,add)
    local limit=pages.api>=47 and 200 or 255
    local first=pages.api>=47 and "Altitude " or "Throttle "
    local second=pages.api>=48 and "Position " or "Velocity "
    for i=1,pages.api>=49 and 6 or 7 do
      local pos=2*i-1
      if u16(r,pos)>limit then return "Invalid GPS PID" end
      local label=i==7 and "Yaw P" or (i<=3 and first or second)..string.sub("PIDPID",i,i)
      add(label,pos,0,limit,{word=true})
    end
  end)

  -- Since 1.48 this reads and writes the active battery profile. The
  -- controller verifies that profile via STATUS_EX before the write.
  pages[13]=page("Battery",32,33,13,function(r,add)
    add("Cell min",8,100,500,{word=true,scale=100,unit="V"})
    add("Cell warning",12,100,500,{word=true,scale=100,unit="V"})
    add("Cell max",10,100,500,{word=true,scale=100,unit="V"})
    add("Capacity",4,0,20000,{word=true,unit="mAh",step=25})
  end,function(out)
    local lo,warn,hi=u16(out,8),u16(out,12),u16(out,10)
    if lo<100 or hi>500 or lo>=warn or warn>=hi then return nil,"Use min < warning < max" end
    if u16(out,4)>20000 then return nil,"Check battery capacity" end
    if pages.api>=49 and (out[6]>2 or out[7]>4) then return nil,"Check meter sources" end
    -- Match the FC's rounded legacy decivolt mirrors. Leave the two
    -- voltage and current meter source bytes (6 and 7) untouched.
    for i=1,3 do out[i]=floor((u16(out,6+2*i)+5)/10) end
    return out
  end)
  pages[13].reboot=true

  -- MSP 56 lists length-prefixed meters. Match BATTERY_1 (10) and
  -- ADC resistor divider (0) by ID and type, never by list order.
  -- sensors/voltage.h and voltage_ids.h agree across API 1.46-1.49.
  pages[16]=page("VBAT Scale",56,57,nil,function(r,add)
    if #r==0 then return "Missing voltage meters" end
    local pos,i=nil,2
    for n=1,r[1] do
      local len=r[i]
      if not len or len<2 or i+len>#r then return "Invalid voltage meter" end
      if r[i+1]==10 then
        if pos or len~=5 or r[i+2]~=0 then return "Unsupported VBAT meter" end
        if r[i+4]==0 or r[i+5]==0 then return "Invalid VBAT divider" end
        pos=i+3
      end
      i=i+len+1
    end
    if i~=#r+1 then return "Invalid voltage meters" end
    if not pos then return "No VBAT ADC meter" end
    add("VBAT Scale",pos,0,255)
  end,function(out,_,changed,original)
    -- MSP 57 takes one ID and three values, without the length or type.
    local i=original[1].pos
    return {10,out[i],out[i+1],out[i+2]}
  end)

  -- Guard and low-throttle times stay in tenths of a second. Only byte 2
  -- changed units in 1.47, from motor-off tenths to landing seconds.
  pages[14]=page("Failsafe",75,76,8,function(r,add)
    local landingMax=pages.api>=47 and 250 or 200
    if r[5]>2 or r[8]>2 then return "Unknown failsafe mode" end
    if r[1]<1 or r[1]>200 or r[2]>landingMax or u16(r,6)>300 then return "Invalid failsafe delay" end
    if u16(r,3)<750 or u16(r,3)>2250 then return "Invalid land throttle" end
    add("Procedure",8,0,2,{choices={[0]="Land","Drop","GPS Rescue"}})
    add("Switch mode",5,0,2,{choices={[0]="Stage 1","Kill","Stage 2"}})
    add("Guard time",1,1,200,{scale=10,unit="s"})
    add("Throttle low",6,0,300,{word=true,scale=10,unit="s"})
    add("Landing throttle",3,750,2250,{word=true,unit="us"})
    add(pages.api>=47 and "Landing time" or "Motor off delay",2,0,landingMax,{scale=pages.api>=47 and 1 or 10,unit="s"})
  end)
  pages[14].reboot=true

  -- Byte 27 switches from feedforward to throttle in 1.47. Byte 32 is
  -- the smoothing mode in all supported versions. Leave byte 25 reserved.
  pages[15]=page("Receiver",44,45,nil,function(r,add)
    if #r~=(pages.api>=47 and 39 or 38) then return "Invalid receiver reply" end
    if r[23]>90 or r[31]>250 or r[32]>1 then return "Invalid receiver config" end
    add("Stick low",6,1000,pages.api>=49 and 1999 or 2000,{word=true,unit="us"})
    add("Stick center",4,1200,1700,{word=true,unit="us"})
    add("Stick high",2,1000,2000,{word=true,unit="us"})
    add("Camera angle",23,0,90,{unit="deg"})
    add("RC smoothing",32,0,1,{choices=toggle})
    add("Setpoint cutoff",26,0,255,{unit="Hz",auto=true})
    add(pages.api>=47 and "Thr cutoff" or "FF cutoff",27,0,255,{unit="Hz",auto=true})
    add("Auto factor",31,0,250)
  end,function(out)
    local lo,mid,hi=u16(out,6),u16(out,4),u16(out,2)
    if lo>=mid or mid>=hi then return nil,"Use low < center < high" end
    if lo<u16(out,9) or hi>u16(out,11) then return nil,"Check receiver pulse limits" end
    -- Avoid implicit clamping of unrelated receiver settings on API 1.49.
    if pages.api>=49 and (out[1]>16 or out[8]>10 or u16(out,9)<750 or u16(out,11)>2250
        or mid<1200 or mid>1700 or u16(out,15)<1000 or u16(out,15)>2000
        or out[17]>19 or out[28]>250 or out[30]>1) then return nil,"Check receiver config" end
    -- End SET before the six-byte ExpressLRS UID and optional model ID.
    for i=#out,33,-1 do out[i]=nil end
    return out
  end)
  pages[15].reboot=true
end

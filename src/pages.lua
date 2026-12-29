-- Betaflight 4.5 / MSP API 1.46 only. Offsets below are one-based.
-- Wire format: betaflight/4.5.1 src/main/msp/msp.c. Exposed controls are
-- a subset of betaflight-tx-lua-scripts/1.8.0 src/SCRIPTS/BF/PAGES.
local pages = {}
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

  pages[1]=page("PIDs",112,202,15,function(r,add)
    for i,axis in ipairs(axes) do
      add(axis.." P",3*i-2,0,250)
      add(axis.." I",3*i-1,0,250)
      add(axis.." D max",3*i,0,250)
    end
    -- LEVEL and MAG are part of the payload but not editable here.
  end)
  pages[1].checkD=function(pid,advanced)
    if not bytes(pid,15) or not bytes(advanced,61) then return nil,"Check PID and D min" end
    for i,axis in ipairs(axes) do
      if advanced[39+i]>pid[3*i] then return nil,axis.." D min exceeds D max" end
    end
    return true
  end

  -- Rates type is fixed. Changing it would also require changing all nine
  -- rate coefficients and their units. A scale of 0.1 means 10 deg/s per byte.
  local rates={[0]="Betaflight","RaceFlight","KISS","Actual","Quick"}
  pages[2]=page("Rates",111,204,23,function(r,add)
    local t=r[23]
    if not rates[t] then return "Unknown rate type" end
    local rf,actual,quick=t==1,t==3,t==4
    local center={1,13,12}
    local expo={2,14,11}
    local speed=actual or rf
    local maximum=actual or quick
    add("Rate type",23,0,4,{locked=true,choices=rates})
    for i,axis in ipairs(axes) do
      add(axis..(actual and " center" or rf and " rate" or " RC rate"),
          center[i],t==0 and 0 or 1,speed and 200 or 255,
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
  end)

  -- Writing 141 recalculates all enabled groups. The caller must validate
  -- the current slider state (145) before committing to avoid losing manual edits.
  pages[3]=page("Tuning",140,141,53,function(r,add)
    if r[1]>2 or r[18]>1 or r[36]>1 then return "Unknown slider mode" end
    add("PID tuning",1,0,2,{choices={[0]="Off","RP","RPY"}})
    local labels={"Master","Pitch / Roll D","I gain","D gain","P and I gain",
                  "D max","Feedforward","Pitch / Roll PI + FF"}
    for i,label in ipairs(labels) do add(label,i+1,0,200,{scale=100,step=5}) end
    add("Gyro tuning",36,0,1,{choices=toggle})
    add("Gyro multiplier",37,10,200,{scale=100,step=5})
    add("D-term tuning",18,0,1,{choices=toggle})
    add("D-term multiplier",19,10,200,{scale=100,step=5})
  end)
  pages[3].validate=145

  local filterType={[0]="PT1","Biquad","PT2","PT3"}
  pages[4]=page("Filters",92,93,49,function(r,add)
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
    -- API 1.46 always carries these four words, including when disabled.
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
      add("Dyn notch count",49,0,5)
      add("Dyn notch Q",40,1,1000,{word=true})
      hz("Dyn notch min",42,250,60)
      hz("Dyn notch max",46,1000,200)
    end
    if r[45]>0 then
      add("RPM harmonics",44,0,3)
      add("RPM minimum",45,50,200,{unit="Hz"})
    end
  end,function(out)
    for _,pos in ipairs({6,10,14}) do
      local center,cutoff=u16(out,pos),u16(out,pos+2)
      if center>0 and cutoff>=center then return nil,"Cutoff must be below notch" end
    end
    if u16(out,30)>u16(out,32) or u16(out,34)>u16(out,36)
        or u16(out,42)>u16(out,46) then return nil,"Check filter min and max" end
    out[1]=out[21] -- legacy 8-bit gyro LPF 1 mirror
    return out
  end)

  -- SD OSD profile visibility. Keep the existing position and type bits.
  -- MSP_SET_OSD_CONFIG updates just one element, addressed from zero.
  local osdItems={{1,"Battery"},{22,"Cell voltage"},{46,"Link quality"},
    {55,"RSSI dBm"},{7,"Flight mode"},{8,"Craft name"},{5,"Timer 1"},
    {6,"Timer 2"},{9,"Throttle"},{10,"VTX channel"},{11,"Current"},
    {12,"mAh used"},{2,"Crosshairs"},{3,"Horizon"},{20,"PID / rate"},
    {14,"GPS satellites"},{15,"Altitude"},{31,"Home distance"}}
  local visible={[0]="Off","P1","P2","P1 + P2","P3","P1 + P3","P2 + P3","All"}
  pages[5]=page("OSD",84,85,nil,function(r,add)
    if #r<10 or r[1]%2==0 or r[2]>2 then return "SD OSD unavailable" end
    local stats=11+2*r[8]
    if not r[stats] then return "Missing OSD positions" end
    local timers=stats+1+r[stats]
    if not r[timers] then return "Missing OSD stats" end
    local profiles=timers+1+2*r[timers]+7
    local count=r[profiles]
    if profiles+6~=#r or (count~=1 and count~=3) or r[8]<56 then
      return "Invalid OSD config"
    end
    local mask=count==1 and 2 or 8
    for _,item in ipairs(osdItems) do
      local pos=11+2*item[1]
      add(item[2],pos,0,mask-1,{choices=count==1 and toggle or visible,
          value=floor(u16(r,pos)/2048)%mask})
    end
  end,function(r,edits,i,original)
    if not i then return nil,"Select an OSD item" end
    local f=original[i]
    local value=u16(r,f.pos)+(edits[i].value-f.value)*2048
    return {osdItems[i][1],value%256,floor(value/256)}
  end)
  pages[5].single=true

  -- The FC owns the VTX table. Indices are not frequencies or mW.
  local vtxType={[1]="RTC6705",[3]="SmartAudio",[4]="Tramp",[5]="MSP",[255]="None"}
  pages[6]=page("VTX",88,89,15,function(r,add)
    local bands,channels,powers=r[13],r[14],r[15]
    if r[8]~=1 or not vtxType[r[1]] or r[1]==255 then return "VTX not ready" end
    if r[12]~=1 or bands>8 or channels>8 or powers>8
        or r[2]<1 or r[2]>bands or r[3]<1 or r[3]>channels
        or r[4]<1 or r[4]>powers or r[5]>1 then return "Check VTX table" end
    add("Band index",2,1,bands)
    add("Channel",3,1,channels)
    add("Power index",4,1,powers)
    add("Pit mode",5,0,1,{choices=toggle,locked=r[1]==1})
    add("Current freq",6,0,65535,{word=true,unit="MHz",locked=true})
    add("Protocol",1,0,255,{choices=vtxType,locked=true})
  end,function(out)
    -- The 4-byte form intentionally omits all VTX table modification fields.
    return {(out[2]-1)*8+out[3]-1,0,out[4],out[5]}
  end)

  pages[7]=page("Profiles",150,210,nil,function(r,add)
    -- 1.46 STATUS_EX ends with a variable flight-mode extension and CPU temp.
    if #r<24 or r[16]>15 or #r~=24+r[16] or r[14]<1 or r[14]>4
        or r[11]>=r[14] or r[15]>=4 then return "Invalid profile status" end
    add("PID profile",11,1,r[14],{value=r[11]+1})
    add("Rate profile",15,1,4,{value=r[15]+1})
  end,function(r,edits,i)
    if not i then return nil,"Select a profile" end
    if r[7]%2~=0 then return nil,"Disarm first" end
    return {(i==2 and 128 or 0)+edits[i].value-1}
  end)
  pages[7].single=true

  pages[8]=page("Advanced PID",94,95,61,function(r,add)
    for i,axis in ipairs(axes) do add(axis.." FF",31+2*i,0,2000,{word=true}) end
    for i,axis in ipairs(axes) do add(axis.." D min",39+i,0,250) end
    add("D min gain",43,0,100)
    add("D min advance",44,0,200)
    add("Anti-gravity",22,0,250,{word=true,scale=10})
    add("Angle limit",18,10,90,{unit="deg"})
    add("I-term rotation",26,0,1,{choices=toggle})
    add("TPA mode",58,0,1,{choices={[0]="PD","D"}})
    add("TPA rate",59,0,100,{scale=100})
    add("TPA breakpoint",60,750,2250,{word=true})
  end)
end

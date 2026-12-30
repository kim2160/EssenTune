-- EdgeTX returns physical units. Use CRSF id + instance even when a user renames a sensor.
do
  local keys={
    [0x2100]={"fm",UNIT_TEXT},[0x0800]={"v",UNIT_VOLTS},[0x0801]={"amps",UNIT_AMPS},
    [0x0802]={"mah",UNIT_MAH},[0x1400]={"rssi",UNIT_DBM},[0x1401]={"rssi2",UNIT_DBM},
    [0x1402]={"lq",UNIT_PERCENT},[0x1403]={"snr",UNIT_DB},[0x1406]={"mw",UNIT_MILLIWATTS},
    [0x0202]={"speed",UNIT_KMH},[0x0204]={"gpsalt",UNIT_METERS},[0x0205]={"sats",UNIT_RAW},
    [0x0900]={"alt",UNIT_METERS},[0x0700]={"vspeed",UNIT_METERS_PER_SECOND}
  }
  local modes={ACRO=true,AIR=true,STAB=true,HOR=true,MANU=true,RTH=true,
    ANGL=true,PASS=true,ALTH=true,POSH=true,CHIR=true}
  local refs,last,stable,lastScan,linked
  function tele.discover()
    refs,last,stable,lastScan={},{},nil,getTime()
    tele.hasFM=false
    for _,k in pairs(keys) do tele[k[1]]=nil end
    if not model.getSensor or not getSourceValue then return end
    for i=0,(MAX_SENSORS or 60)-1 do
      local s=model.getSensor(i)
      if s and s.type==0 and s.id and s.instance then
        local spec=keys[s.id*256+s.instance]
        if spec and s.unit==spec[2] and not refs[spec[1]] then
          local info=getFieldInfo("telem"..(i+1))
          if info then refs[spec[1]]=info.id end
        end
      end
    end
    tele.hasFM=refs.fm~=nil
  end
  function tele.update(now)
    local link=getRSSI and getRSSI()>0
    if now<lastScan or (not refs.fm and (now-lastScan>300 or (link and not linked))) then tele.discover() end
    linked=link
    for k,id in pairs(refs) do
      local v,valid,fresh
      if link then v,valid,fresh=getSourceValue(id) end
      if k=="fm" and type(v)=="string" and v~="" then tele.seenFM=true end
      if not valid or type(v)~=(k=="fm" and "string" or "number") then
        last[k]=nil
      elseif fresh then last[k]=now end
      local age=last[k] and now-last[k]
      if age and age>=0 and age<=(k=="fm" and 135 or 180) then tele[k]=v else tele[k]=nil end
    end
    local f=tele.fm or ""
    -- Since API 1.47 CRSF also marks disarmed modes with ! (arming
    -- disabled) or ? (GPS Rescue unavailable). STATUS_EX remains mandatory.
    local m,mark=string.match(f,"^([A-Z]+)([*!?]?)$")
    tele.extended=mark=="!" or mark=="?"
    local state="NO FM"
    if not link or tele.lq==0 then state="NO LINK"
    elseif string.match(f,"^!FS![*!?]?$") then state="FAILSAFE"
    elseif m and (modes[m] or (m=="WAIT" and mark=="*")) then
      state=mark=="" and "ARMED" or "DISARMED"
    elseif f~="" then state="UNKNOWN" end
    if state=="DISARMED" then stable=stable or now else stable=nil end
    tele.mode=m or "--"
    tele.state=state
    tele.safe=stable~=nil and now-stable>=35
    tele.recent=tele.safe and last.fm and now-last.fm<=75
  end
end

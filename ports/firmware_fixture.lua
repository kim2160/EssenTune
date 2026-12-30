-- Include after tests/peer.lua. Construct replies independently of the tool's
-- page definitions. Offsets are from src/main/msp/msp.c in each tagged release.
-- Synthetic multicopter data for the simulator, never settings for flight.
local firmwareFixture
do
  local base = db
  local tags = {
    [46] = {4, 5, 1, 80},   -- 4.5.1
    [47] = {25, 12, 5, 86}, -- 2025.12.5
    [48] = {26, 6, 2, 88},  -- 2026.6.2
    [49] = {26, 12, 2, 98}, -- 2026.12.2 with optional navigation elements
  }
  function firmwareFixture(api)
    local v = assert(tags[api], "Unknown fixture API")
    local version = (v[1]+(api==46 and 0 or 2000)).."."..v[2].."."..v[3]
    db = {}
    for cmd,data in pairs(base) do db[cmd] = {table.unpack(data)} end
    db[1][3] = api
    db[3] = {v[1],v[2],v[3]}
    db[119][6] = 46 -- GPS Rescue mode
    db[150][5] = 41 -- gyro, accelerometer, GPS
    -- Distinguishable originals, identical MSP_UID and active PID/rate profiles.
    db[112][1],db[111][1] = api-1,api-39
    db[94][32],db[94][47] = 20,15 -- trainer limit and I-term relax cutoff
    if api>=47 then
      db[3] = {v[1],v[2],v[3],#version,string.byte(version,1,#version)}
      db[150][25] = 4 -- rate profile count
      db[111][24] = api-2 -- hover, intentionally different from midpoint
      db[112][3],db[112][6] = 30,34 -- base D
      db[94][40],db[94][41] = 40,46 -- D max
      db[44][27],db[44][28],db[44][39] = 55,35,17 -- throttle smoothing and SPI model ID
      db[75][2] = 60 -- landing time in whole seconds
      local osd = db[84]
      osd[8] = v[4]
      -- Append positions before the variable-length stats and timers.
      for i=81,v[4] do
        table.insert(osd,171,0)
        table.insert(osd,171,0)
      end
      osd[50+2*v[4]] = api>=48 and 20 or 19 -- warning count
      osd[#osd+1] = 156 -- signed RSSI dBm alarm, -100
      osd[#osd+1] = 255
    end
    if api>=48 then
      db[150][26],db[150][27] = 3,0 -- battery profile count and active index
      -- RPM fade range, Q and three weights, deliberately nonzero.
      for _,b in ipairs({50,0,244,1,100,80,70}) do table.insert(db[92],b) end
    end
    if api>=49 then db[136][13] = 0 end -- retired Yaw P
    return version
  end

  -- telemetry/msp_shared.c sends MSPv1 jumbo lengths on some larger OSD
  -- builds. Retain the common peer's sequence, CRC and chunk delivery path.
  local normalReply = reply
  function reply(cmd,data)
    if #data<255 then return normalReply(cmd,data) end
    if cmd==drop then return end
    local d = {0xEA,0xC8,0x30+seq,255,cmd,#data%256,math.floor(#data/256)}
    for _,b in ipairs(data) do
      if #d==60 then
        frames[#frames+1]=d
        if partial==cmd then return end
        seq=(seq+1)%16
        d={0xEA,0xC8,0x20+seq}
      end
      d[#d+1]=b
    end
    frames[#frames+1]=d
    seq=(seq+1)%16
  end
end

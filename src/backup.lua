-- EdgeTX SD snapshots. The file stores binary records, never executable Lua.
local backup = {}
do
  local dirName = "/ACRO"
  local pack, unpackData, byte = string.pack, string.unpack, string.byte
  local match, sub = string.match, string.sub
  local maxRecords, maxBytes = 32, 4096
  -- Use a separate namespace so earlier tuning-only files remain untouched.
  -- Slot suffixes are also covered by the checksum, not just the filename.
  local suffix = {"_O","_P","","_2","_3"}
  local function keyFor(uid, version, slot, index)
    if not suffix[index] then return nil,"Invalid backup slot" end
    if type(uid) ~= "string" or #uid ~= 24 or not match(uid,"^[A-F0-9]+$")
      or match(uid,"^0+$") or match(uid,"^F+$") then return nil, "Invalid FC UID" end
    if type(version) ~= "string" or #version > 14 or not match(version,"^%d+%.%d+%.%d+$")
      or type(slot) ~= "string" or not (match(slot,"^P%d%d?R%d%d?$")
        or match(slot,"^P%d%d?R%d%d?B[1-3]$")) then
      return nil, "Invalid FC version or profile"
    end
    return "V2_" .. uid .. "_" .. version .. "_" .. slot .. suffix[index]
  end
  local function headerFor(key)
    return "ACRO2:" .. key .. ":"
  end

  -- Adler-32 covers the format, FC, firmware, profiles, revision and records.
  local function check(s, n)
    local a, b = 1, 0
    -- Even 4092 bytes of 0xff keep b below signed 32-bit overflow.
    for i=1,n do
      a = a + byte(s,i)
      b = b + a
    end
    return pack("<I2I2", a % 65521, b % 65521)
  end

  -- Keep existing Original records packed. Never replace their contents.
  local function encode(records,key,parts)
    if type(records) ~= "table" then return end
    parts = parts or {}
    local ids = {}
    local size = #headerFor(key)+9 -- revision, record count and checksum
    for id,chunk in pairs(parts) do
      ids[#ids+1] = id
      size = size + #chunk
    end
    local prior = #ids
    for id, data in pairs(records) do
      if not parts[id] then
        if #ids >= maxRecords or type(id) ~= "number" or id < 1 or id > 65535 or id % 1 ~= 0
          or type(data) ~= "table" or #data < 1 or #data > 320 then return end
        size = size + 4 + #data
        if size > maxBytes then return end
        local n = 0
        for k,v in pairs(data) do
          if type(k) ~= "number" or k < 1 or k > #data or k % 1 ~= 0
            or type(v) ~= "number" or v < 0 or v > 255 or v % 1 ~= 0 then return end
          n = n + 1
        end
        if n ~= #data then return end
        ids[#ids+1] = id
        parts[id] = pack("<I2I2", id, #data) .. string.char(table.unpack(data))
      end
    end
    if #ids == 0 then return end
    if prior == #ids then return false end -- no missing records
    table.sort(ids)
    for i,id in ipairs(ids) do ids[i] = parts[id] end
    return string.char(#ids) .. table.concat(ids)
  end

  -- Read one byte past the cap to detect oversize files.
  local function read(path)
    local f = io.open(path, "r")
    -- An existing but unreadable file must never look like an empty Original.
    if not f then return fstat(path) and "" or nil end
    local s = io.read(f, maxBytes+1)
    io.close(f)
    return s or ""
  end

  local function parse(s, header, out, packed)
    if not s or #s > maxBytes or #s < #header+14 or sub(s,1,#header) ~= header then return end
    local last = #s-4
    -- Only latest() passes a raw file. Both extraction paths reuse the
    -- verified immutable string it returns, without hashing it again.
    if not out and check(s,last) ~= sub(s,last+1) then return end
    local revision, count, pos = unpackData("<I4B", s, #header+1)
    if revision < 1 or revision > 2147483647 or count < 1 or count > maxRecords then return end
    local prev = 0
    for i=1,count do
      if pos+3 > last then return end
      local cmd,len = unpackData("<I2I2", s, pos)
      pos = pos+4
      if cmd <= prev or len < 1 or len > 320 or pos+len-1 > last then return end
      if out then out[cmd] = packed and sub(s,pos-4,pos+len-1) or {byte(s,pos,pos+len-1)} end
      prev, pos = cmd, pos+len
    end
    if pos == last+1 then return revision end
  end

  -- Only expand the winning snapshot into Lua tables. The other copy stays
  -- untouched until the next save, including if the current write is torn.
  local function latest(key)
    local path = dirName .. "/" .. key
    local header = headerFor(key)
    local a,b = read(path..".A"), read(path..".B")
    local ra = parse(a,header) or 0
    local rb = a==b and ra or parse(b,header) or 0
    if ra > rb then return a,ra,path..".B",header,rb,path..".A" end
    return b or a,rb,path..".A",header,ra,path..".B"
  end

  local function writeVerified(path,s)
    local f = io.open(path,"w")
    if not f then return nil,"Cannot open backup" end
    local ok = io.write(f,s)
    io.close(f)
    if not ok or read(path) ~= s then return nil,"SD write not verified" end
    return true
  end

  local function prepare(records,key)
    local payload = encode(records,key)
    if not payload then return nil,"Invalid backup data" end
    local rc = mkdir(dirName)
    if rc ~= 0 and rc ~= 8 then return nil,"SD folder unavailable" end
    return payload
  end
  local function record(header,rev,payload)
    local s = header .. pack("<I4",rev) .. payload
    return s .. check(s,#s)
  end
  local function rotate(key,payload,expected)
    local s,rev,path,header = latest(key)
    if expected and expected ~= (s and rev or -1) then return nil,"Backup changed. Reopen slots." end
    if rev >= 2147483647 then return nil,"Backup limit reached" end
    return writeVerified(path,record(header,rev+1,payload))
  end
  function backup.state(uid,version,slot,index)
    local key = keyFor(uid,version,slot,index)
    if not key then return "bad" end
    local s,rev = latest(key)
    if not s then return "empty",-1 end
    return rev>0 and "ready" or "bad",rev
  end
  function backup.save(uid,version,slot,records,index,expected)
    if index~=3 and index~=4 and index~=5 then return nil,"Select a Custom slot" end
    local key,err = keyFor(uid,version,slot,index)
    if not key then return nil,err end
    local payload,why = prepare(records,key)
    if not payload then return nil,why end
    return rotate(key,payload,expected)
  end

  -- Only the pre-write guard may create Original or rotate Previous. Never
  -- rebuild an existing Original from today's FC values, even after SD damage.
  function backup.protect(uid,version,slot,records,initialRecords)
    local original,err = keyFor(uid,version,slot,1)
    if not original then return nil,err end
    local previous = keyFor(uid,version,slot,2)
    local payload,why = prepare(records,previous)
    if not payload then return nil,why end
    local s,rev,path,header,other,mirror = latest(original)
    local addition
    if rev==0 then
      if s or latest(previous) then return nil,"Original unavailable. Check SD." end
      addition = payload
    elseif initialRecords ~= nil then
      local parts = {}
      parse(s,header,parts,true)
      addition = encode(initialRecords,original,parts)
      if addition==nil then return nil,"Invalid Original data" end
    end
    if addition then
      -- Verify the new revision on the inactive side before touching the
      -- last good copy. A later call heals a torn mirror, even after reboot.
      if rev >= 2147483647 then return nil,"Backup limit reached" end
      s = record(header,rev+1,addition)
      local ok,msg = writeVerified(path,s)
      if not ok then return nil,msg end
      path = mirror
    end
    if addition or other<rev then
      local ok,msg = writeVerified(path,s)
      if not ok then return nil,msg end
    end
    return rotate(previous,payload)
  end

  function backup.load(uid, version, slot, index)
    local key,err = keyFor(uid,version,slot,index)
    if not key then return nil,err end
    local s,rev,_,header = latest(key)
    if not s then return nil,"No matching backup" end
    local records = {}
    if rev == 0 or not parse(s,header,records) then return nil,"Invalid backup file" end
    return records
  end
end

-- MSPv1 over CRSF. One transaction at a time, with no automatic retransmits.
local bus = {}
do
  local FC, RADIO = 0xC8, 0xEA
  local REQ, RESP, WRITE = 0x7A, 0x7B, 0x7C
  local seq, pending = 0, nil

  function bus.busy() return pending ~= nil end
  function bus.reset() pending = nil end

  local function byte(n)
    return type(n) == "number" and n >= 0 and n <= 255 and n % 1 == 0
  end

  -- nil means a read. An empty table is a write with zero data (EEPROM).
  function bus.send(cmd, payload)
    if pending or not byte(cmd) or (payload ~= nil and type(payload) ~= "table") then
      return false
    end
    local n = payload and #payload or 0
    if n > 192 then return false end -- BF 4.5.1 MSP_TLM_INBUF_SIZE
    if payload then
      for k in pairs(payload) do
        if not byte(k) or k < 1 or k > n then return false end
      end
    end
    local body, xor = {n, cmd}, bit32.bxor(n, cmd)
    for i = 1, n do
      local v = payload[i]
      if not byte(v) then return false end
      body[i+2], xor = v, bit32.bxor(xor, v)
    end
    body[n+3] = xor -- match the Betaflight TX Lua request framing
    pending = {cmd=cmd, kind=payload and WRITE or REQ, body=body, pos=1}
    return true
  end

  local function finish(data, err)
    local cmd = pending.cmd
    pending = nil
    return cmd, data, err
  end

  -- EdgeTX verifies and strips the outer CRC. BF's MSPv1 responses have
  -- no inner XOR. Count the declared bytes only, ignoring final padding.
  local function receive(p, d, now)
    local h = d[3]
    if not byte(h) or #d > 60 then return finish(nil, "MSP frame") end
    if bit32.band(h, 0x60) ~= 0x20 then return end
    local i, s = 4, h % 16
    if bit32.btest(h, 0x10) then
      if not byte(d[4]) or not byte(d[5]) then return finish(nil, "MSP header") end
      if d[5] ~= p.cmd then return end
      if p.rx then return finish(nil, "MSP restart") end
      p.rx, p.size, i = {}, d[4], 6
      if p.size == 255 then -- MSPv1 jumbo reply
        if not byte(d[6]) or not byte(d[7]) then return finish(nil, "MSP length") end
        p.size, i = d[6] + 256*d[7], 8
        if p.size < 255 or p.size > 320 then return finish(nil, "MSP length") end
      end
    elseif not p.rx then
      return -- continuation of an old reply
    elseif s ~= p.nextSeq then
      return finish(nil, "MSP sequence")
    end
    if h >= 128 then return finish(nil, "FC rejected") end
    if i > #d and #p.rx < p.size then return finish(nil, "MSP short") end
    for j = i, math.min(#d, i + p.size - #p.rx - 1) do
      if not byte(d[j]) then return finish(nil, "MSP byte") end
      p.rx[#p.rx+1] = d[j]
    end
    if #p.rx == p.size then return finish(p.rx) end
    p.nextSeq, p.last = (s+1) % 16, now
  end

  function bus.tick(now)
    local p = pending
    if not p then return end
    if not crossfireTelemetryPush or not crossfireTelemetryPop then
      return finish(nil, "No CRSF")
    end
    p.last = p.last or now
    if now - p.last >= 200 or now < p.last then
      return finish(nil, p.rx and "Incomplete MSP reply" or "MSP timeout")
    end

    -- Drain stale responses before starting, then wait until the whole
    -- request is queued. Limit work per radio frame, even on a noisy bus.
    if p.pos == 1 or not p.body then
      for k = 1, 6 do
        local kind, d = crossfireTelemetryPop()
        if not kind then break end
        if not p.body and kind == RESP and type(d) == "table"
            and d[1] == RADIO and d[2] == FC then
          local cmd, data, err = receive(p, d, now)
          if cmd then return cmd, data, err end
        end
        if k == 6 then return end
      end
    end
    if not p.body then return end
    local frame = {FC, RADIO, (p.pos == 1 and 0x30 or 0x20) + seq}
    local stop = math.min(p.pos + 6, #p.body)
    for i = p.pos, stop do frame[#frame+1] = p.body[i] end
    local queued = crossfireTelemetryPush(p.kind, frame)
    if queued == nil then return finish(nil, "No CRSF") end
    if queued then
      seq, p.pos, p.last = (seq+1) % 16, stop+1, now
      if stop == #p.body then p.body = nil end
    end
  end
end

-- Desktop Lua with bit32. Concatenate after src/transport.lua.
-- This fixture replaces both radio APIs and never connects to a transmitter.
local queue, sent, can = {},{},true
local function same(a,b)
  assert(#a == #b)
  for i=1,#a do assert(a[i] == b[i], "mismatch at "..i) end
end
function crossfireTelemetryPush(k,d)
  if not can then return can end
  sent[#sent+1] = {k,d}
  return true
end
function crossfireTelemetryPop()
  if #queue==0 then return end
  local v=table.remove(queue,1)
  return v[1],v[2]
end
local function rx(d, type)
  queue[#queue+1] = {type or 0x7B,d}
end
local function receive(cmd,bytes)
  local n, i, seq=#bytes,1,15
  local chunk = {0xEA,0xC8,0x30+seq,math.min(n,255),cmd}
  if n>=255 then
    chunk[6],chunk[7] = n%256,math.floor(n/256)
  end
  for i=1,n do
    if #chunk>=60 then
      rx(chunk)
      seq = (seq+1)%16
      chunk = {0xEA,0xC8,0x20+seq}
    end
    chunk[#chunk+1]=bytes[i]
  end
  rx(chunk)
end
assert(not bus.busy())
assert(not bus.send(1,{256}))
assert(not bus.send(1,{[1]=1,[3]=2}))
assert(not bus.send(1,{command=42}))
assert(not bus.send(256,{}))
assert(not bus.send(1.5,{}))
assert(not bus.send(1,1))
assert(bus.send(1))
assert(not bus.send(2))
receive(1,{3}) -- stale reply
assert(not bus.tick(0))
assert(#sent == 1 and sent[1][1] == 0x7A)
same(sent[1][2], {0xC8,0xEA,0x30,0,1,1})
rx({0xFF,0xC8,0x34,0,1})
rx({0xEA,0xC9,0x34,0,1})
rx({0xEA,0xC8,0x34,0,1},0x29)
rx({0xEA,0xC8,0x34,0,88})
rx({0xEA,0xC8,0x34,3,1,0,1,46,55,44})
local cmd,d,err=bus.tick(1)
assert(cmd==1 and not err and not bus.busy())
same(d,{0,1,46})
assert(bus.send(250,{}))
can=false
assert(not bus.tick(10))
assert(#sent==1 and not bus.writeStarted() and not bus.sentAt())
can=true
assert(not bus.tick(11))
assert(bus.writeStarted() and bus.sentAt()==11)
assert(#sent==2 and sent[2][1] == 0x7C)
same(sent[2][2], {0xC8,0xEA,0x31,0,250,250})
rx({0xEA,0xC8,0xB9,1,250,1})
cmd,d,err=bus.tick(12)
assert(cmd==250 and not d and err=="FC rejected")
local seq=2
for len=0,192 do
  sent={}
  local src={}; local body={len,202}; local xor=bit32.bxor(len,202)
  for i=1,len do src[i]=i; body[#body+1]=i; xor=bit32.bxor(xor,i) end
  body[#body+1]=xor
  assert(bus.send(202,src))
  src[1]=99
  for i=1,#body,7 do
    assert(not bus.tick(i))
    assert(bus.writeStarted() and (bus.sentAt()~=nil)==(i+6>=#body))
    assert(sent[#sent][1]==0x7C)
    local expected = {0xC8,0xEA,(i==1 and 0x30 or 0x20)+seq}
    seq=(seq+1)%16
    for j=i,math.min(#body,i+6) do expected[#expected+1]=body[j] end
    same(sent[#sent][2],expected)
  end
  receive(202,{})
  cmd,d,err=bus.tick(#body+1)
  assert(cmd==202 and #d==0 and not err)
end
for n=0,320 do
  local reply={}
  for i=1,n do reply[i]=(i+74)%256 end
  assert(bus.send(112))
  assert(not bus.tick(1))
  receive(112,reply)
  cmd,d,err=bus.tick(2)
  assert(cmd==112 and not err)
  same(d,reply)
end
assert(bus.send(150))
assert(not bus.tick(10))
rx({0xEA,0xC8,0x3F,2,150,5})
rx({0xEA,0xC8,0x21,6})
cmd,d,err=bus.tick(11)
assert(cmd==150 and not d and err=="MSP sequence")
assert(bus.send(150))
assert(not bus.tick(12))
rx({0xEA,0xC8,0x32,255,150,65,1})
cmd,d,err=bus.tick(13)
assert(cmd==150 and not d and err=="MSP length")
assert(bus.send(250,{}))
assert(not bus.tick(15))
local count=#sent
assert(not bus.tick(214))
cmd,d,err=bus.tick(215)
assert(cmd==250 and not d and err=="MSP timeout" and #sent==count)
assert(bus.send(1))
bus.reset()
assert(not bus.busy() and not bus.tick(216))
assert(not bus.send(137,{1}) and not bus.send(137,nil,0) and not bus.send(137,nil,9))
assert(not bus.send(89,nil,1))
assert(not bus.send(138,{1}) and not bus.send(138,nil,0) and not bus.send(138,nil,9))
assert(bus.send(138,nil,2) and not bus.tick(216))
assert(sent[#sent][1]==0x7A and sent[#sent][2][5]==138 and sent[#sent][2][6]==2)
bus.reset()
assert(bus.send(137,nil,5))
assert(not bus.tick(217))
local bandReq=sent[#sent]
assert(bandReq[1]==0x7A and bandReq[2][4]==1 and bandReq[2][5]==137 and
    bandReq[2][6]==5 and bandReq[2][7]==141)
bus.reset()
assert(not bus.send(230,{160,150}) and not bus.send(230,nil,1))
assert(bus.send(230) and not bus.tick(218))
local pair=sent[#sent]
assert(pair[1]==0x7A and #pair[2]==8)
same({table.unpack(pair[2],4)}, {2,230,160,150,210})
bus.reset()
print("PASS TX 0..192, RX 0..320, sequence wrap, fake/stale frames, blocked queue, invalid headers, FC reject, timeout, cancellation")

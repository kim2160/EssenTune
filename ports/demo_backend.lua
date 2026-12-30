-- Direct codec round trips through the virtual bus. UI checks are separate.
local d,pages=tool.demo,tool.pages
local b,s=d.bus,d.backup
local function forbidden() error("Demo called a radio or SD API") end
crossfireTelemetryPush,crossfireTelemetryPop=forbidden,forbidden
io,mkdir,fstat={open=forbidden,write=forbidden,read=forbidden},forbidden,forbidden
local function call(cmd,data,band)
  assert(not b.busy() and b.send(cmd,data,band))
  assert(not b.tick(99) and b.sentAt()==99)
  local c,t,e=b.tick(99)
  assert(c==cmd and not e and t and not b.busy(),cmd)
  return t
end
assert(not d.active and not b.send(1))
d.start()
assert(d.active)
local a=call(1)
assert(pages.supported(a))
pages.api=a[3]
local ver=pages.firmware(a[3],call(3))
assert(ver=="2026.12.2")
assert(string.char(table.unpack(call(10)))=="Nova 5")
local uid=""
for _,v in ipairs(call(160)) do uid=uid..string.format("%02X",v) end
assert(uid=="4E4F56412035202044454D4F")
local slot,bat,rates,nb=pages.status(call(150))
assert(slot=="P1R1" and rates==6 and nb==3 and bat==1)
assert(#call(230)==41)
local n=0
for _,i in ipairs({1,2,3,4,5,6,7,8,11,12,13,14,15}) do
  local p=pages[i]
  local raw=call(p.read)
  local original=assert(p.decode(raw))
  for j,v in ipairs(original) do
    if not v.locked then
      local f=assert(p.decode(raw))
      if i==2 and j==1 then f=assert(p.switch(raw,f,4))
      else f[j].value=v.value==v.max and v.value-v.step or v.value+v.step end
      assert(f[j].value~=v.value)
      local bytes,err=p.encode(raw,f)
      assert(bytes,v.name.." "..tostring(err))
      call(p.write,bytes)
      call(250,{})
      local out=assert(p.decode(call(p.read)))
      assert(out[j].value==f[j].value,v.name)
      if i==1 or i==8 then assert(pages[1].checkD(call(112),call(94))) end
      d.start()
      n=n+1
    end
  end
end
assert(n==136,n)
print("PASS 136 editable field round trips")
local v=call(56)
assert(#v==7 and v[1]==1 and v[2]==5 and v[3]==10 and v[4]==0 and v[5]==110)
call(57,{v[3],115,v[6],v[7]})
call(250,{})
v=call(56)
assert(v[5]==115 and v[6]==10 and v[7]==1)
assert(b.send(57,{11,125,10,1}) and not b.tick(100))
local cmd,raw,err=b.tick(100)
assert(cmd==57 and not raw and err=="FC rejected" and call(56)[5]==115)
d.start() assert(call(56)[5]==110)
print("PASS VBAT ADC scale, preserved divider, wrong ID and reset")
for i=1,5 do
  local row=call(137,nil,i)
  local name,code=pages.bandInfo(row,i,8)
  assert(code and name)
  for j=1,8 do
    call(89,{(i-1)*8+j-1,0,2,1})
    local raw=call(88)
    assert(raw[2]==i and raw[3]==j and raw[4]==2 and raw[5]==1)
    assert(raw[6]==row[12+2*j] and raw[7]==row[13+2*j])
  end
end
print("PASS 40 VTX channels")
local function snap()
  local out={}
  for _,cmd in ipairs({112,111,94,92}) do out[cmd]=call(cmd) end
  return out
end
for pi=0,3 do
  call(210,{pi})
  local pid=call(112)
  assert(pid[1]==45)
  pid[1]=45+pi
  call(202,pid)
  for ri=0,5 do
    call(210,{128+ri})
    local rate=call(111)
    rate[1]=10+ri
    call(204,rate)
    local key=pages.status(call(150))
    local orig=snap()
    assert(s.protect(uid,ver,key,orig))
    orig[112][1]=99
    assert(s.protect(uid,ver,key,orig))
    for i=3,5 do
      assert(s.save(uid,ver,key,orig,i,-1))
      assert(not s.save(uid,ver,key,orig,i,-1))
    end
  end
end
for pi=0,3 do
  call(210,{pi})
  assert(call(112)[1]==45+pi)
  for ri=0,5 do
    call(210,{128+ri})
    assert(call(111)[1]==10+ri)
    local key=pages.status(call(150))
    for i=1,5 do
      local state,rev=s.state(uid,ver,key,i)
      assert(state=="ready" and rev==(i==2 and 2 or 1))
      local raw=assert(s.load(uid,ver,key,i))
      assert(raw[112][1]==(i==1 and 45+pi or 99))
      assert(raw[111][1]==10+ri)
    end
  end
end
d.stop()
assert(not d.active and not b.send(1) and not s.load(uid,ver,slot,1))
d.start()
assert(call(112)[1]==45 and s.state(uid,ver,slot,1)=="empty")
assert(b.send(202,{}))
d.stop() assert(not b.busy())
print("PASS 24 profile pairs, 120 slots, reset and isolation")

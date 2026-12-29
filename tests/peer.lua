-- Exercise the real T22 LCD and telemetry stack. Only time and the external
-- RF peer are simulated. No radio model files or device I/O are used.
local db=(function()
-- include pages
end)()
db[1],db[2],db[3],db[119],db[160]={0,1,46},{66,84,70,76},{4,5,1},{0,1,2,4,27},{1,2,3,4,5,6,7,8,129,201,51,10}
db[10]={}
local now,tx,frames,seq,writes,requests=0,nil,{},14,{},0
local drop,partial,ignore
function getTime() return now end
function crossfireTelemetryPop()
  if #frames==0 then return end
  return 0x7B,table.remove(frames,1)
end
local function reply(cmd,data)
  if cmd==drop then return end
  local d={0xEA,0xC8,0x30+seq,#data,cmd}
  for _,v in ipairs(data) do
    if #d==60 then
      frames[#frames+1]=d
      if partial==cmd then return end
      seq=(seq+1)%16
      d={0xEA,0xC8,0x20+seq}
    end
    d[#d+1]=v
  end
  frames[#frames+1]=d
  seq=(seq+1)%16
end
local function written(cmd,payload)
  writes[#writes+1]=cmd
  if cmd==ignore or cmd==250 then return end
  if cmd==210 then
    db[150][payload[1]>=128 and 15 or 11]=payload[1]%128
  elseif cmd==85 then
    local p=11+payload[1]*2
    db[84][p],db[84][p+1]=payload[2],payload[3]
  elseif cmd==89 then
    local n=payload[1]
    db[88][2],db[88][3],db[88][4],db[88][5]=math.floor(n/8)+1,n%8+1,payload[3],payload[4]
  else
    local dest=({[202]=112,[204]=111,[141]=140,[93]=92,[95]=94})[cmd]
    assert(dest and #payload==#db[dest],"Invalid MSP write "..cmd)
    db[dest]=payload
  end
end
function crossfireTelemetryPush(kind,d)
  assert(d[1]==0xC8 and d[2]==0xEA)
  assert(kind==0x7A or kind==0x7C)
  if d[3]>=0x30 then tx={} end
  for i=4,#d do tx[#tx+1]=d[i] end
  if #tx==tx[1]+3 then
    local cmd,payload,xor=tx[2],{},0
    for k,v in ipairs(tx) do
      xor=bit32.bxor(xor,v)
      if k>2 and k<#tx then payload[#payload+1]=v end
    end
    assert(xor==0)
    requests=requests+1
    if kind==0x7C then written(cmd,payload) reply(cmd,{})
    else assert(db[cmd],"Unexpected MSP "..cmd) reply(cmd,db[cmd]) end
  end
  return true
end

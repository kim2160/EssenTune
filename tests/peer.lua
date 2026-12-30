-- Exercise the real T22 LCD and telemetry stack. Only time and the external
-- RF peer are simulated. No radio model files or device I/O are used.
local db=(function()
-- include pages
end)()
db[1],db[2],db[3],db[119],db[160]={0,1,46},{66,84,70,76},{4,5,1},{0,1,2,4,27},{1,2,3,4,5,6,7,8,129,201,51,10}
db[10]={}
-- Synthetic Betaflight 4.5.1 replies for the on-demand settings pages.
-- Preserve the final initial-climb word and both flight safety flags.
db[135]={45,0,50,0,100,0,220,5,76,4,164,6,70,5,2,8,244,1,150,0,0,0,20,0,10,0}
db[136]={20,0,15,0,20,0,8,0,40,0,12,0,20,0}
-- 3.34 / 4.30 / 3.50 V. Advancing the minimum also changes its legacy mirror.
db[32]={33,43,35,20,5,1,2,78,1,174,1,94,1}
db[56]={1,5,10,0,110,10,1}
db[75]={15,10,232,3,0,100,0,1} -- Stage 1 switch, Stage 2 Drop
-- A 38-byte receiver reply with six nonzero ExpressLRS UID bytes.
db[44]={9,108,7,220,5,26,4,0,117,3,67,8,0,0,226,4,
  0,0,0,0,0,0,0,0,0,0,0,0,0,0,30,1,1,2,3,4,5,6}
-- A read with one argument. Test custom and reordered bands by replacing
-- entries in this table without touching the numeric VTX configuration.
local bands={}
for i,name in ipairs({"BOSCAM_A","BOSCAM_B","BOSCAM_E","FATSHARK","RACEBAND"}) do
  local row={i,8}
  for k=1,8 do row[#row+1]=string.byte(name,k) end
  row[11],row[12],row[13]=string.byte("ABEFR",i),1,8
  for k=1,8 do
    local f=({5865,5733,5705,5740,5658})[i]+(k-1)*({-20,19,-20,20,37})[i]
    if i==3 and k>=5 then f=5885+(k-5)*20 end
    row[#row+1]=f%256
    row[#row+1]=math.floor(f/256)
  end
  bands[i]=row
end
-- Full disarmed connection: identity and profiles, settings pages, five
-- indexed VTX bands, then a final UID and STATUS_EX. Each step is 50 ms.
local preloadReads,preloadSteps=7+7+5+1,150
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
  elseif cmd==57 then
    assert(#payload==4 and payload[1]==10,"Expected VBAT ADC ID")
    local row,i=db[56],2
    for n=1,row[1] do
      if row[i+1]==10 then
        assert(row[i]==5 and row[i+2]==0 and row[i+4]==payload[3] and row[i+5]==payload[4])
        row[i+3]=payload[2]
        return
      end
      i=i+row[i]+1
    end
    error("No VBAT ADC")
  elseif cmd==45 then
    assert(#payload==32,"Do not write the optional ExpressLRS UID")
    for k,v in ipairs(payload) do db[44][k]=v end
  else
    local dest=({[202]=112,[204]=111,[141]=140,[93]=92,[95]=94,
      [225]=135,[226]=136,[33]=32,[76]=75})[cmd]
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
    if cmd==230 then
      assert(kind==0x7A and #payload==2 and payload[1]==160 and payload[2]==150)
      local out={}
      for _,id in ipairs(payload) do
        out[#out+1]=#db[id]
        for _,v in ipairs(db[id]) do out[#out+1]=v end
      end
      reply(cmd,out)
    elseif cmd==138 then
      local level=payload[1]
      assert(kind==0x7A and #payload==1 and level>=1 and level<=8)
      reply(cmd,{level,level*10,0,3,80,48,48+level})
    elseif cmd==137 then
      assert(kind==0x7A and #payload==1 and bands[payload[1]],"Expected indexed VTX read")
      reply(cmd,bands[payload[1]])
    elseif kind==0x7C then written(cmd,payload) reply(cmd,{})
    else assert(db[cmd],"Unexpected MSP "..cmd) reply(cmd,db[cmd]) end
  end
  return true
end

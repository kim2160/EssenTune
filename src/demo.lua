-- Nova 5 is a RAM-only peer. It cannot reach CRSF, the SD card or real
-- backups. Data is allocated on entry and discarded on exit.
local demo={active=false,bus={},backup={}}
do
  local link,slots=demo.bus,demo.backup
  local db,profiles,snapshots,pending
  local function copy(t)
    local out={}
    for i=1,#t do out[i]=t[i] end
    return out
  end
  local function zeros(n)
    local out={}
    for i=1,n do out[i]=0 end
    return out
  end
  local function word(t,i,v)
    t[i],t[i+1]=v%256,math.floor(v/256)
  end
  local function bandRow(i)
    local name=({"BOSCAM_A","BOSCAM_B","BOSCAM_E","FATSHARK","RACEBAND"})[i]
    if not name then return end
    local row={i,8,string.byte(name,1,8)}
    row[11],row[12],row[13]=string.byte("ABEFR",i),1,8
    local start,step=({5865,5733,5705,5740,5658})[i],({-20,19,-20,20,37})[i]
    for n=0,7 do
      word(row,14+2*n,i==3 and n>=4 and 5885+(n-4)*20 or start+n*step)
    end
    return row
  end
  function demo.start()
    local adv,filters,tune,osd=zeros(61),zeros(56),zeros(53),zeros(259)
    adv[18],adv[22],adv[26],adv[32]=60,80,1,20
    adv[33],adv[35],adv[37]=120,125,120
    adv[40],adv[41],adv[43],adv[44]=40,46,37,20
    adv[47],adv[48],adv[49],adv[58],adv[59]=15,100,255,1,65
    word(adv,60,1350)
    tune[1]=2
    for i=2,9 do tune[i]=100 end
    tune[18],tune[19],tune[36],tune[37]=1,100,1,100
    for i,hz in ipairs({75,150,75,150,250,500,250,500}) do
      word(tune,({20,22,24,26,38,40,42,44})[i],hz)
      word(filters,({2,27,34,36,21,23,30,32})[i],hz)
    end
    filters[1],filters[44],filters[45],filters[48],filters[49]=250,3,100,5,3
    word(filters,40,300) word(filters,42,100) word(filters,46,600)
    word(filters,50,50) word(filters,52,500)
    filters[54],filters[55],filters[56]=100,80,70
    osd[1],osd[2],osd[8],osd[207],osd[239],osd[246]=49,1,98,31,2,20
    osd[251],osd[252],osd[254],osd[255],osd[258],osd[259]=3,1,24,11,156,255
    -- PAL positions, stored as x + 32*y with the profile mask above bit 10.
    for id,xy in pairs({[1]=33,[22]=65,[46]=55,[55]=87,[7]=418,[8]=43,
        [5]=375,[6]=438,[9]=385,[10]=450,[11]=97,[12]=129,[2]=237,[3]=174,
        [20]=327,[14]=462,[15]=161,[31]=193}) do
      word(osd,11+id*2,xy+((id==1 or id==7 or id==8 or id==14 or id==46) and 2048 or 0))
    end
    db={
      [1]={0,1,49},[2]={66,84,70,76},[3]={26,12,2,9,string.byte("2026.12.2",1,9)},
      [10]={string.byte("Nova 5",1,6)},[160]={string.byte("NOVA 5  DEMO",1,12)},
      [119]={0,1,2,4,27,46},[150]={125,0,0,0,43,0,0,0,0,0,0,18,0,4,0,0,25,0,0,0,0,0,39,0,6,3,0},
      [112]={45,80,30,47,84,34,45,80,0,50,50,75,40,0,0},[94]=adv,
      [111]={12,15,67,67,60,0,50,0,0,0,20,10,12,15,0,100,158,7,158,7,158,7,3,45},
      [92]=filters,[140]=tune,[145]={1,1,1},[84]=osd,
      [88]={3,5,1,1,0,26,22,1,0,0,0,1,5,8,4},
      [135]={45,0,50,0,100,0,220,5,76,4,164,6,70,5,2,8,244,1,150,0,0,0,20,0,10,0},
      [136]={20,0,15,0,20,0,8,0,40,0,12,0,0,0},
      [32]={33,42,35,20,5,1,2,74,1,164,1,94,1},
      [56]={1,5,10,0,110,10,1},
      [75]={15,60,232,3,0,100,0,1},
      [44]={9,108,7,220,5,26,4,0,117,3,67,8,0,0,226,4,0,0,0,0,0,0,25,0,0,0,55,35,0,0,30,1,0,0,0,0,0,0,0}
    }
    profiles,snapshots,pending,demo.active={},{},nil,true
  end
  function demo.stop()
    db,profiles,snapshots,pending,demo.active=nil,nil,nil,nil,false
  end

  -- Keep a single default set. Only modified profiles occupy extra RAM.
  -- Sliders can be edited and read back, without simulating FC gain math.
  local profileIndex={[112]=11,[94]=11,[140]=11,[92]=11,[111]=15}
  local setters={[202]=112,[95]=94,[204]=111,[141]=140,[93]=92,
    [225]=135,[226]=136,[33]=32,[76]=75,[45]=44}
  local function read(cmd,band)
    if cmd==137 then return bandRow(band) end
    if cmd==138 and band and band>=1 and band<=4 then
      return {band,band*10,0,3,80,48,48+band}
    end
    if cmd==230 then
      local out={12,table.unpack(db[160])}
      out[14]=#db[150]
      for i,v in ipairs(db[150]) do out[14+i]=v end
      return out
    end
    local group=profiles[cmd]
    local raw=group and group[db[150][profileIndex[cmd]]] or db[cmd]
    if raw then return copy(raw) end
  end
  local function write(cmd,data)
    if cmd==250 then return #data==0 end
    if cmd==210 and #data==1 then
      local pos=data[1]>=128 and 15 or 11
      local index=data[1]%128
      if index>=db[150][pos==15 and 25 or 14] then return end
      db[150][pos]=index
    elseif cmd==57 and #data==4 and data[1]==db[56][3] then
      db[56][5],db[56][6],db[56][7]=data[2],math.max(1,data[3]),math.max(1,data[4])
    elseif cmd==85 and #data==3 and data[1]<db[84][8] then
      local p=11+2*data[1]
      db[84][p],db[84][p+1]=data[2],data[3]
    elseif cmd==89 and #data==4 then
      local band,n=math.floor(data[1]/8)+1,data[1]%8
      local row,v=bandRow(band),db[88]
      if not row then return end
      v[2],v[3],v[4],v[5]=band,n+1,data[3],data[4]
      v[6],v[7]=row[14+2*n],row[15+2*n]
    else
      local id=setters[cmd]
      if not id or #data~=(id==44 and 32 or #db[id]) then return end
      local pos=profileIndex[id]
      if pos then
        profiles[id]=profiles[id] or {}
        profiles[id][db[150][pos]]=data
      else
        for i,v in ipairs(data) do db[id][i]=v end
      end
    end
    return true
  end
  function link.send(cmd,payload,band)
    if pending or not demo.active then return false end
    pending={cmd=cmd,data=payload and copy(payload),band=band}
    return true
  end
  function link.reset() pending=nil end
  function link.busy() return pending~=nil end
  function link.sentAt() return pending and pending.time end
  function link.tick(now)
    if not pending then return end
    if not pending.time then pending.time=now return end
    local p=pending
    pending=nil
    if p.data then
      if write(p.cmd,p.data) then return p.cmd,{} end
    else
      local row=read(p.cmd,p.band)
      if row then return p.cmd,row end
    end
    return p.cmd,nil,"FC rejected"
  end

  -- Compact, immutable copies of the available records for each slot.
  local function bank(uid,version,slot)
    if not demo.active then return end
    local key=uid.."_"..version.."_"..slot
    if not snapshots[key] then snapshots[key]={} end
    return snapshots[key]
  end
  local function put(b,i,records)
    local entry={rev=b[i] and b[i].rev+1 or 1,data={}}
    for id,t in pairs(records) do entry.data[id]=string.char(table.unpack(t)) end
    b[i]=entry
  end
  function slots.state(uid,version,slot,i)
    local b=bank(uid,version,slot)
    if b and b[i] then return "ready",b[i].rev end
    return "empty",-1
  end
  function slots.protect(uid,version,slot,records,initial)
    local b=bank(uid,version,slot)
    if not b then return nil,"Demo ended" end
    if not b[1] then put(b,1,records) end
    if initial then
      for id,t in pairs(initial) do
        if not b[1].data[id] then b[1].data[id]=string.char(table.unpack(t)) end
      end
    end
    put(b,2,records)
    return true
  end
  function slots.save(uid,version,slot,records,i,expected)
    if i~=3 and i~=4 and i~=5 then return nil,"Select a Custom slot" end
    local b=bank(uid,version,slot)
    if not b then return nil,"Demo ended" end
    if expected and expected~=(b[i] and b[i].rev or -1) then return nil,"Backup changed. Reopen slots." end
    put(b,i,records)
    return true
  end
  function slots.load(uid,version,slot,i)
    local b=bank(uid,version,slot)
    if not b or not b[i] then return nil,"No matching backup" end
    local data={}
    for id,s in pairs(b[i].data) do data[id]={string.byte(s,1,#s)} end
    return data
  end
end

-- Concatenate after src/backup.lua in the simulator, using a fresh virtual SD.
do
  local _, radio = getVersion()
  assert(radio == "t22-simu", "Use the T22 simulator and an empty SD fixture")
  local uid,version,slot = "A1234567A1234567A1234567","4.5.1","P1R3"
  local path = "/ACRO/V2_"..uid.."_"..version.."_"..slot
  local function fetch(i) return backup.load(uid,version,slot,i) end
  local function state(i) return backup.state(uid,version,slot,i) end
  local function save(t,i) return backup.save(uid,version,slot,t,i) end
  local function protect(n) return backup.protect(uid,version,slot,{[112]={n}}) end
  local function value(i) return assert(fetch(i))[112][1] end
  local function read(p)
    local f = assert(io.open(p,"r"))
    local s = io.read(f,4097)
    io.close(f)
    return s
  end
  local function write(p,s)
    local f = assert(io.open(p,"w"))
    assert(io.write(f,s))
    io.close(f)
  end
  for i=1,5 do assert(state(i)=="empty" and not fetch(i)) end
  local first = {[112]={0,1,255,32,10,13},[111]={17}}
  assert(not save({},3) and not save({[112]={-1}},3) and not save({[112]={256}},3))
  assert(not save({[112]={[1]=1,[3]=2}},3))
  assert(not backup.save(uid,"../",slot,first,3))
  assert(not backup.save(uid,version,"../",first,3))
  for _,bad in ipairs({"B","B0","B4","B11","1B","X3"}) do
    assert(not backup.save(uid,version,slot..bad,first,3))
  end
  for i=1,3 do
    assert(backup.save(uid,version,slot.."B"..i,{[32]={100+i}},3))
  end
  for i=1,3 do
    assert(backup.load(uid,version,slot.."B"..i,3)[32][1]==100+i)
  end
  assert(not backup.save(string.rep("0",24),version,slot,first,3))
  assert(not save(first))
  for _,i in ipairs({0,1,2,3.5,6,"3"}) do assert(not save(first,i)) end
  assert(not fetch(6) and not fstat(path..".A"))

  -- Tuning-only cards are a separate namespace. A renamed old file still fails.
  mkdir("/ACRO")
  local old = "/ACRO/"..uid.."_"..version.."_"..slot..".A"
  local legacy = "ACRO1:A1234567A1234567A1234567_4.5.1_P1R3:" ..
      string.char(1,0,0,0,2,111,0,1,0,17,112,0,6,0,0,1,255,32,10,13,189,11,66,156)
  write(old,legacy)
  assert(state(3)=="empty")
  write(path..".A",legacy)
  assert(state(3)=="bad" and not fetch(3))
  assert(save(first,3))
  local custom = "ACRO2:V2_A1234567A1234567A1234567_4.5.1_P1R3:" ..
      string.char(1,0,0,0,2,111,0,1,0,17,112,0,6,0,0,1,255,32,10,13,165,12,127,213)
  assert(read(path..".A")==custom and read(old)==legacy)
  local t = assert(fetch(3))
  assert(t[111][1] == 17 and #t[112] == 6 and t[112][1] == 0 and t[112][3] == 255)
  assert(state(3)=="ready" and state(4)=="empty" and state(5)=="empty")
  assert(save({[112]={22}},4) and save({[112]={23}},5))
  assert(state(1)=="empty" and state(2)=="empty")

  assert(protect(45) and value(1)==45 and value(2)==45)
  local a,b = path.."_O.A",path.."_O.B"
  local oa,ob = read(a),read(b)
  assert(protect(50) and value(1)==45 and value(2)==50)
  assert(protect(55) and value(1)==45 and value(2)==55)
  assert(read(a)==oa and read(b)==ob and read(path..".A")==custom)
  for i=1,5 do
    assert(state(i)=="ready")
    assert(not backup.load(uid,"4.5.2",slot,i))
    assert(not backup.load(uid,version,"P1R2",i))
    assert(not backup.load("B"..string.sub(uid,2),version,slot,i))
  end
  write(a,"invalid")
  assert(state(1)=="ready" and value(1)==45)
  assert(protect(60) and value(1)==45 and value(2)==60 and read(b)==ob)
  -- First sight of an optional page extends Original exactly once. Current
  -- values in Previous must not silently become the first PID values again.
  local current = {[112]={64},[88]={1,3},[65535]={1}}
  assert(backup.protect(uid,version,slot,current,current))
  local merged = read(a)
  assert(merged==read(b) and merged~=oa)
  assert(value(1)==45 and fetch(1)[88][2]==3 and fetch(1)[65535][1]==1)
  assert(value(2)==64 and fetch(2)[88][2]==3)
  current[88][2]=4
  assert(backup.protect(uid,version,slot,current,current))
  assert(read(a)==merged and read(b)==merged and fetch(2)[88][2]==4)
  -- A cut between the two verified Original writes leaves one stale copy.
  write(b,ob)
  assert(fetch(1)[88][2]==3)
  assert(protect(60) and read(b)==merged and not fetch(2)[88])
  assert(not backup.protect(uid,version,slot,current,{[32]={256}}))
  assert(value(2)==60 and read(a)==merged and read(b)==merged)
  -- Even a valid file from another slot cannot replace a damaged Original.
  write(a,custom)
  write(b,"invalid")
  assert(state(1)=="bad" and not fetch(1) and not protect(65))
  assert(not backup.protect(uid,version,slot,current,current))
  assert(read(a)==custom and read(b)=="invalid" and value(2)==60)

  assert(save({[112]={21}},3))
  assert(value(3)==21 and value(4)==22 and value(5)==23)
  local s = read(path..".B")
  write(path..".B",string.sub(s,1,-3))
  assert(fetch(3)[111][1] == 17)
  write(path..".B",string.sub(s,1,-6).."!"..string.sub(s,-4))
  assert(fetch(3)[111][1] == 17)
  write(path..".A","invalid")
  assert(state(3)=="bad" and not fetch(3))
  local big = {}
  for i=1,12 do
    local data = {}
    for j=1,320 do data[j] = (i+j)%256 end
    big[i+300] = data
  end
  assert(save(big,3))
  local copy = assert(fetch(3))
  for k,data in pairs(big) do
    for i=1,#data do assert(copy[k][i]==data[i]) end
  end
  -- The complete file, including all metadata, must fit in the 4 KiB cap.
  big[13]={}
  for i=1,150 do big[13][i]=255 end
  assert(save(big,3) and #read(path..".B")==4096 and fetch(3)[13][150]==255)
  big[13][151]=255
  assert(not save(big,3))
  assert(fetch(3)[312][320]==76 and value(4)==22 and value(5)==23)
  write(path..".B",read(path..".B").."!")
  assert(not fetch(3)[13] and fetch(3)[312][320]==76)
  local markers = {}
  for i=1,32 do markers[i+3000]={i} end
  assert(save(markers,3) and fetch(3)[3032][1]==32)
  markers[65535]={1}
  assert(not save(markers,3) and not fetch(3)[65535])
  assert(read(old)==legacy)
end

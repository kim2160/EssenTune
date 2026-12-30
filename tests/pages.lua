-- Synthetic, disarmed API 1.46 replies. Not a configuration for flying.
local function zero(n)
  local r={}
  for i=1,n do r[i]=0 end
  return r
end
local function word(r,i,v)
  r[i],r[i+1]=v%256,math.floor(v/256)
end
local pid={45,80,40,47,84,46,45,80,0,50,50,75,40,0,0}
local rates={7,0,67,67,67,0,50,0,0,0,0,7,7,0,0,100,158,7,158,7,158,7,3}
local advanced=zero(61)
advanced[18],advanced[22],advanced[26]=60,80,1
advanced[33],advanced[35],advanced[37]=120,125,120
advanced[40],advanced[41],advanced[43],advanced[44]=30,34,37,20
advanced[48],advanced[49],advanced[58],advanced[59]=100,255,1,65
word(advanced,60,1350)

local tuning=zero(53)
tuning[1]=2
for i=2,9 do tuning[i]=100 end
tuning[18],tuning[19],tuning[36],tuning[37]=1,100,1,100
local filters=zero(49)
filters[1]=250
for i,v in ipairs({75,150,75,150,250,500,250,500}) do
  word(tuning,({20,22,24,26,38,40,42,44})[i],v)
  word(filters,({2,27,34,36,21,23,30,32})[i],v)
end
word(filters,40,300)
word(filters,42,100)
word(filters,46,600)
filters[44],filters[45],filters[48],filters[49]=3,100,5,3

local osd=zero(221)
osd[1],osd[2],osd[8]=49,1,80
osd[171],osd[203],osd[210]=31,2,19
osd[215],osd[216],osd[218],osd[219]=3,1,24,11
word(osd,13,16384+2048+33) -- retain type bit, enable P1
word(osd,103,7*2048+54) -- link quality in all profiles
local vtx={3,5,1,1,0,26,22,1,0,0,0,1,5,8,4}

-- Only instrumented builds expose pages. Older latency baselines lack the
-- restore helper. Use copies and leave the simulated FC and its log untouched.
if tool and tool.pages and tool.pages.api==46 and tool.pages[5].restore then
  local layout,video=tool.pages[5],tool.pages[6]
  local old={table.unpack(osd)}
  assert(#layout.restore(osd,old)==0)
  word(old,13,2*2048+66) -- restore P2 and position but keep the live type
  word(old,103,7*2048+87) -- position-only change
  local jobs=assert(layout.restore(osd,old))
  assert(#jobs==2 and jobs[1].raw==osd and jobs[1].p.write==85)
  local a,b=jobs[1].bytes,jobs[2].bytes
  assert(#a==3 and a[1]==1 and a[2]==66 and a[3]==80)
  assert(#b==3 and b[1]==46 and b[2]==87 and b[3]==56)
  assert(jobs[1].fields[1].start==1 and jobs[1].fields[1].startXY==33)
  assert(jobs[1].fields[3].xy==54 and jobs[2].fields[1].value==1)
  old[2]=2
  assert(not layout.restore(osd,old))
  old[2],old[215]=1,1
  assert(not layout.restore(osd,old))
  old[215]=3
  word(old,103,31)
  assert(not layout.restore(osd,old))

  old={table.unpack(vtx)}
  old[6],old[7]=0,0 -- read-only frequency derives from the band table
  assert(#video.restore(vtx,old)==0)
  old[2],old[3],old[4],old[5]=2,3,4,1
  local changes=assert(video.restore(vtx,old))
  local payload=changes[1].bytes
  assert(#changes==1 and changes[1].p.write==89 and #payload==4)
  assert(payload[1]==10 and payload[2]==0 and payload[3]==4 and payload[4]==1)
  old[15]=5
  assert(not video.restore(vtx,old))
  old[15],old[1]=4,1
  assert(not video.restore(vtx,old))
  local rtc={table.unpack(vtx)}
  rtc[1]=1
  assert(video.restore(rtc,old)[1].bytes[4]==0) -- pit locked for RTC6705
  assert(osd[13]==33 and vtx[2]==5)
end

return {
  [112]=pid,[111]=rates,[140]=tuning,[145]={1,1,1},
  [92]=filters,[84]=osd,[94]=advanced,
  [88]=vtx,
  [150]={125,0,0,0,33,0,0,0,0,0,0,18,0,4,0,0,25,0,0,0,0,0,39,0},
}

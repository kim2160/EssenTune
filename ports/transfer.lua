-- Restore a card first written by the T22. The same FC now has a name and
-- different Roll P / Pitch I. A second unnamed FC must see no saved slots.
-- include peer
local enter,plus,minus=EVT_VIRTUAL_ENTER,EVT_VIRTUAL_NEXT,EVT_VIRTUAL_PREV
local function key(event,n)
  for i=1,n or 1 do
    now=now+5
    assert(tool.run(event or 0)==0)
  end
end
local function open()
  key(enter) key(nil,35)
end
local function connect()
  local before=requests
  nativeFM("AIR*") tool.init() key(nil,preloadSteps)
  assert(requests==before+preloadReads)
  key(minus) open()
end
db[112][1],db[112][5]=47,86
db[160][1]=17
connect()
open() key(plus) key(enter,2) key(nil,100)
assert(#writes==0 and db[112][1]==47 and db[112][5]==86)
db[160][1]=1
db[10]={string.byte("RENAMED QUAD",1,-1)}
connect()
local function restore(slot,p,i)
  local before=#writes
  key(plus,slot-1) open()
  assert(#writes==before)
  key(plus) key(enter,2) key(nil,115)
  assert(#writes==before+2 and writes[before+1]==202 and writes[before+2]==250)
  assert(db[112][1]==p and db[112][5]==i)
  key(enter)
end
restore(1,45,84)
open() restore(5,46,85)
open() restore(1,45,84)
print("PASS T22 SD transfer, other UID blocked, renamed FC restored from Original and Custom 3")

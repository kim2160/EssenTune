-- Run byte-for-byte release, without test-only exports, on the T22 Lua VM.
-- include peer
local function advance(n)
  for i=1,n do now=now+5 assert(tool.run(0)==0) end
end
nativeFM("AIR*")
tool.init()
advance(preloadSteps)
assert(requests==preloadReads and #writes==0)
capture("release-home")
for i=1,14 do
  assert(tool.run(EVT_VIRTUAL_NEXT_PAGE)==0)
  advance(12)
end
capture("release-cycle")
-- Status is local and read-only. Return to slot 1 before rolling to PIDs.
assert(tool.run(EVT_VIRTUAL_ENTER)==0)
advance(8)
capture("release-status")
assert(requests==preloadReads)
assert(tool.run(EVT_VIRTUAL_EXIT)==0)
for i=1,6 do assert(tool.run(EVT_VIRTUAL_NEXT)==0) end
assert(tool.run(EVT_VIRTUAL_ENTER)==0)
advance(20)
assert(requests==preloadReads+3)
capture("release-list")
local function tap(x,y)
  now=now+5
  assert(tool.run(EVT_TOUCH_TAP,{x=x,y=y,tapCount=1})==0)
end
local function tile(i)
  local pos=(homeHits or {[7]={298,208},[9]={82,288},[10]={231,289}})[i]
  tap(pos[1],pos[2])
end
local function keys(...)
  for _,key in ipairs({...}) do
    now=now+5
    assert(tool.run(key)==0)
  end
end
local ok,plus,minus=EVT_VIRTUAL_ENTER,EVT_VIRTUAL_NEXT,EVT_VIRTUAL_PREV
-- Button-only PID commit, including the first automatic backup.
keys(ok,plus,ok,minus,ok,plus,ok) advance(160)
assert(#writes==2 and writes[1]==202 and writes[2]==250 and db[112][1]==46)
local base="/ACRO/V2_010203040506070881C9330A_4.5.1_P1R1"
assert(fstat(base.."_O.A") and fstat(base.."_O.B") and fstat(base.."_P.A"))
keys(ok)
-- Touch-only Original restore, then reverse it using Previous by wheel/ENT.
tile(10) advance(18) tap(210,82) advance(70)
tap(370,289) advance(160) assert(#writes==4 and db[112][1]==45)
tap(231,289)
keys(ok) advance(18) keys(plus,ok) advance(70)
keys(plus,ok) advance(160) assert(#writes==6 and db[112][1]==46)
keys(ok)
-- All three manual slots, no FC edits. Simulate a timeout on a later PID read.
for i,suffix in ipairs({"","_2","_3"}) do
  tile(9) advance(18) tap(211,130+i*48) tap(371,286) advance(70)
  assert(fstat(base..suffix..".A") and #writes==6)
  tap(226,292)
end
tile(10) advance(18) capture("release-full-slots") tap(38,26)
drop=112 tile(7) advance(75)
capture("release-err-timeout")
drop=nil
local finalRequests=requests
nativeFM("AIR")
advance(4)
capture("release-flight")
nativeFM("")
advance(4)
capture("release-lost")
assert(requests==finalRequests and #writes==6)
print("PASS unmodified release: save, Original, Previous, Custom 1-3, read-only flight")
assert(tool.run(EVT_VIRTUAL_EXIT)==1)

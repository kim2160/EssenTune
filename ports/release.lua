-- Keyboard-only smoke test with an unmodified tool and a clean simulated SD.
-- include peer
local enter,back=EVT_VIRTUAL_ENTER,EVT_VIRTUAL_EXIT
local plus,minus=EVT_VIRTUAL_NEXT,EVT_VIRTUAL_PREV
local function key(event,n)
  for i=1,n or 1 do
    now=now+5
    assert(tool.run(event or 0)==0)
  end
end
local function open()
  key(enter)
  key(nil,30)
end
local function confirm(pages)
  key(plus)
  key(enter,pages)
  key(nil,115)
end

nativeFM("AIR")
tool.init()
key()
capture("armed")
key(enter)
key(plus)
assert(requests==0)
nativeFM("AIR*")
key(nil,preloadSteps)
assert(requests==preloadReads and #writes==0)
capture("home")
key(EVT_VIRTUAL_ENTER_LONG)
key(nil,2) key(enter)
capture("design")
key(back)
key(enter)
capture("status")
key(back)
assert(requests==preloadReads)

-- Roll P and Pitch I. Reach Review by scrolling back past the first cell.
key(plus,6)
open()
assert(requests==preloadReads+3)
key(enter) key(plus) key(enter)
key(plus,6)
key(enter) key(plus)
capture("edit")
key(enter)
capture("pid")
key(minus,7) key(enter)
capture("review")
assert(#writes==0)
confirm()
assert(#writes==2 and writes[1]==202 and writes[2]==250)
assert(db[112][1]==46 and db[112][5]==85)
local base="/ACRO/V2_010203040506070881C9330A_4.5.1_P1R1"
assert(fstat(base.."_O.A") and fstat(base.."_O.B") and fstat(base.."_P.A"))
key(enter)

-- Default focus advances through the empty Custom slots after each backup.
key(plus,2)
for _,suffix in ipairs({"","_2","_3"}) do
  open() key(enter)
  confirm()
  assert(fstat(base..suffix..".A") and #writes==2)
  key(enter)
end
key(plus)
open()
capture("slots")
open()
confirm(2)
assert(#writes==4 and db[112][1]==45 and db[112][5]==84)
key(enter)
open() key(plus) open()
confirm(2)
assert(#writes==6 and db[112][1]==46 and db[112][5]==85)
key(enter)

drop=112
key(minus,3) open()
key(nil,75)
capture("error")
local count=requests
nativeFM("AIR")
key(enter,5)
nativeFM("")
key(enter,5)
assert(requests==count and #writes==6)
assert(tool.run(back)==1)
print("PASS unmodified release, keys only, PID save, Original, Previous, Custom 1-3 and flight lock")

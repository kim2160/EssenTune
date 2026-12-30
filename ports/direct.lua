-- A real EdgeTX CRSF queue, a receiver with no FM sensor, and a mock FC.
-- include peer
local expectedWrites=2
local enter,back,plus,minus=EVT_VIRTUAL_ENTER,EVT_VIRTUAL_EXIT,EVT_VIRTUAL_NEXT,EVT_VIRTUAL_PREV
local function key(event,n)
  for i=1,n or 1 do
    now=now+5
    assert(tool.run(event or 0)==0)
  end
end
local function view(name,title)
  local u=live.ui
  if not u then return end
  assert(u.view==name,"Expected "..name..", got "..u.view.." "..(u.dialog and u.dialog.title or ""))
  if title then assert(u.dialog.title==title,u.dialog.title) end
end
local function boot()
  frames={}
  nativeFM("LINK",true)
  local count=requests
  tool.init()
  key()
  view("home")
  if live.ui then assert(not live.tele.hasFM and live.tele.state=="NO FM" and not live.tele.safe) end
  assert(count==requests)
end
-- No configured FM sensor. A stable link starts one read-only sync,
-- with no second sync on idle home, failure, or cancel.
boot()
key(nil,preloadSteps) view("home")
local synced=requests
assert(synced>=preloadReads and #writes==0)
key(nil,140) view("home") assert(requests==synced)
key(plus,2) key(enter) key(nil,6) view("list")
assert(requests==synced+2)
key(back)
boot()
key(nil,12) view("busy") key(back) view("home")
synced=requests
key(nil,100) assert(requests==synced)
boot()
drop=1
key(nil,110) view("dialog","FC check stopped")
drop=nil
key(back) view("home")
synced=requests
key(nil,100) assert(requests==synced)
local function rates()
  boot()
  key(plus,2) key(enter)
end
local function draft()
  rates() key(nil,preloadSteps) view("list")
  key(enter) view("edit") key(plus) key(enter)
  key(minus) key(enter) view("dialog","Save Rates?")
  if live.ui then assert(live.ui.dialog.option==1 and string.match(live.ui.dialog.lines[1],"MSP only")) end
end

-- Neither ARM nor FAILSAFE, missing flags, bad identity nor timeout permits
-- entry to an editor. Try the full edit sequence even after each rejection.
local function blocked(name)
  key(nil,40) view(name)
  key(enter) key(plus) key(enter) key(minus) key(enter) key(plus) key(enter)
  key(nil,65)
  assert(#writes==0)
end
for _,flag in ipairs({1,16}) do
  db[150][7]=flag
  rates() blocked("flight")
end
db[150][7]=0
db[119][5]=nil
rates() blocked("dialog")
db[119][5]=27
drop=150
rates() key(nil,110) view("dialog","FC check stopped")
drop=nil
local uid=db[160]
db[160]={0,0,0,0,0,0,0,0,0,0,0,0}
rates() blocked("dialog")
db[160]=uid
-- Arming while idle in the editor, while confirming and during backup.
rates() key(nil,preloadSteps) view("list")
db[150][7]=1 key(nil,19) view("flight") db[150][7]=0
draft() db[150][7]=1 key(plus) key(enter) key(nil,45)
view("flight") db[150][7]=0
draft()
local realIO=io
io={read=realIO.read,close=realIO.close,open=realIO.open,write=function(...)
  db[150][7]=1
  return realIO.write(...)
end}
key(plus) key(enter) key(nil,75) view("flight")
io=realIO db[150][7]=0
draft() key(plus) nativeFM("") key(enter) view("home")
local beforeLoss=requests
key(nil,39) view("home")
key(nil,11) view("home")
assert(requests==beforeLoss and #writes==0)

-- No FM: read via the physical Rates tile on touch radios, hold through
-- multiple background status polls, then change one value and verify SETs.
boot()
key(enter) view("status") capture("offline-missing") key(back)
if LCD_W==320 then key(plus,2) key(enter)
else
  now=now+5
  assert(tool.run(EVT_TOUCH_TAP,{x=math.floor(298*LCD_W/480),y=math.floor(114*LCD_H/320)})==0)
end
key(nil,preloadSteps) view("list") capture("offline-msp")
local count=requests
key(nil,50) assert(requests>count and #writes==0)
local prev=db[111][1]
key(enter) key(plus) key(enter) key(minus) key(enter) view("dialog","Save Rates?")
key(plus) key(enter) key(nil,120)
view("dialog","Saved and checked")
assert(#writes==2 and writes[1]==204 and writes[2]==250 and db[111][1]==prev+1)
count=requests
key(nil,90) assert(requests==count)
capture("offline-verified")
key(enter) view("home")
assert(tool.run(back)==1)

-- A stale FM reading is not a missing sensor. Never downgrade a running
-- session to MSP-only mode when the FM sensor stops updating.
nativeFM("AIR")
local get=getSourceValue
function getSourceValue(id)
  local val,valid,fresh=get(id)
  if type(val)=="string" then return val,valid,false end
  return val,valid,fresh
end
tool.init() key(nil,40) key(plus,2) key(enter) key(nil,40)
view("dialog","Flight mode expired") assert(requests==count)
getSourceValue=get
tool.init() key() view("flight")
nativeCRSF("rx",0x21,{65,73,82,42,0}) -- AIR* through EdgeTX's CRSF parser
key(nil,preloadSteps) view("home")
assert(requests==count+preloadReads and #writes==2)
print("PASS NO FM, disarm checks, SET rates + EEPROM, stale FM guards")

-- Check firmware identity before any editable page, with and without FM.
-- include peer
-- include firmware_fixture
local expectedWrites=0
local enter,back,plus,minus=EVT_VIRTUAL_ENTER,EVT_VIRTUAL_EXIT,EVT_VIRTUAL_NEXT,EVT_VIRTUAL_PREV
local function key(e,n)
  for i=1,n or 1 do
    now=now+5
    assert(tool.run(e or 0)==0)
  end
end
local function expect(name)
  if not live.ui then return end
  local u=live.ui
  assert(u.view==name,"Expected "..name..", got "..u.view.." "..(u.dialog and u.dialog.lines[1] or ""))
end
local send,last=crossfireTelemetryPush
function crossfireTelemetryPush(kind,data)
  last=data[5]
  return send(kind,data)
end
-- Rejection selects the ordinary pair. Invalid or unsafe data must
-- stop navigation. A late status requires two new checks.
local function warm(mode)
  firmwareFixture(49)
  if mode then nativeFM("AIR*") else nativeFM("LINK",true) end
  tool.init() key(nil,preloadSteps) expect("home")
  key(plus,2) key(enter)
  assert(last==230 and frames[1] and frames[1][5]==230)
  return frames[1]
end
local function testPair(mode)
  local r=warm(mode)
  r[3]=r[3]+128
  local before=requests
  key() assert(last==160) key() assert(last==150)
  key() assert(last==111) key() expect("list")
  assert(requests==before+3)
  key(back) key(enter)
  assert(last==160) key(nil,4) expect("list")
  for _,pos in ipairs({6,7,19,35}) do
    r=warm(mode)
    if live.ui then assert(live.tele.hasFM==mode) end
    r[pos]=r[pos]+1 -- UID length, UID, status length, extension length
    key(nil,4) expect("dialog") assert(last==230)
  end
  for _,flag in ipairs({1,16}) do
    r=warm(mode)
    r[26]=flag -- status starts at 20, flight flags at status byte 7
    key(nil,4) expect("flight") assert(last==230)
  end
end
-- Use a blank model before creating the FM sensor in the simulator.
testPair(false)
warm(false)
now=now+76
key() expect("busy") assert(last==160 and #writes==0)
key() assert(last==150)
key(nil,8) assert(last==160)
key() assert(last==150)
key() assert(last==111)
key() expect("list") assert(#writes==0)
firmwareFixture(46)

-- Unsupported API levels must stop after identification on initial load
-- and on explicit retries. Local status still opens without another GET.
for _,withFM in ipairs({false,true}) do
  for _,api in ipairs({45,50}) do
    db[1][3]=api
    if withFM then nativeFM("AIR*") else nativeFM("LINK",true) end
    local before=requests
    tool.init() key(nil,50) expect("dialog")
    if live.ui then
      assert(live.tele.hasFM==withFM)
      local d=live.ui.dialog
      assert(d.alert and d.title=="Unsupported firmware" and d.lines[1]=="FC reports MSP API 1."..api)
    end
    if api==50 and withFM then capture("offline-unsupported") end
    key(back) key(nil,40) expect("home")
    key(enter) expect("status") key(back)
    assert(requests==before+1 and last==1)
    key(plus,2) key(enter) key(nil,30) expect("dialog")
    assert(requests==before+2 and last==1 and #writes==0)
  end
end
db[1][3]=46
print("PASS incompatible API 1.45 and 1.50 with and without FM, no configuration traffic")
testPair(true)
print("PASS MSP 230 fallback, malformed lengths, swapped UID, armed, failsafe and late replies")

local function start(api,mode)
  local version=firmwareFixture(api)
  nativeFM(mode or "AIR*")
  tool.init()
  return version
end
local function failAfterDiscovery(expected)
  key(nil,50) expect("dialog")
  assert(last==expected and #writes==0,"Unexpected command after malformed identity")
  if live.ui then assert(live.ui.dialog.alert and not live.ui.dialog.go) end
end
local function draft(api,battery)
  start(api,api==46 and "AIR*" or api==47 and "ANGL!" or "AIR?")
  key(nil,preloadSteps) expect("home")
  if battery then key(EVT_VIRTUAL_NEXT_PAGE) end
  key(plus,2) key(enter) key(nil,22) expect("list")
  key(enter) key(plus) key(enter) key(minus) key(enter) expect("dialog")
  if live.ui then assert(live.ui.dialog.go and live.ui.dialog.option==1) end
end
local function confirmBlocked(reason)
  key(plus) key(enter) key(nil,36)
  if reason then
    expect("dialog")
    if live.ui then
      assert(live.ui.dialog.alert and live.ui.dialog.lines[1]==reason,live.ui.dialog.lines[1])
    end
  else expect("flight") end
  assert(#writes==0,"Unexpected SET")
end
for api=46,49 do
  start(api) db[2][1]=88 failAfterDiscovery(2)
  start(api) db[3][2]=1 failAfterDiscovery(3)
  start(api) db[150][#db[150]]=nil failAfterDiscovery(150)
  if api>=47 then
    start(api) db[3][4]=db[3][4]+1 failAfterDiscovery(3)
    start(api) db[3][5]=88 failAfterDiscovery(3)
    start(api) db[150][25]=0 failAfterDiscovery(150)
  end
  if api>=48 then
    start(api) db[150][27]=3 failAfterDiscovery(150)
    draft(api,true) db[150][27]=1 confirmBlocked("Active profiles changed")
  end
  -- Reflash while the same FC UID and PID/rate profile are still present.
  draft(api) firmwareFixture(api==49 and 48 or api+1)
  confirmBlocked("Firmware changed. Reconnect.")
  draft(api) db[150][7]=1 confirmBlocked()
  draft(api) db[150][7]=16 confirmBlocked()
  draft(api) db[160][5]=42 confirmBlocked("Aircraft ID changed")
  draft(api) db[111][1]=db[111][1]+2 confirmBlocked("Values changed. Reload page.")
  local version=start(api,api==46 and "AIR*" or api==47 and "AIR!" or "ACRO?")
  -- STATUS_EX includes two additional bytes of mode bits before its suffix.
  table.insert(db[150],17,0) table.insert(db[150],17,0) db[150][16]=2
  key(nil,preloadSteps) expect("home")
  key(enter) expect("status") capture("offline-api"..api)
  if live.ui then
    assert(live.pages.api==api and live.tele.safe)
    local p=live.pages
    assert(p.firmware(api,db[3])==version)
    assert(p.status(db[150])=="P1R1")
    local osd=p[5].decode(db[84])
    assert(osd and osd[1].xy==33 and osd[1].value==1)
    local count,idx=p.osdProfiles(db[84])
    assert(count==3 and idx==1)
    if api>=48 then
      local r={table.unpack(db[135])}
      r[13],r[14]=0,0
      assert(p[11].check(r))
      local f=assert(p[11].decode(r))
      assert(f[11].locked and f[11].choices[0]=="Auto")
      f[2].value=f[2].value+1
      local sent,why=p[11].encode(r,f)
      if api==49 then assert(not sent and why=="Cannot preserve auto hover")
      else assert(sent[13]==0 and sent[14]==0) end
    end
    if api==49 then
      -- A valid edit must not cause unrelated values to be clamped.
      for _,a in ipairs({{1,12,9},{8,35,233,3},{2,17,199,0}}) do
        local page=p[a[1]]
        local r={table.unpack(db[page.read])}
        r[a[2]]=a[3]
        if a[4] then r[a[2]+1]=a[4] end
        local f=assert(page.decode(r))
        f[1].value=f[1].value+1
        assert(not page.encode(r,f),"Expected range guard on "..page.name)
      end
    end
    for _,id in ipairs({1,2,3,4,5,6,7,8,11,12,13,14,15}) do
      local page=p[id]
      local short={table.unpack(db[page.read])}
      assert(page.decode(short))
      short[#short]=nil
      assert(not page.decode(short),"Truncated MSP "..page.read)
    end
  end
  assert(#writes==0)
end
print("PASS 4 APIs, flight flags, FM suffixes, version and battery swaps, no writes")

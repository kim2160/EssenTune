-- Run with the native EdgeTX link, isolated virtual SD and a synthetic FC.
-- Validate the SET payload on the wire independently of the peer's decoder.
-- include peer
-- include firmware_fixture
local ui,expectedWrites=live.ui,0
local enter,back,pg=EVT_VIRTUAL_ENTER,EVT_VIRTUAL_EXIT,EVT_VIRTUAL_NEXT_PAGE
local plus,minus=EVT_VIRTUAL_NEXT,EVT_VIRTUAL_PREV
local api,version,refuse,sequence,packet,drift
local reads,last={},{}
local send,respond=crossfireTelemetryPush,reply
local function same(a,b,context)
  assert(a and b and #a==#b,context.." length")
  for i,v in ipairs(b) do assert(a[i]==v,context.." byte "..i) end
end
function reply(cmd,data)
  if cmd==56 and refuse then
    respond(cmd,{})
    frames[#frames][3]=frames[#frames][3]+128 -- MSP error
  else respond(cmd,data) end
end
function crossfireTelemetryPush(kind,data)
  local n=requests
  local ok=send(kind,data)
  if requests>n then
    local cmd=tx[2]
    if kind==0x7A then
      reads[cmd]=(reads[cmd] or 0)+1
      last[cmd]=#writes
    else
      assert(sequence and sequence[#writes-expectedWrites]==cmd,"Unexpected SET "..cmd)
      if cmd==57 then
        same({table.unpack(tx,3,#tx-1)},packet,"SET 57")
        assert(last[32]==expectedWrites and last[56]==expectedWrites,"Missing source/scale preflight")
      elseif cmd==250 and drift then
        db[56][6]=17 -- desired scale but wrong divider on the FC's next GET
      end
    end
  end
  return ok
end
local function step(event,count,t)
  for i=1,count or 1 do
    now=now+5
    assert(tool.run(event or 0,t)==0,"Unexpected EXIT")
  end
end
local function tap(x,y)
  step(EVT_TOUCH_TAP,1,{x=math.floor(x*LCD_W/480+.5),y=math.floor(y*LCD_H/320+.5),tapCount=1})
end
local function view(name,title)
  if not ui then return end
  local d=ui.dialog
  assert(ui.view==name and (not title or d and d.title==title),
         version.." expected "..(title or name)..", got "..ui.view.." "..(d and d.title or ""))
end
local function snap(label) capture("v"..api.."-"..label) end
local function connect()
  version=firmwareFixture(api)
  if api>=48 then db[150][27]=2 end -- active third battery profile
  if withFM then nativeFM("AIR*") else nativeFM("LINK",true) end
  local before=reads[56]
  tool.init() step(nil,preloadSteps) view("home")
  assert(reads[56]==before,"Unexpected background calibration read")
  if ui then assert(live.pages.api==api and (not not live.tele.hasFM)==withFM) end
  step(pg) step(plus,2)
end
local function open(scale,touch)
  local before=reads[56] or 0
  if touch then tap(110,155) else step(enter) end
  step(nil,drop and 58 or 9) view("list")
  assert((reads[56] or 0)==before+(db[32][6]==1 and 1 or 0),"Unexpected ADC requests")
  if ui then
    assert(ui.pageId==13 and ui.index==1)
    assert(#ui.fields==(scale and 5 or 4),"Unexpected battery field count "..#ui.fields)
    if scale then
      local f=ui.fields[5]
      assert(f.name=="VBAT Scale" and f.start==scale and f.value==scale and not f.locked)
    end
  end
  assert(#writes==expectedWrites)
end
local function edit(index,touch)
  if touch then
    if index==5 then tap(50,224) end
    tap(50,index==5 and 224 or 72)
  else step(plus,index-1) step(enter) end
  view("edit")
  if ui then assert(ui.index==index) end
  if touch then tap(435,138) tap(415,284)
  else step(plus) step(enter) end
  view("list")
  if ui then assert(ui.fields[index].value==ui.fields[index].start+1) end
end
local function review(cell,scale,touch)
  if cell then edit(1,touch) end
  if scale then edit(5,touch) end
  if touch then tap(435,284)
  else step(scale and plus or minus) step(enter) end
  view("dialog","Save Battery?")
  if ui then
    local d=ui.dialog
    assert(d.go and d.option==1)
    local fields={}
    for _,v in ipairs(d.lines) do if type(v)=="table" then fields[v[1]]=true end end
    assert((not not fields["VBAT Scale"])==scale and (not not fields["Cell min"])==cell)
  end
  step(pg,5) -- reach last confirmation page on both layouts
  if not touch then step(plus) end
  assert(#writes==expectedWrites)
end
local function confirm(commands,scaleBytes,touch,fail)
  sequence,packet=commands,scaleBytes
  last={}
  if touch then tap(430,285) else step(enter) end
  step(nil,120)
  expectedWrites=expectedWrites+#commands
  assert(#writes==expectedWrites,"Expected "..expectedWrites.." writes, got "..#writes)
  sequence,packet=nil,nil
  if fail then
    view("dialog")
    if ui then assert(ui.dialog.alert and not ui.dialog.go) end
  else
    view("dialog","Saved and checked")
    if commands[1]==33 then assert(last[32]==expectedWrites,"No cell readback") end
    if scaleBytes then assert(last[56]==expectedWrites,"No scale readback") end
  end
  step(enter) view("home")
end
local function valid()
  connect()
  local battery={table.unpack(db[32])}
  open(110) snap("enabled")
  review(false,true) snap("review")
  confirm({57,250},{10,111,10,1})
  same(db[32],battery,"Scale changed battery settings")
  same(db[56],{1,5,10,0,111,10,1},"Default ADC")
  open(111) step(back)

  -- A reordered response with different divider and multiplier on VBAT.
  -- Only the scale byte of sensor 10 changes, including with a cell edit.
  local meters={3,5,11,0,80,12,1,5,10,0,124,16,3,5,12,0,88,14,2}
  db[56]={table.unpack(meters)}
  local touch=LCD_W~=320
  open(124,touch)
  review(true,true,touch) snap("combined")
  confirm({33,57,250},{10,125,16,3},touch)
  meters[11]=125
  battery[1],battery[8]=34,79
  same(db[56],meters,"Multiple sensors")
  same(db[32],battery,"Combined battery")
end
local function unsupported()
  local good=db[56]
  for i,meters in ipairs({
    {},{0},{1,5,11,0,110,10,1},{1,5,10,1,110,10,1},
    {1,5,10,0,110,10},{2,5,10,0,110,10,1},
    {2,5,10,0,100,10,1,5,10,0,120,12,2},
    {1,5,10,0,110,0,1},{1,5,10,0,110,10,0},
  }) do
    db[56]=meters
    open()
    if i==1 then snap("missing") end
    step(plus,4)
    if ui then assert(ui.index==1,"Hidden scale reachable by wheel") end
    step(back)
  end
  db[56]=good
  for _,source in ipairs({0,2}) do db[32][6]=source open() step(back) end
  db[32][6]=1
  refuse=true open() step(back) refuse=nil
  drop=56 open() step(back) drop=nil
  -- A missing optional sensor cannot prevent saving a valid cell edit.
  db[56]={1,5,10,0,110,10}
  open() review(true,false)
  confirm({33,250})
  assert(db[32][8]==80)
end
local function stale()
  for _,change in ipairs({"scale","combined","source","divisor","missing"}) do
    connect() open(110)
    review(change=="combined",true)
    if change=="source" then db[32][6]=2
    elseif change=="scale" or change=="combined" then db[56][5]=116
    elseif change=="divisor" then db[56][6]=12
    else db[56]={} end
    -- All preflight checks must pass before even the first SET.
    confirm({},nil,false,true)
    assert(db[32][8]==78 and last[32]==expectedWrites)
  end
  if api>=48 then
    connect() open(110) review(true,true)
    db[150][27]=1 -- another battery profile became active
    confirm({},nil,false,true)
  end
  connect() open(110) review(false,true)
  ignore=57 -- successful transport ACK, unchanged mock FC
  confirm({57,250},{10,111,10,1},false,true)
  ignore=nil
  assert(db[56][5]==110 and last[56]==expectedWrites,"Missing mismatch verification")
  connect() open(110) review(false,true)
  drift=true
  confirm({57,250},{10,111,10,1},false,true)
  drift=nil
  assert(db[56][5]==111 and db[56][6]==17 and last[56]==expectedWrites)
end
for minor=46,49 do
  api=minor
  valid()
  unsupported()
  stale()
  assert(#frames==0)
  print("PASS scale API 1."..api.." "..version)
end

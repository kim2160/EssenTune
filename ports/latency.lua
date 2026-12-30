-- T22 virtual clock. Each reply starts one tick after the final TX fragment,
-- plus any configured extra delay. Continuations take one tick each.
-- include peer
-- include firmware_fixture
local expectedWrites=2
local enter,back,plus,minus=EVT_VIRTUAL_ENTER,EVT_VIRTUAL_EXIT,EVT_VIRTUAL_NEXT,EVT_VIRTUAL_PREV
local version=firmwareFixture(api)
local send,receive=crossfireTelemetryPush,crossfireTelemetryPop
local due,index,trace=0,0,{}

function crossfireTelemetryPush(kind,data)
  local before=requests
  local ok=send(kind,data)
  if requests>before then
    due=now+5+extraMS/10
    local op=(kind==0x7A and "G" or "W")..tx[2]
    if tx[2]==230 then op=op.."("..table.concat(tx,"+",3,#tx-1)..")" end
    trace[#trace+1]=op
  end
  return ok
end
function crossfireTelemetryPop()
  if now>=due then return receive() end
end
local function step(event,count)
  for n=1,count or 1 do
    now=now+5
    assert(tool.run(event or 0)==0,version.." unexpected EXIT")
  end
end

-- Observe transitions on a test-export build, then replay the exact same
-- events against the unmodified download. Compare requests and LCD in Python.
local function measure(name,id)
  index=index+1
  local start=now
  local view=id and "list" or name=="Warmup" and "home" or "dialog"
  trace={}
  step(name~="Warmup" and enter or nil)
  if live.ui then
    local ui=live.ui
    while ui.view~=view or #trace==0 do
      assert(ui.view~="dialog" and now-start<3000,
        version.." "..name.." stopped at "..ui.view.." "..(ui.dialog and ui.dialog.title or ""))
      step()
    end
    if id then assert(ui.pageId==id and ui.fields and not ui.preview,name) end
    if view=="dialog" then assert(ui.dialog.title=="Saved and checked",ui.dialog.title) end
    assert(live.pages.api==api and (not not live.tele.hasFM)==withFM)
  else
    -- The unmodified release must switch screens on this exact tick.
    local ticks=assert(schedule[index])
    assert(ticks>=2)
    step(nil,ticks-2)
    capture("before-"..name)
    step()
  end
  assert(#trace>0 and #frames==0,name.." unfinished transaction")
  local ticks=math.floor((now-start)/5)
  -- Startup includes the first sample. Menu and save timing starts at ENTER.
  local ms=(now-start)*10-(name=="Warmup" and 0 or 50)
  print("BENCH "..name.." "..ticks.." "..ms.." "..table.concat(trace,","))
  capture(name)
end

if withFM then nativeFM("AIR*") else nativeFM("LINK",true) end
tool.init()
measure("Warmup")
for _,item in ipairs({{"Profiles",7},{"Rates",2},{"Tuning",3},{"VTX",6},
                         {"OSD",5},{"PIDs",1},{"Filters",4},{"GPSRescue",11},
                         {"GPSPIDs",12},{"Battery",13},{"Failsafe",14},{"Receiver",15}}) do
  step(item[2]==11 and EVT_VIRTUAL_NEXT_PAGE or plus)
  measure(item[1],item[2])
  if item[2]==2 then
    local old=db[111][1]
    step(enter) step(plus) step(enter) -- first rate, one increment
    step(minus) step(enter) step(plus) -- Review, select Save to FC
    assert(#writes==0)
    measure("RatesSave")
    assert(#writes==2 and writes[1]==204 and writes[2]==250 and db[111][1]==old+1)
    step(enter)
  else step(back) end
end

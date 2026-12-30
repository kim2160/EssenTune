-- Keyboard-only OSD and rate-type round trips on a private virtual SD.
-- include peer
local expectedWrites=6
local enter,back=EVT_VIRTUAL_ENTER,EVT_VIRTUAL_EXIT
local plus,minus=EVT_VIRTUAL_NEXT,EVT_VIRTUAL_PREV
local nextPage,prevPage=EVT_VIRTUAL_NEXT_PAGE,EVT_VIRTUAL_PREV_PAGE
local ui=live.ui
local function step(event,n)
  for i=1,n or 1 do
    now=now+5
    assert(tool.run(event or 0)==0,"Unexpected exit during OSD or Rates edit")
  end
end
local function expect(view,title)
  if not ui then return end
  assert(ui.view==view,"Expected "..view..", got "..ui.view.." "..(ui.dialog and ui.dialog.title or ""))
  if title then assert(ui.dialog.title==title,"Unexpected dialog: "..ui.dialog.title) end
end
local function open(view)
  step(enter) step(nil,40) expect(view)
end
local function checkBytes(cmd,original,changes)
  assert(#db[cmd]==#original)
  for k,v in ipairs(original) do
    assert(db[cmd][k]==(changes[k] or v),"Unexpected byte "..k.." in MSP "..cmd)
  end
end

-- Check the real outgoing command and the subsequent readback even when
-- the tool has no test exports. The fake peer only applies one OSD word.
local send,readback=crossfireTelemetryPush,{}
function crossfireTelemetryPush(kind,d)
  if kind==0x7A and writes[#writes]==250 then readback[d[5]]=#writes end
  if kind==0x7C and d[3]>=0x30 and d[5]==85 then
    assert(d[4]==3 and d[6]==1 and d[7]==66 and d[8]==80,"Expected Battery, P2, type 1, x2 y2")
  end
  return send(kind,d)
end
local function save(title,n,cmd,read)
  expect("dialog",title)
  if ui then assert(ui.dialog.go and ui.dialog.option==1) end
  assert(#writes==n-2)
  step(nextPage,4) -- clamp at the last page on longer reviews
  step(plus) step(enter) step(nil,120)
  expect("dialog","Saved and checked")
  assert(#writes==n and writes[n-1]==cmd and writes[n]==250 and readback[read]==n)
  step(enter) expect("home")
end

nativeFM("AIR*")
tool.init() step(nil,preloadSteps) expect("home")
assert(requests==preloadReads and #writes==0)
local osd={table.unpack(db[84])}
step(plus,5) open("list")
if ui then assert(ui.pageId==5 and ui.index==1 and ui.fields[1].xy==33) end
step(enter) expect("edit")
step(plus) -- pending visibility P1 -> P2
local function move()
  step(nextPage) expect("position")
  step(plus)
  if ui then assert(ui.pos.axis==1 and ui.pos.x==2 and ui.pos.y==1) end
  step(nextPage) step(plus)
  if ui then assert(ui.pos.axis==2 and ui.pos.x==2 and ui.pos.y==2) end
end
move() step(back) expect("edit")
if ui then assert(ui.edit==2 and ui.fields[1].value==1 and ui.fields[1].xy==33) end
move() capture("offline-position")
step(enter) expect("list")
if ui then assert(ui.fields[1].value==2 and ui.fields[1].xy==66) end
step(plus) step(enter) expect("dialog","One change per save")
step(enter) expect("list")
step(minus) step(minus) step(enter)
checkBytes(84,osd,{})
save("Save OSD?",2,85,84)
checkBytes(84,osd,{[13]=66,[14]=80}) -- type bit 14 stays set, profile bit 12 on
print("PASS OSD cancel, visibility plus X/Y, single-item lock, SET 85 and readback")

local rates={table.unpack(db[111])}
step(minus,3) open("list")
step(prevPage)
if ui then assert(ui.pageId==2 and ui.group==3 and ui.index==1) end
local function changeType()
  step(enter) expect("edit")
  step(plus) step(enter) expect("dialog","Change rate type?")
  if ui then assert(ui.dialog.go and ui.dialog.option==1) end
end
changeType() step(enter) expect("list")
if ui then assert(ui.group==3 and ui.fields[1].value==3 and ui.fields[2].value==7) end
changeType() step(plus) step(enter) expect("list")
capture("offline-rate-type")
if ui then assert(ui.group==3 and ui.fields[1].value==4 and ui.fields[2].value==100) end
step(plus) step(enter)
checkBytes(111,rates,{})
save("Save Rates?",4,204,111)
checkBytes(111,rates,{[1]=100,[12]=100,[13]=100,[23]=4})

-- Restore the actual old coefficients, not just the old type's defaults.
step(minus,3) open("slots")
step(plus) open("dialog")
save("Restore Previous?",6,204,111)
checkBytes(111,rates,{})
checkBytes(84,osd,{[13]=66,[14]=80})
print("PASS Actual to Quick confirmation, SET 204 and Previous restore with exact coefficients")

if live.pages then
  local p=live.pages[5]
  local fields=assert(p.decode(osd))
  fields[1].xy=34
  local packed=assert(p.encode(osd,fields))
  assert(#packed==3 and packed[1]==1 and packed[2]==34 and packed[3]==72)
  fields[2].value=1
  assert(not p.encode(osd,fields),"Allowed edits to two OSD elements")
  fields[2].value=0
  for _,xy in ipairs({-1,30,16*32,1024}) do
    fields[1].xy=xy
    assert(not p.encode(osd,fields),"Accepted invalid position "..xy)
  end
  p=live.pages[2]
  fields=assert(p.decode(rates))
  fields[1].value=4
  assert(not p.encode(rates,fields),"Unconfirmed rate type was accepted")
end

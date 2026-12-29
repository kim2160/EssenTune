-- PA01 screen study. No telemetry, configuration writes or file access.
local dirty=true
local function init()
  style,focus,state,dirty=12,7,"home",true
  resetGains()
end
local function run(event)
  if LCD_W~=320 or LCD_H~=240 then return 1 end
  local turn=event==EVT_VIRTUAL_NEXT and 1 or event==EVT_VIRTUAL_PREV and -1 or 0
  local page=event==EVT_VIRTUAL_NEXT_PAGE and 1 or event==EVT_VIRTUAL_PREV_PAGE and -1 or 0
  local ok,back=event==EVT_VIRTUAL_ENTER,event==EVT_VIRTUAL_EXIT
  local undo=event==EVT_VIRTUAL_ENTER_LONG
  if undo then killEvents(event) end
  if not (dirty or ok or back or undo or turn~=0 or page~=0) then return 0 end
  if state=="home" then
    if back then return 1
    elseif page~=0 then
      style=(style-1+page)%14+1
      palettes={}
    elseif ok then
      if focus==7 then resetGains() state="pid" else state="info" end
    else focus=(focus-1+turn)%10+1 end
  elseif state=="info" then
    if ok or back then state="home" end
  elseif state=="pid" then
    local n=#changes()>0 and 16 or 15
    if back then state="home"
    elseif (ok and idx==16) or (page~=0 and n==16) then state="review" reviewIndex=1
    elseif ok then state="detail" edit=values[idx]
    elseif undo and idx<=15 then values[idx]=original[idx]
    else idx=(idx-1+turn)%n+1 end
  elseif state=="detail" then
    if back then state="pid"
    elseif ok then values[idx]=edit state="pid"
    elseif undo then edit=original[idx]
    else edit=math.max(0,math.min(idx%5==0 and 2000 or 250,edit+turn+10*page)) end
  elseif state=="review" then
    if back then state="pid"
    elseif ok then state="home" resetGains()
    else reviewIndex=(reviewIndex-1+turn)%#changes()+1 end
  end
  if state=="home" then homeScreen()
  elseif state=="pid" then matrix()
  elseif state=="detail" then detail()
  elseif state=="review" then review()
  else
    band("EssenTune","PA01   /   DEMO")
    centered(160,79,names[focus],accent,mid)
    centered(160,122,"Home and PID demo only.",fg,bold)
    centered(160,150,"Open PIDs to try the wheel.",sub,small)
    hint("RTN  Back","No FC writes","ENT  Back")
  end
  dirty=false
  return 0
end
return {init=init,run=run}

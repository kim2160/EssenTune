local function homeHeader()
  return ui.craftName,num(tele.v,"%.1f").." V",num(tele.lq).."%",
    fc.ready and "DISARMED" or "NOT READY",string.format("%02d/14",style),backupText
end

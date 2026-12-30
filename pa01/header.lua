local function homeHeader()
  return fc.cold and not fc.ready and "Hold ENT: Style" or ui.craftName,num(tele.v,"%.1f").." V",num(tele.lq).."%",
    fc.badge(),string.format("%02d/14",style),fc.notice(),true
end

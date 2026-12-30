-- toolName = TNS|EssenTune Demo|TNE
-- FlySky PA01 / 320x240. Interface demo with local sample values only.
local letter="ACRO"
local scaledLCD=false
local style,focus=12,7
local art, palettes,render={},{},{}
local rgb, fill, drawText = lcd.RGB, lcd.drawFilledRectangle, lcd.drawText
local floor, sin, cos, sqrt = math.floor, math.sin, math.cos, math.sqrt
local small,bold,mid,tiny=SMLSIZE,BOLD,MIDSIZE,TINSIZE

local function round(x) return floor(x+0.5) end
-- Keep spokes and needles on their circular dials across aspect ratios.
local dialScale=LCD_W==320 and 1 or (LCD_H/320)/(LCD_W/480)

local function blend(a, b, k)
  local function channel(n)
    local u,v = floor(a/n)%256, floor(b/n)%256
    return floor(u+(v-u)*k+0.5)*n
  end
  return channel(65536) + channel(256) + channel(1)
end

local function ramp(base, colors)
  local p = {}
  for i,c in ipairs(colors) do
    for j=1,5 do p[#p+1] = rgb(blend(base,c,j/5)) end
  end
  return p
end

local function setColors(base,accent)
  return ramp(base,{accent,blend(base,accent,0.55),blend(base,accent,0.25)})
end

-- The A-Z logo font and menu icons are embedded in this file.
local function stamp(name,x,y,p)
  local s,byte = art[name],string.byte
  for i=1,#s,4 do
    local dx,dy,n,index = byte(s,i,i+3)
    fill(x+dx-40,y+dy-40,n-40,1,p[index-40])
  end
end

local function label(x,y,s,c,font)
  if scaledLCD then drawText(x,y,s,rgb(c),font or 0)
  else drawText(x,y,s,rgb(c)+(font or 0)) end
end

local function centered(x,y,s,c,font)
  local w = lcd.sizeText(s,font or 0)
  label(x-floor(w/2),y,s,c,font)
end


local function right(x,y,s,c,font)
  label(x-lcd.sizeText(s,font or 0),y,s,c,font)
end

local function box(x,y,w,h,c)
  fill(x,y,w,h,rgb(c))
end
local function line(x,y,xx,yy,c)
  lcd.drawLine(round(x),round(y),round(xx),round(yy),SOLID,rgb(c))
end
local function dot(x,y,r,c)
  lcd.drawFilledCircle(x,y,r,rgb(c))
end
local function panel(x,y,w,h,r,c)
  local f=rgb(c)
  if h>r*2 then fill(x,y+r,w,h-r*2,f) end
  for i=0,r-1 do
    local d=round(r-sqrt(r*r-(r-i-.5)^2))
    fill(x+d,y+i,w-2*d,1,f)
    fill(x+d,y+h-1-i,w-2*d,1,f)
  end
end
local function fade(x,y,w,h,r,top,bottom)
  for i=0,h-1 do
    local j=math.min(i,h-1-i)
    local d=j>=r and 0 or round(r-sqrt(r*r-(r-j-.5)^2))
    box(x+d,y+i,w-d*2,1,blend(top,bottom,i/(h-1)))
  end
end
local function glyph(name,x,y,base,fg)
  local p=palettes[base]
  if not p then p={} palettes[base]=p end
  if not p[fg] then p[fg]=setColors(base,fg) end
  stamp(name,x,y,p[fg])
end
local function gauge(x,y,r,c)
  -- Read-only instruments. Match the regular and compact icon extents.
  lcd.drawAnnulus(x,y,r-3,r,230,130,rgb(c))
  for i=0,4 do
    local a=(145+i*55)*math.pi/180
    line(x+dialScale*(r-5)*cos(a),y+(r-5)*sin(a),x+dialScale*(r-3)*cos(a),y+(r-3)*sin(a),c)
  end
  local d=round(r*.5)
  for n=-1,1 do line(x+n,y,x+d+n,y-d,c) end
  dot(x,y,3,c)
end
local function fit(s,w,font)
  if lcd.sizeText(s,font or 0)<=w then return s end
  local n=#s
  repeat
    n=n-1
    while n>0 and floor(string.byte(s,n+1)/64)==2 do n=n-1 end
  until n==0 or lcd.sizeText(string.sub(s,1,n).."..",font or 0)<=w
  return string.sub(s,1,n)..".."
end

art = {
  A=[==[.(),/(.--))*.)/-5))*-*)+.*/-5*)+-+),.+/-5+),6+)),,))-,1-6,)*,-)*--,-1-*,3-+-6-)+,.),-.+-0.),1.)*2.),3.,-+/)),/,-0/),2/)+3/,-7/)*+0)*,0,-00)*20))30,-70)++1),,1,-01))31,-71),81))*2))+2,-/2),02))32),42,-82))*3)*+3,-/3),03+*33),43,-83)+*4),+46-)5))*5),+56-95)))6)**67-96)*)7)+*7--/7),07,+47--97),:7))(8)))8),*8,-.8),48)+58--:8))(9)*)9--.9)*49))59--:9)+(:),):--.:))5:--::),]==],
  B=[==[((6-6(),7())()8-8))+(*9-9*)*(+9-9+),(,---,)+.,-)3,)*4,),5,,-9,),:,))(-----)*4-)*5-,-9-),:-))(.---.)*4.)+5.,-9.),:.))(/---/),./.*4/),5/,-9/)+(09-90))(18-81),91))(29-92)+(3---3),.3.*43)+53--:3)*(4---4)*54--:4),(5---5)*55.-(6---6)+.6.)46)+56.-(7:-:7),(8:-:8)*(99-99)+(:7-7:),8:)*]==],
  C=[==[-()).()+/(),0(+-3(*,5())+))),))+-)1-6)),7))***)*+*5-8*)*)+))*+7-9+)*),)+*,.-0,,,4,--9,),:,))(-)))---.-),/-))3-))4-),5---:-)*(.)+).--..)*4.))5.--:.)+(/),)/,--/),./))5/.*(0---0),(1---1),(2---2),(3),)3,--3),.3))53))63,*:3))(4),)4--.4))54--:4),(5)))5--.5),/5))35))45)+55--:5)*)6),*6--/6),06++36),46--96),:6)))7)**77-97)**8)*+85-88)++9)*,9),-91-69),79)*,:))-:)*.:*,0:+-3:*,5:)*6:))]==],
  D=[==[((4-4(),5())()6-6)),7)))(*8-8*)*(+9-9+))(,.-.,-,3,.-9,),:,))(-----)+3-)*4-),5---:-)*(.---.)+4.)*5.--:.),(/---/)+5/),6/--(0---0)+50),60--(1---1)+51),61--(2---2)+52),62--(3---3)+53),63--(4---4)+44))54--:4),(5---5)+35))45),55--:5)*(6---6),.6,+26),36.-96),:6))(79-97)*(88-88)+(96-69),79)*(:4-4:),5:)*6:))]==],
  E=[==[((;-();-(*;-(+;-(,---,),.,5+(-----),(.---.),(/---/),./)+//1*8/))(08-80)*(18-81)*(28-82)*(3.-.3),/31+83))(4---4),(5---5),(6---6),.65*(7;-(8;-(9;-(:;-]==],
  F=[==[((;-();-(*;-(+;-(,.-.,5,(-----),(.---.),(/---/),./2)(0/-/01,80))(17-71),81))(27-72),82))(37-73),83))(4.-.41,74)+84))(5---5),(6---6),(7---7),(8---8),(9---9),(:---:),]==],
  G=[==[-()).()+/(),0(+-3(*,5())+))),))+-)1-6)),7))***)*+*5-8*)*)+))*+7-9+)*),)+*,.-0,,,4,--9,),:,))(-)))---.-),/-))3-))4-),5---:-)*(.)+).--..)*4.))5.-,:.)+(/),)/,--/),./))(0---0),201)(1---1),11)*211-(2---2),12)*221-(3),)3,--3),.3))13)*231-(4),)4--.4))14))24+*54.-(5)))5--.5),/5))35))45)+55.-)6),*6--/6),06++36),46/-)7)**79-*8)*+87-:8)++9)*,9),-91-69*,89)*,:))-:)*.:*,0:+-3:*,5:)*6:*)]==],
  H=[==[((---(),5()+6(--()---)),5))+6)--(*---*),5*)+6*--(+---+),5+)+6+--(,---,),5,)+6,--(-----),5-)+6---(.---.),../)5.)+6.--(/.-.//,5/.-(0;-(1;-(2;-(3;-(4---4),.4)*/4.)54)+64--(5---5),55)+65--(6---6),56)+66--(7---7),57)+67--(8---8),58)+68--(9---9),59)+69--(:---:),5:)+6:--]==],
  I=[==[((;-();-(*;-(+;-(,/,/,--4,/,.-)+/---4-),..)+/.--4.),./)+//--4/),.0)+/0--40),.1)+/1--41),.2)+/2--42),.3)+/3--43),.4)+/4--44),.5)+/5--45),(6.+.6),/6--46),56.+(7;-(8;-(9;-(:;-]==],
  J=[==[*(),+(8-*)),+)8-**),+*8-*+),++8-*,)*+,1+4,--9,),:,)+3-))4-),5-,-9-)+3.))4.),5.,-9.)+3/))4/),5/,-9/)+30))40),50,-90)+31))41),51,-91)+(2-)32))42),52,-92)+(3---3)+33))43),53,-93)+(4),)4,--4),34))44--94)+(5)+)5--.5)+/5))25))35),45--95)*(6)))6.-/6),06)+16*,36.-)7)+*76-87)**8),+84-78)++9)+,91-59),69)+,:))-:)+.:),/:,-3:),4:)+5:))]==],
  K=[==[((---()+3()*4(.-:()+()---))+2)))3).-9))+(*---*)+1*)*2*),3*--8*)+(+---+)+0+))1+),2+--7+),(,---,)+/,))0,),1,--6,),(-----)+.-))/-),0---5-),6-))(.---.*+/..-5.))(/3-3/),4/))(03-30)+(13-31),41)*(24-42),(35-53)+(4/-/4),04.-64)*(5.-.5)*05),15.-75))(6---6)+06))16.-76)+(7---7)+17)*27.-87)+(8---8)+28)+38.-98))(9---9)+39),49--99),:9))(:---:)+3:)*4:.-::)+]==],
  L=[==[((---(),.())()---)),.)))(*---*),.*))(+---+),.+))(,---,),.,))(-----),.-))(.---.),..))(/---/),./))(0---0),.0))(1---1),.1))(2---2),.2))(3---3),.3))(4---4),.4))(5---5),.55)(6.-.65,(7;-(8;-(9;-(:;-]==],
  M=[==[((.-.())5(),6(--().-.))+4))*5).-(*.-.*),/*))4*),5*.-(+/-/+)*3+))4+),5+.-(,/-/,)+3,)+4,/-(-0-0-))3-0-(.0-0.)+2.)*3.0-(/0-0/),1/))2/),3/0-(01-10),201-(1---1),.15-(2---2),.2/-52*,72,-(3---3)*.3),/3.-53)*63),73,-(4---4)*.4),/4.-54))64),74,-(5---5**/5--45)+55))65),75,-(6---6)*.6))/6--46*)66),76,-(7---7)*/7)+07+-37),57))67),77,-(8---8)*/8)*08+,38)*58))68),78,-(9---9)*59))69),79,-(:---:)*5:))6:),7:,-]==],
  N=[==[((---(),.())5()*6(--().-.))*5))*6)--(*/-/*)*5*)*6*--(+/-/+),0+))5+)*6+--(,0-0,),1,))5,)*6,--(-1-1-)+2-))5-)*6---(.2-2.),5.)*6.--(/3-3/)*5/)*6/--(04-40**60--(1---1)+.1),/1.-51)+61--(2---2**/24-(3---3)*/3)*033-(4---4)*04)+142-(5---5)*15),251-(6---6)*16))26),360-(7---7)*27))370-(8---8)*38)*48/-(9---9)*49)*59.-(:---:)*5:),6:--]==],
  O=[==[-()).()+/(),0(+-3(*,5())+))),))+-)1-6)),7))***)*+*5-8*)*)+))*+7-9+)*),)+*,.-0,,,4,--9,),:,))(-)))---.-),/-))3-))4-),5---:-)*(.)+).--..)*4.))5.--:.),(/),)/,--/),./))5/),6/,-:/),(0---0),50)+60--(1---1),51)+61--(2---2),52)+62--(3),)3,--3),.3))53),63,-:3),(4),)4--.4))54--:4),(5)))5--.5),/5))35))45)+55--:5)*)6),*6--/6),06++36),46--96),:6)))7)**77-97)**8)*+85-88)++9)*,9),-91-69),79)*,:))-:)*.:*,0:+-3:*,5:)*6:))]==],
  P=[==[((5-5(),6()*()7-7)),8)))(*9-9*))(+9-9+)+(,---,),.,.+4,--9,),:,))(-----)+4-)*5---:-)*(.---.)+4.))5.--:.)*(/---/)+4/))5/--:/)*(0---0)+.0.)40),50--:0))(1.-.1-,31.-91),(29-92)*(38-83)*(46-64),74)*(5---5),.5)*/5.)(6---6)+(7---7)+(8---8)+(9---9)+(:---:)+]==],
  Q=[==[-()).()+/(),0(+-3(*,5())+))),))+-)1-6)),7))***)*+*5-8*)*)+))*+7-9+)*),)+*,.-0,,,4,--9,),:,))(-)))---.-),/-))3-))4-),5---:-)*(.)+).--..)*4.))5.--:.),(/),)/,--/),./))5/),6/,-:/),(0---0),50)+60--(1---1),51)+61--(2---2),52)+62--(3),)3,--3),.3))13))23++53),63,-:3),(4),)4--.4))14))24),34/-:4),(5)))5--.5),/5))25)*35/-:5)*)6),*6--/6),06++36.-96),:6)))7)**77-97)**8)*+86-98)++9)*,9),-95-:9)),:))-:)*.:*,0:+-3:*,5:)+6:,-::),]==],
  R=[==[((5-5(),6()*()7-7)),8)))(*9-9*))(+9-9+)+(,---,),.,.+4,--9,),:,))(-----)+4-)*5---:-)*(.---.)+4.))5.--:.)*(/---/)+4/))5/--:/)*(0---0)+.0.)40),50--:0))(1.-.1-,31.-91),(29-92)*(38-83)*(47-74)*(5---5),.5)*/5))05)+15.-75)*(6---6)+16),26--76),86))(7---7)+17))27),37--87),(8---8)+28))38.-98)*(9---9)+39)+49--99),:9))(:---:)+3:))4:),5:--::)+]==],
  S=[==[,())-()*.()+/(,-3(*,5()*6())*)))+))+,)),-)2-7))*)*))**),+*5-8*),)+)+*+7-9+)+(,))),),*,,-.,),/,**1,))2,)*3,)+4,--9,),:,))(-)))---.-)*4-)*5---:-)*(.)*).--..),/.*)5.-*(/)))/),*/.-0/),1/*+3/**)0)**03-50),60)+70))*1)*+1),,14-81),91))+2)*,2),-24-92)+.3))/3)+03*,230-:3)*(4)))4-*14*)34)*44),54--:4)+(5)+)5--.5))55--:5)+(6)*)6--.6),/6)+06+)36)*46)+56--:6)+)7),*77-97),:7)))8))*87-98)+*9))+9)+,93-79),89)*,:))-:)+.:),/:--4:),5:)+6:)*7:))]==],
  T=[==[((;-();-(*;-(+;-(,.,.,/-5,.,(-.).-)+/---4-)+5-.)..)*/.--4.)+./)*//--4/)+.0)*/0--40)+.1)*/1--41)+.2)*/2--42)+.3)*/3--43)+.4)*/4--44)+.5)*/5--45)+.6)*/6--46)+.7)*/7--47)+.8)*/8--48)+.9)*/9--49)+.:)*/:--4:)+]==],
  U=[==[((---(),5()+6(--()---)),5))+6)--(*---*),5*)+6*--(+---+),5+)+6+--(,---,),5,)+6,--(-----),5-)+6---(.---.),5.)+6.--(/---/),5/)+6/--(0---0),50)+60--(1---1),51)+61--(2---2),52)+62--(3---3),.3))53),63--(4),)4--.4)*44))54.-(5)*)5.-/5)*05))25))35)*45),55--:5)+(6)))6),*6.-06+,36/-:6)))7)**77-97)+*8)++85-88),+9)*,9),-92-79)+,:))-:)+.:),/:.-5:)+6:))]==],
  V=[==[((),)(--.())5(--:(),())*))--.))*4)))5)--:))+(*)))*),**,-.*)+4*)+5*--:*)))+),*+,-.+),4+),5+,-9+),:+))),)**,--/,)*3,))4,),5,,-9,)+)-))*-),+-,-/-)*3-)*4---9-))*.),+.,-/.),3.)+4.--*/)*+/,-//),0/))3/),4/,-8/)+*0))+0--00)*20))30--80)*+1),,1,-01)+21)*31,-71),81))+2)+,2,-02),22)+32,-72),+3)),3--13)*23),33,-73)*,4),-4,-14),24--,5)+-51-65),,6))-61-66)*,7))-7),.7/-57),67))-8)+.8/-58),-9)*.9/-59)*-:)).:),/:.-5:))]==],
  W=[==[((,-,(),-())6(),7(,-()),)),--)))5)))6)),7)+-:)),(*)*)*,--*)*0*))1***5*))6*),7*+-:*)+(+)*)+,--+)*0+),1+*-5+))6+,-:+)*(,))),,--,)*/,))0,+-3,)*5,)*6,,-:,)*(-)))-),*-+---)+/-)*0-+-3-)+5-)*6-+-9-),:-))).),*.+--.)+/.)+0.+-3.),5.)+6.+-9.),:.)))/)+*/+--/),./))//),0/+-3/),4/))5/)+6/+-9/),)0)**0+--0),.0))/0--40)*50),60+-90)+)1)**1,-.1)+/1--41)+51,-91)*)2)**2,-.2),/2--42),52,-92)*)3))*3),+36-93))*4),+4.-14),24/-*5),+5.-15)*25),35--85),*6)++6--06),26)+36--86),*7)*+7--07)+27)*37--87)+*8))+8--08)*28)*38--88)**9))+9--09))39--89)**:))+:),,:+-/:),0:))3:),4:+-7:),8:))]==],
  X=[==[(()+)(--.(),/())4(),5(--:()+()))))),*)--/))+3))*4)--9)),:))))*)***.-0*)*2*))3*.-9*)+*+)+++--0+),1+))2+)+3+--8+),*,))+,),,,--1,),2,.-8,))+-)*,-3-7-)*,.)+-.1-6.),,/))-/),./0-6/)*-0)*.0/-50)+.1),/1.-51))-2)*.2/-52)*,3))-3),.30-63)),4)+-41-64),+5)*,53-75)*+6),,63-76),86))*7)++7--07),17))27),37--87),)8)**8.-08)*28))38.-98)*)9),*9--/9)+39)*49--99),:9))(:)*):--.:),/:))3:))4:),5:--::)+]==],
  Y=[==[((),)(--.()*4())5(--:(),()))))),*),-.)),4))+5)--:))*)*)+**--/*)*3*))4*),5*,-9*),)+))*+),++,-/+),3+)+4+--9+))*,)*+,--0,))3,--8,)++-),,-,-0-),2-)+3-,-7-),8-))+.)*,.,-0.),1.)*2.),3.,-7.)+,/),-/,-1/),2/--,0)*-01-60)*-1)+.1/-51),-2)*.2/-52)*.3),/3--43),.4)*/4--44)+.5)*/5--45)+.6)*/6--46)+.7)*/7--47)+.8)*/8--48)+.9)*/9--49)+.:)*/:--4:)+]==],
  Z=[==[((;-();-(*;-(+;-(,3,3,/-:,)+1-)*2-),3-.-9-)+0.)*1./-8.)+//)*0//-7/)+.0)*/0/-60)+-1)*.1/-51)+,2)*-2),.2.-42)++3)*,3/-33)+*4)*+4/-24)+)5)**5/-15)*(6)*)6/-06),162+(7;-(8;-(9;-(:;-]==],
  pid=[==[1)**3)))0*))1**-3*),0+)+1++-/,))0,)-1,),2,)+3,)-4,)*/-)*0-)-1-*)3-*,/.)+0.)-3.)+4.),5.))*/)../))//*,1/).3/)*4/)-5/)*8/).9/*);/+*>/)+?/)))0)/*0)1+0).-0)0.0)1/0)-00),10)120)/30))40)-50)160*.80)090),:0--?0)*.1)*/1)-01)*41)-51),81))91)-:1),;1)*<1))=1)*>1)+?1)).2)+/2)-02))42*,62))82)+92)-:2)).3*,03))43)*53)-63)+73)*83)-93)+.4)-/4),54)+64*-84),.5)-/5)+55))65**85))-6)).6)-/6)**7+)-7)+.7)-/7)))8)+*8+,-8)-.8),/8)))9)**9,,.9))]==],
  rates=[==[;))*<))+=)))***.:*));*),<*)-=*),>*))*+)/++)0:+));+*-=+),>+))*,)/+,)09,)3:,)5;,)-<,),=,)**-)/+-)08-)39-)6:-),;-)-<-)**.)/+.)07.)48.)59.)3:.)-;.),*/)/+/)06/)47/)58/)39/)*:/)-;/)**0)/+0)050)460)580))90*,*1)/+1)041)551)481)+91)-:1))*2)/+2)022)332)542)452))62)*72)+82)-92)+*3)/+3)013)323)533)353)*63*-83),*4)/+4)004)414)524)354)+64*-84)+*5)/+5)0/5)405)535))45)+55*,75)+85))*6)/+6)0.6)5/6)416))26)*36),46)-56),66))*7)/+7)0,7))-7)6.7*+07+-37),47))*8)/+8*,-8+-08),18)+28)*38))*9)/+9+-.9*,09)0195/*:).+:;0>:).]==],
  tuning=[==[/)+).*)*/*),0*)-1*),2*)**+))++**-+)).+)-/+)+0+))1+*,3+))4+1*=+))*,)*+,*,-,)+.,)-/,)*1,)+2,),3,)+4,1,=,)+.-*,0-)+1-)-2-)+/.)*0.),1.)*60)*70)+80)*51)*61)-71+,*2)*+21,42*+62),82)*92)-:2)*;2*,=2)**3))+31+43)*53)+63),83)*93)-:3));3*+=3)*54))64),74*-94)+65))75**07)*17*-37),+8-)08),18)+28)*38),48)*581)*9)*+9,-/9)+09)-19))39)+49*,69/-=9)++:-)0:*,2:)+3:)-4:)*6:/)0;)*1;*,3;)+]==],
  filter=[==[**/))+))*+0-2+),3+))),))*,)*+,.+1,),2,)-3,),4,))2-))3-*,-.)/..)2/.).3.)*4.)-5.)+*/).+/)0,/).-/)/./)2//)/4/*,6/))*0)/+0)2,0*/.0)2/0)/00).10)/40)*50)-60)**1)/+1)2,1*/.1)2/1*/11)221)/51)+61)-71))*2)/+2)2,2*/.2)2/2*/12)222)/32).42)052)*62)-72),82))*3)/+3)2,3*/.3)2/3*/13)223*/43)253)/63)*73*-93,,=3)+>3))*4)/+4)2,4*/.4)2/4*/14)224*/44)254)/74))84)+94-,>4)**5)/+5)2,5*/.5)2/5*/15)225*/45)255)/65).75)085).:5,)*6)/+6)2,6*/.6)2/6*/16)226*/46)256*/76)286)/*7)/+7)2,7*/.7)2/7*/17)227*/47)257*/77)287*/:7)2;7).=7).*8)/+8)2,8*/.8)2/8*/18)228*/48)258*/78)288*/:8)2;8*/=8)2>8).*9)/+9)2,9).-9)/.9)2/9).09)/19)229).39)/49)259).69)/79)289).99)/:9)2;9).<9)/=9)2>9).]==],
  osd=[==[*+)*++,-/+),8+),9+,-=+)*),))*,*,,,,*8,,*<,),=,)->,)*)-))*-)-+-))<-))=-)->-)*).))*.)-+.))=.)->.)*)/))*/)-+/))1/).2/,06/).=/)->/)*)0))*0)+10).20,/60).=0)+>0)),2)*-2,,12)+22))52))62)+72,,;2)+,3)*-3,+13)-23),33*)53),63)-73,+;3)*14))24),34*-54),64)))5))*5),25))35)+45),55))=5),>5)*)6))*6)-+6))=6)->6)*)7))*7)-+7))=7)->7)*)8))*8)-+8)*<8))=8)->8)*)9))*9*,,9,+89)*99++<9*,>9))*:))+:,,/:)+8:)+9:,,=:))]==],
  vtx=[==[-*)*:*)*,+)+-+)-.+)*9+)):+)-;+),+,)*,,)--,),:,)+;,)-<,)*+-*,--))/-))0-)+7-)+8-)*;-*,*.))+.)-,.)+..))/.*,7.*,9.));.)*<.)-=.)**/)*+/)-,/)*./)*//)-0/)*2/))3/**5/))7/))8/),9/)+;/))</)-=/)+*0)++0),,0)).0*,20)+30*-50),80)+90),<0*,*1*,,1)).1)-/1),11))21),31+-61)*81)+91)-<1*,>1))*2)++2),,2)).2*,12))22),32*-52),62))82)+92)-<2*,*3)++3),,3)).3)+/3),03))23)*33*-53)*73))83*,;3))<3*,*4)*+4)-,4)*.4))/4*,24))34*-54)*74)+84)-94)*;4)*<4)-=4)*+5)-,5),/5)*05),15))25)*35*-55)+75),85)+;5)+<5)-+6)+,6)--6)*06))26*,46)+56),76)):6)*;6)-<6)+,7)+-7)-.7))17))27),37)*47))57)-67)*97)):7)-;7),<7)),8))-8)+.8))18)*28)-38*+58)-68)+98)):8),;8)*19*,39**59*,1:)-2:)*5:)*6:)-7:))1;)*2;))5;))6;)*]==],
  profiles=[==[3)*)1*))2*)+3*),4*)-5*)+6*))/+))0+)+1+.-7+)+8+))-,)).,)+/,),0,*-2,,76,*-8,),9,)+:,))+-)),-)+--),.-*-0-078-+-;-)+<-))).))*.)++.+-..47:.+-=.)+>.)))/))*/),+/*--/67;/+->/)**0))+0)+,0+-/02790+-<0),=0)),1))-1)+.1+-11.771+-:1)+;1)))2))*2),+2)*,2)).2))/2)+02),12*-32*752+-82)+92)*;2))<2)*=2),>2)*)3))*3),+3)-,3),-3)*03))13)+23,-63),73)):3)*;3),<3)-=3),>3))+4)),4)+-4*-/4)+04))24))34*+54))74))84)*94),:4)-;4),<4))*5))-5)*.5+,15)*25))55))65)*75+,:5)*;5))=5*))6))*6)-+6),,6)*/6))06),16)-26),36**56),66)-76),86)*;6))<6),=6)->6)**7))+7),,7)--7),.7)*17))27)+37*-57),67))97)*:7),;7)-<7),=7)*+8)),8)*-8),.8)-/8),08)*38**58))78)*88)+98*,;8)*<8)).9)*/9),09)-19),29)*59))69),79)-89),99)*0:))1:),2:)-3:*,5:)-6:),7:)*1;))2;)*3;*,5;)*6;))]==],
}
-- Shared visual language for focus, editing, review and passive instruments.
local colors={
  {0x0B101A,0x182332,0xF4F8FF,0x45E6CD,0x68B7FF,0x072730},
  {0xF5F3EA,0xE5E2D9,0x151718,0xC42913,0x282928,0xFFFFFF},
  {0x0D0F0D,0x212421,0xF4F7EB,0xD1FF2B,0xD1FF2B,0x11150E},
  {0x15122B,0x2D264B,0xFFFAFF,0xFFB5DB,0x9CCFFF,0x271B40},
  {0xE8E7DA,0xFAFAF0,0x17372B,0x20513C,0x8B441D,0xFAFAF0},
  {0x1039AF,0x2048C2,0xFFFFFF,0x76F8FD,0xFFFFFF,0x0A2472},
  {0xFFF8ED,0xF2E6D9,0x252035,0xB33119,0x7332BD,0xFFFFFF},
  {0xD3D4D0,0xF8F9F4,0x202120,0xAD3705,0x242524,0xFFFFFF},
  {0x221728,0x40293A,0xFFF5EA,0xFFAB81,0xFD99BA,0x32182A},
  {0x090A0B,0x222120,0xF5EFDF,0xFFC16C,0xF4EBD7,0x231604},
  {0x210C22,0x3C1733,0xFFFAF8,0xFF63AC,0xFFB9DC,0x240B20},
  {0x101C32,0x1C3357,0xF4F8FF,0xFFCE38,0x70DAFF,0x10203A},
  {0x14263D,0x274466,0xFFFEF6,0xFFCC08,0x6DE7B2,0x101C2B},
  {0x0E0B18,0x301A4D,0xF9F4FF,0xB1FF3A,0xC19BFF,0x150E21}
}
local bg,card,fg,accent,second,on,sub,edge,radius
local function pick()
  local c=colors[style]
  bg,card,fg,accent,second,on=c[1],c[2],c[3],c[4],c[5],c[6]
  sub,edge=blend(fg,card,.27),blend(fg,card,.82)
  radius=(style==2 or style==3 or style==6 or style==12) and 2 or (style==11 and 13 or 8)
end
local function num(n,fmt)
  if n==nil then return "--" end
  return string.format(fmt or "%.0f",n)
end

local function homeHeader() return "CRAFT_NAME","3.8 V","98%","DISARMED","DEMO","0 / 5 saved" end
-- All drawing coordinates are native PA01 pixels. Wheel order follows the
-- reading order of each grid. No on-screen touch controls are required.
local names={"Status","Profiles","Rates","Tuning","VTX","OSD","PIDs","Filters","Back up","Restore"}
local marks={"gauge","profiles","rates","tuning","vtx","osd","pid","filter"}
local homeName,homeVolts,homeQuality,homeState,homeTag,homeBackup,homeHint
local function icon(i,x,y,c,t)
  if i==1 then gauge(x+12,y+13,10,t) else glyph(marks[i],x,y,c,t) end
end
local function brand(x,y,b,c,d)
  for i=1,4 do glyph(string.sub(letter,i,i),x+(i-1)%2*20,y+floor((i-1)/2)*20,b,i<3 and c or d) end
end
local function stripe(x,y,w,h,c)
  for j=0,h-1 do box(x+floor((h-j)*.47),y+j,w,1,c) end
end
local function shell(x,y,w,h,k,c)
  for j=0,h-1 do
    local left=math.max(0,k-j)
    box(x+left,y+j,w-left-math.max(0,j+k+1-h),1,c)
  end
end
local function star(x,y,c)
  box(x-4,y,9,1,c) box(x,y-4,1,9,c) box(x-1,y-1,3,3,c)
end
local function instruments(x,y,t,a)
  panel(x,y+4,19,10,2,a)
  box(x+20,y+7,2,4,a) box(x+2,y+6,15,6,bg) box(x+3,y+7,11,4,a)
  for i=0,3 do box(x+2+i*5,y+31-3*i,3,3+i*3,a) end
  right(x+66,y,homeVolts,t,lcd.sizeText(homeVolts,bold)>42 and small or bold)
  right(x+66,y+19,homeQuality,t,bold)
end
local function mast(b,c,a,d)
  brand(8,6,b,a,d)
  label(56,4,fit(homeName,135,mid),c,mid)
  dot(60,36,3,a)
  label(68,29,homeState,c,small)
  label(136,29,"/  "..homeTag,c,small)
  instruments(245,6,fg,accent)
end
local function frame()
  lcd.clear(rgb(bg))
  mast(bg,fg,accent,second)
end
local function footer()
  box(8,198,304,1,edge)
  if homeHint then desk.pager(false,homeBackup,fg,sub,accent)
  else
    label(9,203,"SD BACKUPS",sub,tiny)
    label(9,216,homeBackup,fg,bold)
  end
  for i=9,10 do
    local x=(homeHint and 8 or 108)+(i-9)*104
    local hot=focus==i
    local c=hot and accent or card
    local ink=hot and on or i==9 and accent or fg
    if style==12 or style==3 or style==14 then
      if style==12 and not hot and i==9 then c,ink=0xCF283B,0xFFFFFF end
      shell(x,205,100,29,6,c)
    else panel(x,205,100,29,radius,c) end
    if i==9 then
      box(x+12,221,2,5,ink) box(x+12,224,14,2,ink) box(x+24,221,2,5,ink)
      box(x+18,212,2,10,ink)
      for q=0,4 do box(x+18-q,212+q,2,2,ink) box(x+18+q,212+q,2,2,ink) end
    else
      lcd.drawAnnulus(x+19,219,5,7,310,230,rgb(ink))
      for j=0,4 do box(x+12,211+j,1+j,1,ink) end
    end
    centered(x+61,210,names[i],ink,bold)
  end
end
local function slot(i)
  return 7+(i-1)%4*78,54+floor((i-1)/4)*72
end
local function pair(i)
  return 7+(i-1)%2*155,54+floor((i-1)/2)*36
end
local function tileLabel(i,x,y,c,t)
  icon(i,x+25,y+8,c,t)
  centered(x+37,y+38,names[i],t,bold)
end
local function arrow(x,y,c)
  for i=0,4 do box(x+i,y+i,2,2,c) box(x+i,y+8-i,2,2,c) end
end

-- Pulse. Small variations in tile color keep the active tile unambiguous.
render[1]=function()
  frame()
  local tones={accent,second,0xC2A4FF,0xFFB671,second,0xFFB671,accent,0xC3CCDA}
  for i=1,8 do
    local x,y=slot(i)
    local hot=focus==i
    local c=hot and accent or card
    panel(x,y,73,67,8,hot and 0xAEFFF5 or edge)
    panel(x+1,y+1,71,65,7,c)
    icon(i,x+25,y+8,c,hot and on or tones[i])
    centered(x+36,y+39,names[i],hot and on or fg,bold)
  end
end

-- Swiss
render[2]=function()
  frame()
  box(8,51,304,2,fg)
  for i=1,8 do
    local x,y=8+floor((i-1)/4)*155,54+(i-1)%4*36
    local hot=focus==i
    if hot then box(x,y,149,35,accent) else box(x,y+34,149,1,edge) end
    label(x+6,y+11,"0"..i,hot and on or accent,small)
    label(x+31,y+5,names[i],hot and on or fg,mid)
    arrow(x+133,y+12,hot and on or accent)
  end
end

-- Apex
render[3]=function()
  lcd.clear(rgb(bg))
  box(0,0,194,49,accent) stripe(191,0,14,49,accent)
  stripe(209,0,4,49,accent) stripe(216,0,2,49,accent)
  mast(accent,on,on,on)
  for i=1,8 do
    local x,y=slot(i)
    local hot=focus==i
    local c=hot and accent or card
    shell(x,y,73,67,7,c)
    icon(i,x+6,y+8,c,hot and on or accent)
    for j=0,2 do stripe(x+49+j*5,y+9,2,8,hot and on or edge) end
    label(x+6,y+41,i==7 and names[i] or string.upper(names[i]),hot and on or fg,bold)
  end
end

-- Orbit
render[4]=function()
  frame()
  fade(0,50,320,72,0,bg,0x432861)
  fade(0,122,320,72,0,0x432861,bg)
  for i=1,55 do
    local x,y=(71*i+i*i*13)%317,55+(i*41+i*i*23)%135
    if i%14==0 then star(x,y,second) else box(x,y,1,1,accent) end
  end
  for i=1,8 do
    local x,y=slot(i)
    local a=({accent,second,0xD3B6FF,0xFDCCA2,0x9EF5DB,accent,0xA9AAFF,0x9EDEFF})[i]
    local c=focus==i and a or blend(a,bg,.8)
    dot(x+36,y+23,22,focus==i and fg or blend(bg,a,.5))
    dot(x+36,y+23,21,c)
    icon(i,x+24,y+11,c,focus==i and on or a)
    centered(x+36,y+46,names[i],focus==i and a or fg,bold)
  end
end

-- Terrain
render[5]=function()
  lcd.clear(rgb(bg))
  box(0,0,104,197,accent)
  for n=0,14 do
    for x=0,103 do
      local y=round(14*n+9*sin(x*.08+n*.3)+6*cos(x*.03-n*.41))
      if y>=0 and y<196 then box(x,y,1,1,0x3D6757) end
    end
  end
  brand(31,15,accent,0xF6E8BE,0xABEDCF)
  centered(52,69,fit(homeName,98,small),on,small)
  centered(52,89,homeState,0xFFDB9A,small)
  box(21,114,62,1,0x86B3A5)
  centered(52,124,homeVolts,on,bold)
  centered(52,144,"LQ   "..homeQuality,on,small)
  centered(52,176,homeTag,0xF6E8BE,tiny)
  for i=1,8 do
    local x,y=111+((i-1)%2)*103,6+floor((i-1)/2)*48
    local c,t=focus==i and accent or card,focus==i and on or fg
    panel(x,y,98,43,7,c) icon(i,x+4,y+9,c,t)
    label(x+32,y+12,names[i],t,bold)
  end
end

-- Blueprint
render[6]=function()
  frame()
  for k=0,4 do box(8+k*76,54,1,140,0x5586DB) end
  for k=0,2 do
    box(8,54+k*70,305,1,0x5586DB)
    for j=0,4 do
      local x,y=8+j*76,54+k*70
      box(x-2,y,5,1,fg) box(x,y-2,1,5,fg)
    end
  end
  for i=1,8 do
    local x,y=10+(i-1)%4*76,56+floor((i-1)/4)*70
    if i==focus then box(x,y,73,67,fg) end
    icon(i,x+24,y+8,i==focus and fg or bg,i==focus and bg or accent)
    centered(x+36,y+39,names[i],i==focus and bg or fg,bold)
  end
end

-- Sorbet
render[7]=function()
  frame()
  local tones={0xFF926F,0xCDBBFF,0xFFDB82,0xA8DEE1,0xF3C1D8,0xAFE3CD,0xB9CEF8,0xECE1DD}
  for i=1,8 do
    local x,y=pair(i)
    local c=tones[i]
    if i==focus then panel(x,y,150,32,10,fg) end
    panel(x+2,y+2,146,28,8,c)
    label(x+13,y+7,names[i],fg,bold)
    icon(i,x+114,y+4,c,fg)
    if i==focus then arrow(x+99,y+11,fg) end
  end
end

-- Alloy
render[8]=function()
  frame()
  for x=0,4 do for y=0,5 do dot(198+7*x,8+y*6,2,0x757B7E) end end
  for i=1,8 do
    local x,y=slot(i)
    local hot=focus==i
    local c=hot and 0xFF8424 or 0xEFECE9
    panel(x,y,73,68,6,0x3B3B39)
    panel(x+1,y+1,71,65,5,hot and 0xB64312 or 0x959491)
    panel(x+1,y+1,71,60,5,c)
    box(x+4,y+2,65,1,on)
    tileLabel(i,x,y,c,fg)
    box(x+5,y+7,8,2,hot and 0x952F04 or 0xB4B4B2)
  end
end

-- Dusk
render[9]=function()
  fade(0,0,320,80,0,0x241733,0xE78066)
  mast(0x442139,fg,0xFFE3B0,accent)
  dot(203,59,17,0xFFE6A0)
  for x=0,319 do
    local y=round(62+4*sin(x*.12)+5*cos(x*.044)+1.5*sin(x*.82))
    box(x,y,1,80-y,0x77405A)
    y=round(68+4*sin(x*.089)+2*cos(x*.3))
    box(x,y,1,80-y,bg)
  end
  for i=1,8 do
    local x,y=7+(i-1)%4*78,75+floor((i-1)/4)*60
    local c=focus==i and card or bg
    if focus==i then panel(x,y,73,57,10,accent) panel(x+1,y+1,71,55,9,c) end
    icon(i,x+25,y+5,c,i<=4 and accent or second)
    centered(x+37,y+33,names[i],focus==i and accent or fg,bold)
  end
end

-- Black Dial
render[10]=function()
  frame()
  local x,y=160,124
  dot(x,y,57,0x3B342A) dot(x,y,55,card) dot(x,y,42,bg)
  for i=0,59 do
    local a=i*math.pi/30
    local r=i%5==0 and 45 or 49
    line(x+r*cos(a),y+r*sin(a),x+52*cos(a),y+52*sin(a),i%5==0 and accent or sub)
  end
  local a=(focus-1)*36
  lcd.drawAnnulus(x,y,54,57,(a+344)%360,(a+16)%360,rgb(accent))
  if focus<=8 then icon(focus,x-12,y-31,bg,accent) end
  centered(x,y-3,names[focus],fg,bold)
  centered(x,y+19,string.format("%02d / 10",focus),accent,tiny)
  for i=1,8 do
    local u,v=i<=4 and 6 or 222,54+(i-1)%4*36
    if focus==i then panel(u,v,92,31,4,accent) else box(u,v+31,92,1,card) end
    label(u+6,v+9,"0"..i,focus==i and on or sub,tiny)
    label(u+26,v+6,names[i],focus==i and on or fg,bold)
  end
end

-- Hot Pink
render[11]=function()
  local pink,ink,pale=0xFF248D,0x260925,0xFFE5F6
  box(0,0,320,197,pink)
  for x=0,319 do
    local y=round(70+27*sin(x*.027))
    box(x,y,1,197-y,0xF60675) box(x,y,1,3,0xFF78BE)
    y=round(151+25*sin(x*.025))
    box(x,y,1,197-y,0xFF67AD)
  end
  brand(8,6,pink,fg,ink)
  label(56,4,fit(homeName,173,mid),ink,mid)
  label(57,29,homeState.."   /   "..homeTag,ink,small)
  instruments(245,6,ink,ink)
  for i=1,8 do
    local x,y=pair(i)
    local t,c=focus==i and fg or ink,focus==i and ink or pale
    panel(x,y,150,32,16,ink)
    panel(x+1,y+1,148,30,15,c)
    icon(i,x+9,y+4,c,focus==i and accent or 0xDC0366)
    label(x+42,y+7,names[i],t,bold)
    if focus==i then
      dot(x+120,y+13,5,pink) dot(x+128,y+13,5,pink)
      lcd.drawFilledTriangle(x+115,y+14,x+133,y+14,x+124,y+23,rgb(pink))
      star(x+132,y+8,fg)
    else arrow(x+129,y+11,ink) end
  end
end

-- V-Fin
render[12]=function()
  local white,blue,red=0xF0F5FF,0x1947C7,0xD72C3D
  box(0,0,207,49,white) stripe(182,0,25,49,white)
  box(0,0,45,49,blue) stripe(25,0,24,49,blue)
  box(0,48,207,2,red) stripe(209,0,4,50,red) stripe(216,0,3,50,accent)
  brand(6,5,blue,white,accent)
  label(70,4,fit(homeName,129,mid),bg,mid)
  label(70,28,homeState.."   /   "..homeTag,blue,small)
  instruments(245,6,fg,accent)
  shell(111,66,98,102,12,0x6791EB) shell(112,67,96,100,11,blue)
  for j=-1,1,2 do for k=-1,1,2 do
    dot(160+39*j,117+40*k,3,bg) dot(160+39*j,117+40*k,2,white)
  end end
  dot(160,117,43,bg) dot(160,117,40,white) dot(160,117,34,bg)
  for j=0,11 do
    local a=j*math.pi/6
    local function pt(r,d) return round(160+r*cos(a+d)),round(117+r*sin(a+d)) end
    local x1,y1=pt(32,0)
    local x2,y2=pt(32,.4)
    local x3,y3=pt(11,.91)
    local x4,y4=pt(11,.59)
    lcd.drawFilledTriangle(x1,y1,x2,y2,x3,y3,rgb(0xA0BBDD))
    lcd.drawFilledTriangle(x1,y1,x3,y3,x4,y4,rgb(0x52698B))
  end
  dot(160,117,15,bg) dot(160,117,13,red) dot(160,117,9,bg)
  dot(160,117,6,0x03DAD7) dot(160,117,4,0xC1FFFB)
  local a=36*(focus-1)
  lcd.drawAnnulus(160,117,35,41,(a+343)%360,(a+17)%360,rgb(accent))
  shell(112,174,96,15,4,0x081326)
  for j=0,10 do stripe(116+7*j,176,4,11,accent) end
  box(198,176,6,11,red)
  for i=1,8 do
    local x,y=i<=4 and 5 or 216,55+((i-1)%4)*36
    local c,t=focus==i and blue or white,focus==i and white or bg
    shell(x,y,99,32,6,0x7A99B9) shell(x,y,99,30,6,c)
    box(x+87,y+3,8,2,focus==i and accent or red)
    icon(i,x+4,y+3,c,focus==i and accent or blue)
    label(x+32,y+6,names[i],t,bold)
  end
end

-- Brick
local bricks={0xD92337,0xFEC900,0x0467C4,0x008755,0x029151,0x1166B6,0xDC2033,0xFAC606}
local function studs(x,y,c)
  for j=0,1 do
    local xx=x+9+j*37
    panel(xx,y+2,18,8,4,blend(c,0x080D20,.32))
    panel(xx,y,18,7,3,blend(c,0xFFFFFF,.19))
    box(xx+4,y+1,10,1,blend(c,0xFFFFFF,.62))
  end
end
render[13]=function()
  panel(6,4,45,43,3,bricks[1])
  brand(9,6,bricks[1],fg,fg)
  panel(54,4,159,43,3,accent)
  label(64,4,fit(homeName,144,mid),bg,mid)
  label(65,28,homeState.."   /   "..homeTag,bg,small)
  instruments(245,6,fg,accent)
  box(5,51,310,144,0x384A60)
  for i=1,8 do
    local x,y=slot(i)
    local c=bricks[i]
    local t=(i==2 or i==8) and bg or fg
    panel(x,y+4,73,62,3,focus==i and fg or blend(c,bg,.48))
    local d=focus==i and 3 or 1
    panel(x+d,y+4+d,73-d*2,62-d*2,2,c)
    studs(x,y,c)
    icon(i,x+24,y+13,c,t)
    centered(x+36,y+39,names[i],t,bold)
    if focus==i then star(x+59,y+18,fg) end
  end
end

-- Violet Sync
local function hex(x,y,r,c)
  for n=-r,r do
    local d=math.max(0,math.abs(n)-floor(r*.58))
    local k=r-round(d*2.3)
    box(x-k,y+n,2*k+1,1,c)
  end
end
render[14]=function()
  frame()
  box(0,48,320,1,second)
  for i=1,8 do
    local x,y=37+(i-1)%4*70+floor((i-1)/4)*35,87+floor((i-1)/4)*72
    local c,t=focus==i and accent or card,focus==i and bg or fg
    hex(x,y,33,focus==i and accent or 0x8653C8)
    hex(x,y,31,bg) hex(x,y,30,c)
    icon(i,x-12,y-22,c,focus==i and bg or second)
    centered(x,y+3,names[i],t,bold)
  end
  for i=1,6 do
    stripe(274+i*5,61,3,13,accent)
    stripe(4+i*5,171,3,13,0xFF692C)
  end
end
local function homeScreen()
  pick()
  homeName,homeVolts,homeQuality,homeState,homeTag,homeBackup,homeHint=homeHeader()
  lcd.clear(rgb(bg))
  render[style]()
  footer()
end

-- Keep the 15 gains in one view, with larger values in the focus strip.
local axes={"Roll","Pitch","Yaw"}
local terms={"P","I","D max","D min","FF"}
local state,idx,edit,reviewIndex
local original,values
local function resetGains()
  original={45,80,40,30,120,47,84,46,34,125,45,80,0,0,120}
  values={}
  for i,v in ipairs(original) do values[i]=v end
  idx,group,edit,reviewIndex=1,1,nil,1
end
local function which(i)
  return axes[1+floor((i-1)/5)].." "..terms[(i-1)%5+1]
end
local function changes()
  local ids={}
  for i,v in ipairs(values) do if v~=original[i] then ids[#ids+1]=i end end
  return ids
end
local function axisColor(row)
  local light=style==2 or style==5 or style==7 or style==8
  return (light and {0xAC263D,0x056851,0x1150B7} or {0xFF899D,0x61E9BC,0x89C3FF})[row]
end
local function band(titleText,caption)
  lcd.clear(rgb(bg))
  local c,t=card,fg
  if style==2 or style==3 or style==5 or style==11 or style==12 or style==14 then c,t=accent,on end
  if style==12 then c,t=0x164ACD,fg end
  if style==11 then c,t=0xFF288D,0x200C22 end
  if style==13 then c,t=bricks[1],fg end
  box(0,0,320,35,c)
  if style==9 then fade(0,0,320,35,0,0x321E43,0xA54960) end
  if style==12 then
    stripe(168,0,9,35,0xFFCB30) stripe(181,0,5,35,0xE13438)
    stripe(189,0,12,35,0xEAF2FF) box(201,0,119,35,0xEAF2FF)
  elseif style==13 then
    box(0,32,112,3,accent) box(112,32,102,3,0x238AEA) box(214,32,106,3,0x1BBD75)
  elseif style==14 or style==3 then
    for j=0,3 do stripe(168+6*j,0,3,35,bg) end
  elseif style==6 then
    for i=0,3 do box(160+i*12,0,1,35,edge) box(155,i*10,47,1,edge) end
  elseif style==11 then star(171,13,fg) star(186,22,fg)
  elseif style==4 then
    for i=1,12 do dot(158+i*4,6+(i*37)%22,i%4==0 and 2 or 1,second) end
  elseif style==10 then
    for i=0,13 do box(151+i*4,1,1,i%4==0 and 10 or 5,accent) end
  else box(0,33,320,2,accent) end
  icon(7,7,5,c,t)
  label(38,5,titleText,t,mid)
  right(311,9,caption,style==12 and bg or t,bold)
end
local function hint(left,centerText,rightText)
  box(8,211,304,1,edge)
  label(9,219,left,sub,small)
  centered(160,219,centerText,accent,small)
  right(311,219,rightText,sub,small)
end
local function matrix()
  band("PIDs","GAINS   /   DEMO")
  local ids=changes()
  for j,term in ipairs(terms) do centered(79+(j-1)*52,38,term,sub,bold) end
  for k,axis in ipairs(axes) do
    local y=59+(k-1)*34
    local a=axisColor(k)
    panel(6,y+5,3,20,1,a)
    label(13,y+6,axis,a,bold)
    for j=1,5 do
      local i=(k-1)*5+j
      local hot=i==idx
      local x=55+(j-1)*52
      local b=hot and accent or card
      local ink=hot and on or fg
      if style==12 or style==14 or style==3 then shell(x,y,49,30,4,b)
      else panel(x,y,49,30,math.min(9,radius),b) end
      local large=values[i]<1000
      centered(x+24,y+(large and 2 or 5),tostring(values[i]),ink,large and mid or bold)
      if values[i]~=original[i] then
        box(x+12,y+26,24,2,hot and on or accent)
      end
    end
  end
  panel(6,165,308,41,math.min(8,radius),card)
  if idx<=15 then
    label(15,176,which(idx),fg,bold)
    box(99,174,1,22,edge)
    label(110,176,"Orig "..original[idx],sub,bold)
    arrow(177,181,second)
    centered(211,172,tostring(values[idx]),accent,mid)
    if #ids>0 then
      panel(239,171,69,29,5,accent)
      centered(273,177,#ids..(#ids==1 and " edit" or " edits"),on,bold)
    end
  else
    panel(6,165,308,41,5,accent)
    centered(160,176,"Review "..#ids.." changes",on,bold)
  end
  hint("RTN  Back",idx==16 and "ENT  Review" or "ENT  Edit",#ids>0 and "PAGE  Review" or "Wheel  Move")
end
local function detail()
  band("PIDs","EDIT   /   DEMO")
  local maximum=idx%5==0 and 2000 or 250
  centered(160,50,which(idx),fg,mid)
  panel(14,84,292,57,radius,card)
  centered(160,92,tostring(edit),accent,DBLSIZE)
  centered(42,98,"-",sub,mid) centered(278,98,"+",sub,mid)
  local x=19+round(282*edit/maximum)
  box(19,157,282,4,edge)
  box(19,157,x-19,4,accent)
  box(18+round(282*original[idx]/maximum),152,3,14,second)
  dot(x,159,6,accent)
  label(15,177,"Orig "..original[idx],second,bold)
  right(305,177,"PAGE  +/- 10",sub,bold)
  hint("RTN  Cancel","Wheel  +/- 1","ENT  Done")
end
local function review()
  local ids=changes()
  band("Review","LOCAL   /   DEMO")
  label(12,43,"GAIN",sub,small)
  right(194,43,"ORIG",sub,small)
  right(291,43,"NEW",accent,small)
  local start=1+4*floor((reviewIndex-1)/4)
  for k=start,math.min(start+3,#ids) do
    local i,y=ids[k],62+(k-start)*31
    panel(9,y,302,28,5,card)
    if k==reviewIndex then box(9,y+3,3,22,accent) end
    label(19,y+4,which(i),fg,bold)
    right(190,y+4,tostring(original[i]),sub,bold)
    arrow(217,y+9,second)
    right(290,y+4,tostring(values[i]),accent,bold)
  end
  centered(160,188,"Demo only. No data sent to the FC.",sub,small)
  hint("RTN  Edit",reviewIndex.." / "..#ids,"ENT  Finish")
end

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

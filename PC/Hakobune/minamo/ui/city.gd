extends "res://minamo/ui/style.gd"
## Navigation artwork and shared state for the one-room-at-a-time town.
signal voyage_requested
const Plate=preload("res://minamo/map/day.gd")
const Folk=preload("res://minamo/map/residents.gd")
const C=preload("res://minamo/rules/config.gd")
const Ledger=preload("res://minamo/rules/ledger.gd")
const Storage=preload("res://minamo/rules/store.gd")
const BUILDINGS=["market","inn","garage","glass","mill","cabin"]
const TITLE={"water":"水輪市ミナモ","chart":"街の地図","atlas":"近郊の地図","market":"香りの交易商店","inn":"月灯りの宿","garage":"水門前の車庫","mill":"大水車の工房","glass":"丘の果樹温室","cabin":"ハコ舟の操舵室"}
const PLACARD={"market":"交易商店","inn":"宿屋","garage":"整備車庫","mill":"水車工房","glass":"果樹温室","cabin":"ハコ舟"}
const SECOND={"market":"売買・納品","inn":"食事・休憩","garage":"改造・修理・給油","mill":"資材回収・精錬","glass":"収穫・加工","cabin":"仲間・出発"}
const HOST={"market":"香料商  ヤズミン","inn":"発酵の名人  アワタ","garage":"整備職人  チビット","glass":"栽培師  モッサ","mill":"水門番  プクル","cabin":"書記  フィル","atlas":"書記  フィル"}
const SAY={
 "market":["この瓶かい？　風が吹くと、遠くの町の匂いがするんだ。","橋に流れ着く木材は、いくらあっても困らないよ。","納品の約束をした分は、売らずに取っておくからね。"],
 "inn":["いらっしゃい。水車の音が聞こえる席が空いてるよ。","ハットさんの昔話が始まると、パンが冷めちまうねえ。","中庭ならお代はいらないよ。風に当たっておいで。"],
 "garage":["いい舟だな。パンチ、そっちの軸を見てくれないか。","ホイールで燃料は節約できるが、足は遅くなるよ。","給油機が直れば、ここで安く燃料を入れられるぞ。"],
 "glass":["お日さまをたっぷり吸った実だよ。香りをかいでごらん。","エコボットの背中でも、ほら、小さな芽が出たよ。","朝摘みの香草と塩が、旅の保存食の決め手なんだ。"],
 "mill":["水車がひと回り。さて、今日は何が流れてきたかな。","橋の古材と石は、車庫の給油機にちょうどいいよ。","ピコルの音が鳴ったら、次の水門を開ける合図だよ。"],
 "cabin":["舟の準備はどう？　地図を広げて、次の行き先を決めよう。","窓の向こうの白いアーチ、あれは大昔の生き物の骨だよ。","旅先と日付、集めた荷物。どれも大切な記録だね。"]}
const CHARTPOS={"market":[199,260],"inn":[1074,265],"mill":[559,123],"glass":[1032,125],"cabin":[248,444],"garage":[1103,423]}
const SITES={"jade":[147,176],"bones":[471,125],"tree":[595,357],"town":[341,485]}
const PLAN_ROOFS={
	"market":[35,301,230,210,340,214,376,318,94,455,30,435],
	"inn":[801,346,923,230,1134,157,1220,229,1213,354,1023,380,901,400],
	"mill":[387,291,445,118,572,70,720,110,811,230,780,308,542,344,387,305],
	"glass":[938,187,970,97,1095,61,1149,122,1147,171,996,196],
	"cabin":[117,492,195,456,370,454,449,564,366,617,130,604,77,566],
	"garage":[890,439,1032,390,1171,368,1276,420,1232,577,1092,575,895,557]}
const LIGHT_NAMES=["時計どおり","昼","夕暮れ","夜"]
var sky:=0
var plate=Plate.new()
var economy=Ledger.new()
var storage=Storage.new()
var s:Dictionary:
	get:return economy.state
var here:String="water"
var previous:String="water"
var overlay:String=""
var start_here:String="water"
var origin:String="water"
var tab:=0
var sel:=0
var sheet:=0
var count:=1
var menu_item:=0
var speech:=0
var receipt:Dictionary={}
var fresh:=false
var calm:=false
var muted:=false
var clock:=0.
var intent:Dictionary={}
var note:=""
var note_time:=0.
var good:=true
var sentence:=""
var reply_for:=0.
var waiting_for_reset:=false
var transition:=1.0
var service_anim:=0.
var tip:=""
var tip_for:=0.
func money(value:int)->String:
	return str(absi(value))+" Cr"
func seen(d:Dictionary)->int:return d.values().count(true)
func outlined_back(r:Rect2,title:String,id:="back"):
	board(r,SEA if over(id) else INLET,LIGHT if over(id) else BRASS,10)
	arrow(Vector2(r.position.x+22,r.get_center().y),-1.,HONEY,3,8)
	tx(title,Rect2(r.position.x+31,r.position.y,r.size.x-42,r.size.y),20,PEARL)
	blip(id,r)
func menu_icon(r:Rect2):
	board(r,SEA if over("menu") else INLET,LIGHT if over("menu") else BRASS,10)
	for i in range(-1,2):
		var p=r.get_center()+Vector2(-11,i*7)
		draw_line(p,p+Vector2(22,0),HONEY,2.6,true)
	blip("menu",r,"設定と遊び方")
func top():
	if tall:return
	var home=here=="water"
	var map=here in ["chart","atlas"]
	if home:
		board(area(18,16,270,64),INLET,BRASS,12,true)
		img("mill",Vector2(56,48),46.)
		tx(TITLE[here],area(90,16,180,61),26,PEARL,-1,BOOK,true)
	else:
		button("scenery","",area(430,16,63,57),"dark","eye",24,"絵だけを見る")
		var text="街へ"
		if here=="atlas":text="街の地図" if previous=="chart" else ("舟へ" if previous=="cabin" else text)
		outlined_back(area(18,16,133,57),text)
		var base=area(157,16,250 if not map else 220,57)
		board(base,INLET,BRASS,10,true)
		img("map" if map else here,base.position+Vector2(36,28),37)
		tx(TITLE[here],area(217,16,base.size.x-74,55),24,PEARL,-1,BOOK,true)
	# One punched brass strip for time, purse and tank.
	var bar=area(744,16,376,57)
	board(bar,INLET,BRASS,10)
	img("clock",Vector2(771,44),27)
	tx(Ledger.date_of(s.time),area(789,16,125,56),18,PEARL,-1)
	draw_line(Vector2(916,28),Vector2(916,60),swatch(BRASS,.59),1)
	img("coins",Vector2(940,44),29)
	var purse=money(s.credits)
	if s.credits>99999:purse=("%.1f万"%(floorf(s.credits/1000.)/10.)) if s.credits<10000000 else (str(int(s.credits/10000))+"万")
	tx(purse,area(959,16,70,56),18,HONEY,-1)
	draw_line(Vector2(1034,28),Vector2(1034,60),swatch(BRASS,.59),1)
	img("fuel",Vector2(1056,44),26)
	tx(str(s.fuel),area(1073,16,37,56),19,FOAM,-1)
	if here=="water":
		blip("light",area(744,16,172,57),"昼・夕暮れ・夜の見え方")
		blip("cargo",area(917,16,203,57),"積み荷と舟の状態",PackedVector2Array(),false)
		if sky>0:
			var tag=area(760,75,141,35)
			pill(tag,INLET,HONEY,1,6,2)
			tx(LIGHT_NAMES[sky]+"の見本",tag,17,PEARL)
			blip("light",tag,"",PackedVector2Array(),false)
	else:blip("cargo",bar,"積み荷と舟の状態",PackedVector2Array(),false)
	button("cargo","",area(1131,16,61,57),"dark","bag",26,"積み荷を確認")
	menu_icon(area(1201,16,61,57))
func town_sign(id:String,label:String,icon:String,cx:float,cy:float,w:float,second:="",color:=INLET,stamp:=false):
	var two=second!=""
	var h=78. if two else 49.
	var hot=over(id)
	var y=roundf(cy-h*.5)
	var x=roundf(cx-w*.5)
	var r=area(x,y,w,h)
	if hot:
		var u=r.grow(3.)
		pill(u,Color("fff7c6"),Color("8c522b"),1,12,4)
		color=PINE
	var a=Vector2(cx,cy+h*.5)
	draw_colored_polygon(PackedVector2Array([a+Vector2(-11,-2),a+Vector2(0,14),a+Vector2(11,-2)]),INK)
	draw_colored_polygon(PackedVector2Array([a+Vector2(-9,-4),a+Vector2(0,11),a+Vector2(9,-4)]),HONEY)
	pill(r,color,INK,2,10,4)
	pill(r.grow(-2.5),Color.TRANSPARENT,HONEY if hot else BRASS,2,8)
	draw_line(Vector2(x+11,y+5),Vector2(x+w-11,y+5),swatch(HONEY,.27),1)
	var midy=y+(25 if two else 24)
	var ix=x+27
	var l=x+47
	if two:
		var span=minf(w-20,tw(label,22,BOOK)+42)
		ix=cx-span*.5+17;l=ix+24
		tx(label,area(l,midy-19,span-41,38),22,LIGHT,-1,BOOK,true)
	else:
		tx(label,area(l,midy-19,w-58,38),21,LIGHT,0,BOOK,true)
	img(icon,Vector2(ix,midy),34)
	if two:
		draw_line(Vector2(x+16,y+44),Vector2(x+w-16,y+44),swatch(BRASS,.57),1)
		tx(second,area(x+11,y+44,w-22,28),17,HONEY,0)
		if stamp:
			dot(x+w-7,y+6,10,INK);dot(x+w-7,y+6,8,BRASS)
			jewel(x+w-7,y+6,5,LIGHT)
	blip(id,area(x-2,y-2,w+4,h+14))
var street:
	get:return plate.street
var deck_key:=""
var direct_count:=0
var arrival_note=3.
var hover_gate=""
var precision=false
const WINDOW_STEPS=["全景","等倍","拡大"]
const STEP_CAMP=["水門橋","工房の石段","段丘の小径","水辺の席"]
func city():
	if calm:
		outside="scenery"
		return
	if here=="water":
		street_controls()
		return
	for loc in BUILDINGS:polygon("to:"+loc,PLAN_ROOFS[loc])
	draw_rect(area(0,0,1280,720),Color(.29,.12,.02,.075))
	for id in BUILDINGS:
		var xy=CHARTPOS[id]
		town_sign("to:"+id,PLACARD[id],id,xy[0],xy[1],201,SECOND[id],VELVET,s.stamps[id])
	board(area(18,629,322,72),INLET,BRASS,9,true)
	tx("訪れた施設",area(38,633,115,58),20,PEARL,-1)
	for i in BUILDINGS.size():
		var flag=s.stamps[BUILDINGS[i]]
		var p=Vector2(167+i*27,664)
		if flag:img(BUILDINGS[i],p,26.)
		else:jewel(p.x,p.y,6,MUTED)
	button("survey","街の道順　G",area(532,638,216,64),"sea","map",23)
	button("to:atlas","近郊の地図へ",area(1002,638,260,64),"gold","map",25)
	top()
func street_point(p:Vector2)->Vector2:
	return (p-Vector2(0.,129.))*2. if tall else p

func small_sign(c:Vector2,key:String,title:String,logo:String,w:float):
	var r=area(roundf(c.x-w*.5),roundf(c.y-55),w,43)
	var tip=Vector2(c.x,r.end.y+10)
	draw_colored_polygon(PackedVector2Array([tip,tip-Vector2(10,12),tip-Vector2(-10,12)]),HONEY)
	pill(r,Color("112e35f1"),HONEY,2,7,2)
	img(logo,r.position+Vector2(25,21),28)
	tx(title,Rect2(r.position+Vector2(43,0),Vector2(w-52,42)),19,LIGHT,0,BOOK)
	if key!="":blip(key,r,"",PackedVector2Array(),false)
func ruler(x:float,y:float,top_edge:float,bottom:float):
	# This control can be dragged with one finger or the mouse, leaving
	# the rest of the street free for walking, hovering and zooming.
	blip("boundary",area(x-27.,top_edge,54.,bottom-top_edge),"",PackedVector2Array(),false)
	var selected_=over("boundary")
	var border=HONEY if selected_ else BRASS
	dot(x,y,20.,INK)
	dot(x,y,18.4,border)
	dot(x,y,15.6,SEA if selected_ else INLET)
	for sign_ in [-1.,1.]:arrow(Vector2(x+sign_*6.,y),sign_,PEARL,2.,5.)
func show_reveal_switch()->bool:
	return not street.reveal or maxf(street.desired_cover,street.desired_iris)>.26
func see_through(r:Rect2):
	button("peephole",("透かし中" if street.reveal else "透かす")+("" if tall else "  X"),r,"gold" if street.reveal else "dark","",23 if tall else 18,"手前の建物・水車の表示  X")
func street_controls():
	# Keep the silhouette of the wheel free. Labels follow the actual door
	# locations, not invisible polygons taken from the earlier painted map.
	outside="field"
	var s0=street
	var foot=s0.foot_pixel()
	var gate=s0.interact
	var goal=s0.action_at
	var mouse_active=pointer_over_field()
	if mouse_active and not kb and overlay=="":
		hover_gate=s0.place_at(mouse_point)
	else:hover_gate=""
	if goal!="" or hover_gate!="":
		var key=goal if goal!="" else hover_gate
		var p=s0.pixel_at(s0.nav.project(s0.nav.door(key)))
		var txt=PLACARD[key]
		# Close to the sill, the bottom prompt takes over. Keep the swinging
		# leaves, the hood and the final two treads free of floating labels.
		var clear_of_gate=key!=gate and s0.hero.pos.distance_to(s0.nav.door(key))>3.14
		if clear_of_gate and p.x>0 and p.y>0 and p.x<1280 and p.y<720:
			small_sign(p.clamp(Vector2(116,129),Vector2(1164,623)),"walk:"+key,txt,key,65+20*txt.length())
	if s0.preset==0 and goal=="":
		var r=foot.y-1.7*s0.ratio-12.+2.9*sin(clock*2.75)
		var tip=Vector2(roundf(foot.x),roundf(r))
		var v=[tip+Vector2(-8,-7),tip+Vector2(0,0),tip+Vector2(8,-7)]
		draw_polyline(PackedVector2Array(v),INK,6,true)
		draw_polyline(PackedVector2Array(v),HONEY,3.4,true)
	# A small brass-over-green cartouche, clock and purse.
	var head=area(18,17,236,52)
	board(head,Color("102c34f5"),BRASS,10,true)
	img("mill",Vector2(50,43),39.)
	tx(TITLE.water,area(79,16,155,51),23,PEARL,-1,BOOK,true)
	blip("to:chart",head,"地図から直接入店  M",PackedVector2Array(),false)
	if voyage_requested.has_connections() and not precision and overlay=="":
		button("voyage","本編に戻る",area(18,77,159,46),"sea","cabin",19,"中断した旅を再開。ミナモの所持品と記録は別です。")
	var when=area(263,17,162,52)
	var info=area(1070,16,128,52)
	board(when,Color("102c34f5"),BRASS,9)
	board(info,Color("102c34f5"),BRASS,9)
	img("clock",Vector2(287,43),27)
	var text=Ledger.date_of(s.time) if sky==0 else LIGHT_NAMES[sky]+"の光"
	tx(text,area(308,17,112,50),17,PEARL,-1)
	img("coins",Vector2(1098,42),29)
	tx(money(s.credits),area(1118,16,72,52),17,HONEY,-1)
	blip("light",when,"照明を変える  L")
	blip("cargo",info,"積み荷と舟の状態  B")
	menu_icon(area(1205,16,57,52))
	if s0.study==2:ruler(s0.divider*1280.,179.,81.,635.)
	if s0.study>0:
		board(area(441,17,611,52),Color("102c34f5"),BRASS,9)
		if s0.study==1:
			tx("F3  足場",area(451,17,89,51),18,PEARL)
			for i in 3:
				var xx=557+i*122
				dot(xx,42,8,[Color("38f6a4"),Color("ffaa17"),Color("3ddfff")][i])
				tx(["通れる道","階段・坂","橋・桟橋"][i],area(xx+17,17,97,51),17,PEARL,-1)
			tx("%.2f m"%s0.hero.height,area(907,17,90,51),17,HONEY)
		else:
			tx("F4  立体比較",area(444,17,142,51),18,PEARL)
			tx("左  模型　／　右  仕上げ",area(578,17,226,51),17,HONEY)
			tx("線を左右にドラッグ",area(813,17,182,51),17,PEARL)
		button("study:0","×",area(1003,21,43,43),"dark","",21,"比較を閉じる  Esc")
	s0.grove.toolbar(self)
	# Bottom corners are reserved for controls, not progress meters.
	button("to:chart","街の地図",area(18,650,145,54),"gold","map",20,"直接行き先を選ぶ  M")
	button("folk:0","",area(172,650,53,54),"dark","people",20,"旅人とロボット  R")
	button("scenery","",area(232,650,53,54),"dark","eye",20,"画面表示を隠す  H")
	button("survey","道順",area(294,650,88,54),"sea","",20,"入口までの道を表示  G")
	if show_reveal_switch():see_through(area(882,655,137,49))
	var x=1028.
	for j in 3:
		button("zoom:"+str(j),WINDOW_STEPS[j],area(x,655,74,49),"sea" if j==s0.preset else "dark","",18,"カメラ  "+str(j+1))
		x+=80.
	if goal!="":
		button("cancelwalk",PLACARD[goal]+"へ　　中止",area(409,651,274,53),"dark",goal,18,"移動キーでも中止")
		button("skipwalk","すぐ入る　E",area(692,651,174,53),"gold","",20,"移動を省略して入る")
	elif s0.stroll_id!="":
		button("cancelwalk","散策を中止",area(523,651,234,53),"sea","eye",20,"移動キーでも中止")
	elif gate!="":
		button("use","入る   "+PLACARD[gate]+"    E",area(489,645,302,59),"gold",gate,21)
	elif s0.preset==0 or (s0.time<7. and note_time<=0.):
		pill(area(414,659,455,42),Color("10272fe7"),BRASS,1,7,2)
		tx("WASD で歩く　・　道や建物を押して移動",area(430,658,422,42),18,PEARL)
	elif s0.preset!=0 and note_time<=0.:
		var name_tag=s0.hero.NAMES[s0.hero.kind]
		var kind=s0.nav.kind(s0.hero.pos)
		var desc={"step":"石段","bridge":"水門橋","pier":"水辺の席","ramp":"坂道","level":"段丘","square":"広場","lane":"南街道"}.get(kind,"街路")
		pill(area(521,661,238,41),Color("10272fd9"),Color("c5954db1"),1,7,2)
		tx(name_tag+"　／　"+desc,area(536,660,210,41),17,PEARL)
		blip("swap",area(520,659,239,43),"歩く仲間を交代  C")
	if precision:
		var stats=area(18,78,236,85)
		pill(stats,Color("112b31e2"),BRASS,1,9,2)
		var mark=s0.nav.kind(s0.hero.pos)
		tx("%.1f fps　高さ %.2f m"%[Engine.get_frames_per_second(),s0.hero.height],area(25,83,222,37),17,PEARL)
		tx("X %.2f    Y %.2f"%[s0.hero.pos.x,s0.hero.pos.y],area(25,119,222,35),16,HONEY)
func pointer_over_field()->bool:
	return Rect2(0,0,1280,720).has_point(mouse_point) and (focus_id=="field" or down_id=="field")
func talker(msg:String,positive:bool=true):
	if tall:slot(-7.,-82.,.90)
	var name=HOST.get(here,"")
	var result=reply_for>0
	var envelope=area(20,590,687,108)
	board(envelope,Color("143333ee") if positive else Color("522821ee"),HONEY if result else BRASS,12,true)
	var head="旅の記録" if result else name
	var cap=area(37,568,maxf(132,tw(head,19)+46.),41)
	pill(cap,Color("813826") if not result else PINE,HONEY,2,7,2)
	tx(head,cap.grow(-4),19,LIGHT)
	para(msg,area(45,606,637,77),22,PEARL,-1,2,30)
	if not result:
		for i in 3:dot(608+i*12,675,2.3,HONEY if i==speech else MUTED)
		arrow(Vector2(661,672),1.,HONEY,2,6)
		blip("talk",envelope,"次のひとこと")
func lower_right_switch():
	if tall:return
	button("to:chart","街の地図",area(548,16,171,57),"dark","map",21)
func toast():
	if note_time<=0 or note=="":return
	if tall:
		var panel=area(18,204 if overlay!="" else 360,604,113)
		board(panel,SEA if good else VELVET,HONEY if good else RED,10,true)
		para(note,panel.grow(-16),22,LIGHT,0,3,29)
		return
	var w=clampf(tw(note,20)+72,232,925)
	var r=area(640-w*.5,151 if overlay!="" else (610 if here=="water" else 94),w,54)
	board(r,SEA if good else VELVET,HONEY if good else RED,10,true)
	tx(note,r.grow(-13),20,LIGHT)
func hint():
	if tall or kb or tip_for<.75 or overlay!="" or calm or focus_id=="" or not tooltips.has(focus_id):return
	var text=tooltips[focus_id]
	var w=clampf(tw(text,18)+32,93,460)
	var tx0=clampf(mouse_point.x-w*.5,10,1270-w)
	var ty=mouse_point.y+26 if mouse_point.y<635 else mouse_point.y-65
	var r=area(tx0,ty,w,41)
	pill(r,DEEP,HONEY,1,7,3)
	tx(text,r,18,LIGHT)

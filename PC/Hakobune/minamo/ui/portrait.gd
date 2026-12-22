extends "res://minamo/ui/passage.gd"
## The same unmodified world is always rendered at 1280 × 720. On tall screens
## the room, route picker, sketchbook and service panel get separate positions.
## 'slot' transforms drawing and touch areas together. All actions and quoting
## are shared with the horizontal layout. No second save or parallel economy.
var world=SubViewport.new()
var underlay:=CanvasLayer.new()
var buffered_preview:=false  # Test fixtures can compare both paths without reloading.
var lens=Vector2(640.,371.)
var lens_start=Vector2.ZERO
var last_pixels=Vector2i(-1,-1)
const VIEWFINDER=Rect2(0,93,640,360)
const ENLARGED=Rect2(0,531,640,726)
const MAG=1.58

func attach_world():
	world.size=Vector2i(1280,720)
	world.disable_3d=true
	world.gui_disable_input=true
	world.render_target_update_mode=SubViewport.UPDATE_DISABLED
	add_child(world)
	underlay.layer=-2
	add_child(underlay)
	underlay.add_child(plate)
	choose_output(false)

func choose_output(covered:bool):
	# Directly draw under the HUD on landscape. Only build a second image
	# when the vertical layout needs two different crops of the same frame.
	var needs_buffer=tall or buffered_preview
	var host:Node=world if needs_buffer else underlay
	if plate.get_parent()!=host:plate.reparent(host,false)
	world.render_target_update_mode=SubViewport.UPDATE_ALWAYS if needs_buffer and not covered else SubViewport.UPDATE_DISABLED
	underlay.visible=not needs_buffer and not covered

func spread():
	var win=get_window()
	var sz=win.size
	last_pixels=sz
	if sz.x<10 or sz.y<10:return false
	var portrait=false  # The PC viewport always uses 1280 x 720.
	var logical=Vector2i(640,1280) if portrait else Vector2i(1280,720)
	if tall==portrait and win.content_scale_size==logical:return false
	tall=portrait
	if win.content_scale_size!=logical:win.content_scale_size=logical
	return true

func clip(src:Rect2,dst:Rect2):
	draw_texture_rect_region(world.get_texture(),dst,src)
func vertical_frame():
	draw_rect(area(0,0,640,1280),DEEP)
	if calm:
		loupe()
		return
	if here in ["water","chart"]:
		streets()
	elif here=="atlas":
		# The path and names use their real map positions. The adjacent receipt
		# occupies the same lower tray as a shop counter.
		clip(area(0,75,720,475),area(0,129,640,422.22))
		slot(0.,129.-75.*(640./720.),640./720.)
		destination_map()
		slot()
		phone_header()
		serve()
		atlas()
	else:
		# Local crops keep faces, hands and the painted counter in frame.
		var view:Rect2={
			"inn":area(13,203,744,380),
			"garage":area(0,58,1050,536),
			"mill":area(0,179,760,388),
			"market":area(16,122,795,406),
			"glass":area(34,163,773,394),
			"cabin":area(87,149,705,360)}[here]
		clip(view,area(0,129,640,327))
		if here=="cabin":
			blip("folk:0",area(79,203,228,216),"",PackedVector2Array(),false)
			blip("to:atlas",area(251,401,365,44),"",PackedVector2Array(),false)
		phone_header()
		serve()
		if here=="cabin":cabin()
		else:counter()
	slot()

func serve():
	# Counter x 733..1262, y 85..704.
	slot(-826.9,455.,1.15)

func phone_header():
	var home=here=="water"
	var route=here=="atlas"
	var map=here=="chart"
	draw_rect(area(0,0,640,130),INLET)
	draw_line(Vector2(0,128),Vector2(640,128),BRASS,2.)
	if home:
		img("mill",Vector2(45,34),48.)
		tx(TITLE[here],area(80,2,278,65),33,PEARL,-1,BOOK,true)
	else:
		var where="街へ"
		if route:where="地図へ" if previous=="chart" else ("舟へ" if previous=="cabin" else "街へ")
		outlined_back(area(11,6,113,59),where)
		tx(TITLE[here],area(137,4,249,62),26,LIGHT,-1,BOOK,true)
	button("scenery","",area(393,6,71,59),"dark","eye",24)
	if map or (route and previous=="chart"):button("to:water","街",area(474,6,74,59),"dark","",25)
	else:button("to:chart","地図",area(474,6,74,59),"sea","",23)
	menu_icon(area(558,6,71,59))
	board(area(10,70,537,52),DEEP,Color("a97236"),8)
	img("clock",Vector2(37,96),31)
	tx(Ledger.date_of(s.time),area(64,70,188,52),23,PEARL,-1)
	tx("・",area(235,70,23,52),20,FAINT)
	img("coins",Vector2(279,96),31)
	var purse=money(s.credits)
	if s.credits>999999:purse=str(floori(s.credits/10000.))+"万"
	tx(purse,area(304,70,128,52),22,HONEY,-1)
	img("fuel",Vector2(459,96),31)
	tx(str(s.fuel),area(483,70,58,52),24,FOAM,-1)
	blip("light",area(12,70,240,54))
	blip("cargo",area(256,70,282,54),"",PackedVector2Array(),false)
	button("cargo","",area(558,69,71,54),"dark","bag",22)
	if sky>0:
		var rt=area(9,136,138,42)
		pill(rt,INLET,BRASS,2,8,2)
		tx(LIGHT_NAMES[sky]+"の見本",rt,20,PEARL)
		blip("light",rt,"",PackedVector2Array(),false)

func streets():
	var plan=here=="chart"
	clip(area(0,0,1280,720),area(0,129,640,360))
	if plan:
		slot(0.,129.,.5)
		for k in BUILDINGS:polygon("to:"+k,PLAN_ROOFS[k])
		slot()
		for id in BUILDINGS:
			var a=CHARTPOS[id]
			var point=Vector2(a[0]*.5,129+a[1]*.5)
			var x=point.x;var y=point.y
			var hot=over("to:"+id)
			dot(x,y+2,24,swatch(INK,.78));dot(x,y,23,INK)
			dot(x,y,21.4,HONEY if hot else BRASS)
			dot(x,y,19.6,PINE if hot else VELVET)
			img(id,point,33)
			blip("to:"+id,area(x-29,y-28,58,56),"",PackedVector2Array(),false)
	else:
		blip("field",area(0,129,640,360),"",PackedVector2Array(),false)
		if street.study==2:ruler(street.divider*640.,218.,130.,487.)
		var here_now=street.foot_pixel()*.5+Vector2(0,129)
		if street.preset==0:
			var fy=here_now.y-21.
			var pts=PackedVector2Array([Vector2(here_now.x-7,fy-7),Vector2(here_now.x,fy),Vector2(here_now.x+7,fy-7)])
			draw_polyline(pts,INK,7,true);draw_polyline(pts,HONEY,3,true)
	phone_header()
	draw_line(Vector2(0,489),Vector2(640,489),GOLD_LINE,3.)
	if plan or street.study!=0 or show_reveal_switch() or not street.grove.available:
		tx("すぐに入店" if plan else "歩いて行く",area(20,500,324,60),29,LIGHT,-1,BOOK)
	if not plan and street.study!=0:
		button("study:0","比較を閉じる",area(362,496,262,62),"sea","",23)
	elif not plan and show_reveal_switch():see_through(area(362,496,262,62))
	elif not plan and street.grove.available:street.grove.toolbar(self)
	else:tx("訪れた施設　"+str(seen(s.stamps))+" / 6",area(329,500,286,60),21,HONEY,1)
	for j in 6:
		var id=BUILDINGS[j]
		var key=("to:" if plan else "walk:")+id
		var x=14+(j%2)*311
		var y=564+int(j/2)*108
		var r=area(x,y,300,99)
		var active=over(key)
		board(r,PINE if active else (VELVET if plan else INLET),HONEY if active else BRASS,11)
		img(id,Vector2(x+45,y+49),54)
		tx(PLACARD[id],area(x+85,y+10,199,45),27,LIGHT,-1,BOOK)
		tx(SECOND[id],area(x+85,y+53,199,34),20,HONEY,-1)
		if s.stamps[id]:jewel(x+273,y+24,7,HONEY)
		blip(key,r)
	button("to:atlas" if plan else "to:chart","近郊の地図へ" if plan else "地図を開く",area(14,896,329,79),"gold","map",26)
	button("survey","街の道順",area(354,896,270,79),"sea","",26)
	if plan:
		paper(area(14,992,611,262))
		tx("街の外で資材を探す",area(24,1006,591,58),28,INK,0,BOOK)
		var paths=["jade","bones","tree"]
		for i in paths.size():
			var key=paths[i]
			var x=32+i*195
			img(key,Vector2(x+90,1116),69)
			tx(C.ROUTES[key].name,area(x,1156,181,41),23,INK)
			tx("訪問 "+str(s.visits[key])+" 回",area(x,1196,181,37),19,TEA)
			blip("near:"+key,area(x,1079,181,155))
	else:
		for j in 3:
			button("zoom:"+str(j),WINDOW_STEPS[j],area(15+j*206,994,196,71),"sea" if street.preset==j else "dark","",25)
		var pos=street.interact
		var goal=street.action_at
		button("folk:0","住人帳",area(15,1078,218,74),"dark","people",24)
		button("swap","交代　"+street.hero.NAMES[street.hero.kind],area(241,1078,384,74),"sea","",24)
		if goal!="":
			button("cancelwalk","中止",area(15,1167,140,84),"dark","",24)
			button("skipwalk",PLACARD[goal]+"にすぐ入る",area(164,1167,461,84),"gold",goal,24)
		elif street.stroll_id!="":button("cancelwalk","散策を中止",area(15,1167,610,84),"sea","eye",25)
		elif pos!="":button("use",PLACARD[pos]+"に入る",area(15,1167,610,84),"gold",pos,25)
		else:tx("道を押して歩く　／　地図からすぐ入店",area(13,1171,613,72),23,PEARL)
const GOLD_LINE=Color("e5ad62")

func constrain_lens(p:Vector2):
	var half_size=ENLARGED.size/(2.*MAG)
	lens=p.clamp(half_size,Vector2(1280,720)-half_size)
func loupe():
	var rect=VIEWFINDER
	outlined_back(area(13,11,145,66),"戻る","scenery")
	tx(TITLE[here],area(181,10,429,65),32,PEARL,-1,BOOK)
	clip(area(0,0,1280,720),rect)
	var span=ENLARGED.size/MAG
	var from=Rect2(lens-span*.5,span)
	var mark=Rect2(rect.position+from.position*.5,from.size*.5)
	draw_rect(mark,swatch(DEEP,.68),false,6.)
	draw_rect(mark,Color("ffe284"),false,2.)
	tx("上の絵をタップ、または下の絵をなぞって拡大",area(18,455,604,73),22,HONEY)
	clip(from,ENLARGED)
	draw_rect(ENLARGED,GOLD_LINE,false,2.)
	blip("aim",rect)
	blip("loupe",ENLARGED)
func look_start(pos:Vector2):
	if down_id=="aim":constrain_lens((pos-VIEWFINDER.position)*2.)
	lens_start=lens
func look_drag(pos:Vector2,displacement:Vector2):
	if down_id=="aim":constrain_lens((pos-VIEWFINDER.position)*2.)
	elif down_id=="loupe":constrain_lens(lens_start-displacement/MAG)

func phone_help():
	paper(area(9,35,622,1200))
	img("map",Vector2(62,103),60)
	tx("ミナモの歩き方",area(110,68,350,70),32,INK,-1,BOOK)
	button("close","閉じる",area(476,62,131,81),"dark","",24)
	starline(44,594,171,OCHRE)
	var tips=[
		["mill","道や建物を押すと歩きます。「街の道順」で散策先を選んだり、道に印を置けます。"],
		["people","歩いている住人を押すと、姿や仕事を住人帳で見られます。"],
		["garage","水車工房の橋で木材と石を拾って、車庫の給油所を直しましょう。"],
		["map","地図なら店内へ直行できます。近郊の地図で日帰りの旅にも出られます。"],
		["eye","目のボタンで景色を拡大。時計を押すと夜の店内も見られます。"]]
	for i in tips.size():
		var y=186+126*i
		img(tips[i][0],Vector2(84,y+53),61)
		para(tips[i][1],area(145,y,431,109),23,INK,-1,3,33)
	if here=="water":
		button("study:1","通れる道",area(41,798,271,59),"sea","",22)
		button("study:2","立体の比較",area(327,798,270,59),"sea","",22)
	else:starline(44,594,836,OCHRE)
	button("mute","音を出す" if muted else "音を消す",area(41,872,271,80),"sea","",24)
	button("save","記録する",area(327,872,270,80),"dark","",24)
	button("reset","試作を初めから",area(41,971,556,80),"rust","",24)
	para("この試作だけに自動保存します。価格・配置・旅の条件は仮設定です。",area(58,1067,524,109),22,TEA,0,3,34)
func phone_light():
	paper(area(13,180,614,911))
	open_lid(area(14,180,612,911),"街と店の明かり","clock")
	tx("今は  "+Ledger.date_of(s.time),area(48,307,544,64),27,INK,0,BOOK)
	para("見た目だけを切り替えます。舟の時計は進みません。",area(61,383,518,99),23,TEA,0,3,31)
	for i in 4:
		var r=area(44+i%2*286,508+int(i/2)*120,268,104)
		button("sky:"+str(i),LIGHT_NAMES[i],r,"sea" if i==sky else "paper",["clock","star","mill","inn"][i],26)
	para("宿や旅で時間を進めると、時計に合わせて街の明かりが変わります。",area(60,766,520,126),24,TEA,0,3,36)
	if here=="water":actor_colour(area(54,931,532,91))
	else:para("見た目の指定は、ゲームを閉じると元に戻ります。",area(55,904,530,118),20,TEA,0,3,31)
func phone_reset():
	paper(area(25,309,590,627))
	tx("試作の記録を作り直しますか？",area(46,361,548,67),29,INK,0,BOOK)
	starline(57,583,455,OCHRE)
	para("水輪市ミナモの所持金・改造・訪問記録が最初に戻ります。元のゲームの記録には影響しません。",area(68,475,501,209),24,TEA,0,5,36)
	button("close","やめる",area(66,687,506,81),"sea","",25)
	button("confirm_reset","初めから遊ぶ",area(66,786,506,81),"rust","",25)
func phone_homecoming():
	paper(area(9,32,622,1206))
	var q=receipt
	img(q.k,Vector2(71,110),69)
	tx(q.name+"から帰着",area(120,56,454,103),32,INK,-1,BOOK)
	tx(Ledger.date_of(s.time),area(45,156,550,42),20,TEA)
	starline(35,605,222,OCHRE)
	memory_print(q.k,area(56,258,528,268))
	tx("所要 "+Ledger.minutes(q.dt)+"　・　この地を訪れた回数 "+str(s.visits[q.k]),area(40,542,560,53),21,TEA)
	tx("持ち帰った積み荷",area(44,614,328,77),27,INK,-1,BOOK)
	tx("積載 "+str(economy.mass())+" / "+str(C.CAPACITY),area(374,618,215,72),21,TEA,1)
	var j=0
	for k in q.give:
		var y=699+int(j/2)*74
		var xx=40+(j%2)*283
		pill(area(xx,y,274,67),PEARL,THIN,1,6)
		img("@"+k,Vector2(xx+29,y+33),42)
		tx(Ledger.label(k),area(xx+60,y,145,67),21,INK,-1)
		tx("＋"+str(q.give[k]),area(xx+193,y,75,67),21,MOSS,1)
		j+=1
	starline(40,599,924,OCHRE)
	tx("燃料  −%d　 車体  −%d　 疲労  ＋%d"%[q.rows[0][1]-q.rows[0][2],q.rows[1][1]-q.rows[1][2],C.ROUTES[q.k].tired],area(35,948,570,48),21,TEA)
	button("to:market","売りに行く",area(36,1013,276,78),"sea","market",24)
	button("to:inn","宿屋で休む",area(325,1013,276,78),"sea","inn",24)
	button("return","街に戻る",area(36,1110,565,78),"gold","mill",26)
func phone_pop():
	shade_all(.73)
	clear_hits()
	match overlay:
		"homecoming":phone_homecoming()
		"cargo":cargo()
		"menu":phone_help()
		"reset":phone_reset()
		"light":phone_light()
	slot()

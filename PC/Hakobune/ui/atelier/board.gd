extends Control
## Draw at the game's 1280 x 720 design resolution. Every control shares its
## rendered rectangle with the hit list, replaced completely by modal sheets.
const B=preload("res://ui/voyage/brass.gd")
const Drawers=preload("res://ui/atelier/drawers.gd")
const Tooling=preload("res://scripts/galley/tooling.gd")
const RoomsArt=preload("res://scripts/galley/rooms.gd")
const Compare=preload("res://ui/craftdesk/comparison.gd")
const I:=GameData.Item
const IVORY:=Color("fff2d9")
const SUB:=Color("bacece")
const GOLD:=Color("ffd17c")
const MINT:=Color("8af0c5")
const RED:=Color("ff9779")
const DARK:=Color("10212d")
const LINE:=Color("476976")
const PLATE:=Color("142c37")
const DEEP:=Color("10232d")
const TILE:=Color("203f4d")
var desk
var down:=""
var hover:=""
var hits:Dictionary={}
var styles:Dictionary={}
var font:Font

func _ready()->void:
	texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	mouse_filter=Control.MOUSE_FILTER_STOP
	font=GameData.font()
	mouse_exited.connect(func():hover="";queue_redraw())

func _hit(pos:Vector2)->String:
	for id in hits:
		if hits[id].has_point(pos):return id
	return ""

func _gui_input(ev:InputEvent)->void:
	if ev is InputEventMouseMotion:
		var next:=_hit(ev.position)
		if next!=hover:
			hover=next
			mouse_default_cursor_shape=CURSOR_POINTING_HAND if hover else CURSOR_ARROW
			queue_redraw()
	if not ev is InputEventMouseButton:return
	accept_event()
	if ev.button_index==MOUSE_BUTTON_WHEEL_DOWN or ev.button_index==MOUSE_BUTTON_WHEEL_UP:
		if ev.pressed:desk.wheel(1 if ev.button_index==MOUSE_BUTTON_WHEEL_DOWN else -1,ev.position)
	elif ev.button_index==MOUSE_BUTTON_RIGHT and ev.pressed:desk.back()
	elif ev.button_index==MOUSE_BUTTON_LEFT:
		var target:=_hit(ev.position)
		if ev.pressed:down=target
		else:
			var same:bool=target==down and not target.is_empty()
			down=""
			if same:desk.act(target)
		queue_redraw()

func plate(r:Rect2,fill:=PLATE,edge:=LINE,width:=1)->void:
	var k:=fill.to_html()+edge.to_html()+str(width)
	if not styles.has(k):
		styles[k]=B.plate(fill,edge,0,width)
		styles[k].shadow_size=0
	draw_style_box(styles[k],r)

func ink(s:String,r:Rect2,px:=18,col:=IVORY,center:=false)->void:
	if s.is_empty():return
	while px>13 and font.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x>r.size.x-2:px-=1
	if font.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x>r.size.x:
		while s.length()>1 and font.get_string_size(s+"…",HORIZONTAL_ALIGNMENT_LEFT,-1,px).x>r.size.x:s=s.left(-1)
		s+="…"
	var at:=Vector2(r.position.x,r.get_center().y+(font.get_ascent(px)-font.get_descent(px))*0.5).round()
	draw_string(font,at,s,HORIZONTAL_ALIGNMENT_CENTER if center else HORIZONTAL_ALIGNMENT_LEFT,r.size.x,px,col)

func icon(tex:Texture2D,r:Rect2,src:=Rect2())->void:
	if tex==null:return
	if not src.has_area():src=Rect2(Vector2.ZERO,tex.get_size())
	var scale_factor:=minf(r.size.x/src.size.x,r.size.y/src.size.y)
	var size_px:Vector2=(src.size*scale_factor).round()
	draw_texture_rect_region(tex,Rect2((r.get_center()-size_px/2).round(),size_px),src)

func button(id:String,label:String,r:Rect2,tone:="plain",px:=18,mark:="")->void:
	var bg:Color={"gold":GOLD,"sea":Color("15615d"),"red":Color("603637"),"disabled":Color("253842")}.get(tone,TILE)
	var rim:Color={"gold":GOLD,"sea":Color("4aa69e"),"red":Color("b2796c")}.get(tone,LINE)
	var col:Color=DARK if tone=="gold" else (IVORY if tone=="sea" else (RED if tone=="red" else SUB))
	if tone!="disabled" and not id.is_empty():
		hits[id]=r
		if id==down:bg=bg.darkened(0.16)
		elif id==hover:
			rim=IVORY
			bg=bg.lightened(0.085)
	plate(r,bg,rim)
	if mark:
		icon(B.icon(mark),Rect2(r.position.x+10,r.get_center().y-11,22,22))
		r.position.x+=26
		r.size.x-=26
	ink(label,r.grow(-4),px,col,true)

func art(e:Dictionary,r:Rect2)->void:
	if e.icon>=0:
		icon(ItemDB.tex(e.icon),r)
	elif e.site=="furnace":
		icon(GameData.tex("res://assets/galley/forge.png"),r,Rect2(188,25,68,78))
	elif FacilityDB.has(e.site):
		var pack:=FacilityDB.packed_item_of(e.site)
		if pack>=0:
			icon(ItemDB.tex(pack),r)
			return
		var t:=GameData.tex(FacilityDB.sprite_path(e.site,0))
		icon(t,r,ArtSpec.frame_src(t,FacilityDB.sprite_spec(e.site),0))

func badge(status:String,at:Vector2)->void:
	var tint:Color={"ready":MINT,"done":MINT,"pending":GOLD,"incoming":GOLD,"short":RED,"locked":SUB}.get(status,SUB)
	draw_circle(at+Vector2(0,1),11,DARK)
	draw_circle(at,10,tint)
	match status:
		"ready","done":
			draw_polyline(PackedVector2Array([at+Vector2(-5,0),at+Vector2(-1,4),at+Vector2(5,-4)]),DARK,2.5,true)
		"short":draw_line(at-Vector2(5,0),at+Vector2(5,0),DARK,3)
		"locked":
			draw_arc(at+Vector2(0,-1),3.5,PI,TAU,12,DARK,2,true)
			draw_rect(Rect2(at+Vector2(-5,-1),Vector2(10,7)),DARK)
			draw_circle(at+Vector2(0,2),1,tint)
		_:
			draw_arc(at,6.2,0,TAU,24,DARK,1.8,true)
			draw_polyline(PackedVector2Array([at+Vector2(0,-4),at,at+Vector2(3,2)]),DARK,1.7,true)

func progress(r:Rect2,t:float)->void:
	draw_rect(r,DEEP)
	if t>0:draw_rect(Rect2(r.position,Vector2(r.size.x*clampf(t,0,1),r.size.y)),MINT)

func _draw()->void:
	if desk==null or desk.detail.is_empty():return
	var g=desk.game
	hits.clear()
	draw_rect(Rect2(0,0,1280,720),Color("071622ed"))
	draw_rect(Rect2(0,0,1280,76),PLATE)
	draw_rect(Rect2(0,76,1280,2),Color("b48246"))
	icon(B.icon("work"),Rect2(26,16,46,46))
	ink("製作",Rect2(87,5,98,64),32)
	for i in 3:
		button("tab/"+str(i),CraftDB.CATEGORIES[i],Rect2(201+i*182,13,172,48),"gold" if desk.tab==i else "plain",20,["crew","work","fix"][i])
	icon(B.icon("load"),Rect2(765,26,24,24))
	ink("%d / %d"%[g.storage.current_weight(),g.storage.max_weight()],Rect2(797,14,106,48),18)
	icon(B.icon("fuel"),Rect2(921,26,24,24))
	ink(str(floori(g.base.fuel)),Rect2(952,14,52,48),18)
	plate(Rect2(1006,13,98,46),TILE)
	icon(B.icon("time"),Rect2(1018,24,24,24))
	ink("停止" if get_tree().paused or g.world.phase=="stopped" else "走行",Rect2(1049,14,52,46),17)
	button("close","戻る  Esc",Rect2(1120,13,136,46),"plain",17,"back")
	_catalog(g)
	_detail(g)
	_footer(g)
	if not desk.popup.is_empty():
		hits.clear()
		draw_rect(Rect2(0,0,1280,720),Color("010b17d9"))
		if desk.popup=="jobs":Drawers.orders(self,desk)
		else:Drawers.details(self,desk)

func _catalog(g)->void:
	var tab:int=desk.tab
	plate(Rect2(22,94,600,417))
	ink(["手元で作れるもの","舟の設備で作れるもの","舟の設備"][tab],Rect2(40,97,343,48),20)
	if tab==0:
		button("actor","担当　"+desk.member().char_name+("　›" if not desk.in_field() else ""),Rect2(398,101,206,36),"disabled" if desk.in_field() else "plain",17,"crew")
	elif tab==1:
		ink("作業台 Lv.%d　精錬炉 Lv.%d"%[g.workshop_levels.level("workbench"),g.workshop_levels.level("furnace")],Rect2(405,97,202,48),17,GOLD,true)
	elif not desk.in_field():button("rooms","部屋の配置",Rect2(460,101,144,36),"plain",17,"inside")
	var columns:=4 if tab==1 else 3
	var nr:=4 if tab==1 else 3 if tab==2 else 2
	var w:=134 if tab==1 else 182
	var h:=80 if tab==1 else 109 if tab==2 else 169
	for i in desk.cards.size():
		var e:Dictionary=desk.cards[i]
		var x:int=40+(i%columns)*(w+9)
		var y:=148+floori(float(i)/columns)*(h+8)
		var box:=Rect2(x,y,w,h)
		var id:String="pick/"+e.key
		hits[id]=box
		var selected:bool=desk.key==e.key
		plate(box,Color("255855") if selected else (Color("305667") if id==hover else TILE),GOLD if selected else LINE,2 if selected else 1)
		if selected:draw_rect(Rect2(x,y+7,4,h-14),GOLD)
		var height:=h-40 if tab==0 else h-28
		var pad:=28 if tab==2 else 9
		art(e,Rect2(x+pad,y+4,w-pad*2,height-5).grow(-2 if tab>0 else -13))
		ink(e.short,Rect2(x+6,y+h-(41 if tab==0 else 29),w-12,36 if tab==0 else 26),20 if tab==0 else 16,GOLD if selected else IVORY,true)
		badge("pending" if e.busy else e.status,Vector2(x+w-17,y+17))
		if e.badge:ink(e.badge,Rect2(x+9,y+4,54,28),15,GOLD if e.site in ["workbench","furnace"] else SUB)
		elif e.lock:ink("Lv.%d"%e.level,Rect2(x+9,y+4,42,28),14,SUB)
	if tab==2:
		var box:=Rect2(231,382,233,111)
		plate(box,DEEP)
		RoomsArt.layer(self,box.grow(-1),"forge")
		var wb:int=g.workshop_levels.level("workbench")
		var furnace:int=g.workshop_levels.level("furnace")
		if wb>0:RoomsArt.layer(self,box.grow(-1),"bench")
		if g.has_facility("parallel_bench"):RoomsArt.layer(self,box.grow(-1),"parallel")
		Tooling.paint(self,box.grow(-1),wb,furnace)
		ink("加工室",Rect2(478,389,127,27),17,GOLD)
		for i in 3:
			ink(["作業台　Lv.%d"%wb,"精錬炉　Lv.%d"%furnace,"加工枠　%d"%(2 if g.has_facility("parallel_bench") else 1)][i],Rect2(478,417+i*23,127,23),16)

func _detail(g)->void:
	var e:Dictionary=desk.detail
	plate(Rect2(638,94,620,417),PLATE,Color("bf9257"))
	plate(Rect2(657,112,102,102),DEEP,Color("dea756"))
	art(e,Rect2(663,118,90,90))
	var local:bool=desk.in_field()
	var own:int=(desk.bag.count(e.icon) if desk.bag else 0) if local else g.storage.count_of(e.icon)
	var equip:bool=own>0 and Compare.personal(e.icon) and (not local or e.icon in GameData.TOOL_ITEMS)
	ink(e.name,Rect2(779,106,231 if equip else 335,45),26)
	ink(e.desc,Rect2(779,148,459,34),17,SUB)
	ink(e.requirement,Rect2(779,183,459,33),18,GOLD)
	button("details","詳細",Rect2(1127,112,109,37),"plain",17,"guide")
	if equip:button("equip","装備",Rect2(1022,112,95,37),"sea",17,"crew")
	draw_line(Vector2(658,228),Vector2(1238,228),LINE)
	ink("必要な材料",Rect2(658,232,236,38),19)
	ink("バッグ / 必要数" if local and desk.tab==0 else "所持数 / 必要数",Rect2(1060,232,184,38),16,SUB,true)
	var n:int=e.cost.size()
	if n==0:ink("追加の材料は不要です",Rect2(665,275,556,70),18,SUB,true)
	else:
		var w:=floori(588.0/n)-8
		var i:=0
		for it in e.cost:
			var x:=658+i*(w+8)
			var a:int=e.have.get(it,0)
			var need:int=e.cost[it]*e.qty
			plate(Rect2(x,275,w,75),DEEP)
			icon(ItemDB.tex(it),Rect2(x+8,287,47,47))
			var sub:String="　自動精錬" if it==I.IRON and e.steps.has("smelt") else ""
			ink(ItemDB.name_of(it)+sub,Rect2(x+60,278,w-63,32),16,SUB)
			ink("%d / %d"%[a,need],Rect2(x+60,307,w-64,35),22,MINT if a>=need else (GOLD if not e.missing.has(it) and not desk.local_blocked(e) else RED))
			i+=1
	badge(e.status,Vector2(674,382))
	var tint:Color={"ready":MINT,"short":RED,"locked":SUB}.get(e.status,GOLD)
	ink(desk.summary(e),Rect2(699,357,541,49),18,tint)
	draw_line(Vector2(658,410),Vector2(1238,410),LINE)
	if not desk._local.is_empty():
		progress(Rect2(662,452,250,10),desk._local.elapsed/desk._local.time)
		button("back","残りを中止",Rect2(941,427,294,62))
		return
	if e.max<=1:
		ink("1 回",Rect2(665,431,250,56),22,SUB,true)
	else:
		button("sub","−",Rect2(659,431,48,56),"plain",23)
		ink(str(e.qty),Rect2(710,430,78,56),26,IVORY,true)
		button("add","＋",Rect2(791,431,48,56),"plain",23)
		button("five","＋5",Rect2(849,431,65,56),"plain",18)
	button("submit",e.button,Rect2(941,427,294,62),"disabled" if e.complete or desk.local_blocked(e) else "gold",23)

func _footer(g)->void:
	plate(Rect2(22,526,1236,173),Color("102733"))
	icon(B.icon("request"),Rect2(40,540,28,28))
	ink("注文  %d"%desk.jobs.size(),Rect2(76,531,128,44),20)
	var msg:String=desk.message()
	if not msg:
		if desk.in_field():msg="手作りは手元の材料で。舟への注文は帰還後に進みます。"
		else:msg="同時に作業できる人数　%d人"%(2 if g.has_facility("parallel_bench") else 1)
	ink(msg,Rect2(219,531,771,44),18,GOLD)
	button("jobs","注文管理・自動補充",Rect2(1003,535,232,38),"sea",17,"menu")
	if desk.jobs.is_empty():
		plate(Rect2(43,584,1193,96),DEEP)
		ink("注文はありません",Rect2(65,589,315,83),18,SUB)
		var x:=425
		for it in [I.FOOD,I.FUEL,I.REPAIR_KIT]:
			var cfg:Dictionary=g.refill_settings.get(it,{})
			icon(ItemDB.tex(it),Rect2(x,611,43,43))
			ink(ItemDB.name_of(it),Rect2(x+55,593,207,42),18)
			var on:bool=cfg.get("enabled",false)
			ink("在庫 %d / %s"%[g.storage.count_of(it),"目標 %d"%cfg.target if on else "補充OFF"],Rect2(x+55,632,207,32),16,MINT if on else SUB)
			x+=265
		return
	for i in mini(desk.jobs.size(),3):
		var line:Dictionary=desk.jobs[i]
		var x:=43+i*401
		var r:=Rect2(x,584,388,96)
		var id:String="order/"+line.key
		hits[id]=r
		plate(r,PLATE,GOLD if hover==id else LINE)
		art(desk.catalog.row(line.key),Rect2(x+12,601,51,51))
		ink(line.name,Rect2(x+72,589,227,33),18)
		ink("×%d"%line.n,Rect2(x+306,589,74,33),18,GOLD,true)
		ink(line.label,Rect2(x+72,616,298,32),17,MINT if line.stage else GOLD)
		progress(Rect2(x+72,661,291,5),line.p)

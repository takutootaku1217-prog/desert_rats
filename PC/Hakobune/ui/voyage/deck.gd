extends Control
## Shared cab controls. The view is local to this screen. All orders use the
## same AI, reservations, arrival journal and speed controls as the keyboard.
const B = preload("res://ui/voyage/brass.gd")
const Detail = preload("res://ui/voyage/rooms.gd")
const Plan = preload("res://ui/craftdesk/plan.gd")
const Lane = preload("res://scripts/travel_lane_presentation.gd")
const Logbook = preload("res://ui/voyage/landing.gd")
const Destination = preload("res://ui/voyage/destination.gd")
var g
var hud
var focus := ""
var person := -1
var _ledger:Panel
var _distance:Label
var _log:Label
var _self:Button
var _assign:Button
var _reason:Label
var expanded := ""
var _page:Panel
var _route:Label
var _left:Label
var _progress:ColorRect
var _parts:Array=[]
var _keys:Dictionary={}
var _stop:Button
var _problem:Panel
var _problem_title:Label
var _problem_reason:Label
var _problem_bar:ColorRect
var _solve:Button
var _visit:Button
var _receipt_left := 0.0
var _seen_receipt := false
var _meeting:Panel
var _meeting_text:Label
var _fight:Button
var _skip:Button
var _watch
var _detail
var _receipts
var _more:Panel
var _roster:Panel
var _sheets:Array=[]
var _peek:Panel
var _instruction:Label
const Lens=preload("res://ui/voyage/lens.gd")
var _unfollow:Button
var _follow_from_outside:=false
var _zoom_in:Button
var _zoom_out:Button
var _scale_key:Button
var _previous_speed:=60.0
var _refresh_left:=0.0
var _road:=false
var _hover:=""
var _return_out:=false
var _prior_follow
var _cached_target:=""
var _junction:=""
var _leg_wait:=""
var _held_leg:Panel
var _held_message:Label


func setup(parent) -> void:
	hud=parent
	g=parent.game
	name="CoachDeck"
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	process_mode=Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_gauges()
	_build_keys()
	_build_issue()
	_build_encounter()
	_build_menu()
	_detail=Detail.new()
	add_child(_detail)
	_detail.setup(g)
	_detail.done.connect(dismiss)
	_detail.focus.connect(inspect)
	_detail.roster.connect(_action.bind("crew"))
	_detail.dismiss()
	_peek=B.board(self,Rect2(345,578,590,46),Color("7da898"))
	_peek.mouse_filter=Control.MOUSE_FILTER_IGNORE
	_instruction=B.text("",18,B.IVORY)
	_instruction.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	B.put(_peek,_instruction,Rect2(6,0,578,46))
	_peek.hide()
	_receipts=Logbook.new()
	hud.add_child(_receipts)
	_receipts.setup(g)
	hide()

func _meter(root:Control,here:Vector2,width:int,color:Color) -> ColorRect:
	var track:=ColorRect.new()
	track.color=Color("050f19")
	track.mouse_filter=Control.MOUSE_FILTER_IGNORE
	B.put(root,track,Rect2(here,Vector2(width,6)))
	var fill:=ColorRect.new()
	fill.color=color
	fill.mouse_filter=Control.MOUSE_FILTER_IGNORE
	B.put(track,fill,Rect2(0,0,width,6))
	return fill

func _build_gauges() -> void:
	_page=B.board(self,Rect2(16,14,421,70))
	var sign:=TextureRect.new()
	sign.texture=B.icon("map")
	sign.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	B.put(_page,sign,Rect2(15,12,30,30))
	_route=B.text("",22,B.GOLD)
	B.put(_page,_route,Rect2(55,6,240,40))
	_left=B.text("",18,B.IVORY)
	_left.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	B.put(_page,_left,Rect2(264,6,140,40))
	_progress=_meter(_page,Vector2(17,51),387,B.MINT)
	var panel:=B.board(self,Rect2(764,14,499,70),Color("70908b"))
	for i in 3:
		var pict:=TextureRect.new()
		pict.texture=B.icon(["hull","fuel","load"][i])
		pict.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
		var x:float=[14,162,313][i]
		B.put(panel,pict,Rect2(x,14,24,24))
		var t:=B.text("",18)
		B.put(panel,t,Rect2(x+31,6,150,40))
		var meter:=_meter(panel,Vector2(x,51),128 if i<2 else 172,B.MINT)
		_parts.append([t,meter])
	_unfollow=B.button("追うのをやめる","back",_stop_follow,"sea",18)
	_unfollow.tooltip_text="前の広さに戻す（Esc）　選んだ仲間の仕事は変わりません"
	_unfollow.hide()
	B.put(self,_unfollow,Rect2(18,582,306,44))
	_zoom_out=B.button("","minus",_zoom.bind(-1),"plain")
	_zoom_in=B.button("","plus",_zoom.bind(1),"plain")
	_scale_key=B.button("標準","",_zoom.bind(0),"plain",16)
	for j in 3:
		var button:Button=[_zoom_out,_scale_key,_zoom_in][j]
		button.tooltip_text=["少し引く（ホイール下）","いつもの大きさに戻す","近づく（ホイール上）"][j]
		B.put(self,button,Rect2([1088,1140,1218][j],582,[44,70,44][j],44))

func _build_keys() -> void:
	var rail:=B.board(self,Rect2(16,636,1248,72),Color("6e918b"))
	for spec in [
		["view","舟の中","inside",160,"sea","外を見る O ／ 舟の中 I"],
		["build","製作","work",134,"sea","製作・装備の比べ方（F）"],
		["jobs","仕事","request",134,"sea","作る順番や保留を変更"],
		["crew","仲間","crew",134,"sea","行動を見る・装備や指示を変える"],
		["chest","倉庫","load",134,"plain","持ち物と倉庫（Tab）"],
		["map","地図","map",134,"plain","行き先を見る（M）"],
		["more","その他","menu",151,"plain","狩り・改造・保存・案内"],
		["stop","停車","hold",174,"sea","走るのをやめる。舟の仕事は進みます"]
	]:
		var id:String=spec[0]
		var k:=3
		var b:=B.button(spec[1],spec[2],_action.bind(id),spec[k+1],19)
		var x:int=12
		for other in _keys.values(): x+=int(other.size.x)+9
		b.tooltip_text=spec[k+2]
		B.put(rail,b,Rect2(x,11,spec[k],50))
		_keys[id]=b
	_stop=_keys.stop
	_held_leg=B.board(self,Rect2(18,100,420,62))
	_held_message=B.text("停車中",17,B.GOLD)
	_held_message.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	_held_message.clip_text=true
	_held_message.add_theme_constant_override("line_spacing",0)
	B.put(_held_leg,_held_message,Rect2(16,5,248,52))
	B.put(_held_leg,B.button("走る","go",_toggle_speed,"gold"),Rect2(273,9,132,44))
	_held_leg.hide()

func _build_issue() -> void:
	_problem=B.board(self,Rect2(16,96,490,116),Color("ffbf77"))
	_problem_title=B.text("",19,B.GOLD)
	B.put(_problem,_problem_title,Rect2(14,6,462,30))
	_problem_reason=B.text("",17,B.IVORY)
	B.put(_problem,_problem_reason,Rect2(14,34,462,28))
	_visit=B.button("様子を見る","inside",_inspect_fault)
	B.put(_problem,_visit,Rect2(14,64,169,44))
	_solve=B.button("修理を急ぐ","fix",_priority,"gold")
	B.put(_problem,_solve,Rect2(194,64,176,44))
	_problem_bar=_meter(_problem,Vector2(382,83),92,B.MINT)
	_problem.hide()

func _build_encounter() -> void:
	_meeting=B.board(self,Rect2(16,96,430,126),Color("dca959"))
	_meeting_text=B.text("",18,B.GOLD)
	B.put(_meeting,_meeting_text,Rect2(14,5,405,64))
	_fight=B.button("戦う","hull",_encounter.bind(true),"danger")
	_skip=B.button("戦わず通る","go",_encounter.bind(false))
	B.put(_meeting,_fight,Rect2(14,72,173,44))
	B.put(_meeting,_skip,Rect2(198,72,218,44))
	_meeting.hide()

func _build_menu() -> void:
	_more=B.board(self,Rect2(764,340,498,284))
	B.put(_more,B.text("旅の支度",21,B.GOLD),Rect2(19,8,140,36))
	preload("res://scripts/voyage_watch/soundscape.gd").add_control(_more,g,Rect2(160,9,181,44))
	B.put(_more,B.button("閉じる","back",dismiss,"plain"),Rect2(353,9,130,44))
	for i in 8:
		var labels:=["保存・読み込み","前の便の成果","狩り・精錬","車両の改造","部屋の配置","舟の設備 B","作り置き・方針 P","記録と整備"]
		var action:=str(["save","report","hunt","vehicle","rooms","buildings","policy","condition"][i])
		var option:=B.button(labels[i],["save","check","request","outside","inside","work","crew","fix"][i],_action.bind(action))
		B.put(_more,option,Rect2(15+(i%2)*239,62+(i/2)*53,229,45))
		_keys[action]=option
	_more.hide()
	_ledger=B.board(self,Rect2(23,252,562,369))
	B.put(_ledger,B.text("運行記録",23,B.GOLD),Rect2(20,14,168,36))
	_distance=B.text("",18)
	B.put(_ledger,_distance,Rect2(21,58,520,44))
	B.put(_ledger,B.button("閉じる","back",dismiss,"plain"),Rect2(417,12,129,44))
	_log=B.text("",17,B.MUTED)
	_log.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	_log.clip_text=true
	B.put(_ledger,_log,Rect2(21,109,518,122))
	_self=B.button("応急修理","fix",func():g.emergency_repair())
	_assign=B.button("仲間に修理を頼む","crew",func():g.request_repair())
	B.put(_ledger,_self,Rect2(18,302,245,48))
	B.put(_ledger,_assign,Rect2(276,302,269,48))
	_reason=B.text("",17,B.MINT)
	_reason.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	B.put(_ledger,_reason,Rect2(20,239,521,54))
	_ledger.hide()
	_roster=B.board(self,Rect2(369,349,545,275))
	B.put(_roster,B.text("乗っている仲間",22,B.GOLD),Rect2(16,10,306,37))
	B.put(_roster,B.button("閉じる","back",dismiss,"plain"),Rect2(397,9,132,44))
	for i in 3:
		var button:=B.button("","crew",_pick_crew.bind(i))
		button.clip_text=true
		B.put(_roster,button,Rect2(16,61+52*i,512,45))
		_sheets.append(button)
	B.put(_roster,B.button("全員の装備と仕事","menu",_action.bind("all"),"plain"),Rect2(16,218,512,46))
	_roster.hide()

func _encounter(fight:bool) -> void:
	var en=g.vehicle_hunt.road_encounter
	if en!=null and en.status()=="offered":en.choose(fight)
	_refresh_left=0.0

func _pick_crew(i:int) -> void:
	if i>=g.workers.size():return
	var w=g.workers[i]
	if w.away or w.floor_i==0:
		dismiss()
		g.detail.open_worker(w)
		return
	inspect(_nearest(w.position),i)

func _priority() -> void:
	if _watch!=null and _watch.can_boost():
		_watch.boost()
		_refresh_left=0.0

func _inspect_fault() -> void:
	if _watch!=null and _watch.phase!="":inspect(_watch.room_slot())

func _toggle_speed() -> void:
	if not Lane.active(g):
		if g.town.location_ok():
			if g.town_ui._waiting:g.town_ui.close()
			else:g.town_ui.request_open()
		elif g.world.region=="c_quarry":g.mine_arrival_gate.return_to_station()
		else:
			g.map_ui.open()
			if g.map_ui.is_open():g.map_ui.select_region(g.world.region)
	elif g.target_speed>0:
		_previous_speed=g.target_speed
		g.target_speed=0.
	else:
		g.target_speed=_previous_speed
	_refresh_left=0.0

func _action(id:String) -> void:
	if expanded==id:
		dismiss()
		return
	# The tray and the buttons in a close-up lead to the same desks.
	if focus.is_empty() or id not in ["build","jobs","chest"]:dismiss()
	match id:
		"view":_switch()
		"build":g.craft_ui.open()
		"jobs":g.craft_ui.open_jobs()
		"map":g.map_ui.open()
		"chest":g.inventory_ui.open()
		"all":g.detail.toggle()
		"crew":
			expanded="crew"
			_roster.show()
		"more":
			expanded="more"
			_more.show()
		"hunt":
			if Lane.active(g):
				expanded="hunt"
				hud.set_hunt_open(true)
			else:
				g.navigation.activate("その他")
		"save":g.save_ui.open()
		"report":_receipts.show_full()
		"condition":
			expanded="condition"
			_ledger.show()
		"policy":g.policy.toggle()
		"vehicle":g.vehicle_ui.open()
		"rooms":g.room_ui.open()
		"buildings":g.build_ui.open()
		"stop":_toggle_speed()
	_refresh_left=0.0

func _inside(interior:bool) -> void:
	if Lane.active(g):
		g.base_view.set_travel_cabin(interior)
	else:
		g.base_view.set_mode(BaseView.Mode.INTERIOR if interior else BaseView.Mode.EXTERIOR,true)

func _switch() -> void:
	_inside(g.base_view.is_exterior())

func dismiss() -> void:
	if focus!="":
		g.remove_meta("cabin_focus")
		g.remove_meta("cabin_member")
		g.follow_target=_prior_follow if is_instance_valid(_prior_follow) else null
		if _return_out and _road==Lane.active(g):_inside(false)
		_return_out=false
		focus=""
		person=-1
	_detail.dismiss()
	_roster.hide()
	_more.hide()
	_ledger.hide()
	if expanded=="hunt":
		hud._details_open=false
		hud._hunt_open=false
	expanded=""
	_refresh_left=0.0
	queue_redraw()

func inspect(slot:String,worker_index:int=-1) -> void:
	if not Rooms.SLOTS.has(slot) or not g.base.uses_voyage_art():return
	if focus=="":
		dismiss()
		_return_out=g.base_view.is_exterior()
		_prior_follow=g.follow_target
		g.follow_target=null
	_inside(true)
	focus=slot
	person=worker_index
	g.set_meta("cabin_member",worker_index)
	g.set_meta("cabin_focus",slot)
	_detail.show_room(slot,person)
	_refresh_left=0.0
	queue_redraw()

func _nearest(point:Vector2) -> String:
	var best:=""
	var d:=INF
	for slot in Rooms.SLOT_ORDER:
		var r:=Rooms.overlay_rect(slot)
		var dd:=r.get_center().distance_squared_to(point)
		if dd<d:
			d=dd
			best=slot
	return best

func _room_at(pos:Vector2) -> String:
	if g.base_view.is_exterior() or not g.base.uses_voyage_art():return ""
	var world_point:Vector2=g.get_canvas_transform().affine_inverse()*pos
	for slot in Rooms.SLOT_ORDER:
		if Rooms.overlay_rect(slot).grow(3).has_point(world_point):return slot
	return ""

func allow_cabin_follow(w) -> bool:
	return _aboard() and is_instance_valid(w) and not w.away and w.floor_i>0

func start_follow(w) -> void:
	if not allow_cabin_follow(w):return
	if focus!="" or expanded!="":dismiss()
	if not Lens.tracking(g):
		_follow_from_outside=g.base_view.is_exterior()
	_inside(true)

func _stop_follow() -> void:
	g.follow_target=null
	if _follow_from_outside:_inside(false)
	_follow_from_outside=false
	_unfollow.hide()
	_refresh_left=0.

func _zoom(n:int) -> void:
	if not g.base_view.is_exterior() and Lens.tracking(g):
		var zoom:=Lens.FOLLOW_DEFAULT if n==0 else clampf(Lens.follow_scale(g)+n*.15,Lens.FOLLOW_MIN,Lens.FOLLOW_MAX)
		g.set_meta("follow_zoom",zoom)
		_refresh_left=0.
		return
	var prop:="outer_zoom" if g.base_view.is_exterior() else "inner_zoom"
	var old:float=g.get_meta(prop,1.0)
	g.set_meta(prop,1.0 if n==0 else clampf(old+n*.125,1.0 if prop=="outer_zoom" else .625,1.875 if prop=="outer_zoom" else 1.25))
	_refresh_left=0.0

func _input(event:InputEvent) -> void:
	if not visible or g.has_open_management_panel() or _receipts.full():return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode==KEY_ESCAPE and expanded=="" and focus=="" and Lens.tracking(g):
			_stop_follow()
			get_viewport().set_input_as_handled()
			return
		if event.keycode==KEY_ESCAPE and (expanded!="" or focus!=""):
			if _detail and _detail.back_to_room():
				get_viewport().set_input_as_handled()
				return
			dismiss()
			get_viewport().set_input_as_handled()
		if event.keycode in [KEY_I,KEY_O] and (expanded!="" or focus!=""):
			dismiss()

func _unhandled_input(event:InputEvent) -> void:
	if not visible or g.has_open_management_panel() or _receipts.full():return
	if event is InputEventMouseButton and event.pressed:
		if event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN] and focus=="" and not expanded:
			_zoom(1 if event.button_index==MOUSE_BUTTON_WHEEL_UP else -1)
		elif event.button_index==MOUSE_BUTTON_LEFT:
			if expanded!="":
				dismiss()
			else:
				var p:Vector2=g.get_canvas_transform().affine_inverse()*event.position
				var person_at=g._pick_worker_at(p)
				var slot:=_room_at(event.position)
				if person_at!=null and person_at.floor_i>0:
					inspect(_nearest(person_at.position),g.workers.find(person_at))
				elif slot!="":
					inspect(slot)
				elif focus!="":
					dismiss()
				elif g.base_view.is_exterior() and Rect2(-168,114,1088,434).has_point(p):
					_inside(true)
				else:return
		else:return
		get_viewport().set_input_as_handled()


func _aboard() -> bool:
	if g==null or g.game_over or g.base==null or not g.base.uses_voyage_art():return false
	if g.world==null or g.town==null or g.town.game==null or not g.world.active or g.quarry.state!="road":return false
	if g.mine_arrival_gate!=null and g.mine_arrival_gate.visible_state()!="idle":return false
	return Lane.active(g) or (g.world.phase=="stopped" and g.world.first_region())

func _view() -> void:
	var outside:bool=g.base_view.is_exterior()
	var b:Button=_keys.view
	b.text="舟の中" if outside else "外を見る"
	B.dress(b,"inside" if outside else "outside","sea",19)
	_keys.report.disabled=_watch==null or _watch.report.is_empty()
	_keys.report.tooltip_text="移動が終わると見られます" if _keys.report.disabled else "直近の旅でできたこと"
	_keys.hunt.text="狩り・精錬" if _road else "探索・案内"
	_stop.text=("停車" if g.target_speed>0 else "走る") if _road else "街に入る"
	B.dress(_stop,("hold" if g.target_speed>0 else "go") if _road else "harbor","plain" if _road and g.target_speed>0 else "gold",19)
	_stop.tooltip_text=("走るのをやめる。舟の仕事は進みます" if g.target_speed>0 else "走行再開") if _road else "市場・給油・交易所"
	if not _road and g.town_ui._waiting:
		_stop.text="入街をやめる"
		_stop.tooltip_text=g.town.entry_reason()
		B.dress(_stop,"back","plain",18)
	elif not _road and not g.town.location_ok():
		var region:String=g.world.region
		_stop.text={"b_forest":"廃工場へ","c_quarry":"採集地へ","d_yard":"給油所へ"}.get(region,"駅を見る")
		_stop.tooltip_text="4つの採集地・舟の加工場へ戻る" if region=="c_quarry" else "この場所の仕事と行き先を地図で見る"
		B.dress(_stop,"go","gold",19)
	for button in [_zoom_in,_zoom_out,_scale_key]:
		button.visible=not expanded and not focus
	var factor:float=g.get_meta("outer_zoom" if outside else "inner_zoom",1.)
	_zoom_in.disabled=factor>=(1.875 if outside else 1.25)
	_zoom_out.disabled=factor<=(1.0 if outside else .625)
	if outside and g._tow_road_view() and g.base.uses_voyage_art():
		var trailer_bounds:Dictionary=g.base.tow_road_geometry()
		factor=preload("res://ui/voyage/lens.gd").tow_factor(factor,float(trailer_bounds.right)-float(trailer_bounds.left))
	var following:bool=not outside and Lens.tracking(g)
	_unfollow.visible=following and _scale_key.visible
	if following:
		_unfollow.text="%sを追うのをやめる"%g.follow_target.char_name
		factor=Lens.follow_scale(g)
		_zoom_in.disabled=factor>=Lens.FOLLOW_MAX-.001
		_zoom_out.disabled=factor<=Lens.FOLLOW_MIN+.001
	_scale_key.tooltip_text="追うときの大きさに戻す（170%）" if following else "いつもの大きさに戻す"
	_scale_key.text="標準" if is_equal_approx(factor,1.0) else "%d%%"%roundi(factor*100)
	if _ledger.visible:
		var secs:=int(g.director.elapsed)
		_distance.text="走行 %.1f km　経過 %d分 %02d秒　速度 %d" % [g.director.distance/2500.0,secs/60,secs%60,roundi(g.scroll_speed)]
		var history:PackedStringArray=[]
		for event in g.director.log.slice(-4):history.append(str(event.text))
		_log.text=WorldMapUI.valley_route_text("\n".join(history))
		var kits:int=AutoCraftGuard.available(g,GameData.Item.REPAIR_KIT)
		_self.text="応急修理（修理板 %d）"%kits
		_self.disabled=g.emergency_repair_target()<0 or kits<=0
		var order:Dictionary=g.repair_order_info()
		_assign.disabled=order.part<0 or order.missing>0 or order.assigned!=null or not g.workers.any(func(w):return w.ai.manual_repair_reason().is_empty())
		_reason.text=g.repair_stock_hint() if kits==0 else ("傷のある部位に修理板を使えます。" if not _self.disabled else "今、修理できる部位はありません。")
		if _assign.disabled and not _self.disabled:
			if is_instance_valid(order.assigned):
				_reason.text="%sに修理を頼んでいます。"%order.assigned.char_name
			elif order.part<0:
				_reason.text="仲間に頼めるのは耐久が%dを下回る部分です。今は応急修理が使えます。"%int(GameData.REPAIR_BELOW)
			else:
				_reason.text="今は頼める仲間がいません。修理板で応急修理できます。"
	if _roster.visible:
		for i in _sheets.size():
			var b1:Button=_sheets[i]
			b1.visible=i<g.workers.size()
			if not b1.visible:continue
			var w=g.workers[i]
			var action:String=w.ai.status_text()
			if action in ["待機中","探し中…"]:action="ひと休み"
			if _watch!=null and _watch.assigned(w):action=_watch.duty_text()
			var bag:=Plan.bag_label(w)
			var tag:="%s　%s"%[w.char_name,action]
			b1.text=tag if bag.is_empty() else tag+"　"+Plan.bag_label(w,true)
			b1.tooltip_text=tag if bag.is_empty() else tag+"　"+bag

func _gauges() -> void:
	var world=g.world
	var station:String=Destination.from_game(g) if _road else world.region
	var dest:String=Destination.LABELS.get(station,WorldMapDB.name_of(station,world.map_profile))
	_route.text=dest+(" へ" if _road else "")
	var left:=Plan.distance_to_stop(g) if _road else -1.0
	var eta:float=left/g.scroll_speed if left>=0 and g.scroll_speed>0 and world.phase=="travel" else -1.0
	_junction=""
	_leg_wait=""
	if _road and world.phase in ["arriving","departing","turning"]:
		_leg_wait=world.ready_reason()
		if world.phase=="arriving" and station!=world.destination:
			_junction=Destination.LABELS.get(world.destination,WorldMapDB.name_of(world.destination,world.map_profile))
	if not _road and g.town_ui._waiting:
		_left.text="入街の準備中"
	elif not _road:_left.text="停泊中"
	elif world.phase=="departing":_left.text="出発準備中"
	elif _junction!="":_left.text="通過待ち" if _leg_wait!="" else "途中の拠点"
	elif world.phase=="arriving":_left.text="到着待ち" if _leg_wait!="" else "到着します"
	elif world.phase=="turning":_left.text="引き返します"
	elif g.target_speed<=0:_left.text="停車中"
	elif eta>=0:_left.text="あと約 %d 秒"%ceili(eta)
	else:_left.text="移動準備中"
	# Trip length is a physical length, not a stopwatch. Pausing or a damaged
	# engine must never send the progress bar backwards.
	var ratio:=1.0
	if _road:
		var portion:float=world.progress if world.direction==1 else world.road_length()-world.progress
		if world.phase=="departing":
			_cached_target=""
			ratio=0.0
		elif left>=0:
			if _cached_target!=station or left>float(_page.get_meta("length",0.0))+.01:
				_cached_target=station
				_page.set_meta("length",maxf(world.road_length(),left+portion))
			ratio=1.0-left/maxf(1.,float(_page.get_meta("length",1.)))
		else:
			ratio=_progress.size.x/387.
	else:_cached_target=""
	_progress.size.x=roundf(387*clampf(ratio,0,1))
	_progress.color=B.MINT if _road else Color("499087")
	var values:Array=[g.base.condition(GameData.Part.HULL),g.base.fuel,g.storage.current_weight()]
	var caps:Array=[100.,GameData.FUEL_CAP,g.storage.max_weight()]
	for i in 3:
		var t:Label=_parts[i][0]
		var fill:ColorRect=_parts[i][1]
		var value:float=values[i]
		var percent:=clampf(value/maxf(1,float(caps[i])),0,1)
		var bad:bool=(percent<.22 if i<2 else percent>=.9)
		fill.color=B.ALERT if bad else [B.MINT,B.GOLD,Color("93cfea")][i]
		fill.size.x=(128 if i<2 else 172)*percent
		t.text=(["耐久 ","燃料 ","積載 "][i] + str(floori(value+.0001)))+("/"+str(int(caps[i])) if i==2 else "")
		if i<2:
			t.text=["耐久 ","燃料 "][i]+preload("res://ui/voyage/levels.gd").short(value)
		if bad:t.text="! "+t.text
		t.add_theme_color_override("font_color",B.ALERT if bad else B.IVORY)

func _notices() -> void:
	var quiet:bool=expanded!="" and expanded!="hunt"
	_problem.visible=not quiet and _watch!=null and _watch.phase!="" and focus==""
	if _problem.visible:
		var solved:bool=_watch.phase=="clear"
		_problem_title.text=("✓ " if solved else "！")+_watch.headline()
		_problem_title.add_theme_color_override("font_color",B.MINT if solved else B.GOLD)
		_problem_reason.text=_watch.detail()
		_solve.disabled=not _watch.can_boost()
		_solve.text="対応を優先中" if _watch.boosted else "修理を急ぐ"
		_solve.visible=not solved
		_visit.visible=not solved
		_problem_bar.get_parent().visible=not solved
		_problem_bar.size.x=roundi(92*_watch.progress)
		_problem.size.y=70 if solved else 116
	var enc=g.vehicle_hunt.road_encounter
	var state:String=enc.status() if _road and enc!=null else ""
	if state=="receipt" and not _seen_receipt:
		_receipt_left=4.5
	_seen_receipt=state=="receipt"
	_meeting.visible=state!="" and not quiet and focus=="" and (state!="receipt" or _receipt_left>0)
	if _meeting.visible:
		match state:
			"offered":_meeting_text.text="サソリを発見　そのままなら通過\n戦うと肉を狙えます。舟に傷がつくことも"
			"fighting":_meeting_text.text="サソリと戦っています"
			"receipt":_meeting_text.text="サソリを撃退　"+enc.receipt_text()
			_:_meeting_text.text="通過します"
		_fight.visible=state=="offered"
		_skip.visible=state=="offered"
		_meeting.position.y=220 if _problem.visible else 96
		_meeting.size.y=126 if _fight.visible else 74
	var waiting:bool=not _road and g.town_ui._waiting
	var auto_wait:bool=_leg_wait!="" and g.target_speed>0.0
	_held_leg.visible=(waiting or (_road and g.target_speed<=0.0) or auto_wait) and not quiet and (focus=="" or auto_wait)
	_held_leg.get_child(1).visible=not auto_wait
	if waiting:
		_held_message.text=g.town.entry_reason()
		_held_leg.get_child(1).text="やめる"
	elif _held_leg.visible:
		_held_leg.get_child(1).text="走る"
	_held_leg.position.y=(_meeting.position.y+_meeting.size.y+6) if _meeting.visible else (220 if _problem.visible else 96)
	if auto_wait:
		_held_message.text=(_junction+"で通過待ち\n" if _junction!="" else "")+_leg_wait
	elif not waiting:_held_message.text="停車中　舟の仕事は続行"
	_held_message.size=Vector2(388 if auto_wait else 248,52)
	if _problem.visible or _meeting.visible:_peek.hide()

func _pointer() -> void:
	var hover:=""
	var line:=""
	if not expanded and not focus and get_viewport().gui_get_hovered_control()==null:
		var screen:=get_viewport().get_mouse_position()
		hover=_room_at(screen)
		if hover!="":
			var k:String=g.room_layout.get(hover,"empty")
			line=Detail.NAMES.get(k,"部屋")+"　クリックで近くを見る"
			var at=g._pick_worker_at(g.get_canvas_transform().affine_inverse()*screen)
			if at!=null:line=at.char_name+"　"+at.ai.status_text()+"　クリックで様子を見る"
		elif g.base_view.is_exterior() and Rect2(-168,114,1088,434).has_point(g.get_canvas_transform().affine_inverse()*screen):
			line="舟をクリックすると、中の様子が見られます"
	if _hover!=hover or hover!="":queue_redraw()
	_hover=hover
	_peek.visible=not line.is_empty()
	_instruction.text=line

func _draw() -> void:
	if not _hover or not visible:return
	var bounds:Rect2=g.get_canvas_transform()*Rooms.overlay_rect(_hover)
	draw_rect(bounds,Color("ffdb790f"))
	for x in [-1,1]:
		for y in [-1,1]:
			var p:=bounds.get_center()+bounds.size*Vector2(x,y)*.5
			draw_polyline(PackedVector2Array([p-Vector2(x*16,0),p,p-Vector2(0,y*16)]),B.GOLD,3)

func _process(dt:float) -> void:
	if hud==null or g==null or g.navigation==null or g.mine_arrival_gate==null:return
	var on:=_aboard()
	var road:=Lane.active(g)
	if _road!=road:
		_road=road
		dismiss()
	var modal:bool=g.has_open_management_panel() or _receipts.full()
	var awake:bool=on and not modal
	# Keep the room anchor across task and stock checks. Changing route or
	# entering another location always releases it, even if a panel is open.
	var over_room:bool=on and not focus.is_empty() and (
		(g.craft_ui!=null and g.craft_ui.is_open())
		or (g.inventory_ui!=null and g.inventory_ui.is_open())
		or (g.policy!=null and g.policy.is_open()))
	if not awake and not over_room and (not expanded.is_empty() or not focus.is_empty()):dismiss()
	if focus!="" and g.base_view.is_exterior() and not g.base_view.is_fading():dismiss()
	visible=awake
	if not awake:return
	if person>=0 and person<g.workers.size():
		var w=g.workers[person]
		if w.away or w.floor_i==0:
			dismiss()
		else:
			var next:=_nearest(w.position)
			if focus!=next:
				focus=next
				g.set_meta("cabin_focus",focus)
	_watch=g.get_meta("voyage_watch",null)
	_receipt_left=maxf(0,_receipt_left-dt)
	_refresh_left-=dt
	if _refresh_left<=0.0:
		_refresh_left=.12
		_view()
		_gauges()
		_notices()
	_pointer()

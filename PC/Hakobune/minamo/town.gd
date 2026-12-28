extends "res://minamo/ui/portrait.gd"
## A walkable water district. Select an entrance to walk there or open the
## illustrated map to jump straight inside, sharing the same economic state.
var pump_request=false
var repeat_gate=""
var repeat_point=Vector2.ZERO
var repeat_until=0
var physical_keys={}
var load_ok=false
var last_where=""
var held_burst=false
const Music=preload("res://minamo/ui/audio.gd")
const POINTER_NONE=-3
const POINTER_MOUSE=-1
const MAX_DRAG=24.
const CHECKOUT_COOLDOWN=340
const READY_MS=120
var music=Music.new()
var pointer_id:=POINTER_NONE
var origin_press=Vector2.ZERO
var moved:=false
var epoch=0
var locked_until:=0
var paint_timer=0.
var ui_live:=false
var clicks=0
var revision=0
var down_epoch=0
var delayed_log:=""
var draw_count=0
var last_scene_time=0
var save_error:=false
var reopen_tag:=""
var old_accumulation:=true
func _ready():
	# If both legs of a rapid swipe land inside a single draw frame, the
	# default motion merger can turn it into a purchase. Keep both samples.
	old_accumulation=Input.use_accumulated_input
	Input.use_accumulated_input=false

	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	var references=plate.warm_resources()
	attach_world()
	get_window().size_changed.connect(resize_window)
	spread()
	choose_output(false)
	street.arrived.connect(open_entrance)
	street.step_taken.connect(footstep)
	plate.people.warmup()
	references.clear()
	var restored=storage.read_data()
	if restored:
		economy.state=restored.state
		muted=restored.mute
		restore_motion(restored)
	load_ok=true
	plate.equipment(s.mods,s.fixed)
	refresh_light()
	music.quiet=muted
	add_child(music)
	if storage.last_warning!="":message(storage.last_warning,false,6.)
	get_window().focus_exited.connect(clear_keys)
	get_window().focus_exited.connect(cancel_pointer)
	set_process_input(true)
	queue_redraw()
func clear_keys():
	physical_keys.clear()
func footstep(kind:String,strength:float):
	music.step(kind,strength)
func restore_motion(record):
	# Preserve the exact last safe point, including a personal choice of walker.
	var at=street.nav.nearest(record.at,1.5)
	if at==street.nav.NONE:
		street.home()
		return
	for i in 2:
		if street.hero.kind==record.walker:break
		street.swap()
	street.hero.place(at,record.facing)
	street.zoom_to(0 if record.zoom<.94 else (1 if record.zoom<1.25 else 2),true)
func resize_window():
	if spread():reflow()
func refresh_light():
	street.civic_time=int(s.time)
	street.animation.air.queue_redraw()
	var hr=fposmod(s.time,1440.)/60.
	var evening=maxf(smoothstep(15.,17.75,hr),1.-smoothstep(5.75,8.5,hr))
	var dark=maxf(smoothstep(17.75,19.7,hr),1.-smoothstep(4.25,5.75,hr))
	if sky>0:
		evening=1. if sky>1 else 0.
		dark=1. if sky==3 else 0.
	plate.light(evening,dark)
func write_save()->bool:
	var success=storage.write_data(s,street.hero.pos,street.hero.facing,[.8,1.,1.6][street.preset],muted,street.hero.kind)
	save_error=not success
	if not success:
		message(storage.last_warning if storage.last_warning!="" else "記録できませんでした。保存先を確認してください",false,5.)
	return success
func stamp(record:String,code:String):
	if not s[record][code]:
		s[record][code]=true
		if not write_save():s[record][code]=false
func message(text,success=true,seconds=2.6):
	note=text;good=success;note_time=seconds
	queue_redraw()
func report(text,success=true,seconds=4.2):
	sentence=text;reply_for=seconds;good=success
	queue_redraw()
func cancel_pointer():
	pointer_id=POINTER_NONE;down_id="";dragging=false;moved=false
func reflow():
	if overlay!="transfer" and trolley:leave_rails()
	# The folio covers both screens. Stop the hidden stage and its draw calls
	# while reading. Do not charge game time or restart the patrols on close.
	var covered=overlay in ["folk","fit","survey","trial","transfer"]
	choose_output(covered)
	plate.set_process(not covered)
	clear_keys()
	street.selected=here=="water" and overlay=="" and not calm
	epoch+=1
	ui_live=false
	cancel_pointer()
	focus_id="";tip_for=0.;kb_id=""
	queue_redraw()
func wipe_pick():
	receipt={};intent={}
	changed_qty=false;count=1
	service_anim=0;reply_for=0.;speech=0
func open_entrance(loc:String):
	if here!="water" or overlay!="":return
	var pump=pump_request and loc=="garage"
	pump_request=false
	goto(loc)
	if pump:tab=3
func goto(loc:String):
	if not loc in Plate.PLATES:return
	previous=here
	street.cancel()
	if loc in BUILDINGS and street.hero.pos.distance_to(street.nav.door(loc))>.49:
		street.arrive_direct(loc)
	if loc=="water" and previous in BUILDINGS and street.preset==0:street.zoom_to(1,true)
	if loc=="atlas" and here=="atlas":previous="chart"
	here=loc
	menu_item=0;tab=0;sel=0;sheet=0
	overlay="";calm=false
	wipe_pick()
	note_time=0 if not save_error else note_time
	plate.change(loc)
	plate.equipment(s.mods,s.fixed)
	if loc in BUILDINGS:stamp("stamps",loc)
	music.enter(here)
	transition=.0
	reflow()
func turn_to(place):
	if place in ["water","chart","atlas"] or place in BUILDINGS:goto(place)
func show_overlay(id):
	overlay=id
	calm=false
	reflow()
func back():
	if calm:
		calm=false
		reflow();return
	if overlay!="":
		if overlay=="transfer":show_overlay("fit")
		elif overlay=="reset":show_overlay("menu")
		else:show_overlay("")
		music.ping("leave",-8.)
		return
	if here=="atlas":
		goto(previous if previous in ["chart","cabin"] else "water")
	elif here!="water":goto("water")
	else:show_overlay("menu")
func open_book(idx):
	who=clampi(int(idx),0,4)
	angle=36.;gait=0.;motion=0;twirl=false
	show_overlay("folk")
	stamp("visitors",Folk.KIND[who])
	music.ping("visitor")
func post_payment(q):
	var k=q.a
	changed_qty=false
	service_anim=.43
	plate.equipment(s.mods,s.fixed)
	refresh_light()
	if k=="journey":
		street.home()
		write_save()
		goto("water")
		receipt=q
		show_overlay("homecoming")
		music.ping("dock")
		return
	receipt=q
	var tag={"rest":"supper","gather":"stone","install":"plate","stock":"bolt","cash":"bolt","restore":"ring","depot":"water","orchard":"leaf","smelt":"bolt"}.get(k,"coin")
	music.ping(tag)
	report(q.result,true,5.)
	if k in ["cancel","deliver","order"]:
		sel=0
	elif k=="sell":
		# Match item even if it just moved to the empty part of the list.
		var choices=options()
		for i in choices.size():
			if choices[i][1]==q.k:
				sel=i
				if s.bag[q.k]==0:
					sel=min(sheet*ROWS,choices.size()-1)
				sheet=int(sel/ROWS)
				break
	count=1
	reflow()
func pay():
	var now=Time.get_ticks_msec()
	if now<locked_until:return
	var fresh_offer=ticket()
	if not fresh_offer:
		return
	if not fresh_offer.ok:
		message(fresh_offer.reason,false)
		music.ping("denied")
		return
	if intent.is_empty() or intent!=fresh_offer:
		message("選んだ内容をもう一度確認してください",false)
		reflow();return
	var before=s.duplicate(true)
	if not economy.commit(intent):
		message("見積もりを更新しました",false)
		reflow();return
	if not write_save():
		economy.state=before
		music.ping("denied")
		reflow();return
	locked_until=now+CHECKOUT_COOLDOWN
	note_time=0.
	post_payment(fresh_offer)
func new_record():
	var old=s.duplicate(true)
	if storage.blocked and not storage.isolate_broken():
		message("旧記録を保護できなかったため中止しました",false);return
	economy.state=C.start()
	var oldpose={"at":street.hero.pos,"walker":street.hero.kind,"facing":street.hero.facing,"zoom":[.8,1.,1.6][street.preset]}
	street.home()
	if not write_save():
		restore_motion(oldpose)
		economy.state=old;return
	locked_until=0;sky=0
	goto("water");refresh_light()
	message("この街の試作記録を作り直しました")
func move_for(val:String):
	if here!="water" or not val in BUILDINGS:return
	if street.nearby()==val or street.action_at==val:
		open_entrance(val)
	elif street.go_inside(val):music.ping("select",-6.)
	else:message("入口までの道が見つかりません",false)
func step_on(p:Vector2):
	if here!="water" or not overlay.is_empty():return
	var spot=street_point(p)
	if not Rect2(0,0,1280,720).has_point(spot):return
	var precise=Input.is_key_pressed(KEY_CTRL)
	# A second tap can land on a different pixel of the zooming street.
	if not precise and repeat_gate!="" and street.action_at==repeat_gate and Time.get_ticks_msec()<=repeat_until and spot.distance_to(repeat_point)<27:
		action("skipwalk")
		return
	repeat_gate=""
	var gate=street.place_at(spot)
	pump_request=not precise and street.world_at(spot).distance_to(street.pos3(street.nav.data.fx.pump[0].at)+Vector2(0,.71))<1.10
	if pump_request:move_for("garage");return
	var visitor=street.near_person(spot)
	if visitor>=0 and not precise:open_book(visitor);return
	if gate!="" and not precise:
		repeat_gate=gate
		repeat_point=spot
		repeat_until=Time.get_ticks_msec()+520
		move_for(gate)
		return
	if not street.aim_at(spot,precise):
		message("そこは通れません。石畳か土の道を選んでください",false,1.7)
		music.ping("denied",-10.)
func mark_destination(pos:Vector2):
	var bounds=map_sheet()
	if overlay!="survey" or not bounds.has_point(pos):return
	var point=(pos-bounds.get_center())*72./bounds.size.x
	var tile=street.nav.kind(point)
	var dest=street.nav.nearest(point,.83)
	if tile in ["water","outer"] or dest==street.nav.NONE or absf(street.nav.altitude(point)-street.nav.altitude(dest))>.21:
		message("歩ける場所に印を置いてください",false,1.75)
		return
	note_time=0.
	marked_point=dest
	plot_route("marked")
	music.ping("select",-6.)
	reflow()
func action(id:String):
	if id=="":return
	if id=="voyage" and here=="water" and overlay=="":
		voyage_requested.emit()
		return
	clicks+=1
	var args=id.split(":")
	var key=args[0]
	var val=args[1] if args.size()==2 else ""
	var j=int(val)
	if key=="grove" and here=="water" and overlay=="":
		street.grove.choose(self,val)
		return
	if key in ["walk","routewalk","routefast","switch","to","survey","use"]:
		street.grove.resume(street)
	if key=="peephole" and here=="water" and overlay=="":
		street.reveal=not street.reveal
		if not calm and val=="keyboard":message("建物や水車の手前を透かす" if street.reveal else "建物や水車を透かさない")
		queue_redraw()
		return
	if key=="castshade" and here=="water" and overlay in ["","light"]:
		street.actors_lit=not street.actors_lit
		if overlay=="light":show_overlay("")
		if not calm:message("人物に街の明かりを反映" if street.actors_lit else "人物を元の色で表示")
		return
	if key=="survey" and here in ["water","chart"]:
		if overlay=="survey":back();return
		if overlay!="":return
		if street.action_at in BUILDINGS:route_id=street.action_at
		elif street.stroll_id!="":
			route_id=street.stroll_id
			if route_id=="marked":marked_point=street.stroll_pos
		plot_route(route_id)
		show_overlay("survey")
		music.ping("opened",-6.)
		return
	if overlay=="survey" and key in ["sights","services"]:
		if (key=="sights")!=scenic():plot_route(last_stroll if key=="sights" else last_door)
		reflow()
		music.ping("select",-6.)
		return
	if overlay=="survey" and key in ["route","routefast","routewalk"]:
		if key=="route":
			plot_route(val)
			music.ping("select",-6.)
			return
		pump_request=false
		if scenic():
			var quick=key=="routefast"
			var p=route_stats.finish
			if not route_open:return
			if quick:
				for r in street.actors:
					if r!=street.hero and r.pos.distance_to(p)<.6:
						message("先客がいます。歩いて向かいましょう",false,2.)
						return
			var dest_tag=route_id
			var face=SPOTS[route_id][4] if route_id in SPOTS else -1
			var zoom=SPOTS[route_id][5] if route_id in SPOTS else 1
			goto("water")
			if not street.stroll(dest_tag,p,face,zoom,quick):message("通れる場所を選び直してください",false)
			return
		if key=="routefast":
			goto(route_id)
			return
		if not route_open:return
		var dest=route_id
		goto("water")
		move_for(dest)
		return
	if key=="trial" and here=="garage":
		audition()
		music.ping("opened",-5.)
		show_overlay("trial");return
	if overlay=="trial" and key in ["toggle","display","orderpart"]:
		if key=="toggle" and val in DEMO_ITEMS:
			sample_focus=val
			sample_parts[val]=not sample_parts[val]
		elif key=="display":
			if val=="current":sample_parts=s.mods.duplicate()
			elif val in ["full","base"]:
				for id_ in DEMO_ITEMS:sample_parts[id_]=val=="full"
		elif key=="orderpart":
			tab=0;sel=DEMO_ITEMS.find(sample_focus);sheet=0;wipe_pick()
			show_overlay("")
		music.ping("select",-5.)
		queue_redraw();return
	if key=="transfer" and overlay=="fit":
		open_rails()
		music.ping("opened",-5.)
		show_overlay("transfer");return
	if overlay=="transfer" and key in ["travel","traverse","cutaway","railbar"]:
		if key=="travel":scrub_to(j*.01)
		elif key=="traverse":change_motion()
		elif key=="cutaway":cutaway=not cutaway
		music.ping("select",-6.)
		queue_redraw()
		return
	if key=="fit" and here=="garage":
		layout_view=0
		music.ping("opened",-5.)
		show_overlay("fit");return
	if key=="plan" and overlay=="fit":
		layout_view=posmod(j,3)
		music.ping("select",-5.)
		queue_redraw();return
	if key=="walk":pump_request=false;move_for(val);return
	if key=="skipwalk" or (key=="use" and street.action_at!=""):
		if here=="water" and overlay=="" and street.action_at in BUILDINGS:
			open_entrance(street.action_at)
		return
	if key=="study" and here=="water":
		music.ping("select",-5.)
		if j==3:precision=not precision
		else:street.optics(clampi(j,0,2))
		show_overlay("")
		return
	if key=="cancelwalk":street.cancel();pump_request=false;return
	if key=="zoom":
		street.grove.viewpoint=-1
		street.zoom_to(j,street.grove.stopped)
		return
	if key=="use":
		var who_near=street.nearby()
		if who_near!="":open_entrance(who_near)
		elif not calm:message("施設の入口の近くで E を押してください")
		return
	if key=="swap":
		street.swap()
		if not calm:message(street.hero.NAMES[street.hero.kind]+" で歩きます")
		return
	if key=="near" and val in ROUTE_KEYS:
		goto("atlas")
		sel=ROUTE_KEYS.find(val)
		return
	if key=="to":turn_to(val);return
	if key in ["close","back","return"]:back();return
	if key=="folk":open_book(j);return
	if key=="scenery":
		calm=not calm
		if calm:constrain_lens(Vector2(640,360) if here in ["water","chart"] else Vector2(387,392))
		music.ping("select")
		reflow();return
	if key in ["menu","cargo","reset","light"]:
		music.ping("opened",-5)
		show_overlay(key);return
	if key=="pump":
		goto("garage");tab=3;return
	if key in ["pay","why"]:pay();return
	if key=="talk":
		wipe_speech()
		speech=posmod(speech+1,3)
		music.ping("visitor")
		queue_redraw();return
	music.ping("select")
	match key:
		"tab":
			tab=j;sel=0;sheet=0;wipe_pick()
		"row":
			sel=j;wipe_pick()
		"route":
			if not val in ROUTE_KEYS:return
			sel=ROUTE_KEYS.find(val);wipe_pick()
		"next","prev":
			var pages=maxi(1,ceili(options().size()/float(ROWS)))
			sheet=posmod(sheet+(1 if key=="next" else -1),pages)
			sel=ROWS*sheet;wipe_pick()
		"less","more":
			count=clampi(count+(-1 if key=="less" else 1),1,99)
			changed_qty=true;reply_for=0
		"ccw","cw":
			twirl=false;angle=posmod(facing()+(-1 if key=="ccw" else 1),8)*12.
		"spin","twirl":
			twirl=not twirl
			if twirl:motion=0
		"sky":
			sky=j;refresh_light();show_overlay("")
		"face":twirl=false;angle=(j%8)*12.
		"act":
			motion=clampi(j,0,3 if who==0 else 2);gait=0.
			if j>0:
				twirl=false;angle=facing()*12.
		"save":
			if write_save():message("この試作の記録を保存しました")
		"mute":
			muted=not muted
			if not write_save():muted=not muted
			music.hush(muted)
		"confirm_reset":
			if overlay=="reset":new_record()
		_:return
	var prev_key=id
	reflow()
	if kb:kb_id=prev_key
func wipe_speech():
	reply_for=0;service_anim=0
func cursor_at(p:Vector2):
	mouse_point=p
	if kb:return
	var current=which(p)
	if current!=focus_id:
		focus_id=current;tip_for=0.;queue_redraw()
	var hand=current!="" and not calm
	if current=="field":hand=street.place_at(street_point(p))!="" or street.near_person(street_point(p))>=0
	if hand_cursor!=hand:
		hand_cursor=hand
		Input.set_default_cursor_shape(Input.CURSOR_POINTING_HAND if hand else Input.CURSOR_ARROW)
func down(p:Vector2,index:int):
	if pointer_id!=POINTER_NONE or not ui_live:return
	pointer_id=index
	origin_press=p
	moved=false;kb=false
	focus_id=""
	if index==POINTER_MOUSE:cursor_at(p)
	else:mouse_point=Vector2(-800,-800)
	down_id=which(p)
	down_epoch=epoch
	dragging=down_id=="spin"
	if dragging:spin_origin=angle
	if tall and calm:look_start(p)
	queue_redraw()
func drag(p:Vector2,index:int):
	if pointer_id!=index:return
	var delta=p-origin_press
	if delta.length()>(6. if dragging else MAX_DRAG):moved=true
	if down_id=="railbar":scrub_screen(p.x)
	elif down_id=="boundary":
		street.slide(street_point(p).x/1280.)
		queue_redraw()
	elif tall and calm and down_id in ["aim","loupe"]:
		look_drag(p,delta)
		queue_redraw()
	elif dragging and moved:
		angle=fposmod(spin_origin-delta.x*(96./451.),96.)
		twirl=false
		queue_redraw()
	elif moved and down_id!="":
		down_id="";queue_redraw()
func up(p:Vector2,index:int,cancel:=false):
	if pointer_id!=index:return
	drag(p,index)
	var chosen=down_id
	var stable=false
	if dragging and moved and motion!=0:angle=facing()*12.
	if not cancel and not moved and epoch==down_epoch:
		stable=which(p)==chosen or (chosen.begins_with("folk:") and overlay=="" and here=="water")
	cancel_pointer()
	if index!=POINTER_MOUSE:focus_id=""
	if stable:
		if chosen=="mapmark":mark_destination(p)
		elif chosen=="field":step_on(p)
		else:action(chosen)
	queue_redraw()
func next_key(advance:int):
	var ids=[]
	for el in keys:
		if el.tab and not el.id in ids:ids.append(el.id)
	if ids.size()==0:return
	kb=true;focus_id=""
	var j=ids.find(kb_id)
	if j<0:kb_id=ids.front() if advance>0 else ids.back()
	else:kb_id=ids[posmod(j+advance,ids.size())]
	queue_redraw()
const WALK_KEYS=[KEY_LEFT,KEY_UP,KEY_RIGHT,KEY_DOWN,KEY_A,KEY_D,KEY_W,KEY_S,KEY_SHIFT]
func keyboard(e:InputEventKey):
	if e.echo:return
	var key=e.keycode if e.keycode!=0 else e.physical_keycode
	if not e.pressed:
		physical_keys.erase(key)
		return
	if not ui_live:return
	if here=="water" and overlay=="":
		if key in WALK_KEYS:
			street.grove.resume(street)
			physical_keys[key]=true
			if key!=KEY_SHIFT:pump_request=false
			kb=true;focus_id=""
			return
		match key:
			KEY_Y:action("grove:flip");return
			KEY_U:action("grove:next");return
			KEY_I:action("grove:freeze");return
			KEY_1,KEY_2,KEY_3:action("zoom:"+str(int(key-KEY_1)));return
			KEY_E:action("use");return
			KEY_ENTER,KEY_KP_ENTER:
				if street.action_at!="" and (not kb or kb_id==""):action("skipwalk");return
			KEY_C:action("swap");return
			KEY_H:action("scenery");return
			KEY_L:
				sky=(sky+1)%4;refresh_light()
				if not calm:message(LIGHT_NAMES[sky]+"の明かり" if sky>0 else LIGHT_NAMES[sky])
				return
			KEY_X:action("peephole:keyboard");return
			KEY_V:action("castshade");return
			KEY_F2:
				precision=not precision;return
			KEY_F3,KEY_F4:
				street.optics(1 if key==KEY_F3 else 2);queue_redraw();return
			KEY_BRACKETLEFT,KEY_BRACKETRIGHT:
				if street.study==2:
					street.slide(street.divider+(.08 if key==KEY_BRACKETRIGHT else -.08))
					queue_redraw()
					return
			KEY_ESCAPE:
				if street.study!=0 and not calm:street.optics(0);queue_redraw();return
				if street.hero.left()>0:street.cancel();pump_request=false;return
	if key==KEY_ESCAPE:
		if calm or overlay!="" or here!="water":back()
		else:action("menu")
		return
	if calm:action("scenery");return
	if key in [KEY_TAB,KEY_DOWN,KEY_UP]:
		next_key(-1 if e.shift_pressed or key==KEY_UP else 1)
		return
	if key in [KEY_ENTER,KEY_KP_ENTER,KEY_SPACE] and kb and kb_id!="":
		if keys.any(func(el):return el.id==kb_id):action(kb_id)
		return
	if overlay=="survey":
		if key in [KEY_LEFT,KEY_RIGHT]:
			var options0=stops_on_page()
			var old=options0.find(route_id)
			if old<0:old=-1 if key==KEY_RIGHT else 0
			action("route:"+options0[posmod(old+(1 if key==KEY_RIGHT else -1),options0.size())])
		if key==KEY_Q:action("services" if scenic() else "sights")
		if key==KEY_G:back()
		if key==KEY_M:goto("chart")
		if key in [KEY_ENTER,KEY_KP_ENTER]:action("routewalk")
		if key==KEY_E:action("routefast")
		return
	if overlay=="trial":
		if key in [KEY_1,KEY_2,KEY_3,KEY_4]:action("toggle:"+DEMO_ITEMS[int(key-KEY_1)])
		if key==KEY_T:back()
		return
	if overlay=="transfer":
		if key in [KEY_SPACE,KEY_ENTER,KEY_KP_ENTER]:action("traverse")
		if key in [KEY_LEFT,KEY_RIGHT]:scrub_to(inspection+(-.01 if key==KEY_LEFT else .01))
		if key==KEY_HOME:scrub_to(.0)
		if key==KEY_END:scrub_to(1.)
		if key==KEY_X:action("cutaway")
		if key==KEY_P:back()
		return
	if overlay=="fit":
		if key==KEY_SPACE:action("transfer")
		if key in [KEY_1,KEY_2,KEY_3]:action("plan:"+str(int(key-KEY_1)))
		if key in [KEY_LEFT,KEY_RIGHT]:action("plan:"+str(layout_view+(-1 if key==KEY_LEFT else 1)))
		if key==KEY_P:back()
		return
	if overlay=="folk":
		if key==KEY_LEFT:action("ccw")
		if key==KEY_RIGHT:action("cw")
		if key==KEY_SPACE:action("twirl")
		if key==KEY_R:back()
		return
	if overlay!="":
		if overlay=="cargo" and key==KEY_B:back()
		return
	match key:
		KEY_T:
			if here=="garage":action("trial")
		KEY_P:
			if here=="garage":action("fit")
		KEY_G:action("survey")
		KEY_M:goto("water" if here=="chart" else "chart")
		KEY_H:action("scenery")
		KEY_R:open_book(0)
		KEY_B:action("cargo")
		KEY_LEFT:next_key(-1)
		KEY_RIGHT:next_key(1)
func _input(e):
	if not load_ok or not is_inside_tree():return
	if e is InputEventScreenTouch:
		if e.pressed:down(e.position,e.index)
		else:up(e.position,e.index,e.canceled)
	elif e is InputEventScreenDrag:drag(e.position,e.index)
	elif e is InputEventMouseButton:
		if e.button_index==MOUSE_BUTTON_LEFT:
			if e.pressed:down(e.position,POINTER_MOUSE)
			else:up(e.position,POINTER_MOUSE,e.canceled)
		elif e.pressed and e.button_index==MOUSE_BUTTON_RIGHT and pointer_id==POINTER_NONE:
			if here=="water" and overlay=="" and street.hero.left()>0:
				street.cancel()
				pump_request=false
			else:back()
		elif e.pressed and here=="water" and overlay=="" and e.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			street.zoom_to(street.preset+(1 if e.button_index==MOUSE_BUTTON_WHEEL_UP else -1))
	elif e is InputEventMouseMotion:
		kb=false
		drag(e.position,POINTER_MOUSE)
		cursor_at(e.position)
	elif e is InputEventKey:keyboard(e)
func _process(dt):
	if not load_ok:return
	if get_window().size!=last_pixels:resize_window()
	clock+=dt
	paint_timer+=dt
	if focus_id!="":
		if tip_for<.75 and tip_for+dt>=.75:queue_redraw()
		tip_for+=dt
	var redraw=false
	if overlay=="transfer" and running:
		travel_by(dt);redraw=true
	if overlay=="folk":
		album_advance(dt);redraw=true
	if overlay=="" and here=="water":
		redraw=true
		var go=Vector2.ZERO
		if physical_keys.has(KEY_UP) or physical_keys.has(KEY_W):go.y-=1.
		if physical_keys.has(KEY_DOWN) or physical_keys.has(KEY_S):go.y+=1.
		if physical_keys.has(KEY_LEFT) or physical_keys.has(KEY_A):go.x-=1.
		if physical_keys.has(KEY_RIGHT) or physical_keys.has(KEY_D):go.x+=1.
		street.selected=not calm
		if not street.grove.stopped:street.advance(dt,go,physical_keys.has(KEY_SHIFT))
		else:
			# Freeze only simulation time. X, V, L, H and a change of pilot must
			# immediately update the displayed foreground, figures and shadows.
			if absf(street.ratio-street.target)>.0001:street.update_view(dt)
			street.paint(0.)
		var mill=street.hero.pos.distance_to(Vector2(-6.,-7.))
		var span=street.hero.pos.distance_to(Vector2(0.,19.6))
		music.dock_target=1.-smoothstep(1.,15.,minf(mill,span))
	plate.people.schedule(minf(dt,.10),street.actors,who if overlay=="folk" else -1,motion)
	if note_time>0:
		note_time-=dt
		if note_time<=0:queue_redraw()
	if reply_for>0:
		reply_for-=dt
		if reply_for<=0:queue_redraw()
	if service_anim>0:
		service_anim-=dt
		redraw=true
		if service_anim<=0:queue_redraw()
	if transition<1.:
		transition=minf(1.,transition+dt*8.)
		queue_redraw()
	if redraw and paint_timer>=.029:
		paint_timer=0
		queue_redraw()
func _draw():
	# When attaching to a running scene a loading facility can allow a draw
	# during threaded_get. Its floor and resident dictionaries are not bound yet.
	if not load_ok:return
	frame()
	page_id=here+"/"+str(tab)+"/"+str(sel)+"/"+overlay
	draw_count+=1
	if overlay in ["folk","fit","survey","trial","transfer"]:
		if overlay=="transfer":inspection_page()
		elif overlay=="trial":try_out()
		elif overlay=="survey":show_paths()
		elif overlay=="folk":album()
		else:fit_plates()
		slot()
		toast()
		hint()
		ui_live=true
		if not kb:cursor_at(mouse_point)
		return
	if tall:
		vertical_frame()
	elif buffered_preview:
		draw_texture_rect(world.get_texture(),area(0,0,1280,720),false)
	if tall:pass
	elif calm:outside="scenery"
	elif here in ["water","chart"]:city()
	elif here=="atlas":atlas()
	elif here=="cabin":cabin()
	else:counter()
	if here=="garage" and not calm:
		button("trial","改造見本",area(186,146,180,55) if tall else area(180,93,164,48),"sea","cabin",20,"無料で試す  [T]")
		button("fit","入庫図",area(15,146,161,55) if tall else area(20,93,152,48),"dark","eye",20,"屋根を外して車体の収まりを見る  [P]")
	if overlay!="" and tall:phone_pop()
	elif overlay!="":
		clear_hits()
		match overlay:
			"homecoming":homecoming()
			"cargo":cargo()
			"menu":instructions()
			"reset":reset_notice()
			"light":period()
	toast()
	hint()
	if transition<1.:shade_all(.23*(1.-transition))
	ui_live=true
	if not kb:cursor_at(mouse_point)
func _notification(code):
	if code==NOTIFICATION_WM_GO_BACK_REQUEST:back()
func _exit_tree():
	inserts.release()
	plate.people.finish_loading()
	Input.use_accumulated_input=old_accumulation
	for channel in music.taps:channel.stop()
	music.m.stop();music.river.stop()
	Input.set_default_cursor_shape(Input.CURSOR_ARROW)

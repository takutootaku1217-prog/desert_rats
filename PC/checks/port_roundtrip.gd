extends SceneTree
## Exercise the PC entry scene with real input and an empty, disposable user
## directory. No inventory, clock, room or campaign state is injected.
var checks:=0
var failed:=0
var deck

func check(ok:bool,note:String):
	checks+=1
	if not ok:failed+=1
	print("PASS " if ok else "FAIL ",note)

func frames(n:=4):
	for i in n:await process_frame

func click(x:int,y:int):
	var p:=Vector2(x,y)
	Input.warp_mouse(p)
	var m:=InputEventMouseMotion.new()
	m.position=p
	Input.parse_input_event(m)
	await frames(2)
	for down in [true,false]:
		var e:=InputEventMouseButton.new()
		e.button_index=MOUSE_BUTTON_LEFT
		e.position=p
		e.pressed=down
		Input.parse_input_event(e)
		await frames(2)
	await frames()

func key(code:Key):
	for down in [true,false]:
		var e:=InputEventKey.new()
		e.keycode=code
		e.pressed=down
		Input.parse_input_event(e)
		await frames(2)
	await frames()

func owns(index:int)->bool:
	if deck.current!=index or deck.switching or deck.menu.visible:return false
	for id in deck.rooms:
		var r:Dictionary=deck.rooms[id]
		if id==index:
			if r.view.gui_disable_input or not r.host.visible or not r.host.can_process():return false
		elif r.host.can_process() or r.host.visible or not r.view.gui_disable_input:return false
	return true

func _initialize():run.call_deferred()

func run():
	var accumulated:=Input.use_accumulated_input
	var path:String=ProjectSettings.get_setting("application/run/main_scene")
	if change_scene_to_file(path)!=OK:
		quit(1)
		return
	await scene_changed
	await frames()
	deck=current_scene
	check(deck.menu.visible and deck.current==-1,"starts on the PC board")
	await click(186,273)
	check(owns(0) and paused,"main harbour freezes simulation")
	if not deck.rooms.has(0):
		quit(1)
		return
	var g=deck.rooms[0].actor.get_node("Main")
	var clock:float=g.director.elapsed
	var fuel:float=g.base.fuel
	var names:Array=g.workers.map(func(w):return w.char_name)
	var street=g.town_ui._facilities
	check(g.town_ui.is_open() and street.get_node("VisitMinamo").is_visible_in_tree(),"walkable town accessible from the voyage")
	await click(109,102)
	await click(513,104)
	check(owns(0) and not deck.rooms.has(1),"album intercepts travel")
	await key(KEY_ESCAPE)
	await click(1165,42)
	await click(513,104)
	check(owns(0) and g.save_ui.is_open() and not deck.rooms.has(1),"save dialog intercepts travel")
	await key(KEY_ESCAPE)
	await click(512,103)
	check(owns(1) and not paused and not Input.use_accumulated_input,"visit Minamo while harbour is suspended")
	if not deck.rooms.has(1):
		quit(1)
		return
	var town=deck.rooms[1].actor
	var money:int=town.s.credits
	check(town.here=="water" and town.which(Vector2(99,98))=="voyage","visible return button")
	await key(KEY_M)
	check(town.here=="chart" and town.which(Vector2(99,98))!="voyage","map owns its own controls")
	await click(559,142)
	check(town.here=="mill","enter watermill from city map")
	await key(KEY_ESCAPE)
	await click(96,99)
	check(owns(0) and paused and Input.use_accumulated_input==accumulated,"return restores pause and input")
	check(g==deck.rooms[0].actor.get_node("Main") and g.town_ui.is_open(),"same voyage, no new game")
	await click(510,104)
	check(owns(1) and town==deck.rooms[1].actor and town.s.credits==money,"second trip keeps city state")
	await key(KEY_F1)
	check(deck.current==-1 and deck.menu.visible,"F1 suspends the town")
	await key(KEY_F1)
	check(owns(1) and town.voyage_requested.get_connections().size()==1,"F1 resumes with one return connection")
	await click(101,98)
	check(owns(0) and paused and g.director.elapsed==clock and g.base.fuel==fuel,"no time or fuel spent by town visits")
	check(names==g.workers.map(func(w):return w.char_name) and names.size()==3 and g.town.credits==0,"original roster and separate wallets")
	await key(KEY_F1)
	await key(KEY_6)
	check(owns(5) and deck.rooms[5].actor.paused,"isolated comparison still available")
	await key(KEY_F1)
	await key(KEY_1)
	check(owns(0) and paused and g==deck.rooms[0].actor.get_node("Main"),"return from practice without replacing campaign")
	await key(KEY_F)
	check(g.craft_ui.is_open(),"production desk still responds after both switches")
	print("PORT_END checks=",checks," failed=",failed)
	quit(1 if failed else 0)

extends SceneTree
## Deterministic visual regression and input replay, on the exact same scene as F6.
const TRACK = preload("res://scenes/giant_grassland/ride.tscn")
const Model = preload("journey.gd")
var player
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func verify(test:bool,desc:String) -> void:
	if not test:
		printerr("FAIL: ",desc)
		failures += 1

func key(k:Key) -> void:
	for down in [true,false]:
		var ev := InputEventKey.new()
		ev.keycode = k
		ev.pressed = down
		Input.parse_input_event(ev)
	Input.flush_buffered_events()

func click(p:Vector2) -> void:
	for down in [true,false]:
		var ev := InputEventMouseButton.new()
		ev.position=p
		ev.button_index=MOUSE_BUTTON_LEFT
		ev.pressed=down
		Input.parse_input_event(ev)
	Input.flush_buffered_events()

func snap(label:String) -> Image:
	await process_frame
	await RenderingServer.frame_post_draw
	var frame := root.get_texture().get_image()
	var folder := OS.get_environment("SHOTS")
	if folder.length(): frame.save_png(folder.path_join(label+".png"))
	print("%s %.3f px | %.4f fuel | phase %s" % [label,player.trip.position,player.trip.fuel,player.trip.phase])
	return frame

func _run() -> void:
	player=TRACK.instantiate()
	root.add_child(player)
	var P = Model.Phase
	if "--movie" in OS.get_cmdline_user_args():
		await create_timer(1.0).timeout
		key(KEY_SPACE)
		while player.trip.phase!=P.CHOOSE: await process_frame
		print("Choice ",player.trip.position)
		await create_timer(1.4).timeout
		key(KEY_SPACE)
		while player.trip.phase!=P.PARKED: await process_frame
		print("Parked ",player.trip.position," fuel ",player.trip.fuel," seconds ",player.clock)
		await create_timer(2.6).timeout
		verify(player.trip.position == Model.POST and player.trip.velocity==0,"parked")
		print("END ",player.clock, " failures ",failures)
		quit(failures)
		return
	player.set_process(false)
	await snap("ready")
	click(Vector2(640,650))
	verify(player.trip.phase==P.ROAD,"start by mouse")
	player._process(2760.0/120)
	await snap("decision")
	verify(player.trip.phase==P.CHOOSE,"signed approach")
	click(Vector2(530,651))
	player._process(2)
	await snap("braking")
	verify(player.trip.phase==P.STOPPING,"stop by mouse")
	player._process(3)
	var a:=await snap("parked")
	player._process(4.2)
	var b:=await snap("parked_wind")
	var area:=Rect2i(0,416,1280,304)
	verify(a.get_region(area).get_data()==b.get_region(area).get_data(),"parked road, hull, wheels, and foreground freeze")
	verify(a.get_data()!=b.get_data(),"wind remains live")
	verify(player.trip.phase==P.PARKED and player.trip.position == Model.POST,"stop persists")
	key(KEY_SPACE)
	player._process(1.0)
	verify(player.trip.position==Model.POST+Model.SPEED,"resume trip")
	key(KEY_R)
	key(KEY_SPACE)
	player._process(2780.0/120)
	key(KEY_P)
	player._process(3.0)
	await snap("pass")
	verify(player.trip.position>Model.POST and player.trip.phase==P.PASSING,"manual pass")
	player._process(10.0)
	await snap("exit")
	verify(player.trip.position==Model.END and player.trip.phase==P.ENDPOINT,"exit")
	for fps in [24,30,60,144]:
		for mode in [0,1,2,3]:
			var v:=Model.new()
			v.action(true)
			var dt:float=1.0/fps
			for i in range(37*fps):
				if v.phase==P.CHOOSE:
					if mode==1: v.action(false)
					if mode==2 or (mode==3 and Model.POST-v.position<=Model.SPEED*dt*1.1): v.action(true)
				v.advance(dt)
			var limit:=Model.POST if mode>=2 else Model.END
			verify(v.position==limit and v.velocity==0,"distance %s/%s"%[fps,mode])
			verify(is_equal_approx(v.fuel,100.0-limit/540.0),"fuel independent")
	print("16 route simulations, renderer and input checks | failures = ",failures)
	quit(failures)

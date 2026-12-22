extends SceneTree
const RouteScene = preload("res://scenes/giant_grassland/ride.tscn")
func _initialize(): call_deferred("shots")
func shots():
	var screen=RouteScene.instantiate()
	root.add_child(screen)
	screen.set_process(false)
	screen.clean=true
	screen.trip.action(true)
	var x=0
	for d in [0,800,1400,1640,1830,1970,2200,2430,2770,2900,3080]:
		screen._process((d-x)/120.0)
		x=d
		await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(OS.get_environment("SHOTS").path_join(str(d)+".png"))
	quit()

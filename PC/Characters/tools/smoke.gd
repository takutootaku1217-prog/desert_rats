extends SceneTree
## Read only. Run as an external script with Kemuri2/Lab as project.
## See the frame cue in ../Art/Kemuri2/Checks/Cues/Match.tsv.gz (frame 127).
const Atlas=preload("res://Code/Library.gd")
const Sheet=preload("res://Code/Flow/Pigment.gd")
const Rig=preload("res://Code/Flow/Rig.gd")
const Clock=preload("res://Code/Player.gd")

func _initialize() -> void:
	call_deferred("take")

func take() -> void:
	var args = OS.get_cmdline_user_args()
	if args.size()!=1:
		push_error("Pass a new directory after --")
		quit(2)
		return
	var dst = args[0]
	if DirAccess.dir_exists_absolute(dst) or DirAccess.make_dir_recursive_absolute(dst)!=OK:
		push_error("Use a new output directory.")
		quit(2)
		return
	var book=Atlas.new()
	var deck=Sheet.new(book)
	var clock=Clock.new(book)
	book.progressive=false
	deck.progressive=false
	clock.auto_return=false
	var flags={"shadow":false, "eyes":true, "particles":true, "medium":0, "grid":false, "crowd":1, "match":true, "lean":false, "pair":0, "layers":127, "techniques":31}
	var viewport=SubViewport.new()
	viewport.size=Vector2i(720,720)
	viewport.transparent_bg=true
	viewport.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	get_root().add_child(viewport)
	var item=Rig.new(book,deck,3,0)
	viewport.add_child(item)
	item.position=Vector2(360,465)
	var errors=0
	for d in 8:
		clock.global_time=.22+127./30.
		clock.puff_time=clock.global_time
		clock.seek("idle",fposmod(clock.global_time,book.clips.idle.period)/book.clips.idle.period,d)
		item.place(clock,2,d,610.,flags)
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		var pixels=viewport.get_texture().get_image()
		var mask=pixels.get_used_rect()
		if mask.size.x<100 or not Rect2i(1,1,718,718).encloses(mask):errors+=1
		# The transparent viewport contains pre-multiplied colour.
		# Convert it to straight alpha for embedding in the printed guide.
		pixels.convert(Image.FORMAT_RGBA8)
		var rgba=pixels.get_data()
		for row in range(mask.position.y,mask.end.y):
			for x in range(mask.position.x,mask.end.x):
				var i=(row*720+x)*4
				var a=rgba[i+3]
				if a>0 and a<255:
					for k in 3:rgba[i+k]=mini(255,roundi(float(rgba[i+k])*255./a))
		pixels.set_data(720,720,false,Image.FORMAT_RGBA8,rgba)
		if pixels.save_png(dst.path_join(str(d)+".png"))!=OK:errors+=1
		print(d," ",mask," eyes ",item.visible_lights)
	errors+=book.failed+deck.failed
	viewport.free()
	book.close()
	print("atlas errors ",errors)
	quit(errors)

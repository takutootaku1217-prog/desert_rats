extends Node
var host
var flags:PackedStringArray
func start(args:PackedStringArray)->bool:
	flags=args
	if "--extent" in flags:
		call_deferred("extent")
		return true
	if "--stock" in flags:
		call_deferred("stock")
		return true
	if "--audit" in flags:
		call_deferred("inspect_scene")
		return true
	if "--bench" in flags:
		call_deferred("performance")
		return true
	if "--loom" in flags:
		call_deferred("loom")
		return true
	if "--crowd" in flags:
		call_deferred("focus")
		return true
	if "--trace" in flags:
		call_deferred("tracking")
		return true
	if "--motion" in flags:
		call_deferred("analysis_set")
		return true
	if "--film2" in flags:
		call_deferred("movie")
		return true
	if "--ground" in flags:
		call_deferred("field")
		return true
	if "--catalogue" not in flags:return false
	call_deferred("frames")
	return true

func opt(key:String,fallback:String)->String:
	var j:=flags.find(key)
	return flags[j+1] if j>=0 and j+1<flags.size() else fallback

func tracking():
	var meter=preload("res://Code/Flow/Trace.gd").new(host)
	await meter.run(opt("--dest","user://Witness"),opt("--trace","banks"),int(opt("--heading","5")))

func analysis_set():
	var survey=preload("res://Code/Flow/Meter.gd").new(host)
	var directory=opt("--dest","user://Inspection")
	DirAccess.make_dir_recursive_absolute(directory)
	await survey.study(directory,directory.path_join("test.rgba"),opt("--motion","idle"))

func movie():
	Engine.max_fps=0
	var folder=opt("--dest","user://Proof")
	DirAccess.make_dir_recursive_absolute(folder)
	var index=preload("res://Code/Flow/Index.gd").new(host)
	index.stride=maxi(1,int(opt("--stride","1")))
	await index.begin(opt("--film2","Match"),int(opt("--hz","30")),folder,opt("--buffer",""),int(opt("--first","0")),int(opt("--last","-1")))

func frames():
	var dest=flags[flags.find("--catalogue")+1]
	DirAccess.make_dir_recursive_absolute(dest)
	var t=host.clock
	t.global_time=.34
	t.puff_time=.34
	for i in 8:
		host.show_page(i)
		host.show_others=true
		host.field_follows=("--land" in flags)
		host.variant=1 if "--jade" in flags else 0
		host.actual=host.LOCATIONS[host.variant]
		host.count=1
		host.show_arrows=i==3
		t.seek("idle",.34/t.duration(),5)
		host.resample(true)
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var image=get_viewport().get_texture().get_image()
		var code=image.save_png(dest+"/%d.png"%i)
		print("31 UI ",i," | ",image.get_size()," code ",code)
	if "--screens" in flags:
		for cue in ["tune","tab/1","tab/2","tab/3","tab/4","help","back","page/4","medium/1","medium/2","medium/3","page/3","bank/3","page/6","count/3","eco"]:
			host.command(cue)
			await RenderingServer.frame_post_draw
			var key=cue.replace("/","-")
			if get_viewport().get_texture().get_image().save_png(dest+"/"+key+".png")!=OK:
				push_error("Screenshot failed / "+key)
	get_tree().quit(0)

func field():
	var out=opt("--ground","user://Meadow")
	DirAccess.make_dir_recursive_absolute(out)
	var c=host.clock
	c.global_time=.34
	c.puff_time=.34
	c.seek("idle",.34/c.duration(),5)
	host.show_page(host.FIELD)
	host.show_others=true
	var invalid:=0
	for j in 2:
		host.variant=j
		host.actual=host.LOCATIONS[j]
		for k in [1,0,2,3,-1]:
			host.field_follows=k>=0
			host.zoom=k if k>=0 else 1
			host.resample(true)
			await RenderingServer.frame_post_draw
			var image=get_viewport().get_texture().get_image()
			if image.save_png(out+"/%d-%d.png"%[j,k])!=OK:invalid+=1
			if k==1:
				var m=host.canvas.meadow.land
				for i in 5:
					var p:Vector2=host.actual+(host.LOOKOUTS[j][i] if i<4 else Vector2.ZERO)
					var surface=int(m.floor_map[m._id(m._cell(p))])
					print("31 TERRAIN ",j," / ",i," at ",p," cell=",surface," zone=",m.zone(p))
					if surface!=m.MEADOW:invalid+=1
				# No actual game actors, saves or inventory in this renderer.
		host.field_follows=true
		host.paired=true
		for k in [0,1,2,3]:
			host.zoom=k
			host.resample(true)
			await RenderingServer.frame_post_draw
			var image=get_viewport().get_texture().get_image()
			if image.save_png(out+"/tw%d-%d.png"%[j,k])!=OK:invalid+=1
			# Compare terrain with the actual foreground hidden, including
			# the pale edge particles outside the nominal 160 px sprite.
			for id in host.used:host.bodies[id].hide()
			host.ui.hide()
			await RenderingServer.frame_post_draw
			image=get_viewport().get_texture().get_image()
			var misses:=0
			var sampled:=0
			for x in range(640):
				for y in range(720):
					if image.get_pixel(x,y)!=image.get_pixel(x+640,y):misses+=1
					sampled+=1
			print("31 TWIN ",j," / ",k," background mismatches ",misses," of ",sampled)
			if misses!=0:invalid+=1
			for id in host.used:host.bodies[id].show()
			host.ui.show()
		host.paired=false
	print("31 CHECK FIELD ",invalid)
	get_tree().quit(0 if invalid==0 else 9)

func extent():
	var task=preload("res://Code/Flow/Envelope.gd").new(host)
	await task.catalog(opt("--dest","user://Extent"),opt("--methods","3,2,1,0"))

func stock():
	var task=preload("res://Code/Flow/Parity.gd").new(host)
	await task.capture(opt("--dest","user://Original"))

func inspect_scene():
	var observer=preload("res://Code/Flow/Audit.gd").new(host)
	await observer.start(opt("--dest","user://Audit"))

func performance():
	var session=preload("res://Code/Flow/Bench.gd").new(self)
	await session.run()

func loom():
	var l=preload("res://Code/Flow/Loom.gd").new()
	var ok=l.build(host.book,host.deck,opt("--loom","user://Loom"))
	get_tree().quit(0 if ok else 11)

func focus():
	var out=opt("--crowd","user://Flock")
	DirAccess.make_dir_recursive_absolute(out)
	var h=host
	h.show_page(h.DENSITY)
	h.count=3
	h.mode=3
	h.hide_ui=true
	var t=host.clock
	var limit=int(opt("--samples","20"))
	Engine.max_fps=0
	for m in ([1,0,2] if "--all" in flags else [1]):
		h.compact=m!=0
		h.instanced=m==1
		for z in [1,0]:
			h.zoom=z
			for act in ["idle","move"]:
				t.seek(act,.2,5)
				t.global_time=.34
				t.puff_time=.34
				var start:=0
				for frame in limit+5:
					if frame==5:start=Time.get_ticks_usec()
					h.resample(frame==0)
					await RenderingServer.frame_post_draw
					if frame==0:
						get_viewport().get_texture().get_image().save_png(out+"/%s-%d-%d.png"%[act,z,m])
					t.tick(1./30.)
				var calls:=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
				print("31 BATCH ",act," / ",m," / ",z," ",h.packed," draws ",calls,"  ",float(Time.get_ticks_usec()-start)*.001/limit," ms")
	get_tree().quit()

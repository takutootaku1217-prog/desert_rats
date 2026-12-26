extends RefCounted
## Each 320 x 360 cell is centred on the same 160 px pose in the drawing,
## prior to laying out the comparison. Only the measurement capture uses
## these transparent, isolated crops. The film uses the ordinary scene.
const movies=preload("res://Code/Flow/Index.gd")
const Atlas=preload("res://Code/Library.gd")
var h
var index:FileAccess
var v
var folder:String
var count:=0

func _init(host):
	h=host
	v=h.get_viewport()

func sample(tick:int,method:int):
	if h.used.is_empty():
		for d in 8:h.showcase(d,method,d,160.,Vector2(160+320*(d%4),218+360*(d>>2)))
	else:
		for d in 8:
			h.bodies[h.used[d]].place(h.clock,2,d,160.,h.settings)
	await RenderingServer.frame_post_draw
	var name="pos%04d.png"%count
	var image=v.get_texture().get_image()
	if image.save_png(folder.path_join(name))!=OK:
		push_error("No aperture result "+name)
		v.get_tree().quit(1)
		return
	index.store_line("%s\t%d\t%s\t%d\t%.6f\t%.6f"%[name,method,h.clock.name,tick,h.clock.time,h.clock.global_time])
	count+=1

func catalog(path:String,methods:String):
	if DisplayServer.get_name()=="headless" or FileAccess.file_exists(path.path_join("Screen.tsv")):
		v.get_tree().quit(15)
		return
	Engine.max_fps=0
	folder=path
	DirAccess.make_dir_recursive_absolute(path)
	h.canvas.hide()
	h.ui.hide()
	v.transparent_bg=true
	h.settings.grid=true
	index=FileAccess.open(folder.path_join("Screen.tsv"),FileAccess.WRITE)
	if not index:
		v.get_tree().quit(10)
		return
	index.store_line("file\tmethod\tpose\tindex\tpose_time\trun_time")
	var c=h.clock
	for id in methods.split(","):
		h.release_pool()
		c.auto_return=false
		c.global_time=.22
		c.puff_time=.22
		c.rate=1.
		c.seek("idle",.22/h.book.clips.idle.period,5)
		var k:=0
		for i in 7:
			if i>0:c.begin(Atlas.CLIPS[i],true)
			for j in roundi(30.*movies.secs[i]):
				if not j%(1 if i>=5 else (4 if i<2 else 2)):
					await sample(k,int(id))
				k+=1
				c.tick(1./30.)
			print("31 APERTURE ",id," / ",i," ",count)
	index.close()
	print("31 APERTURE DONE ",count)
	v.get_tree().quit(0 if not h.deck.failed and not h.book.failed else 5)

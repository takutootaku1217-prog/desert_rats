extends RefCounted
## Offscreen-free survey of the actual current viewport at native size.
## Columns N, NE, E, SE ... NW. In the actions test each version gets
## a full 320x360 slot, in two renders at the same clock time. Ground and floating wisps
## are deliberately excluded from the contour statistic. The alpha plane,
## rather than a bounding rectangle, is the measured quantity.
const Model=preload("res://Code/Flow/Rig.gd")
const Atlas=preload("res://Code/Library.gd")
var h
var v
var out
var cue
var counts:=0
var errors:PackedStringArray=[]
var count:=0
var wide:=false
var methods:=[0,3]
var with_wisps:=false

func _init(room):
	h=room
	v=h.get_viewport()

func check(value:bool,msg:String):
	counts+=1
	if not value:
		errors.append(msg)
		if errors.size()<12:push_error(msg)

func paint(label:String,index:int,small:=false):
	var c=h.clock
	h.settings.layers=127
	h.settings.pair=0
	h.settings.techniques=31
	h.settings.crowd=1
	var order=[]
	if h.used.is_empty():
		for j in 16:h.showcase(j,methods[j>>3],j%8,160.,Vector2(620.,380.))
	for obj in h.used:order.append(h.bodies[obj])
	if h.stage==h.ROSE:
		# Spreading strokes need clear sky and clearance below the floor pin.
		for j in 16:
			var d=j%8
			var edge=80. if small else 160.
			var point=Vector2(160+320*(d%4),(213+360*(d>>2)) if wide else (120+180*(d>>2)+360*(j>>3)))
			var actor=order[j]
			actor.position=point
			actor.place(c,2,d,edge,h.settings)
			if j>7:
				var old=order[d]
				check(actor.visible==old.visible,label+" / visibility "+str(d))
				if not actor.visible:continue
				check(actor.visible_lights==old.visible_lights,label+" / lenses")
				check(actor.gaze.first==old.gaze.first and actor.gaze.second==old.gaze.second and is_equal_approx(actor.gaze.k,old.gaze.k),label+" / sockets")
				check(actor.surface.texture==old.surface.texture and actor.mat.get_shader_parameter("cell0")==old.mat.get_shader_parameter("cell0"),label+" / frame")
	for pass_id in (2 if wide else 1):
		if wide:
			for j in 16:order[j].visible=order[j].enabled and (j>>3)==pass_id
		await RenderingServer.frame_post_draw
		var rgb=v.get_texture().get_image()
		check(rgb.get_width()==1280 and rgb.get_height()==720,label+" / canvas")
		if rgb.get_format()!=Image.FORMAT_RGBA8:rgb.convert(Image.FORMAT_RGBA8)
		out.store_buffer(rgb.get_data())
	cue.store_line("%d\t%s\t%d\t%s\t%.7f\t%.7f\t%d"%[count,label,index,c.name,c.fraction(),c.global_time,80 if small else 160])
	count+=1
	if count%90==0:print("31 SURVEY ",count," ",label," checks ",counts)

func ensure_pairs():
	h.stage=h.ROSE
	h.mode=0
	h.settings.shadow=false
	h.settings.particles=with_wisps
	h.settings.eyes=true
	h.settings.grid=true
	h.record_only=true

func study(path:String,raw:String,kind:String):
	Engine.max_fps=0
	v.transparent_bg=true
	h.canvas.visible=false
	h.hide_ui=true
	h.ui.visible=false
	h.book.progressive=false
	h.deck.progressive=false
	var c=h.clock
	c.auto_return=false
	c.seek("idle",0.,5)
	c.global_time=.13
	c.puff_time=.13
	with_wisps=kind in ["effects_ab","effects_old"]
	if with_wisps:
		# The particle-led case must keep particles enabled. Frame the
		# entire 8-view array twice; the clock does not advance in between.
		if kind=="effects_ab":methods=[1,2]
		wide=true
	ensure_pairs()
	out=FileAccess.open(raw,FileAccess.WRITE)
	make_dir_path(path)
	cue=FileAccess.open(path.path_join(kind+".tsv"),FileAccess.WRITE)
	cue.store_line("frame\tsequence\tindex\taction\tunit\tseconds\tsize")
	if not out or not cue:
		h.get_tree().quit(3)
		return
	if with_wisps or kind in ["idle","tiny","smoke"]:
		var n:=360 if kind!="smoke" else 3
		for i in n:
			await paint(kind,i,kind=="tiny")
			c.tick(1./30.)
	else:
		wide=true
		# Include exact endpoints, even if the display and authored frame
		# rate don't divide evenly. The other test uses uniform time steps.
		var i=0
		for tag in Atlas.CLIPS:
			var info=h.book.clips[tag]
			for j in info.n:
				var unit=float(j)/float(info.n if info.loop else maxi(1,info.n-1))
				c.seek(tag,unit,5)
				c.global_time=.13+i/12.
				c.puff_time=c.global_time
				await paint(tag,j)
				i+=1
	out.close()
	cue.close()
	var notes=FileAccess.open(path.path_join(kind+".json"),FileAccess.WRITE)
	var result={"frames":count,"methods":methods,"particles":with_wisps,"readbacks":count*(2 if wide else 1),"assertions":counts,"faults":errors.size(),"errors":errors.slice(0,20),"time":Time.get_datetime_string_from_system(true),"atlases":h.book.reads,"volume_pages":h.deck.reads,"renderer":RenderingServer.get_video_adapter_name(),"engine":Engine.get_version_info().string}
	notes.store_line(JSON.stringify(result));notes.close()
	print("31 MEASURE ",result)
	h.get_tree().quit(0 if errors.size()==0 else 4)

func make_dir_path(path:String):
	DirAccess.make_dir_recursive_absolute(path)

extends RefCounted
## Deterministic continuity checks from rendered pixels, with a second
## per-socket check independent of visibility/alpha. No live edits or saves.
const Rig=preload("res://Code/Flow/Rig.gd")
const Pig=preload("res://Code/Flow/Pigment.gd")
const Atlas=preload("res://Code/Library.gd")
var h
var view
var cue:FileAccess
var frame:FileAccess
var count:=0
var expected:=0
var tests:=0
var errors:PackedStringArray=[]
var slots=[]
var folder:String
var clock
var kind:String
var compass:=5

func _init(room):
	h=room
	view=h.get_viewport()
	clock=h.clock

func specimen(mode:int,position:Vector2):
	var item=Rig.new(h.book,h.deck,mode,0)
	h.add_child(item)
	item.position=position
	slots.append(item)

func check(flag:bool,tag:String):
	tests+=1
	if not flag:
		errors.append(str(count)+": "+tag)
		if errors.size()<7:push_error(errors[-1])

func ports():
	# Each row measures one site at a time. The 4th column serves as
	# an independent witness to body continuity:
	# A        B        A+B       complete
	# A        B        A+B       base
	# A        B        A+B       all three folds, no base
	for j in 12:specimen(3,Vector2(160+320*(j%4),161+240*(j>>2)))
	var s=h.settings
	s.grid=true
	s.eyes=false
	cue.store_line("frame\tt\tregion\tA\tB\tweightA\tweightB\twarp")
	clock.global_time=.02
	clock.puff_time=.02
	expected=720
	for f in expected:
		for lane in 3:
			for col in 4:
				s.layers=(2<<lane) if col<3 else [15,1,14][lane]
				s.pair=[1,2,0,0][col]
				var item=slots[lane*4+col]
				item.place(clock,2,compass,160.,s)
				check(item.enabled and item.wing_counts==(1 if item.peak_alpha>.001 else 0),"bank submission follows coverage")
			var a:Vector4=slots[4*lane+2].ages[2*lane]
			var b:Vector4=slots[4*lane+2].ages[2*lane+1]
			check(a.w+b.w>.35,"inter-bank trough")
			check(is_equal_approx(a.w,slots[4*lane].ages[2*lane].w),"A envelope")
			check(is_equal_approx(b.w,slots[4*lane+1].ages[2*lane+1].w),"B envelope")
			cue.store_line("%d\t%.8f\t%d\t%.8f\t%.8f\t%.7f\t%.7f\t%.6f"%[count,clock.global_time,lane,a.x,b.x,a.w,b.w,fposmod(a.x-b.x,1.)])
		await read(Rect2i())
		clock.tick(1./120.)

func course():
	var s=h.settings
	s.grid=false
	s.eyes=true
	var places=[Vector2(160,189),Vector2(480,189),Vector2(800,189),Vector2(1120,189)]
	for j in 4:specimen(0 if (j%2)==0 else 3,places[j])
	cue.store_line("frame\tt\tdestination\tbearing\tfrom\tto\tweight\tlenses\tleft_x\tleft_y\tphase")
	var target=[6,7,0,1,2,3,4,5,4,3,2,1,0,7,6,5,5,1,5,7,3,4,6,0,3,5]
	expected=0
	for k in target.size():
		var dest:int=target[k]
		var n=18 if k<16 else (24 if k==16 else (9 if k>=21 else 34))
		expected+=n
		if k==16:
			clock.begin("move",true,5)
		else:clock.turn(dest)
		for i in n:
			for j in 4:
				slots[j].place(clock,2,dest,160. if j<2 else 80.,s)
			for row in [0,2]:
				var old=slots[row]
				var item=slots[row+1]
				check(item.visible_lights==old.visible_lights,"gold count")
				check(item.gaze.first==old.gaze.first and item.gaze.second==old.gaze.second,"gold sockets")
				check(is_equal_approx(item.gaze.k,old.gaze.k),"gold interpolation")
				check(item.cache0.d==old.cache0.d and item.cache0.tag==old.cache0.tag,"first lookup")
				check(item.wing_counts==1 or item.wing_counts==2,"no missing volume")
			var actor=slots[1]
			var dx:int=actor.cache0.d
			var dy:int=actor.cache1.get("d",dx)
			var center=actor.head
			cue.store_line("%d\t%.7f\t%d\t%.8f\t%d\t%d\t%.7f\t%d\t%.6f\t%.6f\t%s"%[count,clock.global_time,dest,clock.bearing(),dx,dy,actor.timing.y,actor.visible_lights,center.x,center.y,["orbital","launch","reverse","interrupt"][0 if k<16 else (1 if k==16 else (2 if k<21 else 3))]])
			await read(Rect2i(0,0,1280,332))
			clock.tick(1./60.)

func read(rect:Rect2i):
	await RenderingServer.frame_post_draw
	var img=view.get_texture().get_image()
	if rect.has_area():img=img.get_region(rect)
	if img.get_format()!=Image.FORMAT_RGBA8:img.convert(Image.FORMAT_RGBA8)
	frame.store_buffer(img.get_data())
	count+=1
	if count%180==0:print("31 TRACE ",kind," samples ",count)

func run(path:String,label:String,heading:int=5):
	kind=label
	compass=heading if kind=="banks" else 5
	if compass<0 or compass>7:
		push_error("Heading out of range")
		h.get_tree().quit(6)
		return
	folder=path
	Engine.max_fps=0
	h.canvas.visible=false
	h.ui.visible=false
	view.transparent_bg=true
	h.book.progressive=false
	h.deck.progressive=false
	var s=h.settings
	s.particles=false
	s.shadow=false
	s.crowd=1
	s.layers=127
	s.pair=0
	s.techniques=31
	s.medium=0
	s.lean=false
	clock.auto_return=false
	clock.seek("idle",.14,compass)
	DirAccess.make_dir_recursive_absolute(folder)
	cue=FileAccess.open(path.path_join(label+".tsv"),FileAccess.WRITE)
	frame=FileAccess.open(path.path_join(label+".rgba"),FileAccess.WRITE)
	if not cue or not frame:
		h.get_tree().quit(7)
		return
	match kind:
		"banks":await ports()
		"turns":await course()
		_:check(false,"Unknown track")
	frame.close()
	cue.close()
	check(count==expected,"duration")
	check(h.book.failed+h.deck.failed==0,"atlas failures")
	var result={"trace":kind,"start_heading":compass,"frames":count,"assertions":tests,"failures":errors.size(),"details":errors.slice(0,20),"renderer":RenderingServer.get_video_adapter_name(),"version":Engine.get_version_info().string}
	var log=FileAccess.open(path.path_join(label+".json"),FileAccess.WRITE)
	log.store_line(JSON.stringify(result))
	log.close()
	print("31 TRACE COMPLETE ",result)
	h.get_tree().quit(0 if errors.is_empty() else 6)

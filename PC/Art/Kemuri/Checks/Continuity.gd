extends SceneTree
## Run from a copy. This is an optical probe of the published Lab scripts.
## It uses 8 simultaneous clocks, 3 renderers and an actual transparent viewport.
## It does not modify the project, and is separate from the frame-rate test.
const Book=preload("res://Code/Library.gd")
const Clock=preload("res://Code/Player.gd")
const Body=preload("res://Code/Vapour.gd")
const SIDE=240
const SCALE=160.0
const W=8*SIDE
const H=3*SIDE
const STRIDE=3
const STEPS=1021
const DT=1./60.
const TIMELINE={0:"idle",173:"move",321:"brake",395:"attack",505:"hit",568:"vanish",669:"form",780:"move",976:"brake"}
var input={"shadow":false,"particles":true,"eyes":true,"medium":0,"grid":false,"crowd":1,"match":true}
var times=[]
var figures=[]
var check_errors=0
var view
var atlas
var prev=PackedByteArray()
var fast:bool=false
var turns:Image
var out:FileAccess
var totals=PackedFloat64Array()

func _init():
	call_deferred("test")

func test():
	if DisplayServer.get_name()=="headless":
		printerr("This test needs a display.")
		quit(2)
		return
	Engine.max_fps=0
	fast="--turns" in OS.get_cmdline_user_args()
	turns=Image.create(8*160,4*160,false,Image.FORMAT_RGBA8)
	turns.fill(Color.TRANSPARENT)
	atlas=Book.new()
	view=SubViewport.new()
	view.disable_3d=true
	view.transparent_bg=true
	view.render_target_update_mode=SubViewport.UPDATE_DISABLED
	view.size=Vector2i(W,H)
	root.add_child(view)
	for d in 8:
		var t=Clock.new(atlas)
		times.append(t)
		t.seek("idle",0.,d)
	for m in 3:
		for d in 8:
			var fig=Body.new(atlas)
			# Each slot has its own origin. Positions seen by the 1280-wide
			# guard stay local to an individual near the middle of the scene.
			var pivot=Node2D.new()
			view.add_child(pivot)
			pivot.add_child(fig)
			pivot.position=Vector2(SIDE*(d+.5),SIDE*(m+.5)+SCALE*(Book.PIN.y-.5))
			figures.append(fig)
	var loc=ProjectSettings.globalize_path("user://Inspection/")
	DirAccess.make_dir_recursive_absolute(loc)
	out=FileAccess.open(loc+("turns.csv" if fast else "continuity.csv"),FileAccess.WRITE)
	if not out:
		printerr("Cannot create the report in ",loc)
		quit(3)
		return
	out.store_line("sample,method,slot,direction,clip,handoff,transition,area,dx,dy,change,edge")
	totals.resize(24)
	for i in range(-2,STEPS):
		var event=""
		for d in 8:
			var t=times[d]
			if i>0:t.tick(DT)
			if i>0 and TIMELINE.has(i):
				event=TIMELINE[i]
				t.begin(event,true)
			if i>=805 and i<925 and (i-805)%15==0:
				event="turn45"
				t.turn(t.direction+1)
			if i==943:
				event="turn180"
				t.turn(t.direction+4)
			if fast and i<794:continue
			for m in 3:
				figures[m*8+d].place(t,m,t.direction,SCALE,input)
		if fast and i<794:continue
		view.render_target_update_mode=SubViewport.UPDATE_ONCE
		await RenderingServer.frame_post_draw
		if i<0:continue
		var image=view.get_texture().get_image()
		assert(image.get_format()==Image.FORMAT_RGBA8)
		if i>=942 and i<=963 and i%3==0:
			for j in 4:
				var slot=[6,0,5,3][j]
				turns.blit_rect(image,Rect2i(SIDE*slot+40,SIDE*2+40,160,160),Vector2i(160*((i-942)/3),160*j))
		var data=image.get_data()
		for slot in 24:
			analyse(data,i,slot,event)
		prev=data
		if i%120==0:
			out.flush()
			print("CONTINUITY ",i,"  sheets ",atlas.reads,"  errors ",check_errors)
	out.close()
	var printer=preload("res://Code/Sheet.gd").new()
	var printed=printer.straight(turns)
	if printed.get_region(Rect2i(0,0,1280,160)).save_png(loc+"west-east.png")!=OK:
		check_errors+=1
	if printed.save_png(loc+"reversal.png")!=OK:
		check_errors+=1
	atlas.close()
	check_errors+=atlas.failed
	print("CONTINUITY END  ",(STEPS-(794 if fast else 0))*24," samples  ",check_errors," errors  ",loc)
	quit(0 if check_errors==0 else 4)

func analyse(data:PackedByteArray,index:int,slot:int,event:String):
	var u:=SIDE*(slot%8)
	var v:=SIDE*floori(slot/8.)
	var area:=0
	var xsum:=0
	var ysum:=0
	var diff:=0
	var edge:=0
	var old:bool=prev.size()>0
	for y in range(1,SIDE,STRIDE):
		var ptr:=4*((v+y)*W+u+1)+3
		for x in range(1,SIDE,STRIDE):
			var a:=int(data[ptr])
			if a:
				area+=a
				xsum+=x*a
				ysum+=y*a
				if x<=1 or x>=SIDE-2 or y<=1 or y>=SIDE-2:edge=maxi(edge,a)
			if old:diff+=absi(a-prev[ptr])
			ptr+=4*STRIDE
	var dir=slot%8
	var t=times[dir]
	# A disappearing tail or drifting puff is allowed on both sides of invisibility.
	if t.name not in ["vanish","form"] and area<2550:
		check_errors+=1
	if index>=660 and index<=668 and area>0:check_errors+=1
	var x=0. if area==0 else float(xsum)/area-SIDE*.5
	var y=0. if area==0 else float(ysum)/area-SIDE*.5
	var rel=diff/maxf(.5*(totals[slot]+area),2550.)
	totals[slot]=area
	out.store_line("%d,%s,%d,%s,%s,%s,%.4f,%.2f,%.3f,%.3f,%.5f,%d"%[
		index,"ABC"[floori(slot/8.)],dir,Book.CODES[t.direction],t.name,event,t.fading,
		area*float(STRIDE*STRIDE)/255.,x,y,rel,edge])

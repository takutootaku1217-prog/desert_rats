extends Node2D

## Independent specimen viewer. It does not know the PC game or its save path.
const Archive=preload("res://Code/Library.gd")
const Transport=preload("res://Code/Player.gd")
const Vapour=preload("res://Code/Vapour.gd")
const Setting=preload("res://Code/Setting.gd")
const InspectionUI=preload("res://Code/Panel.gd")
const Flock=preload("res://Code/Flock.gd")
const Trials=preload("res://Code/Trials.gd")
const V=0
const Z=1
const G=2
const F=3
const L=4
const M=5
const LAYERS=[Vapour.BODY,Vapour.GUIDE,Vapour.MOTION,Vapour.EMITTER,Vapour.EYES,Vapour.FULL]
const NUMBERS=[1,10,30,60]
const TOUR=["idle","move","brake","attack","hit","vanish","form"]
const TOUR_SECONDS=[2.56,2.24,.88,1.60,.98,1.82,1.80]
var book
var clock
var setting
var panel
var trial
var flock
var batch_allowed=true
var pack_layout=[]
var bodies=[]
var refs
var stage:=V
var style:=2
var variant:=0
var mood:=0
var count:=0
var zoom_out:=false
var one_grid:=false
var eco:=false
var show_old:=true
var slideshow:=false
var hide_ui:=false
var help:=false
var profile:=false
var pending:=""
var settings={"medium":0,"particles":true,"eyes":true,"shadow":true,"grid":false,"crowd":1,"match":true}
var tour_step:=0
var tour_time:=0.0
var examining:=false
var finger:=Vector2.ZERO
var initial_dir:=5
var dragged:=false
var flying:=false
var actual:=Vector2(640,375)
var last_pos:=Vector2(640,375)
var velocity:=Vector2.ZERO
var route:=Vector2.ZERO
var steering:=false
var people:=0
var shed:=0
var changes:=0
var playback_clock:=0.
var fps:=0
var readout:=0.
var first_frame:=true
var inspect:=false
var composition:=false
var tester:=false
var reset_hint:=false
var special:=""
var note:=""
var portion:=0.
var caption:=""
var framed:=false
var closed:=false
var old_mark:=-1
var warm_back:=false
var counter:=0

class Company extends Node2D:
	var host
	func _draw():
		if not host.show_old or host.stage!=F:return
		for j in 4:
			host.book.draw_reference(self,j,host.clock.global_time,host.old_anchor(j),host.gain())

func _ready():
	get_viewport().disable_3d=true
	Engine.max_fps=60
	book=Archive.new()
	clock=Transport.new(book)
	setting=Setting.new()
	setting.host=self
	add_child(setting)
	refs=Company.new()
	refs.host=self
	add_child(refs)
	make(3)
	flock=Flock.new(book)
	add_child(flock)
	var layer=CanvasLayer.new()
	add_child(layer)
	panel=InspectionUI.new()
	panel.host=self
	layer.add_child(panel)
	var args=OS.get_cmdline_user_args()
	print("MINAMO 31  |  8 views  |  %s  |  %s  |  %s"%[Engine.get_version_info().string,RenderingServer.get_video_adapter_name(),get_viewport_rect().size])
	reset()
	if not args.is_empty():
		trial=Trials.new()
		trial.host=self
		add_child(trial)
		tester=trial.start(args)
	if not tester:
		book.progressive=true
		display()

func make(amount:int):
	while bodies.size()<amount:
		var v=Vapour.new(book,bodies.size())
		add_child(v)
		v.hide_now()
		bodies.append(v)

func gain()->float:return .5 if zoom_out else 1.

func old_anchor(i:int)->Vector2:
	# References share the SW floor and original game footprint.
	var layout=[Vector2(178,444),Vector2(382,470),Vector2(910,445),Vector2(1111,444)] if variant==0 else [Vector2(136,403),Vector2(373,477),Vector2(934,380),Vector2(1107,447)]
	return layout[i]

func reset():
	actual=Vector2(640,375) if variant==0 else Vector2(607,364)
	velocity=Vector2.ZERO
	steering=false
	flying=false

func refresh():
	setting.queue_redraw()
	refs.queue_redraw()
	panel.queue_redraw()

func switch(where:int):
	if stage!=where:
		stop_drive()
		stage=where
		if where==F:
			reset()
			if show_old:book.load_comparison()
		if where==M and count==0:count=1
		help=false
		profile=false
		refresh()

func stop_drive():
	if flying or steering:
		if clock.name=="move":clock.begin("brake")
	steering=false
	flying=false
	velocity=Vector2.ZERO

var last_cue:="idle"
func cue(action:String):
	last_cue=action
	stop_drive()
	slideshow=false
	if clock.frozen:
		clock.seek(action,0,clock.direction)
	else:
		clock.begin(action,true)
	refresh()

func options(kind:int):
	style=posmod(kind,3)
	refresh()

func tour():
	slideshow=not slideshow
	if slideshow:
		stop_drive()
		tour_time=0.
		tour_step=0
		clock.frozen=false
		clock.begin(TOUR[0],true)
	refresh()

func advance(dt:float):
	clock.tick(dt)
	if slideshow and not clock.frozen:
		tour_time+=dt*clock.rate
		if tour_time>=TOUR_SECONDS[tour_step]:
			tour_time-=TOUR_SECONDS[tour_step]
			tour_step=posmod(tour_step+1,TOUR.size())
			clock.begin(TOUR[tour_step],true,clock.direction,tour_time)
			refresh()

func point(d:int):
	clock.turn(d)
	refresh()

func command(id:String):
	if id.is_empty():return
	var was_help=help or profile
	help=false
	profile=false
	var idx=int(id.substr(1)) if id.length()>1 and id.substr(1).is_valid_int() else 0
	match id.left(1):
		"#":switch(idx)
		"@":cue(Archive.CLIPS[idx])
		"%":point(idx)
		"&":options(idx)
		"~":count=idx
		"*":settings.medium=idx
		"!":style=idx;switch(Z)
		_:
			match id:
				"play":clock.frozen=not clock.frozen
				"slow":clock.rate=.25 if clock.rate==1. else 1.
				"tour":tour()
				"prev","next":
					slideshow=false
					clock.step(-1 if id=="prev" else 1)
				"zoom":
					if stage==G:one_grid=not one_grid
					elif stage==F or stage==M:zoom_out=not zoom_out
					elif stage==Z:zoom_out=not zoom_out
					else:switch(Z)
				"shade":settings.shadow=not settings.shadow
				"dust":settings.particles=not settings.particles
				"match":settings.match=not settings.match
				"old":
					show_old=not show_old
					if show_old and stage==F:book.load_comparison()
				"day":
					if stage==F or stage==M or stage==Z:
						variant=1-variant
						reset()
					else:mood=1-mood
				"theme":mood=1-mood
				"clear":reset()
				"hide":hide_ui=not hide_ui
				"help":help=not was_help
				"media":profile=not was_help
				"preset":settings.medium=(settings.medium+1)%4
				"escape":
					if not was_help:
						if hide_ui:hide_ui=false
						else:switch(V)
				"close":pass
				"pupils":settings.eyes=not settings.eyes
				"cycle":count=posmod(count+1,4)
				"group":
					if stage==M:batch_allowed=not batch_allowed
				"economy":
					if stage==M:
						if style!=2:eco=true;style=2
						else:eco=not eco
						if eco:settings.medium=0
				"plain":cue("pose")
				"turn_l":point(clock.direction-1)
				"turn_r":point(clock.direction+1)
				"front":point(5)
	changes+=1
	refresh()

func _input(event):
	if tester or closed:return
	if event is InputEventKey and event.pressed and not event.echo:
		var code=event.keycode
		if code==KEY_ESCAPE:command("escape");return
		if help or profile:
			if profile and code==KEY_O:command("preset")
			if code==KEY_SLASH or code==KEY_ENTER:command("close")
			return
		if code>=KEY_1 and code<=KEY_7:
			command("@"+str(code-KEY_1));return
		var keys={KEY_V:"#0",KEY_Z:"#1",KEY_G:"#2",KEY_F:"#3",KEY_L:"#4",KEY_M:"#5",
			KEY_A:"&0",KEY_B:"&1",KEY_C:"&2",KEY_SPACE:"play",KEY_T:"slow",KEY_BACKSLASH:"front",
			KEY_R:"tour",KEY_TAB:"zoom",KEY_S:"shade",KEY_D:"dust",KEY_E:"pupils",KEY_Y:"match",
			KEY_H:"hide",KEY_N:"old",KEY_P:"plain",KEY_O:"preset",KEY_SLASH:"help",KEY_HOME:"clear",
			KEY_COMMA:"prev",KEY_PERIOD:"next",KEY_X:"day",KEY_J:"theme",KEY_BRACKETLEFT:"turn_l",
			KEY_BRACKETRIGHT:"turn_r",KEY_ENTER:"cycle",KEY_K:"economy",KEY_I:"group"}
		if code in keys:command(keys[code]);return
		if stage!=F:
			var step={KEY_LEFT:"turn_l",KEY_RIGHT:"turn_r",KEY_UP:"%0",KEY_DOWN:"%4"}
			if code in step:command(step[code])
	if event is InputEventMouseMotion:
		if examining:
			var dx=event.position.x-finger.x
			if absf(dx)>13.:
				dragged=true
				if stage!=F:point(initial_dir+roundi(dx/70.))
		else:panel.track(event.position)
	if event is InputEventMouseButton:
		if event.button_index==MOUSE_BUTTON_LEFT:
			if event.pressed:
				var key=panel.pick(event.position)
				if help or profile:
					command(key if not key.is_empty() else "close")
					return
				if not key.is_empty():
					command(key)
					return
				examining=true
				dragged=false
				finger=event.position
				initial_dir=clock.direction
			elif examining:
				examining=false
				if not dragged:
					if stage==V:command("!"+str(clampi(int(event.position.x/426.67),0,2)))
					elif stage==F:
						route=event.position.clamp(Vector2(81,178),Vector2(1199,527))
						steering=true
					elif stage==G:
						point(clampi(int(event.position.x/320.),0,3)+(4 if event.position.y>318 else 0))
					else:command("play")
		elif event.pressed and not (help or profile):
			if event.button_index==MOUSE_BUTTON_RIGHT:command("escape")
			if event.button_index==MOUSE_BUTTON_WHEEL_UP:command("turn_r")
			if event.button_index==MOUSE_BUTTON_WHEEL_DOWN:command("turn_l")

func steer(dt:float,manual:Vector2=Vector2.ZERO):
	if stage!=F or clock.frozen or help or profile:return
	var dir=manual if tester else Input.get_vector("ui_left","ui_right","ui_up","ui_down")
	if dir.length()>.1:steering=false
	if steering:
		var delta=route-actual
		dir=(delta*Vector2(1.,1./Archive.K)).normalized()
		if delta.length()<8.+dt*135.*gain():dir=Vector2.ZERO;steering=false
	if dir.length_squared()>.1:
		slideshow=false
		var d=posmod(roundi(atan2(dir.x,-dir.y)/(PI*.25)),8)
		if clock.name!="move":clock.begin("move",true,d)
		elif clock.direction!=d:clock.turn(d)
		var aim=Archive.ground(d) if not steering else dir*Vector2(1.,Archive.K)
		velocity=velocity.move_toward(aim*176.*gain(),1200.*dt)
		flying=true
	elif flying:
		flying=false
		clock.begin("brake",true)
	if not flying:
		velocity=velocity.move_toward(Vector2.ZERO,725.*dt)
	actual=(actual+velocity*dt).clamp(Vector2(81,178),Vector2(1199,527))

func exhibit(index:int,mode:int,d:int,edge:float,pos:Vector2,layer:int=0):
	var entity=bodies[index]
	entity.phase=fposmod(index*.61803399,1.) if stage==M else 0.
	entity.position=pos
	entity.place(clock,mode,d,edge,settings,layer)
	if entity.enabled:
		people+=1
		shed+=entity.count

func display():
	var d:int=clock.direction
	settings.grid=stage in [G,M]
	settings.lean=stage==M and eco and style==2 and settings.medium==0
	settings.crowd=NUMBERS[count] if stage==M else 1
	var size:float=160.*gain()
	var together=(stage==M and batch_allowed and settings.crowd>=10 and settings.medium==0
		and clock.name in ["idle","move"] and clock.fading<=0.
		and (style!=2 or book.media[0].particles<=12 or settings.lean))
	if flock.visible and not together:flock.remove_pages()
	var total:=1
	people=0
	shed=0
	match stage:
		V:
			total=3
			for i in 3:exhibit(i,i,d,423.,Vector2(216+i*424,403))
		Z:
			total=2
			exhibit(0,style,d,636.,Vector2(343,450))
			exhibit(1,style,d,size,Vector2(969,297))
		G:
			total=8
			make(8)
			for i in 8:exhibit(i,style,i,160. if one_grid else 247.,Vector2(160+320*(i%4),257+254*floorf(i/4.)))
		F:
			exhibit(0,style,d,size,actual)
			if show_old:
				var tick:=floori(clock.global_time*13.)
				if tick!=old_mark:refs.queue_redraw();old_mark=tick
		L:
			total=6
			make(total)
			for i in 6:
				exhibit(i,2,d,241.,Vector2(217+(i%3)*422,254+floorf(i/3.)*251),LAYERS[i])
		M:
			total=settings.crowd
			if pack_layout.size()!=total:
				pack_layout.clear()
				var nx:int=[1,5,6,10][count]
				var ny:int=[1,2,5,6][count]
				for i in total:
					var jitter=0. if total==1 else 9.*sin(float(i))
					var point_x=640.+((i%nx)-(nx-1)*.5)*minf(118.,1100./nx)
					var point_y=362.+(floorf(i/float(nx))-(ny-1)*.5)*minf(126.,440./ny)
					pack_layout.append(Vector2(point_x,point_y+jitter))
			if together:
				shed=flock.play(clock,size,settings,pack_layout,3 if settings.lean else style)
				people=total
				total=0
			else:
				make(total)
				for i in total:exhibit(i,style,posmod(d+i,8),size,pack_layout[i])
	for i in range(total,bodies.size()):
		if bodies[i].visible:bodies[i].reset_cache()
	if not tester and book.progressive and (stage in [L,V] or style!=1):
		book.warm_heading(d,stage==G or stage==M)
	if not tester and book.progressive and not together:
		if style==1 and stage in [Z,G,F,M]:
			for j in 8:book.preheat("pose",j,false)
		else:prime(d)
		book.service()
	if first_frame:
		print("31-READY   ",stage,"   ",book.failed," read errors")
		first_frame=false

# A small look-ahead is only active in the interactive viewer. LRU GPU
# pages have a separate limit from compressed CPU copies. On the grid,
# preheat a likely next action over many UI frames, never wait to accept input.
const SUCCESSOR={"idle":"move","move":"brake","brake":"attack","attack":"hit",
	"hit":"vanish","vanish":"form","form":"idle","pose":"idle"}
var target_cue:=""
var scheduled:={}
var held:={}
func prime(d:int):
	var expected:String=SUCCESSOR[last_cue if stage==G else clock.name]
	if slideshow:expected=TOUR[(tour_step+1)%TOUR.size()]
	var all_dirs=stage==G or stage==M
	var id=str(stage)+":"+expected+":"+str(d if not all_dirs else 8)
	if id!=target_cue:
		target_cue=id
		scheduled.clear()
		held.clear()
		# The body and shadow are needed before the motion vectors.
		for detail in [[1,0],[3]]:
			for j in (range(8) if all_dirs else [d]):
				book.request(expected,j,scheduled,detail)
		# A held pose or an inactive viewer must settle once a request was
		# made. Don't prefetch the whole library over and over when full.
		if stage in [F,Z,V]:
			for j in 8:
				if stage==F:
					book.request("move",j,scheduled)
					book.request("brake",j,scheduled)
				else:book.request("idle",j,scheduled)
			for tag in TOUR:
				book.request(tag,d,scheduled)
		if all_dirs and expected!="idle" and clock.name!="idle":
			for j in 8:book.request("idle",j,scheduled)
	book.ahead(scheduled,held)

func _process(delta):
	if closed or tester:return
	var dt=minf(.06666667,delta)
	if not (help or profile):
		advance(dt)
		steer(dt*clock.rate)
		display()
	readout+=delta
	counter+=1
	if readout>.42:
		fps=roundi(counter/readout)
		counter=0
		readout=0
	if clock.frozen and not (help or profile):display_if_changed()
	if (not clock.frozen and not help and not profile) and (not hide_ui):
		if Engine.get_process_frames()%3==0:panel.queue_redraw()

func display_if_changed():
	if changes>0:display();changes=0

func _exit_tree():
	closed=true
	if book:book.close()

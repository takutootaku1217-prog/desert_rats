extends Node2D

## Flow observation room, #31. There is no home-game autoload, AI or save path.
const Book=preload("res://Code/Library.gd")
const Rig=preload("res://Code/Flow/Rig.gd")
const Sheet=preload("res://Code/Flow/Pigment.gd")
const Clock=preload("res://Code/Player.gd")
const Ground=preload("res://Code/Flow/Field.gd")
const Desk=preload("res://Code/Flow/Desk.gd")
const Knobs=preload("res://Code/Flow/Tuning.gd")
const OriginalFlock=preload("res://Code/Flock.gd")
const Press=preload("res://Code/Flow/Press.gd")
const Driver=preload("res://Code/Flow/Driver.gd")
const COMPARE=0
const METHODS=1
const ROSE=2
const CYCLES=3
const CUT=4
const FIELD=5
const DENSITY=6
const FOLIO=7
const STAGES=["新旧比較","3方式","8方向","煙 A・B","分解","野外","負荷"]
const KEYS=[KEY_V,KEY_T,KEY_G,KEY_B,KEY_L,KEY_F,KEY_M]
const SCALES=[.5,1.,2.,3.]
const SIZES=[1,10,30,60]
const SHOW=[0,1,2,3,4,5,6]
const DELAYS=[3.95,2.24,.90,1.78,.91,1.88,1.84]
const INPUTS=[KEY_W,KEY_A,KEY_S,KEY_D,KEY_UP,KEY_LEFT,KEY_DOWN,KEY_RIGHT]
const LOCATIONS=[Vector2(1328,4372),Vector2(1028,5844)]
const TOWN=Vector2(12800,7200)
const WOODS=["巨木の森","翡翠の河原"]
const SOURCES=["巨樹の森床","翡翠の谷"]
const COMPANIONS=[Vector2(-384,60),Vector2(-186,-30),Vector2(216,-6),Vector2(393,91)]
# Ground contacts chosen on the terrain renderer, separate from stock plates.
const LOOKOUTS=[
	[Vector2(-348,68),Vector2(-51,-123),Vector2(150,33),Vector2(224,-115)],
	[Vector2(-353,-76),Vector2(-170,40),Vector2(426,-1),Vector2(524,83)]]
var book
var tune
var deck
var clock
var canvas
var ui
var driver
var bodies:Dictionary={}
var used:Array=[]
var people:=0
var particles:=0
var settings={"shadow":true,"eyes":true,"particles":true,"medium":0,"grid":false,"crowd":1,"match":true,"lean":false,"pair":0,"layers":127,"techniques":31}
var stage:=COMPARE
var mode:=3
var zoom:=1
var mood:=0
var variant:=0
var track:=0
var pair:=0
var chosen_layers:=127
var chosen_effects:=31
var medium:=0
var count:=0
var compact:=false
var packed:=false
var bundle
var previous_group
var legacy_batch:=true
var cached_grids={}
var instanced:=true
var framed:=false
var field_follows:=true
var paired:=false
var divide:ColorRect
var columns:Array[Node2D]=[]
var show_others:=false
var show_arrows:=false
var cinema:=false
var hide_ui:=false
var help:=false
var profile:=false
var manual:=false
var tour:=false
var tour_cue:=0
var tour_age:=0.
var orbit:=false
var orbit_age:=0.
var stage_speed:=1.
var actual:Vector2=LOCATIONS[0]
var travel:=false
var target:=Vector2.ZERO
var motion:=Vector2.ZERO
var carried:=0.
var steps:=0
var bursts:=0
var partial_step:Dictionary={}
var current_fps:=0.
var caption:=""
var note:=""
var fill:=0.
var pointer:=Vector2(-200,-200)
var record_only:=false

class Friends extends Node2D:
	var host
	var prev:=-1
	var in_front:=false
	func _draw():
		if not host or not visible:return
		for i in 4:
			var base:Vector2=host.LOCATIONS[host.variant]+(host.LOOKOUTS[host.variant][i] if host.field_follows else host.COMPANIONS[i])
			if (base.y>host.actual.y)!=in_front:continue
			var p:Vector2=host.screen(base)
			host.book.draw_reference(self,i,host.clock.global_time,p,host.SCALES[host.zoom])

var friends
var nearby
func _ready():
	book=Book.new()
	deck=Sheet.new(book)
	tune=Knobs.new(deck.settings)
	clock=Clock.new(book)
	clock.seek("idle",0.,5)
	canvas=Ground.new()
	canvas.host=self
	add_child(canvas)
	divide=ColorRect.new()
	divide.size=Vector2(1280,720)
	divide.mouse_filter=Control.MOUSE_FILTER_IGNORE
	divide.material=ShaderMaterial.new()
	divide.material.shader=preload("res://Code/Flow/Diptych.gdshader")
	divide.hide()
	add_child(divide)
	# Faint detached wisps can travel outside their half at 3x. Scissor
	# the siblings independently, while retaining world-space anchors.
	for i in 2:
		var clip=Control.new()
		clip.position=Vector2(640*i,0)
		clip.size=Vector2(640,720)
		clip.clip_contents=true
		clip.mouse_filter=Control.MOUSE_FILTER_IGNORE
		add_child(clip)
		var origin=Node2D.new()
		origin.position=-clip.position
		clip.add_child(origin)
		columns.append(origin)
	friends=Friends.new()
	friends.host=self
	friends.z_index=1
	friends.visible=false
	add_child(friends)
	nearby=Friends.new()
	nearby.host=self
	nearby.in_front=true
	nearby.z_index=90
	nearby.visible=false
	add_child(nearby)
	ui=Desk.new()
	ui.host=self
	ui.z_index=100
	add_child(ui)
	driver=Driver.new()
	driver.host=self
	add_child(driver)
	manual=driver.start(OS.get_cmdline_user_args())
	if manual:
		set_process(false)
		return
	book.progressive=true
	deck.progressive=true
	resample(true)
	print("31 FLOW | interactive | 1280x720 | C   Godot ",Engine.get_version_info().string,"  ",RenderingServer.get_video_adapter_name())

func _exit_tree():
	if book:book.close()
	if deck:deck.close()

func landscape()->Rect2:
	if stage!=FIELD or not field_follows:return Rect2(0,0,1280,720)
	var s:float=SCALES[zoom]
	var margin:=Vector2(320. if paired else 0.,0.)
	var pivot=(actual*s-Vector2(640.,360.+maxf(0.,s-1.)*42.)).clamp(-margin,TOWN*s-Vector2(1280,720)+margin)
	return Rect2(-pivot.round(),TOWN*s)

func restrict(point:Vector2)->Vector2:
	var z:float=SCALES[zoom]
	if not field_follows:
		var limits:=Vector2(625.,156.)-Vector2(76.,21.)*z
		var extent:Vector2=limits.max(Vector2(242,72))/z
		return LOCATIONS[variant]+(point-LOCATIONS[variant]).clamp(-extent,extent)
	# Unlike gameplay this is a free, floating inspection lens. Keep the
	# animal inside the visible area even at the edges of the atlas.
	var safe:=Vector2(320. if paired else 118.,218.+maxf(0.,z-1.)*93.)/z
	return point.clamp(Vector2(126,205).max(safe),TOWN-Vector2(138,200).max(safe))

func screen(world:Vector2)->Vector2:
	if not field_follows:
		return Vector2(640,376)+(world-LOCATIONS[variant])*float(SCALES[zoom])
	return landscape().position+world*float(SCALES[zoom])

func goto_screen(p:Vector2):
	var zoom_level:float=SCALES[zoom]
	var at:=screen(actual)
	if paired:p.x+=320. if p.x<640. else -320.
	target=restrict(actual+(p-at)/zoom_level)
	travel=true
	tour=false
	orbit=false
	clock.frozen=false
	clock.auto_return=true

func crowd(n:int)->Array:
	if cached_grids.has(n):return cached_grids[n]
	var points=[]
	var amount:int=SIZES[n]
	var cols:int=[1,5,6,10][n]
	var rows:int=[1,2,5,6][n]
	for j in amount:
		var ax:=640.+(j%cols-(cols-1)*.5)*minf(118.,1100./cols)
		var ay:=362.+(floorf(float(j)/cols)-(rows-1)*.5)*minf(126.,440./rows)
		points.append(Vector2(ax,ay+(9.*sin(float(j)) if amount>1 else 0.)))
	cached_grids[n]=points
	return points

func release_pool():
	if previous_group:
		previous_group.free()
		previous_group=null
	if bundle:
		bundle.free()
		bundle=null
	for body in bodies.values():
		body.free()
	bodies.clear()
	used.clear()

func showcase(id:int,view:int,dir:int,size:float,at:Vector2,mask:=127,smoke:=0):
	var serial:=id if stage==DENSITY else 0
	var key:int=view*1000+id+(100 if stage==DENSITY else 0)
	if not bodies.has(key):
		var actor=Rig.new(book,deck,view,serial)
		add_child(actor)
		bodies[key]=actor
	var body=bodies[key]
	var parent:Node=columns[id] if stage==FIELD and paired else self
	if body.get_parent()!=parent:body.reparent(parent,false)
	body.position=at
	body.z_index=id+2
	settings.layers=mask
	settings.pair=smoke
	body.place(clock,2,dir,size,settings)
	used.append(key)
	if body.enabled:
		particles+=body.count
		people+=1

func primary():
	if used.is_empty():return null
	return bodies[used[0]]

func resample(fresh:=false):
	if fresh:
		canvas.queue_redraw()
		ui.queue_redraw()
	var d:int=clock.direction
	var zoom_level:float=SCALES[zoom]
	var previous=used
	used=[]
	people=0
	particles=0
	divide.visible=stage==FIELD and paired
	settings.medium=medium if stage==CUT else 0
	if stage==CUT:settings.profile=tune.live[medium]
	else:settings.erase("profile")
	settings.grid=stage==ROSE or stage==DENSITY
	settings.crowd=SIZES[count] if stage==DENSITY else 1
	settings.lean=compact and mode==3 and stage==DENSITY
	packed=false
	if bundle and not (settings.lean and instanced):bundle.hide()
	var can_pack_old:bool=stage==DENSITY and mode==0 and legacy_batch and settings.crowd>=10 and clock.fading<=0. and clock.name in ["idle","move"]
	if previous_group and previous_group.visible and not can_pack_old:
		previous_group.remove_pages()
	settings.techniques=chosen_effects if stage==CUT else 31
	var tiny:=hide_ui and not cinema
	match stage:
		COMPARE:
			var edge:=388. if not framed else 160.
			var y:=414. if not framed else 359.
			for i in 2:
				showcase(i,3*i,d,edge,Vector2(315+640*i,y+(31 if tiny else 0)))
		METHODS:
			# Offset all three views identically for asymmetric east and west
			# tails. This adjustment is confined to the specimen layout.
			var bearing:float=clock.bearing()
			var sector:=posmod(floori(bearing),8)
			var inset:=[8.,29.,15.,-3.,-8.,-32.,-18.,-2.]
			var pad:=lerpf(inset[sector],inset[(sector+1)%8],smoothstep(0.,1.,fposmod(bearing,1.)))
			for i in 3:
				showcase(i,i+1,d,288. if not framed else 160.,Vector2(216+424*i+(pad if not framed else 0.),391. if not framed else 358.))
		ROSE:
			for i in 8:
				var pos:=Vector2([174,191,187,181,175,159,175,175][i]+320*(i%4),[220,224,234,236,230,224,224,220][i]+251*(i>>2))
				showcase(i,mode,i,181. if not framed else 160.,pos)
		CYCLES:
			var focus:=127 if chosen_layers==127 else (2<<track)
			showcase(0,3,d,399.,Vector2(351,417),focus,pair)
			for j in 2:
				showcase(j+1,3,d,160.,Vector2(848+247*j,245),2<<track,1+j)
		CUT:
			showcase(0,3,d,399.,Vector2(351,417),chosen_layers,pair)
		FIELD:
			if field_follows:canvas.stream(clock.global_time)
			var size:=160.*zoom_level
			if paired:
				for j in 2:showcase(j,3*j,d,size,screen(actual)+Vector2(640*j-320,0))
			else:showcase(0,mode,d,size,screen(actual))
		DENSITY:
			var size:=160.*minf(1.,zoom_level)
			var formation:=crowd(count)
			if instanced and settings.lean:
				if not bundle:
					bundle=Press.new(book,deck)
					bundle.z_index=2
					add_child(bundle)
				packed=bundle.present(clock,size,settings,formation)
			if bundle and not packed:bundle.hide()
			if can_pack_old:
				if not previous_group:
					previous_group=OriginalFlock.new(book)
					previous_group.z_index=2
					add_child(previous_group)
				particles=previous_group.play(clock,size,settings,formation,2)
				people=settings.crowd
				packed=true
			elif packed:
				people=bundle.total
				particles=people*bundle.drops
			else:
				for i in formation.size():
					showcase(i,mode,posmod(d+i,8),size,formation[i])
		FOLIO:
			for j in 8:
				showcase(j,3,d,180.,Vector2(158+320*(j%4),223+244*(j>>2)),(1<<j) if j<7 else 127)
	for key in previous:
		if key not in used:
			var body=bodies[key]
			body.reset_cache()
	friends.visible=stage==FIELD and show_others and not paired
	nearby.visible=friends.visible
	if friends.visible:
		if book.old.is_empty():book.load_comparison()
		var token:=floori(clock.global_time*15.)
		if fresh or motion!=Vector2.ZERO or token!=friends.prev:
			friends.prev=token
			friends.queue_redraw()
			nearby.queue_redraw()
	if not manual and book.progressive:
		book.warm_heading(d,stage in [ROSE,DENSITY])
		book.service()
		deck.service()
	if cinema or (not hide_ui and (stage in [CYCLES,CUT,DENSITY] or show_arrows)):
		ui.queue_redraw()

func show_page(k:int):
	if k<0 or k>FOLIO:return
	if stage==CYCLES and k!=CYCLES:clock.rate=stage_speed
	if stage!=CYCLES and k==CYCLES:
		stage_speed=clock.rate
		clock.rate=.25
	chosen_layers=127
	chosen_effects=31
	pair=0
	travel=false
	motion=Vector2.ZERO
	orbit=false
	orbit_age=0.
	show_arrows=false
	framed=false
	medium=0
	mode=3
	zoom=1
	stage=k
	paired=false
	tune.enabled=false
	tune.slider=-1
	tune.copied=false
	actual=LOCATIONS[variant]
	if k==CYCLES or clock.ended:
		tour=false
		clock.auto_return=true
		clock.seek("idle",0.,clock.direction)
	canvas.queue_redraw()
	ui.queue_redraw()
	if not manual:resample(true)

func set_direction(d:int):
	orbit=false
	travel=false
	clock.turn(posmod(d,8))
	ui.queue_redraw()

func set_clip(id:int):
	tour=false
	travel=false
	orbit=false
	clock.frozen=false
	clock.auto_return=true
	var act:String=Book.CLIPS[id]
	if act=="form" and clock.name!="vanish":
		clock.seek(act,0.,clock.direction)
	elif clock.name=="vanish" and clock.ended and act!="form":
		clock.seek(act,0.,clock.direction)
	else:
		clock.begin(act,true)
	steps+=1
	ui.queue_redraw()

func play_reel():
	if tour:
		tour=false
		clock.auto_return=true
		return
	tour=true
	orbit=false
	travel=false
	clock.frozen=false
	clock.auto_return=false
	tour_cue=0
	tour_age=0.
	clock.begin("idle",true)

func advance(dt:float):
	if clock.frozen:return
	if not tour:
		clock.tick(dt)
		if orbit:
			orbit_age+=dt*clock.rate
			if orbit_age>1.35:
				orbit_age-=1.35
				clock.turn(clock.direction+1)
		return
	clock.tick(dt)
	tour_age+=dt*clock.rate
	if tour_age>=DELAYS[tour_cue]:
		tour_age-=DELAYS[tour_cue]
		tour_cue=(tour_cue+1)%SHOW.size()
		clock.begin(Book.CLIPS[SHOW[tour_cue]],true,-1,tour_age)
		ui.queue_redraw()

func nudge(signum:int):
	clock.frozen=true
	tour=false
	clock.auto_return=true
	var abs_delta=signum/30.
	# A non-loop can end a fraction of a tick away. Remember that clipped
	# fraction until it is reversed or some other motion actually happened.
	var retrace:=false
	if not partial_step.is_empty():
		var same=clock.name==partial_step.name and absf(clock.time-partial_step.at)<.0000001 and absf(clock.global_time-partial_step.stamp)<.0000001
		if same and signum*partial_step.delta<0.:
			abs_delta=-partial_step.delta
			retrace=true
			partial_step.clear()
		elif not same:partial_step.clear()
	var instant=clock.time+abs_delta
	var period=clock.duration()
	if bool(book.clips[clock.name].loop):instant=fposmod(instant,period)
	else:
		instant=clampf(instant,0.,period)
		abs_delta=instant-clock.time
		if not retrace and absf(abs_delta)>1.0e-8 and absf(abs_delta)<.0333333:
			partial_step={"at":instant,"stamp":clock.global_time+abs_delta,"delta":abs_delta,"name":clock.name}
	var air_delta=abs_delta
	if clock.name=="form":
		var origin=clock.time if signum>0 else instant
		air_delta*=lerpf(-1.,1.,smoothstep(.82,.99,origin/period))
	clock.seek(clock.name,instant/period,clock.direction)
	clock.global_time+=abs_delta
	clock.puff_time+=air_delta
	resample(true)

func walk(keys:Vector2,dt:float):
	if clock.frozen or stage!=FIELD:return
	var vector:=Vector2.ZERO
	var pace:=177.
	var remaining:=0.
	if keys!=Vector2.ZERO:
		travel=false
		orbit=false
		tour=false
		vector=keys.normalized()
	elif travel:
		remaining=actual.distance_to(target)
		if remaining<1.:travel=false
		else:vector=actual.direction_to(target)
	if vector==Vector2.ZERO:
		if motion!=Vector2.ZERO:
			if clock.name=="move":clock.begin("brake",true)
			motion=Vector2.ZERO
			canvas.queue_redraw()
		return
	var dir:=posmod(roundi(atan2(vector.x,-vector.y)/(PI/4)),8)
	if clock.name in ["vanish","form","attack","hit"] and not clock.ended:return
	clock.auto_return=true
	if clock.name=="move":clock.turn(dir)
	else:clock.begin("move",true,dir)
	motion=vector
	var distance:float=dt*pace*clock.rate
	if travel:distance=minf(distance,remaining)
	actual=restrict(actual+distance*vector)
	canvas.queue_redraw()

func _process(dt:float):
	if manual or help:return
	var before:String=clock.name
	var d:int=clock.direction
	var speed:=minf(dt,.10)
	if stage==FIELD:
		var move:=Vector2(float(Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT))-float(Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT)),float(Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN))-float(Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP)))
		walk(move,speed)
	advance(speed)
	carried+=dt
	if carried>.26 or d!=clock.direction or before!=clock.name:
		carried=0.
		current_fps=Engine.get_frames_per_second()
		ui.queue_redraw()
	if not clock.frozen or deck.async_id!=-1 or book.busy!=-1 or fresh_needed():
		resample()

func fresh_needed()->bool:
	return not book.jobs.is_empty() or not deck.pending.is_empty() or (clock.frozen and book.warm_ticket!=-1)

func set_slider(x:float):
	if tune.slider<0 or stage!=CUT or not tune.enabled:return
	tune.change(medium,tune.slider,x,clock.global_time)
	resample(true)

func command(key:String):
	if key.is_empty():return
	var n:=int(key.get_slice("/",1))
	var kind:=key.get_slice("/",0)
	if help and kind not in ["help","back"]:return
	match kind:
		"page":show_page(n)
		"mode":mode=n;paired=false
		"clip":set_clip(n)
		"dir":set_direction(n)
		"count":count=n
		"zoom":
			zoom=clampi(n,0,3)
			if stage==FIELD:
				actual=restrict(actual)
				if travel:target=restrict(target)
		"rate":clock.rate=[.25,.5,1.,1.5][n]
		"pause":clock.frozen=not clock.frozen
		"tick":nudge(n)
		"arrows":show_arrows=not show_arrows
		"orbit":orbit=not orbit;travel=false;orbit_age=0.
		"track":track=n
		"bank":pair=n
		"detail":chosen_layers=127 if chosen_layers!=127 else 0
		"cut":chosen_layers^=1<<n
		"only":
			if stage==FOLIO:show_page(CUT)
			chosen_layers=127 if n==7 else 1<<n
		"fx":chosen_effects^=1<<n
		"medium":medium=n;tune.copied=false
		"tune":
			if stage!=CUT:show_page(CUT)
			tune.enabled=not tune.enabled
			tune.slider=-1
		"tab":tune.tab=n;tune.copied=false
		"defaults":tune.reset(medium)
		"copy":
			if not manual:
				DisplayServer.clipboard_set(tune.report(medium))
				tune.copied=true
		"slider":tune.slider=n;set_slider(pointer.x)
		"reset":chosen_layers=127;chosen_effects=31;pair=0;medium=0;tune.reset(0)
		"reel":play_reel()
		"bg":mood=1-mood
		"frame":framed=not framed
		"help":help=not help
		"back":
			if not help and not hide_ui and tune.enabled:tune.enabled=false
			help=false;hide_ui=false;tune.slider=-1
		"screen":hide_ui=not hide_ui
		"eco":
			if mode!=3:compact=false
			mode=3
			compact=not compact
		"field":
			variant=1-variant
			actual=LOCATIONS[variant]
			motion=Vector2.ZERO
			travel=false
		"dual":
			if stage!=FIELD:return
			paired=not paired
			if paired:
				field_follows=true
				actual=restrict(actual)
				if travel:target=restrict(target)
			else:mode=3
		"cam":
			paired=false
			field_follows=not field_follows
			actual=LOCATIONS[variant]
			motion=Vector2.ZERO
			travel=false
		"home":actual=LOCATIONS[variant];travel=false
		"others":show_others=paired or not show_others;paired=false
		"all":show_page(FOLIO if stage==CUT else CUT)
		_:return
	bursts+=1
	resample(true)

func _input(event:InputEvent):
	if manual:return
	if event is InputEventMouseMotion:
		pointer=event.position
		if tune.slider>=0 and event.button_mask&MOUSE_BUTTON_MASK_LEFT:set_slider(pointer.x)
		else:ui.track(pointer)
		return
	if event is InputEventMouseButton and not event.pressed:
		if tune.slider>=0:
			tune.slider=-1
			ui.queue_redraw()
		return
	if event is InputEventMouseButton and event.pressed:
		pointer=event.position
		var click=ui.pick(event.position)
		if event.button_index==MOUSE_BUTTON_LEFT:
			if not click.is_empty():command(click)
			elif stage==FIELD and not help:goto_screen(event.position)
			elif hide_ui or help:command("back")
		if event.button_index==MOUSE_BUTTON_RIGHT:command("back")
		if event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN] and stage==FIELD:
			command("zoom/"+str(zoom+(1 if event.button_index==MOUSE_BUTTON_WHEEL_UP else -1)))
		return
	if not (event is InputEventKey and event.is_pressed()):return
	var code=event.keycode
	if code==KEY_ESCAPE:command("back");return
	if code in [KEY_SLASH,KEY_F1]:command("help");return
	if help:return
	if code in [KEY_PERIOD,KEY_COMMA]:
		nudge(1 if code==KEY_PERIOD else -1)
		return
	if event.echo:return
	if code in KEYS:command("page/"+str(KEYS.find(code)));return
	if code>=KEY_1 and code<=KEY_7:command("clip/"+str(code-KEY_1));return
	var shortcut={KEY_H:"screen",KEY_E:"cam",KEY_X:"field",KEY_N:"others",KEY_R:"orbit",KEY_P:"reel",KEY_Z:"bg",KEY_SPACE:"pause",KEY_Y:"arrows",KEY_J:"mode/0",KEY_K:"mode/3",KEY_HOME:"home",KEY_O:"all",KEY_U:"tune",KEY_C:"dual"}
	if shortcut.has(code):command(shortcut[code]);return
	if stage==DENSITY:
		if code==KEY_I:command("eco");return
		if code==KEY_ENTER:command("count/"+str((count+1)%4));return
	if code==KEY_TAB:
		if stage in [FIELD,DENSITY]:command("zoom/"+str((zoom+1)%(4 if stage==FIELD else 2)))
		else:command("frame")
		return
	if code==KEY_Q:command("rate/0" if clock.rate!=.25 else "rate/2");return
	if stage!=FIELD and code in [KEY_LEFT,KEY_RIGHT,KEY_UP,KEY_DOWN]:
		var dir:int=clock.direction
		if code==KEY_LEFT:dir-=1
		if code==KEY_RIGHT:dir+=1
		if code==KEY_UP:dir=0
		if code==KEY_DOWN:dir=4
		command("dir/"+str(dir))

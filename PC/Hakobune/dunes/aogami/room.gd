extends Node2D
## An observation room. The same sample, pivot and direction drive the native
## and enlarged sprites. No game autoloads, file writes or game rules.
const Book=preload("book.gd")
const Folio=preload("folio.gd")
const CLOSE=0
const GRID=1
const FIELD=2
const TURN=3
const POSE=0
const IDLE=1
const WALK=2
const SCENT=3
const SPIN=4
const CLOCK=48000
const TURN_STEP=4320
const HALF_RUN=4
const TRAILS=[Vector2(572,388),Vector2(286,366),Vector2(629,443)]
const FACE_KEYS=[KEY_1,KEY_2,KEY_3,KEY_4,KEY_5,KEY_6,KEY_7,KEY_8]
const KEYS={
	KEY_Z:"close", KEY_G:"grid", KEY_F:"field", KEY_R:"turn",
	KEY_P:"pose", KEY_Q:"idle", KEY_W:"walk", KEY_E:"scent",
	KEY_SPACE:"play", KEY_T:"slow", KEY_S:"shade", KEY_D:"dust",
	KEY_M:"map", KEY_H:"clean", KEY_PERIOD:"next", KEY_COMMA:"prev",
	KEY_LEFT:"left", KEY_RIGHT:"right", KEY_UP:"north", KEY_DOWN:"south",
	KEY_TAB:"scale", KEY_ESCAPE:"back", KEY_HOME:"rewind"
}
class Ink extends Node2D:
	var paint:Callable
	func _draw():paint.call(self)

var book=Book.new()
var folio=Folio.new()
var where=CLOSE
var direction=6
var terrain=2
var clip=IDLE
var seconds=0.0
var frozen=false
var slow=false
var shade=true
var dust=true
var clean=false
var native_grid=false
var last_mode=CLOSE
var down=""
var hover=""
var shots=[]
var frame=0
var pieces=[]
var pointer=Vector2(-1,-1)
var last_cursor=-1
var dragging=false
var drag_tick=0
var touch_origin=Vector2.ZERO
var start_dir=0
var elapsed_after=0.
var pending_seconds=0.
var _signature=[]

func layer(order_num:int,paint:Callable,filter_key):
	var ink=Ink.new()
	ink.z_index=order_num
	ink.texture_filter=filter_key
	ink.paint=paint
	add_child(ink)
	pieces.append(ink)

func _ready():
	layer(0,func(c):folio.paper(c,self),CanvasItem.TEXTURE_FILTER_LINEAR)
	layer(1,func(c):
		if shade:
			for a in shots:book.draw_actor(c,a,true,a.hd)
		if dust:
			for a in shots:book.draw_sand(c,a)
	,CanvasItem.TEXTURE_FILTER_LINEAR)
	layer(2,func(c):
		for a in shots:
			if a.hd and not a.grid:book.draw_actor(c,a,false,true)
	,CanvasItem.TEXTURE_FILTER_LINEAR)
	layer(3,func(c):
		for a in shots:
			if not a.hd or a.grid:book.draw_actor(c,a,false,false)
	,CanvasItem.TEXTURE_FILTER_NEAREST)
	layer(4,func(c):folio.fore(c,self),CanvasItem.TEXTURE_FILTER_LINEAR)
	redraw()

func _exit_tree():
	book.close()

func method()->int:
	return SPIN if where==TURN else clip

func cell_ticks(m:int)->int:
	if m==POSE:return CLOCK
	return roundi(book.period(0,m)*CLOCK/Book.CELL_COUNT[m])

func add_shot(a:Dictionary,foot:Vector2,width_px:float,hd:bool):
	var b=a.duplicate()
	b.width=width_px
	b.p=foot if hd else foot.round()
	b.hd=hd
	b.grid=where==GRID and hd
	shots.append(b)

func sample():
	shots.clear()
	var m=method()
	var d=direction
	var ticks=roundi(seconds*CLOCK)
	var cell=cell_ticks(m)
	var span_ticks=cell*Book.CELL_COUNT[m]
	var local=posmod(ticks,span_ticks)
	var foot:Vector2=TRAILS[terrain]
	var size0=int(book.data[0].tile)
	# Move only in the field. The body has already had its root motion removed.
	# At each end, rotate through four real headings while holding the same spot.
	if where==FIELD and m==WALK:
		var leg=2*HALF_RUN*span_ticks+4*TURN_STEP
		var t0=posmod(ticks+HALF_RUN*span_ticks,leg*2)
		var rear=t0>=leg
		var travel=0.
		if rear:d=posmod(d+4,8)
		t0%=leg
		if t0>=2*HALF_RUN*span_ticks:
			var step=1+floori((t0-2*HALF_RUN*span_ticks)/float(TURN_STEP))
			d=posmod(d+step,8)
			m=POSE
			travel=HALF_RUN*book.data[0].stride
			local=0
		else:
			local=t0%span_ticks
			travel=(floori(t0/float(span_ticks))-HALF_RUN)*book.data[0].stride
			travel+=book.advance(0,WALK,floori(local/float(cell)))
		if rear:travel=-travel
		foot+=Book.ground(0.,-travel,direction)*(size0/896.)
	frame=floori(local/float(cell)) if m!=POSE else 0
	elapsed_after=(local-frame*cell)/float(CLOCK)
	if m==SPIN:d=floori((frame+6)/12.)%8
	var a={"i":0,"m":m,"d":d,"n":frame,"after":elapsed_after}
	match where:
		CLOSE:
			add_shot(a,Vector2(355,411),530.,true)
			add_shot(a,Vector2(979,269),size0,false)
		GRID:
			for j in 8:
				a.d=j
				var center=folio.area(j).get_center()
				add_shot(a,center+Vector2(0.,27. if native_grid else 36.),size0 if native_grid else float(Book.GRID_SIZE),not native_grid)
		FIELD:add_shot(a,foot,size0,false)
		TURN:add_shot(a,Vector2(640,411),536.,true)

func redraw():
	sample()
	for p in pieces:p.queue_redraw()
	_signature=[frame,shots[0].d,shots[0].m,shots[0].p,hover]

func _process(dt:float):
	if not frozen and method()!=POSE:
		var interval=dt*(.25 if slow else 1.)
		# An observation room should present each authored pose. Retain a
		# short delay across a slow render and catch up a frame at a time.
		# A stopped or background app never jumps several metres on resume.
		var wanted=seconds+interval+pending_seconds
		var tick=cell_ticks(method())
		var next_tick=(floori(roundi(seconds*CLOCK)/float(tick))+1)*tick/float(CLOCK)
		seconds=minf(wanted,next_tick)
		pending_seconds=clampf(wanted-seconds,0.,.24)
		sample()
		if where==TURN:book.prepare_turn(frame)
		var sig=[frame,shots[0].d,shots[0].m,shots[0].p,hover]
		if _signature!=sig:
			_signature=sig
			for i in [1,2,3,4]:pieces[i].queue_redraw()
		elif dust and method() in [WALK,SCENT]:pieces[1].queue_redraw()

func select_mode(v:int):
	if where!=v:book.reset_view()
	pending_seconds=0.
	if where==TURN and v!=TURN:direction=floori((frame+6)/12.)%8
	if v==TURN and where!=TURN:
		last_mode=where
		seconds=direction*.5
		frozen=false
	elif (where==TURN or (clip==WALK and (where==FIELD or v==FIELD))) and where!=v:
		seconds=0.
	where=v

func select_clip(m:int):
	pending_seconds=0.
	if where==TURN:select_mode(CLOSE)
	clip=m
	seconds=0.
	frozen=false

func set_face(d:int):
	pending_seconds=0.
	direction=posmod(d,8)
	if where==TURN:
		seconds=direction*.5
		frozen=true
	if where==FIELD and clip==WALK:seconds=0.

func scrub(step:int):
	pending_seconds=0.
	if method()==POSE:select_clip(IDLE)
	var part=cell_ticks(method())
	frozen=true
	seconds=(floori(seconds*CLOCK/part+.00001)+step)*part/float(CLOCK)

func operate(id:String):
	if id.is_empty():return
	pending_seconds=0.
	match id:
		"close":select_mode(CLOSE)
		"grid":select_mode(GRID)
		"field":select_mode(FIELD)
		"turn":select_mode(TURN)
		"pose":select_clip(POSE)
		"idle":select_clip(IDLE)
		"walk":select_clip(WALK)
		"scent":select_clip(SCENT)
		"play":
			if method()==POSE:select_clip(IDLE)
			else:frozen=not frozen
		"prev":scrub(-1)
		"next":scrub(1)
		"rewind":seconds=0.
		"scale":
			if where!=GRID:select_mode(GRID)
			native_grid=not native_grid
			if native_grid:book.row_cache.clear()
		"left":set_face(direction-1 if where!=TURN else shots[0].d-1)
		"right":set_face(direction+1 if where!=TURN else shots[0].d+1)
		"north":set_face(0)
		"south":set_face(4)
		"slow":slow=not slow
		"shade":shade=not shade
		"dust":dust=not dust
		"map":
			terrain=(terrain+1)%3
			if where not in [CLOSE,FIELD]:select_mode(FIELD)
		"clean":clean=not clean
		"back":
			if clean:clean=false
			elif where==TURN:select_mode(last_mode)
			else:select_mode(CLOSE)
		_:
			if id.begins_with("dir"):set_face(int(id.substr(3)))
			if id.begins_with("cell"):
				set_face(int(id.substr(4)))
				select_mode(CLOSE)
	hover=""
	redraw()

func point(p:Vector2):
	pointer=p
	if dragging:
		var dx=pointer.x-touch_origin.x
		if where==TURN:
			pending_seconds=0.
			seconds=posmod(drag_tick+roundi(dx/8.),96)/24.
			frozen=true
		else:set_face(start_dir+roundi(dx/65.))
		redraw()
		return
	var over=folio.pick(pointer,self)
	var shape=Input.CURSOR_POINTING_HAND if over!="" else Input.CURSOR_ARROW
	if shape!=last_cursor:
		Input.set_default_cursor_shape(shape)
		last_cursor=shape
	if hover!=over:
		hover=over
		pieces[4].queue_redraw()

func press(p:Vector2):
	down=folio.pick(p,self)
	if down=="drag":
		dragging=true
		touch_origin=p
		drag_tick=frame
		start_dir=direction

func release_at(p:Vector2):
	dragging=false
	var id=down
	down=""
	if id=="drag":
		if touch_origin.distance_to(p)<5:operate("play")
	elif id!="" and id==folio.pick(p,self):
		operate(id)
	point(p)

func cancel_pointer():
	dragging=false
	down=""
	last_cursor=-1
	hover=""

func _input(e:InputEvent):
	if e is InputEventKey and e.pressed:
		var k=e.keycode
		if e.echo and k not in [KEY_PERIOD,KEY_COMMA,KEY_LEFT,KEY_RIGHT]:return
		if k in FACE_KEYS:operate("dir"+str(FACE_KEYS.find(k)))
		elif KEYS.has(k):operate(KEYS[k])
		else:return
	elif e is InputEventMouseMotion:
		point(e.position)
		return
	elif e is InputEventMouseButton:
		if e.button_index==MOUSE_BUTTON_LEFT:
			if e.pressed:press(e.position)
			else:release_at(e.position)
		elif e.button_index==MOUSE_BUTTON_WHEEL_UP and e.pressed:operate("right")
		elif e.button_index==MOUSE_BUTTON_WHEEL_DOWN and e.pressed:operate("left")
		else:return
	else:return
	get_viewport().set_input_as_handled()

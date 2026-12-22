extends Node2D
## Observation space only. No game rules, inventory, save access, or online calls.
const Pages=preload("Wild/pages.gd")
const Display=preload("Wild/panel.gd")
const Trim=preload("ui/grid_shadows.gdshader")
const COMPARE=4
const GROUNDS=[preload("res://dunes/field/Valley.png"),preload("res://dunes/field/Jade.webp"),preload("res://dunes/field/grove.webp")]
const MAPS=["草地","翡翠の谷","巨樹の森床"]
# Integer sampling clock. Every authored duration (including 96 samples
# per four seconds) and all 4 pivot poses divide into exact whole ticks.
const TICKS=48000
const PIVOT_STEP=4320
const FIELD=0
const TABLE=1
const CLOSE=2
const TOUR=3
const STAND=0
const IDLE=1
const MOVE=2
const SIGNATURE=3
const START=[Vector2(340,337),Vector2(724,272),Vector2(948,438)]
const ORIGINAL=[3,5,3]
const JADE=[Vector2(246,259),Vector2(898,225),Vector2(915,406)]
const GROVE=[Vector2(214,364),Vector2(590,455),Vector2(1028,388)]
const WILD=[START,JADE,GROVE]
# Side and diagonal poses need extra room, rear and front retain a
# smaller footprint. All directions share guides and anchors.
const EDGES=[90,218,367,524,682,810,959,1116,1274]
const COLUMNS=[154,289,440,598,746,888,1043,1200]
const ROWS=[212,369,529]
class Ink extends Node2D:
	var callback:Callable
	func _draw():callback.call(self)


var bank
var panel=Display.new()
var backdrop:Ink
var shade_layer:Ink
var dust_layer:Ink
var figures:Ink
var illustrations:Ink
var hud:Ink
var things:Array=[]
var target:=-1
var where:=TABLE
var clip:=STAND
var face:=-1
var field:=0
var seconds:=0.
var still:=false
var shadows:=true
var dust:=true
var ui_off:=false
var guide:=false
var pixel_zoom:=false
var slow:=false
var pointer:=Vector2(-99,-99)
var tag_frames:=[]
var selected:={}
var step_hold:=-1
var show_names:=false
var scene_clock:=0.
var count_frames:=0
var fps:=0
var actions:=0

func layer(label:String,fn:Callable,smooth:bool)->Ink:
	var obj=Ink.new()
	obj.name=label
	obj.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR if smooth else CanvasItem.TEXTURE_FILTER_NEAREST
	obj.callback=fn
	add_child(obj)
	return obj

func _ready():
	Engine.max_fps=60
	bank=Pages.new()
	if bank.count!=1560 or not bank.has_atlas or not bank.errors.is_empty():
		push_error("The B artwork is incomplete. Check the four files in "+bank.root)
	backdrop=layer("Ground",paint_floor,true)
	shade_layer=layer("Projected shadows",paint_shades,true)
	var shader=ShaderMaterial.new()
	shader.shader=Trim
	shade_layer.material=shader
	dust_layer=layer("Detached dust",paint_dust,false)
	figures=layer("Native sprites",paint_figures,false)
	illustrations=layer("Illustrations",paint_books,true)
	hud=layer("Controls",paint_buttons,true)
	pointer=get_viewport().get_mouse_position()
	panel.init(self)
	resample()
	print("Sand B • 8 directions • ",bank.count," pairs • 1280 × 720")

func _exit_tree():
	bank.close()
	panel.s=null
func paint_floor(c):
	if where==FIELD:c.draw_texture_rect(GROUNDS[field],Rect2(0,0,1280,720),false)
	elif where==TABLE:panel.paper(c)
	else:panel.easel(c)
func paint_shades(c):
	if shadows:
		for a in things:bank.draw_actor(c,a,true,a.hd)
func paint_dust(c):
	if dust and where==FIELD:
		for a in things:bank.draw_sand(c,a)
func paint_figures(c):
	for a in things:
		if not a.hd:bank.draw_actor(c,a,false,false)
func paint_books(c):
	for a in things:
		if a.hd:bank.draw_actor(c,a,false,true)
func paint_buttons(c):panel.paint(c)

func _process(dt):
	scene_clock+=dt
	count_frames+=1
	if scene_clock>=.5:
		if not guide:fps=roundi(count_frames/scene_clock)
		scene_clock=0.;count_frames=0
	if not still and not guide and (method()!=STAND):
		if method()==SIGNATURE and seconds>end_time()+.5:return
		seconds+=dt*(.4 if slow else 1.)
		resample()

func end_time()->float:
	if target<0 or where==TABLE:
		return maxf(bank.period(0,clip),maxf(bank.period(1,clip),bank.period(2,clip)))
	return bank.period(current(),clip)
func direction(unit:int)->int:
	return ORIGINAL[unit] if face<0 else face
func current()->int:return maxi(target,0)
func method()->int:return 4 if where==TOUR else clip

func sample(unit:int,move:int,d:int,in_field:bool)->Dictionary:
	var n:=0
	var at:=0.
	var dt:=0.
	var n0:int=Pages.CELL_COUNT[move]
	var t:=roundi(seconds*TICKS)
	var period:float=bank.period(unit,move)
	var ang:=d
	var dist:=0.
	var moving=false
	if period>0.:
		var sec:=roundi(period*TICKS/n0)
		var length:=sec*n0
		var local:=posmod(t,length)
		if move==SIGNATURE:
			local=clampi(t,0,length-1)
			dt=maxi(0,t-local)/float(TICKS)
		elif move==MOVE and in_field and step_hold<0:
			# Four complete strides per traverse. Stop and turn on the spot,
			# with no instantaneous return to the starting point.
			var half:=4*length+4*PIVOT_STEP
			var time:=posmod(t+2*length,2*half)
			var back:=time>=half
			time=time%half
			if back:ang=posmod(d+4,8)
			if time>=4*length:
				var s:=clampi(floori((time-4*length)/float(PIVOT_STEP))+1,1,4)
				ang=posmod(ang+s,8)
				dist=float(bank.data[unit].stride)*(2. if not back else -2.)
				move=STAND
			else:
				local=time%length
				dist=(floori(time/float(length))-2.)*float(bank.data[unit].stride)
				moving=true
		if move!=STAND:
			n=clampi(floori(local/float(sec)),0,n0-1)
			dt+=(local-n*sec)/float(TICKS)
			if step_hold>=0 and move==method():n=posmod(step_hold,n0);dt=0.
			at=bank.advance(unit,move,n)
		if moving:dist=(dist+at)*(-1. if ang!=d else 1.)
		elif move!=STAND:dist=at
	return {"i":unit,"d":ang,"m":move,"n":n,"travel":dist,"after":dt,"heading":d}

func place(a:Dictionary,p:Vector2,w:float,hi:bool,progress:bool):
	var shift:=Vector2.ZERO
	if progress:shift=Pages.ground(0.,-a.travel,a.heading)*(w/896.)
	var b=a.duplicate()
	b.width=w;b.hd=hi;b.p=p+shift
	if not hi:b.p=b.p.round()
	things.append(b)
	return b

func center_action(i:int,w:float,a:Dictionary)->Vector2:
	if a.m!=SIGNATURE:return Vector2.ZERO
	return Pages.ground(0.,float(bank.data[i].dist[clip][-1])*.5,a.heading)*(w/896.)

func resample():
	shade_layer.material.set_shader_parameter("table",where==TABLE)
	things.clear()
	tag_frames.clear()
	var origin=current()
	if where==FIELD:
		for i in 3:
			var is_out=target!=-1 and i!=target
			var a=sample(i,IDLE if is_out else clip,ORIGINAL[i] if is_out else direction(i),true)
			var unit=place(a,WILD[field][i],bank.data[i].tile,false,true)
			tag_frames.append(unit)
			if i==origin:selected=unit
		things.sort_custom(func(p,q):return p.p.y<q.p.y)
	elif where==TABLE:
		for i in 3:
			var a=sample(i,clip,0,false)
			for d in 8:
				a.d=d;a.heading=d
				var b=place(a,Vector2(COLUMNS[d],ROWS[i]),bank.data[i].tile,false,false)
				if i==origin and d==direction(i):selected=b
	elif where==COMPARE:
		var i=origin
		for col in 3:
			var d=posmod(direction(i)+col-1,8)
			var a=sample(i,clip,d,false)
			var center=Vector2(217+col*416,[307,310,298][i])
			var native=Vector2(center.x,[526,523,521][i])
			var z:float=bank.data[i].tile
			var w:float=z*(1.58 if clip==SIGNATURE else 1.77)
			var b=place(a,center+center_action(i,w,a),w,true,clip==SIGNATURE)
			place(a,native+center_action(i,z,a),z,false,clip==SIGNATURE)
			if col==1:selected=b
	elif target<0:
		for i in 3:
			var a=sample(i,method(),direction(i),false)
			var z:float=bank.data[i].tile
			var w:float=z*(2.22 if clip==SIGNATURE and where!=TOUR else 2.47)
			var mid=Vector2(211+414*i,383)
			var b=place(a,mid+center_action(i,w,a),w,true,clip==SIGNATURE and where!=TOUR)
			if i==origin:selected=b
	else:
		var i=origin
		var a=sample(i,method(),direction(i),false)
		var w:=516. if where==TOUR else (450. if clip==SIGNATURE else 500.)
		if pixel_zoom and where==CLOSE:w=bank.data[i].tile*3.
		var hero=Vector2(364,[403,423,389][i])+center_action(i,w,a)
		selected=place(a,hero,w,not pixel_zoom or where==TOUR,where==CLOSE and clip==SIGNATURE)
		var probe=a.duplicate()
		if where==TOUR:
			probe.m=STAND;probe.n=0;probe.d=posmod(roundi(a.n/12.),8)
		var z:float=bank.data[i].tile
		var base=Vector2(989,429)+center_action(i,z,probe)
		place(probe,base,z,false,where==CLOSE and clip==SIGNATURE)
	shade_layer.queue_redraw()
	dust_layer.queue_redraw()
	figures.queue_redraw()
	illustrations.queue_redraw()
	hud.queue_redraw()

func zero():
	seconds=0.;step_hold=-1

func set_facing(d:int):
	face=posmod(d,8)
	if where==FIELD and clip==MOVE:
		# Manual direction takes precedence over the return leg. Keep the
		# selected local stride pose and start the new path at its centre.
		seconds=float(selected.n)*bank.period(current(),MOVE)/16.
		step_hold=-1

func indicated()->int:
	if where==TOUR:return posmod(roundi(selected.n/12.),8)
	if where==FIELD and clip==MOVE:
		if target<0:
			for u in things:
				if u.d!=selected.d:return -1
		return selected.d
	return face

func request(lane:int):
	if lane==where:return
	if lane!=TOUR and where!=TOUR:
		if step_hold>=0 and lane==FIELD:still=true
		if lane==FIELD and where!=FIELD and clip==MOVE:
			seconds=float(int(selected.get("n",0)))*bank.period(current(),MOVE)/16.
			step_hold=-1
		elif lane!=FIELD and where==FIELD and clip==MOVE:
			if face>=0 or selected.d!=direction(current()):face=selected.d
			if still and selected.m==STAND:
				clip=STAND
				zero()
			elif still:step_hold=selected.n
			else:seconds=float(selected.n)*bank.period(current(),MOVE)/16.
	else:
		zero();still=false
	where=lane
	if lane==COMPARE and target<0:target=0
	if lane!=CLOSE:pixel_zoom=false

func act(code:int):
	if guide:
		if code in [KEY_ESCAPE,KEY_SLASH,KEY_QUESTION,KEY_H]:guide=false
		hud.queue_redraw()
		return
	actions+=1
	match code:
		KEY_0:
			if where==COMPARE:where=CLOSE
			target=-1;face=-1;pixel_zoom=false
			zero()
		KEY_1,KEY_2,KEY_3:
			target=code-KEY_1
			if not still:zero()
		KEY_F:request(FIELD)
		KEY_G:request(TABLE)
		KEY_Z:request(CLOSE)
		KEY_R:request(TOUR)
		KEY_V:request(COMPARE)
		KEY_M:
			if where!=FIELD:request(FIELD)
			else:field=posmod(field+1,GROUNDS.size())
		KEY_Q,KEY_W,KEY_E,KEY_P:
			if where==TOUR:where=CLOSE
			clip={KEY_Q:IDLE,KEY_W:MOVE,KEY_E:SIGNATURE,KEY_P:STAND}[code]
			zero();still=false
		KEY_H:ui_off=not ui_off
		KEY_N:show_names=not show_names
		KEY_S:shadows=not shadows
		KEY_D:dust=not dust
		KEY_T:slow=not slow
		KEY_X:
			if where!=CLOSE:request(CLOSE)
			if target<0:target=0
			pixel_zoom=not pixel_zoom
		KEY_SPACE:
			if still and step_hold>=0:
				var m=method()
				seconds=float(step_hold)*bank.period(current(),m)/Pages.CELL_COUNT[m]
				step_hold=-1
			if method()==SIGNATURE and seconds>=end_time():
				zero();still=false
			else:still=not still
		KEY_LEFT,KEY_RIGHT:
			var signum=1 if code==KEY_RIGHT else -1
			if where==TOUR:
				step_hold=posmod(int(round(selected.n/12.0))+signum,8)*12;still=true
			else:
				set_facing(selected.d+signum)
		KEY_COMMA,KEY_PERIOD:step(1 if code==KEY_PERIOD else -1)
		KEY_ESCAPE:
			if ui_off:ui_off=false
			elif where!=TABLE:request(TABLE)
			else:target=-1;face=-1;clip=STAND;zero();still=false
		KEY_SLASH,KEY_QUESTION:guide=true;ui_off=false
		_:
			if code>=7000 and code<7008:
				set_facing(code-7000)
				if where==TOUR:step_hold=face*12;still=true
			else:return
	backdrop.queue_redraw()
	resample()

func step(delta:int):
	var m=method()
	if m==MOVE and where==FIELD:
		# Walk 64 cells then pivot 4 cells. Use an integer index on the
		# relevant half of the path so reversing across a pivot is exact.
		var tick:=roundi(seconds*TICKS)
		var span:=roundi(bank.period(current(),MOVE)*TICKS)
		var stride_cell:=roundi(span/16.)
		var half:=4*span+4*PIVOT_STEP
		var u:=posmod(tick+2*span,half)
		var j:=floori(u/float(stride_cell)) if u<4*span else 64+floori((u-4*span)/float(PIVOT_STEP))
		var next:=posmod(j+delta,68)
		var to:=next*stride_cell if next<64 else 4*span+(next-64)*PIVOT_STEP
		if next==0 and delta>0:to+=half
		elif next==67 and delta<0:to-=half
		seconds=(tick-u+to)/float(TICKS)
		still=true
		return
	step_hold=posmod(int(selected.get("n",0))+delta,Pages.CELL_COUNT[m])
	still=true

func _unhandled_input(e):
	if e is InputEventKey and e.pressed and not e.echo:
		act(e.keycode)
	elif e is InputEventMouseMotion:
		pointer=e.position
		if not ui_off:hud.queue_redraw()
	elif (e is InputEventMouseButton and e.pressed and e.button_index==MOUSE_BUTTON_LEFT) or (e is InputEventScreenTouch and e.pressed):
		pointer=e.position
		if ui_off:
			act(KEY_H)
			return
		var k:int=panel.hit(pointer)
		if k>=0:
			act(k)
			return
		if guide:return
		if where==TABLE:
			var row:=clampi(roundi((pointer.y-174.)/157.),0,2)
			var col:=0
			while col<7 and pointer.x>=EDGES[col+1]:col+=1
			if pointer.x<EDGES[0]:act(KEY_1+row)
			elif pointer.y<100:act(7000+col)
			else:
				face=col;target=row;request(COMPARE);resample();backdrop.queue_redraw()
		elif where==COMPARE:
			act(7000+posmod(direction(current())+clampi(roundi((pointer.x-217)/416.),0,2)-1,8))
		elif where in [CLOSE,TOUR] and target<0:act(KEY_1+clampi(roundi((pointer.x-211)/414.),0,2))

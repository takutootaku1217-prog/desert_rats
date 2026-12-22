extends RefCounted
## Sprite sheets are read-only catalogue material: the five approved 128px
## turnarounds, the 96px field pair and the side-on seated Momo action.
const R=preload("res://minamo/map/residents.gd")
const Figure=preload("res://minamo/terrace/figure.gdshader")
const Receiver=preload("res://minamo/terrace/receiver.gdshader")
const NAMES=["黄色目","ピコル","パンチ","キャリーボット","エコボット","ネズ吉","ニコ","モモ"]
const UNITS=[.01786,.01585,.01837,.01943,.01691,.03062,.03135,.0343]
const TEMPO=[.67,.71,.78,1.12,.69,1.06,1.08,.8]
const EXTRA=["res://minamo/nezu_all/d_full.json","res://minamo/scenes/crew_motion/art/goggles.json"]
const PINK=preload("res://minamo/assets/crew_side/pink.png")
var kind:=0
var pilot:=false
var pos:=Vector2.ZERO
var old:=Vector2.ZERO
var height:=0.
var facing:=4
var index:=0
var mode:=0
var cycle:=0.
var stride:=1.
var idle_t:=0.
var standby:=0.
var bustling:=0.
var itinerary:=PackedVector2Array()
var destination:=0
var leg:=PackedVector2Array()
var head:=0
var over:=false
var routes
var label=""
var lit:=Vector4(1.,1.,0.,1.)
var shade:=Node2D.new()
var body:=Node2D.new()
var current_lens:=Vector3.ZERO
var foyer:=Vector2.ZERO
var entered:=false
var shared
var extras:Array=[]
var sprites:Dictionary={}
var step_wait:=0.
var pace:=1.0
var to:=Vector2.ZERO
var soles:=false
var count_frames:=0
var fade=1.
var last_mark:=-1
var action_elapsed=0.
var courtesy=0.
var source={}
var both:Array[ShaderMaterial]=[]
var sort_order=0
var size:float:
	get:return UNITS[kind]
var footprint:=Vector2.ZERO
var sunlight:Image
var measure:Texture2D

func _init(which:int,hero:bool,nav,stock,mask:Texture2D,solar:Image):
	kind=which
	pilot=hero
	routes=nav
	shared=stock
	sunlight=solar
	measure=mask
	for i in 2:
		var record=JSON.parse_string(FileAccess.get_file_as_string(EXTRA[i]))
		extras.append(record)
		for tag in ["walk","idle"]:
			var path=record.actions[tag].texture
			sprites[path]=load(path)
	for node in [body,shade]:
		node.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		var mat=ShaderMaterial.new()
		mat.shader=Receiver if node==shade else Figure
		mat.set_shader_parameter("measure",measure)
		mat.set_shader_parameter("pilot",pilot)
		node.material=mat
		both.append(mat)
	body.draw.connect(render.bind(false))
	shade.draw.connect(render.bind(true))
	identify(which)

func identify(id:int):
	kind=id
	mode=0
	index=0
	cycle=0.
	idle_t=0.
	last_mark=-1
	if kind<=4:stride=R.DIMS[kind]*R.WIDTH[kind]*size/896.
	elif kind<=6:
		source=extras[kind-5]
		stride=source.stride_px*size
	else:stride=1.
	both[0].set_shader_parameter("length_m",1.31 if kind!=7 else 1.04)
	both[0].set_shader_parameter("clearance",.065 if kind==7 else .0)
	var k=size*R.DIMS[kind]*1472./(192.*896.) if kind<5 else size
	var dims=Vector4(144.,80.,R.SHADOW.x,R.SHADOW.y) if kind<5 else (Vector4(96,96,48,66) if kind<7 else Vector4(64,48,32,44))
	both[1].set_shader_parameter("silhouette",kind>=5)
	both[1].set_shader_parameter("tile",dims)
	both[1].set_shader_parameter("unit_length",k)
	both[1].set_shader_parameter("contact_span",sole_span())
	redraw()

func redraw():
	body.queue_redraw();shade.queue_redraw()

func place(p:Vector2,face:=4):
	facing=face
	pos=p;old=p
	mode=0;index=0;standby=0.;bustling=0.
	bypass=Vector2(-1000.,-1000.)
	cycle=0.
	courtesy=0.;yielding=false;drift=Vector2.ZERO
	stop()
	weld()
	redraw()

func weld():
	height=routes.altitude(pos)
	footprint=routes.support(pos,height)
	var uv=(pos+Vector2(36,36))/72.*Vector2(sunlight.get_size())-Vector2(.5,.5)
	var m=Vector2i(uv)
	var f=uv-Vector2(m)
	var a=sunlight.get_pixelv(m).lerp(sunlight.get_pixelv(m+Vector2i.RIGHT),f.x)
	var b=sunlight.get_pixelv(m+Vector2i.DOWN).lerp(sunlight.get_pixelv(m+Vector2i.ONE),f.x)
	var c=a.lerp(b,f.y)
	lit=Vector4(c.r,c.g,c.b,clampf((c.a-.0625)/.9375,0.,1.))
	var v=Vector3(footprint.x,footprint.y,height)
	both[0].set_shader_parameter("foot",v)
	v.z=(pos.y*routes.K-footprint.y)/routes.H
	both[1].set_shader_parameter("foot",v)
	for mat in both:mat.set_shader_parameter("light",lit)
	var o=roundi(1600.+pos.y*30+height*10)
	body.z_index=clampi(o,300,3544)
	shade.z_index=50
	redraw()

func display(lens:Vector3,hour:Vector2,cover:float,original:bool,shadows:bool,entry:=Vector2.ZERO):
	if foyer!=entry:
		foyer=entry
		both[0].set_shader_parameter("foyer",entry)
	var update_lens=current_lens!=lens
	current_lens=lens
	for mat in both:
		if update_lens:mat.set_shader_parameter("lens",lens)
		mat.set_shader_parameter("hour",hour)
		if mat==both[0]:mat.set_shader_parameter("original",original)
		mat.set_shader_parameter("aperture",cover)
		mat.set_shader_parameter("fade",fade)
	shade.visible=shadows

# The source artwork fixes stride in pixels. Preserve each foot's span while
# keeping all poses visible at 60 Hz, even at the faster travelling pace.
func metres_per_second(fast:bool)->float:
	var steps=16 if kind==0 else 24
	return stride*(49.5 if fast else 30.0)/steps

func left()->int:
	return leg.size()-head
func stop():
	bypass=Vector2(-1000.,-1000.)
	leg.clear()
	head=0
	if mode==1:mode=0;index=0
func plan(x:Vector2)->bool:
	var way=routes.route(pos,x)
	if way.is_empty():return false
	bypass=Vector2(-1000.,-1000.)
	leg=way
	head=0
	return true

func follow(dt:float,speed:float)->Vector2:
	# Distance, and thus gait, is independent of frame time / screen projection.
	var len_max=dt*speed
	var v:=pos
	while left()>0 and len_max>.00001:
		var point=leg[head]
		var d=point.distance_to(v)
		var next=v.move_toward(point,len_max)
		if not routes.clear(v,next):
			if not plan(leg[-1]):
				stop()
			break
		# Crossing an A* joint twice in one tick is valid only if the
		# direct chord from this frame's visible start also clears the wall.
		if v!=pos and not routes.clear(pos,next):break
		v=next
		if d<=len_max+.00001:
			v=point
			head+=1
		len_max-=d
	return v-pos

func progress(m:Vector2,dt:float,act:=false):
	var previous=mode
	var frame0=index
	var was=facing
	if m.length_squared()>.00000004:
		old=pos
		pos+=m
		mode=1
		idle_t=0.
		var turn=posmod(roundi((m.angle()+PI*.5)/(PI*.25)),8)
		if turn==facing or pilot or step_wait<=0 or posmod(facing-turn,8)==4:
			if facing!=turn:step_wait=.102
			facing=turn
		step_wait=maxf(0.,step_wait-dt)
		cycle=fposmod(cycle+m.length()/stride,1.)
		weld()
	elif act and kind<5:
		mode=2
		if previous!=2:action_elapsed=0.
		action_elapsed+=dt
	else:
		mode=0
		idle_t+=dt
	if kind<5:
		index=0 if mode==0 else (floori(cycle*16.)%16 if mode==1 else clampi(floori(32*action_elapsed/R.TASK[kind]),0,31))
	elif kind<7:
		var action=source.actions.walk if mode==1 else source.actions.idle
		var length1=action.timeline.size()
		var i=posmod(floori(cycle*length1) if mode==1 else floori(idle_t*action.fps),length1)
		index=action.timeline[i]
	else:index=posmod(floori(idle_t*6.),8)
	if previous!=mode or frame0!=index or facing!=was:redraw()

const HORIZON:=1.88
var yielding:=false
var drift:=Vector2.ZERO
var last_hi:=Vector2.ZERO

# Moving through a turn is more common than moving in a straight line. Look
# ahead along the actual waypoints of the pilot, with a stationary tail at
# the destination. Manual input predicts a shorter chord on the street.
func sight_line(dt:float)->PackedVector3Array:
	var out=PackedVector3Array([Vector3(pos.x,pos.y,0.)])
	var vel=(pos-old)/maxf(.001,dt) if mode==1 else Vector2.ZERO
	var v:=pos
	var t=0.
	if vel.length_squared()>.001:
		if left():
			var speed=vel.length()
			for j in range(head,leg.size()):
				var end=leg[j]
				var take=v.distance_to(end)/speed
				if t+take>=HORIZON:
					v=v.move_toward(end,speed*(HORIZON-t))
					t=HORIZON
				else:
					v=end
					t+=take
				out.append(Vector3(v.x,v.y,t))
				if t>=HORIZON:return out
		else:
			t=1.37
			v=routes.step_safe(pos,vel*t)
			out.append(Vector3(v.x,v.y,t))
	out.append(Vector3(v.x,v.y,HORIZON))
	return out

# Squared separation of two swept paths at closest approach. This is a
# relative-velocity problem: two people may cross the same line at safe times.
func separation(velocity:Vector2,bends:PackedVector3Array)->float:
	var q=pos-Vector2(bends[0].x,bends[0].y)
	var best=q.length_squared()
	for i in range(1,bends.size()):
		var b=bends[i]
		var r=pos+velocity*b.z-Vector2(b.x,b.y)
		var d=r-q
		var at=clampf(-q.dot(d)/maxf(d.length_squared(),.000001),0.,1.)
		best=minf(best,(q+d*at).length_squared())
		q=r
	return best

func end_yield():
	if yielding and left() and not routes.clear(pos,leg[head]):
		if not plan(leg[-1]):stop()
	yielding=false
	drift=Vector2.ZERO
	courtesy=0.

var bypass:=Vector2(-1000.,-1000.)
func pass_waiting(v,dt:float)->bool:
	if yielding:end_yield()
	var room=1.04 if kind in [3,4] else .847
	var d=pos.distance_to(v.pos)
	# A visitor can appear here all at once when leaving a facility. Step
	# out of a close overlap before plotting a route from an open cell.
	if d<room*.84:
		var best=d
		var go=Vector2.ZERO
		for j in 16:
			var dir=Vector2.from_angle(j*TAU/16.)
			var border=pos+dir*.24
			var score=border.distance_to(v.pos)
			if score>best and routes.clear(pos,border):
				go=dir
				best=score
		if not go.is_zero_approx():
			# This short motion stays continuous and keeps the same gait.
			yielding=true
			bypass=routes.NONE
			progress(go*maxf(.8,stride*pace/TEMPO[kind])*dt,dt)
			return true
	if not left() or standby>0. or bypass.distance_squared_to(v.pos)<.002:return false
	var q=Geometry2D.get_closest_point_to_segment(v.pos,pos,leg[head])
	if q.distance_to(v.pos)>room+.045:return false
	if leg[-1].distance_to(v.pos)>room*.87:
		for radius in [room+.115,room*.86]:
			var alternate=routes.around(pos,leg[-1],v.pos,radius)
			if not alternate.is_empty():
				leg=alternate
				head=0
				bypass=v.pos
				return false
	# If only a loading spot is blocked, leave it for the next circuit.
	stop()
	standby=.42
	bustling=0.
	progress(Vector2.ZERO,dt)
	return true

func oncoming(v,dt:float)->bool:
	if v==null or pos.distance_squared_to(v.pos)>20.25 or absf(v.height-height)>2.20:
		if yielding:end_yield()
		return false
	if v.mode!=1:return pass_waiting(v,dt)
	var clocked=(v.pos-v.old).normalized()
	var closing=pos.distance_to(v.pos)
	courtesy=maxf(0.,courtesy-dt)
	if yielding and courtesy>0. and last_hi.distance_squared_to(clocked)<.106 and closing>.88 and routes.clear(pos,pos+drift*dt):
		progress(drift*dt,dt)
		return true
	var active=standby<=0. and left()>0
	var along=pos.direction_to(leg[head]) if active else Vector2.ZERO
	var speed=stride*pace/TEMPO[kind]
	var bends=v.sight_line(dt)
	var space=1.13 if kind in [3,4] else .93
	var gap=sqrt(separation(along*speed,bends))
	# Immediate neighbours already separating can carry on with their jobs.
	var hi=Vector2(bends[1].x,bends[1].y)
	var away=(pos-v.pos)/maxf(closing,.001)
	var turnaway=away.dot(along*speed-clocked)
	if gap>=space or (closing>space*.78 and gap>=closing-.023 and turnaway>.14):
		if yielding:end_yield()
		return false
	var rate=maxf(.80,speed)
	var prior=(pos-old).normalized() if mode==1 else Vector2.ZERO
	var best=-1000.
	var go=Vector2.ZERO
	var earliest=v.pos.lerp(hi,minf(1.,.38/maxf(.001,bends[1].z)))
	for j in range(-1,16):
		var dir=Vector2.ZERO if j<0 else Vector2.from_angle(j*TAU/16.)
		var trial=dir*rate
		var clearance=sqrt(separation(trial,bends))
		var x=minf(space,clearance)
		var margin=(pos+trial*.38).distance_to(earliest)
		# Prefer a single steady sidestep or a brief pause. Preserve stride
		# phase even when walking tangentially on the stair landing.
		var cost=x*7.+dir.dot(along)*.57+dir.dot(prior)*.23
		if clearance<space*.79:cost-=5.*(space*.79-clearance)
		if closing<space*1.38:cost+=minf(space+.16,margin)*1.74
		if j<0:cost+=.27 if active else .88
		if cost<=best:continue
		if j>=0:
			var project=pos+trial*.33
			if not routes.clear(pos,project):continue
			if active and not routes.clear(project,leg[head]):cost-=.79
			if cost<=best:continue
		best=cost
		go=trial
	yielding=true
	drift=go
	last_hi=clocked
	courtesy=.224
	if standby>0.:
		standby=maxf(0.,standby-dt)
		if not go.is_zero_approx():bustling=0.
	progress(go*dt,dt)
	return true

func next_errand(dt:float,v=null):
	if kind==7 or itinerary.size()<2:progress(Vector2.ZERO,dt);return
	if oncoming(v,dt):return
	if standby>0.:
		standby=maxf(0.,standby-dt)
		bustling=maxf(0.,bustling-dt)
		progress(Vector2.ZERO,dt,bustling>.0)
		return
	if not left():
		destination=posmod(destination+1,itinerary.size())
		if not plan(itinerary[destination]):
			standby=.52
			progress(Vector2.ZERO,dt)
			return
	var delta=follow(dt,stride*pace/TEMPO[kind])
	progress(delta,dt)
	if not left():
		var work=kind<5 and destination%2==0
		bustling=R.TASK[kind] if work else 0.
		standby=bustling+1.64+fmod(.327*kind+destination*.8,1.16)

func bodyrect()->Rect2:
	var dims=Vector2(53,92) if kind<5 else Vector2(36,53)
	if kind in [2,3,4]:dims.x=82.
	if kind==7:dims=Vector2(30,39)
	dims*=size
	return Rect2(footprint-Vector2(dims.x*.5,dims.y-.128),dims)

func sole_span()->Vector2:
	return Vector2(1.22,.33)*(1.28 if kind in [3,4] else 1.)

func render(below:bool,lake_pass=null):
	var node=shade if below else body
	var pt=footprint
	var contact=sole_span()
	var frame:Vector2
	var actor:Texture2D
	var anchor:Vector2
	var size0:Vector2
	var tint=Color.WHITE
	if kind<5:
		var page=0 if mode==0 else (1 if mode==1 else 2+int(index/16))
		frame=Vector2(facing,0) if mode==0 else Vector2(posmod(index,16),facing)
		size0=Vector2(144,80) if below else Vector2(128,128)
		anchor=R.SHADOW if below else R.ANCHOR
		actor=shared.texture(kind,page,below)
		if below:tint=Color(1.,1.,1.,.78)
	else:
		var row=posmod(4-facing,8)
		frame=Vector2(index,row if kind!=7 else 14)
		size0=Vector2(96,96) if kind!=7 else Vector2(64,48)
		anchor=Vector2(48.,66.) if kind!=7 else Vector2(32.,44.)
		actor=PINK if kind==7 else sprites[source.actions.walk.texture if mode==1 else source.actions.idle.texture]
		if below:tint=Color(.173,.082,.144,.40)
	if lake_pass!=null:
		lake_pass.paint(actor,below,frame,size0,anchor)
		return
	if not below:
		node.draw_texture_rect_region(actor,Rect2(pt-anchor*size,size0*size),Rect2(frame*size0,size0),tint)
		return
	# Cast quad is padded for a receiver up to 0.69 m from the calibration
	# plane. The material reads the projected sheet without copying its pose.
	var pad=Vector2(.43,.75)
	both[1].set_shader_parameter("first_texel",frame*size0)
	node.draw_texture_rect(shared.spot,Rect2(pt-contact*.5-pad,contact+2*pad),false,Color(1.,1.,1.,.65 if kind!=7 else .37))
	node.draw_texture_rect(actor,Rect2(pt-Vector2(1.74,1.55),Vector2(4.42,3.53)),false,tint)

extends "res://Code/Vapour.gd"

## One clock, one pose index, one pair of gold lenses. Stage I remains usable
## as its original class. Stage II reuses the original sampling implementation
## and branches only after atlas and socket selection.
const Pig=preload("res://Code/Flow/Pigment.gd")
const Particles=preload("res://Code/Flow/Shed.gdshader")
const Core=preload("res://Code/Flow/Heart.gdshader")
const Roll=preload("res://Code/Flow/Spiral.gdshader")
const PREVIOUS=0
const EMITTER_MODE=1
const INK_MODE=2
const COMBINED=3
const HEART=1
const CROWN=2
const MANTLE=4
const WAKE=8
const SIGHT=16
const AIRBORNE=32
const CAST=64
const COMPLETE=127
const FLOW=1
const DISTORT=2
const DISSOLVE=4
const FLEX=8
const DETACH=16
const ALL_FX=31
const LABELS=["本体","頭頂","胴の渦","尾の煙","金の目","離煙","地面の影"]
const TAGS=["改良前","A  粒子主体","B  シェーダー主体","C  複合"]
const PHASES=["両方","煙 A","煙 B","色分け"]
var mode:=COMBINED
var deck
var chamber:Node2D
var heart:MeshInstance2D
var fronds:Array[MeshInstance2D]=[]
var binds:=["",""]
var ages:=PackedVector4Array()
var params:=PackedVector4Array()
var amp:=PackedFloat32Array()
var offsets:=[0.,0.,0.]
var last_tip:=-1
var warm_edge:=-1
var peak_alpha:=0.
var turn_pack=PackedVector4Array()
var sets:=Vector4.ONE
var at:=Vector2.ZERO
var internal:=Vector4()
var timing:=Vector4()
var head:=Vector4()
var wing_counts:=0
var basic:Dictionary={}
var chosen:=ALL_FX

func _init(atlas,flow,variant:int=COMBINED,number:int=0):
	super(atlas,number)
	mode=variant
	deck=flow
	if variant==PREVIOUS:return
	tail.shader=Particles
	tail.set_shader_parameter("turbulence",AIR)
	turn_pack.resize(6)
	ages.resize(6)
	params.resize(3)
	amp.resize(3)
	if variant!=EMITTER_MODE:
		# Keep base material bindings and old geometry variables without
		# drawing a second copy of the body sprite.
		chamber=Node2D.new()
		chamber.visible=false
		add_child(chamber)
		surface.reparent(chamber,false)
		mat.shader=Core
		mat.set_shader_parameter("air",AIR)
		mat.set_shader_parameter("sectors",Pig.Labels)
		mat.set_shader_parameter("field",Pig.Routes)
		heart=MeshInstance2D.new()
		heart.material=mat
		heart.texture=AIR
		heart.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
		add_child(heart)
		move_child(heart,1)
		new_bank()


func new_bank():
	var cut:=MeshInstance2D.new()
	var m:=ShaderMaterial.new()
	m.shader=Roll
	m.set_shader_parameter("between",Pig.Span)
	m.set_shader_parameter("windmap",Pig.Routes)
	m.set_shader_parameter("air",AIR)
	m.set_shader_parameter("articulated",1. if mode==COMBINED else 0.)
	cut.material=m
	cut.texture=AIR
	cut.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	add_child(cut)
	move_child(cut,2+fronds.size())
	fronds.append(cut)

func release_plates():
	for i in fronds.size():
		fronds[i].visible=false
		fronds[i].material.set_shader_parameter("paint",null)
		binds[i]=""

func reset_cache():
	super.reset_cache()
	release_plates()

func grid(edge:float,cheap:bool=false):
	var size:=3 if cheap else (0 if edge<=118. else (1 if edge<=270. else 2))
	if warm_edge==size:return
	warm_edge=size
	var mesh:=mode==COMBINED
	heart.mesh=deck.patch([8,13,33,5][size] if mesh else 1,1)
	for stroke in fronds:
		stroke.mesh=deck.patch([4,5,14,3][size] if mesh else 1,6)

func update_clock(t:float,flags:int,pair:int,spec:Dictionary):
	peak_alpha=0.
	for i in 3:
		var times:=Pig.cycle(t,i,spec)
		var active:bool=(flags&(2<<i))!=0
		var size=0.
		for j in 2:
			var q:float=times[j]
			var env:=Pig.envelope(q,spec)
			var weight:float=env.z if active and (pair==0 or pair==3 or pair==1+j) else 0.
			weight*=float(spec.alpha)*[.98,.93,.94][i]
			ages[2*i+j]=Vector4(q,env.x,env.y,weight)
			peak_alpha=maxf(peak_alpha,weight)
			size+=weight*(sin(q*PI)*1.3-.38)
		params[i]=Pig.course(spec,i)
		offsets[i]=times.x
		amp[i]=size-.28

func bind_branch(which:int,d:int,gate:float,delta_angle:float,edge:float,spec:Dictionary,pair:int,medium:int):
	if which>=fronds.size():
		new_bank()
		fronds[which].mesh=fronds[0].mesh
	var patch=fronds[which]
	patch.visible=gate>.001 and peak_alpha>.001
	if not patch.visible:return
	var m:ShaderMaterial=patch.material
	var current:Dictionary=deck.get_page(d,edge>270.)
	if current.is_empty():
		patch.visible=false
		return
	if binds[which]!=current.slot:
		binds[which]=current.slot
		m.set_shader_parameter("extent",current.boxes)
		m.set_shader_parameter("tile",current.cells)
		m.set_shader_parameter("common_box",current.common)
		m.set_shader_parameter("paint",current.sheet)
	m.set_shader_parameter("lean",2. if warm_edge==3 else (1. if warm_edge==0 else 0.))
	m.set_shader_parameter("pulse",ages)
	m.set_shader_parameter("motion",params)
	m.set_shader_parameter("camera",Vector4(d,gate,sin(delta_angle),cos(delta_angle)))
	var eye:Vector2=deck.pose[d]
	var ch:Vector2=Vector2(head.x,head.y)
	if absf(delta_angle)>.0001:
		# Apply translation alone to a yawed representation. Otherwise the
		# crown would move with the eyes twice.
		ch=eye+Vector2(head.x,head.y)-at
	m.set_shader_parameter("hearth",Vector4(eye.x,eye.y,ch.x,ch.y))
	m.set_shader_parameter("force",internal)
	m.set_shader_parameter("pace",Vector4(timing.x,timing.z,timing.w,1.))
	m.set_shader_parameter("wind",Vector4(head.z,head.w,spec.inertia,spec.irregular))
	m.set_shader_parameter("style",Vector4(spec.edge,spec.emission,medium,1. if pair==3 else 0.))
	m.set_shader_parameter("knobs",sets)
	m.set_shader_parameter("lag",Vector3(spec.drag[0],spec.drag[1],spec.drag[2]))
	wing_counts+=1

func detach(dx:int,dy:int,k:float,pair:int):
	# The detached pieces are an independent layer, even when the volumes
	# are hidden. During turns, interpolate their own projected launch sites.
	if dx!=dy:
		for lane in 6:
			turn_pack[lane]=deck.release_points[dx][lane].lerp(deck.release_points[dy][lane],k)
		tail.set_shader_parameter("banks",turn_pack)
		last_tip=-1
	elif last_tip!=dx:
		last_tip=dx
		tail.set_shader_parameter("banks",deck.release_points[dx])
	tail.set_shader_parameter("socket",Vector2(head.x-PIN.x,head.y-PIN.y))
	tail.set_shader_parameter("clock_a",Vector3(ages[0].x,ages[2].x,ages[4].x))
	tail.set_shader_parameter("clock_b",Vector3(ages[1].x,ages[3].x,ages[5].x))
	tail.set_shader_parameter("extracts",Vector2(pair,float(pair==3)))

func place(t,_method:int,d:int,edge:float,options:Dictionary,layer:int=FULL):
	if mode==PREVIOUS:
		super.place(t,2,d,edge,options,layer)
		return
	var show:int=options.get("layers",COMPLETE)
	var pair:int=options.get("pair",0)
	chosen=options.get("techniques",ALL_FX)
	var med:int=options.medium
	var spec:Dictionary=options.get("profile",deck.settings[med])
	var lean:bool=options.get("lean",false) and mode==COMBINED
	var single:=mode==EMITTER_MODE
	if basic.is_empty():basic=options.duplicate()
	basic.medium=med
	basic.shadow=options.shadow and (show&CAST)!=0
	basic.eyes=options.eyes and (show&SIGHT)!=0
	basic.crowd=options.crowd
	basic.match=options.get("match",true)
	basic.grid=options.grid
	basic.lean=lean and not single
	basic.particles=options.particles and mode!=INK_MODE and (show&AIRBORNE)!=0 and (chosen&DETACH)!=0
	# Even a solitary particle pass sees the same clock and mesh pose.
	super.place(t,2,d,edge,basic,FULL)
	if not enabled:return
	var dx:int=cache0.d
	var dy:int=cache1.d if not cache1.is_empty() else dx
	head=mat.get_shader_parameter("anchor")
	timing=mat.get_shader_parameter("roll")
	var clock:float=options.get("clock",timing.x)
	timing.x=clock
	if not single or sparks.visible:update_clock(clock,show,pair,spec)
	if sparks.visible:
		detach(dx,dy,timing.y,pair)
		var total:=24 if single else int(spec.puffs)
		var reduction:=.34 if edge<119 else 1.
		if options.crowd>20:reduction*=.67
		if lean:reduction*=.45
		count=clampi(roundi(total*reduction),0,COUNT)
		sparks.multimesh.visible_instance_count=count
		tail.set_shader_parameter("physics",Vector4(used_profile.rate,spec.rise,used_profile.sway,spec.inertia))
		tail.set_shader_parameter("style",Vector4(med,(1. if single else .79)*recent_alpha*spec.density,spec.emission,[1.,.8,1.36,.48][med]*(1.36 if single else .84)))
	if single:
		# Same animated 3D heart. Particle-led study removes internal advection.
		mat.set_shader_parameter("method",0)
		surface.visible=(show&HEART)!=0
		return
	heart.visible=(show&HEART)!=0
	var left:String=cache0.tag
	var right:String=cache1.tag if not cache1.is_empty() else left
	internal=mat.get_shader_parameter("beat")
	at=deck.pose[dx].lerp(deck.pose[dy],timing.y)
	grid(edge,lean)
	sets=Vector4(float((chosen&FLOW)!=0),float((chosen&DISTORT)!=0)*float(spec.warp),float((chosen&DISSOLVE)!=0),float(mode==COMBINED and (chosen&FLEX)!=0))
	if heart.visible:
		var cell0:Vector4=mat.get_shader_parameter("cell0")
		var cell1:Vector4=mat.get_shader_parameter("cell1")
		var a:=Pig.zone(book.clips,left,dx,cell0)
		var b:=Pig.zone(book.clips,right,dy,cell1)
		mat.set_shader_parameter("areas",Vector4(a.x,a.y,b.x,b.y))
		mat.set_shader_parameter("center",Vector4(at.x,at.y,dx if timing.y<.5 else dy,sets.y))
		mat.set_shader_parameter("pressure",Vector4(amp[0],amp[1],amp[2],float(spec.swirl[1])))
		mat.set_shader_parameter("hearth",Vector4(sets.w,sets.z,sets.x,spec.alpha))
		mat.set_shader_parameter("drifting",Vector4(offsets[0],offsets[1],offsets[2],clock))
		mat.set_shader_parameter("parts",Vector3(float(bool(show&2)),float(bool(show&4)),float(bool(show&8))))
		if sets.x==0. or sets.y==0.:mat.set_shader_parameter("method",0)
		elif not lean:mat.set_shader_parameter("method",2)
	wing_counts=0
	if dx!=dy:
		var turn:=wrapf((dy-dx)*PI/4.,-PI,PI)
		bind_branch(0,dx,1.-timing.y,turn*timing.y,edge,spec,pair,med)
		bind_branch(1,dy,timing.y,turn*(timing.y-1.),edge,spec,pair,med)
	else:
		bind_branch(0,dx,1.,0.,edge,spec,pair,med)
		if fronds.size()>1:fronds[1].visible=false

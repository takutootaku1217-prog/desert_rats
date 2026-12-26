extends Node2D

## Self-contained display element. Child layers never alter gameplay bounds.
## All dimensions are fractions of one cell. Position is the floor pin.
const Atlas=preload("res://Code/Library.gd")
const Smoke=preload("res://Code/Smoke.gdshader")
const Ground=preload("res://Code/Shadow.gdshader")
const Wisps=preload("res://Code/Travellers.gdshader")
const Amber=preload("res://Art/Amber.png")
const Coil=preload("res://Art/Wisps.png")
const AIR=preload("res://Art/Flow.png")
const PIN=Atlas.PIN
const PX=Atlas.PIX
const COUNT=24
const FULL=0
const BODY=1
const GUIDE=2
const MOTION=3
const EMITTER=4
const EYES=5
const FLOOR=6
var book
var ground:Sprite2D
var surface:Sprite2D
var sparks:MultiMeshInstance2D
var gaze
var mat:ShaderMaterial
var under:ShaderMaterial
var tail:ShaderMaterial
var last_tag:String=""
var last_dir:=-1
var cache0:={}
var cache1:={}
var cache2:={}
var stamp:=-1
var phase:=0.
var count:=0
var used_profile:={}
var radius:=0.
var current_cell:Rect2
var last_medium:=-1
var last_method:=-1
var last_pass:=-1
var last_far:=false
var enabled:=false
var recent_alpha:=0.
var visible_lights:=0
var curl_at:=Vector2.ZERO
var yaw_active:=false

class Lens extends Node2D:
	var first: Array
	var second: Array
	var k:=0.
	var puff:=0.
	var frame:=0.
	var boost:=1.
	var bump:=1.
	var raw=false
	func _draw():
		if first.is_empty():return
		# The two suspended eyes are evaluated at the original 3D sockets,
		# never displaced by fragment noise or atlas interpolation.
		for j in [0,6]:
			var strength:=lerpf(first[j+5],second[j+5],k)
			if strength<.002:continue
			var pos=Vector2(lerpf(first[j],second[j],k),lerpf(first[j+1],second[j+1],k))*PX
			var thick:=lerpf(first[j+3],second[j+3],k)
			var length:=lerpf(first[j+2],second[j+2],k)
			var ang:=lerpf(first[j+4],second[j+4],k)
			if not raw:
				thick=maxf(.98,thick)*bump
				length*=boost
			var size=Vector2(length,thick)*8.*PX
			draw_set_transform(pos,-ang,Vector2.ONE)
			draw_texture_rect(Amber,Rect2(-size*.5,size),false,Color(1.,1.,1.-.11*puff,strength))
		draw_set_transform(Vector2.ZERO)

func bitmap(shader:Shader)->Sprite2D:
	var piece:=Sprite2D.new()
	piece.material=ShaderMaterial.new()
	piece.material.shader=shader
	piece.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	add_child(piece)
	return piece

func _init(reference,number:int=0):
	book=reference
	phase=fposmod(number*.618033989,1.)
	ground=bitmap(Ground)
	under=ground.material
	surface=bitmap(Smoke)
	mat=surface.material
	mat.set_shader_parameter("air",AIR)
	sparks=MultiMeshInstance2D.new()
	sparks.material=ShaderMaterial.new()
	tail=sparks.material
	tail.shader=Wisps
	var batch=MultiMesh.new()
	batch.transform_format=MultiMesh.TRANSFORM_2D
	batch.use_custom_data=true
	var square=QuadMesh.new()
	square.size=Vector2.ONE
	batch.mesh=square
	batch.instance_count=COUNT
	batch.custom_aabb=AABB(Vector3(-1.,-1.,-.1),Vector3(2.,2.,.2))
	var rng=RandomNumberGenerator.new()
	rng.seed=310801+number*17389
	for i in COUNT:
		batch.set_instance_transform_2d(i,Transform2D.IDENTITY)
		batch.set_instance_custom_data(i,Color(fposmod(i*.618034+phase,1.),rng.randf(),rng.randf(),rng.randf()))
	batch.visible_instance_count=0
	sparks.multimesh=batch
	sparks.texture=Coil
	sparks.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	add_child(sparks)
	gaze=Lens.new()
	gaze.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	add_child(gaze)

func hide_now():
	visible=false
	enabled=false
	count=0

func reset_cache():
	# Release actual references, not just the lookup table. Useful for tests.
	reset_material(true)
	cache0.clear()
	cache1.clear()
	cache2.clear()
	last_tag=""
	hide_now()

func reset_material(clear:bool):
	if clear:
		surface.texture=null
		mat.set_shader_parameter("pigment",null)
		ground.texture=null
		mat.set_shader_parameter("next_page",null)
		mat.set_shader_parameter("guide",null)
		mat.set_shader_parameter("paths",null)
		mat.set_shader_parameter("next_guide",null)
		under.set_shader_parameter("other",null)
	last_medium=-1
	last_pass=-1
	last_method=-1

static func clip_frame(data:Dictionary,at:float,phase_offset:float)->float:
	if data.loop:return fposmod(at/data.period+phase_offset,1.)*data.n
	return clampf(at/data.period,0.,1.)*(data.n-1.)

static func rectangle(size:Array,n:int)->Vector4:
	var width:=1./float(size[0])
	var height:=1./float(size[1])
	return Vector4((n%int(size[0]))*width,floorf(n/float(size[0]))*height,width,height)

static func socket(angles:Array)->Vector2:
	return Vector2(angles[0]+angles[6],angles[1]+angles[7])*.5*PX+PIN

func sample_frame(tag:String,d:int,level:int,mem:Dictionary)->Dictionary:
	level=book.quality(tag,d,level)
	if mem.get("d",-1)==d and mem.get("tag","")==tag and mem.get("level",-1)==level:
		return mem
	mem["d"]=d
	mem["tag"]=tag
	mem["level"]=level
	mem["body"]=book.sheet(tag,d,level)
	mem["field"]=book.sheet(tag,d,0)
	return mem

func bind_atlases(first:Dictionary,second:Dictionary):
	if surface.texture!=first.body:
		surface.texture=first.body
		mat.set_shader_parameter("pigment",first.body)
		var sz=first.body.get_size()
		surface.offset=(Vector2(.5,.5)-PIN)*sz
		surface.scale=Vector2.ONE/sz
		ground.texture=first.field
		var dim=first.field.get_size()
		ground.offset=(Vector2(.5,.5)-PIN)*dim
		ground.scale=Vector2.ONE*(Atlas.SHADOW)/dim
		mat.set_shader_parameter("guide",first.field)
	if cache2.get("img",null)!=second.body:
		mat.set_shader_parameter("next_page",second.body)
		mat.set_shader_parameter("next_guide",second.field)
		under.set_shader_parameter("other",second.field)
		cache2["img"]=second.body

func configure(medium:int,profile:Dictionary,method:int,layer:int,far:bool):
	if last_medium==medium and last_method==method and last_pass==layer and last_far==far and used_profile==profile:return
	last_medium=medium
	last_method=method
	last_pass=layer
	last_far=far
	used_profile=profile.duplicate()
	mat.set_shader_parameter("method",method)
	mat.set_shader_parameter("profile",Vector4(profile.rate,profile.density,profile.hardness,profile.distortion))
	mat.set_shader_parameter("profile2",Vector4(profile.glow,profile.rise,profile.sway,profile.inertia))
	mat.set_shader_parameter("substance",medium)
	mat.set_shader_parameter("show_field",layer==GUIDE)
	mat.set_shader_parameter("far_view",far)
	tail.set_shader_parameter("physics",Vector4(profile.rate,profile.rise,profile.sway,profile.inertia))
	surface.visible=layer<=MOTION

func crop(a:Array,b:Array,n:int,padding:float)->Vector4:
	return Vector4(minf(a[n],b[n])-padding,minf(a[n+1],b[n+1])-padding,maxf(a[n+2],b[n+2])+padding,maxf(a[n+3],b[n+3])+padding)

# A stretched transition samples two cells translated about the eye sockets.
# The material may be large; the shadow only needs its two projected extents.
func footprint(ra:Array,rb:Array,a:Vector2,b:Vector2,offset:int,pad:float,ratio:=1.)->Vector4:
	var lo:=Vector2(float(ra[offset]),float(ra[offset+1]))+a
	var hi:=Vector2(float(ra[offset+2]),float(ra[offset+3]))+a
	lo=lo.min(Vector2(float(rb[offset]),float(rb[offset+1]))+b)
	hi=hi.max(Vector2(float(rb[offset+2]),float(rb[offset+3]))+b)
	lo=PIN+(lo-PIN)*ratio-Vector2.ONE*pad
	hi=PIN+(hi-PIN)*ratio+Vector2.ONE*pad
	return Vector4(clampf(lo.x,0.,1.),clampf(lo.y,0.,1.),clampf(hi.x,0.,1.),clampf(hi.y,0.,1.))

func place(t,method:int,d:int,edge:float,options:Dictionary,layer:int=FULL):
	var lean:bool=options.get("lean",false) and method==2 and layer==FULL and options.medium==0
	# Early cull includes the independent cast shadow and drifting particles.
	if edge<=0. or not Rect2(-edge,-edge,1280.+edge*2,720.+edge*2).has_point(position):
		hide_now()
		return
	var medium:int=options.medium
	var p:Dictionary=book.media[medium]
	var far:bool=edge<119.0
	var resolution:=2 if edge>270. else (4 if edge>210. else 1)
	if layer==BODY or layer==GUIDE:method=0
	if edge!=radius:
		scale=Vector2.ONE*edge
		radius=edge
	var phase_clock:float=t.global_time+phase*9.0
	var current:String=t.name
	var clip:Dictionary=book.clips[current]
	var n:=clip_frame(clip,t.time,phase)
	var ia:=mini(floori(n),int(clip.n)-1)
	var ib:=posmod(ia+1,int(clip.n)) if clip.loop else mini(ia+1,int(clip.n)-1)
	var f:float=n-ia
	var da:=d
	var db:=d
	var older:String=current
	var in_blend:bool=t.fading>0. and not t.old.is_empty()
	if in_blend and options.grid and t.old.action==current:in_blend=false
	var steering:bool=in_blend and not options.grid and d==t.direction and absf(t.turn_span)>.0001
	if in_blend:
		# Follow adjacent views about one pair of eyes. A 180-degree reversal
		# used to blend opposite ends of the animal, doubling its length.
		older=t.old.action
		f=t.blend()
		if steering:
			var az:float=t.bearing()
			var step:=1 if t.turn_span>0. else -1
			var idx:=floori(az) if step>0 else ceili(az)
			da=posmod(idx,8)
			db=posmod(idx+step,8)
			f=clampf((az-idx)*step,0.,1.)
			if idx!=roundi(t.turn_start):older=current
		elif d==t.direction and not options.grid:da=posmod(roundi(t.turn_start),8)
		var outgoing:Dictionary=book.clips[older]
		ib=posmod(roundi(n),int(clip.n)) if clip.loop else clampi(roundi(n),0,int(clip.n)-1)
		var prev_time:float=t.time if steering and older==current else t.old.time
		var frame0:=roundi(clip_frame(outgoing,prev_time,phase))
		ia=posmod(frame0,int(outgoing.n)) if outgoing.loop else clampi(frame0,0,int(outgoing.n)-1)
	var past:Dictionary=book.clips[older]
	var aa:Array=past.eyes[da][ia]
	var ab:Array=clip.eyes[db][ib]
	var ka:Array=past.keys[ia]
	var kb:Array=clip.keys[ib]
	var echo:=lerpf(ka[1],kb[1],f)
	var gather:=lerpf(ka[2],kb[2],f)
	var release:=lerpf(ka[3],kb[3],f)
	var hit:=lerpf(ka[4],kb[4],f)
	var disperse:=lerpf(ka[5],kb[5],f)
	recent_alpha=1.-smoothstep(.62,.997,disperse)
	var pa:=socket(aa)
	var pb:=socket(ab)
	var centre:=pa.lerp(pb,f)
	var wind:=Atlas.ground(db).normalized()
	if steering:wind=Atlas.ground(da).normalized().slerp(wind,f)
	enabled=true
	visible=true
	if disperse>=.99999 and not in_blend:
		hide_now()
		return
	configure(medium,p,3 if lean else method,layer,far)
	var fixed:bool=method==1
	var left=sample_frame("pose" if fixed else older,da,resolution,cache0)
	var right=left
	if da!=db or (not fixed and older!=current):
		right=sample_frame("pose" if fixed else current,db,resolution,cache1)
	elif not cache1.is_empty():cache1.clear()
	if left.body==null or right.body==null or left.field==null or right.field==null:
		hide_now()
		return
	bind_atlases(left,right)
	var from_cell:=rectangle(past.grid,ia)
	var to_cell:=rectangle(clip.grid,ib)
	if fixed:
		from_cell=Vector4(0,0,1,1)
		to_cell=from_cell
		pa=socket(book.clips.pose.eyes[da][0])
		pb=socket(book.clips.pose.eyes[db][0])
	var warp:=f if not fixed or da!=db else 0.
	var correct:bool=not lean and not fixed and not in_blend and current!="pose" and options.get("match",true)
	mat.set_shader_parameter("follow_surface",correct)
	if correct:
		var tag:=older+str(da)
		if cache2.get("action","")!=tag or cache2.get("paths")==null:
			cache2.action=tag
			var paths=book.sheet(older,da,3)
			cache2.paths=paths
			mat.set_shader_parameter("paths",paths)
	elif cache2.has("paths") and (fixed or lean):
		mat.set_shader_parameter("paths",null)
		cache2.erase("paths")
	var settle=0.
	if current=="brake":
		settle=sin(t.fraction()*PI*3.1)*(1.-t.fraction())
	var roll:=Vector4(phase_clock,warp,disperse,settle)
	var region_a:Array=past.rect[da][ia]
	var region_b:Array=clip.rect[db][ib]
	var wide:=in_blend or current=="vanish" or current=="form" or (fixed and current!="idle" and current!="pose")
	if surface.visible:
		var r:=Vector4(0.,0.,1.,1.)
		if not wide:
			if fixed:
				r=crop(book.clips.pose.rect[db][0],book.clips.pose.rect[db][0],0,.095)
			else:r=crop(region_a,region_b,0,.027 if method==0 else (.084 if medium!=0 or current=="hit" else .052))
		elif in_blend and not steering and not fixed and medium==0:
			# Motion matching is disabled while changing actions. Keep enough
			# room around the translated silhouettes for the flow and recoil.
			var pad:=.096 if method==2 else .022
			r=footprint(region_a,region_b,centre-pa,centre-pb,0,pad)
		mat.set_shader_parameter("bounds",r)
		if steering and options.get("match",true):
			var forward:=posmod(db-da,8)==1
			var group:=da if forward else db
			var row:=0 if fixed else int(clip.first)-1+ib
			var rows:=1 if fixed else 145
			mat.set_shader_parameter("turn",Vector4(1. if forward else -1.,group,row,float(rows)))
			mat.set_shader_parameter("turn_map",book.yaw_guide(fixed))
			yaw_active=true
		elif yaw_active:
			mat.set_shader_parameter("turn",Vector4.ZERO)
			yaw_active=false
		mat.set_shader_parameter("cell0",from_cell)
		mat.set_shader_parameter("cell1",to_cell)
		mat.set_shader_parameter("pivots",Vector4(pa.x,pa.y,pb.x,pb.y))
		mat.set_shader_parameter("anchor",Vector4(centre.x,centre.y,wind.x,wind.y))
		mat.set_shader_parameter("beat",Vector4(echo,gather,release,hit))
		mat.set_shader_parameter("roll",roll)
	ground.visible=(layer==FULL and options.shadow) or layer==FLOOR
	if ground.visible:
		var r:=Vector4(0.,0.,1.,1.)
		if not wide:
			if fixed:r=crop(book.clips.pose.rect[db][0],book.clips.pose.rect[db][0],4,.052)
			else:r=crop(region_a,region_b,4,.018)
		under.set_shader_parameter("cell0",from_cell)
		under.set_shader_parameter("cell1",to_cell)
		var z:=(.12 if steering else .74)/Atlas.SHADOW
		var a:Vector2=(centre-pa)*z
		var b:Vector2=(centre-pb)*z
		var ratio=1.-.17*gather+.065*release if fixed else 1.
		if wide:
			var sa=book.clips.pose.rect[da][0] if fixed else region_a
			var sb=book.clips.pose.rect[db][0] if fixed else region_b
			r=footprint(sa,sb,a,b,4,.019,ratio)
		under.set_shader_parameter("bounds",r)
		under.set_shader_parameter("align",Vector4(a.x,a.y,b.x,b.y))
		var loss:=1.-smoothstep(.03,.69,disperse) if fixed else 1.
		var density=loss*(1. if method==0 else p.density)
		under.set_shader_parameter("level",Vector4(warp,density,ratio,0.))
	gaze.visible=(layer==FULL or layer==EYES) and options.eyes
	visible_lights=0
	if gaze.visible:
		gaze.first=aa
		gaze.second=ab
		gaze.k=f
		gaze.boost=1.21 if far else (1.09 if edge<=180 else 1.)
		gaze.bump=1.39 if far else (1.1 if edge<=180 else 1.)
		gaze.puff=release+.4*gather
		gaze.queue_redraw()
		visible_lights=int(lerpf(aa[5],ab[5],f)>.03)+int(lerpf(aa[11],ab[11],f)>.03)
	var emitting:bool=(method==2 and options.particles and layer==FULL) or layer==EMITTER
	count=0
	sparks.visible=emitting
	if emitting:
		var allow:float=.25 if far else 1.
		if options.crowd>20:allow*=.67
		if lean:allow=.084 if far else .25
		count=clampi(roundi(p.particles*allow),0,COUNT)
		sparks.multimesh.visible_instance_count=count
		# Only detached pieces are particles. The main silhouette is in the skin.
		var loc:Vector2=(centre-PIN)*.51+Vector2(0,-.173)+wind*(-.013*echo-.024)
		curl_at=loc
		var speed:float=sin(phase_clock+phase)*.084
		var clock:float=t.puff_time+phase*9.0
		tail.set_shader_parameter("tumble",Vector4(clock,echo,gather,hit))
		tail.set_shader_parameter("volume",Vector4(loc.x,loc.y,disperse,release))
		tail.set_shader_parameter("wind",Vector4(wind.x,wind.y,speed,phase*3.14))
		tail.set_shader_parameter("slide",wind*(-.096*settle))
		var opacity=.99 if layer==EMITTER else .84
		tail.set_shader_parameter("style",Vector4(medium,opacity*recent_alpha*p.density,p.glow,[1.,.8,1.36,.48][medium]))

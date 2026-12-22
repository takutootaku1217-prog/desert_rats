extends Node2D
## Separate orthographic stage. Simulation uses metres with +Y facing the quay.
## The indoors and the ledger are owned by Town, never by this layer.
const Routes=preload("res://minamo/terrace/routes.gd")
const Person=preload("res://minamo/terrace/person.gd")
const Brick=preload("res://minamo/terrace/basin.gdshader")
# Resident sheets and colour textures are decoded in parallel when opened
# from Town. A stand-alone Street can also retrieve them by path.
const BAKED=["terraces","halls","buckets","measure","transmission","fittings","nocturne","relight","passage","sun","clearance","lake"]
var grove=preload("res://minamo/canopy/canopy.gd").new()
var INK:Texture2D
var DIAL:Texture2D
var REBOUND:Texture2D
var UNDER:Texture2D
var MASK:Texture2D
var BULB:Texture2D
static func baked(name_:String)->String:
	return "res://minamo/terrace/assets/"+name_+".webp"
# Direct Image import keeps the source WebP intact in the PCK. For opaque
# plates only, build the texture pyramid once on entry. The alpha classifier
# in measure must bypass colour processing and mipmap creation entirely.
static func opaque_layer(plate:String)->Texture2D:
	var artwork=load(baked(plate))
	if artwork is Texture2D:return artwork
	var image:Image=artwork
	if not image.has_mipmaps():image.generate_mipmaps()
	return ImageTexture.create_from_image(image)
const VOLUME=Rect2(-42.,-24.50,84.,47.25)
const HALF=Vector2(640.,360.)
const WORLD_ORIGIN=Vector2(0.,-2.27)
const SECTOR:=1.56
const SCALE=[17.12,38.,62.]
const SURFACES={3:"mill",4:"mill",5:"market",6:"inn",7:"garage",8:"glass",9:"cabin"}
const WHEN=["自然光","昼","夕暮れ","夜"]
signal arrived(where:String)
signal step_taken(kind:String,strength:float)
var people
var nav:=Routes.new()
var guide:Dictionary
var actors=[]
var hero
var base=Node2D.new()
var dial=Node2D.new()
var shuttered
var metal=ShaderMaterial.new()
var floor_depth:Image
var floor_map:Texture2D
var data:Image
var light_table:Image
var lake:Texture2D
var water_pass:=3 # 1 reflected light, 2 direct cast
var ripples:=[]
var preset=0
var ratio=SCALE[0]
var target=SCALE[0]
var centre:=WORLD_ORIGIN
var origin:=Vector2.ZERO
var reveal=true
var cover:=0.0
var desired_cover:=0.0
# Fraction of the cover over the pilot that is foliage. Keep the adjacent
# inn or glasshouse opaque when only a tree blocks our line of sight.
var crown_mix:=0.0
var desired_crown:=0.0
var frozen_view:Array=[]
var iris:=0.
var desired_iris:=0.
var cover_at=Routes.NONE
var actors_lit=true
var shadows=true
var moving=true
var action_at=""
var stroll_id=""
var stroll_pos:=Vector2.ZERO
var stroll_face:=4
var toward=""
var wait_at=0.
var active_zoom=true
var floor_mark:=-1
var turn_index:=-1
var ink_lens:=Vector3.ZERO
var hour:=Vector2.ZERO
var elapsed:=0.
var time:=0.
var civic_time:=620
var trail:=PackedVector2Array()
var trail_at:=PackedFloat32Array()
var trail_left:=0.
var mark_t=0.
var mark_point=Vector2.ZERO
var point_icon=Node2D.new()
var selected=false
var at_landing=false
var foot_sound=0.
var at_home=0
var seen=[]
var interact=""
var focus_override=false
var focus_last=Vector2.ZERO
var animation
var entries
var service
var study:=0
var divider:=.5
var surveyor
func optics(mode:int):
	study=mode if mode!=study else 0
	if surveyor==null and study:
		surveyor=load("res://minamo/terrace/surveyor.gd").new()
		add_child(surveyor)
		surveyor.prepare(self)
	if surveyor==null:return
	divider=.5
	surveyor.choose(study)
	if study:surveyor.sample(ink_lens,divider)
func slide(x:float):
	if study!=2:return
	divider=clampf(x,.035,.965)
	surveyor.sample(ink_lens,divider)
var freeze_walkers=false
var full_mode:=true
var show_actors=true
var fixed=false
var mods={}
var errands:=true

func _ready():
	INK=opaque_layer("terraces")
	DIAL=load(baked("buckets"))
	REBOUND=load(baked("relight"))
	UNDER=opaque_layer("passage")
	var raw=load(baked("measure"))
	if raw is Image:
		data=raw
		MASK=ImageTexture.create_from_image(data)
	else:
		MASK=raw
		data=MASK.get_image()
	# Same orthographic rays as UNDER. Store only the 16 bits of elevation.
	floor_depth=load(baked("clearance")).duplicate()
	floor_depth.convert(Image.FORMAT_RG8)
	floor_map=ImageTexture.create_from_image(floor_depth)
	var channels:Image=load(baked("lake")).duplicate()
	channels.convert(Image.FORMAT_RG8)
	lake=ImageTexture.create_from_image(channels)
	BULB=load(baked("nocturne"))
	guide=JSON.parse_string(FileAccess.get_file_as_string("res://minamo/terrace/assets/geometry.json"))
	base.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	dial.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	metal.shader=Brick
	metal.set_shader_parameter("measure",MASK)
	metal.set_shader_parameter("relight",REBOUND)
	var band=guide.catchment
	metal.set_shader_parameter("receiver",Vector4(band[0],band[1],band[2],band[3]))
	metal.set_shader_parameter("lamps",BULB)
	metal.set_shader_parameter("passage",UNDER)
	base.material=metal
	add_child(base)
	base.draw.connect(func():base.draw_texture_rect(INK,VOLUME,false))
	service=preload("res://minamo/terrace/retrofit.gd").new()
	add_child(service)
	service.bind_layer(self)
	add_child(dial)
	dial.draw.connect(blades)
	shuttered=preload("res://minamo/terrace/occluder.gd").new(dial,nav.data.wheel,guide)
	point_icon.z_index=32
	add_child(point_icon)
	point_icon.draw.connect(waymark)
	light_table=load(baked("sun"))
	if data.is_compressed():data.decompress()
	if light_table.is_compressed():light_table.decompress()
	hero=add_actor(0,true)
	hero.place(nav.spawn,3)
	# One working neighbourhood per patrol, plus a minutely timed work stop.
	path(1,"mill",[[3.21,-14.55],[6.29,-15.023],[6.71,-8.94],[8.184,-7.637],[6.622,-8.732],[5.20,-14.172]],5,1.21,.87)
	path(2,"garage",[[14.14,22.122],[15.14,24.35],[19.04,26.256],[15.835,26.163],[11.44,23.29],[11.82,19.56]],6,.96,.60)
	path(3,"market",[[-17.625,13.23],[-10.448,15.49],[-7.51,16.923],[-1.93,19.612],[7.079,19.48],[2.78,19.91],[-5.605,19.177],[-11.318,15.427]],2,.3,.64)
	path(4,"glass",[[22.375,-11.729],[20.96,-12.064],[18.336,-12.166],[15.81,-10.614],[15.38,-15.057],[18.533,-11.79]],6,1.55,.80)
	path(5,"market",[[-17.054,11.91],[-20.264,9.918],[-20.679,4.916],[-19.737,.53],[-22.272,1.351],[-19.52,8.053],[-17.958,11.345],[-12.306,12.67]],2,.55,1.68)
	path(6,"inn",[[8.413,14.01],[13.246,11.64],[16.064,6.074],[18.2,3.62],[13.483,2.356],[16.183,5.614],[16.674,10.024],[9.02,12.597]],6,1.84,1.55)
	var data_p=nav.data.momo
	var guest=add_actor(7,false)
	guest.place(Vector2(data_p[0],data_p[1]),6)
	guest.label="terrace"
	animation=preload("res://minamo/terrace/currents.gd").new()
	add_child(animation)
	animation.begin(self)
	entries=preload("res://minamo/terrace/greetings.gd").new()
	add_child(entries)
	entries.begin(self)
	zoom_to(0,true)
	lighting(0.,0.)
	paint()
	grove.begin(self)

func add_actor(which:int,pilot:bool):
	var a=Person.new(which,pilot,nav,people,MASK,light_table)
	a.shade.material.set_shader_parameter("pavement",floor_map)
	add_child(a.shade)
	add_child(a.body)
	var ripple=preload("res://minamo/terrace/waterline.gd").new()
	add_child(ripple)
	ripple.setup(a,MASK,lake,nav.data.water_level)
	ripples.append(ripple)
	actors.append(a)
	return a

func path(id:int,title:String,points:Array,face:int,later:float,pace:float):
	var a=add_actor(id,false)
	a.label=title
	a.pace=pace
	for xy in points:
		var p:=nav.nearest(Vector2(xy[0],xy[1]),2.18)
		assert(p!=Routes.NONE,"unreachable bot route "+str([title,xy]))
		if p==Routes.NONE:continue
		a.itinerary.append(p)
	a.place(a.itinerary[0],face)
	a.standby=later

func home():
	if hero.kind!=0:choose(0)
	cancel()
	foot_sound=0.
	hero.place(nav.spawn,3)
	entries.direct("")
	zoom_to(0,true)
	paint()
func choose(which:int):
	# The same three workers always have unique jobs. After a full cycle
	# everybody is back at their first stall, including after save/restore.
	for k in [0,5,6]:
		var new_kind=which if k==0 else (0 if k==which else k)
		if actors[k].kind!=new_kind:actors[k].identify(new_kind)
	foot_sound=0.
func swap():
	choose({0:5,5:6,6:0}[hero.kind])

func lighting(sunset:float,dusk:float):
	hour=Vector2(sunset,dusk)
	metal.set_shader_parameter("hour",hour)
	dial.modulate=Color.WHITE.lerp(Color(1.074,.821,.772),sunset).lerp(Color(.72,.702,.799),dusk)

func zoom_to(idx:int,snap:=false):
	preset=clampi(idx,0,2)
	target=SCALE[preset]
	focus_override=false
	if snap:
		ratio=target
		update_view(.1,true)
		paint()

func centre_on(p:Vector2,pixels:float):
	focus_last=p
	focus_override=true
	target=pixels
	ratio=pixels
	update_view(.1,true)
	paint()

func shutter(x:Vector2,ppu:float)->Vector2:
	var radius=HALF/ppu
	return x.clamp(VOLUME.position+radius,VOLUME.end-radius)

func update_view(dt:float,snap:=false):
	var a=1.0 if snap else (1.-exp(-11.5*dt))
	ratio=lerpf(ratio,target,a)
	if absf(target-ratio)<.009:ratio=target
	var follow=hero.footprint+Vector2(0.,-1.32)
	# At far zoom, show the whole authored frame. Only pan in the small
	# overscan margin if the walker would pass under the header or controls.
	var pad=Vector2(0.,(HALF.y-112.)/SCALE[0])
	var low=Vector2(0.,(HALF.y-82.)/SCALE[0])
	var safe=Vector2(WORLD_ORIGIN.x,clampf(WORLD_ORIGIN.y,hero.footprint.y-low.y,hero.footprint.y+pad.y))
	var t=smoothstep(SCALE[0],SCALE[1],ratio)
	var dest=focus_last if focus_override else safe.lerp(follow,t)
	var c=shutter(dest,ratio)
	centre=shutter(centre.lerp(c,a),ratio)
	if centre.distance_squared_to(c)<.000004:centre=c
	if not focus_override:
		# During a zoom the lens may contract faster than the centre moves.
		# Clamp after damping, keeping heels and head clear of both UI strips.
		var span=(HALF.x-76.)/ratio
		var lo=hero.footprint-Vector2(span,(HALF.y-78.)/ratio-.25)
		var hi=hero.footprint+Vector2(span,(HALF.y-74.)/ratio-1.73)
		centre=shutter(centre.clamp(lo,hi),ratio)
	# A single transform for ground, bodies, shadows, and effect meshes.
	origin=HALF-centre*ratio
	scale=Vector2.ONE*ratio
	position=origin
func pixel_at(p:Vector2)->Vector2:
	return origin+p*ratio
func foot_pixel()->Vector2:
	return pixel_at(hero.footprint)
func world_at(pixel:Vector2)->Vector2:
	return (pixel-origin)/ratio
func pos3(a:Array)->Vector2:
	return Routes.project3(Vector3(a[0],a[1],a[2]))
func metadata(c:Vector2)->Color:
	if not VOLUME.has_point(c):return Color(0,0,0,0)
	var u=(c-VOLUME.position)/VOLUME.size
	var p=Vector2i(u*Vector2(data.get_size()))
	return data.get_pixelv(p.clamp(Vector2i.ZERO,data.get_size()-Vector2i.ONE))
# The guide aperture isn't a second camera. Use its exact edge attenuation to
# decide which of the two surfaces is visible under the pointer.
func plant_pixel(c:Color)->bool:
	return c.a8==75 or c.a8==95 or c.b8==11

func on_passage(p:Vector2)->bool:
	if maxf(cover,iris)<.31 or not reveal:return false
	var relative=p-hero.footprint
	var rho=((relative+Vector2(0.,.75))*Vector2(.79,1.08)).length()
	if rho>3.4:return false
	var c=metadata(p)
	var dz=(c.r8*256+c.g8)/1024.-6.-hero.height-maxf(0.,-relative.y/nav.H)
	var edge=1.-smoothstep(1.83,4.24,rho)
	var core=1.-smoothstep(1.26,2.37,rho)
	var focus=.755*edge+.237*core
	if iris*focus>.35 and shuttered.crossing(hero) and shuttered.weight(p)>.035 and dz<.34:return true
	if grove.enabled:
		# Match basin.gdshader in projected space. The rotor keeps its separate iris.
		var weight=1. if plant_pixel(c) else crown_mix
		var reach=((relative+Vector2(0.,.75))*Vector2(1.24,1.)).length()
		var local=.525*(1.-smoothstep(.51,1.57,reach))+.162*(1.-smoothstep(.78,2.31,reach))
		focus=lerpf(focus,local,weight)
	return cover*focus*smoothstep(.16,.42,dz)>.35
func underfoot(p:Vector2)->Color:
	var size0=floor_depth.get_size()
	var ij=Vector2i((p-VOLUME.position)/VOLUME.size*Vector2(size0))
	return floor_depth.get_pixelv(ij.clamp(Vector2i.ZERO,size0-Vector2i.ONE))
func from_uv(p:Vector2,ground:=false)->Vector2:
	var record=underfoot(p) if ground or on_passage(p) else metadata(p)
	var z=(record.r8*256+record.g8)/1024.-6.
	return Vector2(p.x,(p.y+z*nav.H)/nav.K)
func place_at(screen:Vector2)->String:
	var p=world_at(screen)
	if not VOLUME.has_point(p) or on_passage(p):return ""
	# Footway and doorway both respond, without a rectangle extending over the quay.
	for id in nav.data.doors:
		var screen_pos=pixel_at(nav.project(nav.door(id)))
		if screen.distance_to(screen_pos)<maxf(21.,.69*ratio):return id
	var m=metadata(p)
	var index=m.b8
	var at:String=SURFACES.get(index,"")
	if shuttered.weight(p)>.025 or p.distance_to(Vector2(-3.24,-9.56))<=4.302:at="mill"
	if index==16 and p.x>11. and p.y>6.:at="garage"
	return at
func aim_at(screen:Vector2,ignore_entrance:=false)->bool:
	if not ignore_entrance:
		var gate=place_at(screen)
		if gate!="":return go_inside(gate)
	var p=world_at(screen)
	var q=from_uv(p,ignore_entrance)
	if nav.in_water(q) and nav.kind(q)=="water":return false
	if ignore_entrance and not nav.open(q):
		q=Vector2(p.x,(p.y+hero.height*nav.H)/nav.K)
	var to=nav.nearest(q,1.03)
	if to==Routes.NONE:return false
	return go_to(to)
func nearby()->String:
	var best=""
	var distance=2.29
	for id in nav.data.doors:
		var p=nav.door(id)
		var d=p.distance_to(hero.pos)
		if d<distance and absf(nav.altitude(p)-hero.height)<.26 and nav.clear(p,hero.pos):
			distance=d
			best=id
	return best
func near_person(screen:Vector2)->int:
	var q=world_at(screen)
	for a in actors:
		if a.kind>4 or a.pilot:continue
		if a.bodyrect().grow(.15).has_point(q):
			if shuttered.crossing(a) and shuttered.weight(q)>.49:continue
			var z=metadata(q)
			if (z.r8*256+z.g8)/1024.-6.0<a.height+maxf(.16,(a.footprint.y-q.y)/Routes.H)+.15:return a.kind
	return -1
func cancel():
	stroll_id=""
	action_at=""
	trail.clear()
	trail_at.clear()
	trail_left=0.
	mark_t=0.
	hero.stop()
	toward=""
	wait_at=0.
	at_landing=false
	point_icon.queue_redraw()
func go_to(dest:Vector2)->bool:
	grove.resume(self)
	if not nav.open(dest):return false
	if not hero.plan(dest):return false
	stroll_id=""
	wait_at=0.
	action_at=""
	mark_point=nav.project(dest)
	mark_t=2.08
	prepare_trail()
	at_landing=false
	if preset==0 and active_zoom:zoom_to(1)
	return true
func stroll(tag:String,dest:Vector2,face:int,view:int,quick:bool)->bool:
	if not nav.open(dest):return false
	if quick or hero.pos.distance_squared_to(dest)<.000225:
		for friend in actors:
			if friend!=hero and friend.pos.distance_to(dest)<.6:return false
		cancel()
		entries.direct("")
		foot_sound=0.
		hero.place(dest,hero.facing if face<0 else face)
		zoom_to(view,true)
		return true
	if not go_to(dest):return false
	stroll_pos=dest
	stroll_id=tag
	stroll_face=face
	return true

func go_inside(where:String)->bool:
	if not where in nav.data.doors:return false
	if not go_to(nav.door(where)):return false
	action_at=where
	return true
func arrive_direct(where:String):
	if not where in nav.data.doors:return
	cancel()
	foot_sound=0.
	var yaw:float=nav.data.doors[where].yaw
	hero.place(nav.door(where),posmod(roundi(yaw/45),8))
	entries.direct(where)
	zoom_to(1,true)
func advance(dt:float,dir:=Vector2.ZERO,fast:=false):
	var delta=minf(dt,.093)
	time+=delta
	var move=Vector2.ZERO
	var speed=hero.metres_per_second(fast)
	if not dir.is_zero_approx():
		if action_at!="" or hero.left()>0 or wait_at>0:cancel()
		if active_zoom and preset==0:zoom_to(1)
		focus_override=false
		move=nav.step_safe(hero.pos,dir.normalized()*speed*delta)-hero.pos
	elif hero.left()>0:
		move=hero.follow(delta,speed)
		if mark_t<1.:mark_t=1.
	var step=move.length()
	if step>.00001:
		trail_left-=step
		foot_sound+=step
		if foot_sound>=hero.stride*.5:
			foot_sound=fmod(foot_sound,hero.stride*.5)
			step_taken.emit(nav.kind(hero.pos),.75 if fast else .57)
	hero.progress(move,delta,false)
	if not hero.left() and stroll_id!="":
		if hero.pos.distance_to(stroll_pos)<.045 and stroll_face>=0:
			hero.facing=stroll_face
			hero.redraw()
		stroll_id=""
	if not hero.left() and action_at!="":
		if hero.pos.distance_to(nav.door(action_at))>.05:
			cancel()
		else:
			if not at_landing:
				hero.facing=posmod(roundi(nav.data.doors[action_at].yaw/45.),8)
				hero.redraw()
				at_landing=true
			wait_at+=delta
			if wait_at>=.18:
				var key=action_at
				cancel()
				arrived.emit(key)
	interact=nearby()
	entries.tick(delta,interact)
	if not freeze_walkers:
		for a in actors:
			if a!=hero:a.next_errand(delta,hero)
	if mark_t>0.:
		mark_t=maxf(0.,mark_t-delta)
		point_icon.queue_redraw()
	update_view(delta)
	if moving:elapsed+=delta
	paint(delta)

# Sample the torso, shoulders, hood and eyes in projected metres. A rail at
# the feet or a lamp in front of one sleeve shouldn't open a hole in the roof.
func shelter(p:Vector2,z:float)->float:
	var density=0.
	var vegetation=0.
	var blade_area=0.
	var under_wheel=shuttered.crossing(hero)
	for j in 5:
		var dy=.417+j*.194
		var weight=1. if j>0 else .5
		for dx in [-.209,-.105,.0,.105,.209]:
			var c=metadata(p+Vector2(dx,-dy))
			var hide=(c.r8*256+c.g8)/1024.-6.-z-dy/Routes.H
			if hide>.165:
				density+=weight
				if grove.enabled and plant_pixel(c):vegetation+=weight
			if under_wheel:
				var opacity=shuttered.weight(p+Vector2(dx,-dy))
				blade_area+=weight*smoothstep(.037,.47,opacity)
	# Opening the wheel alone must not remove the stationary gear or wall.
	desired_iris=smoothstep(.205,.584,blade_area/22.5)
	desired_crown=smoothstep(.12,.63,vegetation/maxf(density,.5))
	return smoothstep(.286,.708,density/22.5)

func ease_cover(was:float,goal:float,dt:float)->float:
	if not reveal or not show_actors:return 0.
	if dt==0.:return goal
	var next=lerpf(was,goal,1.-exp(-dt*(19. if goal>was else 11.)))
	return 0. if next<.007 else (1. if next>.997 else next)

func paint(dt:=0.):
	if cover_at!=hero.footprint:
		if cover_at.distance_squared_to(hero.footprint)>2.25:dt=0.
		cover_at=hero.footprint
		desired_cover=shelter(cover_at,hero.height)
	# While entering a tree, start small even before the first visible frame.
	# Keep the last radius during fade-out so other objects don't blink.
	var previous=cover
	cover=ease_cover(cover,desired_cover,dt)
	if dt==0. or previous<=.001 or not grove.enabled:
		crown_mix=desired_crown
	elif desired_cover>.005:
		crown_mix=lerpf(crown_mix,desired_crown,1.-exp(-dt*23.))
	metal.set_shader_parameter("crown_mix",crown_mix)
	iris=ease_cover(iris,desired_iris,dt)
	var drive_sample=floori(elapsed*guide.cols*guide.rows/SECTOR)
	var turn=posmod(drive_sample,int(guide.cols*guide.rows))
	if turn_index!=turn:
		turn_index=turn
		var cell_coord=Vector4(posmod(turn,int(guide.cols)),floor(turn/float(guide.cols)),1./guide.cols,1./guide.rows)
		metal.set_shader_parameter("phase_index",cell_coord)
		dial.queue_redraw()
	metal.set_shader_parameter("ticks",elapsed)
	metal.set_shader_parameter("motion",moving)
	metal.set_shader_parameter("aperture",cover)
	metal.set_shader_parameter("foot",Vector3(hero.footprint.x,hero.footprint.y,hero.height))
	var lens=Vector3(origin.x,origin.y,1./ratio)
	if lens!=ink_lens:
		metal.set_shader_parameter("lens",lens)
		if lens.z!=ink_lens.z:
			var pitch=lens.z/VOLUME.size.x
			var lod=Vector2(log(INK.get_width()*pitch),log(UNDER.get_width()*pitch))/log(2.)
			metal.set_shader_parameter("scale_levels",lod.max(Vector2.ZERO))
		ink_lens=lens
	if study!=0:surveyor.sample(lens,divider)
	entries.sync(lens,hour,elapsed)
	service.sync(drive_sample,lens,hour)
	for a in actors:
		a.body.visible=show_actors
		a.display(lens,hour,cover,not actors_lit,shadows and show_actors,entries.bounce(a.pos,a.height))
	for ripple in ripples:
		ripple.sync(lens,hour,elapsed,moving,water_pass if show_actors and shadows else 0)
	point_icon.visible=selected
	animation.reveal(shuttered.clear_lane(lens,hero,maxf(iris,cover)))
	# The air layer normally refreshes at 30 Hz. While paused the clock is
	# unchanged, but a new viewpoint, light or aperture still invalidates it.
	if grove.stopped:
		var signature=[lens,elapsed,hour,civic_time,fixed,hero.footprint,cover,crown_mix]
		if frozen_view!=signature:
			animation.prior=-1
			frozen_view=signature
	elif not frozen_view.is_empty():
		frozen_view.clear()
	animation.show_time(elapsed,hour)

func blades():
	var turn=guide.turn
	var size=float(guide.cell)
	var source=Rect2(posmod(turn_index,int(guide.cols))*size,int(turn_index/guide.cols)*size,size,size)
	dial.draw_texture_rect_region(DIAL,Rect2(turn[0],turn[1],turn[2],turn[3]),source)
func prepare_trail():
	# Walk the polyline backwards, leaving a clear ring at the destination.
	# Each mark is stationary in the same surface coordinates as the walker.
	trail.clear()
	trail_at.clear()
	trail_left=0.
	var gap=1.11
	for i in range(hero.leg.size()-1,hero.head-1,-1):
		var a=hero.leg[i]
		var b=hero.leg[i-1] if i>hero.head else hero.pos
		var seg=a.distance_to(b)
		while gap<=trail_left+seg:
			var p=a.move_toward(b,gap-trail_left)
			var c=metadata(nav.project(p))
			if nav.open(p) and (c.r8*256+c.g8)/1024.-6.<nav.altitude(p)+.24:
				trail.append(p)
				trail_at.append(gap)
			gap+=.752
		trail_left+=seg
func lanterns()->PackedVector2Array:
	var items=PackedVector2Array()
	if not hero.left():return items
	for i in range(trail.size()-1,-1,-1):
		if trail_at[i]<trail_left-.765:items.append(trail[i])
	return items

func waymark():
	if mark_t<=0.:return
	var points=lanterns()
	var scale_up=clampf(34./ratio,.88,1.64)
	for i in mini(points.size(),13):
		var q=nav.project(points[i])
		var pulse=.5+.5*cos(time*4.6+q.y*.82+q.x*1.231)
		var v=.97-smoothstep(6.,13.,float(i))
		var r=(.093+pulse*.015)*scale_up
		point_icon.draw_set_transform(q,0.,Vector2(1.,.715))
		point_icon.draw_circle(Vector2.ZERO,r,Color(.125,.174,.162,.63*v),true,-1.,true)
		point_icon.draw_circle(Vector2.ZERO,.68*r,Color(1.,.969,.662,.93*v),true,-1.,true)
	var p=mark_point
	var k=clampf(1.-absf(1.-mark_t),.0,1.)
	var main=Color(1.,.965,.714,k*.92)
	var deep=Color(.145,.241,.232,k*.91)
	point_icon.draw_set_transform(p,0.,Vector2(1.,nav.K))
	for cycle in [0.,.5]:
		var t=fposmod(time*.95+cycle,1.)
		var l=.356+t*.55
		point_icon.draw_arc(Vector2.ZERO,l,0.,TAU,36,Color(deep,deep.a*(1.-t)),.136,true)
		point_icon.draw_arc(Vector2.ZERO,l,0.,TAU,36,Color(main,main.a*(1.-t)),.067,true)
	point_icon.draw_set_transform_matrix(Transform2D.IDENTITY)

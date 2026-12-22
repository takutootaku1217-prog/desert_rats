extends RefCounted
## Keep animal travel, contact and depth ordering in the simulation.
## The atlas only consumes the motion at the individual's current foot.
const Living := preload("res://living_art/living.gd")
const Atlas := preload("res://living_art/atlas.gd")
const Compass := preload("../crew_motion/sheets.gd")
const KINDS := ["squirrel","deer","otter","otter_white"]
const STEPS := [16.,24.,18.,18.]
const SPRINT := [28.,39.,27.,27.]
const SNACK_SECONDS := .9
const DIVE_SECONDS := 1.35
const SURFACE_RANGE := 148.

static func prepare(a:Dictionary)->void:
	a.heading=6 if a.face>0 else 2
	a.pose="swim" if a.row>2 else "idle"
	a.biophase=fmod(a.id*.277,1.0)
	a.afloat=a.row>2
	a.shake_until=-1.
	a.eating=false
	a.fleeing=false
	a.gaze=Vector2.INF
	a.listen_until=-1.
	if a.s==0:a.gift_at=-1.
	if a.s>=2:
		a.water_frame=-1.
		a.surface_soon=false

# The 13 s rhythm offers a dive at the start of a cycle. It is not the
# animation playhead. Arriving at the pool mid-cycle, or seeing the white
# visitor again after a gap, must never start halfway under the water.
static func _dive(o,a:Dictionary,age:float,dt:float)->float:
	var gap:float=o.clock-a.water_frame
	a.water_frame=o.clock
	if absf(gap-dt)>.0001 or a.pose not in ["swim","dive"]:return -1.
	var near:bool=a.hold>=o.clock or a.pos.distance_squared_to(o.actor)<=SURFACE_RANGE*SURFACE_RANGE
	if a.pose=="swim":
		if near or age>=dt:return -1.
		a.surface_soon=false
		return 0.
	# Once underway keep every part of the arc. A visitor nearby hastens
	# the ascent once, even if they keep crossing the observation radius.
	if near:a.surface_soon=true
	var pace:=2. if a.surface_soon and a.biophase>=.5 else 1.
	var phase:float=a.biophase+dt*pace/DIVE_SECONDS
	return phase if phase<1.-.00001 else -1.

static func sample(o,a:Dictionary,shift:Vector2,dt:float,watch:=false)->void:
	var motion:=Vector2(shift.x,shift.y/.565)
	var rhythm:float=STEPS[a.s]
	var t:float=o.clock+a.id*3.31
	var age:=fposmod(t,13.)
	var action:="idle"
	var dive:=-1.
	var active:bool=motion.length()>dt*7.
	# The bond and fruit transfer have already resolved. Paint the ten
	# eating cels once, within the existing greeting. No action lock.
	var nibble:bool=a.s==0 and a.gift_at>=0. and o.clock-a.gift_at<SNACK_SECONDS and a.hold>o.clock
	if active:
		# Keep the previous octant around a 22.5-degree boundary.
		var old:=Vector2.from_angle((2-a.heading)*PI*.25)
		if old.dot(motion.normalized())<.884:a.heading=Compass.direction(motion,a.heading)
	elif a.hold>o.clock and a.pose!="dive":
		var toward:Vector2=o.actor-a.pos
		a.heading=Compass.direction(Vector2(toward.x,toward.y/.565),a.heading)
	elif (watch or a.eating) and a.gaze.is_finite():
		var offset:Vector2=a.gaze-a.pos
		a.heading=Compass.direction(Vector2(offset.x,offset.y/.565),a.heading)
	if a.s==0 and a.get("hurt_until",0.)>o.clock and has_clip(a,"hurt"):
		action="hurt"
	elif a.afloat:
		dive=_dive(o,a,age,dt)
		action="dive" if dive>=0. else "swim"
		rhythm=23.
	elif o.clock<a.shake_until:
		action="shake"
	elif a.fleeing and active:
		action="run"
		rhythm=SPRINT[a.s]
	elif active:
		action="walk"
	elif nibble:
		action="graze"
	elif watch or a.hold>o.clock:
		action="alert"
	elif a.eating or (a.s==1 and a.frame==3):
		action="graze"
	elif age>11.2 and a.pos.distance_to(o.actor)>170:
		action="rest"
	if action!=a.pose:
		if action not in ["walk","run"] or a.pose not in ["walk","run"]:a.biophase=0.
		a.pose=action
	match action:
		"hurt":a.biophase=clampf(1.-(a.hurt_until-o.clock)/.18,0.,1.)
		"walk","run","swim":
			var d:=motion.length()
			if action=="swim":d=maxf(d,dt*17.)
			a.biophase=fposmod(a.biophase+d/(a.size*rhythm),1.)
		"shake":a.biophase=clampf(1.-(a.shake_until-o.clock)/.81,0.,1.)
		"dive":a.biophase=dive
		"graze":
			if nibble:a.biophase=clampf((o.clock-a.gift_at)/SNACK_SECONDS,0.,.999)
			else:a.biophase=fposmod(a.biophase+dt*1.18,1.)
		"alert":a.biophase=minf(1.,a.biophase+dt*1.88)
		_:a.biophase=fposmod(a.biophase+dt*.72,1.)

static func has_clip(a:Dictionary,action:String)->bool:
	var kind:String=KINDS[a.s]
	return Atlas.DATA.has(kind) and Atlas.DATA[kind].actions.has(action)

static func paint(g:Node2D,a:Dictionary,p:Vector2,tint:Color)->bool:
	if not has_clip(a,a.pose):return false
	g.draw_set_transform(Vector2.ZERO)
	Living.draw(g,KINDS[a.s],p,a.heading,a.size,a.pose,a.biophase,tint)
	if a.pose=="shake":
		for i in 9:
			var life:=fposmod(a.biophase*1.84+i*.27,1.)
			var x:float=cos(i*2.4)*(12.+43.*life)
			var y:float=-18.-sin(life*PI)*26.+life*18.
			g.draw_rect(Rect2((p+Vector2(x,y)).round(),Vector2(3,4)),Color(.73,1,.98,1.-life))
	return true

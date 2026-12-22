extends Node2D
## One territorial animal on the optional eastern spur. The herd does not
## defend common crossings. Uses the existing hunter, route grid and HP.
const Sheet:=preload("../crew_motion/sheets.gd")
const Actor:=preload("res://jade_wildlife/66/actor.tscn")
const HOME:=Vector2(1128,304)
const LEDGE:=Vector2(1196,300)
const STAND:=Vector2(1080,304)
const RANGE:=84.0
const WINDUP:=1.2
const IMPACT:=0.50
const RECOIL:=0.88
const DAMAGE:=6.0
const COUNTER_CONTACT:=.15
const COUNTER_END:=.44
enum { ROAM, CALL, ALERT, THRUST, RECOVER, HURT, GONE }
var f
var art:=Actor.instantiate() as AnimatedSprite2D
var stage:=ROAM
var timer:=0.0
var hits:=0
var facing:=6
var alert_center:=Vector2.ZERO
var invited:=false
var victim:=0
var swing:=-1.0
# Presentation only. valley_cast consumes this after all fixed steps in a draw.
var counter_pending:=false
var struck:=[-1.0,-1.0]
var cool:=0.0
var delivered:=false
var flash:=-1.0
var effect_at:=Vector2.ZERO

func install(field) -> void:
	f=field
	position=HOME
	f.cast.plane.add_child(self)
	add_child(art)
	art.stop()
	if f.goat_gone:
		stage=GONE
		hide()
	pose("idle",0)

func _draw() -> void:
	draw_set_transform(Vector2(0,-4),0.0,Vector2(1,.4))
	draw_circle(Vector2.ZERO,14,Color("30213285"))

func pose(action:String,at:float) -> void:
	var clip:=StringName(action+"_"+Sheet.DIRECTIONS[facing])
	if art.animation!=clip:art.animation=clip
	var length:=art.sprite_frames.get_frame_count(clip)
	var frame:=floori(at*art.sprite_frames.get_animation_speed(clip))
	art.frame=frame%length if art.sprite_frames.get_animation_loop(clip) else mini(length-1,frame)

func picked(p:Vector2) -> bool:
	return visible and p.distance_to(position-Vector2(0,20))<=30

func reset_to(next:int) -> void:
	timer=0.0
	if next==ROAM:
		# A passer-by may trigger a warning anywhere along the shelf.
		# Resume at the matching walking point instead of snapping to HOME.
		timer=2.0*clampf(inverse_lerp(HOME.x,LEDGE.x,position.x),0.,1.)
	stage=next
	if next==ALERT or next==HURT or next==GONE:
		print("LEDGE ",["walk","approach","warn","attack","stun","hurt","gone"][next]," at=",snappedf(f.clock,.01)," hits=",hits)

# The label and click must agree. Do not queue an attack after unloading.
func approach_note() -> Dictionary:
	var j=f.encounter.job
	if f.health(j)<=FieldOperations.RETREAT_HP:
		return {"badge":"低HP退避中","reason":"HP30％以下　自動退避を優先"}
	if f.team.leaving(j):
		return {"badge":"ネズ吉退避中","reason":"退避中　仕事に戻して再指定"}
	if j.held:
		return {"badge":"ネズ吉運搬中","reason":"運搬中　荷下ろし後に再指定"}
	if f.busy(j) or (f.encounter.phase==f.Tame.Phase.WILD and not f.encounter.route.is_empty()):
		return {"badge":"ネズ吉交戦中","reason":"交戦中　今の戦闘後に再指定"}
	return {}

func start() -> void:
	if not visible or invited or f.returning: return
	var j=f.encounter.job
	var note:=approach_note()
	if not note.is_empty() or f.direct.manual:
		f.notice(note.get("reason","直接操作中"))
		return
	var path:PackedVector2Array=f._travel(j,STAND)
	if path.is_empty():
		f.notice("岩棚への足場がありません")
		return
	if j.target and not f.relay.owns(j):f.team.pending[0]=j.target
	f.relay.detach(j)
	f.cancel_pack_trip(j)
	j.idle()
	j.walk(f.Task.GO,path)
	invited=true
	if stage==ROAM:reset_to(CALL)
	f.notice("ネズ吉が東の岩棚へ　角突きの後に反撃")
	print("LEDGE approach t=",f.clock)

func cancel() -> void:
	if not invited:return
	invited=false
	swing=-1.0
	f.encounter.job.idle()
	if stage==CALL:reset_to(ROAM)

func warn(target:Vector2,i:=0) -> void:
	victim=i
	var dir:=position.direction_to(target)
	alert_center=position+dir*clampf(position.distance_to(target),28,55)
	facing=Sheet.direction(dir,facing)
	delivered=false
	reset_to(ALERT)

func contact() -> void:
	if delivered: return
	delivered=true
	effect_at=alert_center
	flash=0.0
	print("LEDGE impact frame=",art.frame," at=",snappedf(f.clock,.01))
	for i in 2:
		var j=f.team.who(i)
		if j.actor.distance_to(alert_center)>36 or f.health(j)<=FieldOperations.RETREAT_HP:continue
		var damage:=DAMAGE*.5 if i==0 and f.encounter.shield else DAMAGE
		var person=f.crew_member(j)
		person.hp=maxf(0.0,person.hp-damage)
		if i==0: f.encounter.hunter_hp=person.hp
		struck[i]=0.0
		print("LEDGE contact ",j.label," hp=",person.hp," t=",snappedf(f.clock,.01))
		if person.hp<=FieldOperations.RETREAT_HP:
			if i==0:cancel()
			f.team.evacuate(j)

func ground() -> void:
	if not visible:return
	if flash>=0 and flash<.34:
		var u:=flash/.34
		for i in 7:
			var a:=float(i)*TAU/7
			var axis:=Vector2(cos(a),sin(a)*.53)
			var p:=effect_at+axis*(16+24*u)
			p.y-=sin(PI*u)*(5+i%3*4)
			var c:=Color("fff4ac") if i%2==0 else Color("cc873e")
			c.a=1-u
			f.draw_line(p,p+axis*6,c,3)
		if u<.6:
			f.draw_set_transform(effect_at,0,Vector2(1,.53))
			f.draw_arc(Vector2.ZERO,9+u*50,-.15,TAU-.25,24,Color(1,.86,.5,.9-u),2.3)
			f.draw_set_transform(Vector2.ZERO)
	if stage==HURT and timer<.25:
		var p:=position-Vector2(0,24)
		var t:=timer*4
		for i in 4:
			var axis:=Vector2.UP.rotated(.5*PI*i+.5)
			f.draw_line(p+axis*16,p+axis*(32-t*14),Color(1,.96,.61,1-t),2.8)
	if not (stage==ALERT or (stage==THRUST and not delivered)):return
	f.draw_circle(alert_center,36,Color("eb422e58"))
	f.draw_arc(alert_center,36,0,TAU,30,Color("fff4b4"),2.0)
	var fill:=minf(1.0,(timer+(WINDUP if stage==THRUST else 0.0))/(WINDUP+IMPACT))
	f.draw_arc(alert_center,33,-PI*.5,TAU*fill-PI*.5,30,Color("dd2618"),3.0)

func patrol() -> void:
	var t:=fmod(timer,8.0)
	if t<2.0:
		position=HOME.lerp(LEDGE,t/2.0)
		facing=2
		pose("walk",t)
	elif t<5.0:
		position=LEDGE
		facing=5
		pose("sense",t-2.0)
	elif t<6.7:
		facing=6
		var k:=clampf((t-5.25)/1.08,0,1)
		position=LEDGE.lerp(HOME,k)
		art.position.y=-roundf(sin(PI*k)*12.0)
		pose("special",t-5)
	else:
		position=HOME
		pose("idle",t-6.7)

func step(dt:float) -> void:
	if not visible or f.returning:return
	timer+=dt
	if flash>=0:flash+=dt
	cool=maxf(0.0,cool-dt)
	for i in 2:
		if struck[i]>=0:
			struck[i]+=dt
			if struck[i]>.34:struck[i]=-1.0
	art.position=Vector2.ZERO
	var j=f.encounter.job
	if invited and j.task==f.Task.GO:
		f._walk(j,dt)
	if swing>=0:
		swing+=dt
		if swing>=COUNTER_END:swing=-1.0
	match stage:
		ROAM:
			patrol()
			if cool>0:return
			for i in 2:
				var other=f.team.who(i)
				if not f.team.eligible(other) or other.actor.distance_to(position)>RANGE: continue
				if f.team.policy[0]==f.team.RESPOND and f.team.eligible(j) and j.actor.distance_to(position)<200 and not j.held and not f.busy(j):
					start()
					if invited:return
				warn(other.actor,i)
				return
		CALL:
			facing=6
			position=position.move_toward(HOME,dt*58)
			pose("walk" if position!=HOME else "sense",timer)
			if position==HOME and j.task==f.Task.IDLE:warn(j.actor)
		ALERT:
			pose("startle",timer)
			if timer>=WINDUP:reset_to(THRUST)
		THRUST:
			pose("attack",timer)
			if not delivered and timer>=IMPACT:contact()
			if timer>=1.17:reset_to(RECOVER)
		RECOVER:
			pose("idle",timer)
			art.position.x=roundf(-3.0*sin(PI*minf(timer/.38,1.0)))
			if invited and j.actor.distance_to(position)<66:
				if timer>=.32 and swing<0:swing=0
				if swing>=COUNTER_CONTACT:
					hits+=1
					reset_to(HURT)
					counter_pending=true
					pose("hurt",0.)
			elif timer>=RECOIL:
				if invited:reset_to(CALL)
				else:
					cool=6
					reset_to(ROAM)
		HURT:
			if timer>=.16:counter_pending=false
			pose("hurt",0. if counter_pending else timer)
			if timer>=.84:
				if hits>=2:
					reset_to(GONE)
					cancel()
					hide()
					f.horn_drop(j)
				elif invited:warn(j.actor)
				else:
					cool=6
					reset_to(ROAM)

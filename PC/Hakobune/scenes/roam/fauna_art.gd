extends RefCounted
## Draw below / above the same foot point as the crew. Do not change the
## canvas transform: the parent field owns its camera and integer scale.
const Living = preload("res://living_art/living.gd")
const Sheet = preload("../crew_motion/sheets.gd")
const Tame = preload("../valley/taming.gd")
const Frames := {
	"hare":preload("res://jade_wildlife/64/frames.tres"),
	"goat":preload("res://jade_wildlife/66/frames.tres"),
	"boar":preload("res://jade_wildlife/68/frames.tres")}
const BUG := preload("../valley/art/bug-east-reference.png")
const FOOD := preload("res://assets/resources/item_food.png")
const MEAT := preload("res://assets/resources/item_meat.png")
const SHELL := preload("res://assets/resources/item_carapace.png")
const WALK := ["browse","bank","scavenge","roam","home","chase","curious","flee","hunt","prowl"]
const RED:=Color("fb5248")
const CREAM:=Color("ffe4b0")
const GOLD:=Color("ffcf75")
const JADE:=Color("8bffcc")
const INK:=Color("132d30")
const HEIGHT:={"hare":49,"boar":58,"goat":65,"bug":44,"glider":41,"neck":89}
const FOOT:={"hare":10.,"boar":15.,"goat":13.,"bug":19.,"glider":12.,"neck":23.}

func _shadow(c:Node2D,p:Vector2,width:float,tint:Color)->void:
	var shape:=PackedVector2Array()
	for i in 16:
		shape.append(p+(Vector2.from_angle(float(i)*TAU/16.)*Vector2(width,width*.4)).round())
	c.draw_colored_polygon(shape,tint)

func _spark(c:Node2D,p:Vector2,clock:float)->void:
	var side:=roundf(4.*maxf(0,sin(clock*3.5)))
	if side<1:return
	c.draw_rect(Rect2(p-Vector2(side,1),Vector2(side*2,2)),GOLD)
	c.draw_rect(Rect2(p-Vector2(1,side+1),Vector2(2,side*2+2)),CREAM)
	c.draw_rect(Rect2(p-Vector2.ONE,Vector2.ONE*2.),Color.WHITE)

func traces(c:Node2D,mark:Dictionary,fade:float,clock:float)->void:
	var p:Vector2=mark.pos
	if mark.get("shed",false):
		_shadow(c,p,13.,Color("38201a80"))
		c.draw_texture_rect(SHELL,Rect2(p-Vector2(13,19),Vector2(26,26)),false,Color(1.65,1.17,.53))
		_spark(c,p+Vector2(-3,-14),clock)
		return
	var dir:Vector2=mark.face
	var rare:bool=mark.get("gold",true)
	var base:=Color("38221c")
	base.a=fade*.74
	var tip:=GOLD if rare else Color("c8a56b")
	tip.a=fade
	for side:float in [-1.,1.]:
		var edge:=dir.orthogonal()*side
		var offset:=p+edge*4.+dir*side*1.5
		var insect:bool=mark.get("kind","bug")=="bug"
		for row in (3 if insect else 1):
			var a:=(offset+dir*((row-1)*4. if insect else 0.)).round()
			var b:=(a+dir*(2. if insect else 4.)-edge*2.).round()
			c.draw_line(a,b,base,3.4)
			c.draw_line(a-Vector2(0,1),b-Vector2(0,1),tip,1.5)
	if rare:_spark(c,p+Vector2(-2,-6),clock+p.x*.08)

# The sweep switches to recovery immediately on contact. Retain its key
# pose for at least that rendered frame even with several 30 Hz substeps.
# A missed sweep or a broken-out target must never show an impact pose.
static func contact_pose(m:Dictionary)->String:
	if m.state not in ["stun","thrust","eat","pounce"] or m.get("contact_frame",-1)<0:return ""
	var bite:bool=m.state in ["thrust","pounce"]
	if m.state=="stun" and m.get("lane")==null:return ""
	# Count from the tick that actually touched, not the theoretical
	# midpoint (a 620 ms nose push crosses 310 ms on the 333 ms tick).
	var elapsed:float=m.timer-(m.get("contact_at",m.duration*.5) if bite else 0.)
	if elapsed<0. or elapsed>=.18:return ""
	# Pounce naturally plays the rest of the attack. Guarantee its contact
	# cel on this draw only, without delaying its landing at high FPS.
	if (m.state=="pounce" or elapsed>=.067) and m.contact_frame!=Engine.get_process_frames():return ""
	# A lethal bite creates the remains immediately. Keep the same jaw
	# position as a nonlethal pounce for its contact frame.
	if m.state=="eat":return "pulse" if m.kind=="bug" else "attack"
	return "rush" if m.kind=="glider" and not bite else "attack"

# Open the wings on approach. If the target sidesteps, fold them again
# while travelling the remaining distance to the original landing point.
static func leap_phase(m:Dictionary)->float:
	var lane=m.get("lane")
	if lane==null or not m.has("leap_peak"):
		return clampf(m.timer/maxf(.001,m.duration),0.,1.)
	var peak:float=maxf(1.,m.leap_peak)
	if lane.progress<=peak:return .5*lane.progress/peak
	return .5+.5*(lane.progress-peak)/maxf(1.,lane.distance-peak)

static func _snout_arc(c:Node2D,m:Dictionary,r:float,fill:Color,edge:Color,age:float)->void:
	# Draw the same forward half-space as Encounter._within_snout.
	var axis:Vector2=m.dest-m.pos
	var distance:=axis.length()
	var angle:float=axis.angle() if not axis.is_zero_approx() else PI*.5-PI*.25*m.facing
	var span:=acos(-minf(1.,distance/r))
	var points:=PackedVector2Array()
	for j in 45:
		points.append(m.dest+r*Vector2.from_angle(angle+span*(j/22.-1.)))
	c.draw_colored_polygon(points,fill)
	points.append(points[0])
	if m.kind=="neck":c.draw_polyline(points,Color("643d2fda"),5.)
	c.draw_polyline(points,edge,3.)
	var wave:=maxf(.5,r*age)
	span=acos(-minf(1.,distance/wave))
	c.draw_arc(m.dest,wave,angle-span,angle+span,44,CREAM,1.5)

func ground(c:Node2D,m:Dictionary)->void:
	var p:Vector2=m.pos
	var age:float=clampf(m.timer/m.duration,0,1)
	var airborne:bool=m.kind=="glider" and (m.state=="rush" or contact_pose(m)=="rush")
	if airborne:age=leap_phase(m) if m.state=="rush" else .5
	if m.state=="warn" and m.get("lane")!=null:
		var end:Vector2=m.lane.tip()
		# The crew collides with the sweep at its feet, one body radius
		# before the centre reaches the attacker. Mark that margin too.
		var radius:float=Tame.Rush.RADIUS
		var off:Vector2=m.lane.axis.orthogonal()*radius
		var danger:float=radius+Tame.Rush.BODY
		var outer:Vector2=m.lane.axis.orthogonal()*danger
		var veil:=Color(1,.12,.06,.29+.22*age)
		var start:float=m.lane.axis.angle()-PI*.5
		var shade:=Color("54222dda")
		c.draw_line(p,end,Color(1.,.32,.08,.16+.06*age),danger*2.)
		c.draw_line(p,end,veil,2*radius)
		c.draw_circle(end,radius,veil)
		for signum in [-1.,1.]:
			var a:Vector2=p+outer*signum
			var b:Vector2=end+outer*signum
			c.draw_line(a,b,shade,3.5)
			c.draw_dashed_line(a,b,CREAM,1.8,7.,false,true)
		c.draw_arc(end,danger,start,start+PI,20,shade,3.5)
		c.draw_arc(end,danger,start,start+PI,20,CREAM,1.8)
		var along:Vector2=p.lerp(end,age)
		c.draw_line(along-off,along+off,CREAM,3.)
	elif m.state in ["warn","windup","pulse"] or (m.state=="thrust" and (m.kind not in ["glider","neck"] or age<.5)):
		var r:float=36.0 if m.kind=="boar" else maxf(1.,m.get("radius",24.))
		var at:Vector2=m.dest
		var friendly:bool=m.kind=="neck"
		var fill:=Color(.81,.93,.31,.16+.17*age) if friendly else Color(1.,.17,.07,.22+.2*age)
		if m.kind in ["neck","glider"] and p.distance_squared_to(at)<r*r:
			_snout_arc(c,m,r,fill,GOLD if friendly else RED,age)
		else:
			c.draw_circle(at,r,fill)
			if friendly:c.draw_arc(at,r,0,TAU,44,Color("643d2fda"),5.)
			c.draw_arc(at,r,0,TAU,44,GOLD if friendly else RED,3.)
			c.draw_arc(at,maxf(.5,r*age),0,TAU,44,CREAM,1.5)
		if m.state=="pulse":
			for j in 12:
				var v:=Vector2.from_angle(TAU*j/12.)
				c.draw_line(at+v*(r+7*age),at+v*(r+17*age),GOLD,2.)
	elif (m.state=="rush" or airborne) and m.get("lane")!=null:
		var axis:Vector2=m.lane.axis
		if m.kind=="glider":
			for i in 3:
				var wing:=axis.orthogonal()*(1 if i%2 else -1)*(7.+2*i)
				var end:Vector2=p+wing-axis*(9.+5.*i)-Vector2(0,8.*sin(PI*age))
				c.draw_line(end,end-axis*9,Color("c8ffe38c"),1.5)
		else:
			_dust(c,p,axis,fposmod(age*4.,1.),4)
	elif m.state=="stun" and m.kind in ["goat","glider","neck"]:
		var axis:=Vector2.DOWN.rotated(-PI*.25*m.facing)
		if m.get("crashed",false):
			var impact:Vector2=p+axis*17.
			var t:=clampf(m.timer/.4,0.,1.)
			if t<1.:
				_dust(c,impact,axis,t,5)
				for i in 6:
					var d:=Vector2.from_angle((2.65+i*.63)+axis.angle())
					var at:=impact+d*(8.+(i%4)*4.)*t
					at.y-=sin(t*PI)*(10.+(i%3)*4.)
					c.draw_rect(Rect2(at.round(),Vector2(3.,3.)),Color(.27,.22,.25,1.-t))
					c.draw_rect(Rect2(at.round(),Vector2(2.,1.)),Color(.95,.91,.71,1.-t))
		elif m.timer<.24:_dust(c,p,axis,m.timer/.24,3)
	elif m.state=="alert":
		# Amber ripples give the player a moment to step away. Red is
		# reserved exclusively for the actual committed attack area.
		c.draw_arc(p,21.+age*15.,0,TAU,28,Color(1.,.79,.24,1.-age*.7),2.)
	elif m.state=="stun" and m.kind=="boar" and m.timer<.24 and Living.Atlas.DATA.has("boar"):
		# The first recovery cel is the actual tusk strike. Let two short
		# arcs fan out over the area that was announced on the ground.
		var axis:Vector2=p.direction_to(m.dest)
		if axis.is_zero_approx():axis=Vector2.DOWN.rotated(-PI*.25*m.facing)
		var t:float=m.timer/.24
		var at:Vector2=m.dest
		var hit:=Color(1.,.9,.61,1.-t)
		for side:float in [-1.,1.]:
			var angle:float=axis.angle()+side*(.84+.88*t)
			c.draw_arc(at,10.+26.*t,angle-.76,angle+.76,9,hit,2.)
		_dust(c,at+axis*5.,-axis,t,5)
	if m.state=="warn" and m.kind=="goat" and age>.21:
		_dust(c,p+m.lane.axis*7. if m.get("lane")!=null else p,Vector2.DOWN.rotated(-PI*.25*m.facing),fmod((age-.21)*2.7,1.),3)
	if m.state=="warn" and m.kind=="boar" and Living.Atlas.DATA.has("boar"):
		var axis:=Vector2.DOWN.rotated(-PI*.25*m.facing)
		var drag:=fposmod(age*2.,1.)
		if drag>.19:
			var toe:Vector2=p+(axis*11.-axis.orthogonal()*9.)*Vector2(1.,.565)*m.size
			_dust(c,toe,axis,(drag-.19)/.81,3)
	var factor:=1.-.28*sin(age*PI) if m.state=="windup" or airborne else 1.
	var width:float=FOOT[m.kind]*m.size*factor
	var at:Vector2=(p-Vector2(0,4)*m.size).round()
	_shadow(c,at+Vector2(2,0),width*1.18,Color("3923314a"))
	_shadow(c,at,width*.84,Color("281c3267"))

func _dust(c:Node2D,p:Vector2,axis:Vector2,age:float,n:int)->void:
	for i in n:
		var t:=fmod(age+i*.32,1.)
		var at:=p-axis*(2.+t*19.)+axis.orthogonal()*(i%2*2.-1.)*(5.+i*.84)
		at.y-=sin(t*PI)*5.
		var radius:=2.+t*3.
		c.draw_circle(at.round(),radius,Color(.99,.84,.58,.7*(1.-t)))
		c.draw_line(at.round()-Vector2(radius*.4,1.),at.round()+Vector2(radius*.4,-1.),Color(1.,1.,.79,.67*(1.-t)),1.)

# The ground chips hide under the goat's feet on short charges. A few
# angular flecks at horn height distinguish striking rock from a crew hit.
func _stone_chips(c:Node2D,m:Dictionary)->void:
	var t:float=m.timer/.26
	var axis:=Vector2.DOWN.rotated(-PI*.25*m.contact_face)
	var horn:Vector2=m.pos+(axis*Vector2(23.,12.)-Vector2(0,23))*m.size
	for j in 5:
		var ray:=Vector2.from_angle(j*1.24+.28)
		var at:Vector2=horn+ray*(3.+t*(13.+j*2.))
		at.y-=sin(PI*t)*(7.+j%3*4.)
		var d:float=3+j%2
		c.draw_rect(Rect2(at.round(),Vector2(d,d)),Color(.27,.24,.31,1.-t))
		c.draw_rect(Rect2(at.round(),Vector2(d-1.,2.)),Color(1.,.94,.72,1.-t))
	if t<.4:
		c.draw_line(horn-Vector2(4,0),horn+Vector2(4,0),CREAM,2.)
		c.draw_line(horn-Vector2(0,5),horn+Vector2(0,5),Color.WHITE,2.)

func carcass(c:Node2D,m:Dictionary,phase:float=1.)->void:
	var p:Vector2=m.pos
	_shadow(c,p,FOOT[m.kind]*1.24*m.size,Color("39233173"))
	Living.draw(c,m.kind,p,m.facing,m.size,"down",phase,m.tint*Color("ead7ca"))
	if phase>=1. and m.kind=="hare":
		# A small tuft catches the light. No inventory icon above the body.
		var at:Vector2=p+Vector2(12,1)*m.size
		for i in 3:
			c.draw_line(at,at+Vector2(1.+i*2.,-4.+i),CREAM,2.)
		_spark(c,at+Vector2(3,-8),Time.get_ticks_msec()*.001+m.id*1.7)

static func running(m:Dictionary)->bool:
	return m.state in ["chase","hunt","flee"] or (m.state=="roam" and m.tamed and m.get("catch_up",false))

func _living(c:Node2D,m:Dictionary,p:Vector2,tint:Color,overlap:Vector2,idle_clock:float=-1.)->void:
	if idle_clock<0.:idle_clock=m.timer
	var contact:=contact_pose(m)
	if contact!="":
		# Phase .50 is cel 6 for both the glider's 12-frame actions and
		# the goat's authored horn strike (Living maps the 14-cell clip).
		Living.draw(c,m.kind,p,m.contact_face,m.size,contact,.5,tint,overlap)
		return
	var phase:=clampf(m.timer/maxf(.001,m.duration),0.,1.)
	var act:="idle"
	match m.state:
		"browse","bank","roam","home","curious","scavenge","prowl","chase","hunt","flee":
			var run:=running(m)
			act="run" if run else ("prowl" if m.state=="prowl" and m.kind=="glider" else "walk")
			var step:float=Living.RUN[m.kind] if run else Living.STEPS[m.kind]
			phase=m.gait if m.has("gait") else m.stride*16./step
		"alert","alarm","sense","circle":act="alert"
		"warn","windup":act="warn"
		"rush":
			act="rush"
			if m.kind=="goat":phase=fposmod(m.stride*16./Living.RUN.goat,1.)
			elif m.kind=="glider":phase=leap_phase(m)
		"pounce","thrust","attack":act="attack"
		"stun":
			act="stun"
			if m.kind=="goat" and m.get("lane")!=null and m.get("contact_frame",-1)>=0:
				# The valley charges through the wind-up. After the held F6
				# contact, let the horns rise through F7..12 before the
				# stagger. Its first cel is the same low pose as the hit.
				# Keep the original stun deadline and let hurt interrupt.
				const LIFT_END:=.29
				if m.timer<LIFT_END:
					var lift:=inverse_lerp(.067,LIFT_END,m.timer)
					var frame:=clampi(7+floori(lift*6.),7,12)
					act="attack"
					phase=.5+(frame-6.)/14.
				else:
					var settle:float=(m.timer-LIFT_END)/maxf(.001,m.duration-LIFT_END)
					phase=lerpf(1./8.,1.,settle)
		"drink","graze","dig","eat","rest","sniff":
			act="rest" if m.state=="rest" else ("sniff" if m.state=="sniff" and m.kind=="neck" else "graze")
			phase=m.timer/(2.12 if m.kind=="neck" else 1.46)
		_:phase=idle_clock/(2.18 if m.kind=="neck" else 1.36)+m.id*.17
	var facing:int=m.facing
	var flinch:bool=m.hurt>0. and m.get("flinch",false)
	# Being hit can start a new warning on the next tick. Keep the
	# brief recoil readable while the ground cue starts on schedule.
	if m.hurt>0. and (flinch or m.state not in ["warn","rush","pounce","thrust"]):
		act="hurt"
		phase=1.-m.hurt/.21
		if flinch:
			# A long neck switching from facing the blade to running
			# away would jump two body lengths in one mirrored cel.
			# Turn through the authored octants during the recoil.
			var turn:int=posmod(facing-m.hit_face+4,8)-4
			if turn== -4 and m.hit_face>4:turn=4
			facing=posmod(m.hit_face+roundi(turn*smoothstep(.16,.79,phase)),8)
			# A retreating body already moves away from the blade.
			if p==m.hit_origin:p+=m.hit_shift*sin(PI*phase)
	Living.draw(c,m.kind,p,facing,m.size,act,phase,tint,overlap)

func _beast(c:Node2D,m:Dictionary,p:Vector2,tint:Color,idle_clock:float=-1.)->void:
	if idle_clock<0.:idle_clock=m.timer
	# The first swing may start a warning on the very next tick. Draw
	# the original recoil cels over that opening, not over a committed tusk.
	var recoil:bool=m.kind=="boar" and m.hurt>0. and m.get("flinch",false)
	if m.kind=="boar" and Living.Atlas.DATA.has("boar") and not recoil and (m.hurt<=0 or m.state in ["warn","thrust","stun"]):
		var pose:=""
		var age:=clampf(m.timer/maxf(.001,m.duration),0.,1.)
		match m.state:
			"browse","bank","scavenge","roam","home","curious":
				pose="walk"
				age=m.stride
			"flee","chase":
				pose="run"
				age=m.stride*16./Living.RUN.boar
			"sense","alarm","alert":pose="alert"
			"warn","stun":pose=m.state
			"thrust":
				pose="attack"
				# Reserve contact for the splash on transition to stun.
				age*=7./8.
			"eat":pose="scraps"
			"graze","drink","dig","rest":
				pose="graze" if m.state=="drink" else m.state
				age=fposmod(m.timer/(1.25 if pose=="dig" else 1.79),1.)
			_:
				pose="idle"
				age=idle_clock/1.74+m.id*.19
		if Living.Atlas.DATA.boar.actions.has(pose):
			Living.draw(c,"boar",p,m.facing,m.size,pose,age,tint)
			return
	# A rear bite sends the fleeing hare forward. Keep the original
	# backward recoil for frontal hits and all other waking animations.
	if m.kind=="hare" and m.state=="startle" and m.hurt>0.:
		var escape:=Vector2.DOWN.rotated(-PI*.25*m.facing)
		var away:Vector2=m.pos-m.dest
		if away.dot(escape)>0.:
			Living.draw(c,"hare",p,m.facing,m.size,"bolt",1.-m.hurt/.22,tint)
			return
	# Keep the previous ear-prick/startle and short hop clips. A fleeing
	# hare now pushes off on the hind legs over a longer stride.
	if m.kind=="hare" and m.hurt<=0 and Living.Atlas.DATA.hare.actions.has("run"):
		match m.state:
			"idle","graze","drink","rest","flee":
				var pose:String="run" if m.state=="flee" else ("graze" if m.state=="drink" else m.state)
				var age:float=m.stride*16./Living.RUN.hare if pose=="run" else m.timer/(1.18 if pose=="graze" else 1.83)
				if pose=="idle":age=idle_clock/1.83+m.id*.13
				Living.draw(c,"hare",p,m.facing,m.size,pose,age,tint)
				return
	var lib:SpriteFrames=Frames[m.kind]
	var act:="idle"
	match m.state:
		"browse","bank","scavenge","roam","home","chase","curious","flee","hunt","prowl":act="walk"
		"sense","warn","drink","alert":act="sense"
		"thrust":act="attack"
		"graze","dig":act="special"
		"stun","alarm","startle":act="startle"
	var t:float=m.timer
	if m.hurt>0:
		act="hurt"
		t=(.21-m.hurt)*3.
	var face:int=m.facing
	if recoil:
		face=m.hit_face
		if p==m.hit_origin:p+=m.hit_shift*sin(PI*(1.-m.hurt/.21))
	var clip:=StringName(act+"_"+Sheet.DIRECTIONS[face])
	var count:=lib.get_frame_count(clip)
	var frame:=floori(t*lib.get_animation_speed(clip))
	if act=="walk":frame=floori(m.stride*count)
	elif act=="hurt":frame=clampi(floori((1.-m.hurt/.21)*count),0,count-1)
	elif act=="startle" and m.state in ["startle","alarm"]:
		frame=mini(floori(t*count/maxf(.001,m.duration)),count-1)
	var tex:=lib.get_frame_texture(clip,frame%count if lib.get_animation_loop(clip) else mini(frame,count-1))
	var scale:float=roundf(m.size*80.)/80.
	if m.state=="rest":p.y+=2*sin(t*3)
	c.draw_texture_rect(tex,Rect2((p-Vector2(40,64)*scale).round(),Vector2.ONE*roundf(80.*scale)),false,tint)

func _bug(c:Node2D,m:Dictionary,p:Vector2,tint:Color,idle_clock:float=-1.)->void:
	if idle_clock<0.:idle_clock=m.timer
	if Living.Atlas.DATA.has("bug"):
		if m.state=="eat" and contact_pose(m)=="pulse":
			Living.draw(c,"bug",p,m.contact_face,m.size,"pulse",0.,tint)
			return
		var action:="idle"
		var phase:=clampf(m.timer/maxf(.001,m.duration),0.,1.)
		if m.state in WALK:
			var fast:bool=m.state in ["flee","chase","hunt"] or (m.tamed and m.state=="roam")
			action="run" if fast else "walk"
			phase=m.stride*16./(Living.RUN.bug if fast else Living.STEPS.bug)
		elif m.state in ["warn","windup","pulse","stun","alert","dig"]:
			action=m.state
		elif m.state=="rush":
			action="rush"
			if m.get("lane")!=null:phase=m.lane.progress/maxf(1.,m.lane.distance)
		elif m.state=="pounce":
			# The wild hunt uses a short jaw thrust, not the long warning
			# and slide used against the crew. Land the stretched jaw
			# at 0.50, then use the same folded recovery as a landing.
			if phase<.50:
				action="dig"
				phase=.10+phase*1.08
			else:
				action="pulse"
				phase=phase*2.-1.
		elif m.state in ["eat","drink","graze","rest"]:
			action="rest" if m.state=="rest" else "graze"
			phase=m.timer/1.38
		elif m.state in ["sense","alarm"]:action="alert"
		else:phase=idle_clock/1.41+m.id*.19
		# On a landed rush m.hurt signals impact too. Preserve the attack
		# pose through the hop and the actual damage frame, even on a hit.
		if m.hurt>0. and not m.state in ["rush","pulse","warn","windup","stun","pounce"]:
			action="hurt"
			phase=1.-m.hurt/.21
		if m.react>0.:
			if m.good:p.y-=sin(m.react/.68*PI)*7.
			else:p.x+=sin(m.react/.68*PI*4.)*4.
		Living.draw(c,"bug",p,m.facing,m.size,action,phase,tint)
		return
	# Old six-pose strip remains available when importing earlier packs.
	var frame:=0
	var scale:float=m.size*1.03
	if m.state in WALK:p.y-=absf(sin(m.stride*PI))*3.
	if m.state in ["dig","eat"]:p.x+=sin(32.*m.timer)*2.0
	if m.state=="hunt":frame=2
	if m.state=="alert":frame=1
	if m.state=="warn":
		frame=1
		p-=m.lane.axis*sin(m.timer*14.)*2.
	elif m.state in ["rush","pulse"]:frame=2
	elif m.state=="windup":
		frame=4
		p.y-=sin(PI*m.timer/m.duration)*18.
	elif m.state=="stun":frame=3
	if m.hurt>0:frame=4 if m.hurt>.1 else 5
	if m.react>0:
		if m.good:p.y-=sin(m.react/.68*PI)*7
		else:p.x-=sin(m.react/.68*PI)*6
	var extent:=Vector2(-64 if m.left else 64,64)*scale
	var dest:=Rect2((p-Vector2(32,56)*scale).round(),extent.round())
	c.draw_texture_rect_region(BUG,dest,Rect2(frame*64,0,64,64),tint)

func _text(c:Node2D,p:Vector2,text:String,color:Color)->void:
	var s:=16
	var base:=p.round()-Vector2(65,0)
	c.draw_string_outline(c.font,base,text,HORIZONTAL_ALIGNMENT_CENTER,130,s,4,INK)
	c.draw_string(c.font,base,text,HORIZONTAL_ALIGNMENT_CENTER,130,s,color)

func _friend_point(p:Vector2,top:Vector2,w)->Vector2:
	var marker:=top-Vector2(0,6)
	# At the landing the little digger may park directly in front of Nico.
	# Keep its badge clear of both faces, even when the other crew is nearby.
	for actor in w.f.crew:
		var gap:Vector2=marker-actor.pos
		if absf(gap.x)>42. or gap.y< -68. or gap.y>22.:continue
		var low:=p+Vector2(0,30)
		var vacant:bool=low.y<w.f.bounds().end.y-76./w.f.zoom
		var above:float=actor.pos.y-76.
		for other in w.f.crew:
			if absf(low.x-other.pos.x)>42.:continue
			if low.y>=other.pos.y-68. and low.y<=other.pos.y+22.:
				vacant=false
				above=minf(above,other.pos.y-76.)
		return low if vacant else Vector2(p.x,above)
	return marker

func _nearby_wildlife(m:Dictionary,w)->Vector2:
	# The grazers stand upright. Test a segment from shoulder to crown,
	# not the whole 90 px sprite rectangle. Only living, currently visible
	# neighbours may change opacity, never an undiscovered animal in fog.
	var foot:Vector2=m.pos
	var scale:float=m.size
	var axis:=Vector2.DOWN.rotated(-PI*.25*m.facing)
	var low:bool=m.state in ["graze","drink","rest","thrust","warn"]
	var shoulder:=foot-Vector2(0,21.*scale)
	var crown:=foot+(axis*Vector2(34.,18.)-Vector2(0.,26. if low else 57.))*scale
	var overlap:=Vector2(INF,1.)
	for k in w.awake:
		var other:Dictionary=w.all[k]
		if k==m.id or other.dead or other.kind=="neck":continue
		var delta:Vector2=foot-other.pos
		if delta.y<0. or delta.y>75.*scale or absf(delta.x)>57.*scale:continue
		var center:Vector2=other.pos-Vector2(0,HEIGHT[other.kind]*.38*other.size)
		var gap:=Geometry2D.get_closest_point_to_segment(center,shoulder,crown).distance_squared_to(center)
		if gap>1024.*scale*scale or not w.f.visible_at(other.pos):continue
		var shade:=.18+.82*smoothstep(9.,32.,sqrt(gap)/scale)
		if shade<overlap.y:overlap=Vector2(center.y,shade)
	return overlap

# When the prey is closer to the camera its health bar can cover
# the attacker's face. Only respond to a visible, active pursuer.
static func prey_marker(top:Vector2,m:Dictionary,w)->Vector2:
	if m.hunter<0 or m.hunter>=w.all.size():return top
	var attacker:Dictionary=w.all[m.hunter]
	if attacker.dead or attacker.prey!=m.id:return top
	var delta:Vector2=m.pos-attacker.pos
	if delta.y<=0. or delta.y>66. or absf(delta.x)>46.:return top
	if not w.f.visible_at(attacker.pos):return top
	var cap:float=attacker.pos.y-HEIGHT[attacker.kind]*attacker.size-3.
	# The active animal may also have its own injury bar.
	if attacker.hp<attacker.max_hp:cap-=12.
	return Vector2(top.x,minf(top.y,cap))

# Keep the attacker's 48 px bar away from the attacked worker's face,
# 32 px gauge and selection arrow. Don't displace the actual animal.
static func attack_marker(top:Vector2,crew:Array)->Vector2:
	var left:=top.x
	var right:=top.x
	var cap:=top.y
	for actor in crew:
		var p:Vector2=actor.pos
		if top.y<p.y-90. or top.y>p.y+12.:continue
		if absf(top.x-p.x)<45.:
			left=minf(left,p.x-45.)
			right=maxf(right,p.x+45.)
			cap=minf(cap,p.y-92.)
	if left==right:return top
	# If both crew are clustered, avoid moving into the second worker.
	for actor in crew:
		var p:Vector2=actor.pos
		if top.y<p.y-90. or top.y>p.y+12.:continue
		if absf(left-p.x)<45.:left=p.x-45.
		if absf(right-p.x)<45.:right=p.x+45.
	if minf(top.x-left,right-top.x)>38.:return Vector2(top.x,cap)
	return Vector2(left if top.x-left<right-top.x else right,top.y)

# One small exhale at the end of the bite. Leaving the label on for the
# whole cooldown would cover the animal, especially when it resumes walking.
static func meal_phase(m:Dictionary,w)->float:
	if m.kind!="glider" or m.state!="eat" or m.duration<=0. or m.timer>=m.duration:return -1.
	var progress:float=m.timer/m.duration
	if progress<.35 or w.meal_pause(m)<=0.:return -1.
	return (progress-.35)/.65

func _meal(c:Node2D,m:Dictionary,w,top:Vector2)->void:
	# A resting hunter behind the meal can sit directly under the visitor's
	# label. Let the caption sit on the visitor's open side in that case.
	if m.kind=="boar":
		for k in w.awake:
			var other:Dictionary=w.all[k]
			if k==m.id or other.dead or other.kind not in ["glider","boar"]:continue
			var d:Vector2=other.pos-top
			if d.y< -24. or d.y>52. or absf(d.x)>46. or not w.f.visible_at(other.pos):continue
			top.x=other.pos.x+(-58. if d.x>0. else 58.)
			top.y+=10.
			break
		top=attack_marker(top,w.f.crew)
	var phase:=meal_phase(m,w)
	if phase<0.:
		_text(c,top,"食事中",CREAM)
		return
	var lift:=roundf(sin(phase*PI)*5.)
	var point:=attack_marker(top-Vector2(0,4.+lift),w.f.crew)
	_text(c,point,"満腹",JADE)
	if phase>=.65:return
	for side:float in [-1.,1.]:
		var a:=(point+Vector2(side*(19.+phase*12.),-6.-lift)).round()
		var b:=a+Vector2(side*4.,-3.)
		c.draw_line(a,b,INK,4.)
		c.draw_line(a,b,JADE,2.)

func sprite(c:Node2D,m:Dictionary,w)->void:
	var p:Vector2=m.pos
	var shade:Color=m.tint
	if m.hurt>0.1:shade=Color("ffa997")
	var top:=p-Vector2(0,HEIGHT[m.kind]*m.size)
	var overlap:=Vector2(INF,1.)
	if m.kind=="hare" and (m.hp<m.max_hp or m.state in ["flee","alarm"]):
		top=prey_marker(top,m,w)
	if m.kind in ["goat","glider"] and m.target>=0:
		if m.kind=="glider":
			if m.state=="rush":top.y-=11.*sin(PI*leap_phase(m))
			elif contact_pose(m)=="rush":top.y-=11.
		top=attack_marker(top,w.f.crew)
		# At close quarters avoid swallowing the worker's entire face
		# behind the goat's horns or the glider's upper wing.
		for actor in w.f.crew:
			var delta:Vector2=p-actor.pos
			if delta.y<0. or delta.y>37.*m.size:continue
			var alpha:=.6+.4*smoothstep(17.,35.,absf(delta.x)/m.size)
			if alpha<overlap.y:overlap=Vector2(actor.pos.y-25.,alpha)
	# A long neck can lean over someone standing a step uphill. Lift its cue
	# above the crew's marker, and soften only the overlapping foreground.
	if m.kind=="neck":
		overlap=_nearby_wildlife(m,w)
		for actor in w.f.crew:
			var d:Vector2=p-actor.pos
			if absf(d.x)>77. or d.y<0. or d.y>110.*m.size:continue
			if not m.tamed and top.y>actor.pos.y-76.:
				top.y=actor.pos.y-76.
			var low:bool=m.state in ["warn","thrust"]
			var cover:float=(1.-smoothstep(34. if low else 23.,61. if low else 52.,absf(d.x)/m.size))*(1.-smoothstep(44.,77.,d.y/m.size))
			shade.a=minf(shade.a,1.-.5*cover)
	# Keep the breathing cycle independent of behaviour deadlines.
	# A visible hunter might still be waiting for the crew to come close.
	var idle_clock:float=w.f.clock
	if m.kind=="bug":_bug(c,m,p,shade,idle_clock)
	elif m.kind in ["goat","glider","neck"]:_living(c,m,p,shade,overlap,idle_clock)
	else:_beast(c,m,p,shade,idle_clock)
	if m.kind=="goat" and m.state=="stun" and m.get("crashed",false) and m.timer<.26 and m.has("contact_face"):
		_stone_chips(c,m)
	var feeding:bool=m.state=="eat" and contact_pose(m).is_empty()
	if feeding and m.kind=="boar":
		# Two small, separate puffs when the snout goes down, not a
		# continuous spray from the centre of a standing animal.
		var phase:float=12.*m.timer/maxf(.001,m.duration)
		var dt:float=phase-(5. if phase>=5. else 2.)
		if dt>=0. and dt<2.4:
			var axis:=Vector2.DOWN.rotated(-PI*.25*m.facing)
			var origin:Vector2=p+(axis*Vector2(32.,16.)-Vector2(0,5))*m.size
			for j in 3:
				var v:=clampf(dt/2.4-.13*j,0.,1.)
				if v<=0. or v>=1.:continue
				var chip:Vector2=origin+Vector2((j-1.)*(4.+v*8.),-sin(PI*v)*(7.+j))
				c.draw_rect(Rect2(chip.round(),Vector2.ONE*2),Color("f8ca8e") if j!=1 else CREAM)
	elif m.state=="dig" or feeding:
		var axis:=Vector2.DOWN.rotated(-PI*.25*m.facing)
		var nose:Vector2=p+axis*Vector2(18.,9.)*m.size
		for i in 5:
			var v:=fmod(m.timer*1.7+i*.22,1.)
			c.draw_rect(Rect2((nose+Vector2((i-2)*(4+v*5),-sin(PI*v)*11)).round(),Vector2.ONE*(2+i%2)),CREAM if m.state=="eat" else Color("e5a365"))
	elif m.state=="drink":
		var t:=fmod(m.timer*1.3,1.)
		var center:=p+Vector2.DOWN.rotated(-PI*.25*m.facing)*Vector2(21.,10.)
		for j in 12:
			var q:=(center+Vector2.from_angle(j*TAU/12.)*Vector2(16.,6.)*t).round()
			c.draw_rect(Rect2(q,Vector2(2,1)),Color(.75,1.,.96,1.-t))
	elif m.state=="prowl" and m.kind=="glider":
		# Only a few disturbed blades in front of the stalking animal.
		for i in 6:
			var base:Vector2=p+Vector2((i-2.5)*7.,2.-absf(i-2.5)*2.)*m.size
			var tip:=base+Vector2((i-2.5)*1.9+sin(i*2.4+m.timer*13.)*3.2,-6.-i%3*3.)
			c.draw_line(base.round(),tip.round(),Color("40602b"),3.)
			c.draw_line(base.lerp(tip,.35).round(),tip.round(),Color("dfec72"),1.5)
	if (m.rare or m.seam) and m.target<0:_spark(c,(p-Vector2(9,31)*m.size).round(),w.f.clock+m.id)
	if (m.target>=0 and m.kind!="neck") or (m.hp<m.max_hp and not m.tamed):
		c.draw_rect(Rect2(top-Vector2(24,0),Vector2(48,7)),INK)
		c.draw_rect(Rect2(top-Vector2(23,-1),Vector2(46*m.hp/m.max_hp,5)),Color("ff8364"))
	if m.bond and not m.tamed:
		c.draw_rect(Rect2(top-Vector2(24,-7),Vector2(48,5)),INK)
		c.draw_rect(Rect2(top-Vector2(23,-8),Vector2(.46*m.bond,3)),JADE)
	if m.react>0:
		_text(c,top-Vector2(0,16.),("♥ ＋" if m.good else "＋")+str(m.gain),JADE if m.good else GOLD)
	elif m.kind=="neck" and m.state=="warn":_text(c,top-Vector2(0,6),"鼻で押すよ",GOLD)
	elif m.kind=="neck" and m.state=="alert":_text(c,top-Vector2(0,5),"？",GOLD)
	elif m.state in ["warn","windup"]:
		if m.hurt>0 and m.damage>0 and m.get("flinch",false):
			_text(c,top-Vector2(0,9),"！ -"+str(m.damage),CREAM)
		else:_text(c,top-Vector2(0,6),"！",Color("ffad87"))
	elif m.state=="alert":_text(c,top-Vector2(0,5),"！ 離れよう",GOLD)
	elif m.hurt>0 and m.damage>0:_text(c,top-Vector2(0,14.-m.hurt*42),"-"+str(m.damage),CREAM)
	elif m.tamed:_text(c,_friend_point(p,top,w),"仲間",JADE)
	elif m.state=="hunt":_text(c,top,"狩り",GOLD)
	elif feeding:_meal(c,m,w,top)
	elif m.state=="alarm":_text(c,top,"！",CREAM)
	elif m.state=="flee":_text(c,top,"逃走",CREAM)
	elif m.target>=0:_text(c,top-Vector2(0,4),"追跡" if m.state=="chase" else "",Color("ffad87"))
	elif m.seam:_text(c,top-Vector2(0,6),"★ 金殻" if m.rare else "琥珀斑",GOLD)
	elif m.rare:_text(c,top-Vector2(0,6),"★",GOLD)
	elif m.state=="rest":_text(c,top+Vector2(8,-sin(m.timer*3)*3.),"z",CREAM)
	elif m.state=="curious":_text(c,top-Vector2(0,3), "？",GOLD)
	if w.f.selected=="mob" and w.f.target==m.id and not m.studied and not m.tamed and m.study>0 and m.target<0 and m.state!="feed":
		var origin:Vector2=(p+Vector2(-19,12)).round()
		c.draw_rect(Rect2(origin,Vector2(38,5)),INK)
		c.draw_rect(Rect2(origin+Vector2.ONE,Vector2(36.*m.study/w.STUDY_SECONDS,3)),GOLD)
	if m.state=="feed":
		var t:float=clampf((m.timer-Tame.SHOW_FOOD)/Tame.FLIGHT,0,1)
		var side:=lerpf(46,18,t)
		var at:Vector2=(w.thrown_from-Vector2(0,53)).lerp(p-Vector2(0,18),t)
		at.y-=sin(t*PI)*37
		c.draw_texture_rect(FOOD if w.food==Tame.FAVORITE else MEAT,Rect2(at-Vector2.ONE*side/2.,Vector2.ONE*side),false)

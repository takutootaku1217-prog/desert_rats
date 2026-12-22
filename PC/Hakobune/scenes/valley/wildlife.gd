extends RefCounted
## Animation follows the encounter state, not the render frame rate.
const Tame := preload("taming.gd")
const P := Tame.Phase
const A := Tame.Attack
const Combo := Tame.Combo
const Motion := preload("res://scenes/canyon/components/quarry_mining_visual.gd")
const FONT := preload("art/valley-ui.otf")
const FOOD := preload("res://assets/resources/item_food.png")
const MEAT := preload("res://assets/resources/item_meat.png")
const FILES := {"bug":4,"dash":4,"hurt":2,"horn":4,"mossback":4}
# Only the east-facing poses of the supplied motion examples are available
# locally. Keep them separate from the actual 8-column production sheets.
const EAST := preload("art/bug-east-reference.png")
const MARK := Color("153434ee")
const LEFT := [5,6,7]
const ANIMATIONS := ["bug","dash","hurt"]
enum Strip { WALK, CHARGE, HIT }
var sheets := {}
var herd := [
	{"id":"horn","label":"砂襟角獣","a":Vector2(216,388),"b":Vector2(348,340),"speed":0.29},
	{"id":"mossback","label":"苔背の貯水獣","a":Vector2(368,596),"b":Vector2(452,560),"speed":0.39}]
var time := 0.0
var sunlight := false

func _init() -> void:
	for id in FILES:
		var path := "res://scenes/valley/art/%s.png" % id
		if not ResourceLoader.exists(path): continue
		var texture := load(path) as Texture2D
		if texture and texture.get_width() == 512 and texture.get_height() == 64*FILES[id]:
			sheets[id] = texture


func tick(delta: float) -> void:
	time += delta


func _shadow(g,center: Vector2,radius: float) -> void:
	g.draw_set_transform(center,0,Vector2(1,0.42))
	g.draw_circle(Vector2.ZERO,radius,Color("30213285"))
	g.draw_set_transform(Vector2.ZERO)


func _marker(g,center: Vector2,label: String,color: Color) -> void:
	var width := FONT.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,12).x
	g.draw_rect(Rect2(center-Vector2(width/2+5,40),Vector2(width+10,19)),MARK)
	g.draw_string(FONT,center-Vector2(width/2,26),label,HORIZONTAL_ALIGNMENT_LEFT,-1,12,color)


static func region(heading: int,frame: int) -> Rect2:
	return Rect2(64*heading,64*frame,64,64)


func _herd(g) -> void:
	for h in herd:
		var phase: float = time*h.speed
		var foot: Vector2 = h.a.lerp(h.b,(1.0-cos(phase))/2.0)
		var dir := Motion.heading((h.b-h.a)*signf(sin(phase)))
		# Missing legacy sheets should not leave a walking nameplate with no animal.
		if not sheets.has(h.id):continue
		_shadow(g,foot,12)
		g.draw_texture_rect_region(sheets[h.id],Rect2(foot-Vector2(32,56),Vector2(64,64)),
				region(dir,int(time*7)%4))


# Four dash poses = look, brace, charge, recover. A hit replaces recovery
# with two non-looping recoil poses. Only actual travel cycles walk frames.
static func pose(c) -> Vector2i:
	match c.phase:
		P.WARN:
			match c.attack_kind():
				A.STAMPEDE:
					# Two pawing strokes, then lock into the low sprint.
					if c.timer < 1.0 and fmod(c.timer,0.5)<0.25: return Vector2i(Strip.CHARGE,3)
				A.LEAP:
					if c.timer < 0.62: return Vector2i(Strip.HIT,0)
			return Vector2i(Strip.CHARGE,1)
		P.WINDUP:
			if c.combo_level()==Combo.SWEEP: return Vector2i(Strip.CHARGE,1)
			return Vector2i(Strip.HIT,0 if c.timer<c.pulse().delay*0.8 else 1)
		P.PULSE: return Vector2i(Strip.CHARGE,2 if c.timer<0.13 else 3)
		P.RUN: return Vector2i(Strip.CHARGE,2)
		P.STUN:
			if c.knocked != "" or c.lane.wall:
				return Vector2i(Strip.HIT,0 if c.timer < Tame.STUN_TIME*0.5 else 1)
			return Vector2i(Strip.CHARGE,3)
		P.RESET, P.DIG:
			if (c.phase == P.RESET and c.pos != Tame.HOME) or not c.route.is_empty():
				return Vector2i(Strip.WALK,int(c.elapsed*8)%4)
	return Vector2i.ZERO


func _dust(g,foot: Vector2,axis: Vector2,t: float) -> void:
	for i in 5:
		var p := foot - axis*(9+float(i%3)*4+t*12)
		p += Vector2((i-2)*2,-sin(PI*t)*(3+i%3*3))
		g.draw_circle(p,1.7+2*t,Color(1.0,0.87,0.57,0.85*(1-t)))


func _bug(g,c) -> void:
	if c.phase==P.DEFEATED: return
	var foot: Vector2 = c.pos
	var lift := 0.0
	var pitch := 0.0
	if c.phase==P.WARN:
		match c.attack_kind():
			A.STAMPEDE:
				if c.timer<1.0:
					var step := fmod(c.timer,0.5)*2.0
					foot -= c.lane.axis*sin(PI*step)*4
					if step>0.5: _dust(g,foot,c.lane.axis,step*2.0-1.0)
			A.LEAP:
				# Rear up and settle before launch. All three attacks sweep
				# the same grounded lane, including during the airborne pose.
				pitch = -0.3*sin(PI*minf(1.0,c.timer/0.62))
				if c.timer>0.62: pitch = 0.12
	elif c.phase==P.RUN:
		foot -= c.lane.axis*7
		var t: float = c.lane.progress / maxf(1.0,c.lane.distance)
		if c.attack_kind()==A.LEAP:
			lift = 19*sin(PI*t)
			pitch = -0.3*cos(PI*t)
		elif c.attack_kind()==A.STAMPEDE:
			_dust(g,foot,c.lane.axis,fmod(c.timer*9.0,1.0))
	elif c.phase==P.WINDUP:
		var t: float = c.timer/c.pulse().delay
		match c.combo_level():
			Combo.SWEEP:
				pitch = -0.24*sin(PI*t)
				foot -= c.pos.direction_to(c.hunter)*4.0*sin(PI*t)
			Combo.DOUBLE:
				pitch = -0.4*sin(PI*t)
				lift = 6.0*sin(PI*t)
			Combo.QUAKE:
				lift = (27 if c.pulse_index==0 else 38)*sin(PI*t)
				pitch = -0.46*cos(PI*t)
	elif c.phase==P.PULSE:
		var t: float = c.timer/Tame.PULSE_SHOW
		if c.combo_level()==Combo.SWEEP:
			foot += c.pos.direction_to(c.hunter)*6.0*sin(PI*t)
		else:
			lift = -2.0*(1.0-t)
	if c.phase == P.REACT:
		var beat := sin(PI*minf(c.timer/0.4,1.0))
		if c.food == Tame.FAVORITE: lift = beat*7
		else: foot += c.hunter.direction_to(c.pos)*beat*6
	if c.phase == P.DIG and c.route.is_empty(): foot.x += sin(c.timer*31)*3
	if c.phase in [P.PRESSURE,P.WARN] and c.elapsed-c.last_hit<0.15:
		var stagger := sin(PI*(c.elapsed-c.last_hit)/0.15)
		foot += c.hunter.direction_to(c.pos)*stagger*2.6
		pitch -= stagger*0.10
	var action := pose(c)
	var id: String = ANIMATIONS[action.x]
	var dir: int = c.direction
	var scale := 0.72
	var texture: Texture2D
	var source: Rect2
	var flip := false
	if sheets.has(id):
		texture = sheets[id]
		source = region(dir,action.y)
	elif id == "bug" and sheets.has("dash"):
		texture = sheets.dash
		source = region(dir,0)
	else:
		texture = EAST
		var index := 4+action.y if id == "hurt" else (action.y if id == "dash" else 0)
		source = region(index,0)
		flip = dir in LEFT
	# Align the nose with the leading collision edge, including on the last
	# frame before contact. The shadow stays on the ground during the hop.
	if sunlight:
		g.draw_set_transform(foot.round(),0,Vector2(1,0.36))
		for n in 5: g.draw_circle(Vector2(4.0-n*0.8,0),19.0-n*2.25,Color("30213221"))
		g.draw_set_transform(Vector2.ZERO)
	else:
		_shadow(g,foot,14)
	if c.phase == P.STUN and c.knocked != "":
		lift = 4.0*sin(PI*minf(c.timer/0.25,1.0))
	var size := 64.0*scale
	g.draw_set_transform((foot-Vector2(0,lift)).round(),-pitch if dir in LEFT else pitch,Vector2(-1 if flip else 1,1))
	g.draw_texture_rect_region(texture,Rect2(-size/2,-56*scale,size,size),source)
	g.draw_set_transform(Vector2.ZERO)
	if c.phase in [P.WILD,P.FRIEND,P.DONE]:
		if not Rect2(64,66,1152,620).has_point(g.to_global(foot)):return
		_marker(g,foot-Vector2(0,26 if sunlight else 12),"仲間・トゲムシ" if c.field.joined else "砂掘りトゲムシ",
				Color("92ffda") if c.field.joined else Color("ffc77c"))


func _ground_attack(g,c) -> void:
	var radius: float = c.pulse().radius
	var at: Vector2 = c.pos
	var heavy: bool = c.combo_level()==Combo.QUAKE
	var rim := Color("ffd6a0") if not heavy else Color("ffb28d")
	if c.phase==P.WINDUP:
		var t: float = c.timer/c.pulse().delay
		g.draw_circle(at,radius,Color(0.84,0.09,0.12,0.22+0.22*t))
		g.draw_arc(at,radius,0,TAU,64,Color("c52335"),2.8)
		g.draw_arc(at,radius-2,0,TAU,64,rim,0.8)
		g.draw_arc(at,radius*t,0,TAU,64,Color("ffe0ad"),1.6)
		for i in 8:
			var d := Vector2.from_angle(TAU*i/8.0)
			g.draw_line(at+d*(radius-6),at+d*(radius-1),rim,2.2)
		return
	# The impact is resolved already. Particles and rings are visual only.
	var t: float = c.timer/Tame.PULSE_SHOW
	var reach := radius*(1.0-pow(1.0-t,3.0))
	rim.a = 1.0-t
	g.draw_circle(at,radius,Color(1,0.62,0.09,0.35*(1.0-t)))
	if c.combo_level()==Combo.SWEEP:
		var a := at.angle_to_point(c.hunter)-PI/2+t*TAU
		g.draw_arc(at,reach,a-PI*1.5,a,40,rim,4)
		g.draw_arc(at,reach*0.68,a-PI,a,24,rim,2)
	else:
		g.draw_arc(at,reach,0,TAU,56,rim,4 if heavy else 2)
		if heavy:
			g.draw_arc(at,reach*0.7,0,TAU,56,rim,2)
			for i in 10:
				var d := Vector2.from_angle((i+0.35)*TAU/10.0)
				var kink := d.orthogonal()*4
				g.draw_polyline([at+d*11,at+d*21+kink,at+d*28-kink,at+d*reach],
						Color(0.34,0.11,0.05,0.86*(1-t)),2.5)
	for i in 14:
		var dir := Vector2.from_angle((i+0.1)*TAU/14.0)
		var debris := at+dir*reach*(0.75+0.1*(i%3))
		debris.y -= (15.0 if heavy else 7.0)*sin(PI*t)
		g.draw_circle(debris,2+i%3,Color(0.98,0.75,0.42,0.9*(1-t)))


func warning(g,c) -> void:
	if c.phase in [P.WINDUP,P.PULSE]:
		_ground_attack(g,c)
		return
	if c.phase not in [Tame.Phase.WARN,Tame.Phase.RUN]: return
	var start: Vector2 = c.lane.center()
	var end: Vector2 = c.lane.tip()
	var normal: Vector2 = c.lane.axis.orthogonal()*Tame.Rush.RADIUS
	var red := Color("c91e32a6")
	if c.phase==P.WARN:
		var progress: float = clampf(c.timer/Tame.Rush.WARNING,0,1)
		red.a = 0.32+progress*0.36
		g.draw_line(start,end,Color("ff252782"),5)
		g.draw_line(start,start.lerp(end,progress),Color("ffef98"),3)
	for p in [start,end]: g.draw_circle(p,Tame.Rush.RADIUS,red)
	if start.is_equal_approx(end): return
	g.draw_colored_polygon([start+normal,end+normal,end-normal,start-normal],red)
	for n in [normal,-normal]:
		g.draw_line(start+n,end+n,Color("ff4730"),2)
	g.draw_line(start,end,Color("ffebbc"),1)
	for i in range(18,int(start.distance_to(end)),27):
		var v: Vector2 = start+c.lane.axis*i
		g.draw_polyline([v-normal*0.52,v+c.lane.axis*6,v+normal*0.52],Color("fff0bc"),2)


func paint_feedback(g,c) -> void:
	var p: Vector2 = c.hunter.round()
	var aim: Vector2 = c.hunter.direction_to(c.pos)
	if c.guarding():
		var a := aim.angle()
		var at := p-Vector2(0,14)
		g.draw_arc(at,18,a-1.03,a+1.03,12,Color("285e81"),5)
		g.draw_arc(at,20,a-1.03,a+1.03,12,Color("92eaff"),2)
		g.draw_arc(at,16,a-0.55,a+0.55,10,Color("dbfaff"),1)
	var since: float = c.elapsed-c.last_hit
	if since<0.17 and c.phase in [P.PRESSURE,P.WARN]:
		var spark: Vector2 = c.pos-aim*10-Vector2(0,12)
		var t := since/0.17
		for i in 5:
			var ray := Vector2.from_angle(i*TAU/5+0.24)
			g.draw_line(spark+ray*11*t,spark+ray*(7+7*t),Color(1.0,0.92,0.55,1.0-t),1.8)
	if c.phase == P.FEED:
		var progress := clampf((c.timer-Tame.SHOW_FOOD)/Tame.FLIGHT,0,1)
		var center: Vector2 = (p-Vector2(0,67)).lerp(c.pos-Vector2(0,10),progress)
		center.y -= sin(PI*progress)*31.0
		var size := lerpf(42,18,progress)
		var food := FOOD if c.food == Tame.FAVORITE else MEAT
		g.draw_texture_rect(food,Rect2(center-Vector2.ONE*size*0.5,Vector2.ONE*size),false)

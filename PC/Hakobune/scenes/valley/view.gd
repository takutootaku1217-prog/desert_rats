extends RefCounted
## All movement and interactions are owned by the visit, never by visibility.

const LAND := preload("art/valley.webp")
const SHIP := preload("res://assets/hull/field.png")
const Motion := preload("res://scenes/canyon/components/quarry_mining_visual.gd")
const ORE := preload("res://scenes/quarry_8dir/art/ore.png")
const CART := preload("res://assets/canyon_recovery/v2/props/item_handcart.png")
const BRAMBLE:=preload("art/bramble.png")
const VINES:=preload("res://assets/resources/item_vine.png")
const ART := {
	"fruit":BRAMBLE,"berries":BRAMBLE,"bower":BRAMBLE,"heartfruit":BRAMBLE,
	"vinebud":VINES,"vine":VINES,
	"rush":preload("res://assets/resources/item_tide_flax.png"),
	"flax":preload("res://assets/resources/item_tide_flax.png"),
	"crystal":preload("res://assets/resources/item_prism.png"),
	"core":preload("res://assets/resources/item_prism.png"),
	"gem":preload("res://assets/resources/item_prism.png"),
	"horn":preload("res://assets/resources/item_horn_chip.png"),
	"meat":preload("res://assets/resources/item_meat.png"),
	"shell":preload("res://assets/resources/item_carapace.png"),
	"rich":preload("art/granite.png"), "bedrock":preload("art/moss.png"), "ore": ORE, "vein":preload("art/granite.png"),
	"oak":preload("art/oak.png"), "maple":preload("art/maple.png"), "fir":preload("art/fir.png"),
	"moss":preload("art/moss.png"), "granite":preload("art/granite.png"),
	"wood":preload("art/wood.png"), "stone":preload("art/stone.png"),
	"twig":preload("art/twig.png"), "pebble":preload("art/pebble.png"),
}
const SIZES := {
	"vinebud":Vector2(51,51),"vine":Vector2(28,28),"fruit":Vector2(68,60),"bower":Vector2(62,55),
	"heartfruit":Vector2(29,26),"berries":Vector2(29,26),
	"rush":Vector2(56,62),"flax":Vector2(32,32),"horn":Vector2(29,29),
	"crystal":Vector2(69,66),"core":Vector2(84,79),"gem":Vector2(30,30),
	"meat":Vector2(28,28), "shell":Vector2(28,28),
	"rich":Vector2(80,60), "bedrock":Vector2(67,53), "ore":Vector2(36,36), "vein":Vector2(68,54),
	"oak":Vector2(95,97), "fir":Vector2(78,100), "maple":Vector2(91,93),
	"moss":Vector2(58,50), "granite":Vector2(54,48),
	"twig":Vector2(30,25), "pebble":Vector2(24,18), "wood":Vector2(36,30), "stone":Vector2(37,28)
}
const CREW_SCALE := 0.50
const HONEY := Color("ffde77")
const SHADE := Color("30213b63")


static func ship_rect(pos: Vector2) -> Rect2:
	return Rect2(pos - Vector2(89,98), Vector2(178,101))


func paint_ground(g):
	if "grove" in g and g.grove:
		g.GROVE.draw(g)
	elif "tidal" in g and g.tidal:
		g.COAST.draw(g)
	elif "wind" in g and g.wind:
		g.WINDBANK.draw(g)
	else:
		g.draw_texture_rect(LAND, Rect2(Vector2.ZERO, g.SIZE), false)
		_water(g)
	if g.has_method("ground_warning"): g.ground_warning()
	var j = g.controlled
	if j.task in [g.Task.GO,g.Task.HAUL] and not j.route.is_empty():
		for i in range(j.step+2, j.route.size(), 3):
			g.draw_circle(j.route[i],2.6,Color("24333980"))
			g.draw_circle(j.route[i],1.8,Color("fff3b6"))
		if not j.target and not j.held:
			_ring(g,j.route[-1],11,Color.WHITE)
	var hover = g.at(g.get_local_mouse_position()) if not g.dragged else null
	for s in g.resources:
		if s == j.target or s == hover:
			_ring(g, s.pos, 26 if s.maximum else 19, HONEY if s == j.target else Color.WHITE)
		elif s.maximum == 0:
			_glint(g,s.pos,s.art)
	g.draw_set_transform(g.BASE-Vector2(0,15),-0.20,Vector2(1,0.2))
	g.draw_circle(Vector2.ZERO,84,SHADE)
	g.draw_set_transform(Vector2.ZERO)
	g.draw_texture_rect(SHIP, ship_rect(g.BASE), false)
	return hover


func paint(g) -> void:
	var hover = paint_ground(g)
	var painted := false
	for s in g.resources:
		if not painted and g.actor.y < s.pos.y:
			_crew(g)
			painted = true
		_spot(g,s,s == hover)
	if not painted:
		_crew(g)
	if g.last_break:
		_debris(g, g.last_break, true)


func _water(g) -> void:
	for reach in [Vector2(616,90),Vector2(596,201),Vector2(584,297),Vector2(602,402),Vector2(580,474),Vector2(622,633)]:
		for i in range(6):
			var t: float = fmod(g.clock * 0.63 + i * 0.217 + reach.y, 1.0)
			var p: Vector2 = reach + Vector2(sin(i*14.1+reach.y)*42,(t-0.5)*64)
			g.draw_line(p,p+Vector2(7,0),Color(0.9,1,1,0.85*sin(PI*t)),1.4)


func _shadow(g, pos: Vector2, width: float) -> void:
	g.draw_set_transform(pos,0,Vector2(1,0.31))
	g.draw_circle(Vector2.ZERO,width,SHADE)
	g.draw_set_transform(Vector2.ZERO)


func _ring(g, pos: Vector2, width: float, color: Color) -> void:
	g.draw_set_transform(pos,0,Vector2(1,0.47))
	g.draw_arc(Vector2.ZERO,width,0,TAU,36,Color("3531258f"),5)
	g.draw_arc(Vector2.ZERO,width,0,TAU,36,color,2.5)
	g.draw_set_transform(Vector2.ZERO)


func _glint(g, pos: Vector2, sprite: String) -> void:
	var strength := maxf(0,sin(g.clock*3.0+pos.x))
	var center := pos + Vector2(9,-SIZES[sprite].y - 2)
	var v := Vector2(0,4 + strength*3)
	g.draw_colored_polygon([center-v,center+Vector2(2,0),center+v,center-Vector2(2,0)],Color("fffde0"))
	g.draw_line(center-Vector2(4,0),center+Vector2(4,0),Color.WHITE,1.6)


const Natural := preload("../roam/natural.gd")

func _spot(g,s,hover: bool,feet = null) -> void:
	Natural.legacy(g,s,hover,g.actor if feet==null else feet)

func _debris(g, s, broken: bool) -> void:
	Natural.burst(g,s.art,s.pos,s.hit_age,broken)

func niko_impact(g) -> int:
	if g.last_break and not g.last_break.is_tree() and g.last_break.hit_age<1.0/Motion.FPS:
		return Motion.IMPACT
	if "climate" in g and g.climate.stopped.has(g.worker): return -1
	if g.task==g.Task.WORK and not g.target.is_tree():
		return clampi(floori(g.age/g.target.period*Motion.FPS),0,23)
	return -1

func _crew(g, canvas = null) -> void:
	if not canvas: canvas = g
	var p: Vector2 = g.actor.round()
	var frame: int = floori(g.clock*11)%8
	var moving: bool = g.task in [g.Task.GO,g.Task.HAUL]
	var facing: int = g.heading
	var size := Vector2.ONE * CREW_SCALE
	var chop := false
	if canvas != g and g.cast.finish.active:
		canvas.draw_set_transform(p,0,Vector2(1,0.35))
		for n in 5: canvas.draw_circle(Vector2(4.0-n*0.8,0),17.0-n*2.1,Color("30213221"))
		canvas.draw_set_transform(Vector2.ZERO)
	else:
		_shadow(canvas,p,13)
	var f:=niko_impact(g)
	if f>=0:
		if g.last_break and g.last_break.hit_age<1.0/Motion.FPS and canvas!=g:
			facing=g.cast.poses[1].face
		var origin := p - Motion.ANCHOR*size
		canvas.draw_texture_rect_region(Motion.NIKO_BODY,Rect2(origin,Vector2(160,128)*size),Motion.body_region(facing,f))
		canvas.draw_texture_rect_region(Motion.NIKO_FX,Rect2(origin,Vector2(160,144)*size),Motion.fx_region(facing,f))
		return
	if g.task==g.Task.WORK and not ("climate" in g and g.climate.stopped.has(g.worker)):
		var phase:float=g.age/g.target.period
		chop = true
		size.y *= 1.0-0.09*maxf(0,1.0-absf(phase-g.CONTACT)*6.0)
	if g.task == g.Task.PICK:
		var bend := sin(float(g.age)/g.REACH*PI)
		size.y *= 1.0-0.30*bend
		p += (g.target.pos - p).normalized() * 5.0*bend
	var tile := Motion.locomotion_region(Motion.NIKO,facing,frame if g.held else (frame+1 if moving else 0))
	canvas.draw_texture_rect_region(Motion.CARRY if g.held else Motion.WALK,
			Rect2(p-Motion.ANCHOR*size, Vector2(160,128)*size),tile)
	if chop:
		_axe(canvas,p,1 if facing == 2 else -1,g.age/g.target.period)
	if g.held:
		var icon: Texture2D = ART[g.held.art]
		if g.held.item == g.ORE and (not g.has_method("cart_path") or not g.relay.box_bound(g.worker)):
			canvas.draw_texture_rect(CART, Rect2(p+Vector2(6,-26), Vector2(34,34)),false)
		canvas.draw_texture_rect(icon, Rect2(p+Vector2(-10,-60),Vector2(20,17)),false)


func _axe(g,p: Vector2,side: int,t: float) -> void:
	var turn := -1.34 * smoothstep(0,0.36,t) + 1.83 * smoothstep(0.36,Motion.IMPACT / Motion.FPS,t) - 0.49 * smoothstep(0.8,1,t)
	g.draw_set_transform(p+Vector2(side*8,-14),turn*side,Vector2(side,1))
	g.draw_rect(Rect2(-4,-2,24,5),Color("342330"))
	g.draw_rect(Rect2(-3,-1,22,2),Color("de9039"))
	g.draw_colored_polygon([Vector2(13,-5),Vector2(20,-5),Vector2(24,5),Vector2(12,7)],Color("273044"))
	g.draw_colored_polygon([Vector2(14,-4),Vector2(19,-4),Vector2(22,4),Vector2(13,5)],Color("9eafc2"))
	g.draw_line(Vector2(14,4),Vector2(21,3),Color("f0fbef"),2)
	g.draw_set_transform(Vector2.ZERO)

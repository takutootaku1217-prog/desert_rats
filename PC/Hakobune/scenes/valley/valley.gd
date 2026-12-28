extends Node2D
## Shared field controller. F6 uses the in-memory default. The C stop supplies Main.storage.

const Paths := preload("paths.gd")
const Motion := preload("res://scenes/canyon/components/quarry_mining_visual.gd")
const View := preload("view.gd")
const BASE := Vector2(144, 520)
const DOCK := Vector2(208, 540)
const SIZE := Vector2(1280, 720)
const WOOD := GameData.Item.WOOD
const STONE := GameData.Item.STONE
const ORE := GameData.Item.IRON_ORE
const FLAX := GameData.Item.TIDE_FLAX
const GEM := GameData.Item.PRISM
const HORN := GameData.Item.HORN_CHIP
const VINE := GameData.Item.VINE
const FRUIT := GameData.Item.FOOD
const FINDS := {
	"vinebud":[VINE,"vine",1,1,1.0,"hand",0,"林縁"],
	"fruit":[FRUIT,"berries",1,2,1.1,"hand",0,"林縁"],
	"bower":[FRUIT,"heartfruit",1,3,1.1,"creel",1,"うろ"],
	# material, harvested art, durability, yield, seconds per hit, tool class, grade, rarity
	"rush": [FLAX,"flax",2,2,0.97,"cut",0,"群生"],
	"crystal": [GEM,"gem",5,2,1.10,"mine",2,"希少"],
	"core": [GEM,"gem",6,3,1.10,"mine",3,"深層"]
}
const CONTACT := Motion.IMPACT / Motion.FPS
const REACH := 0.45
const ZOOMS := [1.0, 1.35, 1.8, 2.4, 3.0]
enum Task { IDLE, GO, WORK, PICK, HAUL }

class Spot:
	var pos: Vector2
	var art: String
	var item: int
	var amount: int
	var hp: int
	var maximum: int
	var period: float
	var hit_age := 1.0

	func _init(x: int, y: int, sprite: String, count := 1) -> void:
		pos = Vector2(x, y)
		art = sprite
		amount = count
		if sprite in ["vine","berries","heartfruit"]:
			item=VINE if sprite=="vine" else FRUIT
			return
		if sprite in ["flax","gem","horn"]:
			item = {"flax":FLAX, "gem":GEM, "horn":HORN}[sprite]
			return
		if FINDS.has(sprite):
			var spec: Array = FINDS[sprite]
			item = spec[0]
			maximum = spec[2]
			hp = maximum
			amount = spec[3]
			period = spec[4]
			return
		if sprite in ["meat","shell"]:
			item = GameData.Item.MEAT if sprite=="meat" else GameData.Item.CARAPACE
			return
		if sprite == "ore":
			item = ORE
			return
		if sprite in ["twig","wood","pebble","stone"]:
			item = WOOD if sprite in ["twig","wood"] else STONE
			return
		var kind := "tree" if is_tree() else ("vein" if sprite in ["vein","rich"] else "rock")
		var tool := GameData.Item.AXE if is_tree() else GameData.Item.HAMMER
		var stats := GatherDB.evaluate(kind, tool, 1, 1.0)
		item = GatherDB.POINTS[kind].item
		period = stats.seconds
		maximum = 3 if is_tree() else 4
		hp = maximum
		amount = mini(GatherDB.CARRY_MAX, int(stats.tool_eff))

	func is_tree() -> bool:
		return art in ["fruit","bower","vinebud","rush","oak", "fir", "maple"]

	func title() -> String:
		match art:
			"vinebud","vine": return "結び蔓"
			"fruit","berries": return "赤実"
			"bower","heartfruit": return "うろの赤実"
			"rush": return "潮麻の株"
			"crystal": return "晶柱"
			"core": return "深層晶柱"
			"gem": return "澄晶"
			"flax": return "潮麻"
			"horn": return "角片"
			"twig": return "枝"
			"pebble": return "小石"
			"wood": return "木材"
			"stone": return "石"
			"ore": return "鉄鉱石"
			"meat": return "生肉"
			"shell": return "甲殻"
			"vein": return "鉄露頭"
			"rich": return "硬い鉄露頭"
			"bedrock": return "硬い岩盤"
		return "立ち木" if is_tree() else "大岩"

	func action() -> String:
		if art in ["vinebud","fruit","bower"]:return "摘む"
		if art=="rush": return "刈る"
		if art in ["crystal","core"]: return "採掘"
		if art == "bedrock": return "トゲムシでほぐす"
		if maximum == 0:
			return "拾う"
		return "伐採" if is_tree() else ("採掘" if art in ["vein","rich"] else "破砕")

	func rect() -> Rect2:
		var size: Vector2 = View.SIZES[art]
		return Rect2(pos - Vector2(size.x / 2, size.y - 3), size)


var resources: Array[Spot] = [
	Spot.new(348,468,"maple"), Spot.new(416,408,"moss"),
	Spot.new(260,456,"twig"), Spot.new(344,548,"pebble"),
	Spot.new(156,384,"oak"), Spot.new(88,352,"fir"), Spot.new(216,324,"fir"),
	Spot.new(116,260,"oak"), Spot.new(224,212,"maple"), Spot.new(296,252,"oak"),
	Spot.new(380,224,"fir"), Spot.new(456,184,"oak"), Spot.new(428,292,"granite"),
	Spot.new(320,344,"twig"), Spot.new(396,588,"twig"), Spot.new(180,292,"pebble"),
	Spot.new(904,612,"granite"), Spot.new(1024,620,"moss"), Spot.new(984,576,"pebble"),
	Spot.new(908,420,"moss"), Spot.new(1004,424,"granite"), Spot.new(840,400,"pebble"),
	Spot.new(952,240,"granite"), Spot.new(864,228,"moss"), Spot.new(812,232,"twig"),
	Spot.new(924,76,"granite"),
]
var warehouse := Inventory.new()
var paths := Paths.new()
# Independent jobs share terrain, ground spots and the one ship inventory.
class Job:
	var actor: Vector2
	var label: String
	var dock: Vector2
	var task := Task.IDLE
	var target: Spot
	var held: Spot
	var heading := 0
	var route := PackedVector2Array()
	var step := 0
	var age := 0.0
	var last_break: Spot

	func _init(at: Vector2, who: String) -> void:
		dock = at
		actor = at
		label = who

	func walk(mode: Task, path: PackedVector2Array) -> void:
		route = path
		step = 0
		task = mode
		age = 0

	func idle() -> void:
		target = null
		task = Task.IDLE
		route.clear()
		age = 0


var worker := Job.new(DOCK,"ニコ")
var controlled := worker
# The legacy solo scene and the encounter's collateral-hit target are Nico.
var actor: Vector2:
	get: return worker.actor
	set(value): worker.actor = value
var task: Task:
	get: return worker.task
var age: float:
	get: return worker.age
var heading: int:
	get: return worker.heading
var route: PackedVector2Array:
	get: return worker.route
var target: Spot:
	get: return worker.target
var held: Spot:
	get: return worker.held
var last_break: Spot:
	get: return worker.last_break
var clock := 0.0
var message := ""
var message_until := 0.0
var zoom_index := 0
var drag_origin := Vector2.ZERO
var pressed := false
var dragged := false
var follow := false
var art := View.new()
var masks: Dictionary[String, BitMap] = {}
@onready var hud := $Overlay/HUD

func _ready() -> void:
	for key in View.ART:
		var mask := BitMap.new()
		mask.create_from_image_alpha(View.ART[key].get_image())
		masks[key] = mask
	_sort_spots()
	paths.rebuild(resources, BASE)


func _sort_spots() -> void:
	resources.sort_custom(func(a: Spot,b: Spot) -> bool: return a.pos.y < b.pos.y)


func notice(value: String, duration := 2.6) -> void:
	message = value
	message_until = clock + duration


func at(p: Vector2) -> Spot:
	for i in range(resources.size()-1, -1, -1):
		var s := resources[i]
		var r := s.rect()
		if View.Natural.contains(s.art,r,p,s.hit_age): return s
	return null


func _travel(j:Job, dest:Vector2) -> PackedVector2Array:
	return paths.route(j.actor,dest)


func path_for(s: Spot, j: Job = worker) -> PackedVector2Array:
	# Stand beside the target so the canopy or a pile never hides the action.
	var loose := s.maximum == 0
	var dx := 24 if s.is_tree() else 32
	if loose:
		dx = 20 if s.amount > 1 else 16
	var best := PackedVector2Array()
	for side in [-dx, dx]:
		var foot := s.pos + Vector2(side, 0 if loose else 4)
		if loose and not paths.open(foot.lerp(s.pos,0.5)):
			continue
		var candidate := _travel(j, foot)
		if not candidate.is_empty() and (best.is_empty() or candidate.size() < best.size()):
			best = candidate
	if loose and best.is_empty():
		return _travel(j, s.pos - Vector2(0, 8))
	return best


func order(p: Vector2) -> void:
	var j := controlled
	if j.held:
		notice("荷物を舟に届けています")
		return
	var s := at(p)
	if s and s == j.target:
		return
	var dest := j.dock if View.ship_rect(BASE).has_point(p) else p
	walk_order(j,dest,s)


func walk_order(j:Job,dest:Vector2,s:Spot=null) -> void:
	var next := path_for(s,j) if s else _travel(j, dest)
	if next.is_empty():
		notice("そこには足場がありません")
		return
	_before_order(j)
	j.target = s
	message_until = 0
	j.walk(Task.GO, next)


func _before_order(_j: Job) -> void:
	pass


func stop() -> void:
	var j := controlled
	if j.held:
		notice("荷物を舟に届けています")
		return
	if j.target and j.target.hp > 0:
		notice("%sを中断　耐久 %d / %d" % [j.target.action(), j.target.hp, j.target.maximum])
	else:
		notice("指示を取り消しました")
	j.idle()


func _walk(j: Job, delta: float) -> void:
	var budget := delta * (106.0 if j.held else 125.0)
	while j.step < j.route.size() and budget > 0:
		var diff := j.route[j.step] - j.actor
		if diff.length_squared() > 0.01:
			j.heading = Motion.heading(j.route[mini(j.step+3,j.route.size()-1)] - j.actor, j.heading)
		j.actor = j.actor.move_toward(j.route[j.step], budget)
		budget -= diff.length()
		if j.actor.is_equal_approx(j.route[j.step]):
			j.step += 1
	if j.step < j.route.size():
		return
	_arrive(j)


func _arrive(j: Job) -> void:
	if j.held:
		var cargo := j.held
		j.held = null
		j.idle()
		_unload(cargo)
	elif j.target:
		j.task = Task.WORK if j.target.hp > 0 else Task.PICK
		j.age = 0
		j.heading = Motion.heading(j.target.pos - j.actor)
	else:
		j.idle()


func _unload(cargo: Spot) -> void:
	warehouse.add(cargo.item, cargo.amount, Inventory.SOURCE_EXPEDITION)
	notice("舟の倉庫に入庫　%s ＋%d" % [GameData.ITEM_NAMES[cargo.item], cargo.amount])


func _strike(j: Job) -> void:
	j.target.hp -= 1
	j.target.hit_age = 0
	if j.target.hp > 0:
		return
	j.last_break = j.target
	resources.erase(j.target)
	paths.rebuild(resources, BASE)
	_drop(j)


func _drop(j: Job) -> Spot:
	# Keep the foot of the cleared obstacle clickable. At a cliff prefer
	# the uphill side, never a ledge that can't be reached for pickup.
	var pos := j.target.pos
	for offset in [Vector2(24,16),Vector2(-24,16),Vector2(24,0),Vector2(-24,0)]:
		var point: Vector2 = j.target.pos + offset
		if paths.open(point) and paths.open(point - Vector2(0,8)) and not resources.any(func(s): return s.pos==point):
			pos = point
			break
	var piece: String = "wood" if j.target.item == WOOD else ("ore" if j.target.item == ORE else "stone")
	if FINDS.has(j.target.art): piece = FINDS[j.target.art][1]
	var drop := Spot.new(int(pos.x),int(pos.y),piece, j.target.amount)
	resources.append(drop)
	_sort_spots()
	j.idle()
	notice("%s ×%d が落ちました　選んで拾う" % [drop.title(),drop.amount], 5.0)
	return drop


func home_path(j: Job) -> PackedVector2Array:
	return paths.route(j.actor, j.dock)


func _pick(j: Job) -> void:
	var home := home_path(j)
	if home.is_empty():
		j.idle()
		notice("舟への道が通れません")
		return
	j.held = j.target
	resources.erase(j.target)
	j.target = null
	j.walk(Task.HAUL, home)


func _process(delta: float) -> void:
	clock += delta
	for s in resources:
		s.hit_age += delta
	_advance_jobs(delta)
	if follow and zoom_index > 0:
		_pan((SIZE * 0.5 - (controlled.actor - Vector2(0,32))*scale).lerp(position, exp(-delta*7)))
	queue_redraw()
	hud.queue_redraw()


func _advance_jobs(delta: float) -> void:
	_tick_job(worker,delta)


func _tick_job(j: Job, delta: float) -> void:
	if j.last_break:
		j.last_break.hit_age += delta
		if j.last_break.hit_age > 0.55:
			j.last_break = null
	var before := j.age
	j.age += delta
	match j.task:
		Task.GO, Task.HAUL:
			_walk(j,delta)
		Task.WORK:
			var impact := j.target.period * CONTACT
			if before < impact and j.age >= impact:
				_strike(j)
			if j.target and j.age >= j.target.period:
				j.age -= j.target.period
		Task.PICK:
			if j.age >= REACH:
				_pick(j)


func _pan(offset: Vector2) -> void:
	position = offset.clamp(SIZE - SIZE*scale, Vector2.ZERO).round()


func zoom(index: int, anchor: Vector2, track := false) -> void:
	var world := to_local(anchor)
	zoom_index = clampi(index,0,ZOOMS.size()-1)
	scale = Vector2.ONE * ZOOMS[zoom_index]
	follow = track and zoom_index != 0
	_pan(anchor - world * scale)


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_SPACE, KEY_ESCAPE: stop()
			KEY_0, KEY_HOME: zoom(0,SIZE*0.5)
			KEY_F: zoom(3,SIZE*0.5,true)
			KEY_EQUAL,KEY_PLUS: zoom(zoom_index+1,SIZE*0.5)
			KEY_MINUS: zoom(zoom_index-1,SIZE*0.5)
	elif event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				pressed = not hud.press(event.position)
				drag_origin = event.position
				dragged = false
			else:
				if pressed and not dragged:
					order(to_local(event.position))
				pressed = false
				dragged = false
		elif event.pressed:
			match event.button_index:
				MOUSE_BUTTON_RIGHT: stop()
				MOUSE_BUTTON_WHEEL_UP: zoom(zoom_index+1,event.position)
				MOUSE_BUTTON_WHEEL_DOWN: zoom(zoom_index-1,event.position)
	elif event is InputEventMouseMotion and pressed:
		if dragged or event.position.distance_to(drag_origin) > 5:
			dragged = true
			follow = false
			_pan(position + event.relative)


func _draw() -> void:
	art.paint(self)

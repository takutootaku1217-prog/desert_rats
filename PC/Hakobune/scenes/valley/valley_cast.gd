extends Node2D
## F5 presentation only. The expedition owns all decisions, hits, cargo and actors.
const Actor := preload("../crew_motion/crew_sprite.gd")
const Sheet := preload("../crew_motion/sheets.gd")
const Fight := preload("taming.gd")
const P := Fight.Phase
const BOX := preload("res://assets/canyon_recovery/v2/props/item_storage_box.png")
# The complete eight-way ink set includes the sword stance and matching attack.
const YELLOW := preload("res://nezu_all/d_frames.tres")
const GOGGLES := preload("../crew_motion/art/goggles.tres")
const BOX_FOOT := Vector2(268,552)
var field
var finish := preload("../crew_motion/valley/paint.gd").new()
var hunter := Actor.new()
var worker := Actor.new()
var goggles_on := false
var plane := Node2D.new()
var original := Node2D.new()
var cargo := Node2D.new()
var bug := Node2D.new()
var overlay := Node2D.new()
var scenery := {}
var depot := Node2D.new()
var previous := [Vector2.ZERO,Vector2.ZERO]
var sidestep := [-1.0,-1.0]
class Pose:
	var final_mine := -1.0
	var was_mining := false
	var cut := false
	var face := 0

var poses := [Pose.new(),Pose.new()]
var yellow_cargo := Node2D.new()

# A foot-level anchor lets existing immediate-mode painters keep world coordinates.
func _attach(canvas:Node2D, feet:Vector2, painter:Callable) -> void:
	var anchor := Node2D.new()
	plane.add_child(anchor)
	anchor.add_child(canvas)
	_place(canvas,feet)
	canvas.draw.connect(painter)

func _place(canvas:Node2D, feet:Vector2) -> void:
	canvas.get_parent().position = feet.round()
	canvas.position = -feet.round()

func install(world) -> void:
	field = world
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	plane.y_sort_enabled = true
	add_child(plane)
	var box := Sprite2D.new()
	box.name = "DockCrate"
	box.texture = BOX
	box.offset = Vector2(0,-21)
	box.position = BOX_FOOT
	plane.add_child(box)
	_attach(depot,Vector2.ZERO,_draw_box)
	_attach(original,field.actor,func(): field.art._crew(field,original))
	_attach(bug,field.encounter.pos,func(): field.wildlife._bug(bug,field.encounter))
	_add_actor(hunter,"yellow",YELLOW,"res://nezu_all/d_full.json")
	_add_actor(worker,"goggles",GOGGLES,"res://scenes/crew_motion/art/goggles.json")
	worker.add_child(cargo)
	cargo.draw.connect(_carry.bind(cargo,worker,field.worker,poses[1]))
	hunter.add_child(yellow_cargo)
	yellow_cargo.draw.connect(_carry.bind(yellow_cargo,hunter,field.encounter.job,poses[0]))
	add_child(overlay)
	overlay.draw.connect(func(): field.wildlife.paint_feedback(overlay,field.encounter))
	previous = [field.encounter.hunter,field.actor]
	sync_step(0)
	finish.install(self)
	refresh()

func _add_actor(unit:Actor, id:String, frames:SpriteFrames, spec_path:String) -> void:
	var json := FileAccess.get_file_as_string(spec_path)
	unit.name = id
	var data:Dictionary = JSON.parse_string(json)
	unit.setup(data,frames)
	plane.add_child(unit)

func toggle() -> void:
	goggles_on = not goggles_on
	refresh()
	field.hud.queue_redraw()

func _paint_spot(canvas:Node2D, spot) -> void:
	var hover:bool = not field.dragged and field.at(field.get_local_mouse_position())==spot
	field.art._spot(canvas,spot,hover,[field.actor,field.encounter.job.actor])

func _draw_box() -> void:
	var r = field.relay
	if r.site<0: return
	var p: Vector2 = r.point()+Vector2(0,5)
	field.art._shadow(depot,p,24)
	depot.draw_texture_rect(BOX,Rect2(p-Vector2(22,40),Vector2(44,42)),false)
	depot.draw_rect(Rect2(p+Vector2(-20,-51),Vector2(3,42)),Color("513924"))
	depot.draw_polygon([p+Vector2(-18,-52),p+Vector2(5,-52),p+Vector2(-1,-46),p+Vector2(5,-41),p+Vector2(-18,-41)], [Color("50e7c7")])
	for i in ceili(r.stock/3.0):
		depot.draw_texture_rect(field.View.ORE,Rect2(p+Vector2(-13+i*11,-42),Vector2(18,18)),false)
	depot.draw_rect(Rect2(p+Vector2(-18,-6),Vector2(36,5)),Color("203330"))
	for i in r.stock:
		depot.draw_rect(Rect2(p+Vector2(-17+i*6,-5),Vector2(5,3)),Color("ffdd73"))

func refresh() -> void:
	if field.goat:field.goat.counter_pending=false
	if field.relay.site>=0:
		_place(depot,field.relay.point()+Vector2(0,5))
		depot.queue_redraw()
	for spot in scenery.keys():
		if spot not in field.resources:
			var anchor = scenery[spot].get_parent()
			anchor.hide()
			anchor.queue_free()
			scenery.erase(spot)
	for spot in field.resources:
		if not scenery.has(spot):
			var canvas := Node2D.new()
			_attach(canvas,spot.pos,_paint_spot.bind(canvas,spot))
			scenery[spot] = canvas
		scenery[spot].queue_redraw()
	_place(bug,field.encounter.pos)
	_place(original,field.actor)
	worker.visible = goggles_on
	original.visible = not goggles_on
	for canvas in [original,cargo,yellow_cargo,bug,overlay]: canvas.queue_redraw()

func _carry(layer: Node2D, unit: Actor, j, pose: Pose) -> void:
	if pose.cut and j.target and not field.returning:
		field.art._axe(layer,Vector2.ZERO,1 if pose.face==2 else -1,j.age/j.target.period)
	if not j.held: return
	var key: String = j.held.art
	if key=="ore" and not field.relay.box_bound(j) and ((not field.wind and not field.tidal and not field.grove) or j==field.relay.cart):
		var side := -1 if unit.heading in [1,2,3] else 1
		var at := Vector2(side*24,-12)
		layer.draw_texture_rect(field.View.CART,Rect2(at-Vector2(17,17),Vector2(34,34)),false)
		layer.draw_texture_rect(field.View.ART[key],Rect2(at-Vector2(10,16),Vector2(20,17)),false)
	else:
		layer.draw_texture_rect(field.View.ART[key],Rect2(-11,-58,22,20),false)

# Seek presentation frames directly. Never dispatch clip events into the game.
func _pose(unit:Actor, action:String, heading:int, index:int) -> void:
	unit.start(action,heading)
	unit.frame = clampi(index,0,unit.sprite_frames.get_frame_count(unit.animation)-1)
	unit._draw_layers()

func _react(unit:Actor, id:int, diff:Vector2, dt:float) -> bool:
	var c = field.encounter
	var key := "hunter" if id==0 else "worker"
	if field.returning: return false
	if field.goat and field.goat.struck[id]>=0:
		_pose(unit,"hurt",unit.heading,int(14*field.goat.struck[id]/.34))
		return true
	var hit:bool = c.phase==P.STUN and c.knocked==key
	var wave:bool = c.phase==P.PULSE and (c.pulse_damage if id==0 else c.pulse_worker_damage)>0
	if hit or wave:
		sidestep[id] = -1.0
		_pose(unit,"hurt",unit.heading,int(14*c.timer/(Fight.STUN_TIME if hit else Fight.PULSE_SHOW)))
		return true
	if c.phase in [P.WARN,P.RUN] and c.target_id==key and c.step_left==0 and not diff.is_zero_approx() and sidestep[id]<0:
		sidestep[id] = 0.0
	if id==0 and c.phase==P.WINDUP and c.response==Fight.Response.EVADE and not diff.is_zero_approx() and sidestep[id]<0:
		sidestep[id] = 0.0
	if sidestep[id]>=0:
		_pose(unit,"dodge",unit.heading,int(16*sidestep[id]/0.37))
		sidestep[id] += dt
		if sidestep[id]>=0.37: sidestep[id] = -1.0
		return true
	return false

func _battle(dt:float, diff:Vector2) -> void:
	var c = field.encounter
	hunter.position = c.hunter.round()
	if _react(hunter,0,diff,dt): return
	var heading := Sheet.direction(c.pos-c.hunter,hunter.heading)
	# Preserve the contact and follow-through on the finishing strike.
	var since:float = c.elapsed-c.last_hit
	if c.last_hit>=0 and since>=0 and since<Fight.SWING-Fight.CONTACT and diff.is_zero_approx():
		_pose(hunter,"attack",heading,8+floori(10*since/(Fight.SWING-Fight.CONTACT)))
	elif c.swing>=0 and c.swing<Fight.CONTACT:
		_pose(hunter,"attack",heading,mini(7,floori(8*c.swing/Fight.CONTACT)))
	elif diff.is_zero_approx() and not c.ordinary and c.phase in [P.PRESSURE,P.WARN,P.RUN,P.STUN,P.WINDUP,P.PULSE]:
		# Keep the point up between strikes. Hit, dodge and movement take priority.
		hunter.start("ready",heading)
		hunter.advance_time(dt)
	elif diff.is_zero_approx() and c.phase in [P.FEED,P.REACT]:
		hunter.start("idle",heading)
		hunter.advance_time(dt)
	else:
		hunter.move_by(diff,dt)

func _work(dt:float, diff:Vector2, unit:Actor, j, id:int) -> void:
	var pose: Pose = poses[id]
	unit.position = j.actor.round()
	var working:bool = j.task==field.Task.WORK and not field.climate.stopped.has(j)
	var mining:bool = working and not j.target.is_tree()
	var pluck:bool=working and j.target.art in ["bower","fruit","vinebud"]
	pose.cut = working and not mining and not pluck
	if pose.was_mining and not mining and j.last_break and j.last_break.hit_age==0:
		pose.final_mine = 0.0
	pose.was_mining = mining
	if _react(unit,id,diff,dt): return
	# The target disappears on contact. The next trip can start in the
	# same tick. Preserve one exposure and the swing heading, not the job.
	if pose.final_mine>=0.0 and pose.final_mine<1.0/24.0:
		_pose(unit,"mine",pose.face,14)
		pose.final_mine+=dt
		return
	if working or j.task==field.Task.PICK:
		pose.face = Sheet.direction(j.target.pos-j.actor,unit.heading)
	if mining:
		var impact:float = j.target.period*field.CONTACT
		# Frame 14 follows the existing strike, including non-one-second jobs.
		var t:float = j.age-impact
		var f := 14+floori(t*24.0)
		if t<0: f = mini(f,13)
		else: f = maxi(f,14)
		_pose(unit,"mine",pose.face,f)
	elif pluck:
		_pose(unit,"gather",pose.face,clampi(int(20*j.age/j.target.period),0,22))
	elif pose.cut:
		unit.start("idle",pose.face)
		unit.advance_time(dt)
	elif j.task==field.Task.PICK:
		_pose(unit,"gather",pose.face,mini(12,int(13*j.age/field.REACH)))
	elif j.held and j.age<0.09:
		_pose(unit,"gather",pose.face,13+int(10*j.age/0.09))
	elif pose.final_mine>=0 and j.task==field.Task.IDLE and pose.final_mine<10.0/24.0:
		_pose(unit,"mine",pose.face,14+int(pose.final_mine*24))
		pose.final_mine += dt
	else:
		pose.final_mine = -1.0
		unit.move_by(diff,dt)

# Map the existing counter clock onto the sword's authored impact. Never
# advance past the hit until the matching goat recoil has been submitted.
func _counter_frame(goat) -> int:
	var clip:Dictionary=hunter.spec.actions.attack
	var hit:=int(clip.events.hit)
	if goat.swing<goat.COUNTER_CONTACT:
		return mini(hit-1,floori(hit*goat.swing/goat.COUNTER_CONTACT))
	if goat.counter_pending:return hit
	var tail:=inverse_lerp(goat.COUNTER_CONTACT,goat.COUNTER_END,goat.swing)
	return hit+floori(tail*(clip.timeline.size()-hit))

func sync_step(dt:float) -> void:
	var diff: Vector2 = field.encounter.hunter-previous[0]
	var c = field.encounter
	var finish_hit: bool = not field.returning and c.phase==P.DEFEATED and c.last_hit>=0 and c.elapsed-c.last_hit<Fight.SWING-Fight.CONTACT and c.job.task==field.Task.IDLE
	if field.goat and field.goat.invited and not field.returning:
		hunter.position=c.hunter.round()
		if not _react(hunter,0,diff,dt):
			var face:=Sheet.direction(field.goat.position-c.hunter,hunter.heading)
			if field.goat.swing>=0:
				_pose(hunter,"attack",face,_counter_frame(field.goat))
			elif diff.length_squared()>.00001:
				hunter.move_by(diff,dt)
			else:
				hunter.start("ready",face)
				hunter.advance_time(dt)
	elif field.busy(c.job) or finish_hit:
		poses[0].cut = false
		poses[0].final_mine = -1.0
		poses[0].was_mining = false
		_battle(dt,diff)
	else:
		_work(dt,diff,hunter,field.encounter.job,0)
	_work(dt,field.actor-previous[1],worker,field.worker,1)
	previous[0] = field.encounter.hunter
	previous[1] = field.actor

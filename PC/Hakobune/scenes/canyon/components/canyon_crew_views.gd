class_name CanyonCrewViews
extends Node2D
## Presentation-only human crew. The route session remains the sole source of
## work, cargo and movement; these sprites only mirror its current actors.

const MINING := preload("res://scenes/canyon/components/quarry_mining_visual.gd")
const IDLE := preload("res://assets/canyon_recovery/v2/crew_idle.png")
const WALK := preload("res://assets/canyon_recovery/v2/crew_walk.png")
const HARVEST := preload("res://assets/canyon_recovery/v2/crew_harvest.png")
const CARRY := preload("res://assets/canyon_recovery/v2/crew_carry.png")
## This is the existing, transparent work-support item.  It is deliberately
## kept as an independent sprite so the session snapshot remains the only
## source of equipment and the normal v2 worker can be swapped later.
const HAUL_FRAME := preload("res://assets/resources/item_haul_frame.png")
const HANDCART := preload("res://assets/canyon_recovery/v2/props/item_handcart.png")

## v3 is deliberately one-worker, replaceable verification art. Every walk
## cell is 64×64 with the same foot anchor; this avoids the v2 pose swap's
## differing transparent-bottom offsets while keeping normal crew unchanged.
const WALK_FRAMES := {
	"west": [
		preload("res://assets/canyon_recovery/v3/walk_west_0.png"),
		preload("res://assets/canyon_recovery/v3/walk_west_1.png"),
		preload("res://assets/canyon_recovery/v3/walk_west_2.png"),
		preload("res://assets/canyon_recovery/v3/walk_west_3.png"),
	],
	"northwest": [
		preload("res://assets/canyon_recovery/v3/walk_northwest_0.png"),
		preload("res://assets/canyon_recovery/v3/walk_northwest_1.png"),
		preload("res://assets/canyon_recovery/v3/walk_northwest_2.png"),
		preload("res://assets/canyon_recovery/v3/walk_northwest_3.png"),
	],
	"southeast": [
		preload("res://assets/canyon_recovery/v3/walk_southeast_0.png"),
		preload("res://assets/canyon_recovery/v3/walk_southeast_1.png"),
		preload("res://assets/canyon_recovery/v3/walk_southeast_2.png"),
		preload("res://assets/canyon_recovery/v3/walk_southeast_3.png"),
	],
	"east": [
		preload("res://assets/canyon_recovery/v3/walk_east_0.png"),
		preload("res://assets/canyon_recovery/v3/walk_east_1.png"),
		preload("res://assets/canyon_recovery/v3/walk_east_2.png"),
		preload("res://assets/canyon_recovery/v3/walk_east_3.png"),
	],
}
const CARRY_FRAMES := {
	"northwest": [
		preload("res://assets/canyon_recovery/v3/carry_northwest_0.png"),
		preload("res://assets/canyon_recovery/v3/carry_northwest_1.png"),
		preload("res://assets/canyon_recovery/v3/carry_northwest_2.png"),
		preload("res://assets/canyon_recovery/v3/carry_northwest_3.png"),
	],
	"southeast": [
		preload("res://assets/canyon_recovery/v3/carry_southeast_0.png"),
		preload("res://assets/canyon_recovery/v3/carry_southeast_1.png"),
		preload("res://assets/canyon_recovery/v3/carry_southeast_2.png"),
		preload("res://assets/canyon_recovery/v3/carry_southeast_3.png"),
	],
	"east": [
		preload("res://assets/canyon_recovery/v3/carry_east_0.png"),
		preload("res://assets/canyon_recovery/v3/carry_east_1.png"),
		preload("res://assets/canyon_recovery/v3/carry_east_2.png"),
		preload("res://assets/canyon_recovery/v3/carry_east_3.png"),
	],
}
const HARVEST_FRAMES := [
	preload("res://assets/canyon_recovery/v3/harvest_0.png"),
	preload("res://assets/canyon_recovery/v3/harvest_1.png"),
	preload("res://assets/canyon_recovery/v3/harvest_2.png"),
	preload("res://assets/canyon_recovery/v3/harvest_3.png"),
]
const UNLOAD_FRAMES := [
	preload("res://assets/canyon_recovery/v3/unload_0.png"),
	preload("res://assets/canyon_recovery/v3/unload_1.png"),
	preload("res://assets/canyon_recovery/v3/unload_2.png"),
	preload("res://assets/canyon_recovery/v3/unload_3.png"),
]
const STANDARD_FOOT_ANCHOR := Vector2(32.0, 60.0)
## The unload frames include their small crate to make cargo placement legible.
## These anchors are the worker boot contact within their 96×72 canvases.
const UNLOAD_FOOT_ANCHORS := [Vector2(34.0, 64.0), Vector2(33.0, 64.0), Vector2(31.0, 64.0), Vector2(31.0, 64.0)]
const MOVING_STATES := ["to_resource", "to_relay", "to_base", "to_base_empty", "injured_return", "outpost_move", "escort", "rescue_move", "rescue_return"]
## v2 canvases have different transparent bottoms. These anchors are their
## measured visible boot baselines, not the texture-rectangle centers.
const STANDARD_V2_FOOT_ANCHORS := {
	"idle": Vector2(28.0, 52.0),
	"walk": Vector2(28.0, 49.0),
	"harvest": Vector2(32.0, 55.0),
	"carry": Vector2(28.0, 50.0),
}

var _views: Dictionary = {}
var _support_views: Dictionary = {}
var _presentation: Dictionary = {}
var _animation_seconds := 0.0
var _mine_fx: Dictionary = {}
var _mine_present: Dictionary = {}
var _mine_session_id := 0
var _bot_view: Sprite2D
var _bot_cargo: Sprite2D

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	refresh()

## CanyonRecoveryHub calls this with the same delta the adapter passes to the
## session. It advances art only; it never writes actor/session data.
func advance(delta: float) -> void:
	_animation_seconds += maxf(delta, 0.0)

func refresh() -> void:
	var hub: CanyonRecoveryHub = get_parent() as CanyonRecoveryHub
	if hub == null or hub.session == null:
		return
	_refresh_bot(hub)
	var session_object_id: int = hub.session.get_instance_id()
	if _mine_session_id != session_object_id:
		_mine_session_id = session_object_id
		for fx in _mine_fx.values():
			fx.visible = false
			fx.queue_free()
		_mine_fx.clear()
		_mine_present.clear()
	var single_demo: bool = hub.session.has_method("is_single_worker_demo") and bool(hub.session.call("is_single_worker_demo"))
	var tracked_id := str(hub.session.call("tracked_worker_id")) if single_demo else ""
	var live := {}
	var live_support := {}
	for raw_actor_id in hub.session.actors:
		var actor_id := str(raw_actor_id)
		var actor: Dictionary = hub.session.actors[raw_actor_id]
		if single_demo and bool(actor.get("presentation_hidden", false)):
			continue
		live[actor_id] = true
		var sprite: Sprite2D = _views.get(actor_id, null) as Sprite2D
		if sprite == null or not is_instance_valid(sprite):
			sprite = Sprite2D.new()
			sprite.name = "CrewView_" + actor_id.replace(":", "_")
			sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			sprite.z_index = 0
			_views[actor_id] = sprite
			add_child(sprite)
		if single_demo and actor_id == tracked_id:
			_refresh_tracked(sprite, actor_id, actor, hub)
		else:
			if _refresh_standard(sprite, actor_id, actor, hub):
				live_support[actor_id] = true
	for actor_id in _views.keys():
		if live.has(actor_id):
			continue
		var stale: Sprite2D = _views[actor_id] as Sprite2D
		if is_instance_valid(stale):
			stale.queue_free()
		_views.erase(actor_id)
		_presentation.erase(actor_id)
		_mine_present.erase(actor_id)
		var fx: Sprite2D = _mine_fx.get(actor_id)
		if is_instance_valid(fx):
			fx.visible = false
			fx.queue_free()
		_mine_fx.erase(actor_id)
	for actor_id in _support_views.keys():
		if live_support.has(actor_id):
			continue
		var stale_support: Sprite2D = _support_views[actor_id] as Sprite2D
		if is_instance_valid(stale_support):
			stale_support.queue_free()
		_support_views.erase(actor_id)

func _refresh_bot(hub: CanyonRecoveryHub) -> void:
	var bot: Dictionary = hub.session.haul_bot_status() if hub.session.has_method("haul_bot_status") else {}
	if bot.is_empty():
		if _bot_view != null: _bot_view.hide()
		return
	var at: Vector2 = bot.position
	var foot := hub.presentation_point_for_actor({"x":at.x, "y":at.y})
	if _bot_view == null:
		_bot_view = Sprite2D.new()
		_bot_view.name = "CarryBot"
		_bot_view.texture = preload("res://assets/characters/carry_bot.png")
		var pixels := _bot_view.texture.get_size()
		# Wheel contact is (36,54) in the 72×56 original.
		_bot_view.offset = pixels * 0.5 - Vector2(36, 54)
		_bot_view.scale = Vector2.ONE * (62.0 / pixels.x)
		_bot_view.position = foot
		add_child(_bot_view)
		_bot_cargo = Sprite2D.new()
		_bot_view.add_child(_bot_cargo)
	_bot_view.show()
	if foot.x != _bot_view.position.x: _bot_view.flip_h = foot.x < _bot_view.position.x
	_bot_view.position = foot
	_bot_cargo.visible = bot.held > 0
	if _bot_cargo.visible:
		_bot_cargo.texture = ItemDB.tex(bot.carry_item)
		var size_factor := _bot_view.scale.x
		_bot_cargo.scale = Vector2.ONE * (15.0 / (size_factor * _bot_cargo.texture.get_width()))
		_bot_cargo.position = Vector2(13 if _bot_view.flip_h else -13, -36)

## Returns true only when this normal-mode actor owns an independently drawn
## support sprite.  All equipment decisions are read from the immutable
## RouteSession actor snapshot; no game Worker is consulted or changed here.
func _refresh_standard(sprite: Sprite2D, actor_id: String, actor: Dictionary, hub: CanyonRecoveryHub) -> bool:
	var foot := hub.presentation_point_for_actor(actor) if hub.has_method("presentation_point_for_actor") else hub.map_point(Vector2(float(actor.get("x", 0.0)), float(actor.get("y", 0.0))))
	var prior: Dictionary = _presentation.get(actor_id, {})
	var prior_foot: Vector2 = prior.get("foot_point", foot)
	var delta := foot - prior_foot
	var direction := str(prior.get("direction", "west"))
	if delta.length() > 0.05:
		direction = _direction_from_screen_delta(delta)
	var state := str(actor.get("state", ""))
	var carrying := int(actor.get("carry_n", 0)) > 0
	var gear := int(actor.get("work_support", -1))
	var pushing := hub.session.get("terrace") != null and gear == GameData.Item.HANDCART
	var moving := state in MOVING_STATES and delta.length() > 0.05
	var key := sprite_key_for(actor)
	var texture := texture_for_key(key)
	var foot_anchor: Vector2 = STANDARD_V2_FOOT_ANCHORS.get(key, STANDARD_V2_FOOT_ANCHORS["idle"])
	var visual_kind := key
	var frame_index := 0
	var frame_name := "v2_%s_0" % key
	var motion_asset := "v2"
	## The existing v3 carry bank has no west direction and its unload art was
	## composed for the single-demo service dock. Only normal harvest-role walk
	## and harvest use the complete, shared-anchor v3 material in this slice.
	if str(actor.get("role", "")) == "harvest" and not carrying:
		if state == "harvesting":
			visual_kind = "harvest"
			frame_index = int(floor(_animation_seconds * 8.0)) % HARVEST_FRAMES.size()
			frame_name = "harvest_%d" % frame_index
			texture = HARVEST_FRAMES[frame_index]
			foot_anchor = STANDARD_FOOT_ANCHOR
			motion_asset = "v3"
		elif moving:
			visual_kind = "walk"
			var walk_frames: Array = _directional_frames(WALK_FRAMES, direction, "west")
			frame_index = int(floor(_animation_seconds * 9.0)) % walk_frames.size()
			frame_name = "walk_%s_%d" % [direction, frame_index]
			texture = walk_frames[frame_index]
			foot_anchor = STANDARD_FOOT_ANCHOR
			motion_asset = "v3"
	var avatar := MINING.appearance(actor_id, bool(hub.session.get("quarry_mining_8dir_enabled")))
	var facing := int(prior.get("quarry_facing", 0))
	if moving:
		facing = MINING.heading(delta, facing)
	var pose: Dictionary = _quarry_mining_frame(hub, actor_id, actor, foot, moving or carrying, avatar) if avatar >= 0 else {}
	var heading_index := int(pose.get("heading", -1))
	var body_frame := int(pose.get("body", -1))
	sprite.region_enabled = avatar >= 0
	# Mining happens at the existing shared face/relay point. Keep the
	# active swing visible in front of a carrier standing at that point.
	sprite.z_index = 1 if body_frame >= 0 else 0
	sprite.scale = Vector2.ONE
	if avatar >= 0:
		var style_scale := MINING.visual_scale(avatar)
		sprite.scale = Vector2.ONE * style_scale
		foot_anchor = MINING.ANCHOR * style_scale
		if body_frame >= 0:
			facing = heading_index
			texture = MINING.mining_body(avatar)
			sprite.region_rect = MINING.body_region(facing, body_frame)
			visual_kind = "harvest"
			frame_index = body_frame
			frame_name = "quarry_mine_%s_%02d" % [MINING.HEADINGS[facing], body_frame]
			motion_asset = "quarry_mining_8dir"
		else:
			var gait := floori(_animation_seconds * 11.0) % 8 if moving else 0
			var in_arms := carrying and not pushing
			texture = MINING.CARRY if in_arms else MINING.WALK
			frame_index = gait if in_arms else gait + 1 if moving else 0
			sprite.region_rect = MINING.locomotion_region(avatar, facing, frame_index)
			visual_kind = "carry" if in_arms else "walk" if moving else "idle"
			frame_name = "quarry_%s_%s_%02d" % [visual_kind, MINING.HEADINGS[facing], frame_index]
			motion_asset = "quarry_crew_8dir"
	sprite.centered = false
	if sprite.texture != texture:
		sprite.texture = texture
	sprite.position = foot - foot_anchor
	sprite.visible = not bool(actor.get("dead", false))
	var support_enabled := sprite.visible and (pushing or gear == GameData.Item.HAUL_FRAME)
	var support: Sprite2D = _support_views.get(actor_id, null) as Sprite2D
	if support_enabled:
		if support == null or not is_instance_valid(support):
			support = Sprite2D.new()
			support.name = "SupportView_" + actor_id.replace(":", "_")
			support.centered = true
			support.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			# The frame sits behind the worker but stays in the same actor layer,
			# retaining the hub's building/vehicle foreground ordering.
			support.z_index = -1
			support.scale = Vector2.ONE
			_support_views[actor_id] = support
			add_child(support)
		support.texture = HANDCART if pushing else HAUL_FRAME
		support.flip_h = pushing and direction in ["east", "southeast"]
		var offset := Vector2(-12,-28)
		var ore := support.get_node_or_null("CartLoad") as Sprite2D
		if pushing:
			offset = Vector2(28 if support.flip_h else -28, -16)
			if ore == null:
				ore = Sprite2D.new()
				ore.name = "CartLoad"
				support.add_child(ore)
			if carrying:
				ore.texture = ItemDB.tex(int(actor.carry_item))
				ore.scale = Vector2.ONE * 17.0 / maxf(ore.texture.get_width(), ore.texture.get_height())
				ore.position = Vector2(5 if support.flip_h else -5,-5)
		if ore != null: ore.visible = pushing and carrying
		support.position = (foot + offset).round()
		support.visible = true
	_presentation[actor_id] = {
		"actor_id": actor_id,
		"state": state,
		"sprite_key": key,
		"visual_kind": visual_kind,
		"motion_asset": motion_asset,
		"quarry_avatar": avatar,
		"quarry_facing": facing,
		"mining_heading": MINING.HEADINGS[heading_index] if heading_index >= 0 else "",
		"mining_contact_serial": int(pose.get("serial", 0)),
		"mining_fx_frame": int(pose.get("fx_frame", -1)),
		"frame_index": frame_index,
		"frame_name": frame_name,
		"direction": direction,
		"moving": moving,
		"foot_point": foot,
		"foot_anchor": foot_anchor,
		"cargo_visible": carrying,
		"sprite_position": sprite.position,
		"sprite_scale": sprite.scale,
		"texture_path": texture.resource_path if texture != null else "",
		"support_item": int(actor.get("work_support", -1)) if support_enabled else -1,
		"support_visible": support_enabled,
		"support_texture_path": support.texture.resource_path if support_enabled else "",
		"support_position": support.position if support_enabled and support != null else Vector2.ZERO,
		"support_scale": support.scale if support_enabled and support != null else Vector2.ZERO,
		"support_z_index": support.z_index if support_enabled and support != null else 0,
	}
	return support_enabled

## Project both positions into the same screen space. At the default
## mining stance the worker faces the lip of QuarryCluster from above.
func _quarry_mining_frame(hub: CanyonRecoveryHub, id: String, actor: Dictionary, foot: Vector2, occupied: bool, avatar: int) -> Dictionary:
	var fx: Sprite2D = _mine_fx.get(id)
	if is_instance_valid(fx):
		fx.hide()
	if bool(actor.get("dead", false)) or not hub.session.has_method("quarry_mining_pose"):
		_mine_present.erase(id)
		return {}
	var plan: Dictionary = hub.session.quarry_mining_pose(id)
	var contact: Dictionary = hub.session.quarry_mining_contacts.get(id, {})
	if plan.is_empty() and contact.is_empty():
		_mine_present.erase(id)
		return {}
	var serial := int(contact.get("serial", 0))
	var draw_state: Dictionary = _mine_present.get(id, {"seen": serial, "direction": 0})
	var heading_index := int(draw_state.direction)
	var rock := hub.get_node_or_null("Quarry/QuarryCluster") as Node2D
	var face: Vector2 = hub.to_local(rock.global_position) if rock != null else hub.map_point(RecoveryRouteConnectionSession.RESOURCE) + Vector2(0, 20)
	# Store the position and direction at the committed strike, not the
	# miner's subsequent return path. A newly attached view never replays it.
	if serial != int(draw_state.seen):
		if serial > int(draw_state.seen):
			draw_state.strike_at = _animation_seconds
			draw_state.strike_foot = foot
			draw_state.strike_direction = MINING.heading(face - foot, heading_index)
		else:
			draw_state.erase("strike_at")
		draw_state.seen = serial
	var body_frame := -1
	if not plan.is_empty() and not occupied:
		heading_index = MINING.heading(face - foot, heading_index)
		body_frame = MINING.windup(float(plan.left))
	draw_state.direction = heading_index
	var effect_frame := -1
	if draw_state.has("strike_at"):
		effect_frame = MINING.strike_frame(_animation_seconds - float(draw_state.strike_at))
		if effect_frame < 0:
			draw_state.erase("strike_at")
		else:
			var strike_heading := int(draw_state.strike_direction)
			var strike_foot: Vector2 = draw_state.strike_foot
			if not is_instance_valid(fx):
				fx = Sprite2D.new()
				fx.name = "MiningFX_" + id.replace(":", "_")
				fx.centered = false
				fx.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
				fx.texture = MINING.mining_fx(avatar)
				fx.region_enabled = true
				fx.scale = Vector2.ONE * MINING.visual_scale(avatar)
				fx.z_index = 2
				_mine_fx[id] = fx
				add_child(fx)
			fx.region_rect = MINING.fx_region(strike_heading, effect_frame)
			fx.position = strike_foot - MINING.ANCHOR * MINING.visual_scale(avatar)
			fx.show()
			if not occupied and foot.distance_to(strike_foot) <= 2.0:
				heading_index = strike_heading
				body_frame = effect_frame
	_mine_present[id] = draw_state
	return {"body": body_frame, "heading": heading_index, "serial": serial, "fx_frame": effect_frame}


func _refresh_tracked(sprite: Sprite2D, actor_id: String, actor: Dictionary, hub: CanyonRecoveryHub) -> void:
	var foot := hub.presentation_point_for_actor(actor) if hub.has_method("presentation_point_for_actor") else hub.map_point(Vector2(float(actor.get("x", 0.0)), float(actor.get("y", 0.0))))
	var prior: Dictionary = _presentation.get(actor_id, {})
	var prior_foot: Vector2 = prior.get("foot_point", foot)
	var delta := foot - prior_foot
	var direction := str(prior.get("direction", "west"))
	if delta.length() > 0.05:
		direction = _direction_from_screen_delta(delta)
	var state := str(actor.get("state", ""))
	var carrying: bool = int(actor.get("carry_n", 0)) > 0
	var moving: bool = state in MOVING_STATES and delta.length() > 0.05
	var visual_kind := "idle"
	var frame_index := 0
	var frame_name := "idle_west_0"
	# The focused worker never falls back to the smaller v2 idle canvas: its
	# standing frame uses the same v3 baseline as every animated walk frame.
	var texture: Texture2D = WALK_FRAMES["west"][0]
	var foot_anchor := STANDARD_FOOT_ANCHOR
	if state == "harvesting":
		visual_kind = "harvest"
		frame_index = int(floor(_animation_seconds * 8.0)) % HARVEST_FRAMES.size()
		frame_name = "harvest_%d" % frame_index
		texture = HARVEST_FRAMES[frame_index]
	elif state == "dock_wait" and carrying:
		visual_kind = "unload"
		# The final empty-hands source frame is reserved for the next
		# session-authoritative frame, after _update_dock clears carry_n.
		frame_index = int(floor(_animation_seconds * 10.0)) % 3
		frame_name = "unload_%d" % frame_index
		texture = UNLOAD_FRAMES[frame_index]
		foot_anchor = UNLOAD_FOOT_ANCHORS[frame_index]
	elif state == "safe_wait" and carrying:
		visual_kind = "carry"
		var waiting_carry_frames: Array = _directional_frames(CARRY_FRAMES, direction, "southeast")
		frame_name = "carry_%s_0" % direction
		texture = waiting_carry_frames[0]
	elif carrying:
		visual_kind = "carry"
		var carry_frames: Array = _directional_frames(CARRY_FRAMES, direction, "southeast")
		frame_index = int(floor(_animation_seconds * 9.0)) % carry_frames.size() if moving else 0
		frame_name = "carry_%s_%d" % [direction, frame_index]
		texture = carry_frames[frame_index]
	elif moving:
		visual_kind = "walk"
		var walk_frames: Array = _directional_frames(WALK_FRAMES, direction, "west")
		frame_index = int(floor(_animation_seconds * 9.0)) % walk_frames.size()
		frame_name = "walk_%s_%d" % [direction, frame_index]
		texture = walk_frames[frame_index]
	sprite.region_enabled = false
	sprite.z_index = 0
	sprite.scale = Vector2.ONE
	sprite.centered = false
	sprite.texture = texture
	sprite.position = foot - foot_anchor
	sprite.visible = not bool(actor.get("dead", false))
	_presentation[actor_id] = {
		"actor_id": actor_id,
		"state": state,
		"direction": direction,
		"visual_kind": visual_kind,
		"frame_index": frame_index,
		"frame_name": frame_name,
		"foot_point": foot,
		"foot_anchor": foot_anchor,
		"sprite_scale": sprite.scale,
		"sprite_position": sprite.position,
		"moving": moving,
		"cargo_visible": carrying,
		"texture_path": texture.resource_path if texture != null else "",
	}

func _directional_frames(bank: Dictionary, direction: String, fallback: String) -> Array:
	if bank.has(direction):
		return bank[direction]
	return bank[fallback]

func _direction_from_screen_delta(delta: Vector2) -> String:
	if absf(delta.x) >= absf(delta.y) * 1.8:
		return "east" if delta.x > 0.0 else "west"
	if delta.x <= 0.0 and delta.y <= 0.0:
		return "northwest"
	if delta.x >= 0.0 and delta.y >= 0.0:
		return "southeast"
	return "east" if delta.x > 0.0 else "west"

func view_count() -> int:
	return _views.size()

func support_view_count() -> int:
	return _support_views.size()

## Test/capture-only readback. It mirrors the render choice and is never fed
## back into the route session.
func debug_snapshot(actor_id: String) -> Dictionary:
	return Dictionary(_presentation.get(actor_id, {})).duplicate(true)

func sprite_key_for(actor: Dictionary) -> String:
	var state := str(actor.get("state", ""))
	if int(actor.get("carry_n", 0)) > 0 or state in ["rescue_hold", "rescue_return"]:
		return "carry"
	if state == "harvesting":
		return "harvest"
	if state in ["to_resource", "to_relay", "to_base", "to_base_empty", "dock_wait", "injured_return", "outpost_move", "escort", "rescue_move", "rescue_return"]:
		return "walk"
	return "idle"

func texture_for_key(key: String) -> Texture2D:
	match key:
		"walk":
			return WALK
		"harvest":
			return HARVEST
		"carry":
			return CARRY
		_:
			return IDLE

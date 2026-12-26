class_name FirstRegionMineArrivalGate
extends CanvasLayer
## Player-facing bridge from the normal first-region C stop to the existing
## fixed quarter-view recovery session. JourneyPlan remains the authority for
## pass-through and stop plans.

const Session = preload("res://bridge/route_connection_session.gd")
const FieldAdapter = preload("res://bridge/route_connection_adapter.gd")
const SITE_ID := "c_quarry"

class ArrivalBlocker extends ColorRect:
	var game
	func _has_point(point: Vector2) -> bool:
		if not Rect2(Vector2.ZERO, size).has_point(point):
			return false
		# Navigation is created after this gate. Resolve its live geometry only
		# when hit-testing, and fail closed if it is absent or hidden.
		if not is_instance_valid(game) or not is_instance_valid(game.navigation):
			return true
		var bar: Control = game.navigation.bar
		if not is_instance_valid(bar) or not bar.is_visible_in_tree():
			return true
		var viewport_point := get_global_transform_with_canvas() * point
		var bar_point := bar.get_global_transform_with_canvas().affine_inverse() * viewport_point
		return not Rect2(Vector2.ZERO, bar.size).has_point(bar_point)

var game
var field = null
var _state := "idle" # idle / arrival_choice / entry_wait / field
var _entry_stance := ""
var _field_failure_button: Button
var _entry_options := {}
var _outpost_button: Button
var _boss_button: Button
var _trial_receipt: Label
var _cook_at_stop: Button
var _warehouse_now: Label
var _next_trip: Label
var _shore_choice: Button
var _forest_choice: Button
var _receipt_scroll: ScrollContainer
var _stop_footer: HBoxContainer
var _old_quarry: VBoxContainer
var _quarry_toggle: Button
var _command_trial_injury_used := false
var _guard_choices: Array[Button] = []
var _guard_restart: Button
var upgrade_panel
var handoff_watch
var _wood_watch: VBoxContainer
var _wood_progress: Label
var _outpost_warning: Label
var _enter_button: Button
var _cancel_button: Button
var _save_override_active := false
var _dismissed_here := false
var _session_serial := 0
var _save_was_disabled := false
var _overlay: ColorRect
var _panel: PanelContainer
var _notice: Label
var _outpost_dialog: ConfirmationDialog
var _outpost_owns_pause := false
var _outpost_was_paused := false

func setup(p_game) -> void:
	game = p_game
	if game != null and not game.tree_exiting.is_connected(_on_game_tree_exiting):
		game.tree_exiting.connect(_on_game_tree_exiting)

func _ready() -> void:
	layer = 70
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_choice()

func _exit_tree() -> void:
	cancel_outpost_entry()
	_restore_entry_stance()
	if field != null and is_instance_valid(field):
		field.queue_free()
	field = null
	if game != null and is_instance_valid(game):
		game.visible = true
		if game.process_mode == Node.PROCESS_MODE_DISABLED:
			game.process_mode = Node.PROCESS_MODE_INHERIT
	if _save_override_active:
		SaveGame.disabled = _save_was_disabled

func _on_game_tree_exiting() -> void:
	queue_free()

func _process(_delta: float) -> void:
	if game == null or not is_instance_valid(game):
		queue_free()
		return
	if _state == "valley":
		return
	if _cook_at_stop != null:
		var raw: int = game.storage.count_of(GameData.Item.MEAT)
		_cook_at_stop.visible = raw > 0 and _state == "arrival_choice"
		_cook_at_stop.text = "車内で調理する（倉庫の生肉%d個）" % raw
	if _warehouse_now != null and _panel.visible:
		_refresh_stop_stock()
	if _notice != null and _panel != null:
		if _warehouse_now != null:
			# The main actions stay put. Only the optional rows below them grow.
			_panel.reset_size()
		elif game.quarry_town_loop != null:
			# Hidden choices and a previous long receipt can leave empty height
			# after Container layout. Fit the live rows before placing the card.
			if game.get_meta("quarry_smith_trial", false):
				var box: VBoxContainer = _panel.get_child(0)
				var spacing := 4 if _trial_receipt.get_line_count() > 5 else 9
				if box.get_theme_constant("separation") != spacing:
					box.add_theme_constant_override("separation", spacing)
				_panel.reset_size()
			_panel.position.y = minf(168.0, 635.0 - _panel.size.y)
		_notice.position.y = _panel.position.y + _panel.size.y + 8.0
	if _field_failure_button != null:
		_field_failure_button.visible = field != null and is_instance_valid(field) and field.session.actors.keys().any(func(actor_id): return bool(field.session.actors[actor_id].get("down", false)) or field.session.expired_recovery.owns(str(actor_id)))
		if _field_failure_button.visible:
			_field_failure_button.move_to_front()
	if game.game_over:
		cancel_outpost_entry()
		cancel_pending_entry()
		_hide_choice()
		return
	if field != null:
		return
	if is_outpost_confirmation_open() and not _outpost_confirmation_context():
		cancel_outpost_entry()
	# Suppress presentation, not the unresolved decision or recall orders.
	# A ready recall must not replace a management panel with a hidden field.
	var managing: bool = game.has_open_management_panel(self)
	visible = not managing
	if managing and _at_stopped_mine():
		return
	if handoff_watch != null and handoff_watch.visible:
		if _at_stopped_mine(): return
		handoff_watch.hide()
	if upgrade_panel != null and upgrade_panel.visible:
		if _at_stopped_mine(): return
		upgrade_panel.hide()
	if _wood_watch != null and _state in ["idle", "arrival_choice"] and game.quarry_spear_craft.active and _at_stopped_mine():
		_show_wood_watch()
	if _state == "wood_watch":
		var wood: Dictionary = game.quarry_spear_craft.wood_status()
		_wood_progress.text = "%sが枯れ木を採取・運搬中\nこの依頼の入庫 %d／%d個　手荷物 %d個　倉庫 %d個" % [
			wood.worker, wood.delivered, wood.requested, wood.held, wood.stock]
		if not wood.active or not _at_stopped_mine():
			_wood_watch.hide()
			_state = "idle"
			_trial_receipt.text = str(wood.reason)
		else:
			return
	if _state == "entry_wait":
		if not _at_stopped_mine():
			cancel_pending_entry()
		else:
			var reason := str(game.world.ready_reason())
			if reason.is_empty():
				_complete_entry()
			else:
				_notice.text = "入場準備中: " + reason + "\n仲間の帰還後に入ります。取消できます。"
				_notice.show()
				_notice.position.y = _panel.position.y + _panel.size.y + 8.0
			return
	if _at_stopped_mine():
		if not _dismissed_here and _state == "idle":
			_show_choice()
		return
	# Leaving C (including a normal return turn) enables a fresh decision only
	# when C becomes a stopped destination again. It never changes trip state.
	_dismissed_here = false
	# A receipt belongs to one stop. Sales and station repairs can change
	# the warehouse before the next arrival, even on the same route.
	if _trial_receipt != null and not _trial_receipt.text.is_empty() and game.get_meta("quarry_winch_trial", false):
		_trial_receipt.text = ""
	if _state == "arrival_choice":
		_hide_choice()

func visible_state() -> String:
	return _state

## Presentation only. Readiness belongs to enter_mine(), so workers outside
## do not prevent a player from reaching its existing recall controls.
func can_reopen_from_map() -> bool:
	if not is_instance_valid(game) or not _at_stopped_mine():
		return false
	return game.world.active and game.quarry.state == "road" and game.visible and not game.game_over \
		and field == null and _state in ["idle", "arrival_choice"] \
		and game.map_ui != null and game.map_ui.is_open() \
		and not game.has_open_management_panel(game.map_ui)

func reopen_from_map() -> bool:
	if not can_reopen_from_map():
		return false
	# Existing close restores prior pause and focus/quote cleanup. No await:
	# validation, map close and choice reveal are one synchronous UI action.
	game.map_ui.close()
	_dismissed_here = false
	_show_choice()
	show()
	return true

func suspend_choice_for_panel() -> void:
	cancel_outpost_entry()
	if field == null and _state in ["arrival_choice", "entry_wait"]:
		hide()

func is_outpost_confirmation_open() -> bool:
	return _outpost_owns_pause

func _outpost_confirmation_context() -> bool:
	return is_instance_valid(game) and _state == "arrival_choice" and field == null \
		and _at_stopped_mine() and game.world.active and game.quarry.state == "road" \
		and game.visible and not game.game_over and _panel.is_visible_in_tree() \
		and not game.has_open_management_panel(self)

func request_outpost_entry() -> bool:
	if is_outpost_confirmation_open() or not _outpost_confirmation_context():
		return false
	# No options, recall, session, save or resource mutation before consent.
	_outpost_was_paused = get_tree().paused
	_outpost_owns_pause = true
	get_tree().paused = true
	_outpost_dialog.popup_centered(Vector2i(760, 360))
	_outpost_dialog.get_cancel_button().grab_focus()
	return true

func cancel_outpost_entry() -> void:
	if _outpost_dialog != null:
		_outpost_dialog.hide()
	if _outpost_owns_pause:
		_outpost_owns_pause = false
		if get_tree() != null:
			get_tree().paused = _outpost_was_paused

func _confirm_outpost_entry() -> void:
	if not is_outpost_confirmation_open():
		return
	var eligible := _outpost_dialog.visible and _outpost_confirmation_context()
	# Consume first; duplicate/stale signals cannot create a second session.
	cancel_outpost_entry()
	if eligible:
		enter_mine(true)

func enter_boss() -> bool:
	return enter_mine(false,FirstRegionCompletion.ENCOUNTER_ID)

func enter_guard_comparison(with_spear: bool) -> bool:
	if not game.get_meta("quarry_guard_comparison", false) or _session_serial != 0 or _state != "arrival_choice" or field != null:
		return false
	var guard = game.workers[2]
	if with_spear and guard.weapon != GameData.Item.SIMPLE_SPEAR:
		if not game.equip_weapon(guard, GameData.Item.SIMPLE_SPEAR):
			_notice.text = game.weapon_change_reason(guard, true)
			_notice.show()
			return false
	elif not with_spear and guard.weapon >= 0:
		if not game.unequip_weapon(guard): return false
	return enter_mine(false, "", true)

func enter_command_trial() -> bool:
	if not game.get_meta("quarry_gather_trial", false):
		return false
	if game.get_meta("quarry_return_checkpoint", false) and _session_serial > 0:
		_notice.text = "同じ開始条件でもう一方を試すには、この比較シーンを起動し直してください。"
		_notice.show()
		return false
	return enter_mine(false, "", true)

func _smith_notice(reason: String) -> bool:
	_notice.text = reason
	_notice.show()
	return false

func _watch_wood(max_units := 1) -> void:
	if _state != "arrival_choice" or not _at_stopped_mine(): return
	var result: Dictionary = game.quarry_spear_craft.request_wood(max_units)
	if not result.ok:
		_smith_notice(result.reason)
		return
	_show_wood_watch()

func _show_wood_watch() -> void:
	_hide_choice()
	_state = "wood_watch"
	_wood_watch.show()

func open_upgrade_panel() -> void:
	if field != null: return
	if upgrade_panel != null: upgrade_panel.hide()
	if handoff_watch != null: handoff_watch.hide()
	game.craft_ui.open_entry("build:workbench")

func open_handoff_watch(recipe_id := "") -> void:
	if handoff_watch == null or not _at_stopped_mine() or field != null: return
	if game.craft_ui.is_open(): game.craft_ui.close()
	_overlay.hide()
	_panel.hide()
	_notice.hide()
	upgrade_panel.hide()
	handoff_watch.watch(recipe_id)

func refresh_restored_receipt() -> void:
	if _warehouse_now != null:
		_trial_receipt.text = ""
		_refresh_stop_stock()
		return
	_trial_receipt.text = "再開した倉庫　" + _quarry_warehouse_text()

func _quarry_warehouse_text() -> String:
	return "石%d・木材%d・鉄鉱石%d・鉄%d" % [
		game.storage.count_of(GameData.Item.STONE), game.storage.count_of(GameData.Item.WOOD),
		game.storage.count_of(GameData.Item.IRON_ORE), game.storage.count_of(GameData.Item.IRON)]

func close_upgrade_panel() -> void:
	if upgrade_panel == null: return
	upgrade_panel.hide()
	if field == null and _at_stopped_mine():
		_show_choice()

func enter_valley(wind := false,tidal := false,grove := false,roam := false) -> bool:
	if not game.get_meta("quarry_winch_trial", false) or not _outpost_confirmation_context():
		return false
	_entry_options = {"valley":true,"roam":roam,"wind":wind,"tidal":tidal,"grove":grove}
	if not game.world.ready_reason().is_empty():
		_entry_stance = str(game.operations.stance)
		if not game.operations.set_stance("recall"):
			_entry_stance = ""
			_entry_options.clear()
			return false
		_state = "entry_wait"
		_station_choice()
		_cancel_button.show()
		return false
	return _complete_entry()

func _open_valley() -> bool:
	var wind: bool = _entry_options.get("wind",false)
	var tidal: bool = _entry_options.get("tidal",false)
	var grove:bool = _entry_options.get("grove",false)
	var roam:bool = _entry_options.get("roam",false)
	_entry_options.clear()
	_hide_choice()
	game.close_other_panels(null)
	game.visible = false
	game.process_mode = Node.PROCESS_MODE_DISABLED
	_save_was_disabled = SaveGame.disabled
	_save_override_active = true
	SaveGame.disabled = true
	_state = "valley"
	if roam:
		field = preload("res://scenes/roam/frontier.gd").new()
	else:
		field = preload("res://scenes/valley/expedition.tscn").instantiate()
		field.wind = wind
		field.tidal = tidal
		field.grove = grove
	field.prepare(game)
	field.returned.connect(_leave_valley, CONNECT_ONE_SHOT)
	add_child(field)
	show()
	return true

func _leave_valley(receipt: String) -> void:
	if _state != "valley": return
	field.queue_free()
	field = null
	game.visible = true
	game.process_mode = Node.PROCESS_MODE_INHERIT
	SaveGame.disabled = _save_was_disabled
	_save_override_active = false
	_restore_entry_stance()
	_state = "idle"
	_dismissed_here = false
	_trial_receipt.text = receipt.replace("谷で入庫　", "この便の入庫　")
	_show_choice()

func enter_vein() -> bool:
	return enter_mine(false, "", false, "vein")

func enter_terrace() -> bool:
	return enter_mine(false, "", false, "terrace")

func enter_smith_guard() -> bool:
	if not game.get_meta("quarry_smith_trial", false): return false
	return enter_mine(false, "", true)

func _smith_guard_reason() -> String:
	if game.workers.size() < 3: return "護衛する仲間がそろっていません"
	if game.workers[2].weapon != GameData.Item.SIMPLE_SPEAR:
		return "簡易槍を製作し、倉庫に届いたら護衛のモモに装備してください。"
	if not Session.TrialLooseStock.has_pick(int(game.workers[0].tools.get("mine", -1))):
		return "採取係のネズ吉に石のピッケル以上を装備してください。"
	return ""

func enter_mine(outpost := false, encounter := "", command_trial := false, source_kind := "rock") -> bool:
	var smith: bool = game.get_meta("quarry_smith_trial", false)
	if source_kind == "terrace" and (not game.get_meta("quarry_winch_trial", false) or outpost or command_trial or not encounter.is_empty()): return false
	if source_kind not in ["rock", "vein", "terrace"] or (source_kind == "vein" and (not smith or command_trial or outpost or not encounter.is_empty())): return false
	if command_trial and game.quarry_town_loop != null and not smith: return false
	if _state != "arrival_choice" or field != null or not _at_stopped_mine() or game.game_over or game.has_open_management_panel():
		return false
	if smith and command_trial and not _smith_guard_reason().is_empty():
		return _smith_notice(_smith_guard_reason())
	# Refuse unsupported boss equipment before a pending recall changes orders.
	# Session creation rechecks this boundary if equipment changes while waiting.
	if encounter == FirstRegionCompletion.ENCOUNTER_ID:
		var loadout_reason := Session.boss_loadout_reason(game)
		if not loadout_reason.is_empty():
			_notice.text = loadout_reason
			_notice.show()
			return false
	_entry_options = {"outpost_enabled": outpost,"encounter_id":encounter}
	if source_kind == "vein": _entry_options["trial_source_kind"] = source_kind
	if game.get_meta("quarry_winch_trial", false) and source_kind in ["rock", "terrace"] and not outpost and not command_trial and encounter.is_empty():
		_entry_options["trial_terrace"] = true
		_entry_options["show_upper_controls"] = source_kind == "terrace"
	if game.get_meta("quarry_gather_trial", false) and not outpost and encounter.is_empty():
		_entry_options["trial_manual_mining"] = true
	if command_trial:
		if not game.get_meta("quarry_gather_trial", false) or outpost or not encounter.is_empty():
			_entry_options.clear()
			return false
		_entry_options["quarry_command_trial"] = true
	# Ordinary C entry is the one-site route-engineering verification. The optional
	# outpost fixture remains separate so combat never changes cart-route state.
	if not outpost:
		_entry_options["mine_path_engineering"] = true
		_entry_options["cart_shortcut_cleared"] = bool(game.world.call("c_quarry_cart_shortcut_cleared")) if game.world != null and game.world.has_method("c_quarry_cart_shortcut_cleared") else false
	if not game.world.ready_reason().is_empty():
		_entry_stance = str(game.operations.stance)
		if not game.operations.set_stance("recall"):
			_entry_stance = ""
			return false
		_state = "entry_wait"
		_station_choice()
		_outpost_warning.visible = outpost
		_enter_button.disabled = true
		_outpost_button.disabled = true
		_boss_button.disabled = true
		_enter_button.text = "仲間の帰還を待っています"
		_cancel_button.show()
		_notice.text = "入場準備中: " + str(game.world.ready_reason())
		_notice.show()
		return false # Compatibility: true means a field was actually created.
	return _complete_entry()

func cancel_pending_entry() -> void:
	if _state != "entry_wait":
		return
	_restore_entry_stance()
	_entry_options.clear()
	_state = "arrival_choice"
	_enter_button.disabled = false
	_outpost_button.disabled = false
	_refresh_boss_choice()
	_outpost_warning.visible = _trial_receipt == null
	_enter_button.text = _rock_entry_label()
	_cancel_button.hide()
	_notice.hide()

func _restore_entry_stance() -> void:
	if _entry_stance.is_empty():
		return
	if game != null and is_instance_valid(game):
		if not game.operations.set_stance(_entry_stance):
			game.operations.stance = _entry_stance
	_entry_stance = ""

func _complete_entry() -> bool:
	if _entry_options.get("valley", false):
		return _open_valley()
	if _entry_options.get("quarry_command_trial", false) and game.get_meta("quarry_smith_trial", false):
		var reason := _smith_guard_reason()
		if not reason.is_empty():
			cancel_pending_entry()
			_entry_options.clear()
			return _smith_notice(reason)
	var next_id := _session_serial + 1
	var made: Dictionary = Session.create_from_game(game, "mine-arrival-%03d" % next_id, _entry_options)
	if not bool(made.get("ok", false)):
		cancel_pending_entry()
		_restore_entry_stance()
		_entry_options.clear()
		_notice.text = "採掘地に入れません: " + str(made.get("reason", "不明な理由"))
		_notice.show()
		return false
	if _entry_options.get("quarry_command_trial", false):
		if game.get_meta("quarry_guard_comparison", false) or game.get_meta("quarry_smith_trial", false):
			made.session.guard_comparison = preload("res://bridge/quarry_guard_comparison.gd").new()
			made.session.guard_comparison.setup(made.session)
		elif game.get_meta("quarry_return_checkpoint", false):
			_prepare_return_checkpoint(made.session)
		else:
			_prepare_command_encounter(made.session)
	var show_upper: bool = _entry_options.get("show_upper_controls", false)
	_entry_options.clear()
	_session_serial = next_id
	_save_was_disabled = SaveGame.disabled
	_save_override_active = true
	SaveGame.disabled = true
	_hide_choice()
	game.close_other_panels(null)
	game.visible = false
	game.process_mode = Node.PROCESS_MODE_DISABLED
	field = FieldAdapter.new()
	field.name = "FirstRegionMineRecoveryField"
	field.show_upper_controls = show_upper
	field.configure(game, made.session)
	add_child(field)
	show()
	field.exit_to_horizontal.connect(_on_field_exit)
	_state = "field"
	return true

## A reproducible post-mining checkpoint. The four stones come out of this rock
## exactly once. Walking, pickup, docking and warehouse receipt run after input.
func _prepare_return_checkpoint(session) -> void:
	var rock: Dictionary = session.resources[session.trial_rock_id]
	rock.remaining -= 4
	session.relay_stock[GameData.Item.STONE] = 3
	session.depot_stock[GameData.Item.STONE] = 1
	for id in session.actors:
		var actor: Dictionary = session.actors[id]
		actor.x = session.parking_anchor().x
		actor.y = session.parking_anchor().y
		actor.state = "idle"
		actor.path = []
		actor.path_index = 0
		session.mine_rescue_traces.anchor_actor(session, id)
	session._trial_log("return_comparison")

## This trial keeps its encounter in the same field session as the crew and cargo.
## Each visit starts a new group of wildlife; it grants no inventory on spawn.
func _prepare_command_encounter(session) -> void:
	# Set the demonstration's initial condition on first deployment so time spent
	# reading the arrival screen cannot heal it. Later sorties use the live crew HP.
	if game.get_meta("quarry_injured_guard_start", false) and not _command_trial_injury_used and session.actors.has("worker:2"):
		var guard_actor: Dictionary = session.actors["worker:2"]
		guard_actor.hp = minf(guard_actor.hp, FieldOperations.RETREAT_HP + CrewStatusDB.RAID_HIT_HP)
		_command_trial_injury_used = true
	var creatures := [
		{"id":"quarry_prey", "kind":"dune_horn", "pos":Session.MINE_PATH_STEP + Vector2(6, 55), "hostile":false},
		{"id":"quarry_stalker", "kind":"sand_stalker", "pos":Session.RESOURCE + Vector2(-10, 88), "hostile":true},
	]
	for creature in creatures:
		var health := float(EventDB.ENEMIES[creature.kind].hp)
		var pos: Vector2 = creature.pos
		session.outpost_enemies[creature.id] = {
			"id":creature.id, "kind":creature.kind, "lane":"quarry", "hostile":creature.hostile,
			"home_x":pos.x, "home_y":pos.y, "x":pos.x, "y":pos.y,
			"hp":health, "max_hp":health, "attack_left":1.0,
			"target":"", "engager":"", "dead":false,
		}

func fail_field_to_menu(reason: String) -> bool:
	if field == null or not is_instance_valid(field): return false
	var failed = field
	if failed.life_clock != null:
		reason += "\n" + failed.life_clock.failure_status_text()
	field = null
	failed.process_mode = Node.PROCESS_MODE_DISABLED
	failed.hide()
	# Restore parentage before destroying the adapter; never commit this session.
	failed.call("_restore_workers")
	remove_child(failed)
	failed.queue_free()
	_restore_entry_stance()
	_entry_options.clear()
	_state = "failed"
	_dismissed_here = true
	_hide_choice()
	_field_failure_button.hide()
	game.visible = true
	game.process_mode = Node.PROCESS_MODE_INHERIT
	var previous_disabled := _save_was_disabled
	_save_override_active = false
	if not game.game_over: game._game_over()
	game.save_ui.open_failed_field(reason, previous_disabled)
	return true

func reset_failed_entry() -> void:
	if _state == "failed":
		_state = "idle"
		_dismissed_here = false

func _depart_to_town() -> void:
	if game.quarry_town_loop == null or _state != "arrival_choice" or not _at_stopped_mine(): return
	var result: Dictionary = game.quarry_town_loop.depart()
	if not result.ok:
		_notice.text = str(result.reason)
		_notice.show()
		return
	_dismissed_here = true
	_hide_choice()

func _view_fuel_station() -> void:
	if _state != "arrival_choice" or not _at_stopped_mine(): return
	game.map_ui.open()
	game.map_ui.select_region(NpcFuelFacility.SITE)

func decline_entry() -> bool:
	if _state not in ["arrival_choice", "entry_wait"] or field != null or not _at_stopped_mine():
		return false
	cancel_pending_entry()
	_dismissed_here = true
	_hide_choice()
	if game.map_ui != null:
		game.map_ui.open()
	return true

func _on_field_exit(result: Dictionary) -> void:
	if field == null:
		return
	var exiting = field
	field = null
	if is_instance_valid(exiting):
		exiting.queue_free()
	if game != null and is_instance_valid(game):
		game.visible = true
		game.process_mode = Node.PROCESS_MODE_INHERIT
	SaveGame.disabled = _save_was_disabled
	_save_override_active = false
	_restore_entry_stance()
	_dismissed_here = true
	_state = "idle"
	_hide_choice()
	if game != null and is_instance_valid(game):
		game.director.note(return_receipt(result))
		var winch: Dictionary = exiting.session.winch_recovery_status() if result.get("ok",false) else {}
		if not winch.is_empty() and game.quarry_town_loop != null:
			game.quarry_town_loop.observe_winch_return(winch)
		if _trial_receipt != null:
			var report: Dictionary = exiting.session.quarry_trial_snapshot()
			if game.get_meta("quarry_smith_trial", false):
				var summary: Dictionary = result.get("summary", {})
				_trial_receipt.text = "この便の確定入庫　%s\n帰還時の倉庫　%s" % [
					_receipt_cargo(summary.get("deposited", {})), _quarry_warehouse_text()]
				var at_source := _receipt_cargo(summary.get("unhauled_by_item", {}))
				var at_dock := _receipt_cargo(summary.get("left_outside", {}))
				if at_source != "なし": _trial_receipt.text += "\n現地に残した荷　" + at_source
				if at_dock != "なし": _trial_receipt.text += "\n搬入口に残した荷　" + at_dock
			else:
				_trial_receipt.text = "この便の入庫：石%d個　帰還時の倉庫：石%d個" % [report.banked, game.storage.count_of(GameData.Item.STONE)]
				var wood := int(result.get("summary", {}).get("deposited", {}).get(GameData.Item.WOOD, 0))
				if wood > 0:
					_trial_receipt.text += "\n木材の入庫：%d個　帰還時の倉庫：木材%d個" % [wood, game.storage.count_of(GameData.Item.WOOD)]
				if report.ground > 0:
					_trial_receipt.text += "\n横視点の採石場に残した石：岩の足元に%d個" % report.ground
				var ground_wood := int(report.get("ground_by_item", {}).get(GameData.Item.WOOD, 0))
				if ground_wood > 0:
					_trial_receipt.text += "\n岩の足元に残した木材：%d個" % ground_wood
				if report.left_at_vehicle > 0:
					_trial_receipt.text += "\n車体の搬入口に残した石：%d個" % report.left_at_vehicle
				if game.quarry_town_loop != null:
					_trial_receipt.text += "\n" + game.town_ui.quarry_reserve_text()
			if not winch.is_empty():
				var winch_receipt := preload("res://bridge/quarry_winch_goal.gd").return_text(winch)
				if not winch_receipt.is_empty(): _trial_receipt.text += "\n" + winch_receipt
			if exiting.session.trial_terrace:
				var haul: Dictionary = exiting.session.terrace_status()
				if haul.trips > 0:
					_trial_receipt.text += "\n上段から入庫 %d個・%d往復　上段に残した鉄鉱石 %d個" % [haul.banked, haul.trips, haul.ground]
			if exiting.session.guard_comparison != null:
				_trial_receipt.text = exiting.session.guard_comparison.result_text(exiting.session) + "\n" + _trial_receipt.text
				print("GUARD_COMPARISON_RETURN ", JSON.stringify(exiting.session.guard_comparison_snapshot()))
				if _guard_restart != null:
					game.process_mode = Node.PROCESS_MODE_DISABLED
					for choice in _guard_choices: choice.disabled = true
					_guard_restart.show()
			_dismissed_here = false

## Presentation only: a failed/malformed result must not look like an empty
## successful delivery. The session remains the sole cargo/commit authority.
func return_receipt(result: Variant) -> String:
	if not result is Dictionary or not result.get("ok") is bool:
		return "帰還結果を確認できません。搬入内容は未確認です。"
	if not result.ok:
		var reason: Variant = result.get("reason")
		return "帰還を確認できません: " + reason if reason is String and not reason.is_empty() else "帰還結果は未確認です。"
	var summary: Variant = result.get("summary")
	if not summary is Dictionary or not summary.has("deposited") or not summary.has("left_outside"):
		return "帰還結果を確認できません。搬入内容は未確認です。"
	if summary.has("conservation_ok") and (not summary.conservation_ok is bool or not summary.conservation_ok):
		return "帰還結果の数量の整合を確認できません。搬入内容は未確認です。"
	var loaded := _receipt_cargo(summary.deposited)
	var outside := _receipt_cargo(summary.left_outside)
	var prefix := "帰還結果に未確認の荷物があります。" if loaded == "未確認" or outside == "未確認" else "採掘地から車体へ帰還。"
	if summary.get("unhauled_by_item") is Dictionary and not summary.unhauled_by_item.is_empty():
		return prefix + "車内へ搬入: %s。岩の足元に%s。搬入口に残す: %s。" % [loaded, _receipt_cargo(summary.unhauled_by_item), outside]
	if summary.get("unhauled_stone", 0) is int and summary.get("unhauled_stone", 0) > 0:
		return prefix + "車内へ搬入: %s。岩の足元に石×%d。搬入口に残す: %s。" % [loaded, summary.unhauled_stone, outside]
	return prefix + "車内へ搬入: " + loaded + "。Cに残す: " + outside + "。"

func _receipt_cargo(cargo: Variant) -> String:
	if not cargo is Dictionary:
		return "未確認"
	# Validate before sorting: unknown/mixed keys and lossy count coercions must
	# not silently become known items or disappear from the receipt.
	for item in cargo:
		if not item is int or not GameData.ITEM_NAMES.has(item):
			return "未確認"
		var count: Variant = cargo[item]
		if typeof(count) not in [TYPE_INT, TYPE_FLOAT] or count < 0:
			return "未確認"
		if count is float and (not is_finite(count) or count != floor(count) or count >= 9223372036854775808.0):
			return "未確認"
	var items: Array = cargo.keys()
	items.sort()
	var rows: PackedStringArray = []
	for item in items:
		if cargo[item] > 0:
			rows.append("%s×%d" % [GameData.ITEM_NAMES[item], int(cargo[item])])
	return "なし" if rows.is_empty() else "、".join(rows)

func _at_stopped_mine() -> bool:
	return game != null and game.world != null and game.world.first_region() and game.world.region == SITE_ID and game.world.phase == "stopped"

func _open_cook_at_stop() -> void:
	if _state != "arrival_choice" or not _at_stopped_mine() or field != null or game.storage.count_of(GameData.Item.MEAT) <= 0:
		return
	# The next frame suppresses the arrival card while a management panel is
	# open. Re-entry and the choice remain intact after closing the recipe.
	game.craft_ui.open_entry("cook")

func _rock_entry_label() -> String:
	if game.get_meta("quarry_winch_trial", false): return "旧採石場の露岩へ"
	return "同じ岩へ遠征" if _trial_receipt != null else "採掘地に入る"

var atlas
var back_atlas:Button

# The original decline path opens the route map. Going aboard is reversible
# without suggesting a new destination or committing a travel request.
func board_at_stop() -> void:
	if atlas==null or not atlas.is_visible_in_tree() or not _outpost_confirmation_context():return
	_dismissed_here=true
	_hide_choice()
	game.base_view.set_mode(BaseView.Mode.INTERIOR,true)

func return_to_station() -> void:
	if atlas==null or _state!="idle" or field!=null or not _at_stopped_mine():return
	if not game.world.active or game.quarry.state!="road" or game.game_over or game.has_open_management_panel(self):return
	_dismissed_here=false
	_show_choice()
	show()

func more_at_stop():
	atlas.hide()
	back_atlas.show()
	_panel.modulate.a=1

func _station_choice():
	if atlas==null:return
	back_atlas.hide()
	var open:bool=_panel.visible and _state=="arrival_choice"
	_panel.modulate.a=0.0 if open else 1.0
	atlas.visible=open
	if open:atlas.refresh()

func _show_choice() -> void:
	_state = "arrival_choice"
	_notice.hide()
	if _warehouse_now != null:
		_set_old_quarry(false)
		_receipt_scroll.scroll_vertical = 0
		_refresh_stop_stock()
	elif _trial_receipt != null and _trial_receipt.text.is_empty():
		_trial_receipt.text = "到着時の倉庫　" + _quarry_warehouse_text()
	_enter_button.disabled = false
	_outpost_button.disabled = false
	_refresh_boss_choice()
	_outpost_warning.visible = _trial_receipt == null
	_enter_button.text = _rock_entry_label()
	_cancel_button.hide()
	_overlay.show()
	_panel.show()
	_station_choice()

func _refresh_boss_choice() -> void:
	var done:bool=FirstRegionCompletion.boss_returned(game.world.region_completion)
	_boss_button.disabled=done
	_boss_button.text="採石場の主：撃破・帰還確定済み" if done else "採石場の主に挑む（地域目標）"

func _hide_choice() -> void:
	cancel_outpost_entry()
	if _state == "arrival_choice":
		_state = "idle"
	if _overlay != null:
		_overlay.hide()
	if _panel != null:
		_panel.hide()
	if _notice != null:
		_notice.hide()

const TripGuide=preload("res://ui/first_loop_guide.gd")


func _missing_pick_step() -> String:
	if game.storage.count_of(GameData.Item.PICKAXE)+game.storage.count_of(GameData.Item.ADV_PICK)>0:
		return "倉庫のピッケルを仲間に装備。"
	if game.quarry_upgrades and game.quarry_upgrades.levels.workbench>0:
		return "作業台で木材2・鉄1を使って製作し、装備。"
	return "製作で作業台Lv.2へ　木材1・鉄1。"


func _refresh_stop_stock() -> void:
	var flax:int=game.storage.count_of(GameData.Item.TIDE_FLAX)
	var gem:int=game.storage.count_of(GameData.Item.PRISM)
	var visit:Dictionary=game.get_meta("jade_valley",{})
	var high:Dictionary=visit.get("wind",{})
	var tide:Dictionary=visit.get("tide",{})
	_warehouse_now.text = "倉庫　"+_quarry_warehouse_text()+("・潮麻%d・澄晶%d" % [flax,gem] if not tide.is_empty() else "")
	var pick_ready:=TripGuide.jade_pick_equipped(game)
	if visit.get("boots",false) and not pick_ready:
		_next_trip.text="潮麻は採取可。晶柱には鉄製ピッケルが必要。\n"+_missing_pick_step()
	elif visit.get("boots",false):
		if visit.get("tip",false):
			var intact:bool = tide.get("spots",[]).any(func(row):return row[2]=="core")
			var dropped:bool = tide.get("spots",[]).any(func(row):return row[2]=="gem")
			if intact: _next_trip.text="白潮の干潟　澄晶刃で深層晶柱へ。"
			elif dropped: _next_trip.text="白潮の干潟　浜に残した澄晶を回収できる。"
			elif gem>0: _next_trip.text="白潮の干潟　街の市場で澄晶1個を%d Crで売却可。" % TownDB.TIDE_SURPLUS[GameData.Item.PRISM]
			else: _next_trip.text="白潮の干潟　深層晶柱を採掘済み。"
			_next_trip.text+="\n澄晶刃を装着済み"
		else:
			_next_trip.text=("白潮の干潟　舟の在庫で澄晶刃を作れる。" if game.warehouse_discard_limit(GameData.Item.PRISM)>=2 and game.warehouse_discard_limit(GameData.Item.TIDE_FLAX)>=1 else "白潮の干潟　回収目標「島の支度」で潮麻と澄晶へ。")
			_next_trip.text+="\n澄晶刃は澄晶2・潮麻1"
		_next_trip.text+="　"+("浮桟橋を開通済み" if tide.get("board",false) else "浮桟橋は潮麻3")
	elif high.get("receipts",0)>=3:
		_next_trip.text="晶柱に必要な磯靴は鉄製ピッケルと併用。\n段丘で鉄1・石1を使う。鉄鉱石は加工室で精錬。"
	elif pick_ready:
		_next_trip.text="鉄製ピッケルで硬い露頭へ。段丘で鉱石3を入庫。\n磯靴を作ると、白潮の干潟で澄晶を採れる。"
	elif game.storage.count_of(GameData.Item.PICKAXE)+game.storage.count_of(GameData.Item.ADV_PICK)>0:
		_next_trip.text="倉庫のピッケルを仲間に装備。\n谷・段丘の硬い露頭が掘れる。"
	elif game.quarry_upgrades and game.quarry_upgrades.levels.workbench>0:
		_next_trip.text="作業台Lv.2以上　鉄製ピッケルを頼める。\n木材2・鉄1を用意。鉄の不足分は自動精錬。"
	elif game.storage.count_of(GameData.Item.IRON)>0:
		_next_trip.text="製作で作業台Lv.2へ　木材1・鉄1。\n鉄製ピッケル用に木材2・鉄1を残そう。"
	elif game.storage.count_of(GameData.Item.IRON_ORE)>=3:
		_next_trip.text="帰り道の右上から精錬。"+_town_note()+"\n木材と鉄で作業台を強化 → 鉄製ピッケルを装備。"
	else:
		_next_trip.text="谷の回収目標「旅支度」で木・石・鉄鉱石を入庫。\n"+_town_note()+"鉄鉱石3は道具用に残す。"
	if visit.get("tip",false) and not visit.get("veil",false) and gem>0:
		_next_trip.text="森床で澄晶1と食料2を面布に。谷の粉じんも防ぐ。\n棘よけ籠は結び蔓2・木材2で加工室へ。"
	if _shore_choice!=null and _shore_choice.is_hovered():
		_next_trip.text=_shore_hint(visit,tide)
	if _forest_choice!=null:
		var vine:int=game.storage.count_of(GameData.Item.VINE)
		var kit:=preload("res://ui/craftdesk/plan.gd").basket_status(game)
		_forest_choice.text="巨樹の森床へ　"+("面布" if visit.get("veil",false) else ("籠あり" if kit=="入庫済み" else "赤実"))
		if _forest_choice.is_hovered():
			_next_trip.text="外の林で食料を補給。棘よけ籠でうろの奥へ。\n手前の結び蔓 %d/2・木材2 を車内の作業台で編む。"%vine
			if kit=="入庫済み":
				var left:bool=visit.get("grove",{}).get("spots",[[0,0,"bower"]]).any(func(s):return s[2] in ["bower","heartfruit"])
				var canopy:Dictionary=visit.get("grove",{}).get("growth",{})
				for k in canopy:
					if k.begins_with("bower/") and canopy[k]>=72: left=true
				var gear_tip:="面布で胞子を防げる。" if visit.get("veil",false) else "澄晶1・食料2で面布を作れる。"
				_next_trip.text="棘よけ籠を携行。"+gear_tip+"\n"+("うろなら1人で赤実を集められる。" if left else "うろの赤実は別の土地で働くと回復。")
			elif kit in ["保留中","作業場","運搬中"]:
				_next_trip.text=preload("res://ui/craftdesk/plan.gd").basket_hint(kit)
			elif kit=="注文済み": _next_trip.text="籠を注文済み。車内で入庫を待つと\n次の森床で巨樹のうろに入れる。"
	_receipt_scroll.visible = not _trial_receipt.text.is_empty()

func _town_note() -> String:
	var t=game.town
	if t.supply!="accepted" or game.quarry_town_loop==null:return "街で木材6を納品。"
	var item:=int(t.supply_item)
	var gap:int=game.quarry_town_loop.supply_gap(item,t.supply_count)
	if gap>0:return "納品にあと%s%d。"%[ItemDB.name_of(item),gap]
	return "街で"+t.supply_text()+"を納品。"

func _shore_hint(visit:Dictionary,tide:Dictionary) -> String:
	var detail:="晶柱は磯靴＋鉄製ピッケル。潮麻は装備不要。"
	if visit.get("boots",false) and not TripGuide.jade_pick_equipped(game):
		detail="潮麻は採取可。晶柱には鉄製ピッケルを装備。"
	elif visit.get("boots",false):
		detail="北は徒歩。南は満潮で荷車が待機。"+("浮桟橋が開通済み。" if tide.get("board",false) else "潮麻3で近道。")
	if int(tide.get("relay",{}).get("site",-1))>=0:
		return detail+"\n浜に集荷箱あり。鉄鉱石を荷車でまとめて回収。"
	var shortage:String=preload("res://scenes/valley/relay.gd").supplies_needed(game)
	if not shortage.is_empty():
		return detail+"\n徒歩可。箱に"+shortage+"不足。段丘で補給。"
	return detail+"\n徒歩便可。木2・石1で浜に集荷箱を置くと荷車便。"

func _set_old_quarry(open: bool) -> void:
	_old_quarry.visible = open
	_quarry_toggle.text = "－ 旧採石場を閉じる" if open else "＋ 旧採石場"

func _build_valley_stop(box: VBoxContainer, detail: Label) -> void:
	box.add_theme_constant_override("separation", 6)
	detail.text = "谷の「回収目標」→ 旅支度で木・石・鉄鉱石を入庫。\n鉄製ピッケルで硬い露頭へ。段丘で荷車を強化。"
	_next_trip=detail
	detail.add_theme_font_size_override("font_size", 15)
	detail.custom_minimum_size = Vector2(396, 48)
	_warehouse_now = UIKit.lbl("", 15, Color("a0efd2"))
	_warehouse_now.custom_minimum_size.y = 24
	box.add_child(_warehouse_now)
	var valley := UIKit.button("翡翠の谷へ", enter_valley)
	valley.tooltip_text = "岩棚の鉄は通常4打、鉄製3打、澄晶刃2打。粉じん対策は森の面布。"
	valley.alignment = HORIZONTAL_ALIGNMENT_CENTER
	valley.custom_minimum_size.y = 42
	valley.add_theme_font_size_override("font_size", 17)
	valley.add_theme_stylebox_override("normal", UIKit.box(Color("18604f"), Color("75e6bf")))
	valley.add_theme_stylebox_override("hover", UIKit.box(Color("217561"), UIKit.C_ACCENT))
	var stops := HBoxContainer.new()
	box.add_child(stops)
	valley.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	valley.custom_minimum_size.x = 112
	stops.add_child(valley)
	var wind := UIKit.button("風鳴りの段丘へ", enter_valley.bind(true))
	wind.tooltip_text = "強風は細坂と北の橋の荷運びに影響。南に渡し板を架けると風裏へ。"
	wind.alignment = HORIZONTAL_ALIGNMENT_CENTER
	wind.custom_minimum_size = Vector2(132,42)
	wind.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	wind.add_theme_font_size_override("font_size",16)
	wind.add_theme_stylebox_override("normal", UIKit.box(Color("614328"), Color("e7bc78")))
	stops.add_child(wind)
	var shore := UIKit.button("白潮の干潟へ",enter_valley.bind(false,true))
	_shore_choice=shore
	shore.alignment=HORIZONTAL_ALIGNMENT_CENTER
	shore.custom_minimum_size=Vector2(118,42)
	shore.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	shore.add_theme_font_size_override("font_size",16)
	shore.add_theme_stylebox_override("normal",UIKit.box(Color("114a68"), Color("80cdf4")))
	stops.add_child(shore)
	var workshop := UIKit.button("車内の加工・設備強化", open_upgrade_panel)
	workshop.custom_minimum_size.y = 40
	workshop.alignment = HORIZONTAL_ALIGNMENT_CENTER
	var workrow:=HBoxContainer.new()
	box.add_child(workrow)
	workshop.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	workshop.add_theme_font_size_override("font_size",16)
	workrow.add_child(workshop)
	_forest_choice=UIKit.button("巨樹の森床へ",enter_valley.bind(false,false,true))
	_forest_choice.add_theme_stylebox_override("normal",UIKit.box(Color("365122"),Color("b2de76")))
	_forest_choice.add_theme_font_size_override("font_size",16)
	_forest_choice.custom_minimum_size.x=177
	_forest_choice.alignment=HORIZONTAL_ALIGNMENT_CENTER
	workrow.add_child(_forest_choice)
	var travel := HBoxContainer.new()
	travel.custom_minimum_size.y = 40
	box.add_child(travel)
	var town := UIKit.button("街へ戻る（A）", _depart_to_town)
	town.custom_minimum_size.x = 160
	town.alignment = HORIZONTAL_ALIGNMENT_CENTER
	travel.add_child(town)
	var station := UIKit.button("D 旧給油所を地図で見る", _view_fuel_station)
	station.name = "StationPlan"
	station.tooltip_text = "復旧に必要な物資と営業状況を確認できます。出発先は地図で選びます。"
	station.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	station.alignment = HORIZONTAL_ALIGNMENT_CENTER
	travel.add_child(station)

	# Long legacy reports can scroll without displacing the route choices.
	_receipt_scroll = ScrollContainer.new()
	_receipt_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_receipt_scroll.custom_minimum_size.y = 46
	box.add_child(_receipt_scroll)
	_trial_receipt = UIKit.lbl("", 15, Color("ffdd9c"))
	_trial_receipt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_trial_receipt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_receipt_scroll.add_child(_trial_receipt)
	_stop_footer = HBoxContainer.new()
	box.add_child(_stop_footer)
	_quarry_toggle = UIKit.button("＋ 旧採石場", func(): _set_old_quarry(not _old_quarry.visible))
	_quarry_toggle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_quarry_toggle.add_theme_font_size_override("font_size", 14)
	_stop_footer.add_child(_quarry_toggle)
	_cook_at_stop = UIKit.button("車内で調理する", _open_cook_at_stop)
	_cook_at_stop.name = "QuarryCookAtStop"
	_cook_at_stop.add_theme_font_size_override("font_size", 14)
	_cook_at_stop.hide()
	_stop_footer.add_child(_cook_at_stop)
	_old_quarry = VBoxContainer.new()
	_old_quarry.hide()
	box.add_child(_old_quarry)
	var ore := HBoxContainer.new()
	_old_quarry.add_child(ore)
	var vein := UIKit.button("鉄鉱石を回収", enter_vein)
	vein.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ore.add_child(vein)
	var upper := UIKit.button("上段で鉄鉱石を運ぶ", enter_terrace)
	upper.tooltip_text = "下段から階段または坂で上段へ。手押し車は坂を使います。"
	upper.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ore.add_child(upper)

func _build_choice() -> void:
	_overlay = ArrivalBlocker.new()
	_overlay.game = game
	_overlay.name = "MineArrivalModalBlocker"
	_overlay.color = Color("081825aa") if game.get_meta("quarry_winch_trial",false) else Color(0.03, 0.05, 0.05, 0.22)
	_overlay.position = Vector2.ZERO
	_overlay.size = Vector2(1280, 720)
	_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_overlay)
	_panel = PanelContainer.new()
	_panel.name = "MineArrivalChoice"
	_panel.position = Vector2(774, 168)
	_panel.custom_minimum_size = Vector2(430, 214)
	_panel.add_theme_stylebox_override("panel", UIKit.box(Color("20332c", 0.97), Color("e5c57c"), 2, 10))
	add_child(_panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 9)
	_panel.add_child(box)
	var trial: bool = game.get_meta("quarry_gather_trial", false)
	var title := "C 鉱山入口に到着"
	if trial:
		title = "C 古い採石場 ｜ 戦闘指示" if game.get_meta("quarry_injured_guard_start", false) else "C 古い採石場 ｜ 岩の採取試験"
	if game.get_meta("quarry_return_checkpoint", false):
		title = "C 古い採石場 ｜ 帰還の比較"
	var guard_comparison: bool = game.get_meta("quarry_guard_comparison", false)
	if guard_comparison: title = "C 古い採石場 ｜ 護衛の装備比較"
	if game.quarry_town_loop != null: title = "C 古い採石場 ｜ 街への搬出"
	var smith: bool = game.get_meta("quarry_smith_trial", false)
	if smith: title = "C 古い採石場 ｜ 簡易槍の製作"
	var upgrade: bool = game.get_meta("quarry_upgrade_trial", false)
	if upgrade: title = "C 古い採石場 ｜ 採掘と設備強化"
	var winch: bool = game.get_meta("quarry_winch_trial", false)
	if winch: title = "C 翡翠の谷　｜　停車地点"
	box.add_child(UIKit.lbl(title, 22))
	var detail := UIKit.lbl("車体は停車しています。固定クォータービューの採掘地に入るか、全体マップで次の行き先を選びます。", 16)
	detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	detail.custom_minimum_size = Vector2(396, 62)
	box.add_child(detail)
	var craft: Button
	if trial:
		detail.text = "素手で小石と落ち木を拾い、車に運べます。持ち帰った石2個と木材1個でツルハシを作ると、この岩を掘れます。"
		craft = UIKit.button("加工：石のツルハシを見る", func(): game.craft_ui.open_entry("tool_hammer"))
		if not winch: box.add_child(craft)
		if winch:
			craft.text = "石のピッケルを作る"
			_build_valley_stop(box, detail)
		elif smith:
			detail.text = "露岩では小石と落ち木を拾えます。石のピッケルを装備すると鉄鉱脈を掘れます。槍の柄は横視点の枯れ木から採取します。"
			box.add_child(UIKit.button("鉄鉱脈へ遠征", enter_vein))
			box.add_child(UIKit.button("枯れ木から木材を採取" if upgrade else "枯れ木で柄木を採取", _watch_wood))
			var recipes := HBoxContainer.new()
			box.add_child(recipes)
			for info in [["鉄を精錬", "smelt"], ["簡易槍を作る", "simple_spear"]]:
				var recipe_button := UIKit.button(info[0], func(): game.craft_ui.open_entry(info[1]))
				recipe_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				recipes.add_child(recipe_button)
			if upgrade:
				var routes := HBoxContainer.new()
				box.add_child(routes)
				for choice in [["自作槍で護衛へ", enter_smith_guard], ["街へ戻る（A）", _depart_to_town]]:
					var route_button := UIKit.button(choice[0], choice[1])
					route_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
					routes.add_child(route_button)
				box.add_child(UIKit.button("設備強化・鉄工具", open_upgrade_panel))
				detail.text = "露岩で石、鉄鉱脈で鉱石、枯れ木で木材を集めます。街の市場・石材依頼でCrを得て、車内設備をそれぞれ強化できます。"
			else:
				box.add_child(UIKit.button("自作槍で護衛へ", enter_smith_guard))
				box.add_child(UIKit.button("街へ戻る（A）", _depart_to_town))
		elif game.quarry_town_loop != null:
			var required: int = TownDB.SUPPLY_OFFERS[GameData.Item.STONE].count
			detail.text += "\n石材依頼は%d個。採石量が少ない便は、予備装備用の取置とは別に%d個そろってから街へ。岩はゲーム内%d秒で1個回復します。" % [required, required, int(ResourceRegeneration.SECONDS_PER_UNIT)]
			box.add_child(UIKit.button("街へ戻る（A）", _depart_to_town))
		else:
			var combat := UIKit.button("帰還比較を開始" if game.get_meta("quarry_return_checkpoint", false) else "戦闘指示の試験へ", enter_command_trial)
			combat.name = "CommandTrialEntry"
			combat.visible = not guard_comparison
			box.add_child(combat)
		if game.get_meta("quarry_return_checkpoint", false):
			detail.text = "採掘直後から開始します。車載は石1個、岩の足元に石3個、全員手ぶら。敵のいない同じ採石路で帰り方を選べます。"
			craft.hide()
		if game.get_meta("quarry_injured_guard_start", false):
			detail.text = "初回の戦闘では、負傷したモモ（HP31.5 / 100）が同行します。仲間と対象を選んで指示してください。"
		if not winch:
			_trial_receipt = UIKit.lbl("開始時の倉庫：石0個・木材0個", 16, Color("ffdd9c"))
			_trial_receipt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			box.add_child(_trial_receipt)
		if game.get_meta("quarry_return_checkpoint", false):
			_trial_receipt.text = "開始時の倉庫：石0個"
		if guard_comparison:
			craft.hide()
			detail.text = "ネズ吉が石のピッケルで同じ露岩を採掘し、モモが護衛します。追跡サソリ1体。護衛に持たせる装備を選んでください。"
			_trial_receipt.text = "全員HP100。倉庫の簡易槍は、素手の条件では積んだままです。"
			for equipped in [false, true]:
				var choice := UIKit.button("簡易槍の護衛で入る" if equipped else "素手の護衛で入る", enter_guard_comparison.bind(equipped))
				box.add_child(choice)
				_guard_choices.append(choice)
			_guard_restart = UIKit.button("同じ初期状態で比較をやり直す", func(): get_tree().change_scene_to_file("res://scenes/quarry_guard_comparison.tscn"))
			box.add_child(_guard_restart)
			_guard_restart.hide()
	_enter_button = UIKit.button("採掘地に入る", enter_mine)
	if winch and craft != null:
		var rock := HBoxContainer.new()
		_old_quarry.add_child(rock)
		_enter_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_enter_button.tooltip_text = "下段の露岩で採石。運搬係が掘り出した石を回収します。"
		rock.add_child(_enter_button)
		rock.add_child(craft)
	else:
		box.add_child(_enter_button)
	if winch and smith and upgrade:
		var amount: int = game.quarry_spear_craft.MAX_WOOD
		var wood := UIKit.button("枯れ木の採取を任せる（%d個まで）" % amount, _watch_wood.bind(amount))
		wood.tooltip_text = "仲間が採取と入庫を繰り返します。途中で依頼を取り消せます。"
		_old_quarry.add_child(wood)
	if game.get_meta("quarry_return_checkpoint", false) or guard_comparison:
		_enter_button.hide()
	_boss_button = UIKit.button("採石場の主に挑む（地域目標）", enter_boss)
	_boss_button.tooltip_text = "独立したボス挑戦。既存の護衛が戦います。負傷時は撤退、戦闘不能時は手動救助。撃破後、全員と荷物を帰還して確定。HP72は暫定です。"
	box.add_child(_boss_button)
	_outpost_button = UIKit.button("危険な前哨地・戦闘検証に入る", request_outpost_entry)
	box.add_child(_outpost_button)
	_outpost_warning = UIKit.lbl("前哨地の専用検証：既存敵3体。負傷する前に撤退。", 13, Color("ffd38a"))
	_outpost_warning.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_outpost_warning.custom_minimum_size = Vector2(396, 0)
	box.add_child(_outpost_warning)
	var rescue_guidance := UIKit.lbl("救助は手動指定。残り時間内に担ぎ上げて入口へ搬送。\n経路・装備に制限あり。未救助者が残ると帰還確定できません。", 13, Color("ffd38a"))
	rescue_guidance.name = "RescueGuidance"
	rescue_guidance.mouse_filter = Control.MOUSE_FILTER_PASS
	rescue_guidance.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rescue_guidance.custom_minimum_size = Vector2(396, 0)
	rescue_guidance.tooltip_text = "期限切れ後は長期行動不能の後に自力回復・入口へ帰還する暫定仕様です。都市での復活仕様は未確定です。経路の状態や担ぎ手の装備によって指定できない場合があります。"
	box.add_child(rescue_guidance)
	_cancel_button = UIKit.button("入場待ちを取消", cancel_pending_entry)
	if _stop_footer != null: _stop_footer.add_child(_cancel_button)
	else: box.add_child(_cancel_button)
	_cancel_button.hide()
	var depart := UIKit.button("入らず出発（全体マップへ）", decline_entry)
	box.add_child(depart)
	if trial:
		for control in [_boss_button, _outpost_button, _outpost_warning, rescue_guidance, depart]:
			control.hide()
	if smith:
		_wood_watch = VBoxContainer.new()
		_wood_watch.position = Vector2(680, 180)
		_wood_progress = UIKit.lbl("", 18, Color("fff2b3"))
		_wood_watch.add_child(_wood_progress)
		_wood_watch.add_child(UIKit.button("採取の指示を取り消す", func(): game.quarry_spear_craft.cancel_wood()))
		add_child(_wood_watch)
		_wood_watch.hide()
	if upgrade:
		upgrade_panel = preload("res://ui/quarry_upgrade_panel.gd").new()
		upgrade_panel.game = game
		upgrade_panel.gate = self
		add_child(upgrade_panel)
		upgrade_panel.hide()
		handoff_watch = preload("res://ui/quarry_handoff_watch.gd").new()
		handoff_watch.game = game
		handoff_watch.gate = self
		add_child(handoff_watch)
		handoff_watch.hide()
	_notice = UIKit.lbl("", 15, Color("ffd38a"))
	_notice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_notice.position = Vector2(774, 392)
	_notice.size = Vector2(430, 90)
	add_child(_notice)
	_notice.hide()
	_overlay.hide()
	_panel.hide()
	if game.get_meta("quarry_winch_trial",false) and _warehouse_now!=null:
		atlas=preload("field_atlas.gd").new()
		add_child(atlas)
		atlas.build(self)
		atlas.hide()
		back_atlas=UIKit.button("‹　行き先へ戻る",_station_choice)
		back_atlas.position=Vector2(510,130)
		back_atlas.size=Vector2(228,48)
		add_child(back_atlas)
		back_atlas.hide()
		_panel.visibility_changed.connect(_station_choice)
	_field_failure_button = UIKit.button("戦闘不能・負傷：失敗として終了", func(): fail_field_to_menu("仲間が戦闘不能になり、現地検証に失敗しました。"))
	_field_failure_button.position = Vector2(960, 658)
	_field_failure_button.custom_minimum_size = Vector2(300, 42)
	_field_failure_button.z_index = 100
	_field_failure_button.tooltip_text = "未確定回収を搬入せず終了。既存保存からの再開またはニューゲームへ。"
	add_child(_field_failure_button)
	_field_failure_button.hide()
	_outpost_dialog = ConfirmationDialog.new()
	_outpost_dialog.title = "危険な前哨地への入場確認"
	_outpost_dialog.ok_button_text = "確認して前哨地に入る"
	_outpost_dialog.cancel_button_text = "取消（入場しない）"
	_outpost_dialog.dialog_autowrap = true
	_outpost_dialog.dialog_hide_on_ok = false
	_outpost_dialog.exclusive = true
	# Reserve width before autowrap computes its minimum height. Otherwise the
	# first layout can shrink to the buttons' width and push actions offscreen.
	_outpost_dialog.min_size = Vector2i(760, 360)
	_outpost_dialog.dialog_text = "通常採掘や地域目標のボスとは別の任意モードです。\n\n戦闘で仲間が負傷・戦闘不能になることがあります。救助は手動指定で、経路・装備に制限があります。全員と荷物の帰還準備が整うまで帰還確定できません。\n\nこのモードは途中保存に対応していません。終了後に現地の続きから再開することはできません。帰還確定後に手動保存してください。入場時の自動保存はありません。\n\n必要なら取消して、先に手動保存してください。"
	_outpost_dialog.get_label().add_theme_font_size_override("font_size", 18)
	_outpost_dialog.confirmed.connect(_confirm_outpost_entry)
	_outpost_dialog.canceled.connect(cancel_outpost_entry)
	_outpost_dialog.close_requested.connect(cancel_outpost_entry)
	add_child(_outpost_dialog)

func discard_field_for_load() -> void:
	cancel_outpost_entry()
	# A receipt belongs to the current visit only, even when loading at C.
	if _warehouse_now != null:
		_trial_receipt.text = ""
	if field == null: return
	var previous = field
	field = null
	previous.discard_for_load()
	remove_child(previous)
	previous.free()
	if _save_override_active: SaveGame.disabled = _save_was_disabled
	_save_override_active = false
	_entry_stance = ""
	_entry_options.clear()
	_state = "idle"
	game.visible = true
	game.process_mode = Node.PROCESS_MODE_INHERIT

## Only SaveGame's validated complete bundle reaches this publication step.
func install_saved_field(bundle: Dictionary) -> void:
	_save_was_disabled = SaveGame.disabled
	_session_serial = maxi(_session_serial, int(bundle.gate_serial))
	_entry_stance = bundle.entry_stance
	_save_override_active = true
	SaveGame.disabled = true
	_hide_choice()
	game.visible = false
	game.process_mode = Node.PROCESS_MODE_DISABLED
	var restored = bundle.session
	restored.life_clock_token = ""
	restored.quarry_mining_8dir_enabled = bool(game.get_meta("quarry_winch_trial", false)) and not restored.trial_rock_id.is_empty()
	field = FieldAdapter.new()
	field.configure(game, restored)
	add_child(field)
	show()
	for i in game.workers.size():
		var key: int = game.workers[i].get_instance_id()
		field.original_positions[key] = bundle.workers[i].position
		field.original_process_modes[key] = bundle.workers[i].mode
		field.original_visibilities[key] = bundle.workers[i].visible
	field.exit_to_horizontal.connect(_on_field_exit)
	field._owns_field_pause = true
	field.vehicle_pause_button.text = "再開"
	_state = "field"

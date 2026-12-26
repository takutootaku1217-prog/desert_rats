extends Node
## A fresh, in-memory C stop. Production, equipment, and return still belong to Main.
const MAIN := preload("res://scenes/main.tscn")
@export var start_with_injured_guard := false
@export var start_at_return_comparison := false
@export var start_at_guard_comparison := false
@export var start_town_economy := false
@export var start_spear_craft := false
@export var start_upgrade := false
@export var start_armor_goal := false
@export var start_winch := false
var _previous_save_setting := false

func _ready() -> void:
	var greet := not SaveUI.skip_start_once
	_previous_save_setting = SaveGame.disabled
	SaveGame.disabled = true
	var game = MAIN.instantiate()
	game.first_region_a_pilot = true
	game.set_meta("quarry_gather_trial", true)
	if start_winch:
		game.set_meta("quarry_winch_trial", true)
	game.set_meta("diagnostic_seed", 104729)
	game.set_meta("quarry_injured_guard_start", start_with_injured_guard)
	game.set_meta("quarry_return_checkpoint", start_at_return_comparison)
	game.set_meta("quarry_guard_comparison", start_at_guard_comparison)
	if start_armor_goal:
		game.set_meta("quarry_armor_trial", true)
		game.set_meta("quarry_armor_goal_active", false)
	if start_upgrade:
		game.set_meta("quarry_upgrade_trial", true)
		game.quarry_upgrades = preload("res://bridge/quarry_equipment_upgrades.gd").new(game)
		game.processing_handoff = preload("res://scripts/processing_handoff.gd").new()
	if start_spear_craft:
		game.set_meta("quarry_smith_trial", true)
		game.quarry_spear_craft = preload("res://bridge/quarry_spear_craft.gd").new(game)
	if start_town_economy:
		game.set_meta("quarry_town_economy_trial", true)
		game.quarry_town_loop = preload("res://bridge/quarry_town_loop.gd").new(game)
	add_child(game)
	# Only the starting crew. A loaded roster keeps its saved names and IDs.
	if start_winch and game.workers[1].char_name == "チュー太":
		game.workers[1].char_name = "ニコ"
	game.director.enabled = false
	game.tool_auto = false
	if start_winch:
		for it in game.refill_settings:
			game.refill_settings[it].target = game.storage.count_of(it)
	else: game.refill_settings.clear()
	game.base.add_facility("workbench", true)
	if start_winch and not game.has_facility("bed"):
		game.base.add_facility("bed", true)
	# Keep outside work at the trial rock. The normal crew still supplies the
	# workbench, processes the order, and carries the finished tool to storage.
	for worker in game.workers:
		for job in GameData.job_list():
			worker.set_priority(job, 0)
	game.workers[0].set_priority(GameData.Job.HAUL, 5)
	game.workers[1].set_priority(GameData.Job.PROCESS, 5)
	if start_winch:
		game.workers[0].set_priority(GameData.Job.PROCESS, 3)
		game.workers[1].set_priority(GameData.Job.HAUL, 3)
		game.workers[2].set_priority(GameData.Job.REPAIR, 4)
		game.workers[2].set_priority(GameData.Job.HAUL, 3)
		game.workers[2].set_priority(GameData.Job.GATHER, 2)
	if start_town_economy:
		game.quarry_town_loop.record("start")
	if start_upgrade:
		game.save_ui.path = preload("res://bridge/quarry_upgrade_save.gd").slot_for(game)
		game.save_ui.checkpoint_path = "user://quarry-upgrade-trial-retry.json"
		if start_winch:
			game.save_ui.checkpoint_path = "user://quarry-winch-retry.json"
			game.town_ui.open()
			if greet and game.town_ui.quay!=null:game.town_ui.quay.greet()
		else:
			game.mine_arrival_gate.open_upgrade_panel()
	elif start_spear_craft:
		game.craft_ui.open_entry("simple_spear")
	elif start_at_guard_comparison:
		# Both conditions own the same equipment and weight. In the bare run
		# the spear remains on the shelf. Reading the setup costs no game time.
		game.storage.add_item(GameData.Item.SIMPLE_SPEAR, 1, Inventory.SOURCE_TRANSFER)
		game.storage.add_item(GameData.Item.HAMMER, 1, Inventory.SOURCE_TRANSFER)
		game.equip_tool(game.workers[0], GameData.Item.HAMMER)
		game.process_mode = Node.PROCESS_MODE_DISABLED

func _exit_tree() -> void:
	SaveGame.disabled = _previous_save_setting

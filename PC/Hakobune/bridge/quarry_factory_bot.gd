extends RefCounted
## Bの任意の廃工場。修理も稼働切替も、仲間と採石場の在庫を増やさない。
const SITE := "b_forest"
const PART := GameData.Item.MACHINE_PARTS
const SAVE_KEY := "quarry_factory_bot"
const WORKING := "working"
const STANDBY := "standby"
const SPRITE := "res://assets/characters/carry_bot.png"

static func valid(state: Variant) -> bool:
	return state is String and state in [WORKING, STANDBY]

static func joined(game) -> bool:
	return valid(game.get_meta(SAVE_KEY, ""))

static func enabled(game) -> bool:
	return game.get_meta(SAVE_KEY, "") == WORKING

static func repair_reason(game) -> String:
	if not game.get_meta("quarry_winch_trial", false):
		return "採石場試遊版のB廃工場で修理できます。"
	if joined(game):
		return "修理済みです。キャリーボットはすでに仲間です。"
	var reason: String = game.world.land_operation_reason(SITE)
	if not reason.is_empty():
		return reason
	if not game.quarry_town_loop.destination.is_empty():
		return "経由中です。地図でB廃工場を目的地に選んで停車してください。"
	if game.warehouse_discard_available(PART) < 1:
		return "未予約の機械部品が1個必要です。A開始街の市場で購入できます。"
	return ""

static func repair(game) -> Dictionary:
	var reason := repair_reason(game)
	if not reason.is_empty():
		return {"ok":false, "reason":reason}
	# Inventory change listeners may run immediately. Close the one-off repair
	# before debiting its part so a repeated button press cannot pay twice.
	game.set_meta(SAVE_KEY, STANDBY)
	if not game.storage.take_item(PART):
		game.remove_meta(SAVE_KEY)
		return {"ok":false, "reason":"機械部品が不足しています。"}
	return {"ok":true, "reason":""}

static func set_enabled(game, active: bool) -> Dictionary:
	if not joined(game):
		return {"ok":false, "reason":"B廃工場でキャリーボットを修理してください。"}
	game.set_meta(SAVE_KEY, WORKING if active else STANDBY)
	return {"ok":true, "reason":""}

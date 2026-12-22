extends RefCounted
## Records the dedicated paired trial. All damage, movement, mining and cargo
## are resolved by the live session. Pausing the field adds no comparison time.
const MINER := "worker:0"
const GUARD := "worker:2"
const ENEMY := "quarry_stalker"
const KIND := "sand_stalker"

var started := false
var kill_time := -1.0
var contact_time := -1.0
var interruptions := 0
var losses := {}
var interruption_seconds := 0.0
var first_work_time := -1.0
var work_end_time := -1.0
var _held_for_combat := false
var _work_sample_time := 0.0

func setup(s) -> void:
	var position: Vector2 = s.RESOURCE + Vector2(-10, 88)
	var hp: float = EventDB.ENEMIES[KIND].hp
	s.outpost_enemies[ENEMY] = {
		"id": ENEMY, "kind": KIND, "lane": "quarry", "hostile": true,
		"home_x": position.x, "home_y": position.y, "x": position.x, "y": position.y,
		"hp": hp, "max_hp": hp, "attack_left": 1.0, "target": "", "engager": "", "dead": false,
	}

func start(s) -> Dictionary:
	if started or s.phase != "local" or s.elapsed > 0:
		return {"ok": false, "reason": "同じ開始地点でのみ指示できます"}
	if not s.trial_can_mine(MINER) or not s.actors.has(GUARD):
		return {"ok": false, "reason": "採掘者または護衛の準備ができていません"}
	var guarded: Dictionary = s.issue_field_order(GUARD, "guard", MINER)
	if not guarded.ok: return guarded
	var mining: Dictionary = s.request_trial_mine(MINER)
	if not mining.ok:
		s.field_orders._end_order(s, GUARD)
		return mining
	started = true
	print("GUARD_COMPARISON_START ", JSON.stringify(snapshot(s)))
	return {"ok": true, "reason": ""}

func record_hit(actor_id: String, amount: float) -> void:
	if started:
		losses[actor_id] = float(losses.get(actor_id, 0.0)) + amount

# Sample both edges so an order issued between ticks is timestamped at the
# actual input time. Only combat, individual retreat or rescue owns a lost
# interval. The initial approach, normal travel, job boundaries and group
# recall are outside it.
func observe_work(s) -> void:
	if not started or work_end_time >= 0.0: return
	var miner: Dictionary = s.actors[MINER]
	if first_work_time < 0.0:
		if miner.state != "harvesting": return
		first_work_time = s.elapsed
		_work_sample_time = s.elapsed
	if _held_for_combat:
		interruption_seconds += maxf(0.0, s.elapsed - _work_sample_time)
	_work_sample_time = s.elapsed
	if s.trial_jobs >= s.TRIAL_JOB_LIMIT or s.phase != "local":
		work_end_time = s.elapsed
		_held_for_combat = false
		return
	var order: String = s.field_orders.orders.get(MINER, {}).get("order", "none")
	var combat_owns_miner: bool = order in ["attack", "guard", "retreat"] or miner.down or s.rescue_approach.owns(MINER) or s.expired_recovery.owns(MINER) or miner.state == "combat"
	var blocked: bool = miner.state != "harvesting" and combat_owns_miner
	if blocked and not _held_for_combat: interruptions += 1
	_held_for_combat = blocked

func after_step(s) -> void:
	if not started: return
	var enemy: Dictionary = s.outpost_enemies[ENEMY]
	if contact_time < 0.0 and (enemy.hp < enemy.max_hp or not losses.is_empty()):
		contact_time = s.elapsed
	if enemy.dead and kill_time < 0.0:
		kill_time = s.elapsed
	observe_work(s)

func snapshot(s) -> Dictionary:
	var cargo: Dictionary = s.quarry_trial_snapshot()
	var retreats := []
	var crew_loss := 0.0
	for id in s.actors:
		crew_loss += float(losses.get(id, 0.0))
		if s.field_orders.latched(id): retreats.append(id)
	return {
		"started": started, "elapsed": s.elapsed, "weapon": s.actors[GUARD].weapon,
		"kill_time": kill_time, "contact_time": contact_time, "interruptions": interruptions,
		"interruption_seconds": interruption_seconds, "first_work_time": first_work_time, "work_end_time": work_end_time,
		"miner_hp_loss": float(losses.get(MINER, 0.0)), "guard_hp_loss": float(losses.get(GUARD, 0.0)),
		"crew_hp_loss": crew_loss, "hp_loss_by_actor": losses.duplicate(),
		"retreated": not retreats.is_empty(), "retreat_ids": retreats,
		"harvested": cargo.generated, "banked": cargo.banked, "committed": s.committed,
	}

func result_text(s) -> String:
	var d := snapshot(s)
	var weapon := "簡易槍" if d.weapon == GameData.Item.SIMPLE_SPEAR else "素手"
	var stopped := "%.2f秒" % d.kill_time if d.kill_time >= 0 else "未撃破"
	return "モモの護衛装備　%s　｜　撃破 %s\n採掘中断 %.2f秒（%d回）　個別撤退 %s\n被害HP　ネズ吉 %.1f／モモ %.1f／全員計 %.1f" % [
		weapon, stopped, d.interruption_seconds, d.interruptions, "あり" if d.retreated else "なし",
		d.miner_hp_loss, d.guard_hp_loss, d.crew_hp_loss,
	]

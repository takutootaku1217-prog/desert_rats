extends RefCounted
## 舟内の巡回当番。走行中の一時的な不調だけを扱う。
## 戦闘による損傷、修理板、修理予約、材料、乗員の通常の仕事は所有しない。
const Ledger = preload("res://scripts/voyage_watch/ledger.gd")
const Chimes = preload("res://scripts/voyage_watch/chimes.gd")
const PREVIEW := 3.0
const FALLBACK := 14.0
const WORK_SECONDS := 4.5
const FIRST := 7.0
const SECOND := 42.0
const INTERVAL := 78.0
const FIELDS := ["phase", "kind", "progress", "boosted", "worker_index", "arrival_left",
	"report", "_start", "_active", "_resumed", "_event", "_timer", "_until_next",
	"_travelled", "_serial", "_triggered"]

var game
var _chimes
var phase := ""   # warning → fault → clear → ""
var kind := ""    # engine / workshop
var progress := 0.0
var boosted := false
var worker_index := -1
var arrival_left := 0.0
var report := {}
var _start := {}
var _active := false
var _resumed := false
var _event := ""
var _timer := 0.0
var _until_next := FIRST
var _travelled := 0.0
var _serial := 0
var _triggered := false


func _init(owner) -> void:
	game = owner
	_chimes = Chimes.new(owner)


func depart(resumed := false) -> void:
	# 終着地までを一便とする。中継停車や折り返しで火種を引き直さない。
	_reset_issue()
	_start = {}
	_active = true
	_resumed = resumed
	_event = ""
	_travelled = 0.0
	_triggered = false
	arrival_left = 0.0


func arrive(turned := false) -> void:
	if not _active:
		return
	_active = false
	if phase in ["warning", "fault"]:
		_event = _place() + "　停車して安全を確認"
	_reset_issue()
	if not _start.is_empty() and _travelled > 0.0:
		report = Ledger.finish(game, _start, _event, turned, _resumed)
		arrival_left = 8.0
	_start = {}


## Main から既存の速度上限を適用する前に一度だけ呼ぶ。一時停止中は進まない。
func tick(delta: float, speed: float) -> float:
	arrival_left = maxf(0.0, arrival_left - delta)
	if not _active:
		return 1.0
	var moving: bool = game.world.phase == "travel" and game.quarry.state == "road" and speed > 0.0
	if moving:
		if _start.is_empty():
			_start = Ledger.snapshot(game)
			# Main が先に加算した走り始めの一フレームも数える。
			_start.clock = maxf(0.0, _start.clock - delta)
		_travelled += delta
		_until_next = maxf(0.0, _until_next - delta)
		if not _triggered and _until_next == 0.0 and _travelled >= 4.0 and _room_for_event(speed):
			_trigger()
	if phase == "":
		return 1.0
	_timer += delta
	if phase == "clear":
		if _timer >= 3.0:
			_reset_issue()
		return 1.0
	if phase == "warning" and _timer >= PREVIEW:
		phase = "fault"
		_timer = 0.0
	# 乗員救助、食事、退避などが入ったら、進み具合を保って別の人を探す。
	if worker_index >= 0 and not assign_reason(worker_index).is_empty():
		_release()
	if worker_index < 0 and (phase == "fault" or boosted):
		_choose()
	# 無人・全員多忙・経路変更の時もソフトロックしない。自動停止ではない。
	if phase == "fault" and _timer >= _safety_seconds():
		_finish(true)
	return 0.75 if kind == "engine" and phase == "fault" else 1.0


func _room_for_event(speed: float) -> bool:
	if game.journey.remaining.size() > 1:
		return true
	var left: float = game.world.road_length() - game.world.progress if game.world.direction == 1 else game.world.progress
	# 終着間際の通知を次の便へ送る。
	return left / speed >= 11.0


func _trigger() -> void:
	_triggered = true
	kind = "engine" if _serial % 2 == 0 else "workshop"
	_serial += 1
	_until_next = SECOND if _serial == 1 else INTERVAL
	_timer = 0.0
	phase = "warning"
	_chimes.play(kind)


func _safety_seconds() -> float:
	return 10.0 if boosted else FALLBACK


func process_mult(recipe: Dictionary = {}) -> float:
	# 厨房と加工室は同じ製作台帳を利用する。厨房の鍋に加工室の異常は伝わらない。
	if recipe.get("id", "") == "cook" and not game.base.room_slot("mess").is_empty():
		return 1.0
	return 0.60 if kind == "workshop" and phase == "fault" else 1.0


func room_slot() -> String:
	return game.base.room_slot(kind) if not kind.is_empty() else ""


func point() -> Vector2:
	# 移設後、機関室のなかった旧セーブでも整備口を既存位置に合わせる。
	var part := GameData.Part.MACHINE if kind == "workshop" else GameData.Part.DRIVE
	return game.base.part_point(part)


func _stand() -> Vector2:
	# 加工する人は機械中央、整備当番はその手前を横切って右側のボルトへ。
	return point() + Vector2(26.0 if kind == "workshop" or not room_slot().is_empty() else -26.0, 0.0)


func _place() -> String:
	if kind == "workshop":
		return "加工室"
	return "機関室" if not room_slot().is_empty() else "搬入口"


func headline() -> String:
	match phase:
		"warning":
			return _place() + ("　熱が上がっています" if kind == "engine" else "　ボルトが緩んでいます")
		"fault":
			return "過熱　走行速度 75%" if kind == "engine" else "ボルトの緩み　加工速度 60%"
		"clear":
			return _place() + "　正常に戻りました"
	return ""


func duty_text() -> String:
	if worker_index < 0:
		return ""
	if game.workers[worker_index].position.distance_to(_stand()) > 1.0:
		return _place() + "へ移動中"
	return "冷却バルブを回す" if kind == "engine" else "ボルトを締める"


func detail() -> String:
	if phase == "clear":
		return _event
	if worker_index >= 0:
		return "%s　%s" % [game.workers[worker_index].char_name, duty_text()]
	if phase == "warning":
		return "手が空いた仲間が対応します"
	if phase == "fault":
		var left := ceili(maxf(0.0, _safety_seconds() - _timer))
		return "仲間は手が離せません　%d秒で自動復帰" % left
	return ""


func can_boost() -> bool:
	return not boosted and phase in ["warning", "fault"]


func boost() -> bool:
	if not can_boost():
		return false
	boosted = true
	if worker_index < 0:
		_choose()
	return true


func assigned(worker) -> bool:
	return worker_index >= 0 and worker_index < game.workers.size() and game.workers[worker_index] == worker


func assign_reason(index: int) -> String:
	if phase not in ["warning", "fault"]:
		return "今は正常です"
	if index < 0 or index >= game.workers.size():
		return "仲間を選んでください"
	var w = game.workers[index]
	var ai = w.ai
	if w.down or w.away or w.floor_i == 0 or w.prototype_walk_target != null:
		return "今は舟で働けません"
	if game.world.phase != "travel" or game.operations.stance == "recall" or ai.retreating or ai.return_request or ai.danger_hold:
		return "安全を優先しています"
	if game.operations.rescue_carrier_phase(w) != "" or game.operations.rescue_phase_for(w) != "":
		return "救助を優先しています"
	if w.carrying >= 0 or not w.carry_bonus.is_empty() or game.town.recovery_worker == index:
		return "荷物を運んでいます"
	if ai.state not in [CharacterAI.State.IDLE, CharacterAI.State.SEARCH] or ai.manual_job >= 0 or ai.manual_attack:
		return "別の仕事をしています"
	if ai.life_request != "" or ai._urgent_life_need() or ai._wants_to_eat() or CrewStatus.can_rest(w):
		return "食事や休息を優先します"
	if w._climb_dest != null and index != worker_index:
		return "はしごを使っています"
	return ""


func _choose() -> void:
	var best := -1
	var score := -INF
	for i in game.workers.size():
		if not assign_reason(i).is_empty():
			continue
		var w = game.workers[i]
		# 整備希望 → ほかの仕事の少ない人 → 整備口に近い人。
		var value := 10.0 * int(w.priorities.get(GameData.Job.REPAIR, 0))
		value -= int(w.priorities.get(GameData.Job.HAUL, 0)) + int(w.priorities.get(GameData.Job.PROCESS, 0))
		value -= _stand().distance_to(w.position) / 500.0
		if value > score:
			best = i
			score = value
	if best >= 0:
		assign(best)


func assign(index: int) -> bool:
	if not assign_reason(index).is_empty():
		return false
	if index != worker_index:
		_release()
		worker_index = index
		# SEARCH は予約物なし。通常の活動時と同じ疲労を適用する。
		game.workers[index].ai._set_state(CharacterAI.State.SEARCH)
	return true


func _release() -> void:
	var old := worker_index
	worker_index = -1
	if old >= 0 and old < game.workers.size():
		game.workers[old].state_changed.emit()


## CharacterAI の救助・退避・生活割り込みの後、通常仕事選択の前だけで呼ぶ。
func duty_tick(ai, delta: float) -> bool:
	var w = ai.ch
	if not assigned(w):
		return false
	if not assign_reason(worker_index).is_empty():
		_release()
		return false
	w.target = _stand()
	if w.move_to_target(delta):
		w.facing = signf(point().x - w.position.x)
		w.pose = "work"
		progress = minf(1.0, progress + delta * (1.75 if boosted else 1.0) / WORK_SECONDS)
		if progress >= 1.0:
			_finish(false)
	return true


func _finish(safety: bool) -> void:
	if safety:
		_event = "安全装置で" + _place() + "が復帰"
	else:
		var actor: String = game.workers[worker_index].char_name
		_event = actor + ("が熱を逃がしました" if kind == "engine" else "がボルトを締めました")
	progress = 1.0
	phase = "clear"
	_chimes.play("clear")
	_timer = 0.0
	_release()


func _reset_issue() -> void:
	_chimes.stop()
	_release()
	phase = ""
	kind = ""
	progress = 0.0
	boosted = false
	_timer = 0.0


func save_data() -> Dictionary:
	var d := SaveGame.fields(self, FIELDS)
	d["version"] = 1
	return d


func valid_data(d) -> bool:
	if not d is Dictionary or d.get("version") != 1:
		return false
	var values: Dictionary = d.duplicate()
	values.erase("version")
	if not SaveGame.shape(values, self, FIELDS):
		return false
	if d.phase not in ["", "warning", "fault", "clear"] or d.kind not in ["", "engine", "workshop"]:
		return false
	if d.kind.is_empty() != d.phase.is_empty() or d._serial < 0:
		return false
	if d.worker_index < -1 or d.worker_index >= game.workers.size():
		return false
	if d.worker_index >= 0 and d.phase not in ["warning", "fault"]:
		return false
	if d.phase != "" and (not d._active or not d._triggered):
		return false
	for key in ["progress", "_timer", "_until_next", "_travelled", "arrival_left"]:
		if not is_finite(d[key]) or d[key] < 0.0:
			return false
	if d.progress > 1.0 or d._until_next > INTERVAL:
		return false
	if (d.phase == "clear") != (d.progress >= 1.0):
		return false
	return Ledger.valid_start(d._start, game.workers.size()) and Ledger.valid_report(d.report)


func restore_data(d: Dictionary) -> void:
	_chimes.stop()
	if not d.is_empty():
		SaveGame.put(self, d, FIELDS)
		return
	# 旧セーブの未記録分や読込前に画面に出ていた便を集計に混ぜない。
	worker_index = -1
	depart(true)
	_active = not game.quarry_town_loop.destination.is_empty()
	_serial = 0
	_until_next = FIRST
	report = {}

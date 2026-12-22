extends RefCounted
## 既存の休息行動に医務室の数だけ診察台を加える。通常の寝床は空けておき、医師・追加費用は不要。
## 予約は Worker 本人の保存対象 (REST_HERE + bed_index + target) だけを使う。
## -1 は寝床なし、0以上は寝室の寝床。診察台は寝室の配列を参照しない。
const COT := -2
const POS_X := 30.0
var game


func _init(owner) -> void:
	game = owner


func assigned(w) -> bool:
	return w != null and w.bed_index == COT and w.ai.state == CharacterAI.State.REST_HERE


## 予約した診察台はセーブ済みの目的地で区別する。後から別の医務室が
## 手前に増えても、はしごの途中や手当て中の仲間の場所は変えない。
func patient(slot: String = ""):
	if not slot.is_empty() and game.room_layout.get(slot,"") != "infirmary":
		return null
	for w in game.workers:
		if assigned(w) and (slot.is_empty() or w.target.is_equal_approx(_point(slot))):
			return w
	return null


func _claimed_slot(w) -> String:
	for slot in Rooms.SLOT_ORDER:
		if game.room_layout.get(slot,"") == "infirmary" and w.target.is_equal_approx(_point(slot)):
			return slot
	return ""


## 実際に通るはしごを使って、近い空き台から選ぶ。寝室の予約には触れない。
func _nearest_free(w) -> String:
	var best := ""
	var nearest := INF
	for slot in Rooms.SLOT_ORDER:
		if game.room_layout.get(slot,"") != "infirmary" or patient(slot) != null:
			continue
		var here: Vector2 = w.position
		var floor_i: int = w.floor_i
		var target_floor: int = Rooms.SLOTS[slot].floor
		var distance := 0.0
		for step in 2:
			if floor_i == target_floor:
				break
			var leg := GameData.route_leg(floor_i, target_floor)
			distance += here.distance_to(leg.approach) + leg.approach.distance_to(leg.dest) / 0.7
			here = leg.dest
			floor_i = leg.floor
		if floor_i != target_floor:
			continue
		distance += here.distance_to(_point(slot))
		if distance < nearest:
			nearest = distance
			best = slot
	return best


func _point(slot: String) -> Vector2:
	return Rooms.floor_pos(slot, POS_X)


func on_cot(w) -> bool:
	if not assigned(w) or w.down or w.away or w._climb_dest != null:
		return false
	return w.position.is_equal_approx(w.target) and not _claimed_slot(w).is_empty()


func status(w) -> String:
	if not assigned(w):
		return ""
	return "診察台で手当て中" if on_cot(w) else "医務室へ移動中"


func _free_to_rest(w) -> bool:
	if w.down or w.away or w.floor_i == 0 or w.ai.return_request or w.ai.retreating:
		return false
	if w.carrying >= 0 or not w.carry_bonus.is_empty() or game.town.recovery_worker == game.workers.find(w):
		return false
	if game.operations.rescue_carrier_phase(w) != "" or game.operations.rescue_phase_for(w) != "":
		return false
	return true


## _try_start_rest() が「休む必要あり」と判断した後だけ呼ぶ。満床時は元の寝室へ。
func claim(ai) -> bool:
	var w = ai.ch
	if w.hp >= CrewStatusDB.REST_END_HP or w.bed_index != -1 or not _free_to_rest(w):
		return false
	var slot := _nearest_free(w)
	if slot.is_empty():
		return false
	w.bed_index = COT
	w.target = _point(slot)
	w.resting = false
	ai.current_job = GameData.Job.REST
	if ai.life_request == "rest":
		ai.life_request = ""
	ai._set_state(CharacterAI.State.REST_HERE)
	# Already at the pillow (e.g. another visit after treatment). Do not
	# start the pose for one empty tick before the first real recovery.
	w.sleeping = on_cot(w)
	return true


## 救助、退避、運搬等は通常AIのまま優先する。移動中にHPが増えないよう、
## 診察台に実際に着いた時だけ通常寝台と同じ回復係数を CrewStatus へ渡す。
func tick(ai, delta: float) -> bool:
	var w = ai.ch
	if not assigned(w):
		return false
	var slot := _claimed_slot(w)
	if slot.is_empty() or patient(slot) != w or not _free_to_rest(w):
		# 途中で部屋を撤去しても、はしご上でその場休憩を始めない。
		if w._climb_dest != null:
			w.move_to_target(delta)
			return true
		w.bed_index = -1
		# 組み替え後の空き台に予約し直す。次の台に着くまで回復しない。
		if not ai._wants_to_eat() and claim(ai):
			return true
		return false
	if w._climb_dest == null and (w.hp >= CrewStatusDB.REST_END_HP or (CrewStatus.needs_to_eat_now(w) and ai._wants_to_eat())):
		# 治療が済んだら診察台は空ける。まだ疲れていれば寝室で休み続ける。
		ai._release_task()
		ai._set_state(CharacterAI.State.SEARCH)
		if w.hp >= CrewStatusDB.REST_END_HP and not CrewStatus.rest_done(w) and not ai._wants_to_eat():
			ai._start_rest(true)
		return true
	w.target = _point(slot)
	if w.move_to_target(delta):
		w.sleeping = true
	return true

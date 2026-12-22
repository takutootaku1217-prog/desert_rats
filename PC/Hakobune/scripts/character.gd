class_name Worker
extends Node2D
## 仲間。移動（階をまたぐ移動含む）・ドット絵の描画・疲労を持ち、判断は CharacterAI に任せる。

# 旧スクリプト用ポーズ番号。横姿の作画は CrewSide で統一。
const CrewSide = preload("res://scripts/crew_side.gd")
const F_IDLE0 := 0
const F_IDLE1 := 1
const F_WALK0 := 2       # 2..5
const F_PICK := 6
const F_WORK0 := 7       # 7..8
const F_CLIMB0 := 9      # 9..10
const F_SLEEP := 11
const F_CARRY := 12

var game
var char_name := "ネズミ"
var palette := "grey"
var priorities := {}          # Job -> 0..MAX_PRIORITY（0 = やらない）
var carrying := -1            # 持っている Item（-1 = なし）
var carcass_cargo := {}       # 回収時に積載できた獲物の素材。倉庫で二重生成しない。
var carrying_species := ""   # 獲物を運んでいるときの生物の種類
var carry_handoffs: Array = []  # Physical products in this load, one order ID per unit.
var carry_source := Inventory.SOURCE_ENVIRONMENT
var carry_n := 1              # 持っている個数（採取ポイントでは袋いっぱいまで。それ以外は1）
var carry_bonus := {}         # 採取の副産物 {Item: 個数}（倉庫に運ぶとき一緒に入れる）
var work_support := -1       # 武器・採取道具と独立した仕事補助1枠。
var weapon := -1             # 個人武器1枠。倉庫在庫とは別所有。戦闘不能でも保持。
var tools := {}               # 持っている採取の道具 {枠: Item}（data/gathering.gd。持たない枠は素手）
## Optional player-selected material preference.  -1 follows shared policy.
var gather_focus_item := -1
var speed := 120.0
var target := Vector2.ZERO
var slot_offset := Vector2.ZERO   # 作業場所で重ならないようにするずらし
var selected := false
# ---- ステータス（設定は data/crew_status.gd、計算は scripts/crew_status.gd。ここは仲間ごとのデータ。表示は読むだけ）----
var hp := CrewStatusDB.START_HP                 # HP（0で戦闘不能）
var hunger := CrewStatusDB.START_HUNGER         # 満腹度（100 = 満腹）
var fatigue := CrewStatusDB.START_FATIGUE       # 疲労度（高いほど悪い）
var stress := 0.0                               # 危険な出来事の一時的なストレス（時間で消える）
var calm := 0.0                                 # 落ち着いていた時間（精神状態「好調」の条件）
var mental: int = CrewStatusDB.Mental.NORMAL    # 精神状態（疲労度などから計算される。CrewStatus.mental_of）
var down := false                               # 戦闘不能（HP 0）。倒れている
var floor_i := 1                  # 今いる階（0=地面 1=下の階 2=上の階）
var facing := 1.0
var ai: CharacterAI
# 仲間のプロフィール
var level := 1
var gender := 0                   # GameData.GENDER_NAMES の番号
var ranks := {}                   # Field -> 0..7（0=E, 7=SSS）
var skills: Array = []
var dept := -1                    # 配属している部署（GameData.Field）
var away := false                 # 調査隊として拠点を離れている（scripts/expedition.gd）

# 毎フレーム ai が設定する描画用の状態
var moving := false
var pose := ""                # "pick" / "work" / ""
var attacking := false        # 戦闘用（work と同じ見た目）
var sleeping := false          # ベッドで眠っている
var resting := false           # ベッドがなく、その場で簡易休憩している（回復は遅い）
var bed_index := -1

var _climb_dest = null        # 階をまたぐ移動の途中（Vector2）
var _climb_floor := 1
var _climb_kind := ""
## Isolated visual-prototype route.  It temporarily takes precedence over AI
## only while the fortress walkthrough is running, then returns control intact.
var prototype_walk_target = null
var _t := 0.0
var _sheet: Texture2D
var _life = preload("res://scripts/crew_side/life.gd").new()

signal state_changed


func _init() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func setup(g, cname: String, pal: String, prios: Dictionary, slot: int, profile: Dictionary = {}) -> void:
	game = g
	char_name = cname
	palette = pal
	priorities = prios.duplicate()
	level = profile.get("level", 1)
	gender = profile.get("gender", 0)
	ranks = profile.get("ranks", {}).duplicate()
	skills = profile.get("skills", []).duplicate()
	dept = profile.get("dept", -1)
	if dept < 0:
		dept = best_fields()[0]   # 配属の指定がなければ、得意分野の部署に入る
	slot_offset = Vector2((slot - 1) * 36.0, 0)
	_sheet = CrewSide.portrait(self)
	ai = CharacterAI.new()
	ai.setup(self, g)


func set_priority(job: int, value: int) -> void:
	priorities[job] = clampi(value, 0, GameData.MAX_PRIORITY)
	ai.on_priority_changed()   # 優先度が変わったら仕事を選び直す


## 仕事を中断する（調査隊として出発するとき・倒れたとき）。運んでいた材料や持っていた物は倉庫へ戻し、予約を解放する。
func stop_work() -> void:
	var a := ai
	a.life_request = ""                              # 遠征・戦闘不能になったら、保留中の生活の促しは取り消す
	a.return_request = false                           # 遠征・戦闘不能へ移るとき、個人帰還の保留を残さない
	a.manual_job = -1                                  # A downed worker must not retain a repair assignment.
	match a.state:
		CharacterAI.State.HAUL_MOVE:              # 加工設備へ運んでいる材料は倉庫へ戻す
			if not a.haul_recipe.is_empty():
				game.processor.cancel_reservation(a.haul_recipe)
				for it in a.haul_recipe["in"]:
					if a.haul_recipe.get("handoff_workshop", false): game.processor.stock.add(it, a.haul_recipe["in"][it], Inventory.SOURCE_TRANSFER)
					else: game.storage.store_owned(it, a.haul_recipe["in"][it])
				a.haul_recipe = {}
				carrying = -1
		CharacterAI.State.REFUEL_MOVE, CharacterAI.State.REFUEL:
			game.base.refuel_reserved = false
		CharacterAI.State.REPAIR_MOVE, CharacterAI.State.REPAIR:
			game.base.repair_reserved.erase(a.repair_part)
			a.repair_part = -1
	unload_owned()
	a._release_task()


## 荷物は保有済み。外部取得の容量判定と混同しない。
func unload_owned() -> void:
	var source := carry_source
	var items := carry_bonus.duplicate()
	if carrying == GameData.Item.CARCASS:
		for it in carcass_cargo:
			items[it] = int(items.get(it, 0)) + int(carcass_cargo[it])
		game.storage.total_butchered += 1
	elif carrying >= 0:
		items[carrying] = int(items.get(carrying, 0)) + carry_n
	carrying = -1
	carrying_species = ""
	carcass_cargo.clear()
	carry_n = 1
	carry_bonus.clear()
	carry_source = Inventory.SOURCE_ENVIRONMENT
	for it in items: game.storage.store_owned(it, items[it], source)
	if not carry_handoffs.is_empty():
		game.processing_handoff.receipt(carry_handoffs)
		carry_handoffs = []


## 調査隊として出発する。仕事を中断して、持っていた物・予約を元に戻し、拠点から姿を消す。
func depart() -> void:
	var a := ai
	stop_work()
	a._set_state(CharacterAI.State.IDLE)
	a.timer = 9999.0
	away = true
	visible = false
	set_process(false)
	position = Vector2(-2000.0, GameData.LO_Y)     # 敵の攻撃やクリックの対象にならない場所


## 調査隊から戻る。斜路の下に現れ、疲労度を引き継ぐ。
func arrive(new_fatigue: float) -> void:
	away = false
	visible = true
	set_process(true)
	fatigue = clampf(new_fatigue, 0.0, CrewStatusDB.MAX_FATIGUE)
	CrewStatus._tick_mental(self, 0.0)
	floor_i = 0
	position = GameData.RAMP_FOOT + Vector2(randf_range(-30.0, 30.0), 0.0)
	target = position
	ai.timer = 0.0
	ai._set_state(CharacterAI.State.SEARCH)


## 便の開始時だけ参照。積込み済みの個数や採取予約を縮めない。
func carry_limit() -> int:
	return GameData.HANDCART_LIMIT if work_support == GameData.Item.HANDCART else (GameData.HAUL_FRAME_LIMIT if work_support == GameData.Item.HAUL_FRAME else GatherDB.CARRY_MAX)


## 迎撃時の本人の攻撃補正。採取と狩猟には適用しない。
func weapon_mult() -> float:
	if weapon == GameData.Item.SIMPLE_SPEAR:
		return GameData.SIMPLE_WEAPON_MULT
	if weapon == GameData.Item.RIFLE:
		return GameData.RIFLE_WEAPON_MULT
	return 1.0


func weapon_range() -> float:
	return GameData.RIFLE_ATTACK_RANGE if weapon == GameData.Item.RIFLE else GameData.MELEE_ATTACK_RANGE


func weapon_is_ranged() -> bool:
	return weapon == GameData.Item.RIFLE


## 採取ポイント kind に使う道具（-1 = 素手）。採掘・伐採の枠は武器と独立。
func tool_for(kind: String) -> int:
	return int(tools.get(GatherDB.slot_of_point(kind), -1))


## 採取ポイント kind を掘るときの結果（採取ポイント × 道具 × 自分の能力）。data/gathering.gd の evaluate() を使う。
func gather_eval(kind: String) -> Dictionary:
	return GatherDB.evaluate(kind, tool_for(kind), ranks.get(GameData.Field.GATHERER, 0), field_mult(GameData.Field.GATHERER))


## 仕事の速さの倍率。分野ランク・得意分野・レベル・拠点の分野レベルで決まる。
func skill_mult(job: int) -> float:
	var f: int = GameData.JOB_FIELD.get(job, -1)
	if f < 0:
		return 1.0
	return field_mult(f)


## 分野ごとの作業の速さ（加工ではレシピの分野を使う。調理なら料理人のランク）。
## ステータス（満腹度・疲労度・HP・精神状態）が悪いと遅くなる（CrewStatus.work_mult）。
func field_mult(f: int) -> float:
	var r: int = ranks.get(f, 0)
	var s: int = best_rank()
	var m := 0.75 + 0.1 * r + 0.02 * s + 0.02 * (level - 1)
	m *= 1.0 + 0.05 * (GameData.field_level(game.workers, f) - 1)
	return m * game.director.work_mult() * CrewStatus.work_mult(self)      # 襲撃で防備を固めているあいだは作業が遅くなる。ステータスが悪いときも


## 個体ランク = その個体が持つ分野ランクの最高値（別の能力値ではない）。
## 得意分野 = 最高ランクの分野すべて（同率なら複数）。
func best_rank() -> int:
	var m := 0
	for f in GameData.Field.values():
		m = maxi(m, ranks.get(f, 0))
	return m


func best_fields() -> Array:
	var r := best_rank()
	var l: Array = []
	for f in GameData.Field.values():
		if ranks.get(f, 0) == r:
			l.append(f)
	return l


func best_fields_text() -> String:
	var n: Array = []
	for f in best_fields():
		n.append(GameData.FIELD_NAMES[f])
	return "／".join(PackedStringArray(n))


func rank_letter() -> String:
	return GameData.RANKS[best_rank()]


func rank_text(field: int) -> String:
	return GameData.RANKS[ranks.get(field, 0)]


## ステータスが悪いと移動が遅くなる（満腹度・疲労度・HP のうち、いちばん悪いもの。CrewStatus.move_mult）。
func current_speed() -> float:
	return speed * CrewStatus.move_mult(self)


## target へ向かって1歩進む。到着したら true。
## 別の階に target がある場合は、斜路・ハシゴを経由して移動する。
func move_to_target(delta: float) -> bool:
	var step := current_speed() * delta
	# 階の移動中（斜路・ハシゴ）
	if _climb_dest != null:
		var d: Vector2 = _climb_dest - position
		var st := step * (0.7 if _climb_kind == "ladder" else 1.0)
		moving = true
		if d.length() <= maxf(3.0, st):
			position = _climb_dest
			floor_i = _climb_floor
			_climb_dest = null
		else:
			position += d.normalized() * st
			if absf(d.x) > 1.0:
				facing = signf(d.x)
		return false
	var tf := GameData.floor_of_y(target.y)
	if floor_i != tf:
		var leg := GameData.route_leg(floor_i, tf)
		if _step_toward(leg["approach"], step):
			_climb_dest = leg["dest"]
			_climb_floor = leg["floor"]
			_climb_kind = leg["kind"]
			if absf(_climb_dest.x - position.x) > 1.0:
				facing = signf(_climb_dest.x - position.x)
		return false
	return _step_toward(target, step)


func _step_toward(p: Vector2, step: float) -> bool:
	var d := p - position
	if d.length() <= maxf(4.0, step):
		position = p
		return true
	position += d.normalized() * step
	if floor_i != 0:
		position.y = GameData.deck_y(floor_i)   # 階の中では床の高さを保つ
	moving = true
	if absf(d.x) > 1.0:
		facing = signf(d.x)
	return false


func _process(delta: float) -> void:
	var before := position
	_t += delta
	moving = false
	attacking = false
	sleeping = false
	resting = false
	pose = ""
	if prototype_walk_target != null:
		target = prototype_walk_target
		if move_to_target(delta):
			prototype_walk_target = null
	else:
		ai.tick(delta)
	CrewStatus.tick(self, delta)                  # 満腹度・疲労度・HP・精神状態の増減（scripts/crew_status.gd）
	_life.tick(self, delta, before)
	queue_redraw()


func _frame() -> int:
	if sleeping or resting or down:          # 眠っている・その場で休んでいる・倒れている（戦闘不能）
		return F_SLEEP
	if _climb_dest != null and _climb_kind == "ladder":
		return F_CLIMB0 + (int(_t * 8.0) % 2)
	if pose == "pick":
		return F_PICK
	if pose == "work" or attacking:
		return F_WORK0 + (int(_t * 6.0) % 2)
	if moving:
		return F_WALK0 + (int(_t * 10.0) % 4)
	if carrying >= 0 or (game != null and game.town != null and game.town.recovery_carried_by(self)) or (game != null and game.operations != null and game.operations.rescue_carried_by(self)):
		return F_CARRY
	return F_IDLE0 + (int(_t * 1.6) % 2)


## Presentation-only activity marker. Every non-empty result is tied to an
## existing live AI state; it never turns a passive room into a fake activity.
func presentation_activity() -> String:
	if ai == null:
		return ""
	if ai.state == CharacterAI.State.EAT:
		return "eat"
	if ai.state != CharacterAI.State.PROCESS or pose != "work" or game == null or game.processor == null:
		return ""
	for processor_lane in game.processor.lanes():
		if processor_lane.worker == self and processor_lane.is_active_at("workbench"):
			return "workbench"
	return ""


var _bundle_style: StyleBoxFlat
func _haul_bundle() -> StyleBoxFlat:
	if _bundle_style == null:
		_bundle_style = StyleBoxFlat.new()
		_bundle_style.bg_color = Color("98754b")
		_bundle_style.border_color = Color("493b30")
		_bundle_style.set_border_width_all(2)
	return _bundle_style


# The world pick test chooses a single body when several share an aisle.
# Keep the old labels for outdoor workers and the optional large prototype.
func _show_caption(warn: Dictionary) -> bool:
	if game != null and floor_i > 0 and game.get_meta("cabin_focus", "") != "":
		return down or bool(warn.get("strong", false))
	if selected or down or bool(warn.get("strong", false)) or floor_i == 0 or game == null or game.base == null or not game.base.uses_voyage_art():
		return true
	if not is_inside_tree() or get_viewport().gui_get_hovered_control() != null:
		return false
	var cursor := get_global_mouse_position()
	if not Rect2(global_position + _life.offset() + Vector2(-32,-64), Vector2(64.01,70.01)).has_point(cursor):
		return false
	return game.has_method("_pick_worker_at") and game._pick_worker_at(cursor) == self


func _caption() -> String:
	var status: String = CrewSide.Freight.detail(self, ai.status_text())
	if status == CharacterAI.STATE_TEXT[CharacterAI.State.SEARCH]:
		return "手が空いている"
	return status


# Shipboard legends are rasterised in screen space, even while zooming.
# Keep their width in world coordinates for the neighbouring name layout.
func _caption_size(scale: float) -> int:
	return clampi(roundi(13.0 * scale),14,18)


func _caption_span(text: String, upper: bool, scale: float) -> float:
	var cap := (13 if upper else 8) * _caption_size(scale)
	var measured := GameData.font().get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,_caption_size(scale)).x
	return minf(ceilf(measured),cap) + 12.0


func _draw_caption(at: Vector2, label: String, upper: bool) -> void:
	if label.is_empty(): return
	var tone := Color("ffe49e") if upper else Color("fff5dd")
	if not CrewSide.Freight.aboard(self):
		GameData.draw_text(self,at,label,12,tone,150.0 if upper else 90.0)
		return
	var tf := get_global_transform_with_canvas()
	var frame := get_viewport_rect().size
	var scale := tf.get_scale()
	if scale.x < 0.01 or scale.y < 0.01: return
	var size := _caption_size(scale.x)
	var box := Vector2(_caption_span(label,upper,scale.x),size+7)
	var centre := tf * at
	var anchor: Vector2 = tf * _life.offset()
	if anchor.x < -12 or anchor.x > frame.x+12 or anchor.y < 0 or anchor.y > frame.y + 40.0 * scale.y: return
	var x := clampf(centre.x-box.x*0.5,5.0,frame.x-box.x-5.0)
	var y := centre.y - box.y if upper else anchor.y + maxf(8.0,scale.y*8.0)
	if y < 2.0 or y+box.y > frame.y - 2.0:return
	# Fit the complete label on a quiet strip when the hull crosses a lamp or a wheel.
	draw_set_transform((Vector2(x,y).round()-tf.origin)/scale,0.0,Vector2.ONE/scale)
	draw_rect(Rect2(0,1,box.x,box.y-2),Color("0b202af0"))
	draw_rect(Rect2(2,0,box.x-4,1),Color("0b202af0"))
	draw_rect(Rect2(2,box.y-1,box.x-4,1),Color("0b202af0"))
	var face:=GameData.font()
	var base_y:=roundf((box.y + face.get_ascent(size) - face.get_descent(size)) * 0.5)
	draw_string(face,Vector2(6,base_y),label,HORIZONTAL_ALIGNMENT_CENTER,box.x-12,size,tone)
	draw_set_transform(Vector2.ZERO)


# Pool only adjacent overlapping intervals, then constrain the whole run
# to the viewport. This avoids stacking two names against a single edge.
func _deck_offset(neighbours:Array, upper:bool) -> float:
	var blocks:Array[Dictionary]=[]
	var line:=0.0
	var my_edge:=0.0
	var mine:=-1
	var tf:=get_global_transform_with_canvas()
	var scale:=maxf(.01,tf.get_scale().x)
	var left_bound:=position.x+(5.0-tf.origin.x)/scale
	var right_bound:=position.x+(get_viewport_rect().size.x-5.0-tf.origin.x)/scale
	for worker in neighbours:
		var label:String=worker.char_name
		if upper:
			if worker.sleeping and not worker._life.on_cot(worker):continue
			label=worker._caption()
			if label.is_empty():continue
		var width:=(_caption_span(label,upper,scale)+4.0)/scale
		if worker==self:
			my_edge=line+width*0.5
			mine=blocks.size()
		var left:float=worker.position.round().x+worker._life.offset().x-width*0.5-line
		var count:=1
		while not blocks.is_empty() and blocks.back().x>left:
			var previous:Dictionary=blocks.pop_back()
			left=(left*count+previous.x*previous.n)/(count+previous.n)
			count+=previous.n
			if mine>=0:mine=mini(mine,blocks.size())
		blocks.append({"x":left,"n":count})
		line+=width
	if mine<0:return 0.0
	var offset:float=clampf(blocks[mine].x,left_bound,maxf(left_bound,right_bound-line))
	return roundf(offset+my_edge-position.round().x-_life.offset().x)


func cabin_badge(status:String) -> Dictionary:
	if game==null or not game.get_meta("quarry_winch_trial",false) or away or not CrewSide.Freight.aboard(self):
		return {}
	var neighbours:Array=[]
	for w in game.workers:
		if w.away or w.floor_i==0 or absf(w.position.y-position.y)>20.0:continue
		if not game.base.large_interior_worker_presentation_at(w.position).is_empty():continue
		if w != self:
			if not w._show_caption(CrewStatus.warning(w)):continue
			var anchor:Vector2=w.get_global_transform_with_canvas()*w._life.offset()
			if anchor.x < -12 or anchor.x > get_viewport_rect().size.x+12:continue
		neighbours.append(w)
	if neighbours.size()<=1 or not neighbours.has(self):return {}
	neighbours.sort_custom(func(a,b):
		return a.get_index()<b.get_index() if a.position.x==b.position.x else a.position.x<b.position.x)
	return {"under":_deck_offset(neighbours,false),"over":_deck_offset(neighbours,true),"status":status}

func _draw() -> void:
	# Keep the Worker node's logical position for AI, save, camera state, and
	# selection data.  Only its canvas drawing is projected into the approved
	# large cutaway bay when applicable.
	var presentation: Dictionary = {}
	if game != null and game.base != null:
		presentation = game.base.large_interior_worker_presentation_at(position)
	var presentation_offset := Vector2.ZERO
	var presentation_scale := 1.0
	if not presentation.is_empty():
		presentation_offset = presentation["position"] - position
		presentation_scale = float(presentation["scale"])
		draw_set_transform(presentation_offset, 0.0, Vector2.ONE * presentation_scale)
	# 現地・移動先・当たり判定は従来通り。床に足を揃えて描く。
	var snap: Vector2 = position.round() - position + _life.offset()
	if not sleeping:
		draw_rect(Rect2(snap + Vector2(-15, -2), Vector2(30, 4)), Color("19182755"))
		draw_rect(Rect2(snap + Vector2(-11, -1), Vector2(22, 2)), Color("120e1e66"))
	if selected:
		var c := Color("fff27a")
		draw_rect(Rect2(snap + Vector2(-28, 0), Vector2(56, 4)), c)
		draw_rect(Rect2(snap + Vector2(-20, 4), Vector2(40, 4)), c)
	draw_set_transform(presentation_offset + snap * presentation_scale, 0.0, Vector2(presentation_scale * facing, presentation_scale))
	if work_support == GameData.Item.HANDCART and not sleeping and not down:
		draw_texture_rect(GameData.item_tex(work_support), Rect2(12, -42, 48, 48), false)
	if work_support == GameData.Item.HAUL_FRAME and not sleeping and not down:
		draw_texture_rect(GameData.item_tex(work_support), Rect2(-30, -51, 20, 36), false)
		if carrying >= 0:
			# Visual bundles cap at 2, regardless of count. Remains below head height.
			for i in mini(2, ceili(float(carry_n)/3.0)):
				draw_style_box(_haul_bundle(), Rect2(-32, -32-i*14, 20, 12))
	draw_set_transform(presentation_offset, 0.0, Vector2.ONE * presentation_scale)
	var mission_load: bool = game != null and game.town != null and game.town.recovery_carried_by(self)
	var rescue_load: bool = game != null and game.operations != null and game.operations.rescue_carried_by(self)
	_life.draw(self, self, snap, carrying >= 0 or mission_load or rescue_load)
	# 採取ポイントを掘っているあいだは、手にした道具が見える
	if pose == "pick" and ai.res is GatherPoint and not sleeping:
		var tl: int = tool_for(ai.res.kind)
		if tl >= 0:
			GameData.draw_item(self, tl, snap + Vector2(facing * 26.0, -34.0), 0.75)
	var activity := presentation_activity()
	var top := -70.0
	if carrying == GameData.Item.CARCASS and carrying_species != "":
		GameData.draw_creature(self, carrying_species, 0, snap + Vector2(0, top + 6), facing, true, 0.6)
		top -= 34.0
	elif mission_load:
		# 依頼専用荷物。通常素材・生物の予兆ではなく、回収役の手荷物としてだけ描く。
		draw_rect(Rect2(snap + Vector2(-11, top - 23), Vector2(22, 16)), Color("9f7148"))
		draw_rect(Rect2(snap + Vector2(-11, top - 23), Vector2(22, 16)), Color("f4d49c"), false, 2.0)
		draw_line(snap + Vector2(-11, top - 15), snap + Vector2(11, top - 15), Color("f4d49c"), 2.0)
		top -= 28.0
	elif carrying >= 0 and activity != "eat" and not CrewSide.Freight.aboard(self) and not (carrying == GameData.Item.FOOD and carry_source == Inventory.SOURCE_PROCESSING):
		GameData.draw_item(self, carrying, snap + Vector2(0, top - 8), 0.5)
		top -= 30.0
	var in_bed: bool = sleeping and not _life.on_cot(self)
	var warn := {} if sleeping or resting else CrewStatus.warning(self)
	var caption := _show_caption(warn)
	var status:String="" if in_bed or not caption else _caption()
	var place:=cabin_badge(status) if caption and presentation.is_empty() else {}
	var over:float=place.get("over",0.0)
	var under:float=place.get("under",0.0)
	if absf(under)>=18.0:
		draw_line(snap+Vector2(0,2),snap+Vector2(under,9),Color("e4d4b99f"),1.5)
	if in_bed and CrewSide.Freight.aboard(self):
		_life.draw_breath(self,self,snap)
	elif in_bed:
		var z := "Zzz" if int(_t * 1.5) % 2 == 0 else "Zz"
		GameData.draw_text(self, snap + Vector2(16, -60), z, 14, Color("cfe6ff"), 60.0)
	elif caption:
		_draw_caption(snap + Vector2(over, top - 4), status, true)
	if caption:
		_draw_caption(snap + Vector2(under, 22), char_name, false)
	# 頭上の警告: 危険なステータスのうち、いちばん危険なものを1つだけ（CrewStatus.warning）。休んでいる間は出さない
	if not warn.is_empty():
		var clearance := 28.0 if caption else 9.0
		if caption and CrewSide.Freight.aboard(self):
			var zoom := maxf(.1,get_global_transform_with_canvas().get_scale().x)
			clearance = 4.0 + (_caption_size(zoom) + 11.0)/zoom
		_draw_warning(snap + Vector2(0, top - clearance), warn)
	if not presentation.is_empty():
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## 頭上の警告の吹き出し。at = 吹き出しの下端の中心。中にそのステータスのアイコン（警告色）。危険（strong）なら点滅する。
## 絵は assets/ui のアイコンと同じもの（表示の大きさは基準の大きさ×UNIT_PX）。見た目は差し替えられる。
func _draw_warning(at: Vector2, warn: Dictionary) -> void:
	var strong: bool = warn["strong"]
	var col: Color = CrewStatusDB.COLOR_DANGER if strong else CrewStatusDB.COLOR_WARN
	var a := 1.0
	if strong:
		a = 0.55 + 0.45 * (0.5 + 0.5 * sin(_t * 8.0))
	var icon := ArtSpec.px_size(Vector2i(8, 8))
	var pad := 4.0
	var box := Rect2(at + Vector2(-icon.x / 2.0 - pad, -icon.y - pad * 2.0), icon + Vector2(pad * 2.0, pad * 2.0))
	draw_rect(box, Color(0.08, 0.09, 0.11, 0.9 * a))
	draw_rect(box, Color(col.r, col.g, col.b, a), false, 2.0)
	var mid := box.position.x + box.size.x / 2.0
	draw_colored_polygon(PackedVector2Array([Vector2(mid - 5.0, box.end.y), Vector2(mid + 5.0, box.end.y), Vector2(mid, box.end.y + 7.0)]), Color(col.r, col.g, col.b, a))
	var r := Rect2(box.position + Vector2(pad, pad), icon)
	var stat := String(warn["stat"])
	if stat == "mental":
		draw_texture_rect(GameData.tex("res://assets/ui/mental_limit.png"), r, false, Color(col.r, col.g, col.b, a))
	else:
		var file := String(CrewStatusDB.ICON_FILES[stat])
		draw_texture_rect(GameData.tex("res://assets/ui/%s_mask.png" % file), r, false, Color(col.r, col.g, col.b, a))   # 中身を警告色で塗る
		draw_texture_rect(GameData.tex("res://assets/ui/%s.png" % file), r, false, Color(1, 1, 1, a))

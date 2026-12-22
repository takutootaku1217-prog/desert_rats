class_name BaseUI
extends CanvasLayer
## 部屋そのものを変える画面。設備の追加は建設画面に任せる。
## 左の断面とボタンは同じ区画。右の候補は下の確定ボタンまで試し見。

const B = preload("res://ui/voyage/brass.gd")
const Diagram = preload("res://ui/voyage/compartments.gd")
const Detail = preload("res://ui/voyage/rooms.gd")
const INFO := {
	"bedroom":"仲間が眠る場所です。ベッドは設備の画面で増やせます。",
	"workshop":"木材や鉄を加工します。作業台も一緒に移ります。",
	"mess":"料理と食事ができます。仲間が疲れにくくなります。",
	"storage":"材料や完成品をしまいます。中身も一緒に移ります。",
	"engine":"給油と整備の場所です。ないときは搬入口でできます。",
	"infirmary":"休んだときに体力と疲れが早く回復します。",
	"training":"訓練に使う部屋です。今はまだ使えません。",
	"empty":"あとで好きな部屋を建てられます。前の材料は戻りません。",
}

var game
var _slot := "u1"
var _kind := ""
var _overlay: Control
var _map: Diagram
var _sample: Diagram
var _spaces: Label
var _place: Label
var _inside: Label
var _tip: Label
var _plan: Label
var _info: Label
var _stock: Array[Label] = []
var _effects: Array[Label] = []
var _message: Label
var _action: Button
var _slot_buttons: Array[Button] = []
var _types := {}
var _timer := 0.0
var _receipt := ""


func _ready() -> void:
	layer = 24
	_overlay = Control.new()
	_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay.hide()
	add_child(_overlay)
	var shade := ColorRect.new()
	shade.color = Color("09131bba")
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.gui_input.connect(func(ev):
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			shade.accept_event()
			close())
	_overlay.add_child(shade)
	var page := B.board(_overlay, Rect2(28, 20, 1224, 680))
	page.mouse_filter = Control.MOUSE_FILTER_STOP
	B.put(page, B.text("舟の部屋を変える", 27, B.IVORY), Rect2(26, 12, 268, 48))
	B.put(page, B.text("下のボタンで決めるまで、材料は使いません", 18, B.MUTED), Rect2(295, 15, 462, 44))
	B.put(page, B.button("設備を建てる (B)", "fix", _to_build), Rect2(790, 14, 216, 46))
	B.put(page, B.button("戻る (Esc)", "back", close, "plain"), Rect2(1018, 14, 186, 46))
	_left(B.board(page, Rect2(18,76,584,584), Color("507578"), Color("142d37")))
	_right(B.board(page, Rect2(620,76,586,584), Color("507578"), Color("142d37")))


func _left(p: Panel) -> void:
	B.put(p, B.text("1　場所を選ぶ", 22, B.GOLD), Rect2(20, 10, 250, 36))
	_spaces = B.put(p, B.text("", 18, B.MUTED), Rect2(277, 12, 286, 32))
	_spaces.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var scene := B.board(p, Rect2(16,56,552,231), Color("375964"), Color("0e2029"))
	_map = Diagram.new()
	B.put(scene, _map, Rect2(4,7,544,217))
	_map.picked.connect(select_slot)
	for i in 2:
		B.put(p, B.text(["2階","1階"][i], 17, B.MUTED), Rect2(18,300+i*58,43,48))
	for i in 6:
		var button := B.button("", "", _pick.bind(i))
		_slot_buttons.append(button)
		B.put(p, button, Rect2(64+(i%3)*170,300+floori(i/3.0)*58,162,48))
	_place = B.put(p, B.text("", 21, B.IVORY), Rect2(20,418,544,34))
	_inside = _paragraph(p, Rect2(20,455,544,54), 17)
	_tip = _paragraph(p, Rect2(20,513,544,58), 17)


func _right(p: Panel) -> void:
	B.put(p, B.text("2　新しい部屋を選ぶ", 22, B.GOLD), Rect2(20,10,500,36))
	var order := ["bedroom","mess","infirmary","training","engine","storage","workshop","empty"]
	for i in order.size():
		var k: String = order[i]
		var button := B.button(Detail.NAMES[k], "", _choose.bind(k))
		_types[k] = button
		B.put(p, button, Rect2(17+(i%4)*140,53+floori(i/4.0)*55,132,46))
	var frame := B.board(p, Rect2(17,171,264,120), B.EDGE, B.DARK)
	_sample = Diagram.new()
	B.put(frame, _sample, Rect2(4,4,256,112))
	_plan = B.put(p, B.text("", 20, B.IVORY), Rect2(298,165,274,35))
	_info = _paragraph(p, Rect2(298,199,270,94), 17)
	var card := B.board(p, Rect2(17,304,552,80), Color("375964"), Color("0e2029"))
	for i in 2:
		var row := B.text("", 18, Color.WHITE)
		B.put(card, row, Rect2(14,6+34*i,525,33))
		_stock.append(row)
	for i in 2:
		var label := B.text("", 17, Color.WHITE)
		B.put(p, label, Rect2(18+277*i,391,275,32))
		_effects.append(label)
	_message = _paragraph(p, Rect2(20,430,546,70), 18)
	_message.add_theme_color_override("font_color", Color.WHITE)
	_action = B.button("", "check", _apply, "gold", 20)
	B.put(p, _action, Rect2(17,511,552,54))


func _paragraph(p: Panel, r: Rect2, px: int) -> Label:
	var label := B.text("", px, B.MUTED)
	label.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	B.put(p, label, r)
	return label


func toggle() -> void:
	if _overlay.visible:
		close()
	else:
		open()


func open() -> void:
	game.close_other_panels(self)
	_overlay.show()
	select_slot(_slot)


func close() -> void:
	_overlay.hide()


func is_open() -> bool:
	return _overlay.visible


func _to_build() -> void:
	close()
	game.build_ui.open()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_R:
			toggle()
		elif event.keycode == KEY_ESCAPE and is_open():
			close()
		else:
			return
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if not is_open():
		return
	_timer -= delta
	if _timer <= 0.0:
		_timer = 0.35
		# 取り置きが変わっても、選択中のボタンを作り直さない。
		_refresh()


func _pick(i: int) -> void:
	select_slot(_map.order()[i])


func select_slot(s: String) -> void:
	if s not in Rooms.SLOTS:
		return
	_slot = s
	_choose(game.room_layout.get(s,"empty"))


func _choose(k: String) -> void:
	_kind = k
	_receipt = ""
	_refresh()


func _where(slot: String) -> String:
	var index := _map.order().find(slot)
	return ("2階" if index < 3 else "1階") + "・" + ["後ろ","中央","前"][index%3]


func _apply() -> void:
	var old: String = game.room_layout.get(_slot, "empty")
	# 最後にゲーム本体がもう一度、今使える量を確かめて支払う。
	if game.build_room(_slot, _kind):
		_receipt = "%s　%s → %s に変わりました" % [_where(_slot), Detail.NAMES[old], Detail.NAMES[_kind]]
	_refresh()


func _refresh() -> void:
	var cur: String = game.room_layout.get(_slot, "empty")
	var same := cur == _kind
	_map.show_layout(game, _slot)
	_sample.show_candidate(game, _slot, _kind)
	_spaces.text = "空き %d室  ／  全6室" % Rooms.count(game.room_layout,"empty")
	var order := _map.order()
	for i in order.size():
		var slot: String = order[i]
		var kind: String = game.room_layout.get(slot, "empty")
		var b: Button = _slot_buttons[i]
		b.text = Detail.NAMES[kind]
		B.dress(b, Detail.SLOT_ICONS.get(kind,""), "gold" if slot == _slot else "sea")
	for k in _types:
		B.dress(_types[k], "check" if k == _kind else "", "on" if k == _kind else "plain", 16 if k == "mess" else 18)
	_place.text = "%s　いまは %s" % [_where(_slot), Detail.NAMES[cur]]
	_inside.text = _contents(cur)
	_tip.text = "動かせない場所　操縦室と搬入口" + ("、3階" if game.base.is_large_three_deck() else "") + "\n寝室・加工室・倉庫は、必ず1つずつ残します。"
	_plan.text = "いまの部屋" if same else "%s → %s" % [Detail.NAMES[cur],Detail.NAMES[_kind]]
	_info.text = INFO[_kind]
	var why: String = game.room_block_reason(_slot, _kind)
	var moving := Rooms.is_relocation(game.room_layout,_slot,_kind)
	var next: Dictionary = game.room_layout if why != "" else Rooms.with_room(game.room_layout,_slot,_kind)
	if why == "" or same:
		if _kind == "mess" and Rooms.slot_of(next,_kind) != _slot:
			_info.text = "食事の席です。料理は%sの厨房で作ります。" % _where(Rooms.slot_of(next,_kind))
		elif _kind == "infirmary" and Rooms.slot_of(next,_kind) != _slot:
			_info.text = "回復を助けます。診察は%sの医務室で行います。" % _where(Rooms.slot_of(next,_kind))
	_compare(0, "rest_rate", "回復の速さ", next)
	_compare(1, "drain_cut", "疲れにくさ", next)
	var missing := _cost(Rooms.TYPES[_kind].cost, same)
	_action.disabled = same or not game.can_build_room(_slot, _kind)
	var remove := _kind == "empty"
	B.dress(_action, "minus" if remove and not same else "check", "danger" if remove else "gold",20)
	_action.text = "いまの部屋です" if same else ("この部屋を空ける" if remove else "%sを%s" % [Detail.NAMES[_kind], "ここへ移す" if moving else "ここに建てる"])
	_message.modulate = B.MUTED
	if same:
		_message.text = _receipt if _receipt != "" else "上の候補を押すと、使う材料と効果を見られます。"
		if _receipt != "":
			_message.modulate = B.MINT
	elif why != "":
		_message.text = "1階だけに置けます。左で1階の場所を選んでください。" if not Rooms.can_place(_kind,_slot) else why
		if _kind == "training":
			_message.text = "訓練室はまだ建てられません。"
		elif Rooms.TYPES[cur].required and Rooms.can_place(_kind,_slot):
			_message.text = "%sは残します。別の場所を選び、そちらへ移せます。" % Detail.NAMES[cur]
		_message.modulate = B.ALERT
	else:
		var note := ""
		if moving:
			var origin := _where(Rooms.slot_of(game.room_layout, _kind))
			note = ("今の%sはなくなり、" % Detail.NAMES[cur] if cur != "empty" else "") + "%sは空き部屋になります。" % origin
		elif remove:
			note = "いまの%sを取りこわします。" % Detail.NAMES[cur]
		elif cur != "empty":
			note = "いまの%sはなくなり、材料は戻りません。" % Detail.NAMES[cur]
		if missing != "":
			_message.text = missing + "が足りません。" + ("\n" + note if note else "")
			_message.modulate = B.ALERT
		else:
			_message.text = note if note != "" else "決めると、倉庫から材料を使います。"


func _contents(kind: String) -> String:
	match kind:
		"mess":
			var diner = Detail.Galley.diner_at(game, _slot)
			var cook: String = _where(game.base.room_slot("mess"))
			var seat := "空いています" if diner == null else str(diner.char_name) + "が使用中"
			return "食事の席　%s　／　料理は%sの厨房" % [seat, cook]
		"infirmary":
			var slot: String = _slot
			var person = game.get_meta("sickbay").patient(slot) if game.has_meta("sickbay") else null
			var state := "空いています" if person == null else str(person.char_name) + "が使用中"
			return "診察台　%s　／　%sの医務室" % [state, _where(slot)]
		"engine":
			return "燃料　%d ／ %d　　ここで補給と整備ができます。" % [floori(game.base.fuel), GameData.FUEL_CAP]
	var items: Array[String] = []
	for id in FacilityDB.ids():
		var count: int = game.base.facility_count(id)
		if count > 0 and FacilityDB.room_of(id) == kind:
			items.append("%s×%d" % [FacilityDB.name_of(id),count])
	if items.is_empty():
		return INFO[kind]
	return "置いてある設備　" + "、".join(items)


func _compare(index: int, key: String, title: String, layout: Dictionary) -> void:
	var before := roundi(game.room_effect(key) * 100.0)
	var value: float = Rooms.total(layout,key) + game.facility_effect(key)
	if key == "drain_cut":
		value = minf(value, Rooms.CAP_DRAIN_CUT)
	var after := roundi(value * 100.0)
	var text := "%s　+%d%%" % [title, before]
	if before != after:
		text += " → +%d%% %s" % [after, "↑" if after > before else "↓"]
	_effects[index].text = text
	_effects[index].modulate = B.MUTED if before == after else (B.MINT if after > before else B.ALERT)


## 別の仲間の食事や運搬用に確保した物は、倉庫に残っていても使えない。
func _cost(cost: Dictionary, same: bool) -> String:
	for line in _stock:
		line.text = ""
		line.modulate = B.MUTED
	if same or cost.is_empty():
		if same:
			_stock[0].text = "舟にある%s　%d室" % [Detail.NAMES[_kind],Rooms.count(game.room_layout,_kind)]
			if _kind == "empty":
				_stock[1].text = "空いた場所に、新しく部屋を建てられます。"
			elif Rooms.TYPES[_kind].unique:
				_stock[1].text = "舟に1室だけ。別の場所へ移せます。"
			else:
				_stock[1].text = "別の場所にも、同じ部屋を建てられます。"
		else:
			_stock[0].text = "使う材料　なし"
			_stock[1].text = "部屋を空けても材料は戻りません。"
		return ""
	var missing: Array[String] = []
	var i := 0
	for item in cost:
		var have: int = game.warehouse_discard_available(item)
		var held: int = game.storage.count_of(item) - have
		var need: int = cost[item]
		var name_: String = GameData.ITEM_NAMES[item]
		var line := "%s　使える %d ／ 必要 %d" % [name_, have, need]
		if held > 0:
			line += "　取り置き %d" % held
		if have < need:
			missing.append("%s あと%d" % [name_, need-have])
			line += "　不足"
		_stock[i].text = line
		_stock[i].modulate = B.ALERT if have < need else B.MINT
		i += 1
	return "、".join(missing)

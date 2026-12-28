extends "relay_hud.gd"
## A stopped-time view of the two field packs. Browsing never selects a worker.
const Pack := preload("field_pack.gd")
const BAG_CHIPS := [Rect2(492,611,168,34), Rect2(668,611,168,34)]
const BAG_TABS := [Rect2(280,179,174,44), Rect2(464,179,174,44)]
const BAG_CLOSE := Rect2(886,125,114,40)
const BAG_EXPAND := Rect2(806,392,174,50)
const BAG_SEND := Rect2(786,538,214,48)
const BAG_MUTED := Color("abc2ba")
var _bag_owner := -1
var _bag_upgrade_after := 0


func bag_open() -> bool:
	return _bag_owner >= 0


func _bag_at(pos: Vector2) -> int:
	if not game.returning:
		for i in BAG_CHIPS.size():
			if BAG_CHIPS[i].has_point(pos): return i
	return -1


func _open_bag(i: int) -> void:
	if game.returning or game.encounter.menu: return
	choosing_site = false
	_bag_owner = i
	game.pack_feedback = ""
	queue_redraw()


func toggle_bag() -> void:
	if bag_open(): close_bag()
	else: _open_bag(1 if game.controlled == game.worker else 0)


func close_bag() -> void:
	_bag_owner = -1
	queue_redraw()


func bag_press(pos: Vector2) -> void:
	if not bag_open(): return
	if BAG_CLOSE.has_point(pos):
		close_bag()
		return
	for i in BAG_TABS.size():
		if BAG_TABS[i].has_point(pos):
			_open_bag(i)
			return
	if BAG_EXPAND.has_point(pos) and not game.packs[_bag_owner].cost().is_empty():
		# Do not buy both levels with a single double click.
		if Time.get_ticks_msec() >= _bag_upgrade_after and game.upgrade_pack(_bag_owner):
			_bag_upgrade_after = Time.get_ticks_msec() + 400
	elif BAG_SEND.has_point(pos) and game.send_pack(_bag_owner):
		close_bag()
	queue_redraw()


# Tiny pixel satchel shared by the field controls and the heading.
func _satchel(p: Vector2, unit: int) -> void:
	draw_set_transform(p,0,Vector2.ONE*unit)
	draw_rect(Rect2(3,0,5,3),Color("995b3d"))
	draw_rect(Rect2(4,1,3,1),INK)
	draw_rect(Rect2(0,4,11,7),Color("a1633f"))
	draw_rect(Rect2(1,2,9,10),Color("7d4a32"))
	draw_rect(Rect2(2,6,7,5),Color("ce8446"))
	draw_rect(Rect2(1,2,9,3),Color("eba857"))
	draw_rect(Rect2(2,2,7,1),GOLD)
	draw_rect(Rect2(4,5,3,3),Color("87472b"))
	draw_rect(Rect2(5,5,1,2),CREAM)
	draw_set_transform(Vector2.ZERO)


func _bag_chip(i: int) -> void:
	var r: Rect2 = BAG_CHIPS[i]
	var p := r.position
	var bag = game.packs[i]
	var slots: Array = bag.slots()
	var focused: bool = i == (1 if game.controlled==game.worker else 0)
	var hot := r.has_point(get_global_mouse_position())
	_panel(r,Color("275350") if hot else INK,CREAM if hot else EDGE)
	_satchel(p+Vector2(9,6),2)
	_text(p+Vector2(39,24),"%d/%d" % [slots.size(),bag.capacity()],16,GOLD if bag.full() else CREAM)
	if slots.is_empty():
		_text(p+Vector2(80,23),"バッグ",14,BAG_MUTED)
	elif bag.full():
		_text(p+Vector2(84,23),"満杯",15,GOLD)
	elif slots.size()==bag.capacity():
		_text(p+Vector2(73,23),"同種のみ",14,MINT)
	else:
		draw_texture_rect(ItemDB.tex(slots[0][0]),Rect2(p+Vector2(70,6),Vector2(24,24)),false)
		_text(p+Vector2(95,23),str(bag.count(slots[0][0]))+("+" if bag.total()>bag.count(slots[0][0]) else ""),14,MINT)
	if focused:
		draw_rect(Rect2(p+Vector2(136,7),Vector2(23,22)),GOLD)
		_text(p+Vector2(142,24),"B",15,INK)
	else:
		draw_polyline([p+Vector2(144,14),p+Vector2(149,19),p+Vector2(144,24)],MINT,2,true)


func _bag_slot(r: Rect2, stack: Array, locked: bool) -> void:
	var p := r.position
	if locked:
		_panel(r,Color("112729"),Color("344f4b"))
		draw_rect(Rect2(p+Vector2(35,25),Vector2(13,16)),EDGE,false,3)
		draw_rect(Rect2(p+Vector2(30,34),Vector2(23,17)),EDGE)
		draw_rect(Rect2(p+Vector2(40,39),Vector2(3,7)),INK)
		return
	if stack.is_empty():
		_panel(r,Color("1a3837"),EDGE)
		draw_rect(Rect2(p+Vector2(34,45),Vector2(15,2)),EDGE)
		return
	_panel(r,Color("285049"),MINT)
	draw_texture_rect(ItemDB.tex(stack[0]),Rect2(p+Vector2(11,3),Vector2(56,56)),false)
	draw_rect(Rect2(p+Vector2(45,39),Vector2(33,23)),INK)
	_text(p+Vector2(50,56),"×%d" % stack[1],16,GOLD)
	draw_string(FONT,p+Vector2(2,82),ItemDB.name_of(stack[0]),HORIZONTAL_ALIGNMENT_CENTER,79,15,CREAM)


func _bag_expansion(bag) -> void:
	_panel(Rect2(280,348,720,132),Color("10282b"))
	var cost: Dictionary = bag.cost()
	if cost.is_empty():
		_text(Vector2(300,397),"最大まで拡張済み",19,GOLD)
		_text(Vector2(300,440),"同じ素材なら最大 %d 個をまとめて運べます。" % (bag.capacity()*Pack.STACK),16,MINT)
		return
	var after: int = Pack.SIZES[bag.level+1]
	_text(Vector2(300,378),"バッグ拡張　%d 枠 → %d 枠" % [bag.capacity(),after],18,GOLD)
	_text(Vector2(546,377),"本人の手荷物から優先して使います",15,BAG_MUTED)
	var y := 416
	var ready := true
	for item in cost:
		var own: int = bag.count(item)
		var available: int = game.pack_material(_bag_owner,item)
		var missing: int = cost[item] - available
		if missing > 0: ready = false
		draw_texture_rect(ItemDB.tex(item),Rect2(299,y-24,31,31),false)
		_text(Vector2(338,y),"%s ×%d" % [ItemDB.name_of(item),cost[item]],16)
		_text(Vector2(458,y),"手荷物 %d" % own,16,MINT)
		_text(Vector2(565,y),"倉庫 %d" % (available-own),16,MINT)
		_text(Vector2(682,y),"あと %d 個" % missing if missing>0 else "準備完了",16,RISK if missing>0 else MINT)
		y += 40
	_button(BAG_EXPAND,"拡張する" if ready else "素材不足",ready)


func _bag_panel() -> void:
	var bag = game.packs[_bag_owner]
	var slots: Array = bag.slots()
	draw_rect(Rect2(0,0,1280,720),Color("091b22a8"))
	_panel(Rect2(256,110,768,500),INK,GOLD)
	_satchel(Vector2(280,126),3)
	_text(Vector2(328,153),"個人バッグ",23,GOLD)
	_text(Vector2(769,151),"時間停止中",17,MINT)
	_button(BAG_CLOSE,"閉じる",false)
	for i in BAG_TABS.size():
		var j = game.encounter.job if i==0 else game.worker
		var b = game.packs[i]
		_button(BAG_TABS[i],"%s　%d/%d 枠" % [j.label,b.slots().size(),b.capacity()],i==_bag_owner)
	_text(Vector2(754,207),"1 枠に同じ素材を %d 個まで" % Pack.STACK,16,CREAM)
	for n in Pack.SIZES[-1]:
		_bag_slot(Rect2(280+n*91,238,83,94),slots[n] if n<slots.size() else [],n>=bag.capacity())
	_bag_expansion(bag)
	var message: String = game.pack_feedback
	if message.is_empty():
		_text(Vector2(282,514),"拾った素材は自動で収納。満杯になるか帰還すると、舟の倉庫へ運びます。",16,BAG_MUTED)
	else:
		_text(Vector2(282,514),message,16,GOLD)
	draw_line(Vector2(282,526),Vector2(998,526),EDGE,1)
	_text(Vector2(282,569),"手荷物　%d 個" % bag.total(),18,MINT)
	_text(Vector2(452,568),"舟に届くと倉庫に入ります",16,CREAM)
	_button(BAG_SEND,"今すぐ舟へ運ぶ" if bag.total()>0 else "手荷物なし",false)

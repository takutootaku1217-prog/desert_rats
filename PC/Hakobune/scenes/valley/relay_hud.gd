extends "hud.gd"
## F5 only. The relay owns placement, availability and the ore ledger.
const CRATE := preload("res://assets/canyon_recovery/v2/props/item_storage_box.png")
const DEPLOY := Rect2(22,84,178,42)
const CHOOSER := Rect2(22,84,310,64)
const MOVE_BOX := Rect2(199,90,54,30)
const PAUSE_BOX := Rect2(259,90,66,30)
const CLOSE_BOX := Rect2(253,97,70,38)
const SNARE := Rect2(972,84,282,54)
const RISK := Color("ffab86")
var choosing_site := false
var show_ledger := true


func _relay_panel() -> Rect2:
	if choosing_site: return CHOOSER
	if game.relay.site < 0 and not game.relay.active(): return DEPLOY
	return Rect2(22,84,310,76 if show_ledger or game.relay.site<0 or game.relay.paused else 42)


func _site_card(foot: Vector2) -> Rect2:
	return Rect2(foot-Vector2(222,48),Vector2(172,58))


func _site_at(p: Vector2) -> int:
	if not choosing_site or game.zoom_index != 0: return -1
	for i in 2:
		var foot: Vector2 = game.to_global(game.relay.SITES[i])
		if _site_card(foot).has_point(p) or Rect2(foot-Vector2(29,49),Vector2(58,60)).has_point(p):
			return i
	return -1


func _trap_visible() -> bool:
	return game.relay.site==game.relay.DANGER and not choosing_site and not game.joined and not game.defeated

func _relay_over(p: Vector2) -> bool:
	return not game.returning and (_relay_panel().has_point(p) or _site_at(p) >= 0 or (_trap_visible() and SNARE.has_point(p)))


func _relay_press(p: Vector2) -> bool:
	var r = game.relay
	if _trap_visible() and SNARE.has_point(p):
		r.arm()
		return true
	if choosing_site:
		var i := _site_at(p)
		if i >= 0:
			if i == r.site or r.place(i):
				choosing_site = false
				show_ledger = true
				game.zoom(0,game.SIZE*0.5)
			return true
		if CHOOSER.has_point(p):
			if CLOSE_BOX.has_point(p): choosing_site = false
			return true
		# A world click remains an ordinary order, including during combat.
		choosing_site = false
		return false
	if not _relay_panel().has_point(p): return false
	if r.site < 0 and r.active():
		if PAUSE_BOX.has_point(p): r.toggle()
		show_ledger = true
	elif r.site < 0 or MOVE_BOX.has_point(p):
		if r.site >= 0 and (r.active() or r.stock > 0 or r.carried() > 0):
			game.notice("運搬を終えて箱を空にすると移設できます")
		else:
			choosing_site = true
			game.zoom(0,game.SIZE*0.5)
	elif PAUSE_BOX.has_point(p):
		r.toggle()
		show_ledger = true
	else:
		show_ledger = not show_ledger
	return true


# A short miner leg is true for the hard vein, not for every iron node.
func site_hint(i:int) -> String:
	if i==0:
		var near:bool=game.resources.any(func(s):return s.art=="rich")
		return ("硬い露頭側" if near else "南の岩場")+("・巣は安全" if game.joined or game.defeated else "・突進注意")
	if game.grove:return "荷車は南の林道へ"
	if game.tidal:return "浮桟橋で直通" if game.paths.bridged else "砂州で満潮時に減速"
	if game.wind:return "荷車は南の近道" if game.paths.bridged else "荷車は北の橋へ"
	return "荷車は南橋・巣を回避"


func _placement() -> void:
	var r = game.relay
	var hover := _site_at(get_global_mouse_position())
	_panel(CHOOSER,INK,GOLD)
	_text(Vector2(35,108),"地図で集荷箱の場所を選ぶ",16,GOLD)
	if r.site < 0:
		_text(Vector2(35,135),"設置費用",14,CREAM)
		draw_texture_rect(View.ART.wood,Rect2(104,116,25,22),false)
		_text(Vector2(131,135),"×2",16,MINT if game.main.warehouse_discard_limit(game.WOOD)>=2 else RISK)
		draw_texture_rect(View.ART.stone,Rect2(170,116,25,22),false)
		_text(Vector2(197,135),"×1",16,MINT if game.main.warehouse_discard_limit(game.STONE)>=1 else RISK)
	else:
		_text(Vector2(35,135),"%sから移設　費用なし" % r.site_name(r.site),14,MINT)
	_button(CLOSE_BOX,"閉じる",false)
	for i in 2:
		var foot: Vector2 = game.to_global(r.SITES[i])
		var card := _site_card(foot)
		var active: bool = r.site == i
		var tone := RISK if i == 0 and not (game.joined or game.defeated) else MINT
		var edge := GOLD if i == hover else tone
		if not active:
			draw_circle(foot,23,Color("19383194"))
			draw_arc(foot,23,0,TAU,32,edge,2,true)
			draw_texture_rect(CRATE,Rect2(foot-Vector2(24,43),Vector2(48,48)),false,
					Color.WHITE if i == hover else Color(1,1,1,0.72))
		draw_line(card.get_center()+Vector2(86,0),foot-Vector2(26,14),edge,2,true)
		_panel(card,Color("28544e") if i == hover else INK,edge)
		_text(card.position+Vector2(10,23),r.site_name(i),16,CREAM)
		_text(card.position+Vector2(116,22),"設置済" if active else ("設置" if r.site < 0 else "移設"),13,edge)
		_text(card.position+Vector2(10,46),site_hint(i),14,tone)


func _ledger() -> void:
	var r = game.relay
	var panel := _relay_panel()
	var hover := panel.has_point(get_global_mouse_position())
	if r.site < 0 and not r.active():
		_panel(panel,Color("275350") if hover else INK,GOLD if hover else EDGE)
		draw_texture_rect(CRATE,Rect2(29,87,36,36),false)
		var missing:String=r.shortfall()
		if missing:
			_text(Vector2(70,101),"荷物の箱",15,MINT)
			_text(Vector2(70,118),"あと"+missing,14,CREAM)
		else:
			_text(Vector2(70,111),"箱を置く",16,CREAM)
		draw_polyline([Vector2(178,100),Vector2(183,105),Vector2(178,110)],GOLD,2,true)
		return
	_panel(panel,INK,MINT if r.active() else EDGE)
	draw_texture_rect(CRATE,Rect2(27,88,33,33),false)
	_text(Vector2(62,110),"荷物",16,CREAM)
	_text(Vector2(116,110),("直送" if r.site<0 else r.site_name(r.site)) if show_ledger else "%d / 6" % r.stock,13,GOLD)
	var dy := -3 if show_ledger else 3
	draw_polyline([Vector2(182,105-dy),Vector2(187,105+dy),Vector2(192,105-dy)],MINT,1.5,true)
	if r.site>=0: _button(MOVE_BOX,"移設",false)
	_button(PAUSE_BOX,"再開" if r.paused else "停止",r.paused)
	if not show_ledger and r.site>=0 and not r.paused: return
	_text(Vector2(34,135),r.status(),13,GOLD if r.paused else MINT)
	for i in 6:
		draw_rect(Rect2(273+i*8,128,6,6),GOLD if i<r.stock else Color("496463"))
	_text(Vector2(34,153),"地面 %d" % r.ground(),14)
	_text(Vector2(97,153),"箱 %d/6" % r.stock,14,GOLD)
	_text(Vector2(167,153),"運ぶ %d" % (r.carried()+game.packs[0].count(game.ORE)+game.packs[1].count(game.ORE)),14)
	_text(Vector2(239,153),"舟 ＋%d" % game.delivered.get(game.ORE,0),14,MINT)


func _rich_label() -> void:
	var foot: Vector2 = game.to_global(game.relay.HARD)
	if not Rect2(0,104,1280,488).has_point(foot) or game.at(game.get_local_mouse_position()) and game.at(game.get_local_mouse_position()).art=="rich": return
	if not game.resources.any(func(s): return s.art == "rich"): return
	var ready: bool = game.iron_pick(game.worker) or game.iron_pick(game.encounter.job)
	var label := "硬い岩　掘れる！" if ready else "硬い岩　鉄製ピッケルが必要"
	var w := FONT.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,13).x + 20
	var x: float = foot.x + 42*game.scale.x
	if x + w > 1270: x = foot.x - 42*game.scale.x - w
	x=clampf(x,10,1270-w)
	var badge := Rect2(roundf(x),clampf(foot.y-58*game.scale.y,80,598),w,26)
	var color := MINT if ready else GOLD
	_panel(badge,INK,color)
	_text(badge.position+Vector2(10,18),label,13,color)


func _mark_orders() -> void:
	# Remaining veins only. A marker never represents mined ore.
	var n := 0
	for target in game.relay.orders:
		if target.hp<=0: continue
		n+=1
		var origin: Vector2 = game.to_global(target.pos) + Vector2(-22,-14)*game.scale
		if origin.y<92 or origin.y>620: continue
		var tone := GOLD if game.relay.paused else MINT
		draw_circle(origin,12,INK)
		draw_arc(origin,11,0,TAU,20,tone,1.5)
		_text(origin+Vector2(-4,5),str(n),14,tone)


func _draw_relay() -> void:
	if game.zoom_index != 0: choosing_site = false
	_rich_label()
	_mark_orders()
	if choosing_site: _placement()
	else: _ledger()
	if _trap_visible(): _snare()


func _snare() -> void:
	var r = game.relay
	var seconds: float = r.remaining()
	var hot := SNARE.has_point(get_global_mouse_position())
	var ready: bool = r.can_pay_snare() and game.encounter.phase==game.Tame.Phase.WILD
	var title := "足止め罠を置く　木材1・鉄1"
	var detail := "通行時に10秒止める　鉄は舟で精錬"
	var color := GOLD if ready else CREAM
	if seconds>0:
		title = "足止め中　あと %.1f 秒" % seconds
		detail = "攻撃すると解除　運搬はそのまま"
		color = MINT
	elif r.armed:
		title = "足止め罠　設置済み"
		detail = "接近で作動　攻撃すると解除"
		color = MINT
	elif game.encounter.phase!=game.Tame.Phase.WILD:
		detail = "戦闘中は設置できません"
	elif not ready:
		detail = "素材不足　鉄鉱石は舟で精錬"
	_panel(SNARE, Color("2b504f") if hot and ready else INK, color)
	_text(Vector2(986,106),title,16,color)
	_text(Vector2(986,128),detail,14,RISK if not ready and color!=MINT else CREAM)
	if seconds>0:
		draw_rect(Rect2(981,133,264*seconds/r.HOLD_SECONDS,3),MINT)
	if seconds>0 or r.armed:
		var pos: Vector2 = game.to_global(game.encounter.pos)
		var s: float = game.scale.x
		var center := pos if seconds>0 else pos-Vector2(34,0)*s
		draw_set_transform(center,0,Vector2(s,0.44*s))
		draw_arc(Vector2.ZERO,21.0 if seconds>0 else 13.0,0,TAU,20,Color("152a2b"),5.0,true)
		draw_arc(Vector2.ZERO,21.0 if seconds>0 else 13.0,0,TAU,20,MINT if seconds>0 else GOLD,2.4,true)
		for x in [-1,1]:
			var foot := Vector2((20 if seconds>0 else 12)*x,0)
			draw_rect(Rect2(foot-Vector2(2,12),Vector2(4,16)),Color("61422b"))
			draw_rect(Rect2(foot-Vector2(2,13),Vector2(4,5)),CREAM)
		draw_set_transform(Vector2.ZERO)

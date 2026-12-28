extends "dispatch_hud.gd"

const Tame := preload("taming.gd")
const P := Tame.Phase
const Wild := preload("wildlife.gd")
const PORTRAITS := [Rect2(492,641,168,63), Rect2(668,641,168,63)]
const CRAFT := Rect2(382,650,104,48)
const LOOK := Rect2(852,654,115,46)
const SKY := preload("res://scenes/crew_motion/valley/sky_idle.png")
const LEAVE := Rect2(218,20,114,54)
const ORE_COUNT := Rect2(784,20,172,54)
const SELECT := Rect2(350,20,416,54)
const FOLD := Rect2(676,28,82,38)
const KIT := Rect2(362,127,154,43)
const BUTTON := Rect2(525,127,229,43)
const EVADE := Rect2(525,127,110,43)
const GUARD := Rect2(644,127,110,43)
const OPTIONS := [Rect2(396,303,236,90),Rect2(648,303,236,90)]
const BUG := Rect2(350,182,416,64)
const CANCEL := Rect2(541,411,198,46)

const FIELD_BAR:=Rect2(368,558,544,40)
const COMMANDS:=["全員","自由行動","追従","位置維持","範囲採取"]
const KEYS := Rect2(22,606,356,40)

const DECK := Rect2(974,146,280,46)
const RIMS := Rect2(974,196,280,46)

const SHOE := Rect2(684,86,280,46)

func equipment_at(p:Vector2) -> int:
	if game.wind and not game.encounter.selected and SHOE.has_point(p): return 0
	if game.tidal and DECK.has_point(p): return 1
	if game.tidal and RIMS.has_point(p): return 2
	return -1

# During patrol the animal moves across a narrow shelf. Keep the optional
# target on that shelf, so clicking its label never sends the hauler there.
func _goat_panel() -> Rect2:
	var g=game.goat
	if not g or not g.visible or game.returning or planning or bag_open() or choosing_site:return Rect2()
	var foot:Vector2=game.to_global(g.position)
	if not Rect2(32,123,1226,461).has_point(foot):return Rect2()
	if g.stage==g.ROAM:
		foot=game.to_global(g.HOME.lerp(g.LEDGE,0.5))
	var area:=Rect2(clampf(foot.x-62,20,1130),foot.y+14,125,26)
	if area.position.y<130 or area.end.y>602:return Rect2()
	return area

func _warning_button() -> Rect2:
	var g=game.goat
	if not g or not g.visible or game.returning or planning or bag_open() or choosing_site or game.encounter.menu:return Rect2()
	if g.stage not in [g.ALERT,g.THRUST] or g.delivered or game.team.leaving(game.team.who(g.victim)):return Rect2()
	var foot:Vector2=game.to_global(g.position)
	if not Rect2(32,123,1226,461).has_point(foot):return Rect2()
	return Rect2(clampf(foot.x-72,20,1110),minf(foot.y+44,560),144,36)

func over_ui(p: Vector2) -> bool:
	if FIELD_BAR.has_point(p):return true
	if hard_available() and HARD_TIP.has_point(p):return true
	if game.tidal and Rect2(974,246,280,34).has_point(p):return true
	if preview_index>=0 or EXPLAIN.has_point(p) or (not game.encounter.selected and WILD_CARD.has_point(p)): return true
	if game.grove and Rect2(969,75,285,85).has_point(p):return true
	if game.tidal and Rect2(969,75,285,65).has_point(p):return true
	if _warning_button().has_point(p) or _goat_panel().has_point(p): return true
	if game.climate.over(self,p): return true
	if equipment_at(p)>=0: return true
	if game.wind and (DECK.has_point(p) or RIMS.has_point(p)): return true
	if planning or ORDER_BAR.has_point(p) or mission_over(p): return true
	if bag_open() or _bag_at(p)>=0: return true
	if (p.y>=20 and p.y<74) or p.y>=641 or KEYS.has_point(p): return true
	if _relay_over(p): return true
	if game.defeated: return game.encounter.selected and _loot_panel().has_point(p)
	return game.encounter.selected and (Rect2(350,74,416,106).has_point(p) or (
			not game.joined and BUG.has_point(p)))


func press(pos: Vector2) -> bool:
	if FIELD_BAR.has_point(pos) and not game.returning and preview_index<0 and not bag_open() and not planning and not game.encounter.menu:
		game.team.command(COMMANDS[clampi(int((pos.x-368)/109),0,4)])
		return true
	if CRAFT.has_point(pos) and not game.returning and not game.encounter.menu:
		game.open_craft()
		return true
	if hard_available() and HARD_TIP.has_point(pos):
		show_hard()
		return true
	if _warning_button().has_point(pos):
		game.team.pull_clear(game.goat.victim)
		return true
	if _goat_panel().has_point(pos):
		var g=game.goat
		if g.stage==g.ROAM:
			game.order(g.position-Vector2(0,20))
		return true
	if bag_open():
		bag_press(pos)
		return true
	var i_bag := _bag_at(pos)
	if i_bag>=0:
		game.direct.reset()
		_open_bag(i_bag)
		return true
	if game.climate.press(self,pos): return true
	var kit:=equipment_at(pos)
	if kit>=0 and not game.returning:
		game.assemble(kit)
		return true
	if game.wind and not game.returning and (DECK.has_point(pos) or RIMS.has_point(pos)):
		game.build(RIMS.has_point(pos))
		return true
	if not game.returning and _dispatch_press(pos): return true
	var c = game.encounter
	if LEAVE.has_point(pos):
		game.recall()
		return true
	if game.returning: return true
	if _relay_press(pos): return true
	for i in 2:
		if PORTRAITS[i].has_point(pos):
			if game.team.picking=="追従":game.team.choose(game.team.who(i).actor)
			else:game.team.select(1<<i,Input.is_key_pressed(KEY_SHIFT))
			return true
	if STOP.has_point(pos):
		if _can_stop(): game.stop()
		return true
	if LOOK.has_point(pos):
		game.cast.toggle()
		return true
	if ORE_COUNT.has_point(pos): return true
	if (c.selected and SELECT.has_point(pos)) or (not c.selected and WILD_CARD.has_point(pos)):
		if FOLD.has_point(pos) and c.can_fold():
			game.zoom(0,game.SIZE*0.5)
			return true
		c.selected = true
		game.zoom(3,game.SIZE*0.5)
		game._pan(game.SIZE*0.5-Vector2(928,570)*game.scale)
		return true
	if game.defeated:
		if c.selected and _loot_panel().has_point(pos):
			if BUTTON.has_point(pos): game.team.claim_spoils()
			return true
		return super(pos)
	if c.selected and not game.joined and BUG.has_point(pos): return true
	if c.selected and Rect2(350,74,416,106).has_point(pos):
		if KIT.has_point(pos):
			if c.phase == P.WILD:
				c.shield = not c.shield
			elif c.queued_food>=0:
				c.queued_food = -1
			else:
				c.open_picker()
			return true
		if c.can_intervene():
			if EVADE.has_point(pos): c.evade()
			elif GUARD.has_point(pos): c.defend()
		elif BUTTON.has_point(pos):
			match c.phase:
				P.WILD: c.start()
				P.WARN: c.evade()
				P.FRIEND: c.dig()
		return true
	return super(pos)


func picker_offset() -> Vector2:
	# Keep the creature visible even when the player changes the camera.
	return Vector2(320 if game.to_global(game.encounter.pos).x < 640 else -320,0)


func choose_at(p: Vector2) -> void:
	p -= picker_offset()
	var c = game.encounter
	if CANCEL.has_point(p): c.cancel_picker()
	for i in 2:
		if OPTIONS[i].has_point(p): c.choose(Tame.FOOD.keys()[i])


func _status_for(c) -> String:
	match c.phase:
		P.WILD: return "トゲムシをクリックで自動攻撃"
		P.DEFEATED: return "砂掘りトゲムシを討伐"
		P.APPROACH: return "岩棚へ移動中"
		P.WARN:
			var tag: String = "　＋"+c.combo().name if c.combo_level()>0 else ""
			return "%sまで %.1f 秒%s" % [c.attack().label,maxf(0,Tame.Rush.WARNING-c.timer),tag]
		P.RUN: return c.attack().label+"！"
		P.WINDUP: return "%s　%d / %d　あと %.1f 秒" % [c.combo().name,c.pulse_index+1,c.combo().pulses.size(),maxf(0,c.pulse().delay-c.timer)]
		P.STUN, P.PULSE: return c.outcome
		P.REACT:
			if c.timer>=1.0: return "落ち着いた　再開まで %.1f 秒" % (c.calm_duration()-c.timer)
			return c.outcome
		P.PRESSURE: return "間合いを取る" if c.closing_in else "自動攻撃　%d / %.2f秒　%.1f DPS" % [Tame.STRIKE,Tame.INTERVAL,Tame.STRIKE/Tame.INTERVAL]
		P.FEED: return "餌を投げています"
		P.RESET: return "次の攻撃に備える"
		P.FRIEND: return "加入！　岩盤ほぐしが得意" if game.trained else "加入しました！"
		P.DIG: return "硬い岩盤をほぐしています"
		P.DONE: return "岩盤をほぐしました"
	return ""


func _bug_health(c) -> void:
	var tint := GOLD if c.hp>70 else Color("ff9574")
	_panel(BUG,INK,tint)
	_text(Vector2(365,206),"トゲムシ   HP %d / %d" % [c.hp,Tame.MAX_HP],16,CREAM)
	var move: Dictionary = c.attack()
	_text(Vector2(562,206),"%s　威力 %d" % [move.label,move.power],16,tint)
	var bar := Rect2(366,221,135,10)
	draw_rect(bar,Color("45534a"))
	draw_rect(Rect2(bar.position,Vector2(bar.size.x*c.hp/Tame.MAX_HP,10)),tint)
	if c.hp==Tame.MAX_HP:
		_text(Vector2(520,232),"HPが減ると餌の効果が上がる",15,MINT)
	else:
		var item: int = c.queued_food if c.queued_food>=0 else (c.food if c.phase==P.FEED else Tame.FAVORITE)
		_text(Vector2(512,232),"%s ＋%d" % [Tame.FOOD[item].label,c.preview(item)-c.bond],15,MINT)
		_text(Vector2(612,232),"攻撃後に投げる" if c.queued_food>=0 else "討伐まで%d撃" % ceili(float(c.hp)/Tame.STRIKE),15,GOLD)


func _loot_in_bags() -> int:
	var held:=0
	for bag in game.packs:
		held+=bag.count(GameData.Item.MEAT)+bag.count(GameData.Item.CARAPACE)
	return held


func _loot_panel() -> Rect2:
	var show_load:bool=not game.team.spoils().is_empty() or _loot_in_bags()>0
	return Rect2(350,76,416,104 if show_load else 54)


func _loot_state() -> String:
	var o=game.team
	if o.goal.is_empty(): return "帰還で舟の倉庫へ"
	if o.selected_row>=0:return "今の目標を優先中"
	var i:=0 if o.enrolled==1 else 1
	var name_tag:String=o.who(i).label
	if o.leaving(o.who(i)):return name_tag+"　退避中"
	if o.paused[i]:return name_tag+"　中断中"
	return name_tag+("　回収中" if o.spoils() else "　舟へ運ぶ")


func _command(c) -> void:
	var text := "砂掘りトゲムシを見る　　討伐・餌付け" if not game.joined else "仲間の砂掘りトゲムシを見る"
	if game.defeated:
		text = "討伐済み　砂掘りトゲムシ"
		if not c.selected and not game.team.spoils().is_empty(): text = "戦利品が地面にあります　回収を見る"
	elif c.selected:
		text = ("ニコ" if c.ordinary and c.target_id=="worker" and not game.joined and c.phase!=P.WILD else "ネズ吉") + "　" + _status_for(c)
	if not c.selected and not game.returning:
		_headline()
		_button(WILD_CARD,"トゲムシを見る" if not game.defeated else "トゲムシの落とし物",false)
		return
	if game.returning:text="舟に向かっています…"
	_panel(SELECT,INK,Color("ff8466") if c.can_intervene() else EDGE)
	_text(Vector2(366,53), text,16,CREAM)
	if not c.selected: return
	if c.can_fold(): _button(FOLD,"閉じる",false)
	if game.defeated:
		_panel(_loot_panel())
		var loose:Dictionary=game.team.spoils()
		var held:=_loot_in_bags()
		if loose or held:
			var amount:int=loose.get(GameData.Item.MEAT,0)+loose.get(GameData.Item.CARAPACE,0)
			_text(Vector2(367,154),"地面%d　バッグ%d" % [amount,held],16,GOLD)
			if loose and game.team.goal.is_empty(): _button(BUTTON,"まとめて舟へ運ぶ",true)
			else: _text(Vector2(534,154),_loot_state(),16,MINT)
		_text(Vector2(367,109),"舟の倉庫",16,CREAM)
		for i in 2:
			var key := "meat" if i==0 else "shell"
			var item := GameData.Item.MEAT if i==0 else GameData.Item.CARAPACE
			draw_texture_rect(View.ART[key],Rect2(457+i*143,85,34,34),false)
			_text(Vector2(499+i*143,108),"%s  %d" % [GameData.ITEM_NAMES[item],game.warehouse.count(item)],17,MINT)
		return
	_panel(Rect2(350,76,416,104))
	if c.bond>0:
		_text(Vector2(366,105),"テイム  %d / 100" % c.bond,15,MINT)
		draw_rect(Rect2(505,94,120,8),Color("405a55"))
		var fill: float = c.bond
		if c.phase == P.REACT:
			fill = lerpf(c.prior_bond, c.bond, minf(1.0,c.timer/0.38))
		draw_rect(Rect2(505,94,1.2*fill,8),MINT)
	else:
		_text(Vector2(366,105),"餌で仲間にできます" if c.hp==Tame.MAX_HP else "仲間にするなら餌を渡す",16,MINT)
	var worker_hp: float = game.main.workers[1].hp if c.ordinary and c.target_id=="worker" and c.phase!=P.WILD else c.hunter_hp
	_text(Vector2(635,105),"仲間 HP %d" % int(worker_hp),15,GOLD)
	if not game.joined: _bug_health(c)
	if c.phase == P.WILD: _button(KIT,c.kit().title+"　変更",false)
	elif c.queued_food>=0:
		_button(KIT,"餌の予約取消",false)
	elif c.can_offer():
		var finish:bool = c.preview(Tame.FAVORITE)==100 and c.available(Tame.FAVORITE)>0
		_button(KIT,"餌で仕上げる" if finish else "餌を渡す",not c.can_intervene())
	else: _text(Vector2(369,154),c.kit().title if not game.joined else "岩盤ほぐし",16,GOLD)
	match c.phase:
		P.WILD: _button(BUTTON,"攻撃する",true)
		P.WARN,P.WINDUP:
			if c.ordinary:
				_button(BUTTON,"回避済み" if c.dodged else "回避",not c.dodged)
			elif c.can_intervene():
				_button(EVADE,"回避",true)
				_panel(GUARD,Color("28556b") if GUARD.has_point(get_global_mouse_position()) else Color("193b50"),Color("98dfff"))
				_text(Vector2(681,155),"防御",18,Color("b2ebff"))
			else:
				_text(Vector2(546,155),"防御中　被害を軽減" if c.guarding() else "回避　追撃の外で待機",17,MINT)
		P.FRIEND: _button(BUTTON,"岩盤をほぐす　速度2倍" if game.trained else "硬い岩盤をほぐす",true)
		P.DONE: _text(Vector2(558,154),"仲間　砂掘りトゲムシ",16,MINT)
		_:
			if c.phase==P.PRESSURE:
				var progress: float = clampf(1.0-(c.next_swing-c.elapsed)/Tame.INTERVAL,0,1)
				_text(Vector2(535,153),"次の一撃",15,CREAM)
				draw_rect(Rect2(616,143,127,7),EDGE)
				draw_rect(Rect2(616,143,127*progress,7),GOLD)
			elif c.combo_level()==0:
				_text(Vector2(558,154),"自動対応中",16,MINT)
			else:
				var tier := "最大" if c.combo_level()==Tame.Combo.QUAKE else str(c.combo_level())
				_text(Vector2(540,154),"追撃 %s　%s" % [tier,c.combo().name],16,Color("ffa578"))


func _picker(c) -> void:
	draw_rect(Rect2(0,0,1280,720),Color("091b22a8"))
	draw_set_transform(picker_offset())
	var tint := GOLD
	_panel(Rect2(374,166,532,315),INK,tint)
	_text(Vector2(397,205),"餌を選択",23,tint)
	_text(Vector2(523,204),"トゲムシ HP %d" % c.hp,17)
	_text(Vector2(761,204),"時間停止中",17,MINT)
	_text(Vector2(397,239),"HPが減ると餌の効果が上がる",17,tint)
	_text(Vector2(675,239),"攻撃後に投げます" if c.wait_for_gap() else "すぐに投げます",16,MINT)
	var mark := "追加点  %d / %d　→　岩盤ほぐし強化" % [c.skilled_points,Tame.TRAINING_POINTS]
	if c.skilled_points>=Tame.TRAINING_POINTS: mark = "岩盤ほぐし強化　達成"
	_text(Vector2(397,266),mark,16,MINT)
	_text(Vector2(397,289),"届いた時だけ1個消費　受け取ると相手のHPが全回復",14,Color("b5c9bd"))
	for i in 2:
		var id: int = Tame.FOOD.keys()[i]
		var r: Rect2 = OPTIONS[i]
		var n: int = c.available(id)
		var next: int = c.preview(id)
		var hot := r.has_point(get_global_mouse_position()-picker_offset())
		var accent := (MINT if i==0 else GOLD) if n else Color("9aaca8")
		_panel(r,(Color("306254") if hot else Color("234a44")) if n else INK,accent if n else EDGE)
		draw_texture_rect(Wild.FOOD if i == 0 else Wild.MEAT,Rect2(r.position+Vector2(8,18),Vector2(48,48)),false,Color.WHITE if n else Color("94a9a6"))
		_text(r.position+Vector2(61,22),"%s ×%d" % [Tame.FOOD[id].label,n],17,CREAM if n else accent)
		var label := ("加入" if next==100 else "＋%d" % (next-c.bond)) if n else "不足"
		_text(r.position+Vector2(177,22),label,16,accent)
		_text(r.position+Vector2(61,43),"通常%d ＋ 追加%d" % [mini(Tame.FOOD[id].base,100-c.bond),c.bonus_points(id)],14,CREAM if n else accent)
		_text(r.position+Vector2(61,67),"%d%% → %d%%" % [c.bond,next],19,accent)
		var origin := r.position+Vector2(61,76)
		draw_rect(Rect2(origin,Vector2(156,5)),EDGE)
		draw_rect(Rect2(origin,Vector2(1.56*next,5)),accent)
		draw_rect(Rect2(origin,Vector2(1.56*c.bond,5)),CREAM)
	draw_set_transform(Vector2.ZERO)
	_button(Rect2(CANCEL.position+picker_offset(),CANCEL.size),"キャンセル",false)


func _damage(foot: Vector2,amount: int,t: float) -> void:
	var point: Vector2 = game.to_global(foot)-Vector2(0,41*game.scale.y+15+t*38)
	_panel(Rect2(point-Vector2(25,16),Vector2(50,32)),Color("622633"),Color("ff9777"))
	_text(point+Vector2(-14,7),"−%d" % amount,19,CREAM)


func _feedback(c) -> void:
	if c.phase==P.PULSE:
		if c.pulse_damage: _damage(c.hunter,c.pulse_damage,c.timer)
		if c.pulse_worker_damage: _damage(game.actor,c.pulse_worker_damage,c.timer)
		return
	var center: Vector2 = game.to_global(c.pos) - Vector2(0,42*game.scale.y+24)
	if not Rect2(0,0,1280,720).has_point(center): return
	if c.phase in [P.PRESSURE,P.WARN] and c.elapsed-c.last_hit < 0.38:
		center.y -= 48*(c.elapsed-c.last_hit)
		_panel(Rect2(center-Vector2(32,16),Vector2(64,32)),INK,GOLD)
		_text(center+Vector2(-21,7),"−%d" % c.last_damage,19,GOLD)
		return
	var r := Rect2(center-Vector2(97,22),Vector2(194,44))
	if c.phase == P.REACT and c.timer<1.0:
		var liked: bool = c.food == Tame.FAVORITE
		var tint := Color("ff8b8d") if liked else GOLD
		_panel(r,INK if liked else Color("513438"),tint)
		var at := r.position+Vector2(24,22)
		if liked:
			draw_colored_polygon([at+Vector2(0,10),at+Vector2(-10,0),at+Vector2(-10,-6),
					at+Vector2(-5,-10),at+Vector2(0,-6),at+Vector2(5,-10),at+Vector2(10,-6),
					at+Vector2(10,0)],tint)
		else:
			for x in [-6,6]: draw_circle(at+Vector2(x,-5),2,tint)
			draw_arc(at+Vector2(0,11),9,PI*1.15,PI*1.85,12,tint,2)
		var note := "気に入った！" if liked else "うーん…"
		_text(r.position+Vector2(44,28),note,16)
		_text(r.position+Vector2(144,28),"＋%d" % (c.bond-c.prior_bond),17,GOLD)


func _can_stop() -> bool:
	return super() and not game.busy(game.controlled) and game.health(game.controlled)>FieldOperations.RETREAT_HP


func _activity(j) -> String:
	if game.direct.manual and j==game.encounter.job: return "運ぶ" if j.held else "移動中"
	if game.returning: return "舟へ帰る"
	if game.health(j)<=FieldOperations.RETREAT_HP: return "療養中"
	if game.busy(j):
		var phase = game.encounter.phase
		if phase in [P.FEED,P.REACT]: return "餌付け"
		if phase==P.DIG: return "岩盤ほぐし"
		return "戦闘中" if j!=game.worker else "回避中"
	if game.climate.stopped.has(j): return game.climate.stopped[j]
	if game.tidal and j==game.relay.cart and game.COAST.high_water(j.actor,game.clock): return "潮待ち"
	if game.bag_for(j).unloading: return "舟へ運ぶ"
	# Keep health and encounter feedback above the two logistics roles.
	var r = game.relay
	if r.active():
		if r.paused and r.owns(j): return "集荷停止"
		if r.cart==j: return "荷車で運ぶ"
		if r.inbound==j: return "箱に運ぶ" if r.site>=0 else "舟へ直送"
		if r.runner==j:
			return "箱へ向かう" if j.task==game.Task.GO else "荷待ち"
		if r.miner==j and j.target and j.task==game.Task.GO:
			return "岩へ" if j.target.hp else "回収へ"
	match j.task:
		game.Task.GO: return "移動中"
		game.Task.WORK: return j.target.action()+"中"
		game.Task.PICK: return "拾う"
		game.Task.HAUL: return "運ぶ"
	return "待機"


func _status() -> String:
	if game.clock>=game.message_until and (game.busy(game.controlled) or game.health(game.controlled)<=FieldOperations.RETREAT_HP):
		return _activity(game.controlled)
	var j = game.controlled
	if game.clock >= game.message_until and game.bag_for(j).unloading: return "バッグの荷物を舟へ運ぶ"
	if game.clock >= game.message_until and j.task == game.Task.WORK and j.target.item in [game.STONE, game.ORE]:
		var tool := ItemDB.name_of(game.crew_member(j).tools.mine) if game.iron_pick(j) else "標準工具"
		return "%s　%s　耐久%d/%d" % [tool, j.target.action(), j.target.hp, j.target.maximum]
	if game.clock >= game.message_until and j.task==game.Task.IDLE:
		return "仕事を選ぶと自動で動く" if game.team.goal.is_empty() else "次の仕事を確認中"
	if game.clock >= game.message_until and j.held and j.held.item == game.ORE and game.relay.site >= 0:
		return "運ぶ　鉄鉱石 ×%d" % j.held.amount
	return super()


func _crew_card(i: int, j) -> void:
	var r: Rect2 = PORTRAITS[i]
	var active: bool = game.controlled==j
	var hot := r.has_point(get_global_mouse_position())
	if active: _panel(r.grow(2),GOLD,GOLD)
	_panel(r,Color("20554b") if active or hot else INK,CREAM if hot else EDGE)
	var p := r.position
	draw_circle(p+Vector2(33,31),24,Color("112c2d"))
	if i==0:
		var portrait: Texture2D = game.cast.hunter.sprite_frames.get_frame_texture(&"idle_S",0)
		draw_texture_rect_region(portrait,Rect2(p+Vector2(9,6),Vector2(48,48)),Rect2(24,17,48,48))
	elif game.cast.goggles_on:
		draw_texture_rect_region(SKY,Rect2(p+Vector2(9,6),Vector2(48,48)),Rect2(32,15,96,96))
	else:
		var source: Rect2 = game.Motion.locomotion_region(game.Motion.NIKO,0,0)
		draw_texture_rect_region(game.Motion.WALK,Rect2(p+Vector2(9,6),Vector2(48,48)),Rect2(source.position+Vector2(16,6),Vector2(96,96)))
	var shade := GOLD if active else MINT
	_text(p+Vector2(66,26),j.label,17,CREAM)
	var state:String = game.team.NAMES[game.team.policy[i]]
	if game.team.leaving(j): state="退避"
	var task:String = _activity(j)
	var duty:Dictionary=game.team.duties[i]
	if not duty.is_empty() and not game.busy(j) and not game.packs[i].unloading:
		task="追従 › "+game.team.who(1-i).label if duty.kind=="追従" else duty.kind
	if game.team.leaving(j) and j.task==game.Task.IDLE:
		task="舟で待機" if j.actor.distance_to(j.dock)<4 else "通れない"
	elif game.team.paused[i] and not game.team.goal.is_empty(): task="中断中"
	_text(p+Vector2(60,48),task if state=="仕事" else state+" "+task,15 if state=="仕事" or task.length()<=4 else 13,shade)
	if game.team.mask & (1<<i):
		draw_circle(p+Vector2(10,10),9,GOLD)
		draw_polyline([p+Vector2(5,10),p+Vector2(9,14),p+Vector2(15,6)],INK,2)
	_panel(Rect2(p+Vector2(135,9),Vector2(24,23)),shade,shade)
	_text(p+Vector2(142,26),str(i+1),15,INK)
	draw_rect(Rect2(p+Vector2(66,54),Vector2(90,3)),Color("102726"))
	draw_rect(Rect2(p+Vector2(66,54),Vector2(0.9*clampf(game.health(j),0,100),3)),MINT if game.health(j)>FieldOperations.RETREAT_HP else Color("ff8876"))


func _keycap(x: int, width: int, label: String, lit := false) -> void:
	var r := Rect2(x,613,width,26)
	draw_rect(r,GOLD if lit else Color("2c504a"))
	draw_rect(r,GOLD if lit else Color("537b6c"),false,1)
	var w := FONT.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,14).x
	_text(Vector2(x+roundf((width-w)*0.5),632),label,14,INK if lit else CREAM)


func _shortcuts() -> void:
	var c = game.encounter
	var dodge: bool = c.can_intervene() or (c.ordinary and c.phase==P.WARN and not c.dodged)
	_panel(KEYS,INK,EDGE)
	if (game.busy(c.job) and not c.ordinary) or dodge:
		_keycap(32,58,"Space",dodge)
		_text(Vector2(98,632),"回避",15,GOLD if dodge else Color("a3bdb7"))
	else:
		var i := 0
		for key in [KEY_W,KEY_A,KEY_S,KEY_D]:
			_keycap(30+i*22,20,OS.get_keycode_string(key),game.direct.down.has(key))
			i += 1
		_text(Vector2(122,632),"移動",14,MINT if game.direct.manual else CREAM)
	_keycap(166,39,"Tab")
	_text(Vector2(211,632),"仲間",14,CREAM)
	var feed: bool = c.can_offer()
	var j = game.controlled
	var ready: bool = feed or (not j.held and j.task!=game.Task.PICK and not game.busy(j) and (
			game.health(j)>FieldOperations.RETREAT_HP and game.direct.nearest()!=null))
	_keycap(263,24,"E",ready)
	_text(Vector2(294,632),"餌を渡す" if feed else "拾う",14,GOLD if ready else Color("a3bdb7"))


func _draw() -> void:
	super()
	if not game.returning:
		if preview_index<0 and not planning and not bag_open() and not game.encounter.menu:
			_field_strip()
		_bank_cue()
		_carriers()
		_dispatch_bar()
		if game.wind:
			_wind_controls()
			_goat_sign()
			if not game.encounter.selected: _gear(SHOE,0,"磯靴と鉄製ピッケルで晶柱")
		elif game.grove:
			_forest_info()
		elif game.tidal:
			_gear(DECK,1,"浮桟橋　荷車の近道")
			_gear(RIMS,2,"澄晶刃　深い岩を掘る")
			_tidal_info()
		_crew_card(0,game.encounter.job)
		_crew_card(1,game.worker)
		_button(LOOK,"ニコの姿 G",game.cast.goggles_on)
	if not game.returning and not game.encounter.menu: _button(CRAFT,"製作 K",false)
	_button(LEAVE,"舟へ戻る",not game.team.message.is_empty() and game.team.goal.is_empty() and guide_enabled() and not game.relay.active() and not game.encounter.selected)
	_panel(ORE_COUNT)
	_text(Vector2(797,54),"鉄鉱石",16,MINT)
	draw_texture_rect(View.ORE,Rect2(858,29,38,38),false)
	_text(Vector2(904,55),str(game.warehouse.count(game.ORE)),22)
	for spot in game.resources:
		if preview_index>=0 or spot.art not in ["vein","bedrock","shell","meat","horn","core","crystal","rush"]: continue
		if ((game.wind or game.tidal or game.grove) and spot.art in ["vein","rush"]) and game.at(game.get_local_mouse_position())!=spot and spot!=game.worker.target and spot!=game.encounter.job.target:
			continue
		var p: Vector2 = game.to_global(spot.pos)
		if spot.art in ["core","crystal"] and not game.at(game.get_local_mouse_position())==spot and (p.x>940 and p.y<280 or p.y>451): continue
		if p.y > 108 and p.y < 566 and p.x>44 and p.x<1234:
			if spot.art in ["meat","shell"]:
				# At full view the two landing points are only 44 px apart.
				_panel(Rect2(p.x-20,p.y+11,40,25))
				_text(p+Vector2(-13,29),spot.title(),13,GOLD)
				continue
			_panel(Rect2(p.x-37,p.y+11,74,26))
			_text(p+Vector2(-27,30),spot.title(),13,GOLD)
	var c = game.encounter
	if not c: return
	if not game.returning and not c.menu and preview_index<0: _draw_relay()
	game.climate.display(self)
	_feedback(c)
	_command(c)
	if c.menu: _picker(c)
	elif not game.returning:
		for i in 2: _bag_chip(i)
		if bag_open(): _bag_panel()
		if planning: _draw_plan()

func _gear(r:Rect2,i:int,label:String) -> void:
	var done:bool=game.fitted(i)
	var ok:bool=not done and game.kit_need(i)==""
	var shade:=MINT if done else (GOLD if ok else CREAM)
	var hot:=r.has_point(get_global_mouse_position())
	_panel(r,Color("20554b") if hot else INK,shade)
	_text(r.position+Vector2(12,19),label,15,shade)
	var desc:= "開通済み　徒歩・荷車" if i==1 else "装着済み"
	if not done:
		desc=""
		for k in game.TIDE_GEAR[i]:
			desc+="%s%d/%d " % [game.item_name(k),game.main.warehouse_discard_limit(k),game.TIDE_GEAR[i][k]]
		if i==0 and game.wind_receipts<3: desc+="段丘鉱 %d/3" % game.wind_receipts
		if ok:
			_button(Rect2(r.position+Vector2(208,4),Vector2(65,38)),"作る",true)
		elif hot: desc=game.kit_need(i)
	_text(r.position+Vector2(12,37),desc,14,shade)


# A static patch of water between crossings, outside the southern haul route.
func _tide_rect() -> Rect2:
	return Rect2(496,348,200,34)

func _forest_info() -> void:
	if game.encounter.selected or bag_open() or planning:return
	var place:Vector2=game.to_global(Vector2(612,242))
	var remaining:=0
	for spot in game.resources:
		if spot.art in ["bower","heartfruit"]:remaining+=spot.amount
	var ready:bool=game.creel
	var hue:=MINT if ready else GOLD
	if place.x>130 and place.x<1140 and place.y>179 and place.y<610:
		var left:=place-Vector2(114,124)
		_panel(Rect2(left,Vector2(228,53)),INK,hue)
		draw_texture_rect(game.GROVE.KIT,Rect2(left+Vector2(6,7),Vector2(38,38)),false,Color.WHITE if ready else Color("cbafa1"))
		_text(left+Vector2(50,21),"巨樹のうろ　"+("通行可" if ready else "棘で閉鎖"),16,hue)
		_text(left+Vector2(50,42),("残り食料%d・徒歩のみ"%remaining if remaining else "うろの赤実を採取済み") if ready else "棘よけ籠で食料6へ",14,CREAM)
		draw_colored_polygon(PackedVector2Array([left+Vector2(107,53),left+Vector2(121,53),left+Vector2(114,62)]),hue)
	_panel(Rect2(969,92,283,66),INK,hue)
	_text(Vector2(984,116),"舟の食料 %d　結び蔓 %d"%[game.warehouse.count(game.FRUIT),game.warehouse.count(game.VINE)],17,CREAM)
	var status:="籠を携行　うろは1人で運べる" if ready else "作業台で籠を編む　蔓2＋木2"
	var o=game.team
	if o.goal.has(game.FRUIT):
		var team_name:String="2人" if o.enrolled==o.BOTH else o.who(0 if o.enrolled==1 else 1).label
		var carried:int=game.packs[0].count(game.FRUIT)+game.packs[1].count(game.FRUIT)
		status="%s　%s　バッグに%d" % [("うろ" if o.deep_only else "外の林"),team_name,carried]
	elif ready and not remaining:status="うろの赤実を採取済み"
	elif not ready and game.warehouse.count(game.VINE)>=2 and game.warehouse.count(game.WOOD)>=2:
		status="材料あり　舟の加工室で籠を編む"
	_text(Vector2(984,143),status,16,hue)

func _tidal_info() -> void:
	var box:=Rect2(974,246,280,34)
	_panel(box)
	_text(box.position+Vector2(12,23),"舟　潮麻 %d　澄晶 %d　%s" % [game.warehouse.count(game.FLAX),game.warehouse.count(game.GEM),"磯靴あり" if game.boots else "磯靴なし"],15,MINT)
	if game.zoom_index or choosing_site or game.encounter.selected: return
	var high:bool=game.COAST.flood(game.clock)
	var clock:=_tide_rect()
	var tint:=RISK if high else MINT
	_panel(clock,INK,tint)
	_text(clock.position+Vector2(12,22),"南の砂州　"+("荷車は潮待ち" if high else "徒歩・荷車可"),14,tint)
	for row in [[535,232,"岩の背・徒歩"],[528,401,"浮桟橋" if game.paths.bridged else "潮麻で浮桟橋"]]:
		var r:=Rect2(row[0],row[1],126,25)
		var busy:=false
		for j in [game.worker,game.encounter.job]:
			var foot:Vector2=game.to_global(j.actor)
			if r.grow(32).has_point(foot) or _cargo_label(foot).intersects(r): busy=true
		if busy:continue
		_panel(r,INK,MINT)
		_text(r.position+Vector2(11,18),row[2],14,CREAM)


func _wind_controls() -> void:
	var iron:=GameData.Item.IRON
	for r in [DECK,RIMS]:
		var rim:bool=r==RIMS
		var built:bool=game.wheels if rim else game.paths.bridged
		var bill:Dictionary=game.RIMS if rim else game.PLANK
		var ok:bool=(not rim or game.wind_receipts>=3) and game.main.warehouse_discard_limit(iron)>=bill[iron] and game.main.warehouse_discard_limit(game.WOOD)>=bill[game.WOOD]
		var tint:=MINT if built else (GOLD if ok else CREAM)
		_panel(r,Color("20554b") if r.has_point(get_global_mouse_position()) else INK,tint)
		var what: String="鉄輪　荷を積んだ車が1.5倍速" if rim else "渡し板　南の近道を開通"
		_text(r.position+Vector2(12,19),what,15,tint)
		var tip:= "装着済み　谷・段丘・干潟で有効" if rim else "開通済み　歩行・荷車とも通行可"
		if not built:
			tip="木%d/%d 鉄%d/%d" % [game.main.warehouse_discard_limit(game.WOOD),bill[game.WOOD],game.main.warehouse_discard_limit(iron),bill[iron]]
			if rim and game.wind_receipts<3: tip+="　段丘の鉱石 %d/3" % game.wind_receipts
			elif not ok and game.main.warehouse_discard_limit(iron)<bill[iron]: tip+="　舟で精錬"
			if ok: tip+="　作る"
		_text(r.position+Vector2(12,37),tip,14,tint)
	if game.zoom_index!=0 or choosing_site or game.encounter.selected: return
	for tag in [[609,237,"北橋・荷車迂回"],[606,405,"細坂・徒歩専用"],[607,580 if game.paths.bridged else 490,"南・近道" if game.paths.bridged else "断絶・渡し板が必要"]]:
		var tint:=RISK if tag[1]==490 and not game.paths.bridged else CREAM
		var w:int=tag[2].length()*14+18
		var p:=Vector2(tag[0]-floorf(w/2.0),tag[1])
		var sign:=Rect2(p,Vector2(w,26))
		var touches:=false
		for j in [game.worker,game.encounter.job]:
			var foot:Vector2=game.to_global(j.actor)
			if sign.intersects(Rect2(foot-Vector2(50,82),Vector2(100,95))):
				touches=true
		if touches: continue
		_panel(sign,INK,tint)
		_text(p+Vector2(9,18),tag[2],14,tint)

func _bank_cue() -> void:
	if planning or bag_open() or choosing_site or game.encounter.menu:return
	var mouse:=get_global_mouse_position()
	if over_ui(mouse) or game.at(game.to_local(mouse)):return
	for animal in game.residents:
		if not animal.under_pointer(game.to_local(mouse)):continue
		var t:String=animal.NAMES[animal.species]+"　"+animal.hint()
		var w:=FONT.get_string_size(t,HORIZONTAL_ALIGNMENT_LEFT,-1,15).x+20.0
		var pos:=Vector2(clampf(mouse.x-w/2,16,1264-w),clampf(mouse.y-74*game.scale.y,159,539))
		_panel(Rect2(pos,Vector2(w,28)),INK,MINT)
		_text(pos+Vector2(10,19),t,15,CREAM)
		return

func _goat_sign() -> void:
	var g=game.goat
	var panel:=_goat_panel()
	if not panel.has_area():return
	var p:=panel.position
	var warning:bool=g.stage in [g.ALERT,g.THRUST] and not g.delivered
	var rect:=_warning_button()
	if rect.has_area(): _button(rect,game.team.who(g.victim).label+" 退避",false)
	var title:="角突き注意" if warning else "イワヤギ"
	if g.stage==g.RECOVER:title="硬直中"
	if g.stage==g.CALL:title="岩棚を守る"
	if g.stage==g.HURT:title="ひるみ"
	var tint:=RISK if warning else CREAM
	if g.stage==g.ROAM:
		tint=GOLD
		if panel.has_point(get_viewport().get_mouse_position()):
			var note:Dictionary=g.approach_note()
			title=note.get("badge","ネズ吉で攻撃")
			if not note.is_empty():tint=RISK
		else:title="イワヤギ ▶"
	_panel(panel,INK,tint)
	_text(p+Vector2(8,18),title,14,tint)
	for i in 2:
		draw_circle(p+Vector2(98+14*i,13),4,GOLD if i>=g.hits else EDGE)

func _field_strip():
	for i in 2:
		if not (game.team.mask & (1<<i)):continue
		var j=game.team.who(i)
		var foot:Vector2=game.to_global(j.actor)
		var oval:=PackedVector2Array()
		for n in 25:oval.append(foot+Vector2.from_angle(n*TAU/24.)*Vector2(19,8)*game.scale)
		draw_polyline(oval,INK,4)
		draw_polyline(oval,GOLD if j==game.controlled else MINT,2)
		if j.task==game.Task.GO and not j.route.is_empty():
			var dest:Vector2=game.to_global(j.route[-1])
			draw_dashed_line(foot,dest,MINT,1.5,7.)
			draw_circle(dest,9,MINT,false,2.)
	var origin:Vector2=game.direct.formation_start
	var cursor:=get_global_mouse_position()
	if origin.is_finite() and origin.distance_to(cursor)>8.:
		draw_dashed_line(origin,cursor,MINT,2.,8.)
		var slots:Array=game.team.place_line(game.to_local(origin),game.to_local(cursor))
		for i in slots.size():
			var point:Vector2=slots[i].p
			var place:Vector2=game.to_global(point if point.is_finite() else slots[i].ideal)
			var tone:=MINT if point.is_finite() else RISK
			draw_circle(place,17,INK)
			draw_circle(place,17,tone,false,2.)
			_text(place+Vector2(-5,6),str(i+1) if point.is_finite() else "×",16,tone)
	if game.dragged:
		var box:=Rect2(game.drag_origin,get_global_mouse_position()-game.drag_origin).abs()
		draw_rect(box,Color("80fcd12b"))
		draw_rect(box,MINT,false,2.)
	if game.team.picking=="範囲採取":
		var s=game.at(game.get_local_mouse_position())
		if s:draw_circle(game.to_global(s.pos),game.team.RADIUS*game.scale.x,MINT,false,2.)
	for i in COMMANDS.size():
		_button(Rect2(368+i*109,558,104,40),COMMANDS[i],game.team.picking==COMMANDS[i] or (i==0 and game.team.mask==3))

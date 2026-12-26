extends RefCounted
## Pure previews: no temporary equips, no armor preview tokens, no dice rolls.
## The roaming field and old harvesting jobs have different rules.
const I := GameData.Item
const UP := Color("95edbf")
const DOWN := Color("ffaf9d")
const FLAT := Color("c6d3d4")

static func personal(item: int) -> bool:
	return item in GameData.TOOL_ITEMS or item in GameData.SUPPORT_ITEMS or item in GameData.WEAPON_ITEMS

static func equipped(w, item: int) -> int:
	if item in GameData.TOOL_ITEMS: return int(w.tools.get(GatherDB.slot_of_tool(item), -1))
	if item in GameData.SUPPORT_ITEMS: return w.work_support
	if item in GameData.WEAPON_ITEMS: return w.weapon
	return -1

static func _num(n: float) -> String:
	return str(int(n)) if is_equal_approx(n, roundf(n)) else str(snappedf(n, 0.01))

static func metric(title: String, before: float, after: float, smaller := false) -> Dictionary:
	var diff := snappedf(after - before, 0.01)
	var good := diff < 0 if smaller else diff > 0
	var delta := ("↑ +" if diff > 0 else "↓ ") + _num(diff)
	return {"name":title, "from":_num(before), "to":_num(after),
		"delta":"＝" if diff == 0 else delta, "color":FLAT if diff == 0 else (UP if good else DOWN)}

static func _rate(w, kind: String, tool: int) -> float:
	var ev := GatherDB.evaluate(kind, tool, w.ranks.get(GameData.Field.GATHERER, 0), w.field_mult(GameData.Field.GATHERER))
	return 0.0 if ev.eff < GatherDB.MIN_EFF else float(ev.eff) / float(ev.seconds)

static func _grade(g, w, tool: int) -> int:
	var i: int = g.workers.find(w)
	if i < 0 or i >= 2 or tool not in [I.PICKAXE,I.ADV_PICK]: return 1
	return 3 if g.get_meta("jade_valley", {}).get("tip", false) else 2

static func strikes(grade: int, tool: int=-1) -> int:
	# Mirrors roam/forage.hit, fresh vein without a wildlife assistant.
	var site: Array = load("res://scenes/roam/forage.gd").TYPES.vein
	var hp: int = site[2]
	if tool==I.ADV_PICK and grade>=2:
		return ceili(hp/3.0) if grade==3 else 1+ceili(maxi(0,hp-3)/2.0)
	if grade == 3: return ceili(hp * 0.5)
	if grade == 2: return maxi(1, hp - 1)
	return hp

static func _weapon_mult(item: int) -> float:
	if item == I.SIMPLE_SPEAR: return GameData.SIMPLE_WEAPON_MULT
	if item == I.RIFLE: return GameData.RIFLE_WEAPON_MULT
	return 1.0

static func _haul(item: int) -> int:
	if item == I.HAUL_FRAME: return GameData.HAUL_FRAME_LIMIT
	if item == I.HANDCART: return GameData.HANDCART_LIMIT
	return GatherDB.CARRY_MAX

static func preview(g, w, item: int) -> Dictionary:
	var old := equipped(w, item)
	var rows: Array = []
	var tip := ""
	if item in GameData.TOOL_ITEMS:
		if GatherDB.slot_of_tool(item) == "mine":
			if g.workers.find(w) in [0,1] and g.get_meta("quarry_winch_trial", false):
				var before := _grade(g,w,old)
				var after := _grade(g,w,item)
				rows.append(metric("谷の鉄・打数", strikes(before,old), strikes(after,item), true))
				if after >= 2: tip = "硬い鉄と晶柱を掘れる" + ("。深層晶柱にも届く。" if after == 3 else "。")
				elif before >= 2: tip = "交換すると谷の硬い鉄と晶柱は掘れません。"
				else: tip = "谷の硬い鉄と晶柱には鉄製ピッケルが必要です。"
				tip += "打数は1人分。岩場の速さは体調で変化。"
			elif g.get_meta("quarry_winch_trial",false):
				tip = "谷の探索に出る仲間を選ぶと、鉱石を掘る回数も比べられます。"
			rows.append(metric("岩場・個/秒", _rate(w, "rock", old), _rate(w, "rock", item)))
		else:
			rows.append(metric("枯木・個/秒", _rate(w, "tree", old), _rate(w, "tree", item)))
			tip = "伐採の速さは体調で変化。谷の立ち木の打数は変わりません。"
	elif item in GameData.WEAPON_ITEMS:
		rows.append(metric("迎撃の倍率", w.weapon_mult(), _weapon_mult(item)))
		rows.append(metric("射程", w.weapon_range(), GameData.RIFLE_ATTACK_RANGE if item == I.RIFLE else GameData.MELEE_ATTACK_RANGE))
		tip = "舟を守るときの性能。狩りの強さは変わりません。"
	elif item in GameData.SUPPORT_ITEMS:
		rows.append(metric("運べる数", w.carry_limit(), _haul(item)))
		rows.append(metric("8個の便数", ceili(8.0 / w.carry_limit()), ceili(8.0 / _haul(item)), true))
		tip = "倉庫と作業場の間で、次の便から有効。"
	if CargoDB.bay_of(item) >= 0:
		rows.append(metric("装備の重さ", 0 if old < 0 else CargoDB.size_of(old), CargoDB.size_of(item), true))
	return {"current":"なし" if old < 0 else ItemDB.name_of(old), "candidate":ItemDB.name_of(item), "rows":rows, "tip":tip}

static func armor(g) -> Dictionary:
	var current: Dictionary = g.base.vehicle_loadout
	var after := current.duplicate()
	var locked:bool = current.armor not in ["none","plate"]
	if not locked: after.armor = "plate"
	var a := VehicleLoadout.selected(current, "armor")
	var b := VehicleLoadout.selected(after, "armor")
	if locked:
		return {"current":a.name, "candidate":"装着済み", "rows":[
			metric("舟の防御", VehicleLoadout.defense(current), VehicleLoadout.defense(current)),
			metric("板の重さ", a.weight, a.weight, true)],
			"tip":"今の装甲は固定です。鉄板装甲に交換できません。"}
	return {"current":a.name, "candidate":"鉄板装甲", "rows":[
		metric("舟の防御", VehicleLoadout.defense(current), VehicleLoadout.defense(after)),
		metric("板の重さ", a.weight, b.weight, true)],
		"tip":"装着中です。" if current.armor == "plate" else "倉庫に届いたら改造画面で確認。装着時にキットを1つ使います。"}

static func furnace() -> Dictionary:
	var single := GameData.recipe_by_id("smelt")
	var batch := GameData.recipe_by_id("smelt_batch")
	var runs := float(batch.n) / float(single.n)
	return {"current":"通常精錬", "candidate":"まとめ精錬", "rows":[
		metric("加工の秒数", runs * single.time, batch.time, true),
		metric("必要な燃料", runs * single.tank_fuel, batch.tank_fuel, true)],
		"tip":"同じ鉄%d個を作るなら、炉を強化して一度に溶かすとお得です。" % batch.n}

static func reason(g, w, item: int) -> String:
	if equipped(w, item) == item: return "装備中"
	if item in GameData.SUPPORT_ITEMS: return g.work_support_swap_reason(w, item)
	if item in GameData.WEAPON_ITEMS:
		if w.weapon >= 0: return "仲間の画面で武器を外してから装備できます。"
		return g.weapon_change_reason(w,true,item)
	var manual: String = g.detail.manual_tool_reason(w)
	return manual if manual else g.tool_equip_reason(w,item)

static func equip(g, w, item: int) -> String:
	var why := reason(g,w,item)
	if why: return why
	var ok := false
	if item in GameData.SUPPORT_ITEMS: ok = g.swap_work_support(w,item).ok
	elif item in GameData.WEAPON_ITEMS: ok = g.equip_weapon(w,item)
	else: ok = g.equip_tool(w,item)
	if not ok: return "装備を変えられません。倉庫と仲間の状態を確認してください。"
	return "%sが%sを装備しました。" % [w.char_name, ItemDB.name_of(item)]

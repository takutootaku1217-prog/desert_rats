extends RefCounted
## Display-only projections. Never fit a temporary part and never open an
## armor transaction while looking at the plates. Keep the original API for
## payment and stale-preview checks.
const Compare := preload("res://ui/craftdesk/comparison.gd")
const Kit := GameData.Item.ARMOR_PLATE_KIT
const Winch := GameData.Item.RECOVERY_WINCH
const Repair := GameData.Item.REPAIR_KIT
const SLOTS := ["chassis","drive","power","primary","secondary"]
const NAMES := ["車体","足回り","動力","主砲","補助砲"]

static func name_of(slot: String, id: String) -> String:
	# The original data prefixes the part with the category on some rows.
	return str(VehicleLoadout.part(slot,id).get("name","未装備")).split("：")[-1]

static func choices(slot: String) -> Array[String]:
	# VehicleLoadout.part accepts the initial medium frame and empty drives although
	# the prototypes list omits them. Let the user get back to the starting rig.
	var items: Array[String] = []
	if slot == "chassis": items.append("medium")
	if slot in ["drive","power"]: items.append("none")
	for candidate in VehicleLoadout.PARTS[slot]:
		items.append(str(candidate.id))
	return items

static func load_info(g) -> Dictionary:
	var st = g.storage
	var weight: int = st.current_weight()
	var cap: int = st.max_weight()
	var held: int = st.processing_reserve() + st.set_weight(g.gather_room())
	return {"weight":weight, "max":cap, "held":held, "free":cap-weight-held,
			"parts":g.base.vehicle_equipment_weight()}

static func _hit(g, before: Dictionary, after: Dictionary) -> Dictionary:
	var damage: float = g.vehicle_test_enemy_damage()
	return Compare.metric("一撃 %.0f の被害" % damage,
		maxf(0, damage - VehicleLoadout.defense(before)),maxf(0, damage - VehicleLoadout.defense(after)),true)

static func armor(g, cargo: Dictionary) -> Dictionary:
	var state: Dictionary = g.base.vehicle_loadout
	var before := VehicleLoadout.selected(state,"armor")
	var after := state.duplicate()
	var current: String = state.armor
	var fitted := current != "none"
	after.armor = current if fitted else "plate"
	var target := VehicleLoadout.selected(after,"armor")
	var stats: Array = [
		Compare.metric("舟の防御",VehicleLoadout.defense(state),VehicleLoadout.defense(after)),
		_hit(g,state,after),Compare.metric("装甲の重さ",before.weight,target.weight,true)]
	var cost := GameData.recipe_by_id("armor_plate_kit")
	var materials := "作業台 Lv.2　鉄 %d ＋ 皮 %d" % [cost["in"][GameData.Item.IRON],cost["in"][GameData.Item.HIDE]]
	var q: Dictionary = g.base._armor_comparison("plate")
	var status := "鉄板装甲キット　倉庫 %d 個　使える数 %d 個" % [q.stock,q.available]
	var note := "装着時に倉庫のキットを1個使います。"
	if fitted:
		note = "装着済み。今の装甲は取り外し・交換ができません。"
		status = "左右の防御に適用中。装着では耐久や燃料は回復しません。"
		materials = "装甲は固定性能です。"
	elif q.available < 1:
		note = "倉庫のキットは予約中です。運搬の予定を確認しよう。" if q.stock > 0 else "キットを作り、仲間が倉庫に運ぶと装着できます。"
	elif not q.ok:
		note = q.reason
	# An absent kit is not a free 20-unit capacity increase. Only quote a
	# conversion of existing stock; crafting a missing kit is a separate job.
	if not fitted and q.stock > 0:
		stats.append(Compare.metric("総積載",q.before_weight,q.used,true))
		stats.append(Compare.metric("予約後の空き",cargo.free,q.left))
		materials += "　／　キットの重さ %d を装甲に移す" % g.storage.item_weight(Kit)
	return {"title":name_of("armor",target.id), "from":name_of("armor",current),
			"to":name_of("armor",target.id),"stats":stats,"materials":materials,
			"status":status,"note":note,"ok":bool(q.ok),"fitted":fitted}

static func trailer(g, cargo: Dictionary) -> Dictionary:
	var state: Dictionary = g.base.vehicle_loadout
	var location: String = g.town.winch_location()
	var towing := VehicleLoadout.towing(state)
	var attached := state.duplicate()
	attached.recovery_winch = true
	attached.trailer_coupled = not towing
	var gain := VehicleLoadout.capacity(attached) - VehicleLoadout.capacity(state)
	# The trailer reserve includes the winch. For an unequipped winch the
	# cost of acquiring it is a separate market transaction.
	var winch_weight := CargoDB.size_of(Winch)
	var after_used: int = cargo.weight + (winch_weight if towing else (-winch_weight if location in ["warehouse","equipped"] else 0))
	# Equal load conditions before any purchases: what fits on an
	# otherwise empty vessel with this chassis and fixed external equipment.
	var empty_now: int = cargo.max - cargo.parts
	var empty_next: int = cargo.max + gain - VehicleLoadout.equipment_weight(attached)
	var unit := float(CargoDB.size_of(GameData.Item.IRON_ORE))
	var stats: Array = [Compare.metric("積める上限",cargo.max,cargo.max+gain),
			Compare.metric("外装を引いた上限",empty_now,empty_next),
			Compare.metric("鉄鉱石だけなら（個）",floori(empty_now/unit),floori(empty_next/unit))]
	if location in ["warehouse","equipped"]:
		stats.append(Compare.metric("総積載",cargo.weight,after_used,true))
		stats.append(Compare.metric("予約後の空き",cargo.free,cargo.max+gain-after_used-cargo.held))
	var ore: int = g.town.available(GameData.Item.IRON_ORE)
	var note := "はじまりの街で回収ウインチを買い、舟に付けよう。"
	var summary := "使える鉄鉱石 %d / %d 個　　所持金 %d / %d Cr" % [ore, TownDB.WINCH_ORE, g.town.credits, TownDB.WINCH_PRICE]
	var label := "回収ウインチを用意"
	match location:
		"equipped":
			label = "荷台をけん引中" if towing else "回収ウインチを装備中"
			summary = "荷台は街の市場で切り離せます。" if towing else "古い採石場で車輪つきの荷台をつなげます。"
			note = "つなぐとウインチの重さ %d が荷台に含まれます。" % winch_weight
			if towing:
				var surplus: int = after_used+cargo.held-cargo.max-gain
				note = "外すには荷物を先に %d 減らしてください。" % surplus if surplus>0 else "外すとウインチの重さ %d が舟に戻ります。" % winch_weight
		"warehouse":
			label = "回収ウインチは倉庫にあります"
			summary = "街の市場で装備して、古い採石場で荷台とつなぎます。"
			note = "ウインチは予約中です。運搬の予定を確認しよう。" if g.town.available(Winch)<1 else "装備だけでは上限は変わりません。"
		"elsewhere":
			label = "回収ウインチを所持"
			summary = "手元のウインチを倉庫に戻してください。"
			note = "倉庫から舟への取り付けは街の市場でできます。"
	return {"title":label,"from":"いま","to":"外すと" if towing else "つなぐと",
			"stats":stats,"status":summary,"note":note,"materials":"荷台 %d － 荷台とウインチの分 %d ＝ 上限 ＋%d" % [VehicleLoadout.TOW_GROSS,VehicleLoadout.TOW_RESERVE,VehicleLoadout.TOW_GAIN]}

static func service(g) -> Dictionary:
	var pick: int = g.emergency_repair_target()
	var count := AutoCraftGuard.available(g,Repair)
	var owned: int = g.storage.count_of(Repair)
	var stats: Array = []
	var label := "応急修理"
	for key in GameData.Part.values():
		var now: float = g.base.condition(key)
		var part_name: String = GameData.PART_NAMES[key]
		if key == pick:
			label += "　" + part_name
		if g.base.repair_reserved.has(key):
			part_name += "（対応中）"
		var target:=minf(100,now+GameData.REPAIR_AMOUNT) if key==pick else now
		var measure:=Compare.metric(part_name,now,target)
		# Match the yard's boundary rounding. Never sell a repair shown as 100 → 100.
		var yard=preload("res://ui/voyage/levels.gd")
		measure.from=yard.level_text(now) if now<100.0 else "100"
		measure.to=yard.level_text(target) if target<100.0 else "100"
		if target>now and target-now<0.05:
			measure.delta="↑ +"+yard.level_text(target-now)
			measure.color=Compare.UP
		stats.append(measure)
	var note := "修理板1個で最大%.0f回復。上限は100です。" % GameData.REPAIR_AMOUNT
	if pick>=0 and g.base.condition(pick)>99.0:
		note="残りの傷は1未満です。直すと修理板を1個使います。"
	if pick < 0:
		note = "仲間が修理中です。" if not g.base.repair_reserved.is_empty() else "すべての部位が正常です。"
	elif count < 1:
		note = "修理板はすべて予約中です。仲間を待つか、追加で作ろう。" if owned>0 else "修理板がありません。作るか、街の整備ヤードへ。"
	return {"title":label,"from":"いま","to":"修理すると","stats":stats,"note":note,
			"materials":"修理板　倉庫 %d 個　　予約 %d 個　　使える数 %d 個" % [owned,owned-count,count],"ok":count>0 and pick>=0,"target":pick,
			"status":"仲間が対応中の部位を除き、いちばん傷んだ場所を直します。"}

static func prototype(g, cargo: Dictionary, slot: String, id: String) -> Dictionary:
	var state: Dictionary = g.base.vehicle_loadout
	var after := state.duplicate()
	after[slot] = id
	var candidate := VehicleLoadout.selected(after,slot)
	var part := VehicleLoadout.selected(state,slot)
	var report: Dictionary = g.base.preview_loadout(slot,id)
	var free: int = report.left
	var stats: Array = []
	var note := "試作部品は材料を使いません。"
	match slot:
		"chassis":
			note="大型は3階建ての試作車。外観と舟内の操作が変わります。" if id!="medium" else "中型は6部屋。部屋を押して仕事や休憩を頼めます。"
			stats.append(Compare.metric("積める上限",cargo.max,VehicleLoadout.capacity(after)+g.storage.capacity_bonus))
			stats.append(Compare.metric("舟の防御",VehicleLoadout.defense(state),VehicleLoadout.defense(after)))
			stats.append(_hit(g,state,after))
		"drive","power":
			stats.append(Compare.metric("最高速度の設定",VehicleLoadout.speed_limit(state),VehicleLoadout.speed_limit(after)))
			stats.append(Compare.metric("燃料消費（％）",100*VehicleLoadout.fuel_mult(state),100*VehicleLoadout.fuel_mult(after),true))
			note = "実際の速度は指示や道、故障でも変わります。"
			if g.base.condition(GameData.Part.DRIVE) < GameData.PART_BAD:
				# Every available drive exceeds the wear-based ceiling.
				var cap: float = g.base.speed_limit()
				stats.append(Compare.metric("故障中の上限",cap,minf(cap,VehicleLoadout.speed_limit(after))))
				note = "走行装置を直すまで、設定どおりの速度は出ません。"
		_:
			stats.append(Compare.metric("一発の威力",part.damage,candidate.damage))
			stats.append(Compare.metric("使う弾の数",part.ammo,candidate.ammo,true))
	stats.append(Compare.metric("部品の重さ",part.weight,candidate.weight,true))
	stats.append(Compare.metric("予約後の空き",cargo.free,free))
	var equipped: bool = state[slot] == id
	var ok: bool = not equipped and (int(report.left) >= 0 or state.get("prototype_unlimited",false))
	if equipped:
		note = "今選んでいる部品です。"
	elif slot=="chassis" and id=="medium" and upper_in_use(g):
		ok = false
		note = "3階を使っています。仲間が下りた後に変更できます。"
	elif not ok:
		note = "予約分を含めて %d 超えます。荷物を減らしてください。" % -report.left
	elif free < 0:
		note = "試作で積載制限を解除中です。通常の上限を %d 超えます。" % -free
	var mats: PackedStringArray = []
	for item in candidate.materials:
		mats.append(("鉄" if item=="iron" else "皮")+str(candidate.materials[item]))
	var material := "参考材料　%s　 ／　消費なし" % "・".join(mats) if not mats.is_empty() else "消費なし"
	return {"from":name_of(slot,part.id),"to":name_of(slot,id),"stats":stats,
			"note":note,"ok":ok,"equipped":equipped,"materials":material,
			"status":"%s → %s" % [name_of(slot,part.id),name_of(slot,id)]}

## The three-storey combat kit sends crew to a special third-floor waypoint.
## Collapsing the deck before they return strands that route at an invalid Y.
static func upper_in_use(g) -> bool:
	for w in g.workers:
		if w.prototype_walk_target != null or w.floor_i>2:
			return true
		if w._climb_dest!=null and w._climb_floor>2:
			return true
	return false

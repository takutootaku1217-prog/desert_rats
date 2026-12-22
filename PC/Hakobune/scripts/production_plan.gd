class_name ProductionPlan
extends RefCounted
const FURNACE_DISPATCH_FUEL := 25.0

static func defaults() -> Dictionary:
	return {GameData.Item.FOOD:{"enabled":true,"target":12},GameData.Item.FUEL:{"enabled":true,"target":8},GameData.Item.REPAIR_KIT:{"enabled":true,"target":6}}

static func urgent(g, item:int) -> bool:
	if item==GameData.Item.FOOD: return g.hungry and g.storage.count_of(item)==0
	if item==GameData.Item.FUEL: return g.base.fuel<30.0 and g.storage.count_of(item)==0
	return item==GameData.Item.REPAIR_KIT and g.base.has_critical_part() and g.storage.count_of(item)==0

static func rank(g,r:Dictionary) -> int:
	if urgent(g,r.out): return 3
	return 2 if r.get("manual",false) or r.has("build") or r.get("build_request",false) else 1

static func ready(g,r:Dictionary) -> bool:
	return not r.is_empty() and CraftDB.recipe_lock(str(r.get("id", "")), g).is_empty() and g.has_facility(GameData.recipe_station(r)) and AutoCraftGuard.allows(g,r) and g.storage.transform_limit(r)>0 and (r.tank_fuel<=0.0 or g.base.fuel>=FURNACE_DISPATCH_FUEL)

static func finished(g,item:int) -> int:
	var n:int=g.storage.count_of(item)+g.workshop_count(item)
	for w in g.workers:
		if w.carrying==item and w.ai.state not in [CharacterAI.State.HAUL_TAKE,CharacterAI.State.HAUL_MOVE]: n+=w.carry_n
	return n

static func future(g,item:int) -> int:
	var n:int=g.processor.pending_of(item)
	for q in g.craft_queue:
		var r:=GameData.recipe_by_id(q.id)
		if r.out==item:n+=int(q.n)*int(r.n)
	return n

## 待ち注文の次の1回分を通常補充から保護する。物理予約ではなく再計算する。
## 他の明示注文・緊急維持には適用しないため、精錬や初期道具を相互に塞がない。
## The quarry market may ask for every explicitly ordered unit before selling
## materials. The voyage uses the same figure before ordinary refill.
static func held_for_orders(g, all_units := false) -> Dictionary:
	var needed := requested_inputs(g, all_units)
	for it in needed: needed[it] = maxi(0, int(needed[it]) - g.workshop_available(it))
	return needed

static func requested_inputs(g, all_units := false) -> Dictionary:
	var needed:Dictionary={}
	var seen:Dictionary={}
	for q in g.production_orders:
		if not all_units and seen.has(q.id):continue
		seen[q.id]=true
		var r:=GameData.recipe_by_id(q.id)
		var units := int(q.n) if all_units else 1
		for it in r["in"]:needed[it]=int(needed.get(it,0))+int(r["in"][it])*units
	if g.build_queue.is_empty():
		return needed
	if all_units:
		_add_build_inputs(g,needed)
		return needed
	# Keep the automatic refill scheduler's next-batch policy unchanged.
	for id in g.build_queue:
		var packed:=FacilityDB.packed_item_of(id)
		if packed>=0 and g.packed_in_transit(packed)>0:continue
		for it in g.build_cost(id):needed[it]=int(needed.get(it,0))+int(g.build_cost(id)[it])
	return needed

## 設置待ち2台に対して、完成品や製作中の1台を二度使わない。
## 設置を引き受けた仲間の分はすでに build_queue から外れている。
static func _add_build_inputs(g, needed:Dictionary) -> void:
	var pending := {}
	for id in g.build_queue:
		pending[id] = int(pending.get(id,0)) + 1
	for id in pending:
		var count := int(pending[id])
		var packed := FacilityDB.packed_item_of(id)
		if packed >= 0:
			# 工房棚の空き分は held_for_orders が最後に一度だけ引く。
			var shelf: int = g.workshop_available(packed)
			var coming: int = g.packed_in_transit(packed) - shelf + g._queued_transfer(packed,"to_workshop")
			for w in g.workers:
				if w.ai.state == CharacterAI.State.HAUL_MOVE and w.carrying == packed:
					coming -= w.carry_n
			count = maxi(0,count-coming)
			var ready_packs := mini(count, AutoCraftGuard.available(g,packed) + shelf)
			if ready_packs > 0:
				needed[packed] = int(needed.get(packed,0)) + ready_packs
				count -= ready_packs
		if count == 0: continue
		var cost: Dictionary = FacilityDB.def(id)["cost"]
		for it in cost:
			needed[it] = int(needed.get(it,0)) + int(cost[it]) * count

## The normal voyage also leaves accepted town goods and expedition
## tools alone. This is a query, not a second inventory reservation.
## Urgent life-support orders still use the original emergency rule.
static func spare_stock(g,item:int,claimant=null) -> int:
	if g.get_meta("quarry_winch_trial",false) and g.quarry_town_loop!=null:
		var free:int=g.quarry_town_loop.stock_for_recipe(item,claimant).sellable
		if g.town.supply=="accepted" and g.town.supply_item==item:
			free-=int(g.town.supply_count)
		return maxi(0,free)
	return maxi(0,AutoCraftGuard.available(g,item,claimant)-int(held_for_orders(g).get(item,0)))

static func spares_orders(g,r:Dictionary,claimant=null) -> bool:
	for it in r["in"]:
		if spare_stock(g,it,claimant)<int(r["in"][it]):return false
	return true

## Orders in production_orders do not enter the processor until someone
## claims them. They then move out of this list instead of counting twice.
## A held order may cover the player's target but must not starve the crew.
static func promised(g,item:int,paused_only:=false) -> int:
	if not g.get_meta("quarry_winch_trial",false) or urgent(g,item):return 0
	var n:=0
	for q in g.production_orders:
		if paused_only and not q.get("paused",false):continue
		var recipe:=GameData.recipe_by_id(q.id)
		if recipe.out==item:n+=int(q.n)*int(recipe.n)
	return n

static func reserve_reason(g,r:Dictionary) -> String:
	if g.get_meta("quarry_winch_trial",false) and g.quarry_town_loop!=null:
		for it in r["in"]:
			var required:=int(r["in"][it])
			if spare_stock(g,it)>=required:continue
			var stock:Dictionary=g.quarry_town_loop.stock_for_recipe(it)
			if g.town.supply=="accepted" and g.town.supply_item==it and stock.sellable>=required:
				return "街の依頼に渡す%sを残しています。"%ItemDB.name_of(it)
			if stock.held>0 and it in [GameData.Item.WOOD,GameData.Item.STONE]:
				return "石のピッケル用に%sを残しています。"%ItemDB.name_of(it)
	return "注文の材料を残しています。"

static func refill_recipes() -> Array:
	# 消耗品間の既存順は維持。同じ修理板だけ石・皮骨を鉄より先に試す。
	var recipes:Array=[]
	for r in GameData.RECIPES:
		if r.out!=GameData.Item.REPAIR_KIT:recipes.append(r)
	for id in ["repair_stone","repair_hide","repair_iron"]:recipes.append(GameData.recipe_by_id(id))
	return recipes

static func refill(g, emergency_only:bool) -> Dictionary:
	for r in refill_recipes():
		if not g.refill_settings.has(r.out): continue
		var setting:Dictionary=g.refill_settings[r.out]
		if not setting.enabled or setting.target<=0: continue
		if emergency_only and not urgent(g,r.out): continue
		var have:int=finished(g,r.out)+future(g,r.out)+promised(g,r.out)
		if have>=int(setting.target) or not ready(g,r): continue
		if not urgent(g,r.out) and not spares_orders(g,r):continue
		var unit:Dictionary=r.duplicate(true)
		unit["automatic"]=true
		return unit
	return {}

static func valid(d, allow_workshop_batch := false) -> bool:
	if not d is Dictionary or not d.get("orders",[]) is Array or not d.get("refill",{}) is Dictionary or not d.get("goals",{}) is Dictionary:return false
	for q in d.get("orders",[]):
		if q is Dictionary and not q.get("paused", false) is bool: return false
		if q is Dictionary and q.get("id") == "smelt_batch" and not allow_workshop_batch: return false
		if not q is Dictionary or not q.get("id") is String or GameData.recipe_by_id(q.id).is_empty() or not q.get("n") is int or q.n<=0 or q.n>999 or not q.get("batch") is bool:return false
	for it in d.get("refill",{}):
		var s=d.refill[it]
		if not defaults().has(it) or not s is Dictionary or not s.get("enabled") is bool or not s.get("target") is int or s.target<0 or s.target>999:return false
	for it in d.get("goals",{}):
		if not it is int or not GameData.ITEM_NAMES.has(it) or not d.goals[it] is int or d.goals[it]<=0 or d.goals[it]>999:return false
	return true

static func legacy_settings(priorities: Dictionary) -> Dictionary:
	var result:=defaults()
	for it in result:
		result[it].enabled=GameData.RECIPES.any(func(r):return r.out==it and int(priorities.get(r.id,0))>0)
	return result

static func order_reason(g,r:Dictionary) -> String:
	var station:=GameData.recipe_station(r)
	if not g.has_facility(station):return FacilityDB.name_of(station)+"が必要"
	if not AutoCraftGuard.allows(g,r):return "素材不足"
	if g.storage.transform_limit(r)<=0:return "積載満杯"
	if r.tank_fuel>0.0 and g.base.fuel<25.0:return "加工用燃料不足"
	var emergency:=refill(g,true)
	if not emergency.is_empty():return "緊急"+ItemDB.name_of(emergency.out)+"を優先中"
	if g.processor.free_slots()<=0:return "加工枠待ち"
	return "搬入待ち"

## 全候補を説明する。自動で道具注文や地域移動は行わない。
static func refill_reason(g,item:int) -> String:
	if not g.refill_settings.has(item):return "補充OFF"
	var setting:Dictionary=g.refill_settings[item]
	if not setting.enabled:return "補充OFF"
	if setting.target<=0:return "目標数が0です"
	if finished(g,item)+future(g,item)+promised(g,item)>=int(setting.target):
		if g.storage.count_of(item)>=setting.target:return "目標達成"
		if promised(g,item,true)>0:return "保留した注文を待っています"
		if promised(g,item)>0:return "注文済み"
		if future(g,item)>0:return "補充中"
		if g.workshop_count(item)>0:return "作業台にあります"
		return "仲間が持っています"
	var reasons:PackedStringArray=[]
	for r in refill_recipes():
		if r.out!=item:continue
		if ready(g,r):
			if not urgent(g,item) and not spares_orders(g,r):reasons.append(r.name+"："+reserve_reason(g,r))
			else:return r.name+"：搬入・加工枠待ち（緊急維持→注文→通常補充の順）"
		else:
			var missing:PackedStringArray=[]
			for it in r["in"]:
				var n:=maxi(0,int(r["in"][it])-AutoCraftGuard.available(g,it))
				if n>0:missing.append("%s%d"%[ItemDB.name_of(it),n])
			reasons.append(r.name+"："+("不足 "+"・".join(missing) if not missing.is_empty() else order_reason(g,r)))
	if item==GameData.Item.REPAIR_KIT:
		reasons.append("石には木製採掘具以上、鉄鉱石（鉱床）にはピッケル（石のピッケル以上）が必要。Fの道具で注文できます。鉄は精錬注文。地域移動・道具製作は任意です")
	return " / ".join(reasons)


## Only pending units are adjustable. Do not detach a worker who is already
## carrying a load or rewrite the shared processor slots. IDs, port & batch
## flags stay on their original dictionaries across priority changes.
static func pending_count(g, id := "", paused_only := false) -> int:
	var count := 0
	for queue in [g.craft_queue, g.production_orders]:
		for q in queue:
			if id and q.id != id: continue
			if paused_only and not q.get("paused",false): continue
			count += int(q.n)
	return count

static func manage_pending(g, id: String, action: String) -> int:
	if action not in ["pause","resume","first"]: return 0
	var count := 0
	for queue in [g.craft_queue, g.production_orders]:
		var first: Array = []
		var rest: Array = []
		for q in queue:
			if q.id != id:
				rest.append(q)
				continue
			if action == "pause":
				q["paused"] = true
			else:
				q.erase("paused")
			first.append(q)
			count += int(q.n)
		if action == "first" and not first.is_empty():
			queue.assign(first + rest)
	return count

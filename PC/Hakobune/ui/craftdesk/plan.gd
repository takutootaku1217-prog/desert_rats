extends RefCounted
## Read-only projections from warehouse, crew, processor and road state.
const I := GameData.Item
const Job := GameData.Job
const State := CharacterAI.State

static func material(g, item: int, planned = null) -> Dictionary:
	var warehouse: int = g.storage.count_of(item)
	var bench: int = g.workshop_count(item)
	var held := warehouse - AutoCraftGuard.available(g,item)
	var fixed: int = held + bench - g.workshop_available(item)
	var available: int = g.procurement_available(item)
	var claims := int((ProductionPlan.requested_inputs(g,true) if planned == null else planned).get(item,0))
	return {"warehouse":warehouse, "bench":bench, "reserved":fixed, "available":available,
		"pending":claims, "unpromised":maxi(0, available - claims)}

## Existing orders in the bench queue have their ingredients physically
## reserved. Add back only this recipe's share for its own supply card.
## procurement_available already excludes the rest of the bench holds.
static func order_material(g, e: Dictionary, item: int, runs: int) -> Dictionary:
	var per := int(e["in"][item])
	var on_bench := 0
	for q in g.craft_queue:
		if q.id == e.id: on_bench += int(q.n) * per
	var committed := mini(on_bench, g.workshop_count(item) - g.workshop_available(item))
	var have: int = g.procurement_available(item) + committed
	var need := per * runs
	return {"item":item,"need":need,"have":have,"ok":have>=need}

## Installations already assigned to a carrier are excluded by available().
## Only unclaimed requests in build_queue still need a share of this shelf.
static func ready_packs(g, id: String) -> int:
	var pack := FacilityDB.packed_item_of(id)
	if pack < 0: return 0
	return maxi(0,AutoCraftGuard.available(g,pack) - g.build_queue.count(id))

## Project a single additional installation. Do not promise the same kit
## twice, or make the player craft one while a spare is already on its way.
static func project_build(g, e: Dictionary, ev: Dictionary) -> void:
	if ev.state not in ["ok","short"]: return
	var pack := FacilityDB.packed_item_of(e.id)
	var prior: int = g.build_queue.count(e.id)
	var earlier := prior
	var ready := ready_packs(g,e.id)
	ev.rows = []
	ev.missing = {}
	ev.state = "ok"
	if ready:
		ev.rows.append({"item":pack,"need":1,"have":ready,"ok":true})
		return
	if pack >= 0:
		var held: int = g._queued_transfer(pack,"to_workshop")
		var shelf: int = AutoCraftGuard.available(g,pack) + held
		var future: int = g.packed_in_transit(pack)
		for w in g.workers:
			if w.ai.state == State.HAUL_MOVE and w.carrying == pack:
				future -= w.carry_n
		if shelf + future > prior:
			ev.state = "short"
			ev.rows.append({"item":pack,"need":1,"have":0,"ok":false,"waiting":true})
			if shelf > prior:
				ev.pack_wait = "完成品は予約中です。「持ち物」で運ぶ予定を確認しよう。"
			elif g.workshop_available(pack) > 0:
				ev.pack_wait = "設置を頼むと、仲間が作業場から倉庫に戻して使います。"
			else:
				ev.pack_wait = "完成品を準備中です。倉庫に届くまで待とう。"
			return
		earlier = prior - shelf - future
	for item in e["in"]:
		var need := int(e["in"][item])
		var free := AutoCraftGuard.available(g,item) - earlier * need
		ev.rows.append({"item":item,"need":need,"have":maxi(0,free),"ok":free>=need,"shortfall":maxi(0,need-free)})
		if free < need:
			ev.missing[item] = need - free
			ev.state = "short"

## The warehouse queue expresses intent. Its inputs are not locked until
## pickup. Leave those inputs for earlier orders when the player uses 全部.
static func spare_batches(g, e: Dictionary, limit: int, planned = null) -> int:
	if limit <= 0 or e.kind != "recipe": return 0
	for it in e["in"]:
		var stock := material(g,it,planned)
		limit = mini(limit,floori(float(stock.unpromised) / int(e["in"][it])))
	return limit

## Show what a *new* order can use. The engine has already excluded workshop
## holds and assigned hauls. Only subtract outstanding warehouse plans here.
## Leave the physical limit and CraftDB untouched for the real request.
static func project_extra(e: Dictionary, ev: Dictionary, planned: Dictionary) -> void:
	if e.kind != "recipe" or e.id == "thorn_creel": return
	for row in ev.rows:
		var promised := int(planned.get(row.item,0))
		if promised <= 0: continue
		ev.extra = true
		var free := int(row.have) - promised
		row.have = maxi(0, free)
		row.ok = free >= int(row.need)
		row.shortfall = maxi(0, int(row.need) - free)
		if not row.ok and ev.state == "ok": ev.state = "short"

## A single basket travels between the workroom and ship stores. The
## transport state is not a new order and pausing never means waiting.
static func basket_status(g) -> String:
	var state_:String=g.creel_status()
	if state_=="注文済み" and ProductionPlan.pending_count(g,"thorn_creel",true)>0: return "保留中"
	return state_

## A blocked basket takes priority over *other* optional trips only if
## the player has set resources aside, or a completed one needs attention.
static func basket_issue(g, shipping:String) -> String:
	if shipping in ["保留中","作業場","運搬中"]: return shipping
	if not shipping.is_empty():return ""
	var recipe:=GameData.recipe_by_id("thorn_creel")
	for item in recipe["in"]:
		if g.procurement_available(item)<recipe["in"][item]:return ""
	var result:=CraftDB.evaluate(CraftDB.entry_of("thorn_creel",g),g,1,true)
	if result.state=="locked":return "作業台なし"
	if result.state=="blocked":return "満載"
	return ""

static func basket_hint(state_:String) -> String:
	match state_:
		"保留中": return "籠は保留中です。注文の一覧で「再開」を押そう"
		"作業台なし": return "籠を編むには作業台が必要。製作の「建設・強化」で作業台を頼もう"
		"満載": return "籠を置く場所が足りません。街で荷物を売ろう"
		"作業場": return "持ち物の「作業場」で棘よけ籠を選び、倉庫へ戻そう"
		"運搬中": return "すでにある籠を運んでいます。森へ行く前に舟の倉庫へ"
		"入庫済み": return "次に森に行くと、巨樹のうろに入れます"
		"注文済み": return "仲間が編んで運びます。倉庫に届くまで待とう"
	return ""

## Both the build catalog and the order desk quote one additional job.
## All progress, including a unique creel already en route, belongs to
## the same game snapshot. Do not reserve anything on inspection.
static func display(game,e:Dictionary,qty:int,planned:Dictionary,busy:bool,modern:=true) -> Dictionary:
	var ev:Dictionary=CraftDB.evaluate(e,game,qty,true)
	if modern:
		if e.kind == "build": project_build(game,e,ev)
		else: project_extra(e,ev,planned)
	ev.caption=ItemWidgets.state_text(ev.state)
	if ev.has("pack_wait"): ev.caption = "倉庫待ち"
	if modern and e.kind == "recipe" and e.id != "thorn_creel" and ev.state in ["ok","short"]:
		if busy or ev.get("extra",false):
			ev.caption = "追加できる" if ev.state == "ok" else "追加は材料待ち"
	if e.id=="thorn_creel":
		var shipping:=basket_status(game)
		if not shipping.is_empty():
			ev.caption=shipping
			ev.state="done" if shipping=="入庫済み" else "queued"
			ev.reason=""
			ev.hint=basket_hint(shipping)

	return ev

static func spare_caption(available: int) -> String:
	return "今ある分で あと%d回" % available if available else "追加には材料が必要"

## Match Main.request_order. The cap applies only to the warehouse queue.
## A whole batch already on the bench can still go straight to craft_queue.
static func order_room(g, e: Dictionary, runs: int) -> int:
	var left := 999
	for q in g.production_orders:
		if q.id == e.id: left -= int(q.n)
	if runs <= left or int(CraftDB.evaluate(e,g,runs).max_qty) >= runs:
		return runs
	return maxi(0,left)

static func stock_hint(e: Dictionary, ev: Dictionary, spare: int) -> String:
	if e.id=="thorn_creel" and ev.state in ["done","queued"]: return ev.hint
	if ev.state == "done": return "すでに使えます。材料を集め直す必要はありません。"
	if ev.state == "queued": return "仲間が準備しています。画面を閉じて待とう。"
	if ev.state == "locked": return str(ev.reason)
	if ev.state == "blocked": return "空きが足りません。回数を減らすか、街で荷物を売ろう。"
	if ev.has("pack_wait"): return "設置を先に頼めます。倉庫で完成品が使えるまで待ちます。"
	if e.kind == "build": return "材料の右の「入手先」を押すと、集め方がわかります。"
	if e.id == "thorn_creel": return "一つあれば全員で使えます。材料をそろえて編もう。"
	if spare < ev.max_qty:
		return "ほかの注文の分を残すと、あと%d回。「全部」を押すとこの回数になります。" % spare if spare else "今ある材料はほかの注文で使う予定です。追加分は材料がそろうまで待ちます。"
	if ev.state == "short":
		return "先に予約できます。材料がそろったら仲間が動きます。「入手先」で集め方を見よう。"
	return "今の材料と空きで最大%d回。基準時間に順番待ちと運ぶ時間は含みません。" % spare

static func market_source(item: int) -> String:
	if item == I.MEAT: return "はじまりの街の市場で買う（1個 %d Cr）" % TownDB.MEAT_PRICE
	if item == I.REPAIR_KIT: return "街の市場で買う（1枚 %d Cr）" % TownDB.BUY[item]
	return ""

static func source(item: int) -> String:
	match item:
		I.WOOD: return "翡翠の谷の木や流木、巨樹の森床の外周"
		I.STONE: return "翡翠の谷の小石や大岩"
		I.IRON_ORE: return "翡翠の谷の赤茶色の岩"
		I.IRON: return "鉄鉱石を舟の加工室で溶かす"
		I.VINE: return "巨樹の森床の外周や翡翠の谷の蔓"
		I.MEAT: return market_source(item) + "か、野生生物から手に入る。"
		I.REPAIR_KIT: return market_source(item) + "か、舟で木材や皮などから作る。"
		I.HIDE, I.BONE, I.FAT, I.CARAPACE: return "野生生物から手に入る。詳しい設定から狩りの場所を確認。"
	var makers: Array = ItemDB.makers_of(item)
	if not makers.is_empty(): return "舟で「%s」を作る" % makers[0].name
	return ItemDB.effect_text(item)

static func eta(g) -> float:
	if g.world.phase != "travel" or g.scroll_speed <= 0.0: return -1.0
	var remaining := distance_to_stop(g)
	return remaining / float(g.scroll_speed) if remaining >= 0.0 else -1.0

# An intermediate junction can wait at zero speed for a hauler. The next
# road still counts towards distance even though we cannot quote an ETA.
static func distance_to_stop(g) -> float:
	var trip = g.world
	if trip.phase not in ["travel","arriving"] or not trip.active or not trip.road: return -1.0
	var left: float = trip.road_length() - trip.progress if trip.direction == 1 else trip.progress
	var last: String = trip.destination
	for target in g.journey.remaining.slice(1):
		if g.journey.confirm_each or last in g.journey.stops: break
		var road := WorldMapDB.road_between(last,target,trip.map_profile)
		if not road: break
		left += trip.road_length(road)
		last = target
	return maxf(0.0,left)

static func worker_names(g, job: int) -> String:
	var crew: PackedStringArray = []
	for w in g.workers:
		if not w.down and not w.away and w.priorities.get(job,0) > 0: crew.append(w.char_name)
	if crew.is_empty(): return "担当なし"
	if crew.size() > 2: return "%s ほか%d人" % [crew[0],crew.size()-1]
	return "・".join(crew)

static func station(g,e: Dictionary) -> String:
	if e.kind == "build": return Rooms.TYPES[FacilityDB.room_of(e.id)].name
	if e.id == "cook" and not g.base.room_slot("mess").is_empty(): return "厨房"
	return "加工室" if e.station == "" else FacilityDB.name_of(e.station)

static func seconds(g,e: Dictionary) -> float:
	if e.kind == "build":
		if ready_packs(g,e.id) > 0: return 0.0
		var recipe: String = FacilityDB.def(e.id).get("pack_recipe","")
		if recipe: return GameData.recipe_by_id(recipe).time
	return e.time

static func lane_summary(g, p) -> String:
	var r: Dictionary = p.current
	if r.is_empty(): return ""
	var done := floori(100.0 * float(p.progress) / maxf(0.01,float(r.time)))
	var prefix := "%s　%d%%　" % [r.name, done]
	if not is_instance_valid(p.worker): return prefix + "作業できる仲間を待っています"
	var rate: float = p.worker.field_mult(r.field)
	if g.base.condition(GameData.Part.MACHINE) < GameData.PART_BAD: rate *= 0.5
	if g.has_meta("voyage_watch"): rate *= g.get_meta("voyage_watch").process_mult(r)
	if rate <= 0: return prefix + "設備の復旧を待っています"
	var eta_seconds := maxf(0.0,(float(r.time) - float(p.progress)) / rate)
	return prefix + "%s　加工あと約%.1f秒" % [p.worker.char_name, eta_seconds]

static func can_cancel(g, id: String) -> bool:
	return cancellable_count(g,id)>0

static func cancellable_count(g, id: String) -> int:
	var count := ProductionPlan.pending_count(g,id)
	for w in g.workers:
		var task: Dictionary = w.ai.haul_recipe
		if w.ai.state == State.HAUL_TAKE and task.get("player_order",false) and task.get("id") == id: count += 1
	for row in g.processor.orders:
		if row.get("manual",false) and row.id == id: count += 1
	return count

static func status(g, id: String) -> String:
	var waiting := ProductionPlan.pending_count(g,id)
	if waiting and waiting == ProductionPlan.pending_count(g,id,true): return "保留中　再開を押すと続きます"
	var r := GameData.recipe_by_id(id)
	if r.is_empty(): return ""
	if waiting == 0:
		for row in g.processor.orders:
			if row.get("manual",false) and row.id == id:
				if g.base.fuel < g.workshop_levels.fuel(row): return "給油を待っています"
				if worker_names(g,Job.PROCESS) == "担当なし": return "作る仲間を決めよう"
				return "材料が届きました。加工待ち"
		return "材料を取りに行くところ"
	for q in g.craft_queue:
		if q.id != id or q.get("paused",false): continue
		if worker_names(g,Job.PROCESS) == "担当なし": return "作る仲間を決めよう"
		if q.get("handoff_port") == "warehouse" and worker_names(g,Job.HAUL) == "担当なし": return "運ぶ仲間を決めよう"
		if g.base.fuel < g.workshop_levels.fuel(r): return "給油を待っています"
		return "作業場に材料あり"
	for it in r["in"]:
		var gap: int = r["in"][it] - g.procurement_available(it)
		if gap <= 0: continue
		var need := "%sがあと%d%s" % [ItemDB.name_of(it),gap,"枚" if it==I.HIDE else "個"]
		for species in GameData.creature_sources_for(it):
			for w in g.workers:
				if w.carrying_species==species and w.carcass_cargo.get(it,0)>0:
					return w.char_name+"が"+ItemDB.name_of(it)+"を持ち帰っています"
				if w.ai.state in [State.HUNT_MOVE,State.HUNT_ATTACK] and is_instance_valid(w.ai.prey) and w.ai.prey.species==species:
					return w.char_name+"が"+str(GameData.CREATURES[species].name)+"を追っています"
			if not g.hunt_allowed(species):continue
			if not g.hunt_has_room(species):return "狩りには倉庫の空きが必要です"
			if worker_names(g,Job.HUNT)=="担当なし":return need+"　仲間に狩りを任せよう"
			return need+"　狩りを頼んでいます"
		return need+"必要"
	if worker_names(g,Job.PROCESS) == "担当なし": return "作る仲間を決めよう"
	if worker_names(g,Job.HAUL) == "担当なし": return "運ぶ仲間を決めよう"
	var why := ProductionPlan.order_reason(g, r)
	return {"素材不足":"材料を1か所に集めています", "積載満杯":"倉庫が満杯　街で売ろう",
		"加工用燃料不足":"先に給油しよう", "加工枠待ち":"別の仕事が終わるまで待機",
		"搬入待ち":"材料の運搬待ち"}.get(why,why)

## HAUL_MOVE carries an entire recipe. The sprite uses one material as a
## visual cue. The accompanying label must include the whole batch.
static func bag_label(w, compact:=false)->String:
	if w.carrying<0:return ""
	var contents:Dictionary={}
	if w.ai.state==State.HAUL_MOVE:
		contents=w.ai.haul_recipe.get("in",{})
	if contents.is_empty():
		contents=w.carry_bonus.duplicate()
		contents[w.carrying]=int(contents.get(w.carrying,0))+int(w.carry_n)
	var pieces:=PackedStringArray()
	var count:=0
	for item in contents:
		count+=int(contents[item])
		pieces.append("%s×%d"%[ItemDB.name_of(item),int(contents[item])])
	var text:="・".join(pieces)
	if compact and text.length()>11:return "荷物%d個"%count
	return text

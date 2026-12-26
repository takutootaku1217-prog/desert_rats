extends RefCounted
## Separate order data from display. Save IDs remain stable even for merged routes.
const I := GameData.Item
const CAT := CraftDB.CATEGORIES
const HAND := GameData.HAND_RECIPES
const SHOP := ["tool_pick","smelt","tool_adv_pick","tool_iron_axe",
	"cook","firewood","tallow","repair_iron",
	"simple_spear","rifle","armor_plate_kit","thorn_creel",
	"haul_frame","handcart","assemble_parts","cast_parts"]
const SHORT := {
	"tool_hammer":"石のピッケル","tool_wood_pick":"木製採掘具","tool_axe":"石の斧","tool_wood_axe":"木製の斧",
	"repair_stone":"修理板・石","repair_hide":"修理板・皮","repair_iron":"修理板・鉄",
	"smelt":"鉄の精錬","cook":"食料","tallow":"燃料・油脂","firewood":"燃料・薪","handcart":"手押し車"
}
const INFO := {
	"tool_hammer":"岩や鉄鉱床を掘る","tool_wood_pick":"石を集めるための最初の道具","tool_axe":"枯れ木から木材を集める",
	"tool_wood_axe":"木だけで作れる簡易的な斧","tool_pick":"硬い露頭を掘る","tool_adv_pick":"硬い露頭をさらに速く掘る",
	"tool_iron_axe":"木材を効率よく集める","smelt":"鉄鉱石を、工具や装甲に使う鉄にする",
	"repair_stone":"石と木材で舟の応急修理に備える","repair_hide":"皮と骨を使う応急修理用の板",
	"repair_iron":"1回で修理板を2枚作る","cook":"仲間の食事を2食分用意する",
	"tallow":"油脂から燃料を2個作る","firewood":"木材を燃料に加工する",
	"simple_spear":"仲間が装備できる近接武器","rifle":"離れた相手を狙える武器",
	"armor_plate_kit":"舟の装甲を取り付けるための部品","thorn_creel":"巨樹の森床で棘のある果実を採る",
	"haul_frame":"背負って一度に多く運べる","handcart":"背負いフレームを荷車に加工する",
	"assemble_parts":"鉄と木材を組み立てる","cast_parts":"鉄鉱石と石を鋳型で加工する"
}
var host
var g

func _init(owner):
	host=owner
	g=owner.game

func entries(tab:int) -> Array:
	if tab==0: return HAND
	if tab==1: return SHOP
	var ids: Array=[g.workshop_levels.next_key("workbench"),g.workshop_levels.next_key("furnace"),"build:parallel_bench"]
	for id in FacilityDB.ids():
		if id not in ["workbench","parallel_bench"]: ids.append("build:"+id)
	return ids

func link(raw:String) -> String:
	match raw:
		"smelt_batch":return "smelt"
		"bed_pack":return "build:bed"
		"storage_box":return "build:cargo_rack"
		"build:workbench","workbench","furnace":return g.workshop_levels.next_key(raw.trim_prefix("build:"))
	if GameData.UPGRADES.has(raw): return g.workshop_levels.next_key(GameData.UPGRADES[raw].upgrade)
	return raw

func category(key:String)->int:
	if key in HAND:return 0
	if key.begins_with("build:") or GameData.UPGRADES.has(key):return 2
	return 1

func title(key:String)->String:
	return SHORT.get(key,g.work_orders.title(key))

func row(key:String,qty:=1) -> Dictionary:
	var build:=key.begins_with("build:")
	var upgrade:=GameData.UPGRADES.has(key)
	var tab:=category(key)
	var local:bool=tab==0 and host.in_field()
	var levels=g.workshop_levels
	var site:=key.trim_prefix("build:") if build else ""
	var r:Dictionary=FacilityDB.recipe_of(site) if build else GameData.recipe_by_id(key)
	var name:=title(key)
	var slot:String=levels.station_for(key) if not build else FacilityDB.def(site).requires
	var need:int=levels.need(key)
	var current:int=levels.level(slot) if slot else 0
	var e:={"key":key,"name":name,"short":name,"icon":r.out,"time":r.time,"desc":INFO.get(key,""),
		"qty":qty,"out":r.n,"max":999,"cost":r["in"],"have":{},"missing":{},"steps":{},
		"status":"ready","lock":false,"wait":false,"complete":false,"jump":"","after_upgrade":false,
		"station":slot,"requirement":"","badge":"","level":need,"hint":"","button":"製作を頼む","site":site}
	if build:
		var d:=FacilityDB.def(site)
		var built:int=g.base.facility_count(site)
		var left:int=d.max-built
		e.max=maxi(1,left-int(g.build_pending(site)))
		e.badge="%d/%d"%[built,d.max]
		e.desc=d.desc
		e.cost=g.build_cost(site)
		e.requirement="建設・設置"
		if e.cost.has(FacilityDB.packed_item_of(site)):e.requirement="完成品を設置"
		elif slot:e.requirement=FacilityDB.name_of(slot)+"　建設・設置"
		e.button="建設を頼む"
		var reason:String=g.build_blocked_reason(site)
		if left<=0:e.complete=true
		elif left<=g.build_pending(site):e.wait=true
		elif reason:
			e.lock=true
			e.hint=reason
			e.jump="rooms" if g.base.room_slot(d.room)=="" else "build:"+slot
	elif upgrade:
		e.max=1
		e.site=slot
		e.badge="Lv.%d"%current
		e.short=levels.NAMES[slot]
		e.name="%s　Lv.%d → %d"%[e.short,current,r.to_level] if current<3 else "%s　Lv.3"%e.short
		e.desc=r.effect
		e.requirement="舟の加工室　強化" if current<3 else "最高レベル"
		e.complete=current>=3
		e.wait=levels.pending(key)
		e.button="強化を頼む"
	elif tab==0:
		e.requirement="手作り　設備不要"
		e.button="手作りする"
		e.time=float(r.time)/maxf(0.01,host.member().field_mult(r.field))
	else:
		e.requirement="%s Lv.%d　必要 Lv.%d"%[levels.NAMES[slot],current,need] if slot else ("厨房・食堂" if key=="cook" else "舟の加工室")
		if key=="smelt":e.requirement="精錬炉 Lv.%d　燃料 %d"%[current,qty*int(levels.fuel(r))]
		if key=="thorn_creel":
			e.max=1
			e.complete=g.storage.count_of(r.out)>0
			e.wait=not e.complete and (g.creel_status()!="" or g.work_orders.pending().has(key))
		if not levels.locked_reason(key).is_empty():
			e.lock=true
			e.hint=levels.locked_reason(key)
			e.jump=levels.next_key(slot)
			e.after_upgrade=levels.awaiting_grade(key)
	e.qty=mini(e.max,qty)
	if e.complete:
		e.status="done"
		e.cost={}
		e.hint="最高レベル" if upgrade else "設置済み" if build else "入庫済み"
		e.button=e.hint
		return e
	for it in e.cost:
		var owned:int=(host.bag.count(it) if host.bag else 0) if local else g.procurement_available(it)
		e.have[it]=owned
		if local and owned<e.cost[it]*e.qty: e.missing[it]=e.cost[it]*e.qty-owned
	if not local:
		var plan=g.work_orders.estimate(e.cost,e.qty)
		e.missing=plan.missing
		e.steps=plan.steps
		if not plan.incoming.is_empty():e.status="incoming"
	if e.wait:
		e.status="pending"
		e.button="注文を見る"
		e.hint="注文済み"
	elif e.lock:
		e.status="locked"
		e.button="強化を見る" if e.jump.begins_with("upgrade:") else ("部屋の配置" if e.jump=="rooms" else "建設を見る")
		if e.after_upgrade:
			e.button="強化後に予約" if e.jump.begins_with("upgrade:") else "建設後に予約"
			e.hint="設備の完成後に着手"
	elif local and not host.bag:
		e.status="short"
		e.hint="この遠征では舟への設備注文のみ"
		e.button="手作り不可"
	elif not e.missing.is_empty():
		e.status="short"
		e.button="素材不足" if local else "予約する"
	elif local and not host.bag.can_make(r):
		e.status="short"
		e.hint="バッグの空きを確認"
		e.button="空き不足"
	elif not local and g.base.fuel < levels.fuel(r)*e.qty+int(e.steps.get("smelt",0))*levels.fuel(GameData.recipe_by_id("smelt")):
		e.status="incoming"
		e.hint="燃料補給待ち"
		e.button="予約する"
	elif not local and g.storage.transform_limit(r)<=0:
		e.status="incoming"
		e.hint="積載の空き待ち"
		e.button="予約する"
	return e

extends "valley.gd"
## Entered at C. The crew returns to the same ship and the same warehouse.
signal returned(receipt: String)

const Relay := preload("relay.gd")
var relay := Relay.new(self)
const Pack := preload("field_pack.gd")
var packs: Array[Pack] = [Pack.new(),Pack.new()]
var team := preload("orders.gd").new(self)
var pack_feedback := ""
const Tame := preload("taming.gd")
const Wildlife := preload("wildlife.gd")
const Record := preload("visit.gd")
var main
var wind := false
var tidal := false
var grove := false
var creel := false
var hollow := preload("hollow.gd").new()
var orchard
const GROVE:=preload("grove_ground.gd")
var boots := false
var tip := false
var veil := false
var growth := preload("regrowth.gd").new()
var climate := preload("field_cycle.gd").new(self)
const COAST := preload("tide_ground.gd")
const TIDE_GEAR := [
	{GameData.Item.IRON:1,STONE:1},
	{FLAX:3},
	{GEM:2,FLAX:1},
]
var surge_delays := 0
const Banks:=preload("banks.gd")
var residents:=[]
var goat
var goat_gone:=false
var root_visit := {}
var wheels := false
var wind_receipts := 0
# A full hold can leave ore in either pack. First clear that pack's
# existing load, even if the ship only accepts one piece at a time.
var prior_ore: Array[int] = [0,0]
const WINDBANK := preload("wind_ground.gd")
const PLANK := {WOOD:2,GameData.Item.IRON:1}
const RIMS := {WOOD:1,GameData.Item.IRON:2}
const ROLL := 1.5
var delivered := {}
var returning := false
var closing := false
var pending_time := 0.0
var encounter: Tame
var wildlife := Wildlife.new()
var direct := preload("direct.gd").new(self)
# The exploration archive can prepare a starter layout off-tree. Only create
# the presentation nodes once _ready can parent them to this expedition.
@onready var cast := preload("valley_cast.gd").new()
var joined := false
var defeated := false
var trained := false
var loosened := false

func prepare(game) -> void:
	main = game
	warehouse = game.storage.inventory
	# Clear the two lower meadows. The face to the north has a separate
	# foot approach; the cart leaves by the western edge of the terraces.
	resources = resources.filter(func(s): return s.pos.x < 750)
	resources.append_array([Spot.new(920,224,"vein"), Spot.new(1004,416,"vein"),
			Spot.new(924,76,"granite"), Spot.new(864,232,"pebble"), Spot.new(808,408,"twig")])
	resources.append(Spot.new(int(Tame.HARD.x),int(Tame.HARD.y),"bedrock"))
	var saved: Dictionary = game.get_meta(Record.KEY, {})
	root_visit=saved
	boots=saved.get("boots",false)
	tip=saved.get("tip",false)
	veil=saved.get("veil",false)
	var high:Dictionary=saved.get("wind",{})
	wheels=high.get("wheels",false)
	wind_receipts=high.get("receipts",0)
	if saved.has("packs"):
		for i in 2:
			packs[i].restore(saved.packs[i])
			prior_ore[i]=packs[i].count(ORE)
	if wind or tidal or grove:
		if saved.is_empty():
			resources.append(Spot.new(int(Relay.HARD.x),int(Relay.HARD.y),"rich"))
			root_visit=Record.area(self)
		if grove:
			high=saved.get("grove",{})
			creel=game.storage.count_of(GameData.Item.THORN_CREEL)>0
			paths=GROVE.Paths.new(creel)
			art=GROVE.Woodcut.new()
		elif tidal:
			high=saved.get("tide",{})
			paths=preload("tide_paths.gd").new()
		else:
			paths=preload("wind_paths.gd").new()
		if not grove: paths.bridged=high.get("board",false)
		goat_gone=high.get("goat_gone",false)
		resources.clear()
		for spot in (GROVE.LOCATIONS if grove else (COAST.LOCATIONS if tidal else WINDBANK.LOCATIONS)):
			resources.append(_field_spot(spot))
		saved=high
	growth.remember(resources)
	if not saved.is_empty():
		resources.clear()
		for row in saved.spots:
			var s := _field_spot(row,row[3])
			s.hp = row[4]
			resources.append(s)
		joined = saved.joined
		defeated = saved.get("defeated",false)
		trained = saved.get("trained",false)
		loosened = saved.loosened
	if saved.has("relay"):
		relay.site = saved.relay.site
		relay.stock = saved.relay.stock
		relay.armed = saved.relay.get("armed",false)
	elif not grove:
		resources.append(Spot.new(int(Relay.HARD.x),int(Relay.HARD.y),"rich"))

	growth.enter(self,saved)
	if grove: hollow.enter(self)


func _field_spot(row:Array,quantity:=1) -> Spot:
	if grove and row[2]=="oak" and Vector2(row[0],row[1])==GROVE.LOG:
		return GROVE.Trunk.new(quantity)
	return Spot.new(row[0],row[1],row[2],quantity)


func at(p:Vector2) -> Spot:
	if not grove: return super(p)
	for i in range(resources.size()-1,-1,-1):
		var s:=resources[i]
		if s is GROVE.Trunk:
			if Geometry2D.is_point_in_polygon(p,s.polygon): return s
		elif View.Natural.contains(s.art,s.rect(),p,s.hit_age): return s
	return null


func build(iron_wheels:bool) -> bool:
	if not wind or closing or returning: return false
	if wheels if iron_wheels else paths.bridged: return false
	if iron_wheels and wind_receipts<3:
		notice("段丘の鉄鉱石をあと%d個、舟に届けよう" % (3-wind_receipts))
		return false
	var cost: Dictionary=RIMS if iron_wheels else PLANK
	for item in cost:
		if main.warehouse_discard_limit(item)<cost[item]:
			notice("舟の%sが不足　鉄鉱石は加工室で精錬" % item_name(item),4)
			return false
	if not main.storage.take_set(cost): return false
	if iron_wheels:
		wheels=true
		notice("鉄輪を装着　荷を積んだ車は各地で1.5倍速",5)
	else:
		paths.bridged=true
		paths.rebuild(resources,BASE)
		notice("南の渡し板が開通　次の出発から荷車も近道へ",5)
	print("WIND build ", "rims" if iron_wheels else "bridge"," wind receipts=",wind_receipts," wood=",warehouse.count(WOOD)," iron=",warehouse.count(GameData.Item.IRON))
	return true


func _ready() -> void:
	super()
	encounter = Tame.new(self)
	add_child(cast)
	cast.install(self)
	for group in Banks.ranges(self):
		var resident:=Banks.new()
		cast.plane.add_child(resident)
		resident.install(self,group)
		residents.append(resident)
	if OS.is_debug_build():
		print("JADE entry joined=", joined, " loosened=",loosened, " wood=",warehouse.count(WOOD)," stone=",warehouse.count(STONE)," ore=",warehouse.count(ORE), " food=",warehouse.count(Tame.FAVORITE))
	if grove:
		orchard = preload("orchard.gd").new()
		$Overlay.add_child(orchard)
		orchard.install(self)
		zoom(0,SIZE*0.5)
		notice("Rで果樹庭へ　「集める」でうろの実を運ぶ" if creel else "林で赤実を補給　結び蔓を集めると棘よけ籠に",5)
		print("GROVE entry kit=",creel," food=",warehouse.count(FRUIT)," vine=",warehouse.count(VINE))
	elif tidal:
		zoom(0,SIZE*0.5)
		notice("潮麻と澄晶を回収　南の水路は満ち潮に注意" if boots else "手前は潮麻　晶柱は段丘の磯靴と鉄製ピッケル",5)
		print("TIDE entry boots=",boots," tip=",tip," float=",paths.bridged," flax=",warehouse.count(FLAX)," gem=",warehouse.count(GEM))
	elif wind:
		goat=preload("ledge_goat.gd").new()
		goat.install(self)
		zoom(0,SIZE*0.5)
		notice("南の渡し板が使えます" if paths.bridged else "南は渡し板で開通　細坂は徒歩",5)
		print("WIND entry receipts=",wind_receipts," board=",paths.bridged," rims=",wheels)
	else:
		zoom(1, actor)
		notice("上の黄色いボタンから仕事を選ぼう", 5)
	var loose:=relay.ground()
	if loose>0:
		notice("地面に鉄鉱石%d個　回収目標で運搬" % loose,6)
	for j:Job in [worker,encounter.job]:
		# A previous full hold may now have room at the ship.
		if bag_for(j).total(): _deposit_pack(j)

	growth.start_units=growth.count(self)
	climate.start()

# Slot order follows the existing two valley crew portraits and main.workers.
func bag_for(j: Job) -> Pack:
	return packs[1 if j==worker else 0]


func pack_material(index:int, item:int) -> int:
	return packs[index].count(item) + maxi(0,main.warehouse_discard_limit(item))


func upgrade_pack(index:int) -> bool:
	if index<0 or index>=packs.size() or returning or closing: return false
	var bag := packs[index]
	var cost := bag.cost()
	if cost.is_empty():
		pack_feedback = "最大まで拡張済みです"
		return false
	var from_ship := {}
	for item in cost:
		if pack_material(index,item)<cost[item]:
			pack_feedback = "%sがあと%d個必要です" % [item_name(item), cost[item]-pack_material(index,item)]
			return false
		var shortage: int = cost[item]-bag.count(item)
		if shortage>0: from_ship[item]=shortage
	# Reserve only after checking the whole recipe. Never touch the other bag.
	if not from_ship.is_empty() and not main.storage.take_set(from_ship):
		pack_feedback = "倉庫の材料が不足しています"
		return false
	for item in cost:
		bag.stock.take_n(item, cost[item]-from_ship.get(item,0))
	bag.level+=1
	var who: String = main.workers[index].char_name
	pack_feedback = "%sのバッグを%d枠に拡張しました" % [who,bag.capacity()]
	if OS.is_debug_build(): print("PACK expand ",who," slots=",bag.capacity()," cost=",cost," ship=",from_ship)
	return true


func send_pack(index:int) -> bool:
	if index<0 or index>=packs.size() or returning or closing: return false
	var j: Job = worker if index==1 else encounter.job
	if j.held or busy(j) or j.task!=Task.IDLE or relay.runner==j or relay.miner==j:
		pack_feedback = "作業中です　終わってから預けられます"
		return false
	if bag_for(j).total()==0:
		pack_feedback = "バッグは空です"
		return false
	return _go_unload(j)


func _go_unload(j:Job, next_spot:Spot=null) -> bool:
	var bag := bag_for(j)
	bag.auto_requested=false
	var room := false
	for item in bag.stock.counts:
		if bag.count(item)>0 and main.storage.free_for(item)>0:
			room=true
			break
	if not room:
		pack_feedback="舟が満載です　荷物はバッグに残ります"
		notice(pack_feedback)
		return false
	var path := ship_path(j)
	if path.is_empty():
		pack_feedback="舟への道が通れません　荷物はバッグに残ります"
		notice(pack_feedback)
		return false
	bag.waiting=next_spot
	bag.unloading=true
	j.target=null
	j.walk(Task.GO,path)
	notice(j.label+"がバッグの荷物を舟へ運びます")
	if OS.is_debug_build(): print("PACK ship ",j.label," items=",bag.total()," resume=",next_spot!=null)
	return true


func _deposit_pack(j:Job, same_stop_cargo:=0) -> void:
	if j.actor.distance_to(j.dock)>3: return
	var bag := bag_for(j)
	bag.unloading=false
	bag.auto_requested=false
	var moved := 0
	var wood_moved := 0
	var food_moved := 0
	for item in bag.stock.counts.keys():
		var n := mini(bag.count(item),main.storage.free_for(item))
		if n<=0: continue
		var before := warehouse.count(item)
		var got: int = main.storage.add_item(item,n,Inventory.SOURCE_EXPEDITION)
		bag.stock.take_n(item,got)
		delivered[item]=delivered.get(item,0)+got
		if wind and item==ORE:
			var owner_index:=team.index(j)
			var old:=mini(got,prior_ore[owner_index])
			prior_ore[owner_index]-=old
			wind_receipts+=got-old
		moved+=got
		if item==WOOD: wood_moved+=got
		if item==FRUIT: food_moved+=got
		climate.receipt(item,got)
		if OS.is_debug_build(): print("VALLEY deposit ",item_name(item)," ",before," -> ",warehouse.count(item)," t=",clock," pack=",j.label)
	# Bag and cart items are credited separately, but the courier docked once.
	if grove: hollow.deposit(self,j,wood_moved)
	team.arrived(j,moved+same_stop_cargo,food_moved)
	if bag.total()>0:
		notice("舟が満載　%sのバッグに%d個保管" % [j.label,bag.total()])
	elif moved:
		notice("%sが舟の倉庫に%d個まとめて入庫" % [j.label,moved])
	var next:Spot = bag.waiting
	bag.waiting=null
	if next and not returning and health(j)>FieldOperations.RETREAT_HP and resources.has(next) and bag.fits(next.item,1):
		_collect_at(j,next)


func _collect_at(j:Job, s:Spot) -> void:
	if missing(j,s): return
	var path := path_for(s,j)
	if path.is_empty():
		notice("足場がありません　素材は地面に残ります")
		return
	j.target=s
	j.walk(Task.GO,path)


func _stow(j:Job, s:Spot) -> void:
	var bag := bag_for(j)
	if not resources.has(s) or s.hp: return
	var taken:=mini(s.amount,bag.space_for(s.item))
	if taken<=0:return
	if taken==s.amount:resources.erase(s)
	else:s.amount-=taken
	bag.stock.add(s.item,taken,Inventory.SOURCE_TRANSFER)
	if grove:team.stowed(j,s,taken)
	notice("%sのバッグ　%s ＋%d" % [j.label, item_name(s.item), taken],1.8)
	if OS.is_debug_build(): print("PACK stow ",j.label," ",s.art," +",taken," slots=",bag.slots()," warehouse=",warehouse.count(s.item)," t=",clock)


func _sweep_feet(j:Job) -> void:
	# Only collect loose items actually reached, never through walls, on
	# recall, or from another worker's reservation or the ore relay.
	var bag := bag_for(j)
	if not team.duties[team.index(j)].is_empty():return
	if team.leaving(j) or (not team.goal.is_empty() and not direct.manual): return
	if returning or bag.unloading or j.held or relay.owns(j) or health(j)<=FieldOperations.RETREAT_HP: return
	for s in resources:
		if s.hp or s.pos.distance_squared_to(j.actor)>18*18 or s==worker.target or s==encounter.job.target: continue
		if s==packs[0].waiting or s==packs[1].waiting or relay.orders.has(s): continue
		if s.item==ORE:
			if relay.site>=0 or (not wind and not tidal and not grove and not paths.cart_allowed(j.actor)): continue
			# Do not turn a foot crossing into an illegal ore route.
			if not wind and not tidal and not grove and not j.route.is_empty() and Array(j.route).any(func(p): return not paths.cart_allowed(p)): continue
		if not bag.fits(s.item,1): continue
		var clear := true
		for step in range(2,ceili(j.actor.distance_to(s.pos)),2):
			if not paths.open(j.actor.move_toward(s.pos,step)):
				clear = false
				break
		if clear:
			_stow(j,s)
			bag.auto_requested=bag.full()
			break




func select_crew(index: int) -> void:
	if returning or encounter.menu: return
	direct.reset()
	controlled = encounter.job if index == 0 else worker
	pressed = false
	message_until = 0
	hud.queue_redraw()
	queue_redraw()
	if OS.is_debug_build(): print("JADE control ", controlled.label, " at=", controlled.actor)


func busy(j: Job) -> bool:
	if orchard and orchard.active() and orchard.owns(j): return true
	if returning: return false
	if j == worker: return encounter.pause_worker
	if goat and goat.invited: return true
	if encounter.ordinary:
		return encounter.phase!=Tame.Phase.WILD and (encounter.target_id=="hunter" or encounter.knocked=="hunter")
	return encounter.phase not in [Tame.Phase.WILD,Tame.Phase.FRIEND,Tame.Phase.DONE,Tame.Phase.DEFEATED] or (
		encounter.phase==Tame.Phase.WILD and not encounter.route.is_empty())


func crew_member(j: Job) -> Worker:
	return main.workers[1 if j == worker else 0]


func health(j: Job) -> float:
	return crew_member(j).hp


# A fixed deposit still produces one bag. Convert the tool's yield rate
# to impacts instead of discarding the improvement at the bag limit.
func fitted(i:int) -> bool:
	return [boots,paths.bridged if tidal else false,tip][i]


func kit_need(i:int) -> String:
	if i==0 and wind_receipts<3: return "段丘の鉄鉱石をあと%d個届けよう" % (3-wind_receipts)
	if i==2 and not boots: return "先に段丘で磯靴を製作"
	for k in TIDE_GEAR[i]:
		var n:int = TIDE_GEAR[i][k]-main.warehouse_discard_limit(k)
		if n>0: return "%s あと%d個%s" % [item_name(k),n,"・加工室で精錬" if k==GameData.Item.IRON else "・入庫が必要"]
	return ""


func assemble(i:int) -> bool:
	if returning or closing or i<0 or i>=TIDE_GEAR.size() or (i==0 and not wind) or (i!=0 and not tidal) or fitted(i): return false
	var need:=kit_need(i)
	if need:
		notice(need,4)
		return false
	if not main.storage.take_set(TIDE_GEAR[i]): return false
	match i:
		0:
			boots=true
			notice("磯靴を装着　干潟の晶柱で踏ん張れる",5)
		1:
			paths.bridged=true
			paths.rebuild(resources,BASE)
			notice("浮桟橋が開通　次の経路から潮待ちなし",5)
		2:
			tip=true
			notice("澄晶刃を装着　鉄製ピッケルで深層も掘れる",5)
	print("TIDE build ",i," iron=", warehouse.count(GameData.Item.IRON)," stone=",warehouse.count(STONE)," flax=",warehouse.count(FLAX)," gem=",warehouse.count(GEM))
	return true


func missing(j:Job,s:Spot) -> String:
	if s.art in ["bower","heartfruit"]:return "" if creel else "棘よけ籠が必要"
	if not FINDS.has(s.art) or FINDS[s.art][5]=="hand": return ""
	if FINDS[s.art][5]=="cut": return ""
	if not boots: return "段丘で磯靴を製作"
	if FINDS[s.art][6]>2 and not tip: return "深層には澄晶刃が必要"
	if not iron_pick(j): return "鉄製ピッケルを装備"
	return ""


func iron_pick(j: Job) -> bool:
	return crew_member(j).tools.get("mine", -1) in [GameData.Item.PICKAXE,GameData.Item.ADV_PICK]


func _strike(j: Job) -> void:
	var s := j.target
	if missing(j,s):
		j.idle()
		return
	if s.item==GEM and tip and iron_pick(j) and s.hp<=s.maximum-2: s.hp=1
	if s.item in [STONE, ORE] and s.art != "bedrock" and iron_pick(j):
		var kind := "vein" if s.item == ORE else "rock"
		var base := float(GatherDB.tool_def(GameData.Item.HAMMER).eff[kind])
		var iron := float(GatherDB.tool_def(crew_member(j).tools.mine).eff[kind])
		# Only apply the bonus on the finishing blow. Partial HP survives
		# interruptions and switching workers never grants a free strike.
		var hits := maxi(1,ceili(s.maximum * base / iron) - (1 if tip else 0))
		if s.hp <= s.maximum - hits + 1:
			s.hp = 1
	climate.impact(j,s)
	super(j)
	if OS.is_debug_build() and not s.hp:
		print("JADE cleared ", j.label, " ", s.pos, " iron=", iron_pick(j), " t=", clock)



func _drop(j: Job) -> Spot:
	var s := j.target
	if s.art=="rich":
		# Both sacks stay on the safe western lip. Their footprints do not
		# overlap the enemy, the landing at the bridge or the two box sites.
		var bags := [Spot.new(844,544,"ore",s.amount),Spot.new(876,576,"ore",s.amount)]
		resources.append_array(bags)
		_sort_spots()
		j.idle()
		relay.replace_order(s,bags)
		return bags[0]
	var drop := super(j)
	if relay.orders.has(s):
		relay.replace_order(s,[drop])
	else:
		# Hand off the actual world item to the usual reach animation.
		notice(j.label+"が"+item_name(drop.item)+"をバッグへ")
		_collect_at(j,drop)
	return drop


func zoom(index: int, anchor: Vector2, track := false) -> void:
	super(index,anchor,track)
	if zoom_index==0 and encounter and encounter.can_fold():
		encounter.selected = false


func order(p: Vector2) -> void:
	if returning: return
	direct.release()
	if goat and goat.picked(p):
		goat.start()
		return
	if not defeated and p.distance_to(encounter.pos-Vector2(0,9)) < 25:
		encounter.selected = true
		encounter.start()
		return
	if p.distance_to(Tame.HARD) < 35 and not loosened:
		encounter.selected = true
		return
	if grove and not creel and Rect2(535,181,151,124).has_point(p):
		notice("棘よけ籠でうろへ　結び蔓2・木材2を作業台で編む",4)
		return
	var spot := at(p)
	if spot and missing(controlled,spot):
		notice(missing(controlled,spot)+"　回収目標で仲間に任せる",4)
		return
	if spot and spot.art == "bedrock":
		encounter.selected = true
		return
	# A normal click with a box queues the vein and its future loose bag.
	# Box-bound ore and the hard vein stay with the bulk haulers.
	if spot and team.who(1-team.index(controlled)).target==spot:
		notice("相方が回収を担当しています")
		return
	if spot and (spot==packs[0].waiting or spot==packs[1].waiting):
		notice("バッグを空けてから回収する予定です")
		return
	if spot and (spot.art=="rich" or relay.orders.has(spot) or (
			relay.site>=0 and spot.pos.x>520 and
			(spot.art=="ore" or (spot.art=="vein" and not direct.held_by)))):
		relay.request(spot)
		return
	var other := worker if controlled==encounter.job else encounter.job
	# An explicit ground pickup takes precedence over selecting the actor.
	if not spot or spot.maximum>0:
		for j: Job in [other,controlled]:
			if Rect2(j.actor-Vector2(13,40),Vector2(26,40)).has_point(p):
				select_crew(1 if j==worker else 0)
				return
	if team.leaving(controlled):
		notice(controlled.label+"は退避中　仕事で復帰")
		return
	if health(controlled) <= FieldOperations.RETREAT_HP:
		notice(controlled.label+"は療養中です")
		return
	if busy(controlled):
		notice(controlled.label+"は戦闘対応中です")
		return
	if spot and other.target == spot:
		notice(other.label+"が担当しています")
		return
	if spot and bag_for(controlled).unloading:
		notice("まとめて入庫中です")
		return
	super(p)
	if OS.is_debug_build() and controlled.task==Task.GO:
		print("JADE order ",controlled.label," → ",spot.title() if spot else str(p), " t=", clock)


func _before_order(j: Job) -> void:
	team.duties[team.index(j)]={}
	if grove: hollow.cancel(self,j)
	team.pending[team.index(j)]=null
	team.paused[team.index(j)]=false
	cancel_pack_trip(j)
	relay.interrupt(j)


func cancel_pack_trip(j:Job) -> void:
	bag_for(j).unloading=false
	bag_for(j).waiting=null
	bag_for(j).auto_requested=false


func _travel(j:Job, dest:Vector2) -> PackedVector2Array:
	if not wind and not tidal and not grove and bag_for(j).count(ORE)>0: return paths.cart_route(j.actor,dest)
	return super(j,dest)


func home_path(j: Job) -> PackedVector2Array:
	if relay.box_bound(j): return _travel(j,relay.drop_point())
	return ship_path(j)


func ship_path(j: Job) -> PackedVector2Array:
	if wind or tidal or grove:
		return cart_path(j) if j==relay.cart else paths.route(j.actor,j.dock)
	var load_spot := j.held if j.held else j.target
	if bag_for(j).count(ORE)>0:
		return paths.cart_route(j.actor,j.dock)
	if not load_spot or load_spot.item != ORE or j.actor.x < 520:
		return super.home_path(j)
	return cart_path(j)


func cart_path(j: Job) -> PackedVector2Array:
	if wind or tidal or grove: return paths.cart_route(j.actor,j.dock)
	var result := PackedVector2Array()
	var point := j.actor
	var stops: Array[Vector2] = []
	if point.y>=532:
		if point.x<=520: return paths.cart_route(point,j.dock)
		# The two upper crossings are never alternate cart paths.
		stops.append_array([Vector2(clampf(point.x,484,752),544),Vector2(484,544),j.dock])
	elif point.y < 300:
		stops.append_array([Vector2(780,216),Vector2(728,260),Vector2(748,320)])
	if point.y<460:
		stops.append_array([Vector2(764,408),Vector2(744,468)])
	if point.y<532: stops.append_array([Vector2(752,544),Vector2(484,544),j.dock])
	for dest in stops:
		var part := paths.cart_route(point,dest)
		if part.is_empty(): return PackedVector2Array()
		result.append_array(part)
		point = dest
	return result


func _pick(j: Job) -> void:
	if not j.target or not resources.has(j.target):
		j.idle()
		return
	var available: int = main.storage.free_for(j.target.item)
	var booked := relay.orders.has(j.target)
	if not booked:
		var s := j.target
		j.idle()
		if health(j)<=FieldOperations.RETREAT_HP: return
		var bag := bag_for(j)
		if not bag.fits(s.item,1):
			_go_unload(j,s)
			return
		_stow(j,s)
		if resources.has(s):
			_go_unload(j,s)
		elif grove and hollow.side_worker==team.index(j) and s.item==WOOD:
			if not _go_unload(j): hollow.cancel(self,j)
		elif bag.full(): _go_unload(j)
		return
	if home_path(j).is_empty():
		relay.block("運搬先に通れません　再開で再探索")
		return
	if available < j.target.amount and not relay.box_bound(j):
		relay.block("積載枠不足　鉄鉱石は地面に残る")
		notice("積載枠不足　荷物は足元に残します")
		j.idle()
		return
	super(j)
	if j.held:
		relay.pickup(j)
		print("VALLEY pickup ", j.held.title(), " x",j.held.amount," stock=",warehouse.count(j.held.item)," who=",j.label, " t=", clock)


func _arrive(j: Job) -> void:
	var unloaded:=0
	if relay.box_bound(j) and j.held:
		relay.store(j)
		return
	if j.held and (j==relay.cart or j==relay.inbound):
		if j.actor.distance_to(j.dock)>3:
			resume_job(j)
			return
		# A different task may have filled the hold during the trip.
		if not returning and main.storage.free_for(ORE)<j.held.amount:
			relay.block("舟が満載　帰還時は舟のそばに残す")
			return
		var before:=warehouse.count(ORE)
		super(j)
		unloaded=warehouse.count(ORE)-before
		relay.deposited(j)
	else:
		super(j)
	if j.task==Task.WORK: climate.begin_work(j)
	if j.task==Task.IDLE and j.actor.distance_to(j.dock)<=3:
		_deposit_pack(j,unloaded)


func _unload(cargo: Spot) -> void:
	var before := warehouse.count(cargo.item)
	var n: int = mini(main.storage.free_for(cargo.item),cargo.amount)
	var stored: int = main.storage.add_item(cargo.item,n,Inventory.SOURCE_EXPEDITION) if n > 0 else 0
	delivered[cargo.item] = delivered.get(cargo.item,0) + stored
	climate.receipt(cargo.item,stored)
	if wind and cargo.item==ORE: wind_receipts+=stored
	print("VALLEY deposit ",cargo.title()," ",before," -> ",warehouse.count(cargo.item)," t=", clock)
	if stored < cargo.amount:
		if cargo.item==ORE:
			_leave_at_dock(cargo.amount-stored)
		else:
			cargo.amount -= stored
			resources.append(cargo)
			_sort_spots()
			notice("積載枠不足　残りは採取地点へ")
	else:
		notice("舟の倉庫に入庫　%s ＋%d" % [item_name(cargo.item),stored])


func _leave_at_dock(n: int) -> void:
	# Far more legal cells than the 40-spot save limit, even after a
	# partial unload. Keep every remainder in individually selectable sacks.
	for i in 72:
		var p := Vector2(174+(i%12)*22,560+(i/12)*16)
		if not paths.open(p) or resources.any(func(s): return s.pos.distance_to(p)<15 or p.distance_to(Vector2(268,552))<24): continue
		var size := mini(GatherDB.CARRY_MAX,n)
		resources.append(Spot.new(int(p.x),int(p.y),"ore",size))
		n -= size
		if n<=0: break
	_sort_spots()
	notice("積載枠不足　残りは舟のそばに保管")


func item_name(item: int) -> String:
	return GameData.ITEM_NAMES[item]


func stop() -> void:
	direct.reset()
	if returning or busy(controlled) or team.leaving(controlled) or health(controlled)<=FieldOperations.RETREAT_HP: return
	if grove: hollow.cancel(self,controlled)
	team.duties[team.index(controlled)]={}
	if not team.goal.is_empty(): team.paused[team.index(controlled)]=true
	cancel_pack_trip(controlled)
	relay.interrupt(controlled)
	super()


func resume_job(j: Job = worker) -> void:
	if returning: return
	if team.leaving(j):
		team.resume(j)
		return
	var back := PackedVector2Array()
	if j.held:
		back = home_path(j)
		if back.is_empty():
			if relay.owns(j):
				relay.block("道が塞がっています　再開で再探索")
				return
			# No delivery without physically reaching a dock.
			resources.append(j.held)
			j.held = null
			_sort_spots()
			j.idle()
			notice("舟への道が通れません　荷は採取地点へ")
			return
		j.walk(Task.HAUL,back)
		return
	if health(j) <= FieldOperations.RETREAT_HP:
		j.target = null
		back = _travel(j,j.dock)
	elif j.target:
		back = path_for(j.target,j)
	elif j.task == Task.GO and not j.route.is_empty():
		if j==relay.runner and j.route[-1]==relay.load_point():
			back = paths.approach_box(j.actor,j.route[-1])
			if back.is_empty():
				relay.block("集荷箱へ通れません　再開で再探索")
				return
		else:
			back = _travel(j,j.route[-1])
	if back.is_empty(): j.idle()
	else: j.walk(Task.GO,back)


func horn_drop(j:Job) -> void:
	# Knocked loose by the second counter. An interrupted pickup remains
	# a real ground spot, never a warehouse grant or a recipe gate.
	var loose:=Spot.new(1101,311,"horn")
	if not wind or goat_gone or resources.any(func(s):return s.art=="horn"):return
	goat_gone=true
	resources.append(loose)
	_sort_spots()
	notice("イワヤギの角片　街で売れる戦利品",4)
	print("LEDGE horn drop at ",loose.pos)
	if not returning and not team.leaving(j) and bag_for(j).fits(HORN,1) and not j.held and health(j)>FieldOperations.RETREAT_HP:
		_collect_at(j,loose)


func drop_bug_loot(at_point: Vector2) -> void:
	if defeated or joined: return
	defeated = true
	# Keep both spots selectable beside the final contact, even by the cliff.
	var origin := at_point.round()
	for side in [-1,1]:
		var spot := Spot.new(0,0,"meat" if side<0 else "shell")
		for shift in [Vector2(side*22,20),Vector2(side*20,-5),Vector2(side*24,36),Vector2(side*16,10),Vector2(0,12)]:
			spot.pos = origin+shift
			if not path_for(spot).is_empty() and not resources.any(func(s): return s.pos.distance_to(spot.pos)<14): break
		resources.append(spot)
	_sort_spots()
	notice("討伐　生肉と甲殻を回収できます")
	print("VALLEY drops ",origin," meat=1 shell=1")


func loosen() -> void:
	for s in resources:
		if s.art == "bedrock":
			resources.erase(s)
			worker.last_break = s
			s.hit_age = 0
			resources.append(Spot.new(int(s.pos.x), int(s.pos.y),"stone",s.amount))
			_sort_spots()
			paths.rebuild(resources,BASE)
			notice("岩盤をほぐしました　石を拾えます")
			return


func _notification(what: int) -> void:
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT and encounter:
		team.camera_drag=false
		pressed=false
		dragged=false
		direct.reset()
		if orchard: orchard.clear_input()


# UI buttons commit on release. Dragging off cancels a click and never
# hands its release to the ground or to a card which has since gone away.
var ui_down:=Vector2.INF
var ui_owner:=""
func _layer() -> String:
	if hud.planning:return "plan"
	if encounter.menu:return "food"
	if hud.bag_open():return "bag"
	if hud.preview_index>=0:return "preview"
	return "fight" if encounter.selected else "play"

func open_craft() -> void:
	if not returning and not closing and controlled != null and main != null:
		main.craft_ui.open_field(self,1 if controlled == worker else 0,bag_for(controlled))

func _input(event: InputEvent) -> void:
	if not encounter: return
	if main and main.craft_ui.is_open(): return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode==KEY_K:
		get_viewport().set_input_as_handled()
		open_craft()
		return
	# Stop the road's always-active navigation from receiving field clicks
	# and shortcuts (notably F and the lower-left interrupt button).
	if event is InputEventMouse or event is InputEventKey:
		get_viewport().set_input_as_handled()
	if direct.formation_start!=Vector2.INF:
		if event is InputEventKey and event.pressed and event.keycode==KEY_ESCAPE:
			direct.formation_start=Vector2.INF
			return
		if event is InputEventMouseButton and not event.pressed and event.button_index==MOUSE_BUTTON_RIGHT:
			if returning or encounter.menu:direct.formation_start=Vector2.INF
			else:direct.mouse(event)
			return
	if orchard and orchard.handle(event): return
	if hud.preview_index>=0 and encounter.selected:hud.leave_preview()
	if event is InputEventKey and event.pressed and event.keycode==KEY_ESCAPE:
		ui_down=Vector2.INF
		if hud.preview_index>=0:
			hud.leave_preview()
			return
		if not hud.bag_open() and not hud.planning and not encounter.menu:
			if hud.choosing_site:
				hud.choosing_site=false
				return
			if encounter.selected and encounter.can_fold():
				zoom(0,SIZE*0.5)
				return
	if event is InputEventKey and event.pressed and event.keycode==KEY_ESCAPE and team.picking!="":
		team.picking=""
		return
	if event is InputEventMouseMotion:
		if team.camera_drag:
			follow=false
			_pan(position+event.relative)
			return
		if pressed and (dragged or event.position.distance_to(drag_origin)>6):
			direct.forget_hold()
			dragged=true
			return
	if event is InputEventMouseButton:
		var on_ui:bool=encounter.menu or hud.over_ui(event.position)
		if event.button_index==MOUSE_BUTTON_MIDDLE:
			team.camera_drag=event.pressed and not on_ui and not returning
			return
		if not returning and not on_ui and not event.pressed and event.button_index==MOUSE_BUTTON_LEFT and pressed and not dragged:
			var index:=team.hit(to_local(event.position))
			if index>=0:
				direct.forget_hold()
				pressed=false
				team.select(1<<index,event.shift_pressed)
				return
		if event.button_index==MOUSE_BUTTON_LEFT and not event.pressed and pressed and dragged:
			var box:=Rect2(drag_origin,event.position-drag_origin).abs()
			var bits:=0
			for i in 2:
				if box.has_point(to_global(team.who(i).actor-Vector2(0,15))):bits|=1<<i
			pressed=false
			dragged=false
			if bits:team.select(bits,event.shift_pressed)
			return
		if not on_ui and not returning and team.picking!="" and event.pressed:
			if event.button_index==MOUSE_BUTTON_LEFT:team.choose(to_local(event.position))
			elif event.button_index==MOUSE_BUTTON_RIGHT:team.picking=""
			return
		if event.button_index==MOUSE_BUTTON_LEFT:
			if event.pressed:
				ui_down=Vector2.INF
				if on_ui:
					ui_down=event.position
					ui_owner=_layer()
					pressed=false
					return
			elif ui_down!=Vector2.INF:
				var down:=ui_down
				ui_down=Vector2.INF
				if not on_ui or down.distance_to(event.position)>12 or ui_owner!=_layer():return
				if hud.preview_index>=0:
					hud.preview_hit(down)
					return
				if not hud.planning and not hud.bag_open() and not encounter.menu:
					hud.press(down)
					return
				event=event.duplicate()
				event.position=down
				event.pressed=true
			elif on_ui:
				direct.forget_hold(true)
				pressed=false
				dragged=false
				return
		elif hud.preview_index>=0:
			if event.pressed and event.button_index==MOUSE_BUTTON_RIGHT:hud.leave_preview()
			return
		elif on_ui and event.button_index in [MOUSE_BUTTON_WHEEL_DOWN,MOUSE_BUTTON_WHEEL_UP]:
			return
	if hud.planning:
		if event is InputEventKey and event.pressed and event.keycode==KEY_ESCAPE: hud.planning=false
		if event is InputEventMouseButton and event.pressed:
			if event.button_index==MOUSE_BUTTON_LEFT: hud.plan_hit(event.position)
			if event.button_index==MOUSE_BUTTON_RIGHT: hud.planning=false
		pressed=false
		return
	if not returning and not encounter.menu:
		if event is InputEventKey and event.pressed and not event.echo and event.keycode==KEY_B:
			direct.reset()
			hud.toggle_bag()
			return
		if hud.bag_open():
			if event is InputEventKey and event.pressed and event.keycode==KEY_ESCAPE:
				hud.close_bag()
			if event is InputEventMouseButton and event.pressed:
				if event.button_index==MOUSE_BUTTON_LEFT: hud.bag_press(event.position)
				if event.button_index==MOUSE_BUTTON_RIGHT: hud.close_bag()
			pressed=false
			return
	if event is InputEventKey and direct.key(event): return
	if encounter.phase == Tame.Phase.FEED and encounter.timer < 0.28:
		pressed = false
		return
	if encounter.menu:
		if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
			encounter.cancel_picker()
		elif event is InputEventMouseButton and event.pressed:
			if event.button_index == MOUSE_BUTTON_LEFT: hud.choose_at(event.position)
			elif event.button_index == MOUSE_BUTTON_RIGHT: encounter.cancel_picker()
		pressed = false
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_1, KEY_2, KEY_TAB]:
		var yellow: bool = event.keycode==KEY_1 or (event.keycode==KEY_TAB and controlled==worker)
		team.select(1 if yellow else 2,false)
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_V:
		cast.finish.apply(not cast.finish.active)
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_G:
		cast.toggle()
		return
	if not returning:
		if event is InputEventKey and event.pressed and not event.echo:
			if event.keycode==KEY_E:
				direct.interact()
				return
			if event.keycode==KEY_SPACE and encounter.phase in [Tame.Phase.WARN,Tame.Phase.WINDUP]:
				# Repeating a dodge must never interrupt the other worker.
				if encounter.can_intervene() or encounter.ordinary: encounter.evade()
				return
		if event is InputEventMouseButton and direct.mouse(event): return
	super(event)


func _path_clear(j: Job) -> bool:
	for i in range(j.step,j.route.size()):
		if not paths.open(j.route[i]): return false
	return true


func recall() -> void:
	if orchard and orchard.active():
		orchard.walk_to_gate(5,true)
		return
	if returning: return
	if encounter.phase == Tame.Phase.FEED:
		notice("餌の着弾後に帰還できます")
		return
	direct.reset()
	var ways := {}
	for j: Job in [worker,encounter.job]:
		# Continue a haul in progress, especially across the cart bridge.
		# Re-route only if a combat displacement broke the current path.
		if j.held and j!=relay.inbound and j.step<j.route.size() and j.actor.distance_to(j.route[j.step])<=6.0 and _path_clear(j):
			continue
		var back := ship_path(j) if j.held or bag_for(j).count(ORE)>0 else paths.route(j.actor,j.dock)
		if back.is_empty():
			notice(j.label+"の帰り道を確保できません")
			return
		ways[j] = back
	for j: Job in ways:
		j.target = null
		j.walk(Task.HAUL if j.held else Task.GO,ways[j])
	for j:Job in [worker,encounter.job]: cancel_pack_trip(j)
	encounter.queued_food = -1
	if goat: goat.invited=false
	returning = true
	notice("舟に帰還中…",20)


func _advance_jobs(delta: float) -> void:
	direct.tick(delta)
	team.tick()
	relay.tick()
	for j: Job in [worker, encounter.job]:
		if busy(j) or (not (direct.manual and j==encounter.job) and not relay.can_step(j)): continue
		var bag := bag_for(j)
		if not returning and bag.unloading and j.task==Task.IDLE:
			cancel_pack_trip(j)
		if not returning and health(j)<=FieldOperations.RETREAT_HP and not j.held and (
				j.target or (j.task==Task.GO and not j.route.is_empty() and j.route[-1]!=j.dock)):
			resume_job(j)
		if not returning and bag.unloading and j.step<j.route.size() and not paths.open(j.route[j.step]):
			cancel_pack_trip(j)
			j.idle()
			if not _go_unload(j):
				team.paused[team.index(j)]=true
				team.blocked[team.index(j)]="帰路閉塞"
				notice("帰路閉塞　バッグ保管・仕事で再開")
			continue
		if not returning and j.task==Task.WORK and climate.shelter(j): continue
		_tick_job(j,delta)
		# A walk-over pickup may fill the bag mid-route. Wait for arrival or
		# key release. A blocked trip or manual stop must not restart each tick.
		if bag.auto_requested and j.task==Task.IDLE and not returning and not relay.owns(j):
			bag.auto_requested=false
			if bag.full() and not j.held and health(j)>FieldOperations.RETREAT_HP:
				_go_unload(j)


func _walk(j: Job, delta: float) -> void:
	if not returning: delta*=climate.speed(j)
	if tidal and COAST.high_water(j.actor,clock):
		# Short, deterministic delay. Neither route nor cargo changes.
		if surge_delays==0: print("TIDE surge ",j.label," ",j.actor," at ",clock)
		surge_delays+=1
		delta*=0.18
	if direct.manual and j==encounter.job:
		direct.move(delta)
	else:
		var origin := j.actor
		var collecting := j==relay.inbound
		var trucking := j==relay.cart
		super(j,delta*ROLL if trucking and wheels else delta)
		if collecting: relay.miner_path += j.actor.distance_to(origin)
		if trucking: relay.cart_load_path += j.actor.distance_to(origin)
	if j.task==Task.GO and not (orchard and orchard.owns(j)): _sweep_feet(j)


func _process(delta: float) -> void:
	if closing or (main and main.craft_ui.is_open()): return
	if hud.bag_open() or hud.planning or encounter.menu:
		if encounter.menu:direct.reset()
		# The forest portal is a second CanvasItem. During a pause the normal
		# orchard.refresh() path is skipped, leaving its last button over the list.
		if orchard and not orchard.active():orchard.hud.queue_redraw()
		hud.queue_redraw()
		return
	const dt := 1.0/60.0
	pending_time += delta
	while pending_time+0.0000001 >= dt:
		pending_time -= dt
		encounter.tick(dt)
		if goat: goat.step(dt)
		for resident in residents:resident.step(dt)
		growth.tick(self,dt)
		climate.tick()
		super(dt)
		if not returning and not wind and not tidal and not grove: wildlife.tick(dt)
		if orchard: orchard.advance(dt)
		if not orchard or not orchard.active(): cast.sync_step(dt)
	if orchard: orchard.refresh()
	if not orchard or not orchard.active(): cast.refresh()
	if returning and task == Task.IDLE and encounter.job.task == Task.IDLE:
		closing = true
		main.set_meta(Record.KEY,Record.pack(self))
		var info := ("森床" if grove else ("干潟" if tidal else ("段丘" if wind else "谷")))+"で入庫　木材%d・石%d・鉄鉱石%d" % [
				delivered.get(WOOD,0),delivered.get(STONE,0),delivered.get(ORE,0)]
		for loot in [GameData.Item.MEAT,GameData.Item.CARAPACE,FLAX,GEM,HORN,VINE,FRUIT]:
			if delivered.has(loot): info += "・%s%d" % [item_name(loot),delivered[loot]]
		var kept := packs[0].total()+packs[1].total()
		if kept>0: info += "　満載・バッグ保管%d個" % kept
		returned.emit(info + ("　トゲムシ加入" if joined else ""))


func _draw() -> void:
	if orchard and orchard.active(): return
	art.paint_ground(self)
	if not wind and not tidal and not grove: wildlife._herd(self)
	for resident in residents:resident.paint_effect()
	for j: Job in [worker,encounter.job]:
		if j.last_break: art._debris(self,j.last_break,true)
	if not returning:
		art._ring(self,controlled.actor,18,Color("ffdb84"))


func ground_warning() -> void:
	if encounter: wildlife.warning(self,encounter)
	if goat: goat.ground()
	climate.paint()

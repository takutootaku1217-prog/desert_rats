extends RefCounted
## One crew member's field inventory. Stack rows are a view, never a second stock.
const SIZES := [3, 5, 8]
const STACK := 60
const COSTS := [
	{GameData.Item.WOOD:2, GameData.Item.STONE:1},
	{GameData.Item.WOOD:3, GameData.Item.IRON:1}
]
const ITEMS := [GameData.Item.WOOD, GameData.Item.STONE, GameData.Item.IRON_ORE,
	GameData.Item.MEAT, GameData.Item.CARAPACE,
	GameData.Item.TIDE_FLAX, GameData.Item.PRISM, GameData.Item.HORN_CHIP, GameData.Item.VINE, GameData.Item.FOOD,
	GameData.Item.HIDE, GameData.Item.BONE, GameData.Item.REPAIR_KIT,
	GameData.Item.HAMMER, GameData.Item.WOOD_PICK, GameData.Item.WOOD_AXE, GameData.Item.AXE,
	GameData.Item.PICKAXE, GameData.Item.ADV_PICK, GameData.Item.IRON_AXE]

# Only personal field packs use large stacks. Box/cart limits are not serialized.
var stack_limit: int
var stock := Inventory.new()
var level := 0
# A ground bundle stays on the ground while its owner empties their bag.
var waiting
var unloading := false
var auto_requested := false

func _init(limit := STACK):
	stack_limit = limit

func capacity() -> int:
	return SIZES[level]

func cost() -> Dictionary:
	return COSTS[level] if level < COSTS.size() else {}

func total() -> int:
	var amount := 0
	for n in stock.counts.values(): amount += n
	return amount

func count(item:int) -> int:
	return stock.count(item)

func slots() -> Array:
	var result := []
	for item in stock.counts:
		var n := count(item)
		while n>0:
			var qty := mini(n,stack_limit)
			result.append([item,qty])
			n -= qty
	return result

func fits(item:int, amount:int) -> bool:
	return amount > 0 and amount <= space_for(item)

func space_for(item:int) -> int:
	if item not in ITEMS: return 0
	var used := slots().size()
	var tail := count(item) % stack_limit
	var space := (capacity()-used)*stack_limit + (stack_limit-tail if tail else 0)
	return space

func full() -> bool:
	return total() == capacity()*stack_limit

func save_data() -> Dictionary:
	var positive := {}
	for item in stock.counts:
		if count(item)>0: positive[item]=count(item)
	return {"level":level, "items":positive}

static func valid(data, limit := STACK) -> bool:
	if not data is Dictionary or not data.get("level") is int: return false
	if data.level<0 or data.level>=SIZES.size() or not data.get("items") is Dictionary: return false
	var used := 0
	for item in data.items:
		if not item is int or item not in ITEMS: return false
		var n = data.items[item]
		if not n is int or n<1 or n>SIZES[data.level]*limit: return false
		used += ceili(float(n)/limit)
	return used<=SIZES[data.level]

func restore(data:Dictionary) -> void:
	level=data.level
	stock.counts=data.items.duplicate()

## Work on a proposed inventory so exchanging the last stack can free a slot.
func _after(need:Dictionary, item:int, n:int) -> Dictionary:
	if not stock.has_set(need): return {}
	var after := stock.counts.duplicate()
	for it in need: after[it] = count(it)-int(need[it])
	if item>=0:
		if item not in ITEMS:return {}
		after[item] = int(after.get(item,0))+n
	var used:=0
	for value in after.values(): used+=ceili(float(value)/stack_limit)
	return {"counts":after} if used<=capacity() else {}

func can_make(r:Dictionary) -> bool:
	return r.id in GameData.HAND_RECIPES and not _after(r["in"],r.out,r.n).is_empty()

func make_one(r:Dictionary) -> bool:
	if r.id not in GameData.HAND_RECIPES:return false
	var result:=_after(r["in"],r.out,r.n)
	if result.is_empty():return false
	stock.counts=result.counts
	stock.changed.emit()
	return true

func swap_tool(member, item:int) -> bool:
	if not GatherDB.is_tool_item(item):return false
	var slot:=GatherDB.slot_of_tool(item)
	var old:int=member.tools.get(slot,-1)
	if old==item:return true
	var result:=_after({item:1},old,1)
	if result.is_empty():return false
	member.tools[slot]=item
	stock.counts=result.counts
	stock.changed.emit()
	return true

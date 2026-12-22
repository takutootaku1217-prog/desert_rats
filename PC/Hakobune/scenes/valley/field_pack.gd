extends RefCounted
## One crew member's field inventory. Stack rows are a view, never a second stock.
const SIZES := [3, 5, 8]
const STACK := GatherDB.CARRY_MAX
const COSTS := [
	{GameData.Item.WOOD:2, GameData.Item.STONE:1},
	{GameData.Item.WOOD:3, GameData.Item.IRON:1}
]
const ITEMS := [GameData.Item.WOOD, GameData.Item.STONE, GameData.Item.IRON_ORE,
	GameData.Item.MEAT, GameData.Item.CARAPACE,
	GameData.Item.TIDE_FLAX, GameData.Item.PRISM, GameData.Item.HORN_CHIP, GameData.Item.VINE, GameData.Item.FOOD]

var stock := Inventory.new()
var level := 0
# A ground bundle stays on the ground while its owner empties their bag.
var waiting
var unloading := false
var auto_requested := false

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
			var qty := mini(n,STACK)
			result.append([item,qty])
			n -= qty
	return result

func fits(item:int, amount:int) -> bool:
	if item not in ITEMS or amount<=0: return false
	var used := slots().size()
	var tail := count(item) % STACK
	var space := (capacity()-used)*STACK + (STACK-tail if tail else 0)
	return amount <= space

func full() -> bool:
	return total() == capacity()*STACK

func save_data() -> Dictionary:
	var positive := {}
	for item in stock.counts:
		if count(item)>0: positive[item]=count(item)
	return {"level":level, "items":positive}

static func valid(data) -> bool:
	if not data is Dictionary or not data.get("level") is int: return false
	if data.level<0 or data.level>=SIZES.size() or not data.get("items") is Dictionary: return false
	var used := 0
	for item in data.items:
		if not item is int or item not in ITEMS: return false
		var n = data.items[item]
		if not n is int or n<1 or n>SIZES[data.level]*STACK: return false
		used += ceili(float(n)/STACK)
	return used<=SIZES[data.level]

func restore(data:Dictionary) -> void:
	level=data.level
	stock.counts=data.items.duplicate()

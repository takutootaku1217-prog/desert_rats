extends RefCounted
## A shallow box, loaded at hand height. No ownership, recipe or save state here.
const I = GameData.Item
const S = CharacterAI.State
const TYPES := ["ore","ore_heap","stone","iron","ingots","wood","hide","fat","bone","meat","fruit","vine","fuel","pick","hammer","wood_pick","axe","wood_axe","spear","rifle","creel","crystal","armor","kit","parts","pack","fit","bind"]
const GOODS := {
	I.IRON_ORE:"ore", I.STONE:"stone", I.IRON:"iron", I.WOOD:"wood", I.HIDE:"hide",
	I.FAT:"fat", I.BONE:"bone", I.MEAT:"meat", I.FOOD:"fruit", I.VINE:"vine",
	I.FUEL:"fuel", I.PICKAXE:"pick", I.ADV_PICK:"pick", I.HAMMER:"hammer",
	I.WOOD_PICK:"wood_pick", I.AXE:"wood_axe", I.IRON_AXE:"axe", I.SIMPLE_SPEAR:"spear",
	I.RIFLE:"rifle", I.THORN_CREEL:"creel", I.PRISM:"crystal", I.ARMOR_PLATE_KIT:"armor",
	I.REPAIR_KIT:"kit", I.RECOVERY_WINCH:"parts", I.CARAPACE:"armor", I.MACHINE_PARTS:"parts",
	I.TIDE_FLAX:"vine", I.HORN_CHIP:"bone",
}
const SHORT := {
	I.ARMOR_PLATE_KIT:"装甲", I.RECOVERY_WINCH:"ウインチ", I.WORKBENCH_PACK:"作業台",
	I.SUPPLY_CACHE_PACK:"物資庫", I.STORAGE_BOX:"収納箱", I.HAUL_FRAME:"背負い具", I.HANDCART:"荷車",
	I.VINE:"つる", I.REPAIR_KIT:"修理板", I.RIFLE:"銃", I.PICKAXE:"鉄ピッケル", I.HAMMER:"石ピッケル",
	I.WOOD_PICK:"木の採掘具", I.ADV_PICK:"改良採掘具", I.PARALLEL_BENCH_PACK:"加工台",
}
# Box pivots in artwork pixels from bake.py, relative to the foot anchor.
const BOX_Y := {
	"carry":[-13,-13,-14,-14,-13,-13,-14,-14],
	"hold":[-13,-13,-13,-14,-14,-14,-14,-14],
	"lift":[-6,-7,-7,-10,-10,-12,-12,-14],
	"lower":[-13,-11,-11,-10,-10,-8,-8,-6],
	"proud":[-6,-7,-7,-12,-12,-14,-14,-16],
	"heave":[-7,-8,-11,-13,-14,-14,-14,-14],
	"raise":[-7,-8,-11,-14,-15,-15,-14,-14],
	"pass":[-14,-15,-15,-15,-14,-15,-15,-15],
	"rung":[-14,-15,-15,-15,-14,-15,-15,-15],
}
const SWAY := [0,1,1,0,0,-1,-1,0]

# 0 Standard. 1 Strap. 2 Open. 3–8 Chin and nose guards for raised arms.
const PROFILE := {
	"carry":[0,0,0,0,0,0,0,0],
	"hold":[0,0,0,0,0,0,0,0],
	"lift":[2,2,2,8,8,7,7,0],
	"lower":[0,7,7,8,8,2,2,2],
	"proud":[2,2,2,0,0,5,5,3],
	"heave":[2,6,4,0,5,5,0,0],
	"raise":[2,6,4,5,3,3,0,0],
	"pass":[1,1,1,1,1,1,1,1],
	"rung":[2,2,2,2,2,2,2,2],
}

static func aboard(w) -> bool:
	return w.floor_i > 0 and w.game != null and w.game.base != null and w.game.base.uses_voyage_art()

static func amount(w) -> int:
	if w.ai.state == S.HAUL_MOVE:
		return w.ai.haul_recipe.get("in",{}).get(w.carrying,1)
	if w.ai.state in [S.REPAIR_MOVE, S.REFUEL_MOVE]:
		return 1
	return w.carry_n

static func content(w) -> int:
	if w.carrying < 0 or w.carrying == I.CARCASS or w.ai == null or not aboard(w): return -1
	if w.ai.state == S.HAUL_MOVE:
		var items: Dictionary = w.ai.haul_recipe.get("in",{})
		if items.has(I.WOOD) and items.has(I.VINE): return TYPES.find("bind")
		if items.has(I.WOOD) and items.has(I.IRON): return TYPES.find("fit")
	if w.carrying == I.IRON_ORE and amount(w) > 1: return TYPES.find("ore_heap")
	if w.carrying == I.IRON and amount(w) > 1: return TYPES.find("ingots")
	return TYPES.find(GOODS.get(w.carrying,"pack"))

static func detail(w, status: String) -> String:
	# Preserve all priority, retreat, rescue and exceptional messages.
	if w.carrying < 0 or not aboard(w) or status != CharacterAI.STATE_TEXT.get(w.ai.state): return status
	var destination := ""
	var qty := amount(w)
	var title: String = SHORT.get(w.carrying,GameData.ITEM_NAMES.get(w.carrying,"荷物"))
	match w.ai.state:
		S.HAUL_MOVE:
			var items: Dictionary = w.ai.haul_recipe.get("in",{})
			destination = "厨房" if w.ai.haul_recipe.get("id") == "cook" and w.game.base.room_slot("mess") != "" else "加工室"
			if items.size() > 1:
				var parts := PackedStringArray()
				qty = 0
				for item in items:
					parts.append("%s%d" % [SHORT.get(item,GameData.ITEM_NAMES.get(item,"材料")),items[item]])
					qty += int(items[item])
				var list := "・".join(parts) + " → " + destination
				if GameData.font().get_string_size(list,HORIZONTAL_ALIGNMENT_LEFT,-1,12).x <= 150.0:
					return list
				title = "材料"
		S.REFUEL_MOVE: destination = "機関室"
		S.REPAIR_MOVE: destination = "修理へ"
		S.XFER_MOVE: destination = "作業場" if w.ai.xfer_dir == "to_workshop" else "倉庫"
		S.MOVE_TO_STORAGE, S.STORE: destination = "倉庫"
		_: return status
	return "%s×%d → %s" % [title,qty,destination]

static func draw(c: CanvasItem, box: Rect2, mode: String, frame: int, row: int) -> void:
	if row < 0 or not BOX_Y.has(mode): return
	var x := 11
	if mode == "pass" or mode == "rung": x = SWAY[frame] - (12 if mode=="pass" else 0)
	var src := Rect2(PROFILE[mode][frame]*16,14*row,16,14)
	var scale := absf(box.size.x)/64.0
	var top := Vector2(32-8 + (-x if box.size.x<0 else x),44-12+BOX_Y[mode][frame])
	var dst := Rect2(box.position + top * scale,src.size * scale)
	if box.size.x<0: dst.size.x *= -1
	c.draw_texture_rect_region(GameData.tex("res://assets/crew_side/cargo.png"),dst,src)

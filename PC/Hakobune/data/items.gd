class_name ItemDB
extends RefCounted
## アイテムの情報（名前・分類・色・使い道・入手先）。アイコンの絵は GameData.item_tex（assets/resources。差し替えられる素材）。
## 数量は Inventory（倉庫）・BaseProcessor.stock（作業場）が持つ。ここは「アイテムとは何か」だけ。
## 装備品・特殊アイテム・個体差のあるアイテムを足すときは、ItemStack の data（個体ごとの情報）を使う（scripts/item_stack.gd）。
## 加工・建設はレシピと設備から数える。現地の採取先や専用の使い道は sources_of に補う。

## 分類（インベントリの並び順・色。増減してよい）
const CATEGORIES := ["素材", "加工品", "食料", "燃料", "道具", "武器", "仕事補助"]
const CATEGORY_COLORS := {
	"仕事補助": Color("c9b68b"),
	"武器": Color("c9a6f2"), "素材": Color("d9b36b"), "加工品": Color("9fb8de"), "食料": Color("8fd68f"), "燃料": Color("f29a56"), "道具": Color("c9a6f2"),
}
## インベントリに並べる順（分類の順）
const ORDER := [
	GameData.Item.ARMOR_PLATE_KIT, GameData.Item.RECOVERY_WINCH,
	GameData.Item.MEAT, GameData.Item.HIDE, GameData.Item.CARAPACE, GameData.Item.MACHINE_PARTS,
	GameData.Item.TIDE_FLAX, GameData.Item.PRISM, GameData.Item.HORN_CHIP, GameData.Item.VINE, GameData.Item.THORN_CREEL,
	GameData.Item.BONE, GameData.Item.FAT, GameData.Item.WOOD, GameData.Item.STONE, GameData.Item.IRON_ORE,
	GameData.Item.IRON, GameData.Item.REPAIR_KIT, GameData.Item.BED_PACK, GameData.Item.STORAGE_BOX, GameData.Item.WORKBENCH_PACK, GameData.Item.SUPPLY_CACHE_PACK, GameData.Item.STORAGE_UPGRADE_PACK, GameData.Item.PARALLEL_BENCH_PACK, GameData.Item.FOOD, GameData.Item.FUEL,
	GameData.Item.WOOD_PICK, GameData.Item.WOOD_AXE, GameData.Item.HAMMER, GameData.Item.PICKAXE, GameData.Item.ADV_PICK, GameData.Item.AXE, GameData.Item.IRON_AXE, GameData.Item.SIMPLE_SPEAR, GameData.Item.RIFLE, GameData.Item.HAUL_FRAME, GameData.Item.HANDCART,
]


## インベントリに出るアイテム（獲物 CARCASS は運搬中の物で、倉庫には入らない）
static func all() -> Array:
	return ORDER.duplicate()


static func name_of(item: int) -> String:
	return GameData.ITEM_NAMES.get(item, "?")


static func tex(item: int) -> Texture2D:
	return GameData.item_tex(item)


static func category_of(item: int) -> String:
	if item in GameData.SUPPORT_ITEMS: return "仕事補助"
	if item in GameData.WEAPON_ITEMS:
		return "武器"
	if item in GameData.TOOL_ITEMS:
		return "道具"
	if item == GameData.Item.FOOD:
		return "食料"
	if item == GameData.Item.FUEL:
		return "燃料"
	if item in GameData.PRODUCT_ITEMS:
		return "加工品"
	return "素材"


static func color_of(item: int) -> Color:
	return CATEGORY_COLORS[category_of(item)]


## 並び順の番号（小さいほど前）。表にないアイテムは最後
static func order_of(item: int) -> int:
	var i := ORDER.find(item)
	return i if i >= 0 else ORDER.size() + item


## そのアイテムを材料に使うもの [{"kind": "recipe" | "build", "id": …, "name": …, "out": 作るアイテム（建設は -1）}]
static func uses_of(item: int) -> Array:
	var l: Array = []
	for r in GameData.RECIPES:
		if r["in"].has(item):
			l.append({"kind": "recipe", "id": r["id"], "name": r["name"], "out": int(r["out"])})
	for id in FacilityDB.ids():
		if FacilityDB.def(id)["cost"].has(item) or FacilityDB.packed_item_of(id) == item:
			l.append({"kind": "build", "id": id, "name": "%sの建設" % FacilityDB.name_of(id), "out": -1})
	return l


## そのアイテムを作るレシピ（加工で作れる物）
static func makers_of(item: int) -> Array:
	var l: Array = []
	for r in GameData.RECIPES:
		if int(r["out"]) == item:
			l.append(r)
	return l


## 持ち物ではこの札だけが1行で並ぶ。現地製作や売却もここに短く添える。
static func sources_of(item: int) -> Array:
	var l: Array = []
	match item:
		GameData.Item.VINE:
			l.append_array(["翡翠の谷の林", "巨樹の森床の外周", "棘よけ籠の材料"])
		GameData.Item.THORN_CREEL:
			l.append("巨樹のうろに入れる")
		GameData.Item.TIDE_FLAX:
			l.append_array(["翡翠の谷の水辺", "白潮の干潟", "浮桟橋・澄晶刃の材料"])
		GameData.Item.PRISM:
			l.append_array(["翡翠の谷", "白潮の干潟", "晶柱を掘る", "澄晶刃・面布の材料"])
		GameData.Item.HORN_CHIP:
			l.append_array(["翡翠の谷", "風鳴りの段丘", "イワヤギ", "売値 %d Cr" % TownDB.SELL[item]])
		GameData.Item.CARAPACE:
			l.append_array(["翡翠の谷", "旧採石場", "トゲムシ", "売値 %d Cr" % TownDB.SELL[item]])
		GameData.Item.MACHINE_PARTS:
			l.append_array(["はじまりの街の市場", "キャリーボットの修理用"])
		GameData.Item.RECOVERY_WINCH:
			l.append_array(["はじまりの街の市場", "旧採石場で荷台をつなぐ"])
	if item in GameData.PACKED_ITEMS: l.append("設備の撤去（完成品）")
	if item in GameData.GROUND_ITEMS:
		l.append("採取")
	if item in GameData.CREATURE_ITEMS and item != GameData.Item.CARAPACE:
		l.append("狩猟")
	if not makers_of(item).is_empty():
		l.append("加工")
	return l

## 選択詳細用。効果値は実処理と同じ定義から読み、平常HUDには増やさない。
static func effect_text(item: int) -> String:
	if item == GameData.Item.VINE:
		return "翡翠の谷の林や湿地、巨樹の森床の外周で採れる。木材と編んで棘よけ籠に。"
	if item == GameData.Item.THORN_CREEL:
		return "舟に届くと次の旅から自動で持ち出す。巨樹のうろに入れ、赤実の食料6個を1人で運べる。谷のとげの赤実も採れる。"
	if item == GameData.Item.TIDE_FLAX:
		return "翡翠の谷の水辺や白潮の干潟で採れる。干潟で浮桟橋や澄晶刃を作る材料。"
	if item == GameData.Item.PRISM:
		return "翡翠の谷では鉄製ピッケルで晶柱を掘る。白潮の干潟では磯靴も必要。干潟の澄晶刃や森の面布の材料。"
	if item == GameData.Item.HORN_CHIP:
		return "翡翠の谷や風鳴りの段丘でイワヤギが落とす。拾って舟に届けると街の市場で売れる。"
	if item == GameData.Item.CARAPACE:
		return "翡翠の谷や旧採石場でトゲムシが落とす。谷では探索中に拾えることも。街の市場で売れる。"
	if item == GameData.Item.MACHINE_PARTS:
		return "はじまりの街の市場で買える。森の廃工場でキャリーボットを直すのに1個必要。"
	if item == GameData.Item.RECOVERY_WINCH:
		return "はじまりの街の市場で買って装備。旧採石場で荷台をつなぐと、積める重さが%d増える。ウインチの重さは%d。" % [VehicleLoadout.TOW_GAIN, CargoDB.size_of(item)]
	if item == GameData.Item.ARMOR_PLATE_KIT:
		return "ワークベンチで製作し倉庫へ収納後、V（改造）で比較→確定すると1個消費して左右共通の鉄板装甲を装着。重量20・防御4（仮）。皮は道路のドードー狩猟、鉄は鉄鉱石の精錬で入手。取消では消費しません。"
	if GatherDB.is_tool_item(item):
		var parts: Array[String] = []
		for kind in GatherDB.POINTS:
			if GatherDB.slot_of_point(kind) == GatherDB.slot_of_tool(item):
				parts.append(GatherDB.result_text(kind, item, int(GatherDB.tool_def(item)["need_rank"]), 1.0))
		return "作業台で製作→Cで装備（自動割当も可）。適性を満たす場合の基準値：" + " ／ ".join(parts) + "。上位道具ほど同じ時間で多く採取。残量・袋・積載の空きまで。"
	match item:
		GameData.Item.HANDCART:
			return "背負いフレームを材料に製作。Cの仕事補助枠へ装備し、一人で採取・運搬を8個まで運びます。重量35は装備中も計上。荷物・予約は保持し次の便から反映。拠点容量は増えません。"
		GameData.Item.STORAGE_UPGRADE_PACK:
			return "収納ボックス設置後の一段階補強。Bで建設し容量+120、最大1段階。撤去には返却品と縮小後の空きが必要です。"
		GameData.Item.PARALLEL_BENCH_PACK:
			return "Bで増設すると加工枠1→2。一人一作業で、二人いれば同時に別の注文を加工。まとめ注文の直列加工とは別です。"
		GameData.Item.HAUL_FRAME:
			return "Cの仕事補助枠で装備。採取袋・倉庫⇄作業場の1便を%d→%d個にします（調整用）。今の荷物・予約は保持し、次の便から反映。拠点容量は増えません。重量%dは装備中も計上。" % [GatherDB.CARRY_MAX, GameData.HAUL_FRAME_LIMIT, CargoDB.size_of(item)]
		GameData.Item.WORKBENCH_PACK:
			return "撤去した完成品。Bで材料・作業台なしで再設置できます。未設置重量%d、設置後は重量対象外。設置枠・加工室は必要です。" % CargoDB.size_of(item)
		GameData.Item.SUPPLY_CACHE_PACK:
			return "撤去した完成品。Bで材料・作業台なしで再設置できます。設置時だけ疲労蓄積−8%%。未設置重量%d。応急修理板を別途取り出すことはできません。" % CargoDB.size_of(item)
		GameData.Item.BED_PACK:
			return "設置後に1人が眠れます（最大%d台）。基礎回復は疲労−%.1f/秒・HP＋%.1f/秒。簡易休憩はその%d%%。部屋の補正が加わり、拠点HP%d未満では疲労回復が半減します。未設置は重量%d、設置後は重量対象外。" % [FacilityDB.max_of("bed"), CrewStatusDB.FATIGUE_REST_RATE, CrewStatusDB.HP_REST_RATE, roundi(CrewStatusDB.REST_IN_PLACE_RATE*100), GameData.PART_BAD, CargoDB.size_of(item)]
		GameData.Item.STORAGE_BOX:
			return "設置1個で積載容量＋%d（最大%d個）。未設置は重量%dで、容量は増えません。設置後は重量対象外。" % [FacilityDB.def("cargo_rack")["capacity_bonus"], FacilityDB.max_of("cargo_rack"), CargoDB.size_of(item)]
		GameData.Item.SIMPLE_SPEAR:
			return "Cの個体情報で装備すると、本人の迎撃攻撃＋%d%%。狩猟や他の仲間には加算されません。重量%dは装備中も計上します。" % [roundi((GameData.SIMPLE_WEAPON_MULT-1.0)*100), CargoDB.size_of(item)]
		GameData.Item.RIFLE:
			return "個体詳細で装備すると、220pxの距離を保って射撃します。近接槍より威力は低めですが、敵へ近寄らず戦えます。重量%dは積載量に計上されます。" % CargoDB.size_of(item)
		GameData.Item.REPAIR_KIT:
			return "1枚で部位の耐久＋%.1f（上限100）。右上の使用ボタンは、居住区・走行装置・加工設備のうち最も傷んだ未予約部位を自動選択。燃料・仲間HPは回復しません。" % GameData.REPAIR_AMOUNT
	return ""

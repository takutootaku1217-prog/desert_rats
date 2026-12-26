extends RefCounted
## A guide for the first round trip. Quotes, storage, travel and cargo remain
## the authority. These functions do not place orders or modify any resources.

const ORE := GameData.Item.IRON_ORE

static func split_plan(free_ore: int, credits: int) -> Dictionary:
	var ore_cost := TownDB.WINCH_ORE
	var cash_cost := TownDB.WINCH_PRICE
	var unit := int(TownDB.SELL[ORE])
	var sale := ceili(float(maxi(0,cash_cost-credits))/float(unit))
	return {
		"sale": sale,
		"ore_needed": ore_cost+sale,
		"short": maxi(0,ore_cost+sale-free_ore),
	}

static func street_text(location: String, free_ore: int, credits: int, tested := false, towing := false) -> String:
	match location:
		"equipped":
			if towing and tested: return "荷台を牽引して帰還しました。積載上限が増えています。"
			if towing: return "荷台連結中。街の市場で切り離せます。"
			return "ウインチ装備済み。C 古い採石場で車輪付き荷台を連結しよう。"
		"warehouse":
			return "ウインチが倉庫に到着。「ウインチを見る」から車体に装備しよう。"
		"elsewhere":
			return "ウインチは所持済み。倉庫に戻してから装備できます。"
	var p := split_plan(free_ore,credits)
	if p.short > 0:
		if p.sale > 0 and free_ore >= TownDB.WINCH_ORE:
			return "ウインチ用の鉄鉱石は確保済み。代金は売却か街の小口依頼で得られます。"
		return "舟の作業台をLv.2にすると鉄製ピッケルを作れます。回収ウインチの材料も同じ採石場で拾えます。"
	if p.sale > 0:
		return "ウインチなら鉄鉱石を%d個売り、購入用に%d個残せます。代金は小口依頼でも得られます。" % [p.sale,TownDB.WINCH_ORE]
	return "材料と代金がそろった。「ウインチを見る」から購入できます。"

static func sale_text(free_ore: int, credits: int, sold: int, payment_delta: int) -> String:
	var remaining := free_ore-sold
	var after := credits+payment_delta
	if remaining < TownDB.WINCH_ORE:
		return "この売却後は、ウインチの購入用の鉄鉱石があと%d個必要です。" % (TownDB.WINCH_ORE-remaining)
	if after >= TownDB.WINCH_PRICE:
		return "売却後、鉄鉱石%d個と%d Crで回収ウインチを購入できます。" % [TownDB.WINCH_ORE,TownDB.WINCH_PRICE]
	return "購入用の鉄鉱石は残ります。代金はあと%d Cr必要です。" % (TownDB.WINCH_PRICE-after)

static func field_text(work: Dictionary, location: String, free_ore: int, credits: int) -> String:
	if work.get("towing",false):
		return "荷台連結中。積載が許す限り、もう1作業するか、この荷で帰れます。"
	if int(work.last_loaded) <= 0:
		return str(work.reason)
	if int(work.ground) <= 0 or int(work.room) <= 0:
		return "%d個を車載。『今すぐ撤退』でこの荷を持ち帰れます。" % work.cargo
	if location=="warehouse":
		return "%d個を車載。ウインチは倉庫で装備を待っています。" % work.cargo
	if location=="elsewhere":
		return "%d個を車載。所持済みのウインチは、倉庫に戻してから装備できます。" % work.cargo
	if split_plan(free_ore+int(work.cargo),credits).short == 0:
		return "購入に回せる荷がそろった。今帰るか、現地でもう1作業して余分に稼ぐか選べます。"
	return "%d個を車載。購入を目指すならもう1作業。今の荷だけで帰ることもできます。" % work.cargo

static func return_text(work: Dictionary) -> String:
	if work.get("towing",false):
		return "荷台を牽引。直近1作業は%d個車載、この便の鉄鉱石は%d個入庫。" % [work.last_loaded,work.banked]
	if int(work.jobs) <= 0: return ""
	return "直近1作業で%d個車載。この便の鉄鉱石は%d個入庫。材料を持ってA街の市場へ。" % [work.last_loaded,work.banked]

extends RefCounted
## One persistent set of harvestable sites. A cache of sightings belongs to the crew,
## not the camera. Consumed loose loot is never treated as a growing plant.
const I := GameData.Item
const View := preload("../valley/view.gd")
const CELL := 256
const NO_SPACE := "バッグがいっぱいです"
const MINES := ["granite", "moss", "vein", "rich", "crystal", "core"]
const TREES := ["oak", "fir", "maple"]
const LOOSE := {I.MEAT:"meat", I.CARAPACE:"shell", I.HORN_CHIP:"horn", I.WOOD:"wood", I.STONE:"stone",
	I.IRON_ORE:"ore", I.TIDE_FLAX:"flax", I.PRISM:"gem", I.FOOD:"berries", I.VINE:"vine"}
# Item, name, hits, base yield, tool tier, seconds before regrowth.
const TYPES := {
	"oak":[I.WOOD,"カシの木",3,3,1,180], "fir":[I.WOOD,"モミの木",3,3,1,180],
	"maple":[I.WOOD,"カエデ",3,3,1,180], "twig":[I.WOOD,"流木",1,1,1,180],
	"granite":[I.STONE,"大岩",4,3,1,180], "moss":[I.STONE,"こけ岩",4,3,1,180],
	"pebble":[I.STONE,"小石",1,1,1,180], "vein":[I.IRON_ORE,"鉄の岩",4,3,1,360],
	"rich":[I.IRON_ORE,"硬い鉄の岩",4,6,2,540], "crystal":[I.PRISM,"晶柱",5,2,2,540],
	"core":[I.PRISM,"深層晶柱",6,3,3,540], "fruit":[I.FOOD,"赤実",1,2,1,180],
	"bower":[I.FOOD,"とげの赤実",1,3,1,360], "rush":[I.TIDE_FLAX,"潮麻の株",2,2,1,180],
	"vinebud":[I.VINE,"結び蔓",1,1,1,360]
}
const ANCHORS := [
	[1088,5800,"vein"], [1052,5696,"oak"], [755,5890,"maple"], [700,5710,"granite"],
	[1045,5912,"moss"], [1536,5696,"rich"], [1480,6208,"crystal"], [1616,6304,"fruit"],
	[2760,4620,"crystal"], [8300,2440,"core"], [10300,5700,"core"],
	[1512,5928,"vein"], [1696,5868,"vein"], [890,5564,"fir"], [746,5590,"fruit"],
	[652,5816,"twig"], [950,5936,"pebble"], [946,6044,"oak"], [845,6016,"maple"],
	[960,5682,"twig"], [817,5660,"pebble"], [944,5490,"fir"], [1076,5520,"moss"]
]
const ZONES := {
	"dock":["oak","twig","maple","granite","fruit"],
	"meadow":["oak","maple","pebble","fruit","twig","granite"],
	"forest":["oak","maple","fruit","fir","oak","bower","fir","vinebud","fruit"],
	"river":["twig","pebble","moss","rush","twig"],
	"lake":["rush","fruit","maple","moss","twig"],
	"rock":["moss","vein","granite","rich","vein","granite"],
	"cliff":["moss","granite","rich","vein"],
	"falls":["rush","vein","moss","granite"],
	"cave":["vein","crystal","rich","core"],
	"marsh":["rush","vinebud","rush","bower","moss"],
	"plateau":["fir","vein","rich","moss","fruit"],
	"ruin":["rich","granite","vinebud","vein","moss"]
}
var f
var all: Array = []
var bins := {}
# Natural sites keep their original indices forever. Only ephemeral, empty
# parcels are recyclable. A former corpse dictionary still held by the
# ecology or the return receipt must never become another parcel.
var loose_rows:=PackedInt32Array()
var populated:=false
var timers := {}
var scan_in := 0.0
var reports := {}
var found := 0
var previous_report := -10.0

func _init(field):
	f = field

func setup(data: Dictionary) -> void:
	if data.is_empty():
		_generate()
	else:
		for row in data.sites:
			var n := _add(Vector2(row[0],row[1]), row[2], row[3], row[4])
			n.hp = row[5]
			n.empty = n.hp == 0
			n.known = row[6]
			n.seen_empty = row[7]
			n.seen_amount = row[8]
			n.cycle = row[9]
			if n.known:
				found += 1
				reports[n.art] = true
			if n.empty:
				timers[all.size()-1] = row[10]
	_recover()
	_scan()
	populated=true

func _generate() -> void:
	# These introductory sites and landmark rewards are stable across saves.
	# The rest are jittered, clustered and sampled by habitat exactly once.
	for a in ANCHORS:
		_add(Vector2(a[0],a[1]), a[2], TYPES[a[2]][3], 0)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(f.seed_value) ^ 947583
	for y in 30:
		for x in 50:
			var center := Vector2(128 + x*256, 120 + y*240)
			var area: String = f.terrain.zone(center)
			var count := 1
			match area:
				"forest": count = rng.randi_range(3,6)
				"rock","marsh","ruin","plateau","river","lake": count = rng.randi_range(1,3)
				"meadow": count = rng.randi_range(0,2)
			for j in count:
				var p := center + Vector2(rng.randi_range(-88,88), rng.randi_range(-87,87))
				if Rect2(620,5350,590,730).has_point(p): continue
				if not f.terrain.harvest_ground(p): continue
				if not nearby(Rect2(p-Vector2(68,64),Vector2(136,128))).is_empty(): continue
				var choices: Array = ZONES.get(f.terrain.zone(p), ZONES.meadow)
				var art: String = choices[rng.randi_range(0, choices.size()-1)]
				var q := rng.randi_range(0,9)
				var quality := 1 if q==0 else (-1 if q<3 else 0)
				if art in ["twig","pebble","vinebud","rich"]: quality = 0
				_add(p,art,int(TYPES[art][3])+quality,quality)
	print("ROAM sites ",all.size()," seed=",f.seed_value)

func _discardable()->int:
	for k in loose_rows:
		var prev:Dictionary=all[k]
		if not prev.empty:continue
		if (f.selected=="node" and f.target==k) or (f.hover=="node" and f.hover_id==k):continue
		var pending:=false
		for r in f.jobs.state:
			if r.job.get("type")=="work" and r.job.get("k",-1)==k:pending=true
			if r.animation in ["mine","gather"] and r.swing==k:pending=true
			for job in r.queue:
				if job.get("type")=="work" and job.get("k",-1)==k:pending=true
		if pending:continue
		for r in f.jobs.state:r.ignore.erase(k)
		var cell:=Vector2i(prev.pos/CELL)
		bins[cell].erase(k)
		if bins[cell].is_empty():bins.erase(cell)
		if prev.known:found-=1
		return k
	return -1

func _add(p: Vector2, art: String, amount: int, quality: int) -> Dictionary:
	var loose := not TYPES.has(art)
	var meta: Array = TYPES.get(art,[])
	if loose:
		var item: int = LOOSE.find_key(art)
		meta = [item, f.item_name(item),1,amount,1,0]
	var title: String = meta[1]
	if quality>0: title = "豊かな" + title
	var n := {"pos":p, "art":art, "name":title, "item":meta[0], "amount":amount,
		"hp":meta[2], "maximum":meta[2], "known":false, "empty":false,
		"tier":meta[4], "loose":loose, "quality":quality, "period":0.9, "cycle":0,
		"seen_empty":false, "seen_amount":0, "hit_at":-10.0}
	var cell := Vector2i(p/CELL)
	var index:=_discardable() if loose and populated else -1
	if index<0:
		index=all.size()
		all.append(n)
		if loose:loose_rows.append(index)
	else:all[index]=n
	if not bins.has(cell):bins[cell]=[]
	bins[cell].append(index)
	return n

func nearby(area: Rect2) -> Array:
	var first := Vector2i(area.position / CELL)
	var last := Vector2i(area.end / CELL)
	var result := []
	for y in range(first.y,last.y+1):
		for x in range(first.x,last.x+1):
			for idx in bins.get(Vector2i(x,y),[]):
				var site:Dictionary=all[idx]
				if site.loose and site.empty:continue
				if area.has_point(site.pos):result.append(idx)
	return result

func _scan() -> void:
	for c in f.crew:
		for k in nearby(Rect2(c.pos - Vector2(410,410),Vector2(820,820))):
			var n: Dictionary = all[k]
			if c.pos.distance_squared_to(n.pos)>370.*370. or not f.visible_at(n.pos): continue
			n.seen_empty = n.empty
			n.seen_amount = 0 if n.empty else n.amount
			if n.known: continue
			found += 1
			n.known = true
			if not reports.has(n.art) and n.art in ["vein","rich","core","crystal","bower","rush"]:
				if f.clock - previous_report > 4.0:
					f.report("%sが%sを発見" % [c.name,n.name], n.pos)
					previous_report = f.clock
				reports[n.art] = true

func _recover() -> void:
	for k in timers.keys():
		if f.elapsed < timers[k]: continue
		var n: Dictionary = all[k]
		# Time away counts before the first view. Otherwise a lookout
		# permanently suppresses every patch around the landing.
		if populated and f.visible_at(n.pos): continue
		if not populated and f.crew.any(func(c): return c.pos.distance_squared_to(n.pos)<1600): continue
		# An occupied patch stays bare. No visible pop-in near workers.
		if f.boxes.any(func(b): return b.pos.distance_squared_to(n.pos)<1600): continue
		n.hp = n.maximum
		n.empty = false
		n.cycle += 1
		timers.erase(k)

func tick(dt: float) -> void:
	scan_in -= dt
	if scan_in > 0: return
	scan_in = .10
	_recover()
	_scan()

func reason(k: int, i: int) -> String:
	if k<0 or k>=all.size(): return "集めるものを選ぼう"
	var n: Dictionary = all[k]
	if not n.known: return "近くへ行って確かめよう"
	if n.empty or n.seen_empty: return "ここは集め終わりました"
	if n.art=="bower" and not f.creel: return "棘よけ籠が必要です"
	if f.pick(i) < n.tier:
		return "澄晶刃が必要です" if n.tier==3 else "鉄製ピッケルが必要です"
	if f.crew[i].bag.space_for(n.item)==0: return NO_SPACE
	return ""

func hit(k: int, i: int) -> bool:
	if not reason(k,i).is_empty(): return false
	var n: Dictionary = all[k]
	if f.crew[i].pos.distance_to(n.pos)>72: return false
	var damage := 1
	if n.art in MINES:
		var grade: int = f.pick(i)
		if grade==3: damage = 2
		elif grade==2 and n.hp==n.maximum: damage = 2
		if f.main.workers[i].tools.get("mine",-1)==GameData.Item.ADV_PICK: damage += 1
		var bonus: int = f.wild.dig_bonus(i)
		if bonus>0:
			damage += bonus
			f.wild.assist(i,n.pos)
	n.hp = maxi(0,n.hp-damage)
	n.hit_at = f.clock
	if "cues" in f:f.cues.strike(n.pos,n.art)
	if n.hp>0: return false
	# Fill the last slot exactly. A partial ground bundle keeps its identity.
	# For a freshly felled tree/rock, store the remainder as normal loose
	# loot on the same tile. Do not reduce the yield after regrowth.
	var bag = f.crew[i].bag
	var taken := mini(n.amount,bag.space_for(n.item))
	if taken<n.amount:
		if n.loose:
			n.amount-=taken
			n.seen_amount=n.amount
			n.hp=n.maximum
			bag.stock.add(n.item,taken)
			return true
		var remainder:=_add(n.pos,LOOSE[n.item],n.amount-taken,0)
		remainder.known=true
		remainder.seen_amount=remainder.amount
		found+=1
		var job:Dictionary=f.jobs.state[i].job
		if job.get("type")=="work" and job.k==k:
			job.k=all.find(remainder)
			job.erase("stand")
	n.empty = true
	n.seen_empty = true
	n.seen_amount = 0
	if not n.loose: timers[k] = ceili(f.elapsed)+TYPES[n.art][5]
	bag.stock.add(n.item,taken)
	if n.get("keystone",false):f.scenery.free_cut()
	print("ROAM harvest ",i," #",k," ",n.art," +",taken," at ",snappedf(f.clock,.01))
	return true

func drop(p: Vector2, item: int, amount: int) -> Dictionary:
	if item not in LOOSE or amount<=0: return {}
	var spot := p
	for j in 7:
		var offset := Vector2(29,0).rotated(j*PI/3)
		var q := (p+offset).round()
		if f.terrain.walkable(q,-1,false) and nearby(Rect2(q-Vector2(13,13),Vector2(26,26))).is_empty():
			spot = q
			break
	var n := _add(spot.round(),LOOSE[item],amount,0)
	n.known = f.visible_at(spot)
	if n.known:
		n.seen_amount = amount
		found += 1
	return n

func save_data() -> Dictionary:
	var rows := []
	for k in all.size():
		var n: Dictionary = all[k]
		if n.loose and n.empty: continue
		rows.append([int(n.pos.x),int(n.pos.y),n.art,n.amount,n.quality,n.hp,n.known,
			n.seen_empty,n.seen_amount,n.cycle,timers.get(k,0)])
	return {"sites":rows}

static func valid(data) -> bool:
	if not data is Dictionary: return false
	if data.is_empty(): return true
	if not data.get("sites") is Array or data.sites.size()>10000: return false
	for row in data.sites:
		if not row is Array or row.size()!=11: return false
		if not row[2] is String or (not TYPES.has(row[2]) and not LOOSE.values().has(row[2])): return false
		for i in [0,1,3,4,5,8,9,10]:
			if not row[i] is int or (i!=4 and row[i]<0): return false
		if not row[6] is bool or not row[7] is bool: return false
		if row[0]>=12800 or row[1]>=7200 or row[3]<1 or row[3]>99 or absi(row[4])>1: return false
		if row[5]>int(TYPES.get(row[2],[0,0,1])[2]): return false
		if (row[5]==0)!=(row[10]>0) or (row[5]==0 and not TYPES.has(row[2])): return false
	return true

const Natural := preload("natural.gd")

func rect(k:int)->Rect2:
	var n:Dictionary=all[k]
	if n.art=="meat" and n.cycle>0:return Rect2(n.pos-Vector2(19,24),Vector2(38,30))
	var size:Vector2=View.SIZES[n.art]
	if not n.loose:
		size=(size*(1.+.12*n.quality)).round()
	return Natural.fit(n.art,Rect2(n.pos-Vector2(roundf(size.x*.5),size.y-3),size))

func at(p:Vector2)->int:
	# Pick the same nontransparent silhouette that is drawn, in footpoint order.
	# This avoids selecting invisible rectangles at the edges of tree crowns.
	var result:=-1
	var front:=-INF
	for k in nearby(Rect2(p-Vector2(75,12),Vector2(150,142))):
		var n:Dictionary=all[k]
		if n.empty or n.pos.y<front or not f.visible_at(n.pos):continue
		var carcass:bool=n.art=="meat" and n.cycle>0
		var touches:bool=rect(k).has_point(p) if carcass else Natural.contains("wild_bower" if n.art=="bower" else n.art,rect(k),p,f.clock-n.hit_at)
		if touches:
			result=k
			front=n.pos.y
	return result

func draw_one(c:Node2D,k:int)->void:
	var n:Dictionary=all[k]
	if not f.visible_at(n.pos):return
	var accent:bool=(f.selected=="node" and f.target==k) or (f.hover=="node" and f.hover_id==k)
	if n.art=="meat" and n.cycle>0:
		if not n.empty:f.wild.draw_carcass(c,n,accent)
		return
	var r:=rect(k)
	var covered:=false
	var art:String="wild_bower" if n.art=="bower" else n.art
	for member in f.crew:
		if Natural.covers(r,n.pos,member.pos,art):covered=true
	var opacity:float=f.cues.foliage(k,r,n.pos,art in Natural.TREES) if not n.empty and not n.loose else 1.
	Natural.paint(c,art,n.pos,r,n.hp,n.maximum,f.clock-n.hit_at,accent,covered,n.empty,n.get("hit_pos",Vector2.INF),opacity)
	if n.get("browsed_until",0.)>f.clock and not n.empty:
		var phase:float=f.clock+float(k)
		for j in 4:
			var flake:Vector2=n.pos+Vector2(-13+j*8,-2+roundf(2*sin(phase*2.+j)))
			c.draw_rect(Rect2(flake,Vector2(4,2)),Color("d6df85"))

extends RefCounted
## Contents outside the ship. Main separately serializes the warehouse.
const Relay := preload("relay.gd")
const Orchard := preload("orchard.gd")
const Pack := preload("field_pack.gd")
const KEY := "jade_valley"
const DURABILITY := {"vinebud":1,"vine":0,"fruit":1,"bower":1,"berries":0,"heartfruit":0,"rush":2,"crystal":5,"core":6,"flax":0,"gem":0,"horn":0,"oak":3,"fir":3,"maple":3,"granite":4,"moss":4,"vein":4,"rich":4,"bedrock":4,
	"wood":0,"stone":0,"ore":0,"twig":0,"pebble":0,"meat":0,"shell":0}

static func pack(field) -> Dictionary:
	var root:Dictionary=field.growth.finish(field,_snapshot(field))
	var forest:Dictionary=root.get("grove",{})
	if field.grove and field.orchard:
		var state:Dictionary=field.orchard.save_data()
		if not state.is_empty(): forest["orchard"]=state
	return root

static func _snapshot(field) -> Dictionary:
	var here:=area(field)
	here["boots"]=field.boots
	here["tip"]=field.tip
	here["veil"]=field.veil
	if not field.wind and not field.tidal and not field.grove:
		for key in ["wind","tide","grove"]:
			if field.root_visit.has(key): here[key]=field.root_visit[key].duplicate(true)
		return here
	# A single crew inventory travels with the ship. Each area keeps only
	# its own resources, wildlife, relay and equipment.
	var root:Dictionary=field.root_visit.duplicate(true)
	root["packs"]=here.packs
	root["boots"]=field.boots
	root["tip"]=field.tip
	root["veil"]=field.veil
	here.erase("veil")
	here.erase("boots")
	here.erase("tip")
	here.erase("packs")
	if field.grove:
		root["grove"]=here
		return root
	here["board"]=field.paths.bridged
	if field.tidal:
		root["tide"]=here
		return root
	if field.goat_gone: here["goat_gone"]=true
	here["wheels"]=field.wheels
	here["receipts"]=field.wind_receipts
	root["wind"]=here
	return root


static func area(field) -> Dictionary:
	var rows := []
	for s in field.resources:
		rows.append([int(s.pos.x), int(s.pos.y), s.art, s.amount, s.hp])
	var state := {"spots":rows,"joined":field.joined,"loosened":field.loosened}
	state["packs"] = [field.packs[0].save_data(), field.packs[1].save_data()]
	# Presence of relay distinguishes migrated saves from a cleared deposit.
	state["relay"] = {"site":field.relay.site,"stock":field.relay.stock}
	if field.relay.armed and not field.defeated and not field.joined: state.relay["armed"] = true
	if field.defeated: state["defeated"] = true
	if field.trained: state["trained"] = true
	return state


static func valid(save) -> bool:
	if not save is Dictionary or not save.get("spots") is Array or save.spots.size() > 40:
		return false
	if not save.get("joined") is bool or not save.get("loosened") is bool or (save.loosened and not save.joined):
		return false
	for key in ["defeated","trained"]:
		if save.has(key) and not save[key] is bool: return false
	if save.get("defeated",false) and save.joined: return false
	if save.get("trained",false) and not save.joined: return false
	if not save.get("boots",false) is bool or not save.get("tip",false) is bool: return false
	if save.get("tip",false) and not save.get("boots",false): return false
	if not save.get("veil",false) is bool or not preload("regrowth.gd").valid(save.get("growth",{})): return false
	for k in ["grove","wind","tide"]:
		if save.get(k) is Dictionary and save[k].has("veil"): return false
	if save.has("grove"):
		var forest=save.grove
		if not forest is Dictionary or ["wind","tide","grove","packs","boots","tip","board","wheels"].any(func(k):return forest.has(k)):return false
		if forest.has("orchard") and not Orchard.valid(forest.orchard):return false
		if not valid(forest):return false
	if save.has("tide"):
		var shore = save.tide
		if not shore is Dictionary or ["wind","tide","grove","packs","boots","tip"].any(func(k): return shore.has(k)): return false
		if not shore.get("board") is bool or not valid(shore): return false
	if save.has("wind"):
		var w = save.wind
		if not w is Dictionary or ["wind","tide","grove","packs","boots","tip"].any(func(k): return w.has(k)): return false
		if not w.get("goat_gone",false) is bool: return false
		if not w.get("board") is bool or not w.get("wheels") is bool: return false
		if not w.get("receipts") is int or w.receipts<0 or (w.wheels and w.receipts<3): return false
		if not valid(w): return false
	if save.has("packs"):
		if not save.packs is Array or save.packs.size()!=2: return false
		for row in save.packs:
			if not Pack.valid(row): return false
	if save.has("relay"):
		var relay = save.relay
		if not relay is Dictionary or not relay.get("site") is int or not relay.get("stock") is int: return false
		if relay.site < -1 or relay.site >= Relay.SITES.size() or relay.stock<0 or relay.stock>Relay.CAP: return false
		if relay.site<0 and relay.stock: return false
		if relay.has("armed") and (not relay.armed is bool or relay.site!=Relay.DANGER or save.joined or save.get("defeated",false)): return false
	var used := {}
	var drops := {}
	for r in save.spots:
		if not r is Array or r.size() != 5 or not r[2] is String or not DURABILITY.has(r[2]): return false
		for i in [0,1,3,4]:
			if not r[i] is int: return false
		if r[0] < 32 or r[0] > 1248 or r[1] < 24 or r[1] > 690: return false
		if r[3] < 1 or r[3] > GatherDB.CARRY_MAX or r[4] < 0 or r[4] > DURABILITY[r[2]]: return false
		if (DURABILITY[r[2]] == 0) != (r[4] == 0): return false
		if r[2]=="rich" and (not save.has("relay") or Vector2(r[0],r[1])!=Relay.HARD or r[3]!=GatherDB.CARRY_MAX): return false
		if r[2]=="horn":
			if not save.get("goat_gone",false) or drops.has("horn") or r[3]!=1: return false
			drops["horn"]=true
		if r[2] in ["meat","shell"]:
			if not save.get("defeated",false) or drops.has(r[2]) or r[3]!=1: return false
			drops[r[2]]=true
		var p := Vector2i(r[0],r[1])
		if used.has(p): return false
		used[p] = true
	return true

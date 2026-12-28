extends RefCounted
## Stored only when everyone physically reaches the ship. The old four stops
## continue to own their resources, common equipment and two shared backpacks.
const KEY := "jade_range"
const ORIGIN := "range_origin_seed"
const Growth := preload("../valley/regrowth.gd")
const Visit := preload("../valley/visit.gd")
const Pack := preload("../valley/field_pack.gd")

# The first expedition used to draw from the town simulation's global RNG.
# Allocate one independent seed at the first save or first visit. Loading a
# legacy workshop which predates the first expedition also needs a stable key.
static func origin(game)->int:
	if not game.has_meta(ORIGIN):
		var rng:=RandomNumberGenerator.new()
		rng.randomize()
		game.set_meta(ORIGIN,rng.randi_range(20,9999999))
	return int(game.get_meta(ORIGIN))

static func restore_origin(game,workshop:Dictionary)->void:
	if workshop.has(KEY):
		game.set_meta(ORIGIN,workshop[KEY].seed)
	elif workshop.has(ORIGIN):
		game.set_meta(ORIGIN,workshop[ORIGIN])
	else:
		var bytes:=var_to_bytes(workshop)
		game.set_meta(ORIGIN,20+posmod(hash(bytes),9999980))

static func valid(d) -> bool:
	if not d is Dictionary or not d.get("seed") is int or d.get("version")!=1: return false
	if d.has("landmarks") and not preload("discoveries.gd").valid(d.landmarks):return false
	for key in ["elapsed","depart"]:
		if not typeof(d.get(key)) in [TYPE_FLOAT,TYPE_INT] or d[key]<0: return false
	if not d.get("map") is String or d.map.length()!=30400: return false
	if Marshalls.base64_to_raw(d.map).size()!=22800: return false
	if not d.get("pin") is Vector2 or not d.get("places") is Dictionary: return false
	for key in d.places:
		if not key is String or not d.places[key] is Vector2:return false
	if d.has("policies"):
		if not d.policies is Array or d.policies.size()>4:return false
		for row in d.policies:
			if not row is Dictionary or not row.get("name") is String or row.get("policy") not in ["中立","積極攻撃","無抵抗","護衛"]:return false
	if d.has("extra_packs"):
		if not d.extra_packs is Array or d.extra_packs.size()>2:return false
		for pack in d.extra_packs:
			if not Pack.valid(pack):return false
	if not d.get("boxes") is Array or d.boxes.size()>5: return false
	for b in d.boxes:
		if not b is Dictionary or not b.get("pos") is Vector2 or not Rect2(0,0,12800,7200).has_point(b.pos) or not Pack.valid(b.get("bag"),GatherDB.CARRY_MAX): return false
	if not d.get("land") is Dictionary or not d.land.get("built") is Array: return false
	for k in d.land.built:
		if not k is int or k<0 or k>=4: return false
	if not d.get("wild") is Dictionary or not d.wild.get("mobs") is Array: return false
	if d.wild.has("journal") and not preload("sightings.gd").valid(d.wild.journal):return false
	if d.wild.has("clues") and not preload("sightings.gd").valid_clues(d.wild.clues):return false
	var seen:={}
	for row in d.wild.mobs:
		if not row is Array or row.size()!=14 or not row[1] is String or not row[2] is bool or not row[3] is bool: return false
		for j in [0,4,5,6,7,8,9,10,11,12,13]:
			if not row[j] is int:return false
		if row[0]<0 or row[0]>=10000 or seen.has(row[0]) or row[4]<0 or (row[3] and row[4]==0):return false
		seen[row[0]]=row
	if not preload("forage.gd").valid(d.get("nodes")):return false
	return preload("jade_ecology.gd").valid(d.wild,seen,d.nodes.get("sites",[]))

static func commit(f)->bool:
	# Close the sub-sweep expiry window before serializing either half of
	# the same corpse. A return on its last frame must not reject a save.
	f.wild.ecology.sweep(f.wild)
	var game=f.main
	var here:Dictionary=game.get_meta(Visit.KEY,{}).duplicate(true)
	if here.is_empty():
		# Use the original starter layout, including its locked ore, not an
		# empty list of spots that would look like an exhausted meadow.
		var original=load("res://scenes/valley/expedition.tscn").instantiate()
		original.prepare(game)
		here=Visit.area(original)
		original.free()
	here.packs=[f.crew[0].bag.save_data(),f.crew[1].bag.save_data()]
	var extra:Array=game.get_meta(KEY,{}).get("extra_packs",[]).duplicate(true)
	for i in range(2,f.crew.size()):
		if extra.size()<=i-2:extra.append({})
		extra[i-2]=f.crew[i].bag.save_data()
	var boxes:=[]
	for box in f.boxes: boxes.append({"pos":box.pos,"bag":box.bag.save_data()})
	# Only per-member preferences survive docking. Never revive an enemy
	# queue, a healing target, a flight order or an active block on load.
	var policies:=[]
	for i in f.crew.size():
		var member:Dictionary=f.crew[i]
		var policy:String=f.jobs.state[i].previous_policy if member.policy=="逃げろ" else member.policy
		policies.append({"name":member.name,"policy":policy})
	var data={"policies":policies,"extra_packs":extra,"version":1,"seed":f.seed_value,"elapsed":f.elapsed,"depart":game.director.elapsed,
		"map":Marshalls.raw_to_base64(f.fog.data.get_data()),"places":f.places,"pin":f.pin,
		"landmarks":f.scenery.save_data(),"nodes":f.nodes.save_data(),"land":f.terrain.save_data(),"boxes":boxes,"wild":f.wild.save_data()}
	# Work on the duplicated record only. Rejecting a snapshot must leave
	# both the original crop and the runner's credit untouched for a retry.
	var credit:=0
	if f.landed_total>f.landed_on_entry and f.work_seconds>=1.:
		if not Visit.valid(here):return false
		credit=Growth.elsewhere(here,"valley",f.work_seconds)
	if not Visit.valid(here) or not valid(data) or not SaveGame.safe(data):
		push_error("Range snapshot did not validate: field=%s shared=%s safe=%s"%[valid(data),Visit.valid(here),SaveGame.safe(data)])
		return false
	game.set_meta(KEY,data)
	game.set_meta(Visit.KEY,here)
	f.work_seconds=0.
	if credit>0:print("GROWTH exploration +",credit,"s elsewhere | shipped=",f.shipped)
	return true

extends RefCounted
## Offsite recovery. A timer belongs to a specific harvested node, never to a drop.
const SHORT := 24
const LONG := 72
const TRIP_CAP := 45
const BASIC := ["oak","fir","maple","fruit","granite","moss","vein","rush"]
const RARE := ["crystal","core","bower"]
const AREAS := ["valley","wind","tide","grove"]

var original := {}
var timers := {}
var active := 0.0
var start_units := 0
var restored := 0

static func valid(data) -> bool:
	if not data is Dictionary or data.size()>40: return false
	for key in data:
		if not key is String or key.length()>32 or not data[key] is int or data[key]<0 or data[key]>LONG:
			return false
	return true

func remember(sites:Array) -> void:
	for s in sites:
		if s.art in BASIC or s.art in RARE:
			var key:String="%s/%d/%d"%[s.art,s.pos.x,s.pos.y]
			original[key]=s

func blocked(f,s) -> bool:
	if s.item==f.ORE and f.relay.stock>0: return true
	for bag in f.packs:
		if bag.count(s.item)>0: return true
	for other in f.resources:
		if other.pos.distance_to(s.pos)<32 or (other.item==s.item and other.maximum==0 and other.art not in ["twig","pebble"]):
			return true
	return false

func enter(f,record:Dictionary) -> void:
	timers=record.get("growth",{}).duplicate()
	for k in timers.keys():
		if not original.has(k):
			timers.erase(k)
			continue
		var node=original[k]
		if timers[k]<(LONG if node.art in RARE else SHORT) or f.resources.size()>=40 or blocked(f,node): continue
		f.resources.append(node)
		timers.erase(k)
		restored+=1
	if restored: print("GROWTH restored ",restored)

func count(f) -> int:
	var n:=0
	for value in f.delivered.values(): n+=value
	return n

func tick(f,dt:float) -> void:
	if f.returning: return
	for j in [f.worker,f.encounter.job]:
		if j.target or j.held or f.bag_for(j).unloading:
			active+=dt
			return

func finish(f,root:Dictionary) -> Dictionary:
	var region:String="grove" if f.grove else ("wind" if f.wind else ("tide" if f.tidal else "valley"))
	var here:Dictionary=root if region=="valley" else root[region]
	var next:={}
	for k in original:
		var s=original[k]
		# Do not start a second cycle until the haul has cleared the site.
		if blocked(f,s):
			if timers.has(k): next[k]=timers[k]
		else:
			next[k]=timers.get(k,0)
			if f.grove and s.art=="bower" and not timers.has(k) and f.hollow.helped(f):
				next[k]=LONG-SHORT
				print("HOLLOW seed ",k," needs ",SHORT," seconds elsewhere")
	here["growth"]=next
	var credit:=elsewhere(root,region,active if count(f)>start_units else 0.)
	print("GROWTH ",region," +",credit,"s elsewhere | waiting=",next.size())
	return root

# Both valley entrances share this rule. Only touch existing, depleted
# patches in other regions. Replanting remains subject to enter()/blocked().
static func elsewhere(root:Dictionary,region:String,worked:float)->int:
	var credit:=clampi(floori(worked),0,TRIP_CAP)
	if credit==0:return 0
	for name in AREAS:
		if name==region or (name!="valley" and not root.has(name)):continue
		var other:Dictionary=root if name=="valley" else root[name]
		var elapsed:Dictionary=other.get("growth",{})
		for k in elapsed:elapsed[k]=mini(LONG,elapsed[k]+credit)
		if name=="grove" and other.has("orchard"):
			preload("orchard.gd").recover(other.orchard,credit)
	return credit

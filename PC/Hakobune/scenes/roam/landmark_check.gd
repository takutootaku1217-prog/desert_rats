extends SceneTree
## Standalone terrain regression. This headless script uses timed and spatial
## fixtures; it never opens a campaign save, grants items, or records a run.
const Land := preload("terrain.gd")
const WEST := Vector2(1068,5648)
const EAST := Vector2(1536,5648)
const GARDEN := Vector2(5260,3776)
const ATRIUM := Vector2(6600,3780)
const STONE := Vector2(1264,5648)
var crew:=[{"pos":WEST},{"pos":Vector2(884,5808)}]
var active:=0
var wild:={"all":[]}
var jobs:={}
var scenery
var elapsed:=0.0
var boots:=false
var boot_owner:=0
var veil:=false
var wheels:=false
var checks:=0
var errors:=0
var rewards:=0

class Path:
	var route:=PackedVector2Array()
	var waypoint:=0
	var resets:=0
	func reset_path():
		resets+=1
		route.clear()

func pick(i:int)->int:
	return 2 if i==0 else 1

func after_flood()->void:
	rewards+=1

func check(ok:bool,what:String)->void:
	checks+=1
	if not ok:
		errors+=1
		printerr("FAIL ",what)

func span(a:Vector2,path:PackedVector2Array)->float:
	var length:=0.
	for p in path:
		length+=a.distance_to(p)
		a=p
	return length

func _initialize():
	var land:=Land.new(self)
	scenery=self
	jobs={"state":[Path.new(),Path.new()]}
	land.setup({"built":[]})
	check(land.art!=null,"terrain atlas compiled and loaded")
	check(not land.sluice,"legacy land without sluice remains closed")
	for landmark:Array in [[WEST,"翡翠の渓流"],[Vector2(904,4632),"巨木の森"],[Vector2(2580,5720),"巨骨の草原"],
			[Vector2(2752,4938),"双瀑の峡谷"],[Vector2(2760,4620),"滝裏の洞窟"],
			[Vector2(4160,5590),"水没庭園の湖"],[ATRIUM,"水没遺跡内部"]]:
		check(land.area(landmark[0])==landmark[1],landmark[1])
		check(not land.route(Vector2(880,5800),landmark[0]).is_empty(),"reachable "+landmark[1])
	check(land.route(WEST,Vector2(2760,4620),1).is_empty(),"cave still requires pick")
	var steady:=span(WEST,land.route(WEST,EAST))
	check(steady<490. and steady>450.,"cross the stones directly")
	jobs.state[0].route=land.route(WEST,EAST)
	jobs.state[1].route=land.route(crew[1].pos,Vector2(1088,5800))
	elapsed=75.
	land.tick(.01)
	check(land.alert.contains("増水") and not land.flooded,"warning before rise")
	crew[0].pos=STONE
	elapsed=82.1
	land.tick(.01)
	check(not land.flooded and land.walkable(STONE),"crew can finish crossing")
	crew[0].pos=WEST
	wild.all=[{"pos":STONE,"dead":false}]
	land.tick(.01)
	check(not land.flooded,"let wildlife through")
	wild.all.clear()
	land.tick(.01)
	check(land.flooded and not land.walkable(STONE),"submerged stones blocked")
	check(jobs.state[0].resets==1 and jobs.state[1].resets==0,"invalidate only affected order")
	check(land.walkable(Vector2(1264,5824),0,true),"main still open to carts")
	check(land.walkable(Vector2(1264,5432)),"upper deck remains open")
	var detour:=span(WEST,land.route(WEST,EAST))
	check(detour>steady+100.,"dry detour available")
	elapsed=96.01
	land.tick(.01)
	land.tick(.01)
	check(rewards==1 and not land.flooded,"one flood reward")
	check(is_equal_approx(span(WEST,land.route(WEST,EAST)),steady),"direct route restored")
	check(not land.route(GARDEN,ATRIUM).is_empty(),"hiker access")
	check(land.route(GARDEN,ATRIUM,0,true).is_empty(),"no carts on wooden deck")
	var source:=land.floor_map.duplicate()
	check(land.open_sluice() and not land.open_sluice(),"upgrade exactly once")
	var changed:=0
	for k in source.size():
		if source[k]!=land.floor_map[k]:changed+=1
	check(changed==48,"only 24 by 2 cells change")
	check(not land.route(GARDEN,ATRIUM,0,true).is_empty(),"cart access on raised road")
	var next:=Land.new(self)
	next.setup(land.save_data())
	check(next.sluice and next.floor_map==land.floor_map and next.zones==land.zones,"sluice and habitats persist")
	check(not next.route(GARDEN,ATRIUM,0,true).is_empty(),"cart through after reload")
	check(next.speed(Vector2(2580,5822),0,true)>1.0,"cart wheel tracks")
	next.mist=true
	check(next.speed(Vector2(4176,5584),0,false)>next.speed(Vector2(4224,5576),0,false),"dry raised causeway")
	print("LANDMARK ",checks," checks, ",errors," failed. Direct / detour: ",steady," / ",detour," px, changed stones: ",changed)
	quit(0 if errors==0 else 1)

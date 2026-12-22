extends RefCounted
## The watershed consists of 400 x 225 ground cells. The same cells are used
## for manual movement, creature movement, and every crew/cart route.
const Atlas := preload("terrain_atlas.gd")
const Trails := preload("landmark_trails.gd")
const SIZE := Vector2(12800,7200)
const GRID := Vector2i(400,225)
const STEP := 32
const CAVES := [Vector2(2760,4620),Vector2(8300,2440),Vector2(10300,5700)]
const LAGOON := Vector2(6600,3780)
# Only the center seven cells of the stone crossing can be washed over.
# Each end remains solid ground. Bridge and suspension deck stay open.
const STONES := Rect2(1152,5632,224,32)
const CAUSEWAY := Rect2i(167,117,24,2)
const SURGE := 82.0
const RECESS := 96.0
const MEADOW := 0
const WATER := 1
const WALL := 2
const FOOT := 3
const BRIDGE := 4
const WADE := 5
const TUNNEL := 6
const PIT := 7
const SLAB := 8
const ISLAND := 9
const FLOODGATE := 10
const Passes := preload("passes.gd")
const PassArt := preload("pass_art.gd")
var passes := Passes.new()
const PATHS := [Vector2(1264,5824),Vector2(1264,5640),Vector2(1264,5432),Vector2(1680,4592),Vector2(2416,3040),Vector2(2704,1792),Vector2(3456,768),Vector2(6592,6400),Vector2(6464,2400),Vector2(6528,1216)]
const NAMES := {"dock":"舟の停泊地","meadow":"こもれび草原","forest":"朝露の林","river":"翡翠の河原","lake":"鏡の湖","rock":"石の庭","cliff":"切り立つ崖","falls":"雲しぶきの滝","cave":"晶石の洞窟","marsh":"霧の湿地","plateau":"風の高原","ruin":"忘れられた遺跡"}
var bridges := [Vector2(1280,6208),Vector2(2016,3904),Vector2(6656,5184),Vector2(6656,1792)]
var built:Array[int]=[]
var alert := ""
var f
var art
var trails:Trails
var floor_map := PackedByteArray()
var zones := PackedByteArray()
var zone_keys := NAMES.keys()
var grid: AStarGrid2D
var grid_kind: int = -1
var gates := []
var fords := []
var foot := []
var sluice := false
var flooded := false
var next_busy_probe := -1.0
var rise := 0.0
var winds := false
var mist := false

func _init(field):
	f = field

func setup(data:Dictionary)->void:
	# The height map is fixed. Only access flags change as tools are earned.
	floor_map.resize(GRID.x*GRID.y)
	zones.resize(floor_map.size())
	for y in GRID.y:
		var py:float=y*STEP+16
		var western:=_river_x(py)
		var eastern:=_flow(py)
		for x in GRID.x:
			var p:=Vector2(x*STEP+16,py)
			var i:=x+y*GRID.x
			var west:=absf(p.x-western)
			var east:=absf(p.x-eastern)
			var c:=_kind(p,west,east)
			floor_map[i]=c
			zones[i]=_biome(p,minf(west,east),c)
			if c==WADE: fords.append(Vector2i(x,y))
			elif c==TUNNEL:gates.append(Vector2i(x,y))
			elif c==FOOT:foot.append(Vector2i(x,y))
	passes.setup(self,data)
	for n in data.get("built",[]):
		if n is int or n is float:build(int(n))
	if data.get("sluice",false)==true:open_sluice()
	trails=Trails.new(self)
	passes.roads(self)
	art=Atlas.new(self)

func _river_x(y:float)->float:
	if y>=5152:return 1264.0+maxf(0,y-6512)*0.25
	for i in range(3,7):
		var a:Vector2=PATHS[i-1] if i>3 else Vector2(1264,5152)
		var b:Vector2=PATHS[i]
		if y>=b.y:
			var v:float=(a.y-y)/(a.y-b.y)
			return lerpf(a.x,b.x,smoothstep(0,1,v))+sin(v*TAU)*95
	return 3456.0+130*sin((y-768.0)/170.0)

func _flow(y:float)->float:
	if y>4650:return 6656.0+104*sin((y-5184.0)*PI/1216)
	return 6536.0+113*cos((y-1792)*PI/608)

func _kind(p:Vector2,w:float,e:float)->int:
	var x:=p.x
	var y:=p.y
	if x<32 or y<32 or x>SIZE.x-32 or y>SIZE.y-32:return WALL
	if y>5290 and y<6000 and x>1100 and x<1920:
		if x<1408:
			if absf(y-5824)<28:return BRIDGE
			if absf(y-5640)<18 or absf(y-5432)<18:return FOOT
			if x>1152 and x<1376:return WATER
		if x>1410 and x<1730 and (absf(y-5776)<31 or absf(y-5600)<35 or absf(y-5424)<31):return WALL
		return MEADOW
	if y>=5984 and y<=6740 and x>=1100 and x<2150:
		var island:=((p-Vector2(1632,6288))/Vector2(250,192)).length_squared()
		if island<1.0+sin(x/45.0)*.11+sin(y/33.0)*.12:return ISLAND
		if absf(y-6208)<35 and x>=1152 and x<1450:return WADE
		if island<2.35+sin(x/71.0)*.09 or w<118 or (x>1200 and x<1450 and y<6510):return WATER
	if w<118:
		if absf(y-3904)<34:return WADE
		for n in range(3,7):
			if absf(y-PATHS[n].y)<(31 if n!=4 else 18):return FOOT if n==4 else BRIDGE
		return WATER
	if ((p-LAGOON)/Vector2(1216,815)).length_squared()<1.0+0.08*sin(x/132)+0.06*sin(y/116):
		if ((p-LAGOON)/Vector2(490,250)).length_squared()<1.0: return MEADOW
		if absf(y-3780)<24 and x<6550:return FOOT
		return WATER
	if e<110:
		if absf(y-5184)<34 or absf(y-1792)<34:return WADE
		if absf(y-6400)<32 or absf(y-2400)<32 or absf(y-1216)<32:return BRIDGE
		return WATER
	for center:Vector2 in CAVES:
		if absf(x-center.x)>356 or absf(y-center.y)>288:continue
		var d:=((p-center)/Vector2(352,288)).length_squared()
		if d<0.58:return PIT
		if d<1.0:return TUNNEL if y>center.y and absf(x-center.x)<54 else WALL
	if x>9480 and x<12100 and y>3580 and y<5080:
		var lx:=x-10800
		var ly:=y-4500
		if maxf(absf(lx),absf(ly))<240:
			var q:=absf(Vector2(lx,ly*1.25).length()-193)
			if q<22 and absf(lx)>44 and absf(ly)>51:return SLAB
			return MEADOW
		var ix:=floori((x-9536)/448.0)
		var iy:=floori((y-3664)/352.0)
		var a:=int(x-9536)-ix*448
		var b:=int(y-3664)-iy*352
		var plan:=((ix*5+iy*11+ix*iy)%7)
		if plan==0:return SLAB if b<96 and a<42 else MEADOW
		if plan%2==1:b=352-b
		if plan%3==0:a=448-a
		if (a<42 and b<124+plan*21 and b!=80) or (a<270 and b<42 and a!=176):return SLAB
		if a>320 and a<368 and b>96 and b<278 and plan>2:return SLAB
		return MEADOW
	if x>3400 and y<4260:
		var rim:=absf(y-(3020+sin(x*0.003)*262))
		if rim<58 and fposmod(x+90,936)>208:return WALL
	if x>3520 and x<5880 and y>4920 and y<6810:
		if sin(x/146.0)+cos(y/99.0)>1.32:return WATER
	# Slanted ledges leave passes between the broad open spaces.
	if x>2120 or y<4380:
		var u:=fposmod(x+0.27*y,864)
		var v:=fposmod(y+0.13*x,800)
		if u<200 and v<74:return WALL
	return MEADOW

func _biome(p:Vector2,waterline:float,c:int)->int:
	var x:=p.x
	var y:=p.y
	if c==PIT or c==TUNNEL:return 8
	if c==ISLAND:return 4
	if (x>9390 and x<12200 and y>3440 and y<5200):return 11
	if absf(y-5240)<192 and absf(x-1264)<320:return 7
	if absf(y-2820)<320 and absf(x-6576)<432:return 7
	if x>3520 and x<5880 and y>4920 and y<6810:return 9
	if ((p-LAGOON)/Vector2(1570,1060)).length_squared()<1.0:return 4
	if waterline<246:return 3
	if x>3410 and absf(y-3020-sin(x*0.003)*262)<196:return 6
	if y<2770 and x>3410:return 10
	if p.distance_squared_to(Vector2(880,5800))<56250:return 0
	if x>1400 and x<3040 and y>4200 and y<5824:return 5
	if x<2300 and y<5400 or x<3800 and y<1640 or x>9200 and y<6020:return 2
	return 5 if sin(x/561.0)+cos(y/420.0) > 1.05 else (2 if sin(x/523.0)+cos(y/382.0)<-1.25 else 1)

func _cell(p:Vector2)->Vector2i:
	return Vector2i((p/STEP).floor())

func _id(a:Vector2i)->int:
	return a.y*GRID.x+a.x

func harvest_ground(p:Vector2)->bool:
	return walkable(p,-1,false) and floor_map[_id(_cell(p))] not in [FOOT,BRIDGE,WADE,TUNNEL]

func zone(p:Vector2)->String:
	return zone_keys[zones[_id(_cell(p).clampi(0,399).min(GRID-Vector2i.ONE))]]

func area(p:Vector2)->String:
	if not Rect2(Vector2.ZERO,SIZE).has_point(p):return ""
	return passes.area(p)

func frame(actor:Vector2,target:Vector2,zoom:float)->Vector2:
	return passes.frame(actor,target,zoom)

func stock_outposts()->void:
	passes.stock_outposts(self)

func same_area(a:Vector2,b:Vector2)->bool:
	return passes.same_area(a,b)

func in_sight(a:Vector2,b:Vector2)->bool:
	return passes.in_sight(a,b,sluice)

# Rock cover is local to combat. Ordinary movement, hauling and gathering
# keep using the existing walk grid. Don't let an attack strike through an
# outcrop between two adjacent actors or advance further into its centre.
const COVER := preload("encounter.gd")
func blocking_rock(a:Vector2,b:Vector2)->Vector2:
	if not "nodes" in f or not f.nodes:return Vector2.INF
	var r:float=COVER.ROCK_RADIUS
	var move:=b-a
	var region:=Rect2(a,move).abs().grow(r)
	for key in f.nodes.nearby(region):
		var site:Dictionary=f.nodes.all[key]
		if not COVER._solid_rock(site):continue
		var center:Vector2=site.pos
		if move.dot(center-a)<=0.:continue
		var hit:=Geometry2D.get_closest_point_to_segment(center,a,b)
		if center.distance_squared_to(hit)<r*r:return center
	return Vector2.INF

func melee_clear(a:Vector2,b:Vector2)->bool:
	return COVER.clear(f,a,b) and blocking_rock(a,b)==Vector2.INF

# Step sideways on the nearer shoulder, then reassess. The actor may be
# closer than the obstacle radius at the start of combat. A side step should
# still let them get out. Try either side and never route a cart this way.
func flank(a:Vector2,b:Vector2,rock:Vector2)->Vector2:
	var front:Vector2=a.direction_to(b)
	var side:=front.orthogonal()
	if (a-rock).dot(side)<0.:side=-side
	for offset:float in [22.,32.]:
		for turn:float in [1.,-1.]:
			var step:Vector2=a+side*turn*offset
			if melee_clear(a,step) and COVER.clear(f,step,b):
				return step
	return Vector2.INF

func original_habitat(p:Vector2)->bool:
	if p.x<32 or p.y<32 or p.x>=SIZE.x-32 or p.y>=SIZE.y-32:return false
	return _open(passes.original[_id(_cell(p))],0)

func name_at(p:Vector2)->String:
	var district:=area(p)
	if not district.is_empty():return district
	if Rect2(1400,6040,480,448).has_point(p):return "水晶の小島"
	return NAMES[zone(p)]

func access(i:int,cart:bool)->int:
	if cart:return 4
	if i<0:return 0
	return (1 if f.boots and i==f.boot_owner else 0)+(2 if f.pick(i)>=2 else 0)

func _open(t:int,k:int)->bool:
	match t:
		WALL,WATER,SLAB:return false
		FLOODGATE:return sluice
		FOOT:return k!=4
		WADE:return (k&1)!=0
		TUNNEL:return (k&2)!=0
		PIT:return k!=4
		ISLAND:return k!=4 or 0 in built
	return true

func walkable(p:Vector2,i:int=0,cart:bool=false)->bool:
	if p.x<32 or p.y<32 or p.x>=SIZE.x-32 or p.y>=SIZE.y-32:return false
	return _open(floor_map[_id(_cell(p))],access(i,cart))

func _grid(kind:int)->AStarGrid2D:
	if grid!=null:
		# Only crossings and gates differ between the three route profiles.
		if grid_kind!=kind:
			for row:Array in [fords,foot,gates]:
				for cell:Vector2i in row:
					grid.set_point_solid(cell,not _open(floor_map[_id(cell)],kind))
			# Caves and island act as destinations, excluded for carts via walkable.
			grid_kind=kind
		return grid
	var g:=AStarGrid2D.new()
	g.region=Rect2i(Vector2i.ZERO,GRID)
	g.cell_size=Vector2.ONE*STEP
	g.offset=Vector2.ONE*16
	g.diagonal_mode=AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	g.default_compute_heuristic=AStarGrid2D.HEURISTIC_OCTILE
	g.default_estimate_heuristic=AStarGrid2D.HEURISTIC_OCTILE
	g.update()
	for k in floor_map.size():
		if floor_map[k] not in [PIT,ISLAND] and not _open(floor_map[k],kind):
			g.set_point_solid(Vector2i(k%GRID.x,k/GRID.x))
	grid_kind=kind
	grid=g
	return g

func near(p:Vector2,i:int=0,cart:bool=false)->Vector2:
	if walkable(p,i,cart):return p
	var a:=_cell(p.clamp(Vector2(48,48),SIZE-Vector2(48,48)))
	var k:=access(i,cart)
	var best:=INF
	var choice:=Vector2(880,5800)
	for n in range(1,50):
		for j in range(-n,n+1):
			for off in [Vector2i(j,n),Vector2i(j,-n),Vector2i(n,j),Vector2i(-n,j)]:
				var v:Vector2i=a+off
				if v.x<=0 or v.x>=399 or v.y<=0 or v.y>=224 or not _open(floor_map[_id(v)],k):continue
				var b:=Vector2(v)*STEP+Vector2.ONE*16
				var d:=p.distance_squared_to(b)
				if d<best:
					choice=b
					best=d
		if best<INF:return choice
	return choice

func lock_group(p:Vector2,kind:int)->int:
	if (kind&1)==0:
		if 0 not in built and floor_map[_id(_cell(p))]==ISLAND:return 1
		if Rect2(5664,3360,2032,960).has_point(p):
			var mid:=Vector2(_cell(p))*STEP+Vector2.ONE*16
			for n in Passes.SHALLOWS.size():
				if ((mid-Passes.SHALLOWS[n])/Vector2(92,64)).length_squared()<=1.:return 5+n
	if (kind&2)==0 and floor_map[_id(_cell(p))]==PIT:
		for n in CAVES.size():
			if p.distance_squared_to(CAVES[n])<160000:return n+2
	return 0

# Local direct routes cross grid corners only if both adjacent cells are open.
func _clear(a:Vector2,b:Vector2,kind:int)->bool:
	var cell:=_cell(a)
	var end:=_cell(b)
	var delta:=b-a
	var step:=Vector2i(delta.sign())
	var span:=Vector2(STEP/absf(delta.x) if delta.x!=0 else INF,STEP/absf(delta.y) if delta.y!=0 else INF)
	var corner:=Vector2(cell+step.max(Vector2i.ZERO))*STEP
	var t:=Vector2((corner.x-a.x)/delta.x if step.x else INF,(corner.y-a.y)/delta.y if step.y else INF)
	while cell!=end:
		var cross_x:=cell.x!=end.x and (cell.y==end.y or t.x<=t.y+.00001)
		var cross_y:=cell.y!=end.y and (cell.x==end.x or t.y<=t.x+.00001)
		if cell.x!=end.x and cell.y!=end.y and absf(t.x-t.y)*delta.length()<=6.0:
			if not _open(floor_map[cell.y*400+cell.x+step.x],kind) or not _open(floor_map[(cell.y+step.y)*400+cell.x],kind):return false
		if cross_x:
			cell.x+=step.x
			t.x+=span.x
		if cross_y:
			cell.y+=step.y
			t.y+=span.y
		if not _open(floor_map[_id(cell)],kind):return false
	return true

func route(a:Vector2,b:Vector2,i:int=0,cart:bool=false)->PackedVector2Array:
	var out:=PackedVector2Array()
	if not walkable(b,i,cart) or not walkable(a,i,cart):return out
	var k:=access(i,cart)
	if lock_group(a,k)!=lock_group(b,k):return out
	var u:=_cell(a)
	var v:=_cell(b)
	if u==v or (a.distance_squared_to(b)<560*560 and _clear(a,b,k)):
		out.append(b)
		return out
	var g:=_grid(k)
	var steps:=g.get_id_path(u,v)
	if steps.size()<2:return out
	var dir:=steps[1]-steps[0]
	if dir.x!=0 and dir.y!=0:out.append(g.get_point_position(steps[0]))
	for n in range(1,steps.size()-1):
		var next:=steps[n+1]-steps[n]
		if next!=dir:out.append(g.get_point_position(steps[n]))
		dir=next
	out.append(g.get_point_position(v))
	if out[-1].distance_squared_to(b)>1.0:out.append(b)
	return out

func speed(p:Vector2,i:int,cart:bool)->float:
	# In the flooded garden, raised slabs stay dry in the mist. Wagon
	# tracks on the grassland reward hauling along the low southern path.
	if PassArt.DECK.has_point(p):
		var gust:=fposmod(f.elapsed,22.)
		if gust>=14.:return 0. if fposmod(gust-14.,2.)<.61 else .37
		return .78 if gust>=10. else 1.14
	if sluice and Rect2(5344,3744,2528,64).has_point(p):
		return (1.97 if f.wheels else 1.55) if cart else 1.34
	var ground:=trails.trail_at(p)
	if ground==Trails.PAVING:
		return 1.38 if cart and f.wheels else 1.0
	if cart and ground==Trails.TURF:
		return 1.58 if f.wheels else 1.21
	match zone(p):
		"plateau","cliff":
			if winds:return 0.88 if cart and f.wheels else 0.61
		"marsh":
			if mist and not f.veil:return 0.58
			if not (f.boots and i==f.boot_owner) and not cart:return 0.83
	if cart and f.wheels:return 1.38
	return 1.0

func blocked_reason(p:Vector2,i:int,cart:bool)->String:
	if not Rect2(Vector2.ZERO,SIZE).has_point(p):return "谷の外です"
	var t:=floor_map[_id(_cell(p))]
	if flooded and STONES.has_point(p):return "飛び石は増水中　北の歩道橋か南の橋へ"
	var group:=lock_group(p,access(i,cart))
	if cart and not sluice and ((p-LAGOON)/Vector2(500,260)).length_squared()<1.:return "小島へは歩いて渡ろう　荷車は西岸まで"
	if group>=5 or (t==WADE and Rect2(5344,3360,2600,1024).has_point(p)):
		return "磯靴で浅瀬を渡ろう　荷車は湖岸まで"
	if group==1 or t==WADE:return "磯靴で浅瀬を渡るか、両岸を板でつなごう"
	if t==TUNNEL or group>=2:return "洞窟の入口は鉄製ピッケルが必要　荷車は外へ"
	if PassArt.DECK.has_point(p):return "吊り橋に突風　南の坂道へ迂回" if winds else "荷車は南の坂道へ"
	if t==FOOT and cart:return "荷車は広い橋から回ろう"
	if t==FLOODGATE:return "湖の西岸から小島へ渡り、天球儀を回そう"
	if t==WATER:return "深い水　川沿いに橋を探そう"
	if t==SLAB:return "石壁のすき間を回ろう"
	return "崖を避け、切れ目から回ろう"

func build(k:int)->bool:
	if k<0 or k>=bridges.size() or k in built:return false
	built.append(k)
	if art:art.dirty=true
	for cell:Vector2i in fords:
		if (Vector2(cell)*STEP+Vector2.ONE*16).distance_to(bridges[k])>256:continue
		floor_map[_id(cell)]=BRIDGE
		if grid:grid.set_point_solid(cell,false)
	return true

# Excavating the pass never fills the river south of it. Alter this ridge
# only after the original wildlife distribution has been reconstructed.
func open_cut():
	for y in range(187,189):
		for x in range(62,64):
			var cell:=Vector2i(x,y)
			var index:=_id(cell)
			passes.ridges[index]=0
			floor_map[index]=MEADOW
			if grid:grid.set_point_solid(cell,false)
	passes._connect(Vector2(2016,6016),Vector2.RIGHT,32,1,4)
	trails._trail(self,Trails.TREAD,[1810,5876,1894,5952,1976,6014,2056,6016,2176,5982,2290,5994])
	if art:art.dirty=true

func open_sluice()->bool:
	if sluice:return false
	sluice=true
	# Do not add a fifth position to the v1 bridge list: wildlife
	# placement excludes a radius around every bridge in that list.
	# FOOT and BRIDGE are identical for resource and wildlife placement.
	for cell:Vector2i in foot:
		if floor_map[_id(cell)]==FLOODGATE:
			if grid:grid.set_point_solid(cell,false)
			continue
		if not CAUSEWAY.has_point(cell):continue
		floor_map[_id(cell)]=BRIDGE
		if grid:grid.set_point_solid(cell,false)
	if art:art.dirty=true
	return true

func save_data()->Dictionary:
	return {"built":built.duplicate(),"sluice":sluice,"outposts":not passes.add_digs}

func _crossing_busy()->bool:
	for c in f.crew:
		if STONES.has_point(c.pos):return true
	if "wild" in f and f.wild:
		for mob in f.wild.all:
			if not mob.dead and STONES.has_point(mob.pos):return true
	return false

func _update_crossing(closed:bool)->void:
	flooded=closed
	for x in range(36,43):
		var cell:=Vector2i(x,176)
		floor_map[_id(cell)]=WATER if closed else FOOT
		if grid:grid.set_point_solid(cell,closed or grid_kind==4)
	# The permanent map records that there are stones here. Water is a
	# temporary event, and does not alter the saved map or the spawn seed.
	if "jobs" in f and f.jobs:
		for i in f.crew.size():
			var r=f.jobs.state[i]
			var prev:Vector2=f.crew[i].pos
			for j in range(r.waypoint,r.route.size()):
				var p:Vector2=r.route[j]
				if Rect2(prev,p-prev).abs().grow(1.).intersects(STONES):
					r.reset_path()
					break
				prev=p
	if not closed and "scenery" in f and f.scenery:f.scenery.after_flood()

func _tide(time:float,p:Vector2)->void:
	var t:=fposmod(time,100.)
	var high:=t>=SURGE and t<RECESS
	rise=clampf((t-(SURGE-8.))/8.,0.,1.) if t<RECESS else 0.
	# Finish the current crossing first, including wildlife. A stationary
	# traveller may miss a flood, but can never be stranded by one.
	if high and not flooded:
		if time>=next_busy_probe:
			if _crossing_busy():next_busy_probe=time+.18
			else:_update_crossing(true)
	elif not high:
		next_busy_probe=-1.
		if flooded:_update_crossing(false)
	if p.distance_squared_to(STONES.get_center())>365.*365.:return
	if flooded:
		alert="増水中　橋へ回ろう　あと%d秒"%ceili(RECESS-t)
	elif high:
		alert="飛び石から岸に上がろう　水が増えている"
	elif rise>0.:
		alert="あと%d秒で増水　北の歩道橋か南の橋へ"%ceili(SURGE-t)
	elif t>=RECESS and t<RECESS+3.:
		alert="水が引いた　飛び石を渡れます"

func tick(_dt:float)->void:
	var time:float=f.elapsed
	var gust:=fmod(time,22.)
	var haze:=fmod(time,24.)
	winds=gust>=14.
	mist=haze>=16.
	alert=""
	var i:int=f.active
	var p:Vector2=f.crew[i].pos
	var here:=zone(p)
	if PassArt.DECK.grow(165).has_point(p):
		if winds:alert="突風で足が止まる　あと%d秒・南の坂道は安全"%ceili(22.-gust)
		elif gust>=10.:alert="吊り橋にあと%d秒で突風　南に迂回路"%ceili(14.-gust)
		else:alert="吊り橋は徒歩の近道　荷車は南の坂へ"
	elif here in ["plateau","cliff"] and gust>=10.:
		alert=("強風　鉄輪で風に強く" if winds else "風が強まるまで %d秒"%ceili(14.-gust))
	elif here=="marsh" and haze>=12.:
		if f.veil and mist:alert="面布で霧を防いだ"
		elif trails.trail_at(p)==Trails.PAVING:alert="石畳の道なら霧の中でも歩ける"
		elif mist:alert="濃い霧　石畳をたどるか、面布を使おう"
		else:alert="濃い霧まで %d秒"%ceili(16.-haze)
	elif 0 not in built and p.distance_to(bridges[0])<242:
		alert="磯靴ならひとりで渡れる　橋なら全員"
	elif f.pick(i)<2:
		for center:Vector2 in CAVES:
			if p.distance_to(center+Vector2(0,252))<220:alert="洞窟へは鉄製ピッケル"
	_tide(time,p)
func draw(c:Node2D):
	art.draw(c)
	PassArt.draw(c,self)
func overview(c:Node2D,rect:Rect2):
	art.overview(c,rect)

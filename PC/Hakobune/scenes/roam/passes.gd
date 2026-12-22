extends RefCounted
## The survey, wildlife homes and delivery addresses retain their original
## coordinates. Each basin now has its own camera limits, sight and exits.
## Ridges are baked into the actual navigation grid, including for offscreen AI.
const Trails := preload("landmark_trails.gd")
const COLS := 400
const STEP := 32
const WORLD := Vector2(12800,7200)
const DOCK := "舟の停泊地"
const CAVERN := 13
const HALL := 14
const NAMES := [
	DOCK, Trails.STREAM, Trails.GROVE, Trails.GORGE, Trails.BONES,
	Trails.GARDEN,"南の水路","湖東の白樺林","古の回廊","水源の森",
	"風の高原","青晶の尾根","黄金樹の丘", Trails.CAVE, Trails.SANCTUM,
	"南東の丘"
]
const BASINS := [
	Rect2(0,5184,1024,2016), Rect2(1024,5184,992,2016),
	Rect2(0,3136,2016,2048), Rect2(2016,3136,1472,2208),
	Rect2(2016,5344,1472,1856), Rect2(3488,3136,4544,3040),
	Rect2(3488,6176,4544,1024), Rect2(8032,3136,1408,2016),
	Rect2(9440,3136,3360,2016), Rect2(0,0,3424,3136),
	Rect2(3424,0,2848,3136), Rect2(6272,0,3296,3136),
	Rect2(9568,0,3232,3136), Rect2(2464,4384,608,512),
	Rect2(6112,3520,992,512), Rect2(8032,5152,4768,2048)
]
# [x of separating ridge, y of pass, half-width]. The dock's three cuts
# line up with the upper crossing, main trestle and island construction site.
const EAST := [
	[1024,5456,96],[1024,5792,192],[1024,6208,96],
	[2016,3904,96],[2016,4736,96],[2016,4992,96],
	[2016,5792,128],[2016,6560,96],
	[3488,3840,96],[3488,4832,128],[3488,5440,96],[3488,5696,128],[3488,6432,96],
	[8032,3776,128],[8032,4704,96],[8032,5632,128],[8032,6656,128],
	[9440,3904,128],[9440,4512,128],
	[3424,768,96],[3424,2016,128],[3424,2688,96],
	[6272,384,96],[6272,1216,96],[6272,1792,96],[6272,2400,128],
	[9568,672,96],[9568,1600,128],[9568,2528,96]
]
# [y of separating ridge, x of pass, half-width]
const SOUTH := [
	[5184,704,96],[5184,944,48],[5184,1088,64],[5184,1568,128],
	[5344,2304,96],[5344,2752,96],[5344,3168,96],
	[6176,4192,128],[6176,5440,96],[6176,6400,128],[6176,7360,128],
	[5152,8704,128],[5152,9856,96],[5152,11072,128],[5152,12128,96],
	[3136,96,64],[3136,864,128],[3136,1664,96],[3136,2176,64],[3136,2688,128],
	[3136,3776,128],[3136,4704,128],[3136,5312,96],
	[3136,7872,96],[3136,8512,128],[3136,8928,96],[3136,9216,128],
	[3136,10080,128],[3136,11264,128],[3136,12192,96]
]
const BRIDGE := Rect2i(81,129,10,1)
const SUNKEN := Rect2i(219,117,28,2)
const TREE := Vector2(10752,1312)
var ids := PackedByteArray()
var original := PackedByteArray()
var ridges := PackedByteArray()
var links := []
var add_digs := false
var piers := PackedVector2Array()

func _cell(p:Vector2)->int:
	return clampi(floori(p.x/STEP),0,399)+clampi(floori(p.y/STEP),0,224)*COLS

func setup(m, data:Dictionary):
	original=m.floor_map.duplicate()
	add_digs=not data.get("outposts",false)
	ids.resize(original.size())
	ridges.resize(original.size())
	for n in BASINS.size():
		links.append([])
		if n==CAVERN or n==HALL:continue
		var r:Rect2=BASINS[n]
		for y in range(int(r.position.y/STEP),int(r.end.y/STEP)):
			for x in range(int(r.position.x/STEP),int(r.end.x/STEP)):
				ids[y*COLS+x]=n
	for n in BASINS.size():
		if n==CAVERN or n==HALL:continue
		var r:Rect2=BASINS[n]
		if r.position.x>0:
			_ridge(m,int(r.position.x),int(r.position.y),int(r.end.y),true)
		if r.position.y>0:
			_ridge(m,int(r.position.y),int(r.position.x),int(r.end.x),false)
	for rows in [EAST,SOUTH]:
		var horizontal:bool=rows==EAST
		for row in rows:
			_pass(m,row[0],row[1],row[2],horizontal)
	for y in range(135,154):
		for x in range(75,98):
			var i:=y*COLS+x
			if original[i] in [m.PIT,m.TUNNEL]:ids[i]=CAVERN
	for y in range(110,126):
		for x in range(188,223):
			var i:=y*COLS+x
			var p:=Vector2(x*STEP+16,y*STEP+16)
			if ((p-Trails.LAKE)/Vector2(490,250)).length_squared()<1.:ids[i]=HALL
	_connect(Vector2(2760,4896),Vector2.DOWN,48,CAVERN,3)
	_connect(Vector2(6112,3776),Vector2.RIGHT,32,5,HALL)
	_connect(Vector2(7072,3776),Vector2.RIGHT,32,HALL,5,true)
	_overlook(m)
	_east(m)
	_shoals(m)
	if "start_state" in m.f:
		for row in m.f.start_state.get("nodes",{}).get("sites",[]):
			_restore_address(m,Vector2(row[0],row[1]))
		for box in m.f.start_state.get("boxes",[]):
			_restore_address(m,box.pos)

# On loading a v1 map, preserve every old world address. A site covered
# by a ridge gets a recess. A box over the new stream gets a short spur
# from the bank. Never tunnel through the original walls or bridge a ford.
func _restore_address(m,p:Vector2):
	var anchor:=_cell(p)
	if original[anchor]!=m.MEADOW or m.floor_map[anchor]==m.MEADOW:return
	for same_side in [true,false]:
		var queue:=[anchor]
		var prev:={anchor:-1}
		while not queue.is_empty():
			var k:int=queue.pop_front()
			if m.floor_map[k] in [m.MEADOW,m.BRIDGE]:
				while k!=anchor:
					k=prev[k]
					if m.floor_map[k]==m.WATER:
						piers.append(Vector2(k%COLS,k/COLS)*STEP)
						m.floor_map[k]=m.BRIDGE
					else:
						m.floor_map[k]=m.MEADOW
						ridges[k]=0
				return
			for d:int in [-1,1,-COLS,COLS]:
				var j:=k+d
				if prev.has(j) or original[j] not in [m.MEADOW,m.BRIDGE]:continue
				if same_side and ids[j]!=ids[anchor]:continue
				queue.append(j)
				prev[j]=k

func _ridge(m,edge:int,lo:int,hi:int,east:bool):
	for along in range(lo+16,hi,STEP):
		var cut:=false
		for row in (EAST if east else SOUTH):
			if row[0]==edge and absi(along-row[1])<=row[2]:
				cut=true
				break
		if cut:continue
		for across in [edge-16,edge+16]:
			var p:=Vector2(across,along) if east else Vector2(along,across)
			var i:=_cell(p)
			if original[i]!=m.MEADOW:continue
			m.floor_map[i]=m.WALL
			ridges[i]=1

func _pass(m,edge:int,at:int,radius:int,east:bool):
	var axis:=Vector2.RIGHT if east else Vector2.DOWN
	# Align the cairns with usable terrain at river and cliff cuts.
	for n in range(0,radius,STEP):
		for signum in [1,-1]:
			var offset:int=at+n*signum
			var p:=Vector2(edge,offset) if east else Vector2(offset,edge)
			var a:=_cell(p-axis*16)
			var b:=_cell(p+axis*16)
			if ids[a]==ids[b]:continue
			if m.floor_map[a] in [m.WALL,m.WATER,m.SLAB] or m.floor_map[b] in [m.WALL,m.WATER,m.SLAB]:continue
			_connect(p,axis,radius,ids[a],ids[b],false,Vector2(edge,at) if east else Vector2(at,edge))
			return

func _connect(p:Vector2,axis:Vector2,radius:int,a:int,b:int,sluice:=false,mouth:=Vector2.ZERO):
	if mouth==Vector2.ZERO:mouth=p
	links[a].append({"pos":p,"mouth":mouth,"dir":axis,"to":NAMES[b],"id":b,"span":radius,"sluice":sluice})
	links[b].append({"pos":p,"mouth":mouth,"dir":-axis,"to":NAMES[a],"id":a,"span":radius,"sluice":sluice})

func _overlook(m):
	for y in range(122,139):
		for x in range(BRIDGE.position.x,BRIDGE.end.x):
			var i:=y*COLS+x
			if original[i] not in [m.WALL,m.MEADOW]:continue
			if y==BRIDGE.position.y:
				m.floor_map[i]=m.FOOT
				m.foot.append(Vector2i(x,y))
			elif original[i]!=m.WALL:
				m.floor_map[i]=m.WATER
	# The shoulders of the golden tree leave a central passage.
	for y in range(39,41):
		for x in range(330,342):
			var i:=y*COLS+x
			if x<334 or x>=338:m.floor_map[i]=m.WALL

func _east(m):
	for y in range(SUNKEN.position.y,SUNKEN.end.y):
		for x in range(SUNKEN.position.x,SUNKEN.end.x):
			var i:=y*COLS+x
			if original[i]==m.WATER:
				m.floor_map[i]=m.FLOODGATE
				m.foot.append(Vector2i(x,y))

func roads(m):
	m.trails._trail(m,Trails.TREAD,[2176,3904,2330,4056,2500,4132,2592,4144])
	m.trails._trail(m,Trails.TREAD,[2912,4144,3108,4132,3302,4340,3376,4614,3210,4868])
	m.trails._trail(m,Trails.PAVING,[7016,3776,7912,3776,8032,3776,8232,3776,8576,3570,9010,3390,9216,3136,9270,2800,9430,2540,9568,2528,9900,2250,10080,1840,10368,1536,10752,1312])
	m.trails._trail(m,Trails.PAVING,[9568,1600,9840,1664,10160,1724,10368,1536])

func area(p:Vector2)->String:
	return NAMES[ids[_cell(p)]]

func exits(p:Vector2)->Array:
	return links[ids[_cell(p)]]

func same_area(a:Vector2,b:Vector2)->bool:
	return ids[_cell(a)]==ids[_cell(b)]

func in_sight(a:Vector2,b:Vector2,sluice:bool)->bool:
	var from:=ids[_cell(a)]
	var to:=ids[_cell(b)]
	if from==to:return true
	if from==CAVERN or to==CAVERN:return false
	for door in links[from]:
		if door.id!=to or door.sluice and not sluice:continue
		var d:Vector2=door.dir
		var u:Vector2=b-door.mouth
		if u.dot(d)>190.:continue
		var depth:float=(b-a).dot(d)
		if depth<=0.:continue
		var at:Vector2=u-(b-a)*(u.dot(d)/depth)
		if absf(d.cross(at))<=door.span:return true
	return false

func frame(actor:Vector2,target:Vector2,zoom:float)->Vector2:
	var r:Rect2=BASINS[ids[_cell(actor)]]
	# A short overlap shows the next few steps and keeps entrances and
	# the entering character clear of the HUD, even at maximum zoom.
	var inset:=(Vector2(204,122)/zoom).min(r.size*.5)
	var eye:=target.clamp(r.position+inset,r.end-inset)
	var half:=Vector2(640,360)/zoom
	return eye.clamp(half,WORLD-half)

const SHALLOWS := [Vector2(5840,3488), Vector2(5936,4192), Vector2(7504,4096)]
func _shoals(m):
	for n in SHALLOWS.size():
		var center:Vector2=SHALLOWS[n]
		var v:=Vector2i(center/STEP)
		for y in range(v.y-2,v.y+2):
			for x in range(v.x-3,v.x+3):
				var i:=y*COLS+x
				var p:=Vector2(x*STEP+16,y*STEP+16)
				if m.floor_map[i]==m.WATER and ((p-center)/Vector2(92,64)).length_squared()<=1.:
					m.floor_map[i]=m.MEADOW
		for y in range(v.y-1,v.y+1):
			for j in range(1,14):
				var x:=v.x+j*(1 if n==2 else -1)
				var i:=y*COLS+x
				if m.floor_map[i]==m.WATER:
					m.floor_map[i]=m.WADE
					m.fords.append(Vector2i(x,y))

# Append to the v1 site list once. Existing objects, including depleted
# bushes and cargo in old boxes, retain their original indices and timers.
const OUTPOSTS := [
	[2464,4100,"vein",4], [3012,4210,"rich",7], [3275,4480,"rich",6],
	[5840,3488,"rush",5], [5936,4192,"crystal",3], [7504,4096,"crystal",4],
	[8156,3680,"bower",5], [9056,3392,"vinebud",5], [9328,2576,"rich",7],
	[9920,2176,"crystal",5], [10192,1576,"fruit",5], [10512,1416,"bower",6],
	[10624,1136,"core",6], [10960,1200,"fruit",6], [11072,1464,"core",6]
]
func stock_outposts(m):
	if not add_digs:return
	var nodes=m.f.nodes
	for row in OUTPOSTS:
		var p:=Vector2(row[0],row[1])
		for j in 64:
			var q:Vector2=(p+Vector2.from_angle(j*2.4)*sqrt(j)*18.).round()
			if not m.harvest_ground(q):continue
			if not nodes.nearby(Rect2(q-Vector2(40,38),Vector2(80,76))).is_empty():continue
			var site:Dictionary=nodes._add(q,row[2],row[3],1)
			site.name="豊かな"+nodes.TYPES[site.art][1]
			break
	add_digs=false

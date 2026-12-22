extends RefCounted
## Orthographic town navigation in metres. Adapted from the valley and Kaede
## bank AStarGrid2D, here with a sampled height surface and elevated deck overrides.
const K:=0.564565552227082
const H:=0.825388234250119
const NONE:=Vector2(-1000,-1000)
const WORLD=Vector2(-36,-32)
const pitch:=.125
const w:=576
const h:=512
const RADIUS:=.294
const BUOY:=.043
const area:=Rect2i(0,0,w,h)
var grid:=AStarGrid2D.new()
var mask:=PackedByteArray()
var cells:=0
var data:Dictionary
var spawn:Vector2
var water:PackedVector2Array
var shore_rows:=PackedFloat32Array()
var floors:Array[Dictionary]=[]
var regions:Array[Rect2]=[]
var step_ids:=PackedInt32Array()
var elevations:PackedFloat32Array
var ids:PackedByteArray
var pier:=Rect2()
var bridge:=Rect2()

func cell(p:Vector2)->Vector2i:
	return Vector2i(((p-WORLD)/pitch).round())

static func centre(c:Vector2i)->Vector2:
	return WORLD+Vector2(c)*pitch

func live(c:Vector2i)->bool:
	return area.has_point(c) and mask[c.y*w+c.x]>0

func open(p:Vector2)->bool:
	return live(cell(p))

func door(id:String)->Vector2:
	var q=data.doors[id].p
	return Vector2(q[0],q[1])

func in_water(p:Vector2)->bool:
	# Same strip interpolation as src/city/land.py and the water triangles.
	# The generic polygon ray can hit an exact bank vertex from a hill far
	# outside the water. A false positive there sends one foot under the hill.
	if p.y<shore_rows[0] or p.y>shore_rows[-1]:return false
	var hi:=maxi(1,shore_rows.bsearch(p.y))
	var lo:=hi-1
	var t:float=(p.y-shore_rows[lo])/(shore_rows[hi]-shore_rows[lo])
	var left:=lerpf(water[lo].x,water[hi].x,t)
	if p.x<left:return false
	return p.x<=lerpf(water[-1-lo].x,water[-1-hi].x,t)

func index_at(p:Vector2)->int:
	# Curb, ramp and bridge first. The same records made their physical surfaces.
	for i in regions.size():
		if regions[i].has_point(p):return i
	return -1

func kind(p:Vector2)->String:
	var idx=index_at(p)
	if idx<0:return "outer"
	var x:String=floors[idx].kind
	if x!="bridge" and x!="pier" and in_water(p):return "water"
	return x

func elevation(idx:int,p:Vector2)->float:
	if idx<0:return -9.
	var b:Rect2=regions[idx]
	var item:Dictionary=floors[idx]
	if item.rise==0:return item.z
	var t=(p.x-b.position.x)/b.size.x if item.axis=="+x" else 1.-(p.y-b.position.y)/b.size.y
	if item.kind=="bridge":t=1.-pow(2.*(p.x-b.position.x)/b.size.x-1.,2)
	elif item.n>0:t=ceil(clampf(t-.000001,0.,1.)*item.n)/item.n
	return item.z+t*item.rise

func altitude(p:Vector2)->float:
	var i:=index_at(p)
	if i<0:return -9.
	if floors[i].kind not in ["bridge","pier"] and in_water(p):return data.water_level
	return elevation(i,p)

func support(p:Vector2,z:float)->Vector2:
	# Real navigation samples the tread. A shoe spans the small bevel between
	# adjacent treads. Smooth only that contact band, never a cliff or wall.
	const SHOE_HALF:=.118
	var physical=z
	for i in step_ids:
		var b:Rect2=regions[i]
		if not b.grow(SHOE_HALF).has_point(p):continue
		var f:Dictionary=floors[i]
		var along:bool=f.axis=="+x"
		if along and (p.y<b.position.y or p.y>b.end.y):continue
		if not along and (p.x<b.position.x or p.x>b.end.x):continue
		var t=p.x-b.position.x if along else b.end.y-p.y
		var run=(b.size.x if along else b.size.y)/float(f.n)
		var k=clampi(roundi(t/run),0,int(f.n)-1)
		var gap=t-k*run
		if absf(gap)>SHOE_HALF:continue
		var step_h=float(f.rise)/f.n
		var adjusted=f.z+(k+smoothstep(-SHOE_HALF,SHOE_HALF,gap))*step_h
		if absf(adjusted-z)<=.501*step_h:
			physical=adjusted
			break
	return Vector2(p.x,p.y*K-physical*H)

func project(p:Vector2)->Vector2:
	return Vector2(p.x,p.y*K-altitude(p)*H)

static func project3(p:Vector3)->Vector2:
	return Vector2(p.x,p.y*K-p.z*H)

# The optional cache is derived data. Editing even one chart vertex
# invalidates it; an absent or stale file always falls back to rasterisation.
const GROUND="res://minamo/terrace/blocks.json"
const COMPRESSED="res://minamo/terrace/streets.json"
const SCHEMA="minamo-3-2026.12-r1" # change if the raster algorithm changes
var from_cache:=false
var cache_key:String

func encoded_grid()->Dictionary:
	var block=mask.duplicate()
	block.append_array(ids)
	block.append_array(elevations.to_byte_array())
	var body=Marshalls.raw_to_base64(block.compress(FileAccess.COMPRESSION_ZSTD))
	return {"key":cache_key,"body":body,"hash":body.sha256_text()}

func accept_grid(record)->bool:
	if not record is Dictionary or record.get("key")!=cache_key:return false
	var body=record.get("body")
	if not body is String or body.length()>w*h*10 or body.length()<5:return false
	if body.sha256_text()!=record.get("hash"):return false
	var packed=Marshalls.base64_to_raw(body)
	if packed.is_empty():return false
	var n=w*h
	var bytes=packed.decompress(n*6,FileAccess.COMPRESSION_ZSTD)
	if bytes.size()!=n*6:return false
	mask=bytes.slice(0,n)
	ids=bytes.slice(n,n*2)
	elevations=bytes.slice(n*2).to_float32_array()
	return true

func _init(use_cache:=true):
	var chart=FileAccess.get_file_as_string(GROUND).replace("\r","")
	cache_key=(chart+str([SCHEMA,w,h,pitch,RADIUS,BUOY,WORLD])).sha256_text()
	data=JSON.parse_string(chart)
	spawn=Vector2(data.spawn[0],data.spawn[1])
	for p in data.water:water.append(Vector2(p[0],p[1]))
	# Matched west/east rows, in opposite order.
	for j in int(water.size()/2):
		assert(water[j].y==water[-1-j].y and water[j].x<water[-1-j].x)
		assert(j==0 or water[j].y>water[j-1].y)
		shore_rows.append(water[j].y)
	for j in data.floors.size():
		var f:Dictionary=data.floors[data.floors.size()-1-j]
		floors.append(f)
		var b:Rect2=Rect2(f.rect[0],f.rect[1],f.rect[2],f.rect[3])
		if f.kind=="step":step_ids.append(j)
		if f.kind=="pier":pier=b
		if f.kind=="bridge":bridge=b
		regions.append(b)
	if use_cache and FileAccess.file_exists(COMPRESSED):
		from_cache=accept_grid(JSON.parse_string(FileAccess.get_file_as_string(COMPRESSED)))
	if not from_cache:_setup()
	_connect_grid()

func _raster_block(row:Dictionary):
	var v:=Vector2(row.xy[0],row.xy[1])
	var circle:bool=row.has("r")
	var a:float=0.0 if circle else deg_to_rad(row.yaw)
	var half:=Vector2.ZERO if circle else Vector2(row.span[0],row.span[1])*.5
	var span_x:=Vector2(cos(a),sin(a))
	var span_y:=span_x.orthogonal()
	var pad:=RADIUS+BUOY+(float(row.r) if circle else 0.)
	var around=Vector2.ONE*pad+span_x.abs()*half.x+span_y.abs()*half.y
	var lo=cell(v-around).max(Vector2i.ZERO)
	var hi=cell(v+around).min(Vector2i(w-1,h-1))
	for j in range(lo.y,hi.y+1):
		for i in range(lo.x,hi.x+1):
			var disp=centre(Vector2i(i,j))-v
			var offset=Vector2(disp.dot(span_x),disp.dot(span_y)).abs()-half
			if offset.max(Vector2.ZERO).length_squared()<pad*pad:mask[i+j*w]=0

func _setup():
	mask.resize(w*h)
	elevations.resize(w*h)
	ids.resize(w*h)
	ids.fill(255)
	# Ordered in the source file from base to detail
	for n in regions.size():
		var idx=regions.size()-1-n
		var b=regions[idx]
		var lo=cell(b.position).max(Vector2i.ZERO)
		var hi=cell(b.end).min(Vector2i(w-1,h-1))
		var varying:bool=floors[idx].rise!=0
		var z:float=floors[idx].z
		for j in range(lo.y,hi.y+1):
			for i in range(lo.x,hi.x+1):
				var p:=centre(Vector2i(i,j))
				if not b.has_point(p):continue
				ids[i+j*w]=idx
				elevations[i+j*w]=elevation(idx,p) if varying else z
	var bounds=data.bounds
	var start=cell(Vector2(bounds[0],bounds[1]))
	var stop=cell(Vector2(bounds[2],bounds[3]))
	for j in range(start.y,stop.y+1):
		for i in range(start.x,stop.x+1):
			if ids[i+j*w]==255:continue
			var p:=centre(Vector2i(i,j))
			if not bridge.has_point(p) and not pier.has_point(p) and in_water(p):continue
			mask[i+j*w]=1
	# Do not join neighbouring land cells across the end of an upper court.
	# Never apply this to the top of a stair or bridge where the rise is small.
	var before=mask.duplicate()
	for j in range(start.y,stop.y+1):
		for i in range(start.x,stop.x+1):
			var u:int=i+j*w
			if not before[u]:continue
			if before[u+1] and absf(elevations[u+1]-elevations[u])>.225:mask[u]=0;mask[u+1]=0
			if before[u+w] and absf(elevations[u+w]-elevations[u])>.225:mask[u]=0;mask[u+w]=0
	for row in data.blocks:_raster_block(row)
	var first:=cell(spawn)
	if not live(first):
		push_error("Blocked spawn")
		mask.fill(0);return
	var visit:=PackedInt32Array([first.y*w+first.x])
	var offset:=0
	mask[visit[0]]=2
	var dirs:=[-w,-1,1,w]
	while offset<visit.size():
		var at=visit[offset]
		offset+=1
		for d in dirs:
			var n:int=at+d
			if n>=0 and n<mask.size() and mask[n]==1:
				visit.append(n)
				mask[n]=2

func _connect_grid():
	grid.region=area
	grid.cell_size=Vector2.ONE*pitch
	grid.offset=WORLD
	grid.diagonal_mode=AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.default_compute_heuristic=AStarGrid2D.HEURISTIC_OCTILE
	grid.default_estimate_heuristic=AStarGrid2D.HEURISTIC_OCTILE
	grid.update()
	grid.fill_solid_region(area,true)
	for i in mask.size():
		if mask[i]==2:
			grid.set_point_solid(Vector2i(i%w,i/w),false)
			cells+=1
		else:mask[i]=0

func nearest(p:Vector2,reach:float=1.5)->Vector2:
	if open(p):return p
	var center=cell(p)
	var best=NONE
	var distance2=reach*reach
	for radius in range(1,ceili(reach/pitch)+1):
		if pow(float((radius-1)*pitch),2)>distance2:break
		for x in range(-radius,radius+1):
			for y in range(-radius,radius+1):
				if absi(x)!=radius and absi(y)!=radius:continue
				var c=center+Vector2i(x,y)
				if not live(c):continue
				var world:=centre(c)
				var d=world.distance_squared_to(p)
				if d<distance2:
					distance2=d
					best=world
	return best

# Supercover DDA: every grid boundary crossing is checked. If the segment
# passes through a cell corner, both lateral cells must be clear.
func clear(p:Vector2,q:Vector2)->bool:
	var a:=cell(p)
	var b:=cell(q)
	if not (live(a) and live(b)):return false
	if a==b:return true
	var d:Vector2=(q-p)/pitch
	var signv:=Vector2i(d.sign())
	var from:=(p-WORLD)/pitch-Vector2(a)
	var dt=Vector2(1./maxf(absf(d.x),.000001),1./maxf(absf(d.y),.000001))
	var limit=(Vector2(.5,.5)-from*d.sign())*dt
	for i in range(2+absi(b.y-a.y)+absi(b.x-a.x)):
		if a==b:return true
		if a.x==b.x or (a.y!=b.y and limit.y<limit.x-.000001):
			a.y+=signv.y
			limit.y+=dt.y
		elif a.y==b.y or limit.x<limit.y-.000001:
			a.x+=signv.x
			limit.x+=dt.x
		else:
			if not (live(a+Vector2i(signv.x,0)) and live(a+Vector2i(0,signv.y))):return false
			a+=signv
			limit+=dt
		if not live(a):return false
	return false

func step_safe(start:Vector2,d:Vector2)->Vector2:
	if d.is_zero_approx():return start
	var v:=start
	if clear(start,start+d):return start+d
	var n:=ceili(d.length()*12.0)
	var dx=d/n
	for j in n:
		if clear(v,v+dx):
			v+=dx
		else:
			var a=Vector2(dx.x,0.)
			var b=Vector2(0.,dx.y)
			if not is_zero_approx(dx.x) and clear(v,v+a):v+=a
			elif not is_zero_approx(dx.y) and clear(v,v+b):v+=b
	return v

# Plan a single errand round a *stationary* visitor. Occupancy lives for one
# synchronous call only. Neither the saved grid nor an already plotted route
# is edited. No yield, callback or signal until the original cells are back.
func around(p:Vector2,q:Vector2,visitor:Vector2,radius:float)->PackedVector2Array:
	var start=cell(p);var end=cell(q)
	var extent=ceili(radius/pitch)+1
	var c=cell(visitor)
	var min0=(c-Vector2i(extent,extent)).max(Vector2i.ZERO)
	var max0=(c+Vector2i(extent,extent)).min(Vector2i(w-1,h-1))
	var cuts=PackedInt32Array()
	for j in range(min0.y,max0.y+1):
		for i in range(min0.x,max0.x+1):
			var index=j*w+i
			if mask[index]!=2:continue
			var id=Vector2i(i,j)
			if id!=start and id!=end and visitor.distance_squared_to(centre(id))<radius*radius:
				cuts.append(index)
				mask[index]=0
				grid.set_point_solid(id,true)
	var found=thread(p,q)
	for index in cuts:
		mask[index]=2
		grid.set_point_solid(Vector2i(index%w,index/w),false)
	return found

func thread(p:Vector2,q:Vector2)->PackedVector2Array:
	var final:=PackedVector2Array()
	if not (open(p) and open(q)):return final
	if clear(p,q):
		final.append(q)
		return final
	var chain=grid.get_point_path(cell(p),cell(q))
	if chain.is_empty():return final
	chain.append(q)
	# Jump over whole runs of cells, bisect the first gap and keep a
	# certified clear chord. The initial fallback is always the next
	# connected centre from A*. No global shortcut across a solid corner.
	var first:=0
	var from:=p
	final.append(p)
	while first<chain.size():
		var lo=first
		var hi=chain.size()
		var jump:=1
		while first+jump<hi:
			if not clear(from,chain[first+jump]):
				hi=first+jump
				break
			lo=first+jump
			jump*=2
		while hi>lo+1:
			var mid=(lo+hi)>>1
			if clear(from,chain[mid]):lo=mid
			else:hi=mid
		if lo==first and not clear(from,chain[first]):return PackedVector2Array()
		from=chain[lo]
		final.append(from)
		first=lo+1
	# Remove small stair-step wiggles. A corner may slide toward the
	# direct path only when both new sides clear the same navigation test.
	var i=1
	while i<final.size()-1:
		var a=final[i-1]
		var b=final[i]
		var c=final[i+1]
		if clear(a,c):
			final.remove_at(i)
			continue
		var t=a.distance_to(b)/maxf(.00001,a.distance_to(b)+b.distance_to(c))
		var nearest_line=a.lerp(c,t)
		for fraction in [.65,.30,.14,.052]:
			var aim=b.lerp(nearest_line,fraction)
			if clear(a,aim) and clear(aim,c):
				final[i]=aim
				break
		i+=1
	return final.slice(1)

# String pulling alone sends walkers straight along the parapet. A crossing
# earns lane guidance only if the original request goes the whole way through.
# Leave free walking, stopping at a step, and all short targets as requested.
func crossings(points:PackedVector2Array)->Array:
	var gates=[]
	for i in regions.size():
		var f:Dictionary=floors[i]
		var viaduct:bool=f.kind=="bridge"
		if not viaduct and f.kind not in ["ramp","step"]:continue
		var rect:Rect2=regions[i]
		if rect.has_point(points[0]) or rect.has_point(points[-1]):continue
		var width_axis:=1 if viaduct or f.axis=="+x" else 0
		var travel:=1-width_axis
		var center=rect.get_center()
		var mid=center[travel]
		var toward=rect.size[travel]
		var width=rect.size[width_axis]
		if toward<.4 or width>7.:continue
		for j in range(1,points.size()):
			var a=points[j-1]
			var b=points[j]
			var delta=b[travel]-a[travel]
			if absf(delta)<.001:continue
			var hit=(mid-a[travel])/delta
			if hit<0. or hit>=1.:continue
			var sample=a.lerp(b,hit)
			if not rect.has_point(sample):continue
			# Preserve the natural side of approach, leaving room for a
			# carrier to travel in the other lane.
			var margin=width*(.106 if viaduct else .084)
			var offset=sample[width_axis]-center[width_axis]
			if absf(offset)<margin and clear(a,b) and absf(a[width_axis]-b[width_axis])<.18:continue
			center[width_axis]+=clampf(offset,-margin,margin)
			var push=Vector2.ZERO
			push[travel]=signf(delta)*toward*(.412 if viaduct else .437)
			var start=center-push
			var end=center+push
			if clear(start,end):
				gates.append([j-1+hit,start,end])
			break
	gates.sort_custom(func(a,b):return a[0]<b[0])
	return gates
func route(p:Vector2,q:Vector2)->PackedVector2Array:
	var shortest=thread(p,q)
	if shortest.is_empty() or p.distance_squared_to(q)<2.25:return shortest
	var old=PackedVector2Array([p])
	old.append_array(shortest)
	var gates=crossings(old)
	if gates.is_empty():return shortest
	var directs=PackedVector2Array()
	var source=p
	var total=0.
	var available=0.
	for i in range(1,old.size()):available+=old[i].distance_to(old[i-1])
	for j in gates.size()+1:
		var goal:Vector2=q if j==gates.size() else gates[j][1]
		var way=thread(source,goal)
		if way.size()==0:return shortest
		if j<gates.size():way.append(gates[j][2])
		for dest in way:
			total+=source.distance_to(dest)
			directs.append(dest)
			source=dest
	if total>minf(available*1.22,available+gates.size()*2.91):return shortest
	return directs

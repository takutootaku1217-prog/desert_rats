extends RefCounted

## Directional, cropped second-pass pigment. Sprites in Lab/Art are left intact.
## A direction admits one 160 px page, plus a 448 px page when magnified.
## There is one shared instance of this class per scene, not per animal.
const Atlas = preload("res://Code/Library.gd")
const Root = "res://Current/"
const Routes = preload("res://Current/Courses.png")
const Span = preload("res://Current/Between.png")
const Labels = preload("res://Current/Sectors.png")
const HI_LIMIT = 2
var settings:Array
var tracks:Array
var meta:Dictionary
var pages:Dictionary={}
var priority:Array=[]
var shapes:Dictionary={}
var pose:PackedVector2Array
var release_points:Array[PackedVector4Array]=[]
var reads:=0
var peak:=0
var bytes:=0
var failed:=0
var progressive:=false
var loading:Dictionary={}
var async_id:=-1
var slot_wait:=""
var pending:=""
var swaps:=0

func _init(atlas):
	settings=JSON.parse_string(FileAccess.get_file_as_string(Root+"Stream.json"))
	tracks=JSON.parse_string(FileAccess.get_file_as_string(Root+"Waypoints.json"))
	meta=JSON.parse_string(FileAccess.get_file_as_string(Root+"Pages.json"))
	for d in 8:
		var eyes=atlas.clips.pose.eyes[d][0]
		pose.append(Vector2(eyes[0]+eyes[6],eyes[1]+eyes[7])*.5*Atlas.PIX+Atlas.PIN)
		var pair=PackedVector4Array()
		for j in 6:
			var track:Array=tracks[d][j]
			var near:=knot(track,[.32,.36,.35,.33,.31,.28][j])-pose[d]
			var far:=knot(track,[.51,.52,.54,.53,.70,.64][j])-pose[d]
			pair.append(Vector4(near.x,near.y,far.x,far.y))
		release_points.append(pair)

static func knot(path:Array,k:float)->Vector2:
	var count:=path.size()>>1
	var step:=clampi(roundi(k*(count-1)),0,count-1)*2
	return Vector2(path[step],path[step+1])

static func decode(slot:String,output:Dictionary):
	var bytes_in=FileAccess.get_file_as_bytes(Root+slot+".ink")
	var img:=Image.new()
	if not bytes_in.is_empty() and img.load_webp_from_buffer(bytes_in)==OK:
		img.convert(Image.FORMAT_RGBA8)
		output.image=img

func unpack(slot:String,result:Dictionary)->Dictionary:
	var page:Dictionary=meta[slot]
	var ix:Image=result.get("image")
	if not ix or ix.get_width()!=int(page.size[0]) or ix.get_height()!=int(page.size[1]):
		failed+=1
		push_error("Kemuriuro / unreadable "+slot)
		return {}
	var sheet=ImageTexture.create_from_image(ix)
	var boxes=PackedVector4Array()
	var cells=PackedVector4Array()
	var common=PackedVector4Array()
	for bank in meta["F"+slot.right(1)].banks:
		common.append(Vector4(bank[0],bank[1],bank[2],bank[3]))
	for bank in page.banks:
		boxes.append(Vector4(bank[0],bank[1],bank[2],bank[3]))
		cells.append(Vector4(bank[4],bank[5],bank[6],bank[7]))
	var size=ix.get_data_size()
	pages[slot]={"slot":slot,"boxes":boxes,"cells":cells,"common":common,"sheet":sheet,"size":size}
	reads+=1
	bytes+=size
	peak=maxi(peak,bytes)
	if slot[0]=="F":
		priority.append(slot)
		while priority.size()>HI_LIMIT:
			var out=priority.pop_front()
			bytes-=int(pages[out].size)
			pages.erase(out)
	return pages[slot]

func complete(display:=true):
	if async_id==-1:return
	WorkerThreadPool.wait_for_task_completion(async_id)
	if display and not pages.has(slot_wait):
		unpack(slot_wait,loading)
		swaps+=1
	loading={}
	async_id=-1
	slot_wait=""

func service():
	if async_id!=-1 and WorkerThreadPool.is_task_completed(async_id):complete()
	if async_id==-1 and not pending.is_empty() and not pages.has(pending):
		slot_wait=pending
		async_id=WorkerThreadPool.add_task(decode.bind(slot_wait,loading),false,"31 / volume pigment")
	pending=""

func close():
	complete(false)
	pages.clear()
	shapes.clear()
	priority.clear()
	pending=""
	bytes=0

func get_page(d:int,large:bool)->Dictionary:
	var slot=("F" if large else "N")+str(d)
	if not pages.has(slot):
		if large and progressive:
			if slot_wait!=slot:pending=slot
			return get_page(d,false)
		var img:Dictionary={}
		decode(slot,img)
		return unpack(slot,img)
	if large and priority.back()!=slot:
		priority.erase(slot)
		priority.append(slot)
	return pages[slot]

func patch(res:int,folds:int)->ArrayMesh:
	# Gridded patches stored in one draw, oldest/deepest first.
	# UV.x = local U + 2 * bank, so the shader need not depend on a colour space.
	var id:=res*10+folds
	if shapes.has(id):return shapes[id]
	var points=PackedVector2Array()
	var st=PackedVector2Array()
	var tris=PackedInt32Array()
	var index=0
	for k in folds:
		var bank:int=[5,4,1,0,3,2][k] if folds>1 else 0
		for y in res+1:
			for x in res+1:
				var p:=Vector2(float(x)/res,float(y)/res)
				var i=index+y*(res+1)+x
				points.append(p-Vector2(.5,.5))
				st.append(p+Vector2(2*bank,0))
				if y<res and x<res:
					tris.append_array(PackedInt32Array([i,i+1,i+res+2,i,i+res+2,i+res+1]))
		index+=(res+1)*(res+1)
	var arrays=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=points
	arrays[Mesh.ARRAY_TEX_UV]=st
	arrays[Mesh.ARRAY_INDEX]=tris
	var piece:=ArrayMesh.new()
	piece.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	piece.custom_aabb=AABB(Vector3(-1.3,-1.3,-.01),Vector3(2.6,2.6,.02))
	shapes[id]=piece
	return piece

static func zone(sheet:Dictionary,tag:String,d:int,c:Vector4)->Vector2:
	var group:int=int(sheet[tag].first)-1
	var w:int=sheet[tag].grid[0]
	var id:int=(group+roundi(c.y/c.w)*w+roundi(c.x/c.z))*8+d
	return Vector2(id%30,floori(id/30.))

static func cycle(t:float,j:int,p:Dictionary)->Vector2:
	# Monotonic irregular accumulation. Jitter never re-rolls at an age wrap.
	# Offset is a fraction of this local cycle. Both sides of a seam vanish.
	var u:=t*float(p.rate[j])/float(p.period)+float(p.start[j])
	if p.has("_origin"):u+=float(p["_origin"][j])
	var k:=float(p.irregular)
	var w:=u+.028*k*sin(u*3.26+.73*j)+.021*k*sin(u*1.79+2.76*j)
	var delta:=float(p.offset)+.026*k*sin(u*2.09+.5+j)
	return Vector2(fposmod(w,1.),fposmod(w-delta,1.))

static func envelope(q:float,p:Dictionary)->Vector3:
	var f:=smoothstep(0.,float(p.birth),q)
	var l:=smoothstep(1.-float(p.erosion),1.,q)
	return Vector3(f,l,f*(1.-l))

static func course(p:Dictionary,k:int)->Vector4:
	var a:Array=p.steer[k]
	return Vector4(a[0],a[1],p.swirl[k],p.amplitude[k])

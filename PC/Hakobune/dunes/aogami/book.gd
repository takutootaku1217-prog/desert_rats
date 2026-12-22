extends RefCounted
## Isolated edition of the Sand B reader. The previous three packs are unchanged.
const IDS=["aogami"]
const CODE=["N","NE","E","SE","S","SW","W","NW"]
const JP=["北","北東","東","南東","南","南西","西","北西"]
const SIGN=["↑","↗","→","↘","↓","↙","←","↖"]
const CELL_COUNT=[1,16,16,32,96]
const CLIP=["pose","idle","move","act","turn"]
const K=.564565552227082
const PIN=Vector2(.5,628./896.)
const SHAPE=1472./896.
const SAND=preload("res://dunes/plates/Sand.png")
var data:Array
# Decode only requested frames. Keep a full eight-angle idle or walk in memory.
const OFFSET=[0,1,17,33]
const KEEP_NATIVE=168
const KEEP_HD=92
const KEEP_MEMORY=68*1024*1024
var field:FileAccess
var index:PackedByteArray
var count:=0
var pairs:={}
var order:Array=[]
var loads:=0
var used:=0
var bytes:={}
var high_bytes:=0
var textures:={}
var recent:Array=[]
var archives:Array[ZIPReader]=[]
var has_atlas:=false
var errors:Array=[]
var last_error:String
var fetched:=0

const GRID_SIZE=236
const STRIP_BYTES=GRID_SIZE*GRID_SIZE*4*8
var strips:FileAccess
var entries:PackedByteArray
var row_cache={}
var row_clip=-1
var task=-1
var decoding:Pair
var root:String
# Single future frame decoded away from the draw callback. ZIP access,
# texture creation and cache eviction happen only on the main thread.
class Pair extends RefCounted:
	var tick:int
	var body=Image.new()
	var sun=Image.new()
	var valid=false
	func decode(a:PackedByteArray,b:PackedByteArray):
		valid=body.load_webp_from_buffer(a)==OK and sun.load_png_from_buffer(b)==OK

func stripe(m:int,n:int):
	var id=OFFSET[m]+n
	if row_clip!=m:
		row_cache.clear()
		row_clip=m
	if row_cache.has(n):return row_cache[n]
	if entries.size()!=65*8:return null
	strips.seek(entries.decode_u32(8*id))
	var size=entries.decode_u32(8*id+4)
	var raw=strips.get_buffer(size).decompress(STRIP_BYTES,FileAccess.COMPRESSION_ZSTD)
	if raw.size()!=STRIP_BYTES:
		errors.append("Grid "+str(id))
		return null
	var im=Image.create_from_data(GRID_SIZE*8,GRID_SIZE,false,Image.FORMAT_RGBA8,raw)
	var out=ImageTexture.create_from_image(im)
	row_cache[n]=out
	return out

func retain(path:String,img:Image):
	if textures.has(path):return textures[path]
	var tex=ImageTexture.create_from_image(img)
	textures[path]=tex;recent.append(path);fetched+=1
	bytes[path]=img.get_data_size()
	high_bytes+=bytes[path]
	prune()
	return tex

func collect():
	if task<0:return
	WorkerThreadPool.wait_for_task_completion(task)
	var tag="aogami/turn_%02d"%decoding.tick
	if decoding.valid:
		retain(tag+".webp",decoding.body)
		retain(tag+"_s.png",decoding.sun)
	else:errors.append(tag)
	decoding=null
	task=-1

func prepare_turn(tick:int):
	if not has_atlas:return
	if task>=0:
		if not WorkerThreadPool.is_task_completed(task):return
		collect()
	for offset in range(1,4):
		var next=posmod(tick+offset,96)
		var tag="aogami/turn_%02d"%next
		if textures.has(tag+".webp") and textures.has(tag+"_s.png"):continue
		decoding=Pair.new()
		decoding.tick=next
		task=WorkerThreadPool.add_task(decoding.decode.bind(archives[0].read_file(tag+".webp"),archives[0].read_file(tag+"_s.png")))
		break

func reset_view():
	collect()
	row_cache.clear()
	prune(24,16*1024*1024)

func _init():
	root="res://dunes/aogami/"
	data=JSON.parse_string(FileAccess.get_file_as_string("res://dunes/aogami/Wild/tracks.json"))
	for key in IDS:
		var book:=ZIPReader.new()
		var filename:String=root+key+".zip"
		if book.open(filename)!=OK:
			errors.append(filename)
			continue
		if book.get_files().size()!=720:errors.append(filename)
		archives.append(book)
	has_atlas=errors.is_empty()
	field=FileAccess.open(root+"Native.dunes",FileAccess.READ)
	if field and field.get_buffer(8).get_string_from_ascii()=="DUNE2D01" and field.get_32()==520:
		index=field.get_buffer(520*8)
		if index.size()==520*8:count=520
	if count!=520:errors.append(root+"Native.dunes")
	strips=FileAccess.open(root+"Grid.dunes",FileAccess.READ)
	if strips and strips.get_buffer(8).get_string_from_ascii()=="AOGRID01" and strips.get_32()==GRID_SIZE and strips.get_32()==65:
		entries=strips.get_buffer(65*8)
	if entries.size()!=65*8:errors.append(root+"Grid.dunes")

func close():
	collect()
	row_cache.clear()
	if strips:strips.close()
	for book in archives:book.close()
	archives.clear()
	has_atlas=false
	if field:field.close()
	pairs.clear();order.clear();textures.clear();recent.clear();bytes.clear()
	used=0;high_bytes=0

func prune(limit:int=KEEP_NATIVE,max_bytes:int=KEEP_MEMORY):
	while order.size()>limit:
		var tag=order.pop_front()
		used-=pairs[tag][2]
		pairs.erase(tag)
	while recent.size()>KEEP_HD or high_bytes>max_bytes:
		var path=recent.pop_front()
		high_bytes-=bytes[path]
		bytes.erase(path)
		textures.erase(path)

static func ground(x:float,y:float,d:float)->Vector2:
	var a=d*PI*.25
	return Vector2(-cos(a)*x-sin(a)*y,K*(-sin(a)*x+cos(a)*y))

func advance(i:int,m:int,n:int)->float:
	if m==2 or m==3:return float(data[i].dist[m][n])
	return 0.

func period(i:int,m:int)->float:
	return data[i].periods[m]

func socket(i:int,m:int,d:int,n:int,sun:bool)->Array:
	# No resampling here. Cell geometry is baked and cross-checked against
	# the original imported pages by rebuild/stream.gd at packaging time.
	var tag:int=i*520+d*65+OFFSET[m]+n
	var body:int=int(data[i].tile)
	var side:=192 if sun else body
	if not pairs.has(tag):
		var cut:int=body*body*4
		if count==0:return [null,Rect2()]
		var start:int=index.decode_u32(tag*8)
		var length:int=index.decode_u32(tag*8+4)
		field.seek(start)
		var raw:=field.get_buffer(length).decompress(cut+192*192*4,FileAccess.COMPRESSION_ZSTD)
		if raw.size()!=cut+192*192*4:
			var path=root+IDS[i]+"/"+CLIP[m]+"_"+CODE[d]+"_%02d"%n
			if not errors.has(path):
				push_error("Missing native frame "+path)
				errors.append(path)
			return [null,Rect2()]
		var figure=Image.create_from_data(body,body,false,Image.FORMAT_RGBA8,raw.slice(0,cut))
		var shade=Image.create_from_data(192,192,false,Image.FORMAT_RGBA8,raw.slice(cut))
		pairs[tag]=[ImageTexture.create_from_image(figure),ImageTexture.create_from_image(shade),raw.size()]
		used+=raw.size()
		loads+=1
		order.append(tag)
		if order.size()>KEEP_NATIVE:prune()
	return [pairs[tag][1 if sun else 0],Rect2(Vector2.ZERO,Vector2.ONE*side)]

func hi(i:int,m:int,d:int,n:int,sun:bool):
	if m==4 and task>=0 and decoding.tick==n:collect()
	var key:String=IDS[i]
	var name:String=key+"_"+CODE[d] if m==0 else ("turn_%02d"%n if m==4 else CLIP[m]+"_"+CODE[d]+"_%02d"%n)
	var path:String=key+"/"+name+("_s.png" if sun else ".webp")
	if textures.has(path):return textures[path]
	if not has_atlas:return null
	if not archives[i].file_exists(path):
		if last_error!=path and not errors.has(path):
			last_error=path;errors.append(path)
			push_error("No preview frame "+path)
		return null
	var buf=archives[i].read_file(path)
	var image=Image.new()
	var rc=image.load_png_from_buffer(buf) if sun else image.load_webp_from_buffer(buf)
	if rc!=OK:errors.append(path);return null
	return retain(path,image)

func draw_actor(c:CanvasItem,a:Dictionary,sun:bool,art:bool):
	var i:int=a.i
	var m:int=a.m
	var n:int=a.n
	var d:int=a.d
	var width:float=a.width
	var p:Vector2=a.p
	var scale:float=width*(SHAPE if sun else 1.)
	var z:Vector2=Vector2.ONE*scale
	var col:=Color(1,1,1,.85 if sun else 1.)
	if a.get("grid",false) and not sun:
		var atlas=stripe(m,n)
		if atlas:c.draw_texture_rect_region(atlas,Rect2((p-PIN*z).round(),z),Rect2(Vector2(d*GRID_SIZE,0),z),col)
		return
	if art and (not sun or m==4 or (m==0 and has_atlas and archives[i].file_exists(IDS[i]+"/"+IDS[i]+"_"+CODE[d]+"_s.png"))):
		var texture=hi(i,m,d,n,sun)
		if texture:c.draw_texture_rect(texture,Rect2(p-PIN*z,z),false,col)
		return
	if m==4:return
	var cell=socket(i,m,d,n,sun)
	if not cell[0]:return
	var anchor:=p-PIN*z
	if not sun:anchor=anchor.round()
	c.draw_texture_rect_region(cell[0],Rect2(anchor,z),cell[1],col)

func draw_sand(c:CanvasItem,a:Dictionary):
	var i:int=a.i
	var m:int=a.m
	if m<2 or m>3:return
	var mark=int(a.n)
	var z=float(a.width)/896.
	var here:Vector2=a.p
	var d:int=a.d
	var elapsed:float=a.get("after",0.)
	var step_time:=period(i,m)/float(CELL_COUNT[m])
	for stamp in data[i].puffs[m]:
		var gap=mark-int(stamp[0])
		var prior:float=advance(i,m,int(stamp[0]))
		if gap<0 and m==2:
			gap+=16;prior-=float(data[i].stride)
		if gap<0:continue
		var time:=float(gap)*step_time+elapsed
		var ticks:=floori(time/.41*16.)
		if ticks>15:continue
		var yz:float=stamp[2]+advance(i,m,mark)-prior
		var point:Vector2=here+ground(stamp[1],yz,d)*z
		var strength:float=stamp[3]
		var r=Vector2(64,48)
		var ratio:float=z*3.5*strength
		var tile=Vector2(ticks%8,(ticks>>3))
		c.draw_texture_rect_region(SAND,Rect2((point-Vector2(32,36)*ratio).round(),r*ratio),Rect2(tile*r,r),Color(1.,1.,1.,.89))

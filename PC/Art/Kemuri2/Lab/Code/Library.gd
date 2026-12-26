extends RefCounted

## Atlas metadata, local exported data loader, and bounded texture cache.
const PATH := "res://Art/"
const K := .564565552227082
const PIX := 2.35/896.
const PIN := Vector2(.5,628./896.)
const SHADOW := 1.42
const CODES := ["N","NE","E","SE","S","SW","W","NW"]
const NAMES := ["北","北東","東","南東","南","南西","西","北西"]
const CLIPS := ["idle","move","brake","attack","hit","vanish","form","pose"]
const ACTION := ["待機","移動","停止","攻撃","被弾","消失","再出現","原姿"]
const TAGS := ["map","dot","art","way"]
const TILE := [96,160,448,80]
const LIMIT := 116*1024*1024
const PREVIOUS := ["ザグラ","ハネリ","トゲラ","アオガミオオカミ"]
const SIZE := [160,152,168,164]
const IDLE := [2.15,1.72,2.56,2.56]
var clips := {}
var media : Array = []
var files : Array[ZIPReader] = []
var queue : Array[String] = []
var live := {}
var used := 0
var peak := 0
var reads := 0
var failed := 0
var old : Array = []
var old_used := 0
var full_size := [0,0,0,0]
# High resolution is optional while a screen is changing. Keep a real
# game-size pose live until the worker has decoded the requested page.
var progressive:=false
var jobs:={}
var job:Loader
var busy:=-1
var swaps:=0
var requests:=0

# During interactive observation, a native-size page may be needed in
# several headings at the very same cue. Decode ahead one heading at a
# time into a separate compressed RAM pool. The worker owns all of its
# images and readers, never the live cache, render resources or scene tree.
const WARM_BUDGET = 48*1024*1024
var warm_entries={}
var sync_us:=0
var sync_calls:=0
var warm_bytes:=0
var warm_used:=0
var warm_skipped:=0
var warmed:Array=[]
var warm_ticket:=-1
var preparing
class Reserve extends RefCounted:
	var result:={}
	var stop:=false
	var gate:=Mutex.new()

	func cancel():
		gate.lock()
		stop=true
		gate.unlock()

	func prepare(indices:Array,paths:Array):
		for k in paths.size():
			var archive:=ZIPReader.new()
			if archive.open(paths[k])!=OK:return
			for key in indices[k]:
				gate.lock()
				var quit_now=stop
				gate.unlock()
				if quit_now:
					archive.close()
					return
				var frame:=Image.new()
				if frame.load_webp_from_buffer(archive.read_file(key))!=OK:continue
				var raw=frame.get_data()
				var packed=raw.compress(FileAccess.COMPRESSION_FASTLZ)
				if not packed.is_empty():
					result[key]=[frame.get_width(),frame.get_height(),frame.get_format(),raw.size(),packed]
			archive.close()

func finish_cache():
	if warm_ticket==-1:return
	WorkerThreadPool.wait_for_task_completion(warm_ticket)
	for key in preparing.result:
		var data=preparing.result[key]
		if warm_bytes+data[4].size()<=WARM_BUDGET:
			warm_entries[key]=data
			warm_bytes+=data[4].size()
		else:warm_skipped+=1
	preparing=null
	warm_ticket=-1

func warm_heading(d:int,wide:bool):
	if not progressive:return
	if warm_ticket!=-1:
		if not WorkerThreadPool.is_task_completed(warm_ticket):return
		finish_cache()
	var next=d
	if d in warmed:
		if not wide or warmed.size()==8:return
		for n in 8:
			next=posmod(d+n,8)
			if next not in warmed:break
	warmed.append(next)
	var files_by_kind=[]
	var paths=[]
	for what in [1,0,3]:
		var keys=[]
		for clip in CLIPS:
			keys.append(format_sheet(clip,next,what))
		files_by_kind.append(keys)
		paths.append(archive_path(TAGS[what]))
	preparing=Reserve.new()
	warm_ticket=WorkerThreadPool.add_task(preparing.prepare.bind(files_by_kind,paths),false,"Native smoke previews")

func restore(slot:String):
	if not warm_entries.has(slot):return null
	var a=warm_entries[slot]
	var raw=a[4].decompress(a[3],FileAccess.COMPRESSION_FASTLZ)
	if raw.size()!=a[3]:return null
	warm_used+=1
	return Image.create_from_data(a[0],a[1],false,a[2],raw)

class Loader extends RefCounted:
	var image=Image.new()
	var valid=false
	var slot:String
	func decode(buf:PackedByteArray,wide:int,tall:int,shrink:bool):
		valid=image.load_webp_from_buffer(buf)==OK and image.get_width()==wide and image.get_height()==tall
		if valid and shrink:image.shrink_x2()

func collect():
	if busy<0:return
	WorkerThreadPool.wait_for_task_completion(busy)
	if not job.valid:complain(job.slot)
	elif not live.has(job.slot):
		remember(job.slot,ImageTexture.create_from_image(job.image))
		swaps+=1
	job=null
	busy=-1

func service():
	if not progressive:return
	if busy!=-1 and WorkerThreadPool.is_task_completed(busy):collect()
	if busy==-1 and not jobs.is_empty():
		var deadline=Time.get_ticks_usec()+2200
		var admitted:=0
		for slot in jobs:
			if live.has(slot):continue
			var info=jobs[slot]
			var clip=info[0]
			var what:int=info[1]
			var eff=2 if what==4 else what
			if warm_entries.has(slot):
				var hit=restore(slot)
				if hit:
					remember(slot,ImageTexture.create_from_image(hit))
					admitted+=1
					if admitted>=4 or Time.get_ticks_usec()>=deadline:break
					continue
			job=Loader.new()
			job.slot=slot
			var grab=files[eff].read_file(slot.trim_prefix("grid."))
			var w=TILE[eff]*clips[clip].grid[0]
			var h=TILE[eff]*clips[clip].grid[1]
			busy=WorkerThreadPool.add_task(job.decode.bind(grab,w,h,what==4))
			requests+=1
			break
	jobs.clear()

func format_sheet(clip:String,dir:int,tag:int)->String:
	var format=2 if tag==4 else tag
	return ("grid." if tag==4 else "")+clip+"-"+CODES[dir]+"."+TAGS[format]+".webp"

func quality(clip:String,dir:int,level:int)->int:
	if not progressive or level==1:return level
	var slot=format_sheet(clip,dir,level)
	if live.has(slot):
		if queue.back()!=slot:
			queue.erase(slot)
			queue.append(slot)
		return level
	if not job or job.slot!=slot:jobs[slot]=[clip,level]
	return 1

func request(clip:String,d:int,out:Dictionary,layers:Array=[1,0,3]):
	for i in layers:out[format_sheet(clip,d,i)]=[clip,i]

func ahead(scheduled:Dictionary,held:Dictionary):
	# Keep the asynchronous large-page decoder free. Promote native pages
	# from the in-memory reserve a few at a time in order of need.
	var deadline=Time.get_ticks_usec()+4800
	var admitted=0
	for slot in scheduled:
		if held.has(slot):continue
		if live.has(slot) or (job and job.slot==slot):
			held[slot]=true
			continue
		if not warm_entries.has(slot):
			jobs[slot]=scheduled[slot]
			continue
		var precached=restore(slot)
		held[slot]=true
		if precached:
			remember(slot,ImageTexture.create_from_image(precached))
			admitted+=1
			if admitted>=4 or Time.get_ticks_usec()>=deadline:break


func preheat(clip:String,d:int,warp:=true):
	if not progressive:return
	for i in ([1,0,3] if warp else [1,0]):
		var slot=format_sheet(clip,d,i)
		if not live.has(slot) and (not job or job.slot!=slot):
			jobs[slot]=[clip,i]

# A portable, exported Win64 player can share the same four archives with
# the editor project. Never search outside the package or write the archives.
func archive_path(tag:String)->String:
	var source=PATH+tag+".zip"
	if FileAccess.file_exists(source):return source
	if OS.has_feature("editor"):return source
	var base=OS.get_executable_path().get_base_dir()
	var sidecar=base.path_join("Lab/Art/"+tag+".zip")
	if FileAccess.file_exists(sidecar):return sidecar
	return base.path_join("Art/"+tag+".zip")

# For an in-between yaw angle, sample the mean depth of the cloud.
# Keep the guide out of the steady-state path. A still B uses only row one.
var yaw_guides:Dictionary={}
func yaw_guide(still:bool):
	if not yaw_guides.has(still):
		var file=FileAccess.open(PATH+"Yaw.bin",FileAccess.READ)
		if not file:
			complain("Yaw.bin")
			return null
		var rows=1 if still else 145
		var pixels=file.get_buffer(192*24*rows)
		file.close()
		if pixels.size()!=192*24*rows:
			complain("Yaw.bin")
			return null
		var texture=Image.create_from_data(192,24*rows,false,Image.FORMAT_R8,pixels)
		yaw_guides[still]=ImageTexture.create_from_image(texture)
	return yaw_guides[still]

func _init():
	clips=JSON.parse_string(FileAccess.get_file_as_string(PATH+"Book.json")).clips
	media=JSON.parse_string(FileAccess.get_file_as_string(PATH+"Materials.json"))
	for i in TAGS.size():
		var file=ZIPReader.new()
		if file.open(archive_path(TAGS[i]))!=OK:
			complain(TAGS[i])
		files.append(file)
		for k in clips.values():
			full_size[i]+=k.n*TILE[i]*TILE[i]*4*8

func complain(t:String):
	failed+=1
	push_error("31   Atlas read failed   "+t)

static func ground(d:int)->Vector2:
	return Vector2(sin(d*PI/4),-cos(d*PI/4)*K)

func clear_sheets():
	queue.clear()
	live.clear()
	used=0

func close():
	if warm_ticket!=-1:
		preparing.cancel()
		finish_cache()
	warm_entries.clear()
	warm_bytes=0
	collect()
	for file in files:file.close()
	clear_sheets()
	old.clear()
	old_used=0

func remember(name:String,a:Texture2D):
	var cost=a.get_width()*a.get_height()*4
	while not queue.is_empty() and used+cost>LIMIT:
		var erase=queue.pop_front()
		used-=live[erase].get_width()*live[erase].get_height()*4
		live.erase(erase)
	queue.push_back(name)
	live[name]=a
	used+=cost
	peak=maxi(used,peak)
	reads+=1

func sheet(clip:String,dir:int,tag:int)->Texture2D:
	var name=format_sheet(clip,dir,tag)
	if live.has(name):
		if queue.back()!=name:
			queue.erase(name)
			queue.push_back(name)
		return live[name]
	var start:=Time.get_ticks_usec()
	sync_calls+=1
	var result=fetch_image(clip,tag,name)
	sync_us+=Time.get_ticks_usec()-start
	return result

func fetch_image(clip:String,tag:int,name:String)->Texture2D:
	if not warm_entries.is_empty():
		var small=restore(name)
		if small:
			var copy=ImageTexture.create_from_image(small)
			remember(name,copy)
			return copy
	var tex=Image.new()
	var source:=2 if tag==4 else tag
	var buf=files[source].read_file(name.trim_prefix("grid."))
	var grid=clips[clip].grid
	if buf.is_empty() or tex.load_webp_from_buffer(buf)!=OK or tex.get_width()!=TILE[source]*int(grid[0]) or tex.get_height()!=TILE[source]*int(grid[1]):
		complain(name)
		return null
	# The exporter already extends colour under the fringe.
	if tag==4:tex.shrink_x2()
	var t=ImageTexture.create_from_image(tex)
	remember(name,t)
	return t

func directional_page(clip:String,level:int)->Texture2D:
	# K mode packs the eight direction pages of a 16-key loop on demand.
	# Preserving instance order avoids rear shadows obscuring the next row.
	var name="compass-"+clip+"."+TAGS[level]
	if live.has(name):
		queue.erase(name)
		queue.append(name)
		return live[name]
	var w=TILE[level]*(1 if clip=="pose" else 4)
	var joined=Image.create(w*4,w*2,false,Image.FORMAT_RGBA8)
	for d in 8:
		var path=format_sheet(clip,d,level)
		var tile=restore(path)
		if tile==null:
			tile=Image.new()
			if tile.load_webp_from_buffer(files[level].read_file(path))!=OK:
				complain(path)
				return null
		if tile.get_size()!=Vector2i(w,w):
			complain(path)
			return null
		tile.convert(Image.FORMAT_RGBA8)
		joined.blit_rect(tile,Rect2i(0,0,w,w),Vector2i(w*(d%4),w*(d/4)))
	var texture=ImageTexture.create_from_image(joined)
	remember(name,texture)
	return texture

func load_comparison():
	if old.size()==4:return
	var pack=FileAccess.open(PATH+"Comparison.bin",FileAccess.READ)
	if pack==null or pack.get_buffer(8).get_string_from_ascii()!="MINAMOSW":
		complain("Comparison.bin")
		return
	for n in 4:
		var frames=[]
		var split=SIZE[n]*SIZE[n]*4
		var length=split+192*192*4
		for j in 16:
			var count=pack.get_32()
			var rgba=pack.get_buffer(count).decompress(length,FileAccess.COMPRESSION_ZSTD)
			if rgba.size()!=length:
				complain("SW "+str(j))
				return
			var skin=Image.create_from_data(SIZE[n],SIZE[n],false,Image.FORMAT_RGBA8,rgba.slice(0,split))
			var sun=Image.create_from_data(192,192,false,Image.FORMAT_RGBA8,rgba.slice(split))
			frames.append([ImageTexture.create_from_image(skin),ImageTexture.create_from_image(sun)])
			old_used+=length
		old.append(frames)
	pack.close()

func draw_reference(canvas:CanvasItem,n:int,clock:float,p:Vector2,zoom:float):
	if old.size()!=4:return
	var fr:=floori(fposmod(clock,IDLE[n])*16./IDLE[n])%16
	var cut=old[n][fr]
	var edge=Vector2.ONE*SIZE[n]*zoom
	var margin=edge*(1472./896.)
	canvas.draw_texture_rect(cut[1],Rect2(p-PIN*margin,margin),false,Color(1,1,1,.85))
	canvas.draw_texture_rect(cut[0],Rect2((p-PIN*edge).round(),edge),false)

extends RefCounted
## High-resolution views. Only the selected 4x4 contact sheet is decoded.
const Folk=preload("res://minamo_cast/cast.gd")
const LIBRARY="Minamo-Motion.zip"
const LIB_BYTES=29064754
const LIB_HASH="cb597ba58dfd183087e3949c526b876bdb4b7a1e1bd12c38bc2824f25aa26509"
var library:ZIPReader
var ready:=false
var pages:Dictionary={}
var lru:Array[String]=[]
var portraits:Array[Texture2D]=[]
var grounds:Array[Texture2D]=[]
var plain:Texture2D=preload("res://minamo_cast/book/reference/original.png")
var ink_walk:Texture2D=preload("res://scenes/crew_motion/art/yellow_ink_walk.png")
var breathe:Texture2D=preload("res://minamo_cast/book/reference/yellow_ink_idle.png")
var pick:Texture2D=preload("res://minamo_cast/book/reference/quarry.png")

func _init():
	for k in 5:
		var part:String="res://minamo_cast/book/portrait/"+Folk.IDS[k]
		portraits.append(load(part+".png"))
		grounds.append(load(part+"_ground.png"))
	if FileAccess.file_exists("res://minamo_cast/book/portrait/pages/yellow_0_0.vwr"):
		ready=true
	else:
		for path in ["res://minamo_cast/book/"+LIBRARY]:
			if not FileAccess.file_exists(path):continue
			var f:=FileAccess.open(path,FileAccess.READ)
			if not f or f.get_length()!=LIB_BYTES:continue
			f.close()
			if FileAccess.get_sha256(path)!=LIB_HASH:continue
			var z:=ZIPReader.new()
			if z.open(path)==OK and z.get_files().size()==136:
				library=z
				ready=true
				break

func release():
	if library:
		library.close()
		library=null
	pages.clear()
	lru.clear()

func image_for(id:String)->Texture2D:
	if not pages.has(id):
		var path:="portrait/pages/"+id+".vwr"
		var data:PackedByteArray
		if FileAccess.file_exists("res://minamo_cast/book/"+path):
			data=FileAccess.get_file_as_bytes("res://minamo_cast/book/"+path)
		elif library and library.file_exists(path):
			data=library.read_file(path)
		else:
			return null
		var pixels:=Image.new()
		if pixels.load_webp_from_buffer(data)!=OK:return null
		pages[id]=ImageTexture.create_from_image(pixels)
	lru.erase(id)
	lru.append(id)
	while lru.size()>4:pages.erase(lru.pop_front())
	return pages[id]

func _shadow(c:CanvasItem,cast:RefCounted,k:int,feet:Vector2,dim:float,map:Texture2D,uv:Vector2,strength:float,short:=false):
	var ratio:=dim*1472./(192.*896.)
	var squash:=Vector2(.55,.37) if short else Vector2(.78,.68)
	var dst:=Rect2(feet-Folk.SHADE_AT*ratio*squash,Folk.SHADOW*ratio*squash)
	c.draw_texture_rect_region(map,dst,Rect2(uv*Folk.SHADOW,Folk.SHADOW),Color(1,1,1,strength))
	var spot:=Vector2(dim*(.55 if k>=3 else .39),dim*.091)
	c.draw_texture_rect(cast.contact,Rect2(feet-spot*.5,spot),false,Color(1,1,1,strength*.79))

func portrait(c:CanvasItem,cast:RefCounted,k:int,mid:Vector2,dim:float,shadows:bool):
	var feet:=mid+Vector2(0.,dim*(628./896.-.5))
	if shadows:_shadow(c,cast,k,feet,dim,grounds[k],Vector2(0,3),.53,true)
	c.draw_texture_rect(portraits[k],Rect2(mid-Vector2.ONE*dim*.5,Vector2.ONE*dim),false)

func preview(c:CanvasItem,cast:RefCounted,k:int,feet:Vector2,dim:float,angle:float,mode:int,phase:float,shadows:bool)->bool:
	var index:=posmod(roundi(angle),96)
	var d:=posmod(roundi(angle/12.),8)
	var sheet:Texture2D
	var ground:Texture2D
	var tile:Vector2
	if mode==0:
		sheet=image_for(Folk.IDS[k]+"_spin_"+str(index>>4))
		ground=grounds[k]
		tile=Vector2(index%12,index/12)
	elif ready:
		index=Folk.frame_for(mode,phase)
		var pack:=0 if mode==1 else ((1 if mode==2 else 3)+(index>>4))
		sheet=image_for("%s_%d_%d"%[Folk.IDS[k],d,pack])
		ground=cast.tex(k,1+pack,true)
		tile=Vector2(index%16,d)
	if not sheet:
		cast.draw_at(c,k,feet,d,mode,phase,dim/Folk.DIM[k],shadows)
		return false
	var sq:=sheet.get_width()*.25
	var src:=Rect2(Vector2(index%4,(index>>2)%4)*sq,Vector2.ONE*sq)
	if shadows:_shadow(c,cast,k,feet,dim,ground,tile,.64)
	c.draw_texture_rect_region(sheet,Rect2(feet-Vector2(.5,628./896.)*dim,Vector2.ONE*dim),src)
	return true

func yellow_ink(c:CanvasItem,cast:RefCounted,center:Vector2,sz:float,d:int,mode:int,phase:float,shadows:bool):
	var row:=posmod(4-d,8)
	var f:=clampi(floori(fposmod(phase,1.)*24),0,23)
	var src:=Rect2(0,row*96,96,96)
	var art:=plain
	var org:=Vector2(48,71)
	if mode==3:
		src=Rect2(Folk.OLD_POSES[f]*160,row*128,160,128)
		art=pick
		org=Vector2(64,100)
		sz*=.56
	elif mode==0 or mode==1:
		src.position.x=f*96
		art=breathe if mode==0 else ink_walk
	if shadows:
		var contact:=Vector2(105,24)
		c.draw_texture_rect(cast.contact,Rect2(center-contact*.5,contact),false,Color(1,1,1,.65))
	c.draw_texture_rect_region(art,Rect2((center-org*sz).round(),src.size*sz),src)

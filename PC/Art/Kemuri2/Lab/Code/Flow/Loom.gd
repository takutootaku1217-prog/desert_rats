extends RefCounted
## Standalone build step for the optional smoke crowd level of detail.
## Only pixel layout + alpha conventions change. No extra animation rendered.
const Ink=preload("res://Code/Flow/Pigment.gd")
const Book=preload("res://Code/Library.gd")
const Amber=preload("res://Art/Amber.png")
const Coils=preload("res://Art/Wisps.png")
const GAP=2
const CELLS=1714
var tiles=[]
var area=0
var meta=[]

func put(source:Image,slot:int,origin:Vector2i,size:Vector2i,rect:Rect2i):
	var r=rect.intersection(Rect2i(Vector2i.ZERO,size))
	if not r.has_area():r=Rect2i(size/2,Vector2i.ONE)
	var p=origin+r.position
	var cell:Image=source.get_region(Rect2i(p,r.size))
	tiles.append({"ix":slot,"rect":r,"plane":size,"image":cell})
	area+=r.get_area()

func paint(_label:String,number:int,mode:int,d:int,page:Image):
	var scale=Book.TILE[mode]
	var side=Vector2i(scale,scale)
	page.convert(Image.FORMAT_RGBA8)
	if mode==0:
		# Once only. Convert optical visibility to a premultiplied cast.
		var bytes=page.get_data()
		for i in range(0,bytes.size(),4):
			var s=255-bytes[i+3]
			bytes[i]=roundi(.121*s)
			bytes[i+1]=roundi(.047*s)
			bytes[i+2]=roundi(.121*s)
			bytes[i+3]=s
		page=Image.create_from_data(scale*4,scale*4,false,Image.FORMAT_RGBA8,bytes)
	else:page.premultiply_alpha()
	for j in 16:
		var origin=Vector2i(j%4,j/4)*scale
		var crop:Rect2i=page.get_region(Rect2i(origin,side)).get_used_rect()
		# The time-varying eye alignment needs real transparent texels.
		put(page,1200+256*mode+128*number+16*d+j,origin,side,crop.grow(2))

func build(book,sheet,folder:String)->bool:
	# Called by rebuild.sh on *new* independent volumes. Never overwrite
	# an accepted page. Can also rebuild the observation room's own LOD.
	var src=folder if FileAccess.file_exists(folder.path_join("Pages.json")) else Ink.Root
	var manifest=sheet.meta if src==Ink.Root else JSON.parse_string(FileAccess.get_file_as_string(src.path_join("Pages.json")))
	if not manifest is Dictionary:return false
	for name in ["Loom.ink","Weave.json"]:
		if FileAccess.file_exists(folder.path_join(name)):return false
	DirAccess.make_dir_recursive_absolute(folder)
	for d in 8:
		var key="N"+str(d)
		var plate=Image.new()
		if plate.load_webp_from_buffer(FileAccess.get_file_as_bytes(src.path_join(key+".ink")))!=OK:return false
		plate.convert(Image.FORMAT_RGBA8)
		plate.premultiply_alpha()
		for k in 6:
			var r=manifest[key].banks[k]
			var first=Vector2i((Vector2(plate.get_size())*Vector2(r[4],r[5])).round())
			var dim=Vector2i((Vector2(plate.get_size())*Vector2(r[6],r[7])).round())
			for j in 25:
				var start=first+Vector2i(j%5,j/5)*dim
				var trim:Rect2i=plate.get_region(Rect2i(start,dim)).get_used_rect()
				put(plate,150*d+k*25+j,start,dim,trim.grow(2))
		for n in 2:
			var tag=["idle","move"][n]
			for m in 2:
				var file=book.format_sheet(tag,d,m)
				var ref=Image.new()
				if ref.load_webp_from_buffer(book.files[m].read_file(file))!=OK:return false
				paint(tag,n,m,d,ref)
	for k in 2:
		var patch=(Amber if k==0 else Coils).get_image()
		patch.convert(Image.FORMAT_RGBA8)
		patch.premultiply_alpha()
		var dim=patch.get_size()
		if k==1:dim.x/=4
		put(patch,1712+k,Vector2i.ZERO,dim,Rect2i(Vector2i.ZERO,dim))
	tiles.sort_custom(func(a,b):
		if a.rect.size.y==b.rect.size.y:return a.ix<b.ix
		return a.rect.size.y>b.rect.size.y)
	meta.resize(CELLS)
	var l=0
	var row=0
	var below=0
	const W=4096
	for s in tiles:
		var r:Rect2i=s.rect
		if l+r.size.x+GAP*2>W:
			l=0
			row=below
		s.anchor=Vector2i(l+GAP,row+GAP)
		l+=r.size.x+GAP*2
		below=maxi(below,row+r.size.y+GAP*2)
	if below>4096:return false
	var final=Image.create(W,below,false,Image.FORMAT_RGBA8)
	for s in tiles:
		var r:Rect2i=s.rect
		final.blit_rect(s.image,Rect2i(Vector2i.ZERO,r.size),s.anchor)
		meta[s.ix]=[r.position.x,r.position.y,r.size.x,r.size.y,s.anchor.x,s.anchor.y,s.plane.x,s.plane.y]
	var packed=final.save_webp_to_buffer(false)
	var f=FileAccess.open(folder.path_join("Loom.ink"),FileAccess.WRITE)
	if not f or packed.size()<1024:return false
	f.store_buffer(packed)
	f.close()
	f=FileAccess.open(folder.path_join("Weave.json"),FileAccess.WRITE)
	if not f:return false
	f.store_line(JSON.stringify({"tiles":meta,"size":[W,below]}))
	f.close()
	print("31 LOOM ",CELLS," tiles / ",area," active texels / ",W," x ",below," px / ",packed.size()," bytes")
	return true

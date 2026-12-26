extends SceneTree
## Read the unmodified art used in the PC edition. The result is solely a viewer
## atlas, not a replacement for the native sprites, pivots, shadows or timing.
const PORT=["yellow","pico","punch","carry","eco"]
const SAND=["zagra","haneri","togera","aogami"]
const RING=["N","NE","E","SE","S","SW","W","NW"]
const SIZE=352
var pc:String
var puffs:String
var out:String
var faults:=0

func get_png(file:String)->Image:
	var im:=Image.load_from_file(file)
	if not im or im.is_empty():
		faults+=1
		return Image.create_empty(8,8,false,Image.FORMAT_RGBA8)
	return im

func from_memory(data:PackedByteArray,is_png:=false)->Image:
	var im:=Image.new()
	var status=im.load_png_from_buffer(data) if is_png else im.load_webp_from_buffer(data)
	if status!=OK:
		faults+=1
		return Image.create_empty(8,8,false,Image.FORMAT_RGBA8)
	return im

func emit(id:String,views:Array):
	# Measure all angles together. Keep the same scale and anchor for all eight.
	var bounds=views[0].get_used_rect()
	for im in views:
		bounds=bounds.merge(im.get_used_rect())
	var width:int=maxi(bounds.size.x,bounds.size.y)+8
	var origin:Vector2i=bounds.get_center()-Vector2i.ONE*(width>>1)
	var printed:=Image.create_empty(SIZE*4,SIZE*2,false,Image.FORMAT_RGBA8)
	for i in 8:
		var im:Image=views[i]
		im.convert(Image.FORMAT_RGBA8)
		if im.get_used_rect().size.x<32:faults+=1
		var fit:=Image.create_empty(width,width,false,Image.FORMAT_RGBA8)
		fit.blit_rect(im,Rect2i(Vector2i.ZERO,im.get_size()),-origin)
		fit.fix_alpha_edges()
		fit.resize(SIZE,SIZE,Image.INTERPOLATE_LANCZOS if width>SIZE else Image.INTERPOLATE_CUBIC)
		printed.blit_rect(fit,Rect2i(0,0,SIZE,SIZE),Vector2i(i%4,i>>2)*SIZE)
	if printed.save_webp(out.path_join(id+".webp"),true,.962)!=OK:faults+=1
	print(id," ",views[0].get_size()," atlas ",bounds)

func export_port():
	var folder=pc.path_join("Hakobune/minamo_cast/book/portrait/pages")
	for id in PORT:
		var views=[]
		for d in 8:
			var n=d*12
			var path=folder.path_join("%s_spin_%d.vwr"%[id,n>>4])
			var page=from_memory(FileAccess.get_file_as_bytes(path))
			var size=page.get_width()>>2
			var cell=Vector2i(n%4,(n>>2)%4)
			views.append(page.get_region(Rect2i(cell*size,Vector2i.ONE*size)))
		emit(id,views)

func export_sand():
	for id in SAND:
		var folder="aogami" if id=="aogami" else "Styles/B"
		var path=pc.path_join("Hakobune/dunes/%s/%s.zip"%[folder,id])
		var zip=ZIPReader.new()
		if zip.open(path)!=OK:
			faults+=1
			continue
		var views=[]
		for d in RING:
			views.append(from_memory(zip.read_file("%s/%s_%s.webp"%[id,id,d])))
		zip.close()
		emit(id,views)

func export_archive():
	var folder=pc.path_join("Characters/Source/Archive")
	var zip=ZIPReader.new()
	if zip.open(folder+"/Valley-RGBA.zip")!=OK:
		faults+=1
		return
	for id in ["neck","claw"]:
		var views=[]
		for d in 8:
			var path="Hakobune-Illustrations02/%s/hi/body/%d_%s.png"%[id,d+1,RING[d]]
			views.append(from_memory(zip.read_file(path),true))
		emit(id,views)
	zip.close()
	var dir17=get_png(folder+"/Mori17/dir_512.png")
	var views=[]
	for d in 8:
		var i=posmod(4-d,8)
		views.append(dir17.get_region(Rect2i((i%4)*512,(i>>2)*512,512,512)))
	emit("mori",views)

func _initialize() -> void:
	var args=OS.get_cmdline_user_args()
	if args.size()!=3:
		push_error("Pass the PC root, the smoke frames and a new output folder after --")
		quit(1)
		return
	pc=args[0]
	puffs=args[1]
	out=args[2]
	if DirAccess.dir_exists_absolute(out) or DirAccess.make_dir_recursive_absolute(out)!=OK:
		push_error("Use an empty new path.")
		quit(2)
		return
	export_port()
	export_sand()
	var views=[]
	for d in 8:views.append(get_png(puffs.path_join(str(d)+".png")))
	emit("kemuri",views)
	export_archive()
	print("BOOK atlas errors ",faults)
	quit(faults)

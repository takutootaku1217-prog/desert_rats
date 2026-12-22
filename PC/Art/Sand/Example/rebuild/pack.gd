extends SceneTree
## Follow the approved frame order. Uniform square cells in each atlas,
## no scale corrections, and byte-for-byte readback against the individual PNGs.
const DIRS=["N","NE","E","SE","S","SW","W","NW"]
var src:String
var packed:String
var art:String
var desktop:String
var shadow:String
var count:=0
var book={}
var tight:={}
var checked:={}
var bad:=false
var mode:String
var quality:=.89

func _initialize():
	var args:=OS.get_cmdline_user_args()
	src=args[0].trim_suffix("/")+"/"
	desktop=args[1].trim_suffix("/")+"/"
	shadow=args[2]+"/"
	mode=args[3]
	if OS.has_environment("WEBQ"):quality=float(OS.get_environment("WEBQ"))
	for key in args.slice(4):
		book={};tight={};checked={}
		packed=src+"Plates/"+key+"/"
		art=src+"Inspect/"+key+"/"
		for path in [desktop,packed,art]:DirAccess.make_dir_recursive_absolute(path)
		assemble(key)
		if bad:quit(1);return
		var f=FileAccess.open(packed+mode+".json",FileAccess.WRITE)
		f.store_string(JSON.stringify(book,"  ",true,true));f.close()
		print(key,"  ",mode,"  ",book.size()," pages  ",checked,"  margins ",tight)
	print("CHECKED  ",count," cells   ",mode)
	quit(1 if bad else 0)
func problem(why):
	printerr("BAD  ",str(why))
	bad=true
func assemble(key:String):
	for kind in (["dot","shadow"] if mode=="native" else ["turn","turn_shadow"] if mode=="turn" else ["hd","hd_shadow"] if mode=="masters" else ["hi"]):
		var sub:String="Frames"
		if kind=="dot":sub="Field"
		if kind=="shadow":sub=shadow.trim_suffix("/")
		if kind.begins_with("hd"):sub="Masters"
		var suff:String="_s" if kind.ends_with("shadow") else ""
		var path:String=src+sub+"/"+key+"/"
		var header:String=key+"_"+kind+"_"
		if mode=="turn":
			for block in 4:
				var files:=[]
				for j in 24:files.append("turn_%02d"%(block*24+j))
				stamp(header+str(block),kind,path,files,suff,6)
				if bad:return
			continue
		if mode!="motion":
			var files:=[]
			for d in DIRS:files.append(key+"_"+d)
			stamp(header+"pose",kind,path,files,suff,8 if mode=="native" else 4)
			if bad:return
		if mode=="masters":continue
		for tag in ["idle","move","act"]:
			var size:=32 if tag=="act" else 16
			var grid:=16 if mode=="native" else 8
			for block in int(size/grid):
				var files:=[]
				for d in DIRS:
					for j in grid:files.append(tag+"_"+d+"_%02d"%(grid*block+j))
				stamp(header+tag+str(block),kind,path,files,suff,grid)
				if bad:return
func stamp(label:String,kind:String,root:String,ids:Array,sfx:String,cols:int):
	var n:=0
	var gap=1000
	var sheet:Image
	var sz:Vector2i
	var rows:=int(ids.size()/cols)
	for i in ids.size():
		var file=root+ids[i]+sfx+".png"
		if not FileAccess.file_exists(file):problem(file);return
		var image=Image.load_from_file(file)
		if image==null or image.get_format()!=Image.FORMAT_RGBA8:problem(file);return
		if i==0:
			n=image.get_width()
			sz=Vector2i(n,n)
			if n*maxi(rows,cols)>4096:problem("4096 "+file);return
			sheet=Image.create(n*cols,n*rows,false,Image.FORMAT_RGBA8)
			sheet.fill(Color.TRANSPARENT)
		var rect=image.get_used_rect()
		if image.get_size()!=sz or rect.get_area()<200:problem(file);return
		var free_px=mini(mini(rect.position.x,rect.position.y),n-maxi(rect.end.x,rect.end.y))
		if free_px<1:problem("Clipping "+file+str(rect));return
		gap=mini(gap,free_px)
		var pos:Vector2i=Vector2i(i%cols,int(i/cols))*n
		sheet.blit_rect(image,Rect2i(Vector2i.ZERO,sz),pos)
		if mode!="native" and kind!="hd_shadow":
			var coded:String=art+ids[i]
			if kind=="turn_shadow":
				if DirAccess.copy_absolute(file,coded+"_s.png")!=OK:problem(file);return
			else:
				var f=coded+".webp"
				var q=.96 if kind=="hd" else quality
				if image.save_webp(f,true,q)!=OK:problem(f);return
				var proxy=Image.load_from_file(f)
				if proxy==null or proxy.get_used_rect()!=rect or proxy.get_size()!=sz:problem("proxy "+file);return
	var file=packed+label+".png"
	if sheet.save_png(file)!=OK:problem(file);return
	sheet=null
	var check=Image.load_from_file(file)
	if check==null or check.get_size()!=Vector2i(n*cols,n*rows):problem(file);return
	for i in ids.size():
		var image=Image.load_from_file(root+ids[i]+sfx+".png")
		var pos:Vector2i=Vector2i(i%cols,int(i/cols))*n
		if image.get_data()!=check.get_region(Rect2i(pos,sz)).get_data():
			problem("Cell mismatch "+file+str(i));return
	if mode=="native":
		if DirAccess.copy_absolute(file,desktop+label+".png")!=OK:problem("copy failed");return
	var plane=1472 if kind.ends_with("shadow") else 896
	book[label]={"columns":cols,"rows":rows,"cell":[n,n],"pivot":[.5*n,628.*n/896.],"units_per_pixel":float(plane)/n,"margin":gap,"frames":ids,"suffix":sfx}
	checked[kind]=checked.get(kind,0)+ids.size()
	tight[kind]=mini(gap,tight.get(kind,9999))
	count+=ids.size()

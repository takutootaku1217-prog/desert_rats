extends SceneTree
## Offline read-only check for the PC edition. Never enters a save/load flow.
const Studio = preload("res://minamo_cast/book/studio.gd")
const Cast = preload("res://minamo_cast/cast.gd")
const Folio = preload("res://minamo/ui/folio.gd")
const Sand = preload("res://dunes/Wild/pages.gd")
const Rocks = preload("res://scenes/roam/natural.gd")
const Start = preload("res://cabin/deck.gd")
var failures: Array[String] = []
var checks := 0

func test(valid: bool, note: String) -> void:
	checks += 1
	if not valid:
		failures.append(note)
		push_error(note)

func check_people() -> void:
	var album = Studio.new()
	var town = Folio.new()
	var actor = Cast.new()
	test(album.ready, "High resolution motion book not found")
	var total := 0
	for k in 5:
		var blocks := []
		for page in 6: blocks.append("%s_spin_%d" % [Cast.IDS[k],page])
		for d in 8:
			for page in (5 if k == 0 else 3):
				blocks.append("%s_%d_%d" % [Cast.IDS[k],d,page])
			for m in (4 if k == 0 else 3):
				for f in Cast.COUNTS[m]:
					var cell := Cast.sample(m,d,f)
					for shadow in [false,true]:
						var tex = actor.tex(k,cell.x,shadow)
						var dims: Vector2 = Cast.SHADOW if shadow else Cast.CELL
						test(tex != null and (cell.y+1)*dims.x <= tex.get_width() and (cell.z+1)*dims.y <= tex.get_height(), "Crew cell: %d %d %d %d" % [k,d,m,f])
		for key in blocks:
			var bytes: PackedByteArray = town.bytes_for(key)
			var img := Image.new()
			var view = album.image_for(key)
			test(img.load_webp_from_buffer(bytes)==OK and view!=null and view.get_size()==Vector2(img.get_size()),"Shared plate: "+key)
			total += 1
	test(total == 166,"Missing crew pages")
	test(Cast.frame_for(3,Cast.HIT)==16,"Mining strike")
	album.release()
	town.release()
	print("Crew: ",total," shared sheets, ",actor.textures.size()," runtime sheets")

func check_animals() -> void:
	var library = Sand.new()
	test(library.has_atlas and library.count==1560,"Three B archives and native index")
	var native := 0
	var fine := 0
	for k in 3:
		for d in 8:
			for m in 4:
				for n in Sand.CELL_COUNT[m]:
					for shadow in [true,false]:
						var tex = library.socket(k,m,d,n,shadow)[0]
						var dim = 192 if shadow else int(library.data[k].tile)
						test(tex!=null and tex.get_width()==dim and tex.get_height()==dim, "Creature pair: %d %d %d %d"%[k,d,m,n])
					native += 1
					test(library.hi(k,m,d,n,false)!=null,"HD action")
					fine += 1
					if m==0:
						test(library.hi(k,m,d,n,true)!=null,"HD contact")
						fine += 1
			library.prune(0,0)
		for n in 96:
			for shadow in [true,false]:
				test(library.hi(k,4,0,n,shadow)!=null,"Turntable")
				fine += 1
		library.prune(0,0)
	test(library.errors.is_empty() and native==1560 and fine==2160,"Incomplete creature library")
	library.close()
	print("Sand B: ",native," sprite/shadow pairs and ",fine," high resolution files")

func _initialize() -> void:
	test(ProjectSettings.get_setting("application/run/main_scene")=="res://cabin/Deck.tscn", "PC entry")
	test(ProjectSettings.get_setting("application/config/custom_user_dir_name")=="hakobune-pc-github-v1","Separate user path")
	for path in Start.SCENES:
		var scene = load(path)
		test(scene is PackedScene and scene.can_instantiate(),"Screen: "+path)
	test(Rocks._key("vein",Rect2(1048,5743,80,60))=="vein2","River outcrop")
	for family in ["vein","rich","crystal","core"]:
		for key in Rocks.STRATA[family]:
			test(Rocks._texture(key) != null and key not in ["ore","gem"],"World texture: "+key)
	check_people()
	check_animals()
	print("PC_ART_END checks=",checks," failed=",failures.size())
	quit(0 if failures.is_empty() else 1)

extends SceneTree
## Standalone lossless splitter. The source is never changed. Godot 4.7.2, no add-ons.
## godot --headless -s /path/to/split.gd -- /path/to/Sheets /path/to/NEW_DIRECTORY
func _initialize():
	var args=OS.get_cmdline_user_args()
	if args.size()!=2 or not args[0].is_absolute_path() or not args[1].is_absolute_path() or DirAccess.dir_exists_absolute(args[1]) or FileAccess.file_exists(args[1]):
		push_error("Supply the absolute sheet directory followed by a NEW output directory.")
		quit(2)
		return
	var n=0
	for mode in ["native","masters","motion","turn"]:
		var pages=JSON.parse_string(FileAccess.get_file_as_string(args[0].path_join(mode+".json")))
		if not pages is Dictionary:quit(3);return
		for key in pages:
			var a=pages[key]
			var cell=int(a.cell[0])
			var cols=int(a.columns)
			var rows=int(a.rows)
			var kind="Masters" if mode=="masters" else "Frames"
			if mode=="native":kind="Field" if a.suffix=="" else "Shadows"
			var out=args[1].path_join(kind).path_join("aogami")
			if DirAccess.make_dir_recursive_absolute(out)!=OK:quit(4);return
			if key.get_file()!=key:quit(5);return
			var atlas=Image.load_from_file(args[0].path_join(key+".png"))
			if atlas==null or atlas.get_size()!=Vector2i(cols*cell,rows*cell) or a.frames.size()!=rows*cols:
				push_error("Invalid page "+key)
				quit(6)
				return
			for j in a.frames.size():
				var region=Rect2i(Vector2i(j%cols,floori(j/float(cols)))*cell,Vector2i(cell,cell))
				var img=atlas.get_region(region)
				var file=a.frames[j]+a.suffix+".png"
				if file.get_file()!=file or FileAccess.file_exists(out.path_join(file)):quit(7);return
				if img.save_png(out.path_join(file))!=OK:quit(8);return
				n+=1
	print("AOGAMI_OUTPUT ",n," transparent PNG cells")
	quit(0 if n==1760 else 9)

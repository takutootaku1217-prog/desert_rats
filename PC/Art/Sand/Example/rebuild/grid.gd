extends SceneTree
## Offline antialiasing of eight bearings on the same beat. One strip replaces
## eight full-size WebP decodes. Shadows remain independently switchable.
const SIDE=236
const CODES=["N","NE","E","SE","S","SW","W","NW"]
const SAMPLES=[1,16,16,32]
const CLIPS=["aogami","idle","move","act"]

func _initialize():
	var args=OS.get_cmdline_user_args()
	if args.size()!=2 or FileAccess.file_exists(args[1]):
		printerr("Pass the B render directory and a NEW Grid.dunes path")
		quit(2)
		return
	var f=FileAccess.open(args[1],FileAccess.WRITE)
	if not f:quit(3);return
	f.store_buffer("AOGRID01".to_ascii_buffer())
	f.store_32(SIDE)
	f.store_32(65)
	var offsets=PackedByteArray()
	offsets.resize(65*8)
	f.store_buffer(offsets)
	var hashes=[]
	var index=0
	var margin=SIDE
	for m in 4:
		for j in SAMPLES[m]:
			var strip=Image.create_empty(SIDE*8,SIDE,false,Image.FORMAT_RGBA8)
			for d in 8:
				var src=CLIPS[m]+"_"+CODES[d]+("_%02d"%j if m else "")+".png"
				var path=args[0].path_join("Frames/aogami" if m else "Masters/aogami").path_join(src)
				var cell=Image.load_from_file(path)
				if cell==null or cell.get_format()!=Image.FORMAT_RGBA8:quit(4);return
				cell.fix_alpha_edges()
				cell.resize(SIDE,SIDE,Image.INTERPOLATE_LANCZOS)
				var r=cell.get_used_rect()
				margin=mini(margin,mini(mini(r.position.x,r.position.y),SIDE-maxi(r.end.x,r.end.y)))
				strip.blit_rect(cell,Rect2i(0,0,SIDE,SIDE),Vector2i(d*SIDE,0))
			var data=strip.get_data()
			var h=HashingContext.new()
			h.start(HashingContext.HASH_SHA256)
			h.update(data)
			hashes.append(h.finish())
			var block=data.compress(FileAccess.COMPRESSION_ZSTD)
			offsets.encode_u32(index*8,f.get_position())
			offsets.encode_u32(index*8+4,block.size())
			if block.is_empty() or not f.store_buffer(block):quit(5);return
			index+=1
	f.seek(16)
	f.store_buffer(offsets)
	f.close()
	if index!=65 or margin<1:quit(6);return
	f=FileAccess.open(args[1],FileAccess.READ)
	f.seek(16)
	if f.get_buffer(offsets.size())!=offsets:quit(7);return
	for i in index:
		f.seek(offsets.decode_u32(i*8))
		var data=f.get_buffer(offsets.decode_u32(i*8+4)).decompress(SIDE*SIDE*8*4,FileAccess.COMPRESSION_ZSTD)
		var h=HashingContext.new()
		h.start(HashingContext.HASH_SHA256)
		h.update(data)
		if h.finish()!=hashes[i]:quit(8);return
	f.close()
	print("GRID READBACK ",index," strips x 8, margin ",margin)
	quit()

extends SceneTree
## Make an indexed Zstandard stream with exactly the same RGBA texels as a Godot imported
## sheet. Each member is the untrimmed RGBA8 body followed by the RGBA8 shadow.
## Input sheet directory, new Native.dunes, optional flag to check against imported sheets.
const CODES=["N","NE","E","SE","S","SW","W","NW"]
const SPECIES=["aogami"]
const SIZES=[164]
const KIND=["pose","idle0","move0","act0","act1"]
var count=0
var problems=0
var totals=0
var signatures={}
func require(ok:bool,text:String):
	if not ok:
		if problems<6:printerr("ERROR ",text)
		problems+=1
	return ok
func _initialize():
	var args=OS.get_cmdline_user_args()
	if args.size()<2 or FileAccess.file_exists(args[1]):
		printerr("Pass the atlas source directory and a NEW Native.dunes path")
		quit(2)
		return
	var output=FileAccess.open(args[1],FileAccess.WRITE)
	if not require(output!=null,"open new stream"):quit(1);return
	output.store_buffer("DUNE2D01".to_ascii_buffer())
	output.store_32(520)
	var index=PackedByteArray()
	index.resize(520*8)
	output.store_buffer(index)
	for i in SPECIES.size():
		for code in KIND:
			var images=[]
			for layer in ["dot","shadow"]:
				var src=args[0].path_join(SPECIES[i]+"_"+layer+"_"+code+".png")
				if not FileAccess.file_exists(src):src=args[0].path_join(SPECIES[i]).path_join(src.get_file())
				var image=Image.load_from_file(src)
				if not require(image!=null and image.get_format()==Image.FORMAT_RGBA8,"read RGBA "+src):quit(1);return
				image.fix_alpha_edges()
				if args.size()>2:
					var imported=load("res://Styles/"+args[2]+"/"+src.get_file()).get_image()
					if not require(imported!=null,"GPU readback"):quit(2);return
					require(imported.get_data()==image.get_data(),src.get_file()+" / imported texels")
				images.append(image)
			var pose=(code=="pose")
			var clip=code.left(code.length()-1)
			var begin=16 if code=="act1" else 0
			for j in (1 if pose else 16):
				for d in 8:
					var name=SPECIES[i]+"/"+(SPECIES[i]+"_"+CODES[d] if pose else "%s_%s_%02d"%[clip,CODES[d],begin+j])+".rgba"
					var pos=Vector2i(d,0) if pose else Vector2i(j,d)
					var bytes=PackedByteArray()
					for layer in 2:
						var width=192 if layer else SIZES[i]
						var cell=Rect2i(pos*width,Vector2i.ONE*width)
						var data=images[layer].get_region(cell).get_data()
						if not require(data.size()==width*width*4,"size "+name):quit(1);return
						bytes.append_array(data)
					var h=HashingContext.new()
					h.start(HashingContext.HASH_SHA256);h.update(bytes)
					var tag:int=520*i+65*d+[0,1,17,33,49][KIND.find(code)]+j
					signatures[tag]=[h.finish(),bytes.size(),name]
					var packed=bytes.compress(FileAccess.COMPRESSION_ZSTD)
					index.encode_u32(tag*8,output.get_position())
					index.encode_u32(tag*8+4,packed.size())
					if not require(not packed.is_empty() and output.store_buffer(packed),name):quit(1);return
					count+=1
					totals+=bytes.size()
		print("Wrote ",SPECIES[i]," ",count)
	output.seek(12)
	output.store_buffer(index)
	output.close()
	var read=FileAccess.open(args[1],FileAccess.READ)
	if not require(read!=null,"verify back"):quit(1);return
	require(read.get_buffer(8).get_string_from_ascii()=="DUNE2D01" and read.get_32()==520 and signatures.size()==520,"header")
	require(read.get_buffer(index.size())==index,"index")
	for tag in signatures:
		var h=HashingContext.new()
		read.seek(index.decode_u32(tag*8))
		var buf=read.get_buffer(index.decode_u32(tag*8+4))
		h.start(HashingContext.HASH_SHA256);h.update(buf.decompress(signatures[tag][1],FileAccess.COMPRESSION_ZSTD))
		require(signatures[tag][0]==h.finish(),"payload "+signatures[tag][2])
	read.close()
	print("RGBA READBACK ",count," pairs ",totals," uncompressed bytes, failures ",problems)
	quit(0 if problems==0 else 3)

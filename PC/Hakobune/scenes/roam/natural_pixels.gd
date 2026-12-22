extends RefCounted
## Small field sprites. Coordinates below are texels, not world pixels.
## Built once per shape. No sampled inventory pictures or gameplay RNG.
const BARK := ["332029","60332a","86402a","af5e31","e39b4c","ffda81"]
const LEAF := ["172e2e","154035","276044","519344","94b936","e1dc50"]
const RED := ["471b31","892132","c92731","fa4c2a","ffb041","ffe58b"]
const STONE := ["322335","513a48","6a5664","998484","d3b39b","ffe1af"]
const RUST := ["322031","60313a","954531","d36c34","ffa740","ffe297"]
const ICE := ["1b213c","263763","1c6786","22aed2","66ebf2","ddfff1"]
const SPIKE := ["322037","624580","9055aa","d679ef","ffadf5","fff4fe"]
const IVORY := ["362435","724039","9f6040","d79455","ffcc77","ffe9a9"]
const SCALE := ["14212a","192a39","115056","19857a","7cc894","f2db82"]
var canvas:Image

func dot(x:int,y:int,ink:String):
	if x>=0 and y>=0 and x<canvas.get_width() and y<canvas.get_height():
		canvas.set_pixel(x,y,Color(ink))

func dash(x:int,y:int,u:int,v:int,ink:String):
	var steps:=maxi(maxi(absi(u-x),absi(v-y)),1)
	for n in steps+1:
		var t:=float(n)/steps
		dot(roundi(lerpf(x,u,t)),roundi(lerpf(y,v,t)),ink)

func disk(x:int,y:int,w:int,h:int,ink:String):
	for j in range(-h,h+1):
		var r:=roundi(w*sqrt(maxf(0,1.0-float(j*j)/pow(h+.2,2))))
		for i in range(-r,r+1):dot(x+i,y+j,ink)

func tile(x:int,y:int,rows:Array,colors:Array):
	for j in rows.size():
		var row:String=rows[j]
		for i in row.length():
			if row[i]!=".":dot(x+i,y+j,colors[int(row[i])])

func stump():
	# A fan of broken roots. The front edge exposes dark bark, sapwood and rings.
	for j in [[2,12],[28,11],[4,15],[23,15],[12,15]]:
		var x:int=j[0]
		var y:int=j[1]
		for h in range(4,-1,-1):
			dash(14,10-h,x,y-h/3,BARK[0 if h==4 or h==0 else h])
	tile(6,4,[
		"..000000000000000..",
		".05333444333333210.",
		".03422523414231310.",
		".04312523312231310.",
		".04312423312121210.",
		".03212422313121210.",
		".13213421213121221.",
		"0123134212131212210",
		"0231323212132112120",
		"0132102321123101110",
		".11000111000100.00."],BARK)
	for r in [[9,4,0],[8,3,3],[7,3,5],[6,2,4],[4,1,3],[2,1,4]]:
		disk(15,5,r[0],r[1],BARK[r[2]])
	dash(19,5,23,7,BARK[1])
	dash(10,3,12,4,BARK[1])
	dash(3,10,5,9,BARK[5])
	dash(26,14,28,13,BARK[4])
	dot(1,13,BARK[5])

func flake(x:int,y:int,col:Array):
	tile(x,y,["..000..",".05430.","0543320","0422210","0011100"],col)

func rubble(art:String):
	var col:=STONE
	if art in ["vein","rich"]:col=RUST
	if art=="core":col=SPIKE
	if art=="crystal":col=ICE
	for c in [[15,7,12,4,"513643"],[15,8,10,3,"855846"],[14,6,9,3,"3b2a35"],[16,6,6,2,"241c2d"]]:
		disk(c[0],c[1],c[2],c[3],c[4])
	flake(0,4,STONE)
	flake(18,2,STONE)
	flake(9,8,STONE)
	flake(24,6,col)
	for j in [[5,10],[9,5],[19,10],[17,7],[26,0],[22,9],[10,1]]:
		dash(j[0],j[1],j[0]+1,j[1]+1,col[1])
		dot(j[0],j[1],col[4])

func tuft(x:int,y:int,colors:Array):
	tile(x,y,["..04....",".052.04.","..42.30.","0.3203..","043220.0",".032123.",".02111..","..0010.."],colors)

func berries(x:int,y:int):
	tile(x,y,[".00.0..","0553340","0423520",".10120.","..0450.","..0210.","...00.."],RED)

func rush(cut:bool):
	for j in 11:
		var x:=7+j*2
		var h:=4+j%3 if cut else 17+(j*7)%11
		var d:=roundi((j-5)*.85)
		var y:=32-j%3
		dash(x-1,y,x+d-1,y-h,LEAF[0])
		dash(x,y,x+d,y-h,LEAF[3])
		dash(x,y-h/2,x+d,y-h,LEAF[5])
		if not cut and j%2==1:
			tile(x+d-2,y-h-4,["..05.",".054.",".0540","05320","04320",".210.","..1.."],IVORY)
		else:
			dot(x+d,y-h,IVORY[5])
	for j in [1,8,16,23]:tuft(j,26,LEAF)

func sprig():
	tile(0,1,["...0000..0....","..05432.0430..","..04332105220.","0000132122220.","054312355430..","043201322100..",".0210311.0010.","..00310..03210","...0310.043210","..00421132110.","..021333110...","..0012110....."],LEAF)

func drift(art:String):
	# Small loose fragments share the rock palette, not the deposit silhouette.
	match art:
		"ore","gem","stone":
			var col:=RUST if art=="ore" else (ICE if art=="gem" else STONE)
			tile(1,1,["......0000....",".....054420...","....0543330...","...054322130..","..0454333120..",".05332233320..","053332211120..","04322211110...","0121110000....",".00000........"],col)
			flake(9,7,STONE)
			flake(3,9,col)
		"horn":
			tile(0,0,["....000000......","..0055544300....",".054423334520...","04310012345320..","010....0223320..","........0455430.",".........021320.",".........053230.","........0442210.","........032210..",".........0000..."],IVORY)
		"shell":
			tile(0,1,["........00.....","....00005300...",".000554432210..","04443221122320.","04221234433310.",".0113443221150.",".0433221100420.","..022110..4110.","...010...000..."],SCALE)
		"meat":
			tile(2,1,[".........00..0",".........05450","..00000.04440.",".0533330430...","0553223340....","0453235330....","0322354210....","022354210.....",".0442110......","..01000......."],RED)
		"heartfruit","berries":
			sprig()
			berries(0,5)
			berries(7,7)
		"vine":sprig()
		"flax":
			for i in 3:
				dash(2+i,13,8+3*i,4,LEAF[0])
				dash(1+i,13,7+3*i,4,LEAF[4])
				tile(6+3*i,1+absi(i-1),["..5.",".540","5420","420.","10.."],IVORY)

func sprite(key:String)->ImageTexture:
	var art:=key.trim_prefix("spent_")
	var empty:=art!=key
	var w:=16
	var h:=14
	match art:
		"stump":w=31;h=16
		"rush":w=34;h=34
		"vein","rich","moss","granite","crystal","core","bedrock":w=32;h=14
		"cut":w=30;h=10
	canvas=Image.create(w,h,false,Image.FORMAT_RGBA8)
	match art:
		"stump":stump()
		"rush":rush(empty)
		"vein","rich","moss","granite","crystal","core","bedrock":rubble(art)
		"cut":
			for i in [1,8,18]:tuft(i,1,LEAF)
		_:drift(art)
	return ImageTexture.create_from_image(canvas)

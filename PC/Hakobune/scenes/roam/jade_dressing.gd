extends RefCounted
## Traced silhouettes from the three valley studies. Their pivots sit at
## ground level so the corresponding collision cells and shadows line up.
## No reference image is used as a background or camera-sized texture.
const GORGE := preload("jade_gorge.png")
const GARDEN := preload("jade_garden.png")
const GRASS := preload("jade_bones.png")
const PEAK := Vector2(2760,4620)
const SHRINE := Vector2(6600,3780)
const ANCIENT := Vector2(10752,1312)
var shapes := {}
var light:Texture2D
static var river:Texture2D
static var basalt:Texture2D
static var accents:Dictionary={}

# Blend two differently wrapped samples of ripples with a smooth, periodic
# displacement. Bake just once, leaving only one texture fetch per cell.
func _current(source:Image,offset:Vector2i)->Texture2D:
	var tile:=Image.create(256,192,false,Image.FORMAT_RGBA8)
	for y in 192:
		var v:=y*TAU/192.
		for x in 256:
			var u:=x*TAU/256.
			var a:=sin(u+v*2.)+cos(u*2.-v*3.)
			var b:=cos(u*3.+v)+sin(u-v*4.)
			var left:=source.get_pixel(offset.x+posmod(x+roundi(3.*a),64),offset.y+posmod(y+roundi(1.*b),48))
			var right:=source.get_pixel(offset.x+13+posmod(x+31-roundi(2.*b),64),offset.y+posmod(y+26-roundi(2.*a),48))
			var depth:=.96+.055*sin(u*2.+v)+.025*a
			var col:=left.lerp(right,.45+.11*b)
			tile.set_pixel(x,y,Color(col.r*depth,col.g*depth,col.b*depth))
	return ImageTexture.create_from_image(tile)

# Remove the old background from standalone petal and reed silhouettes.
# The lower edge feathers into the new light and colour of the ground.
func _accent(id:String,image:Image,region:Rect2i,pivot:Vector2,fade:float)->void:
	var mask:=image.get_region(region)
	mask.convert(Image.FORMAT_RGBA8)
	var half:=Vector2(region.size)*.5
	for y in region.size.y:
		for x in region.size.x:
			var pixel:=mask.get_pixel(x,y)
			var d:=((Vector2(x,y)-half)/half).length()
			pixel.a=1.-smoothstep(fade,1.,d+float(hash(Vector2i(x,y))%9)*.007)
			if id in ["primrose","daisies","flowers"] and pixel.g>pixel.r and pixel.r>.56:
				pixel.a*=.34
			if id in ["lotus","lily","reed"]:
				if pixel.g>pixel.r and pixel.b>pixel.r:
					pixel.a*=.14
			elif id in ["sakura","grove"]:
				var bark:=pixel.r-pixel.g
				if d>.4 or id=="sakura":
					pixel.a*=smoothstep(-.01,.065,bark) if pixel.g<.88 else smoothstep(.48,.82,pixel.b)
			mask.set_pixel(x,y,pixel)
	accents[id]=[ImageTexture.create_from_image(mask),pivot,Vector2(region.size)]


func _init(glow:Texture2D):
	light=glow
	if river==null:
		var lake:=GARDEN.get_image()
		var forest:=GRASS.get_image()
		var cliff:=GORGE.get_image()
		for ref:Image in [lake,forest,cliff]:
			if ref.is_compressed():ref.decompress()
		river=_current(lake,Vector2i(638,329))
		basalt=_current(cliff,Vector2i(1291,205))
		_accent("lily",lake,Rect2i(1170,390,98,51),Vector2(49,31),.71)
		_accent("lotus",lake,Rect2i(382,225,120,57),Vector2(60,39),.73)
		_accent("reed",lake,Rect2i(1190,439,84,64),Vector2(41,50),.84)
		_accent("flowers",forest,Rect2i(729,540,117,62),Vector2(60,36),.58)
		_accent("daisies",cliff,Rect2i(434,697,117,55),Vector2(59,33),.55)
		_accent("primrose",forest,Rect2i(865,747,91,51),Vector2(45,30),.64)
		_accent("sakura",cliff,Rect2i(345,30,110,91),Vector2(55,82),.79)
		_accent("grove",cliff,Rect2i(35,89,316,224),Vector2(163,191),.63)
		_accent("pool",cliff,Rect2i(875,356,294,98),Vector2(142,48),.64)
		_accent("crag",cliff,Rect2i(731,151,180,130),Vector2(95,119),.58)
		_accent("ridge",cliff,Rect2i(922,565,189,91),Vector2(98,74),.64)
		_accent("cedar",forest,Rect2i(1350,811,152,126),Vector2(78,102),.66)
		_accent("canopy",forest,Rect2i(134,814,163,124),Vector2(81,99),.73)
		_accent("brush",lake,Rect2i(628,164,165,100),Vector2(78,84),.64)
		_accent("glen",cliff,Rect2i(453,837,168,103),Vector2(81,85),.71)
		_accent("spire",forest,Rect2i(730,225,163,112),Vector2(83,98),.62)
	# Each shape has its own origin, UV outline and natural scale. Keep
	# loose islands, reeds, lilies and colonnades individually placeable.
	_trace("islet",GARDEN,450,466,[
		349,444,365,427,381,425,396,417,407,414,420,416,427,403,437,398,442,382,
		453,382,465,395,477,397,482,408,493,402,500,413,523,414,534,423,547,439,
		542,450,525,457,489,466,469,468,444,477,427,475,409,467,391,467,384,457,356,452])
	_trace("holm",GARDEN,861,684,[
		777,663,794,646,812,642,816,631,831,619,843,619,851,625,864,620,877,611,
		888,611,898,617,902,626,920,634,936,650,932,661,916,665,904,682,882,695,
		854,699,840,692,821,691,816,684,799,684,801,677,781,672])
	_trace("columns",GARDEN,697,444,[
		650,433,657,419,667,418,677,426,676,391,689,389,691,434,699,432,697,381,
		710,378,718,383,715,425,728,437,731,444,721,451,693,455,675,447,666,438,652,437])
	_trace("pillar",GARDEN,844,376,[
		833,370,840,365,839,330,836,323,842,318,852,320,853,327,850,331,850,365,855,368,855,375,848,378,834,377])
	# A detached rib, the overturned vertebrae and the overgrown tail.
	_trace("rib",GRASS,692,736,[
		611,739,627,708,646,692,670,684,694,681,728,687,750,696,772,715,786,737,
		766,741,741,732,730,712,703,706,678,706,650,716,639,732])
	_trace("tail",GRASS,538,328,[
		424,285,444,277,445,265,452,264,451,278,460,277,462,263,469,264,467,276,
		477,278,481,262,489,264,486,276,495,279,503,261,510,264,506,279,516,283,
		525,267,532,270,525,286,537,288,548,267,554,270,546,290,558,293,
		569,276,578,280,568,300,585,307,602,277,627,286,608,320,613,333,592,346,
		574,340,562,331,542,331,535,324,526,321,515,310,501,314,501,304,483,312,
		486,300,467,300,463,292,443,293])
	# Two independently aligned cataracts and a deep, rock-cut source.
	_trace("spring",GORGE,1081,180,[
		968,125,988,110,993,72,1009,64,1010,51,1044,49,1054,35,1088,37,1105,23,
		1156,21,1174,29,1175,47,1158,55,1144,74,1131,80,1129,110,1118,128,
		1144,144,1131,161,1108,171,1086,182,1064,190,1027,185,1000,176,989,153])
	_trace("jet",GORGE,1183,292,[
		1104,261,1123,238,1127,227,1118,214,1133,186,1159,183,1164,169,1190,170,
		1203,176,1228,174,1230,190,1248,198,1247,233,1234,241,1240,249,1222,263,
		1218,276,1198,286,1192,292,1158,294,1147,284,1120,284])

func _trace(id:String,tex:Texture2D,cx:int,cy:int,outline:Array)->void:
	var vertices:=PackedVector2Array()
	var uvs:=PackedVector2Array()
	for k in range(0,outline.size(),2):
		var p:=Vector2(outline[k],outline[k+1])
		vertices.append(p-Vector2(cx,cy))
		uvs.append(p/tex.get_size())
	assert(Geometry2D.triangulate_polygon(vertices).size()>0,"Silhouette "+id)
	shapes[id]=[vertices,uvs,tex]

func stamp(c:Node2D,id:String,p:Vector2,s:Vector2=Vector2.ONE,tint:Color=Color.WHITE)->void:
	if id=="flowers":
		id=["flowers","daisies","primrose"][absi(hash(Vector2i(p)))%3]
	if accents.has(id):
		var sprite:Array=accents[id]
		var origin:Vector2=sprite[1]
		var size:Vector2=sprite[2]
		if s.x<0.:origin.x=size.x-origin.x
		var rect:=Rect2((p-origin*s.abs()).round(),(size*s).round())
		c.draw_texture_rect(sprite[0],rect,false,tint)
		return
	var shape:Array=shapes[id]
	var basis:=Transform2D(Vector2(s.x,0),Vector2(0,s.y),p.round())
	c.draw_polygon(basis*shape[0],PackedColorArray([tint]),shape[1],shape[2])

func glow(c:Node2D,p:Vector2,size:Vector2,tint:Color)->void:
	c.draw_texture_rect(light,Rect2(p-size*.5,size),false,tint)

func ridge(c:Node2D,p:Vector2,r:int,zone:int,visible:bool)->void:
	# Keep the stone sill inside the narrow wall. Canopies can project
	# over the neighbouring trail but always render behind a traveller.
	var cloud:=Color(.79,.88,.91) if zone in [2,4,9] else Color(.92,.96,.93)
	var w:=42.+(r>>6)%13
	var block:=p+Vector2(r%13-6,(r>>2)%10-4)
	var stone:=preload("../valley/art/moss.png")
	c.draw_texture_rect(stone,Rect2(block-Vector2(w*.5,w*.56),Vector2(w,.85*w)),false,cloud)
	if not visible:return
	var face:="ridge" if r%2==0 else "crag"
	const TREES:=["cedar","brush","glen","canopy"]
	if zone in [2,4,9] or r%5<2:face=TREES[(r>>8)%4]
	var scale:=.66+(r%17)*.012
	var dir:=-1 if r%3==0 else 1
	var anchor:=p+Vector2(-13+r%15,3+(r>>4)%11)
	glow(c,anchor,Vector2(117,43),Color("2d291f81"))
	stamp(c,face,anchor,Vector2(dir*scale,scale+.06),cloud)
	if r%4==2:
		stamp(c,"sakura",anchor-Vector2(17,11),Vector2(.95,.95))
	elif r%3==0:
		stamp(c,"flowers",anchor+Vector2(27,8),Vector2(.79,.88))

func detail(c:Node2D,view:Rect2,now:float)->void:
	if view.intersects(Rect2(2048,5360,1390,1120)):
		_grass(c)
	if view.intersects(Rect2(2112,3650,1232,1390)):
		_gorge(c,now)
	if view.intersects(Rect2(3672,5424,532,370)):
		var ruins:=Vector2(3900,5670)
		stamp(c,"columns",ruins+Vector2(-118,-41),Vector2(.91,.83))
		stamp(c,"lily",ruins+Vector2(2,15),Vector2(1.24,1.08))
		stamp(c,"lotus",ruins+Vector2(111,-16),Vector2(.82,.79))
		stamp(c,"reed",ruins+Vector2(71,-99),Vector2(1.18,1.26))
	if view.intersects(Rect2(5290,2912,2710,1730)):
		_lake(c,view,now)
	if view.intersects(Rect2(10390,940,724,518)):
		for signum:int in [-1,1]:
			stamp(c,"crag",ANCIENT+Vector2(signum*228,-58),Vector2(1.56,1.33))
			stamp(c,"flowers",ANCIENT+Vector2(signum*163,16),Vector2(signum*1.51,1.36))
			stamp(c,"sakura",ANCIENT+Vector2(signum*237,-15),Vector2.ONE*1.68)

func _grass(c:Node2D)->void:
	# Fallen fragments on the two shoulders of the cart road.
	for v:Vector2 in [Vector2(2246,6008),Vector2(2824,6102),Vector2(3344,5894)]:
		glow(c,v,Vector2(210,50),Color("2c2e267f"))
		stamp(c,"rib",v,Vector2(1.04,.93) if v.x>2300 else Vector2(-.71,.56))
		stamp(c,"flowers",v+Vector2(48,4),Vector2(.86,.83))
	glow(c,Vector2(2340,5565),Vector2(310,76),Color("4f4321aa"))
	glow(c,Vector2(2782,5785),Vector2(225,76),Color("453926ac"))
	stamp(c,"tail",Vector2(2320,5576),Vector2(1.29,1.33))
	stamp(c,"flowers",Vector2(2272,5557),Vector2(.85,.92))
	stamp(c,"flowers",Vector2(2380,5601),Vector2(.92,1.16))
	stamp(c,"tail",Vector2(2799,5792),Vector2(1.32,1.52))
	stamp(c,"flowers",Vector2(2768,5803),Vector2(1.14,1.12))
	stamp(c,"flowers",Vector2(2826,5804),Vector2(.85,.72))
	stamp(c,"ridge",Vector2(3228,6090),Vector2(1.62,1.54))
	stamp(c,"sakura",Vector2(3330,6038),Vector2(1.92,1.78))
	for v:Vector2 in [Vector2(2360,5737),Vector2(2668,5755),Vector2(2940,5941),Vector2(3292,5950),Vector2(2680,6111),Vector2(2258,6168)]:
		stamp(c,"flowers",v,Vector2.ONE*1.27)

func _gorge(c:Node2D,now:float)->void:
	stamp(c,"grove",Vector2(2290,4594),Vector2(1.32,1.47))
	stamp(c,"sakura",Vector2(3210,4592),Vector2(1.93,1.89))
	stamp(c,"flowers",Vector2(3202,4592),Vector2(1.47,1.06))
	stamp(c,"ridge",Vector2(3168,4498),Vector2(1.48,1.38))
	stamp(c,"ridge",Vector2(2336,4424),Vector2(-1.52,1.25))
	for signum:int in [-1,1]:
		var p:=Vector2(2752+signum*112,3904)
		stamp(c,"crag",p+Vector2(signum*38,-48),Vector2(signum*1.31,1.37))
		stamp(c,"spring" if signum<0 else "jet",p+Vector2(0,31),Vector2(-signum*1.07,1.08))
		stamp(c,"spire",p+Vector2(signum*70,28),Vector2(signum*.95,.91))
		stamp(c,"pool",p+Vector2(0,33),Vector2(-signum*.54,.52))
		glow(c,p+Vector2(0,29),Vector2(121,45),Color("d4ffffb9"))
		for i in 4:
			var base:=Vector2(2752+signum*(219+16*sin(i*3.3)),4010+i*113)
			var ink:=Color.WHITE.darkened(.05*(i%3))
			stamp(c,"crag" if (i+signum+1)%3==0 else "ridge",base,Vector2(-signum*(1.+.14*(i%3)),1.37+.21*(i%2)),ink)
			if (i+signum)%3==0:stamp(c,"sakura",base+Vector2(signum*76,-45),Vector2(1.21,1.32))
			stamp(c,"flowers",base+Vector2(signum*64,-6),Vector2(1.16,.92))
		for j in 22:
			var u:=fposmod(now*.37+j*.137,1.)
			var q:=p+Vector2(25.*sin(j*3.2),51.+u*343.)
			c.draw_line(q.round(),(q+Vector2(0,4.+j%7)).round(),Color(.86,1.,1.,.36*sin(u*PI)),1.5)
		var wet:=PEAK+Vector2(signum*200,266)
		glow(c,wet,Vector2(382,151),Color("294447c4"))
		stamp(c,"pool",wet,Vector2(-signum*.78,.82),Color(.84,.99,1.08))
		for n in 6:
			var q:=wet+Vector2(signum*(n*29-68),29.-1.18*(n-2.)*(n-2.)+signum*3.*sin(n*6.1))
			var texture:=preload("../valley/art/moss.png")
			var size:=Vector2(38.-n%3*6.,21.+n%2*8)
			c.draw_texture_rect(texture,Rect2(q-size*.5,size),false,Color(.79,.89,.83))
		stamp(c,"flowers",wet+Vector2(signum*95,27),Vector2(.85,.83))
		stamp(c,"reed",wet+Vector2(signum*60,22),Vector2(.55,.48))
	stamp(c,"spire",Vector2(2754,4008),Vector2(1.64,1.62))
	stamp(c,"sakura",Vector2(2762,3972),Vector2(1.17,1.26))
	stamp(c,"crag",Vector2(2755,4120),Vector2(.92,1.29))

func roof(c:Node2D,now:float)->void:
	# Spillways share the cave's show/hide state. The lower curtain and
	# entrance are a separate sprite anchored on the three tunnel cells.
	for signum:int in [-1,1]:
		for k in 3:
			var ledge:=PEAK+Vector2(signum*(197+k*34),-183+k*97)
			stamp(c,"crag" if k%2==0 else "ridge",ledge,Vector2(signum*1.44,1.52))
	stamp(c,"ridge",PEAK+Vector2(0,-195),Vector2(1.32,1.62))
	stamp(c,"spring",PEAK+Vector2(-151,-82),Vector2(1.23,1.47))
	stamp(c,"jet",PEAK+Vector2(165,-80),Vector2(-1.68,1.88))
	for side:int in [-1,1]:
		stamp(c,"crag",PEAK+Vector2(side*264,-91),Vector2(side*1.31,1.23))
		stamp(c,"flowers",PEAK+Vector2(side*242,-118),Vector2(1.16,1.23))
		glow(c,PEAK+Vector2(side*146,-79),Vector2(162,66),Color("bbf7ff9a"))
	stamp(c,"crag",PEAK+Vector2(-7,-75),Vector2(1.36,1.48))
	stamp(c,"sakura",PEAK+Vector2(49,-157),Vector2(1.35,1.29))
	for signum:int in [-1,1]:
		var base:=PEAK+Vector2(signum*167,-90)
		for j in 27:
			var u:=fposmod(now*1.57+j*.139,1.)
			var point:=base+Vector2(sin(j*2.64)*24.+signum*53.*(u-1.),-143.+144.*u)
			c.draw_line(point.round(),(point+Vector2(signum*2,7.+j%12)).round(),Color(.96,1.,1.,.61*sin(PI*u)),2.)
		glow(c,base,Vector2(152,72),Color(.87,1.,1.,.57+.12*sin(now*3.5)))

func _lake(c:Node2D,view:Rect2,now:float)->void:
	# Small unwalkable shoals stay off both transport lanes.
	for item:Array in [
		[5596,3675,"islet",.83],[5928,3942,"holm",1.21],[6306,3372,"holm",1.12],
		[6928,3282,"islet",1.34],[7205,3534,"holm",1.36],[7336,3920,"columns",1.36],
		[6808,4224,"islet",1.31],[6134,4316,"holm",.85],[5698,3640,"columns",1.65],
		[5970,3486,"lily",1.2],[7012,3440,"lily",1.76],[6718,4096,"lotus",1.64],
		[6174,4142,"lotus",1.31],[6316,4100,"columns",1.96],[7035,4146,"reed",1.46],
		[7216,3987,"lotus",1.31],[5880,4012,"reed",1.86],[6200,3558,"reed",1.76],
		[6656,3240,"columns",1.67],[5744,3867,"lily",1.74],[6636,3400,"lily",1.32]]:
		var pos:=Vector2(item[0],item[1])
		if not view.grow(160).has_point(pos):continue
		var water:bool=item[2] in ["lily","lotus"]
		var size:float=item[3]
		if water:
			pos.y+=roundf(2.*sin(now*1.51+pos.x*.1))
		glow(c,pos,Vector2(240,94)*size,Color("49d9b153") if water else Color("80efb65a"))
		stamp(c,item[2],pos,Vector2.ONE*size)
	for shore:Vector2 in [Vector2(5840,3488),Vector2(5936,4192),Vector2(7504,4096)]:
		if view.grow(140).has_point(shore):
			stamp(c,"flowers",shore+Vector2(-29,42),Vector2(1.06,.91))
			stamp(c,"reed",shore+Vector2(53,-49),Vector2(.84,.89))
			stamp(c,"lotus",shore+Vector2(-76,-61),Vector2(1.09,1.11))
	if not view.intersects(Rect2(6050,3460,1100,660)):return
	for i in 12:
		var angle:=TAU*i/12.+.25
		var edge:=SHRINE+(Vector2.from_angle(angle)*Vector2(438,217)).round()
		stamp(c,"flowers",edge,Vector2.ONE*(.68+.12*(i%5)))
		if i in [1,4,6,7,10,11]:
			var column:=edge-Vector2(0,10)
			glow(c,column,Vector2(86,31),Color("10333aa9"))
			stamp(c,"pillar",column,Vector2(1.51,1.35+.25*(i%4)))
	for side:int in [-1,1]:
		stamp(c,"sakura",SHRINE+Vector2(side*296,-114),Vector2(side*1.66,1.63))
		stamp(c,"flowers",SHRINE+Vector2(side*298,-99),Vector2(1.52,1.21))
		stamp(c,"pillar",SHRINE+Vector2(side*221,53),Vector2(1.68,1.86))

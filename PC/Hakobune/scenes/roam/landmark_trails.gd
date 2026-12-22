extends RefCounted
## Keep the watershed, path grid and habitat IDs used by c99a950 intact.
## This layer provides named districts, terrain dressing and dry footing.
const STREAM := "翡翠の渓流"
const GROVE := "巨木の森"
const BONES := "巨骨の草原"
const GORGE := "双瀑の峡谷"
const CAVE := "滝裏の洞窟"
const GARDEN := "水没庭園の湖"
const SANCTUM := "水没遺跡内部"
const LIMESTONE := preload("relic.png")
const MAT := preload("../valley/art/grove.webp")
const GROVE_RECT := Rect2(245,3520,1350,1660)
const GORGE_RECT := Rect2(2050,4370,1370,1010)
const BONES_RECT := Rect2(2040,5390,1480,1030)
const WATER_GARDEN := Rect2(3520,4880,1850,1350)
const LAKE := Vector2(6600,3780)
const FIRST := Vector2(2760,4620)
const LEAF := 1
const TURF := 2
const PAVING := 3
const TREAD := 4
# Sparse bins keep drawing cost tied to the camera, not the valley size.
const SECTOR := 320.0
var lanes := {}
var paving := PackedByteArray()
var undergrowth:Array[Texture2D] = []
var print_mark:Texture2D
const CartTracks = preload("cart_tracks.gd")
var tracks:CartTracks

static func district(p:Vector2, ground:int)->String:
	if ground in [6,7] and p.distance_squared_to(FIRST)<120000.0:return CAVE
	if GORGE_RECT.has_point(p):return GORGE
	if GROVE_RECT.has_point(p):return GROVE
	if BONES_RECT.has_point(p):return BONES
	if Rect2(1024,5100,495,930).has_point(p):return STREAM
	if ((p-LAKE)/Vector2(490,250)).length_squared()<1.02:return SANCTUM
	if WATER_GARDEN.has_point(p) or ((p-LAKE)/Vector2(1570,1060)).length_squared()<1.0:return GARDEN
	return ""

func _init(m):
	paving.resize(m.floor_map.size())
	# Tree cover on both sides of a lit path leading to the hikers' bridge.
	_trail(m,LEAF,[830,5625,746,5505,672,5290,782,5082,976,4928,1036,4760,938,4672,764,4612,690,4364,844,4100])
	_trail(m,LEAF,[984,4924,1190,4778,1385,4672,1548,4592])
	_trail(m,LEAF,[941,4672,1048,4480,1380,4292,1618,4010,1888,3904])
	_trail(m,LEAF,[1160,4790,1030,5010,948,5190,1076,5359])
	# Beyond the trestle the game trail and the long cart track divide.
	_trail(m,TREAD,[1816,4592,1990,4704,2150,4968,2404,5076,2575,5060,2752,4938])
	_trail(m,TREAD,[1416,5378,1550,5174,1705,4936,1950,4968,2150,4968])
	_trail(m,TREAD,[1890,5874,2060,5808,2210,5630,2268,5420,2424,5244,2575,5060])
	_trail(m,TREAD,[2150,4968,2210,5208,2424,5244])
	_trail(m,TREAD,[2752,4938,2976,4990,3210,4868,3558,4820,3872,4712,4130,4758])
	_trail(m,TREAD,[2176,3904,2420,3952,2332,4150,2150,4276,1990,4704])
	_trail(m,TURF,[2210,5630,2492,5520,2660,5526,2728,5368,2752,5161,2752,4938])
	_trail(m,TURF,[2070,5800,2308,5884,2580,5822,2810,5840,3060,5708,3334,5608,3480,5696,3632,5792])
	_trail(m,TURF,[2308,5884,2384,6072,2522,6156,2884,6190,3160,5990,3096,5820,3060,5708])
	_trail(m,TURF,[2580,5822,2528,5756,2530,5648,2602,5550,2660,5526])
	_trail(m,TURF,[2660,5526,2900,5628,3060,5708,3080,5490,3202,5224,3264,5138,3210,4868])
	_trail(m,TURF,[3334,5608,3414,5474,3604,5332])
	# Keeping to the old garden walls avoids the mud. The northern route
	# follows four broken cisterns and leads to a foot-only crossing.
	_trail(m,PAVING,[3632,5792,3880,5814,4075,5766,4176,5584,4080,5374,3820,5322,3604,5332])
	_trail(m,PAVING,[3604,5332,3555,5180,3584,4980,3558,4820])
	_trail(m,PAVING,[4176,5584,4430,5416,4590,5244,4802,5216,5168,5288,5260,4978,5120,4704,5060,4430,5208,4088,5248,3864,5380,3780])
	_trail(m,PAVING,[4075,5766,4246,5912,4144,6200,4016,6396])
	_trail(m,PAVING,[4080,5374,4176,5184,4130,4758,4386,4660,4736,4634,5120,4704])
	_trail(m,PAVING,[6130,3780,6242,3780,6408,3696,6600,3672,6838,3696,6936,3780,6764,3920,6500,3930,6242,3780])
	_trail(m,PAVING,[6242,3780,6500,3780,6600,3780,7016,3780])
	# The inner apron of the two falls is shallow and can be crossed.
	_trail(m,TREAD,[2420,4976,2536,4910,2654,4944,2752,4938,2904,4936,3048,4890,3140,4760])
	_make_markers()

func _trail(m,style:int,coordinates:Array)->void:
	var points:=PackedVector2Array()
	for n in range(0,coordinates.size(),2):
		points.append(Vector2(coordinates[n],coordinates[n+1]))
	var nsteps:=0
	for j in points.size()-1:
		var a:=points[j]
		var b:=points[j+1]
		var before:=points[maxi(0,j-1)]
		var after:=points[mini(j+2, points.size()-1)]
		var steps:=ceili(a.distance_to(b)/11.0)
		var last:=a
		for n in range(1,steps+1):
			var p:=a.cubic_interpolate(b,before,after,float(n)/steps)
			var delta:=p-last
			last=p
			nsteps+=1
			var id:=floori(p.y/32.0)*400+floori(p.x/32.0)
			if m.floor_map[id]!=0:continue
			paving[id]=style
			var bin:=Vector2i(p/SECTOR)
			if not lanes.has(bin):lanes[bin]=[]
			lanes[bin].append([p.round(),delta.normalized(),style,nsteps])

func _make_markers()->void:
	# A pair of stylised prints, kept separate from live wildlife tracks.
	var image:=Image.create(12,12,false,Image.FORMAT_RGBA8)
	var color:=Color("58301f")
	for spot:Vector2i in [Vector2i(1,2),Vector2i(5,1),Vector2i(9,2)]:
		image.fill_rect(Rect2i(spot,Vector2i(2,3)),color)
	image.fill_rect(Rect2i(3,6,7,3),color)
	image.fill_rect(Rect2i(4,5,5,5),color)
	print_mark=ImageTexture.create_from_image(image)
	var base:=MAT.get_image()
	if base==null:return
	if base.is_compressed():base.decompress()
	base.convert(Image.FORMAT_RGBA8)
	for area:Rect2i in [Rect2i(83,108,168,154),Rect2i(187,63,150,117),Rect2i(908,114,155,137),Rect2i(880,604,151,104),Rect2i(27,46,155,132)]:
		var tile:=base.get_region(area)
		var mid:=Vector2(area.size)*.5
		for y in area.size.y:
			for x in area.size.x:
				var radius:=((Vector2(x,y)-mid)/mid).length_squared()
				var col:=tile.get_pixel(x,y)
				col.a*=1.0-smoothstep(.16,1.0,radius)
				tile.set_pixel(x,y,col)
		undergrowth.append(ImageTexture.create_from_image(tile))

func trail_at(p:Vector2)->int:
	if p.x<0 or p.x>=12800 or p.y<0 or p.y>=7200:return 0
	return paving[floori(p.y/32.0)*400+floori(p.x/32.0)]

func ground_tint(p:Vector2,col:Color)->Color:
	# Give the three main spurs distinct temperature, value and light.
	if p.x<2080 and p.y>3000 and p.y<5600:
		var wood:=1.0-smoothstep(.65,1.1,((p-Vector2(964,4372))/Vector2(870,990)).length())
		col=col.lerp(Color(.50,.76,.79),wood*.74)
	if p.x>1680 and p.x<3800:
		var sun:=1.0-smoothstep(.65,1.08,((p-Vector2(2770,5850))/Vector2(1000,680)).length())
		col=col.lerp(Color(1.07,.98,.82),sun)
		var shade:=1.0-smoothstep(.35,1.04,((p-FIRST)/Vector2(806,573)).length())
		col=col.lerp(Color(.60,.80,.97),shade)
	if p.x>=3300 and p.y>4400:
		var shore:=1.0-smoothstep(.7,1.22,((p-Vector2(4294,5500))/Vector2(960,871)).length())
		col=col.lerp(Color(.63,.91,1.21),shore)
	return col

func _wood_floor(c:Node2D,view:Rect2)->void:
	if undergrowth.is_empty():return
	var area:=view.grow(108).intersection(GROVE_RECT.grow(88))
	if not area.has_area():return
	for y in range(floori(area.position.y/82.),ceili(area.end.y/82.)):
		for x in range(floori(area.position.x/106.),ceili(area.end.x/106.)):
			var r:=absi(hash(Vector2i(x,y)))
			var p:=Vector2(106*x+r%49,82*y+((r>>12)%40))
			if p.x>1260 and p.y>4550:continue
			var which:=r%4
			if r%7==0 and trail_at(p)==0:which=4
			var tex:Texture2D=undergrowth[which]
			var size:=tex.get_size()*1.38
			c.draw_texture_rect(tex,Rect2(p-size*.5,size),false,Color(1,1,1,.91))

func _ribbon(c:Node2D,view:Rect2,soil:Texture2D)->void:
	var lo:=Vector2i((view.position/SECTOR).floor())
	var hi:=Vector2i((view.end/SECTOR).ceil())
	for y in range(lo.y,hi.y):
		for x in range(lo.x,hi.x):
			var sector:=Vector2i(x,y)
			var points:Array=lanes.get(sector,[])
			var at:=0
			while at<points.size():
				var row:Array=points[at]
				if row[2]==TURF:
					if not tracks:tracks=CartTracks.new(soil)
					at=tracks.draw(c,points,sector,at)
					continue
				at+=1
				var p:Vector2=row[0]
				if not view.has_point(p):continue
				var dir:Vector2=row[1]
				var style:int=row[2]
				var n:int=row[3]
				var side:=dir.orthogonal()
				var r:=absi(hash(Vector2i(p)))%65536
				var w:=39.+6.*cos(n*.24)+r%9
				var col:=Color(1.04,.91,.73,.63)
				match style:
					LEAF:
						w*=.82
						col=Color(.87,.86,.64,.72)
					PAVING:
						w*=1.34
				p+=side*(r%5-2)
				var sz:=Vector2(w,w*.82)
				if style!=PAVING:c.draw_texture_rect(soil,Rect2(p-sz*.5,sz),false,col)
				if style==PAVING and ((p-LAKE)/Vector2(214,106)).length_squared()<1.:continue
				if style==PAVING and n%2==0:
					_causeway(c,p,dir,side,r)
				elif style==LEAF and n%8==4:
					var q:=p+side*(5. if n%16==4 else -5.)
					c.draw_texture_rect(print_mark,Rect2(q-Vector2(4,4),Vector2(9,9)),false,Color(1,1,1,.48))
				if r%4==0:
					var peb:=p+side*(w*.34 if r%8==0 else -w*.36)
					c.draw_rect(Rect2(peb,Vector2(r%6+3,4)),Color("7154318b"))
					c.draw_rect(Rect2(peb,Vector2(r%6+2,2)),Color("efda989b"))

func _stone(c:Node2D,a:Vector2,b:Vector2,e:Vector2,d:Vector2,r:int)->void:
	var shade:=Vector2(0,4)
	c.draw_colored_polygon(PackedVector2Array([a+shade,b+shade,e+shade,d+shade]),Color("364b3bc5"))
	var sample:=Vector2(275+r%139,917+(r%2)*3)
	var span:=Vector2(34,12)
	var size:=LIMESTONE.get_size()
	var tint:=Color(.86,.97,.9) if r%3==1 else Color(.97,1.,.95)
	c.draw_primitive(PackedVector2Array([a,b,e,d]),PackedColorArray([tint,tint,tint,tint]),
		PackedVector2Array([sample/size,(sample+Vector2(span.x,0))/size,(sample+span)/size,(sample+Vector2(0,span.y))/size]),LIMESTONE)
	if r%4==0:
		c.draw_rect(Rect2(a,Vector2(8,3)),Color("679245"))
		c.draw_rect(Rect2(a-Vector2(2,1),Vector2(5,2)),Color("bedc5c"))

func _causeway(c:Node2D,p:Vector2,dir:Vector2,side:Vector2,r:int)->void:
	var edge:=side*(15.+r%5)
	var start:=p-dir*10.7
	var end:=p+dir*10.
	_stone(c,start-edge+dir*(r%3),start+edge+dir*((r>>3)%3),end+edge*.92,end-edge*.93,r)

func _atrium(c:Node2D,view:Rect2,time:float)->void:
	if not view.intersects(Rect2(6080,3520,1050,520)):return
	# Stepped, elliptical limestone rings around the armillary base.
	# The scale of the joints changes as they turn toward the viewer.
	for k in 4:
		var n:=9+7*k
		var rad:=21.+34.*k
		for j in n:
			var angle:=TAU*(j+.21*k)/n
			var direction:=Vector2.from_angle(angle)*Vector2(1.55,.75)
			var edge:=Vector2.from_angle(angle+TAU*.968/n)*Vector2(1.55,.75)
			var p:=LAKE+direction*rad
			if not view.grow(65).has_point(p):continue
			var r:=absi(hash(Vector2i(k,j)))
			var inner:=rad-14.-r%3
			var outer:=rad+16.+r%3
			_stone(c,LAKE+direction*inner,LAKE+edge*inner,LAKE+edge*outer,LAKE+direction*outer,r)
			if r%7==1:
				var q:=p+Vector2(r%13,-8)
				c.draw_line(q-Vector2(3,0),q+Vector2(3,0),Color("e4ffd8"),2.)
				c.draw_line(q,q-Vector2(0,3.+2.*sin(time*3.+j)),Color("e4ffd8"),2.)

func _motes(c:Node2D,view:Rect2,time:float)->void:
	var fields:=[Vector2(916,4640),Vector2(2748,5720),FIRST,Vector2(3920,5640),LAKE]
	for i in fields.size():
		var center:Vector2=fields[i]
		if not view.grow(697).has_point(center):continue
		var tint:=Color("fff2ae") if i<2 else Color("98fff2")
		for j in 53:
			var seedphase:=i*6.86+j*2.6
			var phase:=fposmod(seedphase+time*.34,TAU)
			var p:=center+Vector2(cos(j*6.1)*((j*83)%646),sin(j*3.7)*((j*131)%361))
			if i==2:p=center+(p-center)*.44
			p+=Vector2(sin(phase)*9.,cos(phase*.92)*12.)
			if not view.has_point(p):continue
			var strength:=sin(seedphase+time*1.7)
			if strength<.0:continue
			c.draw_rect(Rect2(p.round()-Vector2(2,2),Vector2(6,6)),Color(tint,.24*strength))
			c.draw_rect(Rect2(p.round(),Vector2(2,2)),Color(tint,strength))

func ground(c:Node2D,view:Rect2,soil:Texture2D,time:float)->void:
	_wood_floor(c,view)
	if soil:_ribbon(c,view,soil)
	_atrium(c,view,time)

func atmosphere(c:Node2D,view:Rect2,time:float)->void:
	_motes(c,view,time)

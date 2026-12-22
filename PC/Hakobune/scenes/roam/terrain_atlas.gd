extends RefCounted
## Cell colours index a far-view map. On the ground, sample small areas of the
## original field paintings as mirrored textures, then add local scenery.
const Dressing := preload("jade_dressing.gd")
const JADE := preload("../valley/art/valley.webp")

const STONE := preload("../valley/art/moss.png")
const GRAY := preload("../valley/art/granite.png")
const FERN := preload("../valley/art/fir.png")
const TREE := preload("../valley/art/oak.png")
const PALETTE := ["ce9852","99b950","42855a","89ac6f","91cb8f","bab16b","795747","70c7bf","625584","4f976c","d8b960","ab9d72"]
const TINT := [Color.WHITE,Color.WHITE,Color(0.61,0.86,0.9),Color(0.85,1.0,1.09),Color(0.7,1,1.17),Color(1,0.88,0.89),Color(0.98,0.84,1.1),Color(0.78,1.1,1.28),Color(.38,.37,.88),Color(.54,.87,1.22),Color(1,.76,1.04),Color(.95,.87,1.4)]
var t
var small:Texture2D
var dirty:=true
var flowers:Array[Texture2D]=[]
var shoreline:Array[Texture2D]=[]
var cliff_face:Texture2D
var crags:Array[Texture2D]=[]
var detail:Dressing
var glow:Texture2D
var soil:Texture2D
var trail_points:=[]
var landing:ArrayMesh

func _init(terrain):
	t=weakref(terrain)
	# Feather small decals from the original painted ground at their native
	# pixel scale. No stretched terrain or whole-screen repeated tiles.
	var image:=JADE.get_image()
	if image==null:return
	if image.is_compressed():image.decompress()
	image.convert(Image.FORMAT_RGBA8)
	image.resize(1280,720,Image.INTERPOLATE_LANCZOS)
	for r:Rect2i in [Rect2i(38,286,83,43),Rect2i(367,149,62,44),Rect2i(72,411,72,38),Rect2i(312,420,88,45),Rect2i(396,251,85,46)]:
		flowers.append(_decal(image,r))
	for r:Rect2i in [Rect2i(492,242,59,57),Rect2i(662,188,68,61),Rect2i(590,330,83,58),Rect2i(470,447,89,52)]:
		shoreline.append(_decal(image,r))
	# Variants include the upper lip and the talus of a different ledge.
	cliff_face=_decal(image,Rect2i(883,89,121,125))
	crags.append(cliff_face)
	crags.append(_decal(image,Rect2i(863,267,164,113)))
	crags.append(_decal(image,Rect2i(810,434,145,113)))
	var soft:=Image.create(64,64,false,Image.FORMAT_RGBA8)
	for y in 64:
		for x in 64:
			var radius:=Vector2(x-32,y-32).length_squared()*.0009765625
			soft.set_pixel(x,y,Color(1,1,1,pow(maxf(0.,1.-radius),2)))
	glow=ImageTexture.create_from_image(soft)
	detail=Dressing.new(glow)
	soil=_decal(image,Rect2i(408,538,58,29))
	landing=_landing_mesh()
	for line:Array in [
		[Vector2(143,5664),Vector2(426,5744),Vector2(678,5856),Vector2(833,5896)],
		[Vector2(881,5868),Vector2(918,5890),Vector2(943,5964),Vector2(948,6108),Vector2(992,6184),Vector2(1096,6208)],
		[Vector2(1404,6208),Vector2(1650,6250),Vector2(1730,6220)],
		[Vector2(1472,5834),Vector2(1622,5848),Vector2(1740,5821),Vector2(1896,5874)],
		[Vector2(1742,5707),Vector2(1767,5757),Vector2(1748,5800),Vector2(1756,5825)]]:
		for k in line.size()-1:
			var a:Vector2=line[k]
			var b:Vector2=line[k+1]
			var n:=ceili(a.distance_to(b)/9)
			var normal:=(b-a).normalized().orthogonal()
			for j in n:
				var u:=float(j)/n
				var offset:=sin(PI*u)*12.+1.8*sin(j*1.64)
				trail_points.append((a.lerp(b,u)+normal*offset).round())

func _decal(source:Image,r:Rect2i)->Texture2D:
	var im:=source.get_region(r)
	for y in r.size.y:
		for x in r.size.x:
			var edge:=Vector2(2*x,2*y)/Vector2(r.size)-Vector2.ONE
			var col:=im.get_pixel(x,y)
			col.a*=1.-smoothstep(.43,.99,edge.length_squared()+float(hash(Vector2i(x,y))%10)*.008)
			im.set_pixel(x,y,col)
	return ImageTexture.create_from_image(im)

func overview(c:Node2D,rect:Rect2)->void:
	if dirty:
		var m=t.get_ref()
		var img:=Image.create(400,225,false,Image.FORMAT_RGB8)
		var lookup:=[]
		for html:String in PALETTE:lookup.append(Color(html))
		for i in m.floor_map.size():
			var col:Color=lookup[m.zones[i]]
			var tile:int=m.floor_map[i]
			if tile==0:
				match m.trails.paving[i]:
					1,4:col=col.lerp(Color("dec98e"),.58)
					2:col=Color("dfb765")
					3:col=Color("e1d299")
			elif i>=176*400+36 and i<176*400+43:tile=3
			match tile:
				1:col=Color("1b7291")
				10:col=Color("bff4ca") if m.sluice else Color("1b7291")
				2:col=Color("584942")
				3:col=Color("ffdb7b")
				4:col=Color("bff4ca") if m.sluice and m.CAUSEWAY.has_point(Vector2i(i%400,i/400)) else Color("ffdb7b")
				5:col=Color("5ab6bd")
				6:col=Color("cd8b74")
				8:col=Color("736256")
			img.set_pixel(i%400,i/400,col)
		small=ImageTexture.create_from_image(img)
		dirty=false
	c.draw_texture_rect(small,rect,false)

func _patch(c:Node2D,where:Vector2,size:Vector2,src:Rect2,tex:Texture2D,fade:Vector2)->void:
	# Blend the edges of the starting landmarks into the adjacent ground.
	var xs:=[0.,fade.x,size.x-fade.x,size.x]
	var ys:=[0.,fade.y,size.y-fade.y,size.y]
	for i in 3:
		for j in 3:
			var vertices:=PackedVector2Array()
			var colors:=PackedColorArray()
			var uv:=PackedVector2Array()
			for corner in [Vector2i(i,j),Vector2i(i+1,j),Vector2i(i+1,j+1),Vector2i(i,j+1)]:
				var p:=Vector2(xs[corner.x],ys[corner.y])
				vertices.append(where+p)
				colors.append(Color(1,1,1,1 if corner.x in [1,2] and corner.y in [1,2] else 0))
				uv.append((src.position+p/size*src.size)/tex.get_size())
			c.draw_polygon(vertices,colors,uv,tex)

# Ground alone is immutable through flood, bridge repair and harvesting.
# Use one mesh per little patch. No texture baking or zoom-dependent caches.
const QUAD:=Vector2(205,112)
const PATCH:=Vector2i(4,4)
var meadow:Dictionary={}

# The bend is painted across a longer basalt shelf in the reference valley.
# Pull its east lip back to the solid cells, leaving the shallow bank,
# stepping stones, bridge, trees and resource coordinates in world space.
func _landing_mesh()->ArrayMesh:
	var points:=PackedVector2Array()
	var colors:=PackedColorArray()
	var uv:=PackedVector2Array()
	var tri:=PackedInt32Array()
	var columns:=[640.,768.,1408.,1536.,1696.,1792.,1920.]
	var rows:=[5280.,5365.,5550.,5632.,5712.,5808.,5915.,6000.]
	var stride:=columns.size()
	for y in rows.size():
		for x in stride:
			var p:=Vector2(columns[x],rows[y])
			var weight:=maxf(0.,(p.x-1408.)/512.)
			var inset:=lerpf(42.,161.,smoothstep(5600.,5780.,p.y))
			var lift:=30.*smoothstep(1408.,1660.,p.x)*smoothstep(5700.,5808.,p.y)
			points.append(p-Vector2(weight*inset,lift))
			uv.append((p-JADE_RECT.position)/JADE_RECT.size)
			var edge:=x==0 or x==stride-1 or y==0 or y==rows.size()-1
			colors.append(Color(1,1,1,0. if edge else 1.))
			if x>0 and y>0:
				var k:=points.size()-1
				tri.append_array(PackedInt32Array([k-stride-1,k-stride,k,k-stride-1,k,k-1]))
	var arrays:=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=points
	arrays[Mesh.ARRAY_TEX_UV]=uv
	arrays[Mesh.ARRAY_COLOR]=colors
	arrays[Mesh.ARRAY_INDEX]=tri
	var mesh:=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	return mesh

func _ground_patch(m,chunk:Vector2i)->ArrayMesh:
	var verts:=PackedVector2Array()
	var shade:=PackedColorArray()
	var uv:=PackedVector2Array()
	var tri:=PackedInt32Array()
	var first:=chunk*PATCH
	for iy in PATCH.y+1:
		for ix in PATCH.x+1:
			var x:=first.x+ix
			var y:=first.y+iy
			var v:=Vector2(x,y)*QUAD
			v+=Vector2(sin(v.y*.003+v.x*.008)*19.,cos(v.x*.004-v.y*.012)*11.).round()
			var id:=clampi(int(v.y)/32,0,224)*400+clampi(int(v.x)/32,0,399)
			verts.append(v)
			shade.append(m.trails.ground_tint(v,TINT[m.zones[id]]).darkened(absf(sin(x+3*y))*.068))
			uv.append(Vector2(134+(x&1)*204,178+(y&1)*114)/Vector2(1280,720))
			if ix>0 and iy>0:
				var k:=verts.size()-1
				var above:=k-PATCH.x-1
				tri.append_array(PackedInt32Array([k-1,above-1,above,k-1,above,k]))
	var arrays:=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=verts
	arrays[Mesh.ARRAY_COLOR]=shade
	arrays[Mesh.ARRAY_TEX_UV]=uv
	arrays[Mesh.ARRAY_INDEX]=tri
	var batch:=ArrayMesh.new()
	batch.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	return batch

func _horizon(c:Node2D,m,view:Rect2)->void:
	var extent:=view.grow(20.)
	var size:=QUAD*Vector2(PATCH)
	for y in range(floori(extent.position.y/size.y),ceili(extent.end.y/size.y)):
		for x in range(floori(extent.position.x/size.x),ceili(extent.end.x/size.x)):
			var index:=Vector2i(x,y)
			if not meadow.has(index):meadow[index]=_ground_patch(m,index)
			c.draw_mesh(meadow[index],JADE)

# Each four-blade tuft used to submit eight alternating lines and rectangles.
# Heights repeat every 6 * 64 and offsets every 32. Only multiples of 4 occur.
# Keep the world position separate to retain the original jitter and depth.
var tufts:Dictionary={}

func _tuft(r:int)->ArrayMesh:
	var key:=r%384
	if tufts.has(key):return tufts[key]
	var verts:=PackedVector2Array()
	var shades:=PackedColorArray()
	var tri:=PackedInt32Array()
	for j in 4:
		var base:=Vector2(j*3,(r>>j)%4)
		var direction:=Vector2(j-1,-(r>>(j+3))%6-1)
		var tip:=base+direction
		var half_width:=direction.normalized().orthogonal()
		var top:=base-Vector2(2,4)
		verts.append_array(PackedVector2Array([base-half_width,base+half_width,tip+half_width,tip-half_width,
				top,top+Vector2(2,0),top+Vector2(2,3),top+Vector2(0,3)]))
		for k in 4:shades.append(Color("6a8c387e"))
		for k in 4:shades.append(Color("e2ed7188"))
		for k in 2:
			var n:=j*8+k*4
			tri.append_array(PackedInt32Array([n,n+1,n+2,n,n+2,n+3]))
	var arrays:=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=verts
	arrays[Mesh.ARRAY_COLOR]=shades
	arrays[Mesh.ARRAY_INDEX]=tri
	var batch:=ArrayMesh.new()
	batch.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	tufts[key]=batch
	return batch

# Valley.webp has a fully opaque core, excluding its stitched perimeter.
# Leave 96 px for foam, shifted flowers and large stones. Water levels,
# banks at the seam, bridge state and flood cues still draw normally.
const JADE_RECT := Rect2(640,5280,1280,720)
const JADE_FADE := Vector2(128,85)
const COVER := JADE_FADE+Vector2(96,96)
const HIDDEN_WATER := Rect2(JADE_RECT.position+COVER,JADE_RECT.size-2.*COVER)
func _water(c:Node2D,m,p:Vector2,k:int,x:int,y:int,r:int,z:int)->void:
	if HIDDEN_WATER.has_point(p):return
	var dest:=Rect2(p-Vector2(16,16),Vector2(32,32))
	var src:=Rect2(Vector2((x%16)*16,(y%12)*16),Vector2(16,16))
	var col:=Color(.81,.97,1.13)
	if z==4:col=Color(.86,1.04,1.08)
	if z==9:col=Color(.85,.96,.84)
	if m.floor_map[k]==5:col=Color(1.59,1.32,1.13)
	if detail:
		c.draw_texture_rect_region(detail.river,dest,src,col)
	if m.floor_map[k]==5 and detail and x>164:
		var wave:=sin(m.f.clock*1.41+r)
		detail.glow(c,p,Vector2(101,62),Color(.72,1.,.68,.31+.06*wave))
		for j in 3:
			var pebble:=p+Vector2((r>>j)%13-9+5*j,(r>>(j+4))%14-7)
			var size:=Vector2(11+j*4,7+j*2)
			c.draw_texture_rect(STONE,Rect2(pebble-size*.5,size),false,Color(.82,1.,.92,.53))
			c.draw_line(pebble+Vector2(-6,2),pebble+Vector2(5,2+wave),Color(.86,1.,1.,.62),1.5)
	if r%5==0:
		var u:=sin(m.f.clock*2.4+r)
		var drift:=p+Vector2((r>>2)%16-8,roundf(7*u))
		c.draw_rect(Rect2(drift,Vector2(3+(r%9),1)),Color(.84,1,1,.39+.27*u))
		if r%4==0:c.draw_rect(Rect2(drift+Vector2(-4,2),Vector2(6,1)),Color(.81,1,1,.52))
	if z==4 and r%83==1 and m.floor_map[k]==1 and detail:
		detail.stamp(c,"lily" if r%2==1 else "lotus",p+Vector2(0,2*sin(m.f.clock+r)),Vector2(.65,.65))
	if z==9 and r%27==1:
		for j in 3:
			var lily:=p+Vector2(4*j-5,(r>>j)%9-4)
			c.draw_rect(Rect2(lily,Vector2(9,6)),Color("21685c"))
			c.draw_rect(Rect2(lily,Vector2(8,4)),Color("98c765"))
			c.draw_rect(Rect2(lily+Vector2(1,0),Vector2(4,1)),Color("def289"))
		if r%3==1:
			c.draw_rect(Rect2(p-Vector2(1,1),Vector2(6,3)),Color("fedfdc"))
			c.draw_rect(Rect2(p,Vector2(2,2)),Color("ffbe68"))
	if m.floor_map[k] not in [1,10] or x<=0 or y<=0 or x>=399 or y>=224:return
	for diff:int in [-1,1,-400,400]:
		if m.floor_map[k+diff] in [1,3,4,5,10]:continue
		var axis:=Vector2(diff,0) if abs(diff)==1 else Vector2(0,diff/400)
		var center:=p+axis*16.
		var wide:=Vector2(0,17) if abs(diff)==1 else Vector2(17,0)
		c.draw_line(center-wide-axis*7,center+wide-axis*7,Color("97eee2"),3.)
		c.draw_line(center-wide,center+wide,Color("5d6758"),11.)
		for j in 3:
			var v:=center+wide*(j*.68-.68)+axis*((r>>(j*3))%7-3)
			var tw:=float((r>>(j*4))%22+15)
			c.draw_texture_rect(STONE,Rect2(v-Vector2(tw*.5,tw*.55),Vector2(tw,tw*.78)),false)
		if r%7==4:
			var scale:=float(35+(r>>5)%25)
			var n:=center+axis*5
			c.draw_texture_rect(STONE,Rect2(n-Vector2(scale,scale)*.5,Vector2(scale,scale*.81)),false)
		var plant:=center+axis*7+wide*(float(r%7)/7.-.5)
		if r%5==0 and z==4 and detail:
			detail.stamp(c,"reed" if r%2==0 else "flowers",plant+axis*3.,Vector2.ONE*(.65+r%19*.02))
		elif r%6<3 and not shoreline.is_empty():
			var side:=0 if axis.x<0 else 1
			if axis.y!=0:side=2 if axis.y<0 else 3
			var tex:Texture2D=shoreline[side]
			if axis.y==0:c.draw_texture(tex,plant-tex.get_size()*.5)
			else:c.draw_texture(flowers[r%5],plant+axis*15.-flowers[r%5].get_size()*.5)


func _slab(c:Node2D,p:Vector2,r:int)->void:
	var origin:=p-Vector2(16,28)
	c.draw_rect(Rect2(origin+Vector2(5,8),Vector2(36,43)),Color("37473b83"))
	c.draw_rect(Rect2(origin,Vector2(32,44)),Color("414e45"))
	for j in 3:
		var base:=origin+Vector2(1,j*14)
		c.draw_rect(Rect2(base,Vector2(30,12)),Color("bdc17b") if j==0 else Color("817b63"))
		c.draw_rect(Rect2(base,Vector2(30,2)),Color("f0e29f") if j==0 else Color("af9f76"))
	if r%4==2:
		for h in 3:
			var seed_offset:=origin+Vector2(4+h*6,(r>>h)%7)
			c.draw_line(seed_offset,seed_offset+Vector2(0,16+h*4),Color("567d3d"),4)
			c.draw_rect(Rect2(seed_offset+Vector2(-2,8+h*4),Vector2(6,4)),Color("88b33d"))
	if r%3==1:
		c.draw_texture_rect(STONE,Rect2(p-Vector2(16,27),Vector2(26,21)),false,Color(.6,.95,.7))

func _bridge(c:Node2D,p:Vector2,narrow:bool)->void:
	var h:=36. if narrow else 66.
	var r:=Rect2(p-Vector2(154,h*.5),Vector2(308,h+14))
	var origin:=JADE.get_size()/Vector2(1280,720)
	var source:=Rect2(490,510,260,80)
	if narrow:source=Rect2(546,126,173,47)
	c.draw_texture_rect_region(JADE,r,Rect2(source.position*origin,source.size*origin))

func _stone_span(c:Node2D,time:float)->void:
	# Lifted limestone blocks with twin cart rails and patinated ribs.
	c.draw_rect(Rect2(5336,3755,784,78),Color("132f42a9"))
	c.draw_rect(Rect2(5336,3743,784,78),Color("324450"))
	for x in range(5338,6118,39):
		var r:=absi(hash(x))
		c.draw_rect(Rect2(x,3809,37,11),Color("5d665d"))
		c.draw_rect(Rect2(x,3809,7,11),Color("80816a"))
		for j in 3:
			var p:=Vector2(x,3745+21*j)
			var hue:=Color("cfca9e") if r%3 else Color("beb990")
			c.draw_rect(Rect2(p,Vector2(38,20)),hue)
			c.draw_rect(Rect2(p,Vector2(37,2)),Color("ede2b2"))
			c.draw_rect(Rect2(p+Vector2(1,16),Vector2(36,4)),Color("aaab89"))
			if (r>>j)%3==1:
				c.draw_rect(Rect2(p+Vector2(11,6),Vector2(12,3)),Color("b5b387"))
				c.draw_rect(Rect2(p+Vector2(23,8),Vector2(5,3)),Color("b5b387"))
	for y:int in [3757,3790]:
		c.draw_rect(Rect2(5338,y,780,6),Color("736751"))
		c.draw_rect(Rect2(5338,y,780,3),Color("a68960"))
		c.draw_rect(Rect2(5338,y,780,1),Color("f0d889"))
	for y:int in [3748,3810]:
		c.draw_rect(Rect2(5338,y-6,780,7),Color("5c7b76"))
		c.draw_rect(Rect2(5338,y-7,780,2),Color("f6df98"))
		for j in 9:
			var p:=Vector2(5332+j*97,y)
			c.draw_rect(Rect2(p-Vector2(0,23),Vector2(17,26)),Color("314751"))
			c.draw_rect(Rect2(p-Vector2(1,23),Vector2(17,8)),Color("98a17e"))
			c.draw_rect(Rect2(p-Vector2(2,25),Vector2(20,5)),Color("e7dfa3"))
			c.draw_rect(Rect2(p+Vector2(2,-17),Vector2(5,16)),Color("6f8d7d"))
			c.draw_rect(Rect2(p+Vector2(9,-14),Vector2(4,8)),Color("85f9d4"))
			if glow:
				var shimmer:=.34+.18*sin(time*2.+j*.9)
				c.draw_texture_rect(glow,Rect2(p-Vector2(9,30),Vector2(40,36)),false,Color(.48,1,.87,shimmer))

func _garden_span(c:Node2D)->void:
	# A single suspension bridge between the walking trail and the atrium.
	# Only the center span repeats; anchor blocks occur at the two banks.
	var scale:=JADE.get_size()/Vector2(1280,720)
	c.draw_rect(Rect2(5328,3776,800,49),Color("142c4091"))
	for i in 8:
		var bend:=roundf(6.*sin(PI*i/7.))
		var deck:=Rect2(5328+100*i,3751+bend,101,49)
		c.draw_texture_rect_region(JADE,deck,Rect2(Vector2(573,142)*scale,Vector2(99,27)*scale))
	for bank in [0,1]:
		for j in 5:
			var p:=Vector2(5330+j*198,3756+bank*45)
			c.draw_rect(Rect2(p-Vector2(6,32),Vector2(14,39)),Color("3d3329"))
			c.draw_rect(Rect2(p-Vector2(4,31),Vector2(10,36)),Color("9b6b42"))
			c.draw_rect(Rect2(p-Vector2(4,31),Vector2(4,34)),Color("d39c60"))
			c.draw_rect(Rect2(p-Vector2(5,33),Vector2(12,6)),Color("ffdf9d"))
			if j<4:
				var curve:=PackedVector2Array()
				for v in 17:
					curve.append(p+Vector2(198.*v/16.,-24.+15.*sin(PI*v/16.)))
				c.draw_polyline(curve,Color("42291f"),4.)
				c.draw_polyline(curve,Color("c79561"),2.)

func _cave(c:Node2D,center:Vector2)->void:
	var gate:=center+Vector2(0,246)
	c.draw_rect(Rect2(gate-Vector2(48,30),Vector2(96,72)),Color("6e5442"))
	c.draw_rect(Rect2(gate-Vector2(41,32),Vector2(82,69)),Color("332a3d"))
	for side:int in [-1,1]:
		for i in 3:
			var p:=gate+Vector2(side*64-30,8-i*14)
			c.draw_texture_rect(GRAY,Rect2(p,Vector2(60,41)),false,Color(.82,.75,1))
		for i in 2:
			var p:=gate+Vector2(side*48+side*i*7,19-i*11)
			c.draw_rect(Rect2(p,Vector2(3,12)),Color("9ad8fb"))
	for j in 6:
		c.draw_rect(Rect2(gate+Vector2(-33,-27+j*11),Vector2(66,2)),Color("645477"))
	if glow:
		c.draw_texture_rect(glow,Rect2(gate-Vector2(110,83),Vector2(220,145)),false,Color("669fd047"))
		if center.x==2760.:
			# The apron between cascades sparkles; the side stream does
			# not cover the three traversable cells of the entrance.
			for signum:int in [-1,1]:
				var pool:=center+Vector2(signum*198,236)
				c.draw_texture_rect(glow,Rect2(pool-Vector2(147,48),Vector2(294,102)),false,Color("25cfdbc0"))
				var scale:=JADE.get_size()/Vector2(1280,720)
				for n in 6:
					var at:=pool+Vector2(signum*(n*26-68),-8.+9.*sin(n*1.1))
					var src:=Rect2(Vector2(607,43)*scale,Vector2(69,18)*scale)
					c.draw_texture_rect_region(JADE,Rect2(at-Vector2(23,6),Vector2(46,12)),src,Color(1,1,1,.57))


func _spate(c:Node2D,m)->void:
	# Show the waterline above and below the stones during the warning.
	# Only when the crossing has been safely cleared does foam cover it.
	var covered:bool=m.flooded
	var t:float=m.f.clock
	# Vertices follow the inside edges of the two banks around the ford.
	# Reproject the neighbouring reach, fading out under the existing foam.
	# Keep the rock tops legible until the crossing is actually closed.
	var crest:float=1. if covered else m.rise
	if covered:
		var rows:=[-59.,-36.,-20.,-11.,3.,15.,26.,48.,61.]
		var left:=[1181.,1189.,1185.,1179.,1172.,1176.,1183.,1187.,1190.]
		var right:=[1306.,1319.,1329.,1333.,1334.,1328.,1318.,1305.,1301.]
		var opacity:=[0.,.20,.68,.99,1.,.99,.86,.27,0.]
		var cols:=[0.,.071,.31,.60,.94,1.]
		var upstream:=[612.,604.,589.,572.,558.,545.,537.,532.,531.]
		for row in rows.size()-1:
			for col in cols.size()-1:
				var points:=PackedVector2Array()
				var colors:=PackedColorArray()
				var uv:=PackedVector2Array()
				for d in [Vector2i.ZERO,Vector2i.RIGHT,Vector2i.ONE,Vector2i.DOWN]:
					var j:int=row+d.y
					var u:float=cols[col+d.x]
					var phase:=sin(t*2.5-j*1.65+u*6.)
					var p:=Vector2(lerpf(left[j],right[j],u)+phase*1.8,5648.+rows[j])
					points.append(p.round())
					var alpha:float=0. if u==0. or u==1. else opacity[j]
					colors.append(Color(.93,1.,1.,alpha))
					uv.append(Vector2(upstream[j]+u*79.+phase*2.,193.+j*13.-sin(t*2.7)*2.)/Vector2(1280,720))
				c.draw_polygon(points,colors,uv,JADE)
	for j in 34:
		var phase:=fposmod(t*.88+j*.173,1.)
		var side:float=-1. if j%2 else 1.
		var y:float=5607.+phase*84. if covered else 5646.+side*(24.-crest*10.+phase*9.)
		var x:=1190.+(j*47)%123+3.*sin(t*3.2+j)
		var q:=Vector2(x,y).round()
		var a:float=.86*sin(phase*PI)*crest
		c.draw_rect(Rect2(q,Vector2(4+j%9,2)),Color(.90,1,1,a))
		c.draw_rect(Rect2(q-Vector2(3,2),Vector2(3,3)),Color(.67,.95,1,a))
	for x:int in [1145,1383]:
		var gate:=Vector2(x,5625)
		c.draw_rect(Rect2(gate-Vector2(2,26),Vector2(5,32)),Color("49351f"))
		var color:=Color("ef5d3a") if covered else Color("ffbe51")
		c.draw_colored_polygon(PackedVector2Array([gate-Vector2(0,26),gate+Vector2(17,-22+2*sin(t*6.)),gate-Vector2(0,15)]),color)

func draw(c:Node2D)->void:
	var m=t.get_ref()
	var view:Rect2=m.f.bounds().grow(28).intersection(Rect2(Vector2.ZERO,m.SIZE))
	# Offscreen terrain captures and the route inspector have no live veil.
	if "fog" in m.f and m.f.fog != null and is_instance_valid(m.f.fog.veil) and m.f.fog.veil.visible:
		view=view.intersection(m.f.fog.terrain_clip.grow(50.))
		if not view.has_area():return
	_horizon(c,m,view)
	m.trails.ground(c,view,soil,m.f.clock)
	var live:bool="cues" in m.f and m.f.cues!=null
	var margin:=view.grow(60)
	var ledges:=PackedInt32Array()
	var a:=Vector2i((margin.position/32).floor()).max(Vector2i.ZERO)
	var b:=Vector2i((margin.end/32).ceil()).min(m.GRID)
	for y in range(a.y,b.y):
		for x in range(a.x,b.x):
			var k:int=y*400+x
			var r:=absi(hash(Vector2i(x,y)))%65536
			var z:int=m.zones[k]
			var p:=Vector2(16+x*32,16+y*32)
			var tile:int=m.floor_map[k]
			match tile:
				1,3,4,5,10:
					_water(c,m,p,k,x,y,r,z)
				2:
					if detail and m.passes.ridges[k]:
						ledges.append(k)
						continue
					var h:=45+r%28
					if y<224 and x%2==1 and m.floor_map[k+400]!=2 and cliff_face:
						var face:Texture2D=crags[r%3]
						var size:=Vector2(118+r%31,92+r%19)
						var hue:=Color(.94,.94,1)
						if p.y<4760 and p.distance_squared_to(Vector2(2760,4620))<150000:
							hue=Color(.58,.61,.85)
						if glow:
							c.draw_texture_rect(glow,Rect2(p-Vector2(78,21),Vector2(156,74)),false,Color("2c245b95"))
						c.draw_texture_rect(face,Rect2(p-size*Vector2(.5,.71),size),false,hue)
						if r%5==0:
							c.draw_texture_rect(STONE,Rect2(p-Vector2(12,-3),Vector2(42,32)),false)
					else:
						c.draw_texture_rect(STONE if r%3 else GRAY,Rect2(p-Vector2(h*.5,h*.67),Vector2(h,h*.94)),false,Color(.72,.74,.99) if z==8 else Color.WHITE)
					if r%11==1 and z in [2,6,10]:
						c.draw_texture_rect(FERN,Rect2(p-Vector2(40,106),Vector2(80,96)),false)
				7:
					var light:=1.-smoothstep(48.,285.,p.distance_to(Vector2(2760,4620)))
					var shade:=Color(.22,.28,.65).lerp(Color(.39,.60,1.12),light)
					var bed:=Rect2(p-Vector2.ONE*16,Vector2(32,32))
					var texel:=Rect2(Vector2((x%16)*16,(y%12)*16),Vector2(16,16))
					if detail:c.draw_texture_rect_region(detail.basalt,bed,texel,shade.darkened(.14))
					c.draw_rect(bed,Color("161833a1"))
					if r%14==1:
						for j in 3:
							var shard:=p+Vector2((r>>(j*4))%18-9,j*4-5)
							c.draw_rect(Rect2(shard,Vector2(6,5)),Color("8965b8"))
							c.draw_rect(Rect2(shard,Vector2(4,2)),Color("81c5ea"))
				8:_slab(c,p,r)
				_:
					if z==2 and r%8==0 and not m.trails.trail_at(p):
						var w:=62+r%39
						var bough:=Rect2(p-Vector2(w*.5,w*.96),Vector2(w,w))
						var opacity:float=m.f.cues.foliage(-k-1,bough,p) if live else 1.
						c.draw_texture_rect(FERN if r%5 else TREE,bough,false,Color(.72,.81,.9,opacity))
					elif z==9 and r%5==1 and not m.trails.trail_at(p):
						for j in 4:
							var q:=p+Vector2(j*3-5,2)
							c.draw_line(q,q-Vector2(3,5+(r>>(j+1))%13),Color("3c7049"),2.)
					elif z in [5,6,10] and r%19==2 and not m.trails.trail_at(p):
						c.draw_texture_rect(GRAY,Rect2(p,Vector2(12+r%13,10+r%10)),false)
					elif detail and r%43==14 and not m.trails.trail_at(p):
						detail.stamp(c,"flowers",p,Vector2(.58+r%23*.01,.63))
					elif r%22==10 and not flowers.is_empty() and not m.trails.trail_at(p):
						var g:Texture2D=flowers[r%5]
						c.draw_texture(g,p-g.get_size()*.5,TINT[z])
					elif r%4==0:
						var q:=p+Vector2((r>>5)%22-11,(r>>8)%24-12)
						c.draw_mesh(_tuft(r),null,Transform2D(0.,q))
	for v:Vector2 in m.PATHS:
		if v.y in [5824.,5640.,5432.]:continue
		var bank:=v if v.x<6200 else Vector2(m._flow(v.y),v.y)
		if view.grow(162).has_point(bank):_bridge(c,bank,v.y==3040)
	if view.intersects(Rect2(5310,3710,840,128)):
		if m.sluice:_stone_span(c,m.f.clock)
		else:_garden_span(c)
	for i in m.bridges.size():
		var p:Vector2=m.bridges[i]
		if not view.grow(162).has_point(p):continue
		if i in m.built:_bridge(c,p,false)
		else:
			for j in 10:
				var q:=p+Vector2(j*24-110,sin(j)*8)
				c.draw_texture_rect(STONE,Rect2(q-Vector2(10,7),Vector2(20,11)),false,Color(.76,.96,.96,.84))
	for center:Vector2 in m.CAVES:
		if view.grow(100).has_point(center+Vector2(0,246)):_cave(c,center)
	if view.intersects(JADE_RECT) and landing:
		c.draw_mesh(landing,JADE)
	if (m.flooded or m.rise>0.) and view.intersects(m.STONES.grow(52)):_spate(c,m)
	if soil:
		var visible_trails:=view.grow(26.)
		for p:Vector2 in trail_points:
			if visible_trails.has_point(p):
				var grit:=absi(hash(Vector2i(p)))
				var w:=31.+grit%9+4.*sin(p.x*.028)
				var width:=Vector2(w,w*.83)
				c.draw_texture_rect(soil,Rect2(p-width*.5,width),false,Color(1,.98,.94,.62))
				if grit%3==1:
					var stone:=p+Vector2((grit>>3)%15-7,(grit>>2)%24-12)
					c.draw_rect(Rect2(stone,Vector2(5,3)),Color("a6734e74"))
					c.draw_rect(Rect2(stone,Vector2(4,1)),Color("f7dfa3d1"))
	if view.intersects(Rect2(6230,2660,700,510)):
		var s:=JADE.get_size()/Vector2(1280,720)
		_patch(c,Vector2(6370,2660),Vector2(434,340),Rect2(Vector2(500,0)*s,Vector2(290,126)*s),JADE,Vector2(70,38))
	for fall:Vector2 in [Vector2(1270,5325),Vector2(6568,2770)]:
		if not view.grow(80).has_point(fall):continue
		for j in 14:
			var phase:=fposmod(j*.18+m.f.clock*.94,1.)
			var q:=fall+Vector2((j*19)%49-24,13+phase*17)
			c.draw_circle(q,3+phase*5,Color(.85,1,1,.64*(1.-phase)))
	if view.intersects(Rect2(10200,4000,1200,1000)):
		var center:=Vector2(10800,4500)
		for k in range(3,8):
			var points:=PackedVector2Array()
			for j in 33:
				points.append(center+Vector2.from_angle(float(j)/32*TAU)*Vector2(18,14)*k)
			c.draw_polyline(points,Color("c6b68187") if k%2==0 else Color("78695682"),4.)
	if detail:
		# Borders come after all ground overlays, especially the dock
		# crossing. A path texture must never cover a closed pass.
		for k in ledges:
			var cell:=Vector2i(k%400,k/400)
			var p:=Vector2(cell*32)+Vector2(16,16)
			detail.ridge(c,p,absi(hash(cell))%65536,m.zones[k],cell.x%2==1 and cell.y%2==1)
		detail.detail(c,view,m.f.clock)
	m.trails.atmosphere(c,view,m.f.clock)
	if (m.winds or m.mist) and view.size.x<5200:
		for j in 23:
			var pos:=view.position+Vector2(fposmod(137*j+90*m.f.clock,view.size.x),fposmod(251*j+7*m.f.clock,view.size.y))
			if m.winds and m.zone(pos) in ["plateau","cliff"]:
				c.draw_line(pos,pos+Vector2(24+j%34,-4),Color(1,.97,.71,.56),2.)
			elif m.mist and m.zone(pos)=="marsh":
				c.draw_circle(pos,80+j%35,Color(.72,.82,.84,.064))

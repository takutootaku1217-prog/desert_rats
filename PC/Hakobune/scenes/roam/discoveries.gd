extends RefCounted
## Points of interest use real world coordinates. Only walking creates a
## discovery. Panning can revisit the scenery, but never reveal a living thing.
const DRIPSTONE=preload("wet_wall.png")
const RELIC=preload("relic.png")
const SPRING=preload("springs.png")
const GLOW=preload("../valley/art/hollow.png")
const I=GameData.Item
const ENTRIES=[
	[Vector2(904,4632),Vector2(448,306),Rect2(768,482,768,534)],
	[Vector2(2580,5720),Vector2(518,328),Rect2(0,0,753,471)],
	[Vector2(3000,5920),Vector2(450,302),Rect2(798,0,723,475)],
	[Vector2(2760,4888),Vector2(736,410),Rect2(0,45,1774,815)],
	[Vector2(3900,5670),Vector2(201,142),Rect2(13,482,720,540)],
	[Vector2(6600,3780),Vector2(398,296),Rect2(13,482,720,540)]
]
const TITLES=["木の洞を調べる","巨骨の足もとを調べる","頭骨の割れ目を調べる","滝の奥を調べる","石のアーチを調べる","星の輪を回す"]
const NOTES=[
 "実を運ぶ動物の道。北東の木陰に木の実が生っている",
 "琥珀色の抜け殻。西の草原で持ち主を探そう",
 "岩肌に鉄の筋が続く。北の双瀑には晶柱もある",
 "鉄製ピッケルを持った人だけ、滝の奥へ進める",
 "北東の湖を西から渡ると、水門を動かす星の輪がある",
 "水門が開いた。東西の石橋で荷車も北東の黄金樹の丘へ。"
]
# Extra deposits are appended once. Established sites and wild IDs stay
# untouched, even when loading an existing c99a950 world.
const SITES=[
	[886,4574,"fruit",3],[1056,4528,"fruit",3],[991,4440,"oak",5],
	[2375,5865,"vein",4],[2613,5608,"rich",8],[2928,5972,"rich",8],
	[2837,4604,"rich",8],[2688,4512,"core",4],[3894,5830,"rush",4],
	[4098,5588,"bower",4],[6454,3855,"crystal",5],[6660,3888,"crystal",5],
	[6730,3704,"core",5]
]
# The loose iron vein sits on the western lip, outside the two solid cells.
# It is always appended after stable v1 addresses and animal homes have loaded.
# Its existing depletion / growth cycle is the durable proof of clearance.
const NOTCH := Vector2(1968,6016)
var opened := false
var cut_time := -10.
var f
var examined:int=0
var carried_in:int=-1
var pulse:float=-20.
var pulse_at:Vector2
var markers=[]
var last_note:=""
var note_until:=-1.
var shimmer:Texture2D
var spr:=[]
var masks:Array[BitMap]=[]
func _init(world):
	f=world

func setup(row:Dictionary):
	examined=int(row.get("read",0))
	carried_in=int(row.get("flood",-1))
	if not row.has("version"):
		for row_data in SITES:
			var p:=Vector2(row_data[0],row_data[1])
			for step in 41:
				var q:Vector2=(p+Vector2.from_angle(step*2.4)*sqrt(step)*22.).round()
				if not f.terrain.harvest_ground(q):continue
				if not f.nodes.nearby(Rect2(q-Vector2(40,38),Vector2(80,76))).is_empty():continue
				var node:Dictionary=f.nodes._add(q,row_data[2],row_data[3],1)
				node.name="豊かな"+f.nodes.TYPES[node.art][1]
				break
	# Trimmed atlas regions are scaled once and cached for nearest sampling.
	if DisplayServer.get_name()=="headless":return
	var pic:=RELIC.get_image()
	for j in ENTRIES.size():
		var region:Rect2=ENTRIES[j][2]
		var part:Image=(SPRING.get_image() if j==3 else pic).get_region(Rect2i(region))
		if j==4:
			# The flooded forecourt has an empty socket. Only the island
			# holds the complete armillary that operates the sluice.
			part.fill_rect(Rect2i(244,143,239,227),Color.TRANSPARENT)
		var size:Vector2=ENTRIES[j][1]*.95
		part.resize(roundi(size.x),roundi(size.y),Image.INTERPOLATE_LANCZOS)
		spr.append(ImageTexture.create_from_image(part))
		var mask:=BitMap.new()
		mask.create_from_image_alpha(part,.40)
		masks.append(mask)
	var soft:=Image.create(48,48,false,Image.FORMAT_RGBA8)
	for y in 48:
		for x in 48:
			soft.set_pixel(x,y,Color(1,1,1,pow(maxf(0.,1.-Vector2(x-24,y-24).length_squared()/576.),2)))
	shimmer=ImageTexture.create_from_image(soft)

func save_data()->Dictionary:
	return {"version":1,"read":examined,"flood":carried_in}

static func valid(v)->bool:
	return v is Dictionary and v.get("version")==1 and v.get("read") is int and v.read>=0 and v.read<64 and v.get("flood") is int and v.flood>=-1

func find_cut():
	var ore:Dictionary={}
	for k in f.nodes.nearby(Rect2(NOTCH-Vector2.ONE*2,Vector2.ONE*4)):
		var site:Dictionary=f.nodes.all[k]
		if site.art=="rich" and site.pos==NOTCH:
			ore=site
			break
	if ore.is_empty():
		ore=f.nodes._add(NOTCH,"rich",f.nodes.TYPES.rich[3],1)
	if ore.cycle>0 or ore.empty:
		free_cut(true)
	else:
		ore.keystone=true
		ore.name="道をふさぐ鉄の岩"

func free_cut(restoring:=false):
	if opened:return
	opened=true
	f.terrain.open_cut()
	if restoring:return
	cut_time=f.clock
	f.cues.mix.play("clatter",f.screen(NOTCH),-9.)
	f.notice("巨骨の草原への近道が開いた！　荷車も通れます",4.)
	print("NOTCH pass cleared at ",snappedf(f.clock,.01)," delivery remains in pack")

func _falling_stones(c:Node2D):
	var age:float=f.clock-cut_time
	if age<0. or age>1.2:return
	var center:=NOTCH+Vector2(48,0)
	for i in 27:
		var t:=age-.013*float(i)
		if t<=0. or t>.82:continue
		var u:=t/.82
		var side:float=1. if i%2==0 else -1.
		var shift:=Vector2((i%7-3)*9.*u,side*(12.+i%4*6.)*u)
		var spot:=center+Vector2(19*cos(i*6.8),sin(i*1.8)*17)+shift
		var lift:=absf(sin(u*PI*1.5))*(1.-u)*(40.+i%6*6.)
		var r:=2.+i%4
		var a:=1.-smoothstep(.62,1.,u)
		c.draw_rect(Rect2(spot.round(),Vector2(r*2,2)),Color(.25,.13,.07,.38*a))
		spot=(spot-Vector2(0,lift+r)).round()
		c.draw_rect(Rect2(spot,Vector2(r*2,r+1)),Color(.32,.22,.24,a))
		c.draw_rect(Rect2(spot+Vector2(1,-1),Vector2(r+1,2)),Color(.96,.68,.41,a))

func after_flood():
	var number:=floori(f.elapsed/100.)
	if number<=carried_in:return
	carried_in=number
	var p:=Vector2(1126,5720)
	for k in f.nodes.nearby(Rect2(p-Vector2(68,68),Vector2(136,136))):
		var n:Dictionary=f.nodes.all[k]
		if n.loose and not n.empty and n.item==I.WOOD:return
	f.nodes.drop(p,I.WOOD,3)
	if f.visible_at(p):f.report("水が引いて、西岸に流木が届いた",p)
	print("DELTA driftwood tide=",number," at=",p)

func within()->int:
	var p:Vector2=f.crew[f.active].pos
	for j in ENTRIES.size():
		var d:Vector2=p-ENTRIES[j][0]
		if (d/Vector2(176,119)).length_squared()<=1.0 and (j!=3 or d.y>=-32):return j
	return -1

func investigate(k:int):
	if k<0 or k!=within():return
	last_note=NOTES[k]
	if k==5:
		if f.terrain.open_sluice():
			pulse=f.clock
			pulse_at=ENTRIES[k][0]
		else:last_note="東西の石橋は開通済み。荷車も北東の黄金樹の丘へ。"
	elif not (examined & (1<<k)):
		var loot:int=[I.FOOD,I.CARAPACE,I.IRON_ORE,I.STONE,I.TIDE_FLAX][k]
		var p:Vector2=f.crew[f.active].pos
		f.nodes.drop(p,loot,2 if k!=1 else 1)
		f.notice("足もとに"+f.item_name(loot)+"　右クリックで拾う")
		pulse=f.clock
		pulse_at=p
	examined|=1<<k
	note_until=f.clock+6.0
	print("DELTA inspected ",k," flags=",examined," t=",f.clock)

func _draw_mist(c:Node2D,p:Vector2,a:float):
	for side:int in [-1,1]:
		var foot:=p+Vector2(side*208,-32)
		for j in 31:
			var u:=fposmod(f.clock*1.27+j*.139,1.)
			var wave:Vector2=foot+Vector2(sin(j*2.15)*43.,-274.+274.*u)
			c.draw_line(wave.round(),(wave+Vector2(sin(u*9.),8.+j%11)).round(),Color(.86,1.,1.,a*(.17+.17*sin(j))),2.)
		for j in 13:
			var q:Vector2=foot+Vector2(sin(j*11.56)*51.,cos(j*1.12)*6.+4.*sin(f.clock*5.+j))
			c.draw_texture_rect(shimmer,Rect2(q-Vector2(28,20),Vector2(56,36)),false,Color(.82,1.,1.,a*.4))

const CENTER:=Vector2(2760,4620)
func under_roof(p:Vector2)->bool:
	return p.distance_squared_to(CENTER)<113000 and f.terrain.floor_map[f.terrain._id(f.terrain._cell(p))]==7
func inside()->bool:
	for adventurer in f.crew:
		if under_roof(adventurer.pos) or (adventurer.pos.y<4870 and adventurer.pos.y>4800 and absf(adventurer.pos.x-CENTER.x)<54):return true
	return false

const ANCIENT:=Vector2(10752,1312)
const TREE:=6
var occluded:Dictionary={}

func _base(j:int)->Vector2:
	return ANCIENT if j==TREE else ENTRIES[j][0]

func _rect(j:int)->Rect2:
	var size:Vector2=Vector2(522,357) if j==TREE else ENTRIES[j][1]
	return Rect2(_base(j)-Vector2(size.x*.5,size.y-12),size)

func sort_objects(rows:Array,view:Rect2):
	# Feet, approaches and foreground arches share the same depth order.
	# Fade a structure only where it actually overlaps an occupied sprite.
	occluded.clear()
	if spr.is_empty():return
	for j in TREE+1:
		if j==3:continue
		var box:=_rect(j)
		if not view.intersects(box):continue
		var base:=_base(j)
		var mask:BitMap=masks[0 if j==TREE else j]
		var candidates:Array=f.crew.map(func(member):return member.pos)
		for row in rows:
			if row[0]>base.y or row[0]<box.position.y:continue
			match row[1]:
				2:candidates.append(f.nodes.all[row[2]].pos)
				3:candidates.append(f.wild.all[row[2]].pos)
				4:candidates.append(f.boxes[row[2]].pos)
		for i in candidates.size():
			var p:Vector2=candidates[i]
			if p.y>base.y or not box.has_point(p):continue
			for offset:int in [11,27,39]:
				var uv:Vector2=(p-Vector2(0,offset)-box.position)/box.size
				if uv.y>=0. and mask.get_bitv(Vector2i(uv*Vector2(mask.get_size()))):
					if not occluded.has(j):occluded[j]=[]
					occluded[j].append(Vector3(snappedf(p.x,4),snappedf(p.y-20,4),.17 if i<f.crew.size() else .39))
					break
		rows.append([base.y,5,j])

func paint_object(c:Node2D,j:int):
	var box:=_rect(j)
	var pos:=_base(j)
	var surface:Texture2D=spr[0 if j==TREE else j]
	if occluded.has(j):
		c.draw_mesh(_window_mesh(j,box,occluded[j]),surface)
	else:c.draw_texture_rect(surface,box,false)
	if j==5:
		var heart:=pos-Vector2(-2,146)
		var opened:bool=f.terrain.sluice
		var glow_tint:=Color("65ffe1b0") if opened else Color("ffd65d85")
		c.draw_texture_rect(shimmer,Rect2(heart-Vector2(76,76),Vector2(152,152)),false,glow_tint)
		var rotation:float=f.clock*(1.75 if opened else .48)
		for i in 3:
			var phi:=rotation+TAU*i/3.
			var spark:=heart+Vector2.from_angle(phi)*Vector2(53,11)
			c.draw_texture_rect(shimmer,Rect2(spark-Vector2(12,12),Vector2(24,24)),false,glow_tint)
			c.draw_rect(Rect2(spark.round()-Vector2(2,2),Vector2(4,4)),Color("ffffd8"))
	if j in [0,1,4,5,TREE]:
		for i in 9:
			var t:float=i*2.78+f.clock
			var q:=pos+Vector2(sin(t*.58)*box.size.x*.37,-56-30*cos(t*.77))
			c.draw_rect(Rect2(q.round(),Vector2(2,2)),Color(1,.91,.42,.5+.43*cos(t)))

func draw(c:Node2D):
	var view:Rect2=f.bounds()
	if spr.is_empty():return
	_falling_stones(c)
	for j in TREE+1:
		var pos:=_base(j)
		var box:=_rect(j)
		if j==3:
			if not view.intersects(box.grow(250)):continue
			if inside():
				_draw_grotto(c)
			else:
				f.terrain.art.detail.roof(c,f.clock)
				c.draw_texture_rect(spr[3],box,false)
				_draw_mist(c,pos,1.)
			continue
		if not view.intersects(box):continue
		var size:=box.size
		for signum:int in [-1,1]:
			var q:=pos+Vector2(signum*size.x*.295,-15)
			c.draw_texture_rect(shimmer,Rect2(q-Vector2(size.x*.25,33),Vector2(size.x*.5,64)),false,Color("29213d94"))
		c.draw_texture_rect(shimmer,Rect2(pos-Vector2(size.x*.6,78),Vector2(size.x*1.2,108)),false,Color("18312073"))
	if f.clock-pulse<1.25:
		var t:float=(f.clock-pulse)/1.25
		c.draw_arc(pulse_at,14.+t*61.,0,TAU,36,Color(.96,.87,.47,1.-t),2.)

func _draw_grotto(c:Node2D):
	var center:=Vector2(2760,4620)
	c.draw_texture_rect(shimmer,Rect2(center-Vector2(371,303),Vector2(742,606)),false,Color("0f1c4766"))
	# The distant broken wall follows the solid lip of the walkable basin.
	# Only its southern talus reaches the tread. Foreground is open at the stair.
	c.draw_texture_rect(DRIPSTONE,Rect2(center-Vector2(372,387),Vector2(744,432)),false)
	_scree(c,center)
	_trickle(c,center)
	for i in 13:
		var phi:=(i+.8)*PI/14.
		var point:=center+Vector2.from_angle(phi)*Vector2(274,226)+Vector2(8*sin(52*i),6*cos(18*i))
		if point.y>center.y+153. and absf(point.x-center.x)<69.:continue
		var tex:Texture2D=f.terrain.art.GRAY if i%3==0 else f.terrain.art.STONE
		var size:=Vector2(52.+(i%2)*22.,28.+(i%4)*9.)
		c.draw_texture_rect(tex,Rect2(point-size*.5,size),false,Color(.53,.58,.96))
	for j in 8:
		var phase:=fposmod(f.clock*.45+j*.147,1.)
		var p:=center+Vector2(172.*cos(6.*j),115.*sin(8.*j))
		var points:=PackedVector2Array()
		for k in 17:
			points.append(p+Vector2.from_angle(TAU*k/16.)*Vector2(37,11)*phase)
		c.draw_polyline(points,Color(.38,.94,1.,.45*(1.-phase)),1.3)
	for i in 65:
		var t:float=f.clock*.44+float(i)*1.7
		var p:=center+Vector2(sin(67*i+1.)*209.+sin(t)*9.,cos(17*i+2.)*158.+sin(t*.84)*8.)
		if i%4==0:c.draw_texture_rect(shimmer,Rect2(p-Vector2(10,10),Vector2(20,20)),false,Color(.19,.75,1.,.14+sin(t)*.11))
		c.draw_rect(Rect2(p.round(),Vector2(2,2)),Color(.67,.96,1,.32+sin(t)*.31))
	for j in 7:
		var p:Vector2=center+[Vector2(-244,-43),Vector2(-182,131),Vector2(223,77),Vector2(163,167),Vector2(201,-126),Vector2(-38,-182),Vector2(73,-160)][j]
		var u:=.4+sin(f.clock*1.8+j)*.13
		c.draw_texture_rect(shimmer,Rect2(p-Vector2(64,58),Vector2(128,92)),false,Color(.1,.86,1,u))
		if j==1 or j==2:
			var sz:=Vector2(42,43) if j==1 else Vector2(32,33)
			c.draw_texture_rect_region(GLOW,Rect2(p-Vector2(sz.x*.5,sz.y*.9),sz),Rect2(524,526,455,471))

# Taper the rockwork into the edge of the worn floor. Avoid repeating a
# single giant boulder and leave the centre clear for moving silhouettes.
func _scree(c:Node2D,center:Vector2):
	for i in 17:
		var arc:=PI*(1.005+.99*float(i)/16.)
		var p:=center+Vector2.from_angle(arc)*Vector2(254,202)
		var intensity:=.7 if absi(i-8)>3 else .38
		c.draw_texture_rect(shimmer,Rect2(p-Vector2(72,62),Vector2(144,118)),false,Color(.05,.08,.2,intensity))
		if absi(i-8)<=2:continue
		var w:=32+absi(hash(i*719))%43
		var h:=21+absi(hash(i*121))%26
		var size:=Vector2(w,h)
		var tex:Texture2D=f.terrain.art.GRAY if i%3 else f.terrain.art.STONE
		c.draw_texture_rect(tex,Rect2((p-size*.5).round(),size),false,Color(.26,.37,.69))
		var small:=p+Vector2(18+7*sin(7.*i),5+8*cos(9.*i))
		c.draw_texture_rect(f.terrain.art.GRAY,Rect2(small,Vector2(19+i%4,13+i%7)),false,Color(.34,.56,.83))
	for pt in [Vector2(-201,-140),Vector2(199,-146),Vector2(-250,-69),Vector2(247,-76)]:
		var place:Vector2=center+pt
		c.draw_texture_rect(f.terrain.art.STONE,Rect2(place-Vector2(32,30),Vector2(68,48)),false,Color(.32,.36,.64))

# Short lengths of glint on the spring, then individual drops in shallow pools.
func _trickle(c:Node2D,center:Vector2):
	var fall:=center+Vector2(-276,-207)
	for i in 7:
		var q:=fposmod(f.clock*1.73+.417*i,1.)
		var a:=fall+Vector2(i%3-1,q*131.)
		c.draw_line(a,a+Vector2(0,8.),Color(.51,.94,1.,.76*sin(q*PI)),1.4)
	for i in 4:
		var t:=fposmod(f.clock*(.48+i*.04)+i*.38,1.)
		var p:Vector2=center+[Vector2(-250,-60),Vector2(-107,-139),Vector2(126,-134),Vector2(203,-65)][i]
		if t<.47:
			var h:float=88.*(1.-pow(t/.47,2.))
			c.draw_line(p-Vector2(0,h+4.),p-Vector2(0,h),Color(.43,1.,1.,.82),1.8)
		else:
			var r:=(t-.47)/.53
			var splash:=PackedVector2Array()
			for j in 15:
				splash.append(p+Vector2.from_angle(j*TAU/14.)*Vector2(24.,8.)*r)
			c.draw_polyline(splash,Color(.68,.97,1.,.71*(1.-r)),1.25)
	# Continuous rock shadow at the stair shoulder. The den stays dark
	# except where a small skylight reflects from the wet floor.
	for j in [-1,1]:
		var sill:=center+Vector2(j*153,194)
		c.draw_texture_rect(shimmer,Rect2(sill-Vector2(87,33),Vector2(174,78)),false,Color("140f308c"))
	var bloom:=.16+.036*sin(f.clock*1.3)
	c.draw_texture_rect(shimmer,Rect2(center-Vector2(170,214),Vector2(206,165)),false,Color(.2,.98,1.,bloom))

# Only the pixels over an actor or a working face fade. In a group encounter
# several windows can coexist without making the entire monument translucent.
# Keep at most one tessellation per local landmark, even after long trips.
var windows:Dictionary={}
func _window_mesh(index:int,box:Rect2,holes:Array)->ArrayMesh:
	if windows.has(index) and windows[index].holes==holes:
		return windows[index].surface
	var grid:=Vector2i((box.size/16.).ceil())
	var vertices:=PackedVector2Array()
	var colors:=PackedColorArray()
	var uvs:=PackedVector2Array()
	var faces:=PackedInt32Array()
	for y in grid.y+1:
		for x in grid.x+1:
			var uv:=Vector2(x,y)/Vector2(grid)
			var p:=box.position+uv*box.size
			var alpha:=1.
			for h:Vector3 in holes:
				var dx:=(h.x-p.x)/56.
				var dy:=(h.y-p.y)/66.
				var r:=dx*dx+dy*dy
				if r<1.:alpha=minf(alpha,lerpf(h.z,1.,smoothstep(.20,1.,r)))
			vertices.append(p)
			uvs.append(uv)
			colors.append(Color(1,1,1,alpha))
			if x>0 and y>0:
				var d:=vertices.size()-1
				var b:=d-grid.x-1
				faces.append_array(PackedInt32Array([b-1,b,d,b-1,d,d-1]))
	var arrays:=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=vertices
	arrays[Mesh.ARRAY_COLOR]=colors
	arrays[Mesh.ARRAY_TEX_UV]=uvs
	arrays[Mesh.ARRAY_INDEX]=faces
	var surface:=ArrayMesh.new()
	surface.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	windows[index]={"holes":holes,"surface":surface}
	return surface

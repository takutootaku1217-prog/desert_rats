extends RefCounted
## World art only. The valley cast and the roaming field both draw in world
## coordinates so that shadows, feet, damage and picking share the same pivot.
# These are whole rock faces. The field never samples item artwork.
const SEAMS:=preload("outcrops.png")
const STRATA:={
	"vein":["vein","vein2","shale","spike","twins","band"],
	"rich":["rich","rich2","split","ledge","rich2","cluster"],
	"granite":["granite","steps","pair"],
	"moss":["moss","moss","steps"],
	"crystal":["crystal","crystal2","quartz"],
	"core":["core","core2","violet"]}
# Rows occupy 362 px each. Extents include a couple of transparent texels.
const BEDS:={
	"shale":Rect2i(18,169,326,166),"spike":Rect2i(381,76,320,258),
	"twins":Rect2i(735,133,331,207),"band":Rect2i(1102,123,325,212),
	"fork":Rect2i(18,435,311,252),"ledge":Rect2i(358,478,357,210),
	"split":Rect2i(731,380,336,309),"cluster":Rect2i(1073,445,370,244),
	"steps":Rect2i(13,800,332,232),"pair":Rect2i(370,814,330,228),
	"quartz":Rect2i(737,798,315,234),"violet":Rect2i(1096,754,331,285)}
static var _outcrops:Image
const Atlas := preload("minerals.png")
const Hollow := preload("../valley/art/hollow.png")
const Pixel := preload("natural_pixels.gd")
const TREES := ["oak","maple","fir"]
const STONE := ["granite","moss","bedrock","vein","rich","crystal","core"]
const SMALL := ["twig","pebble","vine","flax","berries","heartfruit","wood","stone","ore","gem","horn","shell","meat"]
const SOURCES := {
	"oak":preload("../valley/art/oak.png"),
	"maple":preload("../valley/art/maple.png"),
	"fir":preload("../valley/art/fir.png"),
	"wood":preload("../valley/art/wood.png")
}
# The hand-placed cells have uneven gutters. Keep a transparent texel at the
# edge, especially around the forked twig and the tip of the tall crystal.
const TILES := {
	"granite":Rect2i(35,48,274,239),  "moss":Rect2i(345,55,265,228),
	"pebble":Rect2i(648,88,262,182),  "twig":Rect2i(944,88,282,191),
	"vein":Rect2i(28,372,278,206),    "vein2":Rect2i(340,345,269,236),
	"rich":Rect2i(638,330,272,255),   "rich2":Rect2i(946,366,283,215),
	"crystal":Rect2i(42,640,260,241), "crystal2":Rect2i(345,655,255,227),
	"core2":Rect2i(648,630,258,255),  "core":Rect2i(954,644,261,234),
	"fruit":Rect2i(34,932,280,249),   "spent_fruit":Rect2i(337,936,278,245),
	"vinebud":Rect2i(635,932,267,252),"caps":Rect2i(935,933,280,250)
}
static var _atlas:Image
static var _cache:={}
static var _masks:={}
static var _highlights:={}

static func _golden_fruit(dropped:bool)->Texture2D:
	if not dropped:
		var bush:=Hollow.get_image().get_region(Rect2i(10,536,490,448))
		bush.resize(70,64,Image.INTERPOLATE_BILINEAR)
		return ImageTexture.create_from_image(bush)
	# Crop just the two hanging fruit from the same plant for the ground drop.
	var fruit:=Hollow.get_image().get_region(Rect2i(106,632,96,108))
	var edge:=PackedVector2Array([Vector2(109,680),Vector2(132,651),Vector2(137,641),
		Vector2(145,641),Vector2(150,652),Vector2(156,668),Vector2(164,654),
		Vector2(164,636),Vector2(174,635),Vector2(176,652),Vector2(200,700),
		Vector2(195,722),Vector2(182,736),Vector2(161,737),Vector2(150,731),
		Vector2(140,718),Vector2(121,715),Vector2(109,702)])
	for y in 108:
		for x in 96:
			if not Geometry2D.is_point_in_polygon(Vector2(106+x,632+y),edge):
				fruit.set_pixel(x,y,Color.TRANSPARENT)
	fruit.resize(24,27,Image.INTERPOLATE_BILINEAR)
	return ImageTexture.create_from_image(fruit)

# Preserve copper-coloured seams at field scale without painting over
# the rock volume or moss. Cache the ramp with the field texture.
static func _temper(patch:Image,dense:bool)->void:
	var shadow:=Color("883d38")
	var light:=Color("ffae54" if dense else "ed8444")
	var shades:=patch.duplicate()
	for y in range(1,patch.get_height()-1):
		for x in range(1,patch.get_width()-1):
			var c:=patch.get_pixel(x,y)
			if c.a<.65 or c.r-c.g<.124 or c.r-c.b<.14:continue
			if c.g>c.b+.17 or c.b>c.g+.05:continue
			shades.set_pixel(x,y,shadow.lerp(light,smoothstep(.34,.77,c.r)))
			if c.r-c.g>.235:
				var ochre:=patch.get_pixel(x,y-1)
				if ochre.a>.8 and ochre.r>ochre.g and ochre.r-ochre.g<.124:
					shades.set_pixel(x,y-1,ochre.lerp(light,.44))
	patch.copy_from(shades)

static func _texture(key:String)->Texture2D:
	if _cache.has(key):return _cache[key]
	var tex:Texture2D
	if BEDS.has(key):
		if not _outcrops:_outcrops=SEAMS.get_image()
		var patch:Image=_outcrops.get_region(BEDS[key])
		patch.resize(roundi(patch.get_width()/5.),roundi(patch.get_height()/5.),Image.INTERPOLATE_BILINEAR)
		if key in STRATA.vein or key in STRATA.rich:_temper(patch,key in STRATA.rich)
		tex=ImageTexture.create_from_image(patch)
	elif TILES.has(key):
		if not _atlas:_atlas=Atlas.get_image()
		var src:Image=_atlas.get_region(TILES[key])
		# One cached sample at field detail. The MIP-less atlas isn't sampled
		# directly at each zoom, which avoids fine specular noise in motion.
		src.resize(roundi(src.get_width()/4.),roundi(src.get_height()/4.),Image.INTERPOLATE_BILINEAR)
		tex=ImageTexture.create_from_image(src)
	elif key in ["bower","heartfruit"]:tex=_golden_fruit(key=="heartfruit")
	elif SOURCES.has(key):tex=SOURCES[key]
	else:tex=Pixel.new().sprite(key)
	_cache[key]=tex
	return tex

static func _key(art:String,rect:Rect2)->String:
	if art=="bedrock":return "granite"
	if art=="wild_bower":return "fruit"
	if STRATA.has(art):
		# Resolve from world feet, not from the camera, list slot or growth cycle.
		var anchor:=Vector2i(roundi(rect.get_center().x),roundi(rect.end.y))
		# The very first riverside seam keeps its wide, readable stripe.
		if art=="vein" and anchor==Vector2i(1088,5803):return "vein2"
		var variants:Array=STRATA[art]
		# Mix both axes before modulo. Many sites share a cell centre
		# and the original low bits picked the same profile along a row.
		var n: int=(anchor.x+16384*anchor.y)^0x544a
		n=(((n>>16)^n)*0x45d9f3b)&0xffffffff
		n=(((n>>16)^n)*0x45d9f3b)&0xffffffff
		return variants[((n>>16)^n)%variants.size()]
	return art

static func fit(art:String,r:Rect2)->Rect2:
	if not STRATA.has(art):return r
	var key:=_key(art,r)
	if not BEDS.has(key):return r
	# Avoid squeezing broad slate into a pillar. Strike point and mask both
	# take the fitted rectangle. Foot and horizontal centre stay unchanged.
	var raw:Rect2i=BEDS[key]
	var h:=roundf(clampf(r.size.x*raw.size.y/float(raw.size.x),r.size.y*.72,r.size.y*1.08))
	return Rect2(Vector2(r.position.x,r.end.y-h),Vector2(r.size.x,h))

static func _mask(key:String)->BitMap:
	if not _masks.has(key):
		var mask:=BitMap.new()
		mask.create_from_image_alpha(_texture(key).get_image(),.36)
		_masks[key]=mask
	return _masks[key]

static func _lit(key:String)->Texture2D:
	if not _highlights.has(key):
		var mask:=_mask(key)
		var sz:=mask.get_size()
		var ink:=Image.create(sz.x,sz.y,false,Image.FORMAT_RGBA8)
		for y in sz.y:
			for x in sz.x:
				if mask.get_bit(x,y):ink.set_pixel(x,y,Color.WHITE)
		_highlights[key]=ImageTexture.create_from_image(ink)
	return _highlights[key]

static func _kick(art:String,age:float)->float:
	if age<0.:return 0.
	if art in TREES:
		return roundf(6.*cos(age*24.)*maxf(0.,1.-age/.38)) if age<.38 else 0.
	return roundf(3.*cos(age*65.)*(1.-age/.19)) if age<.19 else 0.

static func contains(art:String,r:Rect2,p:Vector2,age:float=1.)->bool:
	if not r.grow(7.).has_point(p):return false
	var uv:Vector2=(p-r.position)/r.size
	uv.x-=_kick(art,age)*(1.-uv.y)/r.size.x
	var mask:=_mask(_key(art,r))
	var size:=mask.get_size()
	var tol:=3.5 if art in SMALL else 1.5
	for d in [Vector2.ZERO,Vector2.UP,Vector2.RIGHT,Vector2.DOWN,Vector2.LEFT]:
		var pt:=Vector2i(((uv+d*tol/r.size)*Vector2(size)).floor())
		if pt.x>=0 and pt.y>=0 and pt.x<size.x and pt.y<size.y and mask.get_bit(pt.x,pt.y):return true
	return false

static func _stamp(c:Node2D,t:Texture2D,r:Rect2,tint:Color,tilt:float=0.)->void:
	if tilt==0.:
		c.draw_texture_rect(t,r,false,tint)
		return
	# The top springs away, but the foot stays planted. Picking applies the
	# inverse shear. Never reset a camera's draw transform inside a prop.
	var a:=r.position+Vector2(tilt,0)
	var b:=r.end
	c.draw_primitive([a,a+Vector2(r.size.x,0),b,b-Vector2(r.size.x,0)],
		[tint,tint,tint,tint],[Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.DOWN],t)

static func _canopy(c:Node2D,t:Texture2D,r:Rect2,tint:Color,tilt:float)->void:
	# Clear the player's eyes under a canopy, but keep the bark / axe contact
	# and the base of the tree legible. UVs follow the same shear as picking.
	var mid:=.68
	var upper:=r.position+Vector2(tilt,0)
	var lower:=r.position+Vector2(0,r.size.y)
	var span:=Vector2(r.size.x,0)
	var split:=upper.lerp(lower,mid)
	# Blend smoothly back to an opaque trunk when a creature leaves.
	var reveal:=smoothstep(.37,1.,tint.a)
	var leaf:=Color(tint,lerpf(.23,1.,reveal))
	var root:=Color(tint,lerpf(.93,1.,reveal))
	c.draw_primitive([upper,upper+span,split+span,split],
		[tint,tint,leaf,leaf],[Vector2.ZERO,Vector2.RIGHT,Vector2(1,mid),Vector2(0,mid)],t)
	c.draw_primitive([split,split+span,r.end,lower],
		[leaf,leaf,root,root],[Vector2(0,mid),Vector2(1,mid),Vector2.ONE,Vector2.DOWN],t)

static func _shade(c:Node2D,p:Vector2,w:float)->void:
	var hull:=PackedVector2Array()
	for j in 14:
		var axis:=Vector2.from_angle(j*TAU/14.)
		hull.append(p+Vector2(axis.x*w,axis.y*w*.265).round())
	c.draw_colored_polygon(hull,Color("3d26275b"))

static func covers(r:Rect2,p:Vector2,feet:Vector2,art:String)->bool:
	# Leave the artwork opaque when only an empty corner overlaps a worker.
	if feet.y>p.y+1. or not r.intersects(Rect2(feet-Vector2(10,41),Vector2(20,39))):return false
	var head:=feet+Vector2(clampf(p.x-feet.x,-6.,6.),-29)
	if contains(art,r,head) or contains(art,r,feet-Vector2(0,15)):return true
	# A diagonal swing leans into the sloping edge of a deposit.
	return art in STONE and contains(art,r,feet+Vector2(clampf(p.x-feet.x,-7.,7.),-13.))

static func _damage(c:Node2D,art:String,r:Rect2,hp:int,total:int,alpha:float)->void:
	if hp<=0 or hp>=total:return
	var wear:=1.-float(hp)/total
	var dark:=Color("2e1e2a",alpha)
	var edge:=Color("ffd89f",alpha)
	if art in TREES:
		var p:Vector2=(r.position+r.size*Vector2(.433,.837)).round()
		var w:=roundf(r.size.x*(.048+wear*.093))
		c.draw_colored_polygon([p-Vector2(0,3),p+Vector2(w+2,2),p+Vector2(0,5)],dark)
		c.draw_line(p+Vector2(0,3),p+Vector2(w,2),edge,2.)
		c.draw_line(p,p+Vector2(w*.7,1),Color("ce743d",alpha),2.)
	elif art in STONE:
		if art in ["crystal","core"]:edge=Color("e8fff7",alpha)
		var cuts:=[[[52,32],[47,42],[57,52],[48,62],[53,66],[41,86]],
			[[57,52],[65,50],[72,42],[85,42]],[[48,62],[38,59],[31,68],[17,64]]]
		for j in cuts.size():
			if j>0 and wear<j*.27:break
			var path:PackedVector2Array=[]
			var glint:PackedVector2Array=[]
			for xy in cuts[j]:
				var q:Vector2=(r.position+r.size*Vector2(xy[0],xy[1])*.01).round()
				path.append(q)
				glint.append(q+Vector2(1,1))
				if j==0 and path.size()>=3+roundi(wear*4):break
			c.draw_polyline(glint,edge,1.5)
			c.draw_polyline(path,dark,2. if not j else 1.4)

static func _residue(c:Node2D,art:String,p:Vector2,r:Rect2,alpha:float)->void:
	var key:=""
	var size:=Vector2(48,23)
	if art in TREES:key="stump"
	elif art in STONE:key="spent_"+art
	elif art=="rush":key="spent_rush";size=r.size
	elif art in ["wild_bower","bower","fruit"]:key="spent_fruit";size=r.size
	elif art=="vinebud":key="cut";size=Vector2(42,14)
	else:return
	var tint:=Color(1,1,1,alpha)
	_shade(c,p,size.x*.43)
	_stamp(c,_texture(key),Rect2(p-Vector2(roundf(size.x*.5),size.y-3),size),tint)
	if art in TREES and (int(p.x)+int(p.y))%4==0:
		_stamp(c,_texture("caps"),Rect2(p+Vector2(8,-18),Vector2(27,23)),tint)

static func paint(c:Node2D,art:String,p:Vector2,r:Rect2,hp:int,total:int,age:float,
		accent:bool,covered:bool,empty:bool=false,impact:Vector2=Vector2.INF,opacity:=1.0)->void:
	var alpha:=.37 if covered else opacity
	if empty:
		_residue(c,art,p,r,alpha)
	else:
		var key:=_key(art,r)
		var tilt:=_kick(art,age)
		var tint:=Color.WHITE
		if art=="bedrock":tint=Color("8b7f9d")
		if art=="wild_bower":tint=Color("ffbbd7")
		if age<.12:tint*=Color(1.32,1.22,1.1)
		if accent:tint*=Color(1.12,1.08,1.03)
		tint.a=alpha
		_shade(c,p,r.size.x*(.335 if art in TREES else .455))
		if accent and not covered:
			for off in [Vector2.LEFT,Vector2.UP,Vector2.RIGHT,Vector2.DOWN]:
				_stamp(c,_lit(key),Rect2(r.position+off*2.,r.size),Color("ffd77b"),tilt)
		if art in TREES and alpha<.999:_canopy(c,_texture(key),r,tint,tilt)
		else:_stamp(c,_texture(key),r,tint,tilt)
		if art=="wild_bower":
			# Distinct spined branch on the guarded berries.
			var y:=p.y-12.
			for side in [-1,1]:
				var root:=Vector2(p.x+side*19,y)
				c.draw_line(root,root+Vector2(side*7,-16),Color("612639",alpha),3.)
				for j in 3:
					var a:=root+Vector2(side*j*3,-j*7)
					c.draw_line(a,a+Vector2(side*5,-4),Color("ffcd8b",alpha),2.)
		_damage(c,art,Rect2(r.position+Vector2(roundf(tilt*.45),0),r.size),hp,total,.85 if covered and art in TREES else alpha)
	if age<.56:burst(c,art,p,age,empty,impact)

static func legacy(c:Node2D,s,hover:bool,feet)->void:
	var r:Rect2=s.rect()
	var hidden:=false
	if feet is Array:
		for foot in feet:
			if covers(r,s.pos,foot,s.art):hidden=true
	elif feet is Vector2:hidden=covers(r,s.pos,feet,s.art)
	paint(c,s.art,s.pos,r,s.hp,s.maximum,s.hit_age,hover,hidden)

static func burst(c:Node2D,art:String,p:Vector2,age:float,broken:bool,impact:Vector2=Vector2.INF)->void:
	# Burst coordinates come from the animated tool tip on the exact frame of
	# contact. Larger fragments travel a short arc and settle by the remains.
	var span:=.55 if broken else .34
	if age<0. or age>=span:return
	var t:=age/span
	var cut:=art in TREES
	var ore:=art in STONE
	var small:=art in SMALL
	var origin:=p-Vector2(0,8 if small else 16)
	if impact.is_finite() and impact.distance_to(p)<89.:origin=impact
	var palette:=Pixel.STONE if ore else (Pixel.BARK if cut else Pixel.LEAF)
	match art:
		"crystal":palette=Pixel.ICE
		"core":palette=Pixel.SPIKE
		"rich","vein":palette=Pixel.RUST
		"fruit","wild_bower":palette=Pixel.RED
		"bower","heartfruit":palette=Pixel.IVORY
	var hot:=Color(palette[5],1.-t*t)
	var dark:=Color(palette[1],1.-t*t)
	var count:=4 if small else (13 if broken else 6)
	if t<.29 and ore:
		var size:=roundf(10.*(1.-t/.29))+2.
		for d in [Vector2.UP,Vector2.RIGHT]:
			c.draw_line(origin-d*size,origin+d*size,hot,2.)
	for j in count:
		var angle:=j*2.4+p.y*.007
		var side:=cos(angle)
		var spray:=sin(angle)
		var radius:=(34. if broken else 23.)+j%4*4.
		if small:radius*=.38
		var finish:=p+Vector2(side*radius,spray*radius*.38)
		var rise:=(8. if small else 19.)+j%5*4.
		var q:=origin.lerp(finish,t)-Vector2(0,4.*t*(1.-t)*rise)
		if cut and j%3==0:
			q.y-=42.*(1.-t)
			q.x+=sin(10.*t+j)*8.
		q=q.round()
		var axis:=Vector2.from_angle(angle+t*5.)*(3. if cut or j%2==0 else 1.6)
		var face:=Color(palette[3+j%2],1.-t*t)
		if cut and j%3==0:face=Color(Pixel.LEAF[4],1.-t*t)
		c.draw_line(q-axis,q+axis,dark,4.)
		c.draw_line(q-axis-Vector2(0,1),q+axis-Vector2(0,1),face,2.)
		if ore and j%2==0:c.draw_rect(Rect2(q-axis,Vector2(2,2)),hot)

extends RefCounted
const LAND:=preload("art/grove.webp")
const KIT:=preload("res://assets/resources/item_thorn_creel.png")
const LOCATIONS:=[
 [95,348,"oak"],[178,320,"fir"],[266,342,"maple"],[296,463,"twig"],
 [197,416,"vinebud"],[380,394,"vinebud"],[253,578,"pebble"],[402,584,"moss"],
 [264,228,"fruit"],[1092,222,"fruit"],[1160,384,"fruit"],
 [580,244,"bower"],[644,244,"bower"],
 [117,274,"fir"],[1108,500,"maple"],[1206,469,"oak"],[984,260,"fir"],
 [1041,334,"maple"],[824,408,"vein"],[957,428,"vein"],[1096,608,"bedrock"]
]

static func draw(g) -> void:
	g.draw_texture_rect(LAND,Rect2(Vector2.ZERO,g.SIZE),false)
	g.hollow.draw(g)
	# In the shadowed entrance a living hedge is parted by the wicker guard.
	for i in 27:
		if g.creel and i>3 and i<23: continue
		var p:=Vector2(535+6*i,294+roundi(5*sin(i*.38)))
		var angle:float=sin(i*5.3)
		g.draw_rect(Rect2(p+Vector2(-6,-3),Vector2(17,7)),Color("173627"))
		for k in [-1,1]:
			var side:=Vector2(k*9,-9-(i*5+k*3)%12)
			var tip:=p+Vector2(roundi(angle*12)+k*4,-19-(i*3)%17)
			g.draw_line(p,tip,Color("321f25"),6)
			g.draw_line(p,tip,Color("a24334"),3)
			g.draw_line(p,tip+side,Color("301d27"),3)
			g.draw_line(tip,tip+side,Color("ca6144"),2)
			g.draw_colored_polygon(PackedVector2Array([tip+Vector2(-3,2),tip+Vector2(3,2),tip+Vector2(3*k,-8)]),Color("ffce76"))
			g.draw_rect(Rect2(p+side,Vector2(9,5)),Color("568332"))
			g.draw_rect(Rect2(p+side,Vector2(7,2)),Color("c2cf45"))
	if g.creel:
		g.draw_texture_rect(KIT,Rect2(653,271,33,33),false)
		for j in 3:
			g.draw_polyline(PackedVector2Array([Vector2(603,307+j*9),Vector2(612,302+j*9),Vector2(621,307+j*9)]),Color("fffab5"),2)
	# Dappled pollen confined to the roots, independent of simulation.
	for i in 17:
		var p:=Vector2(372+i*29+roundi(8*sin(g.clock+i)),227+(i*47)%146+roundi(12*sin(g.clock*.65-i)))
		g.draw_rect(Rect2(p,Vector2(3,3)),Color(1,1,.63,.45+.4*sin(g.clock*1.2+i)))

# The western oak retains its original save key, yield and regeneration timer.
# The vine beside the open end remains a separate, independently pickable stem.
const Map := preload("valley.gd")
const Ground := preload("grove_paths.gd")
const Art := preload("view.gd")
const LOG := Vector2(95,348)
const SHAPE := [34,556,24,541,41,492,65,478,104,470,110,451,147,423,
	185,427,207,413,248,412,295,386,339,365,323,389,372,356,360,384,
	402,370,414,388,401,401,428,393,413,417,379,434,346,457,298,471,
	264,494,181,523,134,536,86,560,69,540]

class Trunk extends Map.Spot:
	var polygon := PackedVector2Array()
	var uv := PackedVector2Array()

	func _init(amount_in:=1):
		super(95,348,"oak",amount_in)
		for i in range(0,SHAPE.size(),2):
			var source := Vector2(SHAPE[i],SHAPE[i+1])
			polygon.append(pos+(source-Vector2(278,500))*Vector2(-.445,.43))
			uv.append(source/Vector2(1672,941))

	func title() -> String: return "倒木"

	func rect() -> Rect2:
		return Rect2(pos-Vector2(68,62),Vector2(183,89))

class Paths extends Ground:
	func rebuild(resources:Array,base:Vector2) -> void:
		super(resources,base)
		for s in resources:
			if not s is Trunk: continue
			for x in range(36,190,4):
				var y:=roundi(343+(x-95)*.36)
				for dy in range(-8,9,4):
					set_point_solid(cell(Vector2(x,y+dy)),true)

class Woodcut extends Art:
	var atlas:Texture2D

	func _spot(g,s,hover:bool,feet=null) -> void:
		if not s is Trunk:
			super(g,s,hover,feet)
			return
		if not atlas: atlas=load("res://scenes/valley/art/forest/05.png")
		var shade:=Color.WHITE
		if hover or s.hit_age<.10: shade=Color(1.24,1.15,1.06)
		if feet is Array:
			for p in feet:
				if p.y<s.pos.y and s.rect().has_point(p):
					shade.a=.57
		var shock:=roundf(maxf(0.0,1.0-s.hit_age*4.0)*sin(s.hit_age*48.0)*3.0)
		g.draw_set_transform(Vector2(shock,0))
		g.draw_polygon(s.polygon,PackedColorArray([shade]),s.uv,atlas)
		for i in s.maximum-s.hp:
			var center:Vector2=s.pos+Vector2(11-i*8,-12)
			g.draw_colored_polygon([center-Vector2(4,2),center-Vector2(-3,2),center+Vector2(-8,10)],Color("3c2013"))
			g.draw_line(center-Vector2(4,2),center+Vector2(-8,10),Color("ffd787"),1.4)
		g.draw_set_transform(Vector2.ZERO)
		if s.hit_age<.34: Natural.burst(g,s.art,s.pos,s.hit_age,false)

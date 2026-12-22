extends RefCounted
const LAND := preload("art/wind_ground.png")
const CLIFF := preload("res://assets/canyon_recovery/v2/cliff_module.png")
const BRIDGE := preload("res://assets/canyon_recovery/v2/route_bridge.png")
const LOCATIONS := [
	[140,269,"maple"],[246,278,"fir"],[344,228,"oak"],[282,423,"maple"],
	[80,368,"oak"],[431,343,"fir"],[412,480,"moss"],[255,332,"granite"],
	[318,511,"pebble"],[208,421,"twig"],[833,266,"vein"],[1016,321,"vein"],
	[856,412,"vein"],[1140,385,"vein"],[1169,460,"vein"],[917,225,"vein"],
	[1096,608,"bedrock"]]

static func draw(g) -> void:
	g.draw_texture(LAND,Vector2.ZERO)
	for p in [Rect2(-64,-45,286,143),Rect2(182,-56,272,136),
			Rect2(687,-41,345,172),Rect2(970,-26,360,180),
			Rect2(1068,147,284,142),Rect2(744,626,263,132),
			Rect2(1034,636,324,162),Rect2(22,616,308,154)]:
		g.draw_texture_rect(CLIFF,p,false)
	for p in [Vector2(26,202),Vector2(42,226),Vector2(1207,165),Vector2(1260,204),
			Vector2(673,66),Vector2(1234,521),Vector2(1219,584),Vector2(26,401),
			Vector2(29,436),Vector2(478,694),Vector2(728,711)]:
		g.draw_texture_rect(g.View.ART.maple,Rect2(p-Vector2(48,114),Vector2(96,118)),false)
	g.draw_texture(BRIDGE,Vector2(436,60))
	# Stepped stone ridge; no rail, no wheeled traffic.
	for i in 29:
		var p:=Vector2(478+i*10,413-roundf(3.65*i))
		var y:=i%3
		g.draw_rect(Rect2(p+Vector2(-6,13),Vector2(15,20+i%4)),Color("162c3965"))
		g.draw_rect(Rect2(p-Vector2(6,13),Vector2(13,38)),Color("593744"))
		g.draw_rect(Rect2(p-Vector2(6,13),Vector2(12,33)),Color("965344"))
		g.draw_rect(Rect2(p-Vector2(6,13),Vector2(11,28)),Color("c47849"))
		g.draw_rect(Rect2(p-Vector2(6,13),Vector2(11,23)),Color("f2b467") if y else Color("e79e56"))
		g.draw_rect(Rect2(p-Vector2(6,13),Vector2(11,3)),Color("ffda87"))
		g.draw_rect(Rect2(p+Vector2(-4,6),Vector2(7,2)),Color("e1984e"))
		g.draw_rect(Rect2(p+Vector2(-3,15),Vector2(6,3+y)),Color("8e4f3e"))
		if i%4==0:
			g.draw_rect(Rect2(p+Vector2(-6,-10),Vector2(5,3)),Color("986143"))
			g.draw_rect(Rect2(p+Vector2(-3,-11),Vector2(6,2)),Color("fee29b"))
		g.draw_rect(Rect2(p+Vector2(-6,-10),Vector2(1,22)),Color("90503c"))
		g.draw_rect(Rect2(p+Vector2(-5,-10),Vector2(1,22)),Color("ffdc89"))
		g.draw_rect(Rect2(p+Vector2(-5,12),Vector2(10,2)),Color("683736"))
		g.draw_rect(Rect2(p+Vector2(-5,23),Vector2(12,2)),Color("4e303b"))
		if i%5==0:
			g.draw_rect(Rect2(p+Vector2(-6,5),Vector2(6,3)),Color("955743"))
			g.draw_rect(Rect2(p+Vector2(-7,3),Vector2(4,3)),Color("557039"))
			g.draw_rect(Rect2(p+Vector2(-7,1),Vector2(3,3)),Color("a7ba45"))
	for i in 22:
		if not g.paths.bridged and i>=4 and i<18: continue
		var x:=475+12*i
		g.draw_rect(Rect2(x,523,12,58),Color("482638"))
		g.draw_rect(Rect2(x,524,12,52),Color("6a3f35"))
		g.draw_rect(Rect2(x,525,11,44),Color("b36535"))
		g.draw_rect(Rect2(x,526,9,42),Color("edaa58") if i%3 else Color("d8914e"))
		g.draw_rect(Rect2(x,525,2,43),Color("ffde88"))
		g.draw_rect(Rect2(x+6,530,2,14+i%6),Color("c57d42"))
		for y in [527,563]:g.draw_rect(Rect2(x+4,y,3,3),Color("5c3331"))
	if g.paths.bridged:
		for x in [533,602,676]:
			g.draw_rect(Rect2(x,570,13,17),Color("452935"))
			g.draw_rect(Rect2(x+2,571,6,13),Color("875035"))
			g.draw_rect(Rect2(x+1,575,10,3),Color("362334"))
		g.draw_rect(Rect2(493,568,222,3),Color("ca773e"))
		g.draw_rect(Rect2(493,568,222,1),Color("ffdc87"))
	for x in [476,512,692,730]:
		for y in [527,573]:
			g.draw_rect(Rect2(x-6,y-22,12,29),Color("552e32"))
			g.draw_rect(Rect2(x-4,y-20,6,24),Color("bf723c"))
			g.draw_rect(Rect2(x-5,y-20,10,5),Color("ffdf8d"))
			g.draw_rect(Rect2(x-6,y-10,12,4),Color("633639"))
	for p in [Vector2(454,131),Vector2(739,252),Vector2(497,546),Vector2(716,546)]:
		g.draw_rect(Rect2(p.x,p.y-50,4,51),Color("4e2937"))
		var flutter:=roundi(sin(g.clock*3+p.x)*3)
		var flag:Vector2=p-Vector2(0,46)
		g.draw_colored_polygon([flag,flag+Vector2(27,4+flutter),flag+Vector2(16,9),flag+Vector2(22,18+flutter),flag+Vector2(0,15)],Color("ffdf93"))
		g.draw_colored_polygon([flag+Vector2(3,2),flag+Vector2(22,5+flutter),flag+Vector2(12,9),flag+Vector2(18,15+flutter),flag+Vector2(3,13)],Color("147984") if p.y<300 or g.paths.bridged else Color("bf483b"))

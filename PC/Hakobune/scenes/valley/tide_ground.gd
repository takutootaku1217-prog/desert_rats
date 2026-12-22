extends RefCounted
const LAND := preload("art/tide_ground.png")
const LOCATIONS := [
 [86,380,"rush"],[296,475,"rush"],[410,388,"rush"],[280,248,"rush"],
 [141,320,"oak"],[371,300,"fir"],[207,378,"maple"],[380,593,"granite"],
 [323,347,"moss"],[356,508,"twig"],[256,555,"pebble"],
 [849,316,"crystal"],[1145,367,"crystal"],[909,202,"core"],[1110,468,"core"],
 [793,435,"vein"],[902,415,"vein"],[1003,333,"vein"],[1194,492,"vein"],
 [1096,608,"bedrock"]
]
const SURF := Rect2(486,574,160,94)
const PERIOD:=9.0
const HIGH:=4.0
static func flood(t:float) -> bool: return fmod(t,PERIOD)<HIGH
static func remaining(t:float) -> float:
	return (HIGH if flood(t) else PERIOD)-fmod(t,PERIOD)
static func high_water(p:Vector2,t:float) -> bool:
	return flood(t) and SURF.has_point(p)

static func draw(g) -> void:
	g.draw_texture(LAND,Vector2.ZERO)
	for entry in [[32,427,68],[23,496,95],[700,694,107],[1174,706,117],[1269,604,131],[340,143,76]]:
		var h:int=entry[2]
		g.draw_texture_rect(g.View.ART.oak,Rect2(entry[0]-h/2,entry[1]-h,h,h),false,Color("9fbebd"))
	for i in 48:
		var x:=512+i*67%175
		var y:=247+i*91%196
		var flash:=sin(g.clock*2.2+float(i)*2.71)
		if flash>0.2:
			g.draw_rect(Rect2(x+roundi(flash*4),y,5+int(flash*8),2),Color(.86,1.,.97,flash*.71))
			if flash>.93:g.draw_rect(Rect2(x+8,y-3,2,8),Color("f4ffce"))
	for i in 27:
		if not g.paths.bridged and i>1 and i<25: continue
		var p:=Vector2(430+i*10,451)
		g.draw_rect(Rect2(p,Vector2(11,51)),Color("28425b"))
		g.draw_rect(Rect2(p+Vector2(0,2),Vector2(10,43)),Color("783b3a"))
		g.draw_rect(Rect2(p+Vector2(0,2),Vector2(9,37)),Color("c16e48"))
		g.draw_rect(Rect2(p+Vector2(0,2),Vector2(8,32)),Color("f1b66b") if i%3 else Color("e89857"))
		g.draw_rect(Rect2(p+Vector2(0,2),Vector2(2,32)),Color("ffe09a"))
		for y in [5,29]:g.draw_rect(Rect2(p+Vector2(3,y),Vector2(3,3)),Color("63514f"))
		if i%3==1:
			g.draw_rect(Rect2(p+Vector2(-2,36),Vector2(15,12)),Color("275056"))
			g.draw_rect(Rect2(p+Vector2(-1,36),Vector2(12,9)),Color("519b87"))
			g.draw_rect(Rect2(p+Vector2(0,36),Vector2(10,3)),Color("9ce3b5"))
	for x in [435,448,682,694]:
		for y in [452,493]:
			g.draw_rect(Rect2(x-5,y-20,10,28),Color("423345"))
			g.draw_rect(Rect2(x-3,y-18,6,24),Color("99503a"))
			g.draw_rect(Rect2(x-4,y-18,8,4),Color("ffdd8c"))
			g.draw_rect(Rect2(x-5,y-8,10,4),Color("dc6050"))
	var wet:=flood(g.clock)
	for i in 18:
		var p:=Vector2(482+i*9,604+18*sin(i*.21+1))
		var h:=sin(g.clock*3+i*.29)
		if wet:
			g.draw_rect(Rect2(p.x,p.y-26,10,56),Color("148ca560"))
			for d in [-26,-6,22]:
				g.draw_rect(Rect2(p.x,p.y+d+roundi(h*5),10,3),Color("c0fdf0ac"))
		else:g.draw_rect(Rect2(p.x,p.y-28,9,2),Color("fff3c6a8"))

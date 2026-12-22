extends Node2D
## Small modular upgrades on both projected views of the same landship. The side
## panels follow the sills, a winch sits ahead of the bumper and the new hubs
## share the centre of each painted axle. Only redraw on equipment/place change.
var where:=""
var fitted={}
var fuel_ready=false
const INK=Color("251414")
const GOLD=Color("df822d")
const TOP=Color("ffde8a")
const CAP=Color("ffeabc")
const STEEL=Color("44666b")
const DARK=Color("28333f")
const RUST=Color("763919")
const BRONZE=Color("a45324")
const NIGHT=Color("1c2430")
const OLIVE=Color("225453")
func sync(place,mods,fixed):
	var active=place if place in ["water","garage"] else ""
	visible=active!=""
	if active!=where or mods!=fitted or fuel_ready!=fixed:
		where=active
		fitted=mods.duplicate()
		fuel_ready=fixed
		queue_redraw()
func line(x1,y1,x2,y2,c,w=1.):
	draw_line(Vector2(x1,y1),Vector2(x2,y2),c,w,true)
func panel(points,col):
	draw_colored_polygon(PackedVector2Array(points),col)
func roundel(x,y,r,c):
	draw_circle(Vector2(x,y),r,c,true,-1,true)
func bolt(x,y,r=1.35):
	roundel(x+.3,y+.6,r+.3,INK)
	roundel(x,y,r,GOLD)
	roundel(x-.26*r,y-.4*r,r*.58,CAP)
func side(x,y,w,h,slope,flutes=2):
	var trim=Vector2(w,slope)
	var bot=Vector2(0,h)
	var a=Vector2(x,y)
	var edge=PackedVector2Array([a,a+trim,a+trim+bot-Vector2(1,0),a+bot+Vector2(1,0)])
	draw_colored_polygon(edge,STEEL)
	draw_polyline(PackedVector2Array([edge[0],edge[1],edge[2],edge[3],edge[0]]),INK,2.,true)
	var hl=Vector2(1,.7)
	draw_line(a+hl,a+hl+trim-Vector2(2,0),Color("ccc4a1"),1.35,true)
	draw_line(a+bot+Vector2(2,-2),a+bot+trim-Vector2(2,2),NIGHT,2.5,true)
	draw_line(a+Vector2(1,0),a+bot+Vector2(2,-1),BRONZE,2.,true)
	draw_line(a+trim-Vector2(1,0),a+trim+bot-Vector2(2,1),DARK,1.85,true)
	for j in flutes:
		var u=(j+.9)/(flutes+.7)
		var start=a+u*trim+Vector2(0,3)
		var end=start+Vector2(-2,h-6.)
		draw_line(start,end,DARK,2.05,true)
		draw_line(start+Vector2(1,0),end+Vector2(1,0),Color("8ba29a"),.8,true)
	for j in [a+Vector2(3,3),a+trim+Vector2(-3,3),a+trim+bot+Vector2(-3,-4),a+bot+Vector2(3,-4)]:
		bolt(j.x,j.y,1.14)
func hub(x,y,r):
	roundel(x,y,r+1.4,INK)
	roundel(x,y,r+.3,BRONZE)
	draw_arc(Vector2(x,y),r,-2.81,-.38,20,TOP,1.3,true)
	roundel(x,y,r*.82,NIGHT)
	for i in 6:
		var u=Vector2.from_angle(i*PI/3.+.3)
		var p=Vector2(x,y)+u*r*.65
		draw_line(p-u*r*.36,p,STEEL,2.,true)
		roundel(p.x,p.y,.72,Color("c38c4d"))
	roundel(x,y,r*.47,INK)
	roundel(x,y,r*.38,Color("228680"))
	roundel(x-.5,y-.8,r*.21,Color("9bd997"))
func spool(x,y,scale0,angle):
	draw_set_transform(Vector2(x,y),angle,Vector2.ONE*scale0)
	# Shadow, bracket and cable.
	draw_rect(Rect2(-16,-2,34,11),Color("1f1318be"))
	draw_rect(Rect2(-15,-5,30,11),INK)
	draw_rect(Rect2(-14,-4,28,9),GOLD)
	draw_rect(Rect2(-12,-4,24,8),RUST)
	line(-14,-4,15,-4,TOP,1.7)
	for i in 8:
		var x0=-9.+i*2.6
		line(x0,-4,x0-1.,4,Color("393142"),2.5)
		line(x0-.4,-4,x0-1.1,2.,Color("a5a9a4"),1.3)
		line(x0-.4,-3,x0-.7,-1,CAP,1.)
	for x0 in [-14,11]:
		draw_rect(Rect2(x0-1,-7,6,14),INK)
		draw_rect(Rect2(x0,-6,4,12),GOLD)
		draw_rect(Rect2(x0,-1,4,7),BRONZE)
		bolt(x0+2,-3.5,1.4)
	line(0,0,0,10,INK,4.)
	line(-.7,0,-.7,11,TOP,1.7)
	draw_arc(Vector2(1,12),3.1,.02,PI*1.53,12,INK,4.,true)
	draw_arc(Vector2(1,12),3.1,.02,PI*1.53,12,GOLD,2.,true)
	bolt(0,5,2)
	draw_set_transform(Vector2.ZERO)
func pipe(x,y,sz):
	draw_set_transform(Vector2(x,y),.018,Vector2.ONE*sz)
	var legs=PackedVector2Array([Vector2(3,7),Vector2(1,-12),Vector2(-3,-15),Vector2(-11,-15),Vector2(-16,-18),Vector2(-16,-33)])
	draw_polyline(legs,INK,10.,true)
	draw_polyline(legs,BRONZE,7.5,true)
	draw_polyline(legs,GOLD,4.2,true)
	for i in [-26,-15,-6,2]:
		var x0=-16 if i<-20 else (-14 if i==-15 else (1 if i==-6 else 2))
		draw_rect(Rect2(x0-6,i-3,13,5),INK)
		draw_rect(Rect2(x0-5.5,i-2,11.5,3),STEEL)
		line(x0-5,i-2,x0+4,i-2,TOP)
	line(-18,-32,-18,-22,TOP,1.25)
	line(-18,-19,-13,-16,TOP)
	line(0,-11,1,3,TOP)
	draw_rect(Rect2(-23,-36,14,6),INK)
	draw_rect(Rect2(-23,-35,13,4),DARK)
	line(-22,-35,-11,-35,GOLD)
	line(-21,-31,-9,-31,RUST)
	roundel(3,8,8.,INK)
	roundel(2,7,7.,BRONZE)
	draw_arc(Vector2(2,7),6.5,-PI,-.3,15,TOP,1.8,true)
	roundel(2,7,5.,NIGHT)
	for i in 6:
		var p=Vector2.from_angle(i*PI/3.)
		draw_line(Vector2(2,7)+p,Vector2(2,7)+p.rotated(.41)*4.5,STEEL,1.8,true)
	bolt(2,7,2.)
	draw_set_transform(Vector2.ZERO)
func beacon():
	# Restored pump. A real projecting enamel blade with glass lens and a
	# brass pipe. The broken gauge below has a diagonal red slash instead.
	var x=1005
	if not fuel_ready:
		draw_rect(Rect2(1000,520,12,10),INK)
		draw_rect(Rect2(1001,521,10,7),Color("6b5e4c"))
		line(1002,522,1010,527,Color("ffa47c"),1.65)
		line(1005,538,1010,536,Color("37151b"),1.4)
		return
	line(1019,522,1037,522,INK,6.)
	line(1035,523,1035,490,INK,6.)
	line(1019,521,1036,521,GOLD,3.)
	line(1034,522,1034,490,BRONZE,3.)
	line(1033.6,520,1033.6,489,TOP,1.)
	for y in [511,516,521]:line(1031,y,1038,y,INK,1.4)
	roundel(1036,494,14,Color("351e1a"))
	roundel(1034,493,13,INK)
	roundel(1034,493,12,GOLD)
	draw_arc(Vector2(1034,493),11.6,-PI,-.64,22,TOP,1.7,true)
	roundel(1034,493,10.5,Color("153a36"))
	roundel(1034,493,9.,Color("147362"))
	roundel(1034,495,4.5,Color("daffc3"))
	panel([Vector2(1034,485),Vector2(1038,493),Vector2(1030,493)],Color("daffc3"))
	line(1032,494,1033,491,Color("7cce85"),1.5)
	line(1038,484,1043,489,Color("eef8bc"),1.2)
	draw_rect(Rect2(x-6,520,13,10),INK)
	draw_rect(Rect2(x-5,521,11,7),Color("4cb694"))
	line(1003,526,1009,522,Color("ffe69a"),2)
	bolt(1003,541,1.7);bolt(1009,541,1.7)
func _draw():
	if where=="":return
	var bay=where=="garage"
	if not bay:beacon()
	if fitted.get("plate",false):
		if bay:
			side(369,204,37,13,-2,3)
			side(407,202,36,13,-1,3)
			side(369,273,34,12,-1,2)
			side(404,272,39,11,-1,3)
			side(457,262,35,12,-1,2)
			side(494,261,30,12,-1)
			side(529,261,30,12,0)
			side(568,277,51,12,5,4)
			side(620,282,46,11,5,4)
		else:
			side(163,543,39,10,1,3)
			side(211,546,39,10,1,3)
			side(259,548,39,10,1,3)
			side(212,583,36,10,1,3)
			side(258,585,28,10,1,2)
			side(310,582,32,9,.5,2)
			side(374,587,27,9,-9,2)
	if fitted.get("wheels",false):
		var front=[[430,321,12],[474,320,12],[516,319,12]] if bay else [[294,606,6.9],[316,607,7.],[338,608,6.9]]
		var back=[[243,327,10.],[280,327,10.],[317,326,10.]] if bay else [[155,595,6.7],[177,597,6.7],[197,597,6.8]]
		for axle in front+back:hub(axle[0],axle[1],axle[2])
	if fitted.get("winch",false):
		if bay:spool(635,297,1.43,.109)
		else:spool(390,586,.81,-.35)
	if fitted.get("turbo",false):
		if bay:pipe(184,133,1.39)
		else:pipe(115,507,.83)

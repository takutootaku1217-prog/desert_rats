extends RefCounted
## The small route chart shares the handedness of the truck view.
const B=preload("res://ui/voyage/brass.gd")
const C=preload("res://bridge/route_connection_session.gd")
const NEST=CQuarryMineRescueRoutes.BURROW_NEST
var plate=B.plate(B.BOARD,B.EDGE,6)

func _sign(c,at:Vector2,caption:String,color:Color,px:=17)->void:
	c.draw_string(GameData.font(),at,caption,HORIZONTAL_ALIGNMENT_LEFT,-1,px,color)

func _point(world:Vector2)->Vector2:
	return Vector2(42.+(C.RESOURCE.x-world.x)*0.51,85.+(world.y-C.RESOURCE.y)*.285).round()

func _lane(c,points:Array,color:Color,selected:bool)->void:
	for i in range(1,points.size()):
		var a:=_point(points[i-1])
		var b:=_point(points[i])
		if selected:
			c.draw_line(a,b,color,5.0,true)
		else:
			c.draw_dashed_line(a,b,color.darkened(.21),3.,9.)
		c.draw_circle(b,5,color,true,-1,true)

func paint(c,s)->void:
	c.draw_style_box(plate,Rect2(Vector2.ZERO,c.size))
	var quick:bool=s.burrower_shortcut
	var shut:bool=s.all_routes_closed
	_sign(c,Vector2(19,31),"鉄鉱石を舟に運ぶ道",B.GOLD,20)
	_sign(c,Vector2(342,31),"道が塞がれています" if shut else ("近道を利用中" if quick else "安全な道を利用中"),B.ALERT if quick or shut else B.MINT,18)
	c.draw_line(Vector2(17,47),Vector2(530,47),B.EDGE,1.)
	var silver:=Color("9dcced")
	_lane(c,[C.BASE,C.MINE_PATH_CART_DETOUR_ENTRY,C.MINE_PATH_CART_DETOUR,C.GATE],silver,not quick and not shut)
	_lane(c,[C.BASE,C.MINE_PATH_STEP,C.GATE],B.MINT,not quick and not shut)
	_lane(c,[C.BASE,NEST,C.GATE],B.ALERT,quick and not shut)
	_lane(c,[C.GATE,C.RESOURCE],B.GOLD,not shut)
	for world in [C.RESOURCE,C.BASE,NEST]:
		c.draw_circle(_point(world),10,B.DARK)
		c.draw_circle(_point(world),7,B.ALERT if world==NEST else B.GOLD)
	_sign(c,Vector2(24,72),"鉄鉱脈",B.IVORY)
	_sign(c,Vector2(468,153),"舟",B.IVORY)
	_sign(c,Vector2(312,95),"徒歩の段差",B.MINT)
	_sign(c,Vector2(33,205),"荷車の迂回路",silver)
	var gone:bool=s.has_burrower_route() and s.outpost_enemies[preload("res://bridge/quarry_burrower.gd").ID].dead
	_sign(c,Vector2(251,183),"巣・撃退済み" if gone else "トゲムシの巣",B.ALERT)
	_sign(c,Vector2(19,246),"左下の「荷運び」で道を変更。実線が使う道です。" if not shut else "帰り道が閉じたら、帰還中に「採石路を再開」。",B.IVORY)
	_sign(c,Vector2(19,272),"巣を通ると短縮できます。" if gone else "近道を使い、鉄を運ぶと虫が出ます。砂の動きに注意。",B.MUTED,16)

extends RefCounted
## Five short local routes. This clock does not affect travel or delivery.
const Cast=preload("res://minamo_cast/cast.gd")
# The lists are independent of the base's inventory and AI.
# kind, A, B, contact scale, initial time, facing at A and B, extra rest
const LANES := [
	[0,Vector2(664,557),Vector2(709,557),.90,.41,3,5,.69],
	[1,Vector2(576,543),Vector2(611,547),.79,.24,3,4,.52],
	[2,Vector2(910,566),Vector2(850,566),.78,.33,5,6,.74],
	[3,Vector2(460,566),Vector2(528,562),.70,.52,3,5,.48],
	[4,Vector2(793,563),Vector2(759,559),.76,.21,5,4,.53],
]
const TURN_STEP:=.079
var painter=Cast.new()
var marks:Array=[]
var show_shadows:=true
var use_ink:=false
const INK_MOVE=preload("res://scenes/crew_motion/art/yellow_ink_walk.png")
const INK_REST=preload("res://scenes/crew_motion/art/yellow_ink_idle.png")

static func facing(a:Vector2,b:Vector2)->int:
	var v:=(b-a)/Vector2(1.,Cast.GROUND_Y)
	return posmod(roundi((v.angle()+PI*.5)/(PI*.25)),8)

static func turn_count(a:int,b:int)->int:
	return mini(posmod(a-b,8),posmod(b-a,8))

static func turn(a:int,b:int,t:float)->int:
	var step:=mini(turn_count(a,b),floori(t/TURN_STEP))
	return posmod(a+(step if posmod(b-a,8)<=4 else -step),8)

func state(lane:Array,time:float)->Array:
	var k:int=lane[0]
	var start:Vector2=lane[1]
	var end:Vector2=lane[2]
	var sz:float=lane[3]
	var distance:=((end-start)/Vector2(1.,Cast.GROUND_Y)).length()
	var stride:=Cast.stride(k,sz)
	var steps:=maxi(1,roundi(distance/stride))
	var walk_time:float=Cast.WALK[k]*steps
	var rest:float=Cast.ACT[k]+lane[7]
	var east:=facing(start,end)
	var west:=posmod(east+4,8)
	var enter:int=lane[5]
	var exit_facing:int=lane[6]
	var turns:=turn_count(enter,east)+turn_count(east,exit_facing)+turn_count(exit_facing,west)+turn_count(west,enter)
	var whole:=2.*(rest+walk_time)+turns*TURN_STEP
	var t:=fposmod(time+lane[4],whole)
	for half in 2:
		var src:Vector2=start if half==0 else end
		var dst:Vector2=end if half==0 else start
		var d:int=east if half==0 else west
		var df:int=enter if half==0 else exit_facing
		var towards:int=exit_facing if half==0 else enter
		if t<rest:
			var action:float=Cast.ACT[k]
			return [k,src,df,2 if t<action else 0,t/action,sz]
		t-=rest
		var change:=turn_count(df,d)*TURN_STEP
		if t<change:return [k,src,turn(df,d,t),0,0.,sz]
		t-=change
		if t<walk_time:
			var f:=t/walk_time
			return [k,src.lerp(dst,f),d,1,fposmod(f*steps,1.),sz,f]
		t-=walk_time
		change=turn_count(d,towards)*TURN_STEP
		if t<change:return [k,dst,turn(d,towards,t),0,0.,sz]
		t-=change
	return [k,start,enter,0,0.,sz]

func show(c:CanvasItem,t:float)->void:
	marks.clear()
	for lane in LANES:marks.append(state(lane,t))
	marks.sort_custom(func(a,b):return a[1].y<b[1].y)
	for r in marks:
		if r[0]==0 and use_ink:
			# The adopted ink sheet has one 27.181 px cycle, anchored at (48, 66).
			# Map its one stride onto the same street segment as two studio strides.
			var walking:bool=r[3]==1
			var cycle:float=r[6] if walking else fposmod(t,1.)
			var row:=posmod(4-int(r[2]),8)
			var size0:=45./27.181467181467184
			var foot:Vector2=r[1].round()
			if show_shadows:
				c.draw_texture_rect(painter.contact,Rect2(foot-Vector2(28,8),Vector2(56,16)),false)
			var src:=Rect2(clampi(floori(24.*cycle),0,23)*96,row*96,96,96)
			c.draw_texture_rect_region(INK_MOVE if walking else INK_REST,Rect2((foot-Vector2(48,66)*size0).round(),Vector2(96,96)*size0),src)
		else:painter.draw_at(c,r[0],r[1],r[2],r[3],r[4],r[5],show_shadows)

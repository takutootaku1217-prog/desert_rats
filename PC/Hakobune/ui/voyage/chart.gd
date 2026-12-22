extends Control
## The atlas has no roads, pins or names baked in. Geometry comes from the
## route endpoints. A dot is measured on the same curve in both directions.
const B = preload("res://ui/voyage/brass.gd")
const BASE := preload("res://assets/canal/journey.webp")
const KNEES := {
	"ab":[Vector2(171,306),Vector2(221,238),Vector2(227,192)],
	"bc":[Vector2(363,142),Vector2(441,126),Vector2(483,135)],
	"cd":[Vector2(553,206),Vector2(596,236),Vector2(607,281)],
	"da":[Vector2(530,330),Vector2(359,355),Vector2(219,342)]
}
var owner_map
var paths := {}
var _time := 0.0
var _frame := -1
var _accent := []
var _routes := {}
var _pulse:Vector2
var _in_motion := false
var _compass := B.icon("harbor")
var _here := B.icon("outside")

func prepare(m) -> void:
	owner_map=m
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	size=Vector2(690,440)
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	process_mode=Node.PROCESS_MODE_ALWAYS
	for k in KNEES:
		var ends:Array=WorldMapDB.road_ends(k,m.game.world.map_profile)
		var line:=Curve2D.new()
		var both:=[_origin(ends[0])]
		both.append_array(KNEES[k])
		both.append(_origin(ends[1]))
		for i in both.size():
			var t:Vector2=(both[mini(i+1,both.size()-1)]-both[maxi(0,i-1)])*.15
			line.add_point(both[i],-t,t)
		paths[k]=line

func _origin(id:String) -> Vector2:
	return WorldMapDB.region_data(id,owner_map.game.world.map_profile).pos+Vector2(40,20)

func refresh(selected:Array) -> void:
	_accent.clear()
	var world=owner_map.game.world
	var at:String=owner_map.game.journey.anchor()
	if owner_map._path.is_empty() and world.phase in ["departing","travel","arriving"]:
		at=world.origin
	for k in selected:
		if not paths.has(k):continue
		var ends:Array=WorldMapDB.road_ends(k,world.map_profile)
		_routes[k]=ends[0]==at
		at=ends[1] if _routes[k] else ends[0]
		_accent.append(k)
	_in_motion=world.phase!="stopped" and paths.has(world.road)
	if _in_motion:
		_routes[world.road]=world.direction==1
		if world.road not in _accent:_accent.append(world.road)
		var c:Curve2D=paths[world.road]
		_pulse=c.sample_baked(c.get_baked_length()*clampf(world.progress/maxf(1,world.road_length()),0,1))
	queue_redraw()

func _process(dt:float) -> void:
	if not is_visible_in_tree() or _accent.is_empty():return
	_time+=dt
	if int(_time*12)!=_frame:
		_frame=int(_time*12)
		queue_redraw()

func _draw() -> void:
	draw_texture_rect(BASE,Rect2(Vector2.ZERO,size),false,Color(.82,.86,.86))
	for k in paths:
		var path:Curve2D=paths[k]
		var hi:bool=k in _accent
		var trace:=path.get_baked_points()
		draw_polyline(trace,Color("14262eef"),10 if hi else 7,true)
		draw_polyline(trace,Color("2e8a79") if hi else Color("e0bb82"),6 if hi else 3,true)
		if hi:
			var d:=fmod(_time*27,31)
			while d<path.get_baked_length():
				var anchor:=d if _routes[k] else path.get_baked_length()-d
				var v:=path.sample_baked(anchor)
				var u:Vector2=path.sample_baked(clampf(anchor+(7 if _routes[k] else -7),0,path.get_baked_length()))
				var turn:=v.direction_to(u)
				if turn.length_squared()>.1:
					var norm:=Vector2(-turn.y,turn.x)*4.0
					draw_polyline(PackedVector2Array([v+norm,v+turn*5,v-norm]),Color("cdffed"),2.7,true)
				d+=31
	if _in_motion:
		draw_circle(_pulse,18,B.DARK)
		draw_arc(_pulse,18,0,TAU,32,B.GOLD,2.5,true)
		draw_texture(_here,_pulse-Vector2(12,12))
	draw_rect(Rect2(1,1,size.x-2,size.y-2),Color("dcb879"),false,3)
	for pin in [Vector2(21,21),Vector2(669,21),Vector2(21,419),Vector2(669,419)]:
		var m:=Vector2(1 if pin.x==21 else -1,1 if pin.y==21 else -1)
		draw_polyline(PackedVector2Array([pin+Vector2(-17,10)*m,pin+Vector2(10,-17)*m]),B.GOLD,2)
		draw_circle(pin-Vector2(11,11)*m,2,B.GOLD)

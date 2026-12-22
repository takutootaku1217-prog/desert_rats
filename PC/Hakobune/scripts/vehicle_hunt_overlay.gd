class_name VehicleHuntOverlay
extends Node2D
const COACH := preload("res://scripts/hull/coach.gd")
const RAIL := Color("202037")
const COPPER := Color("b05b31")
const BRASS := Color("ffe494")
var game
var _had_cable := false

func _process(_delta:float) -> void:
	if game==null or game.vehicle_hunt==null:return
	var active:bool=game.vehicle_hunt.beam_time>0.0 or not game.vehicle_hunt.cargo.is_empty()
	if active or _had_cable:queue_redraw()
	_had_cable=active

func _draw() -> void:
	if game==null or game.vehicle_hunt==null:return
	var rig=game.vehicle_hunt
	if rig.beam_time<=0.0 and rig.cargo.is_empty():return
	var start:=Vector2(GameData.RAMP_FOOT.x,GameData.LO_Y-55.0)
	if game.get_meta("quarry_winch_trial",false) and game.quarry.state=="road" and game.base.uses_voyage_art():
		_draw_winch(rig)
		return
	if rig.beam_time>0.0:draw_line(start,rig.beam_to,Color("f8da86"),3.0)
	if not rig.cargo.is_empty():
		var end:Vector2=rig.cargo_origin.lerp(start,clampf(rig.cargo_progress/rig.RECOVERY_SECONDS,0.0,1.0))
		draw_line(start,end,Color("d6ba88"),2.0)
		GameData.draw_creature(self,rig.cargo_species,0,end,1.0,true)

func _link(p:Vector2,k:float) -> void:
	draw_circle(p,4.2*k,RAIL)
	draw_circle(p,3*k,COPPER)
	draw_circle(p-Vector2.ONE*k,2*k,BRASS)
	draw_circle(p,1.5*k,RAIL)

func _draw_winch(rig) -> void:
	# Mount the cable to the steel bumper on the side-view hull. Nothing
	# here affects the shot origin, collision, recovery clock or delivery.
	var socket:=Vector2(COACH.FOOTPRINT.end.x-8,GameData.LO_Y+14)
	var k:=maxf(1.0,1.0/get_global_transform_with_canvas().get_scale().x)
	if rig.beam_time>0.0:
		var hit:Vector2=rig.beam_to-Vector2(0,20)
		draw_line(socket,hit,Color("533332"),3.0*k)
		draw_line(socket,hit,BRASS,1.3*k)
		var f:=clampf(rig.beam_time/.18,0.0,1.0)
		for i in 6:
			var arm:=Vector2.from_angle(i*TAU/6+.42)
			draw_line(hit+arm*k*3,hit+arm*k*(9+f*6),Color(1,.92,.62,f),2*k)
	if not rig.cargo.is_empty():
		var t:=clampf(rig.cargo_progress/rig.RECOVERY_SECONDS,0.0,1.0)
		var cargo:Vector2=rig.cargo_origin.lerp(socket,t)
		var clasp:=cargo-Vector2(0,GameData.creature_height_px(rig.cargo_species)*.18)
		var thread:=PackedVector2Array()
		for n in 9:
			var u:=n*.125
			thread.append(socket.lerp(clasp,u)+Vector2(0.0,33*(1.0-t)*u*(1.0-u)))
		draw_polyline(thread,RAIL,4*k)
		draw_polyline(thread,BRASS,1.7*k)
		GameData.draw_creature(self,rig.cargo_species,0,cargo,1.0,true)
		_link(clasp,k)
	_link(socket,k)

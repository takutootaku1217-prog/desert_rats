extends RefCounted
## Renderer port for the #31 lab. Terrain.setup and draw use the 39efde5
## height map, pathways, falls, plants, bridge supports and time of day.
## This object has no access to game state. The single dummy position
## tells PassArt which road signs may be shown.
const Terrain=preload("res://Banks/terrain.gd")
var clock:=0.
var start_state:Dictionary={}
var crew=[{"pos":Vector2.ZERO}]
var active:=0
var land
var region:=Rect2()
var previous_tick:=-1

func _init():
	land=Terrain.new(self)
	land.setup({})

func close():
	if land:
		land.f=null
		land=null

func bounds()->Rect2:
	return region

func draw(host,background:Node2D):
	var box:Rect2=host.landscape()
	var z:float=host.SCALES[host.zoom]
	region=Rect2(-box.position/z,Vector2(1280,720)/z)
	clock=host.clock.global_time
	crew[0].pos=host.actual
	background.draw_rect(Rect2(0,0,1280,720),Color("0f282b"))
	background.draw_set_transform(box.position,0,Vector2.ONE*z)
	land.draw(background)
	background.draw_set_transform(Vector2.ZERO)

extends "res://Code/Setting.gd"

# Fixed atlas for the original comparison, or the actual roam terrain
# renderer with the actor at a world position. Keep the latter out of the
# memory budget of the controlled population test.
var meadow
func _exit_tree():
	if meadow:meadow.close()

func stream(time:float):
	if not meadow:return
	var k:=floori(time*15.)
	if k!=meadow.previous_tick:
		meadow.previous_tick=k
		queue_redraw()

func _ready():
	super._ready()
	parchment=wash("fff0d2","f6deba")
	plum=wash("422343","1b1023")

func _draw():
	if not host:return
	var dark:bool=host.mood==1
	var line:=Color("f4c688",.24) if dark else Color("aa6444",.29)
	if host.stage==host.FIELD and host.field_follows:
		if not meadow:meadow=load("res://Code/Flow/Meadow.gd").new()
		meadow.draw(host,self)
		return
	if host.stage in [host.FIELD,host.DENSITY]:
		var bounds:Rect2=host.landscape()
		draw_texture_rect(GROVE if host.variant==0 else JADE,bounds,false)
		return
	draw_texture_rect(plum if dark else parchment,FIELD,false)
	match host.stage:
		host.COMPARE:
			for x in [320,960]:plate(Vector2(x,326),193.,dark,x>640)
			divider(640,104,543)
		host.METHODS:
			for x in [216,640,1064]:plate(Vector2(x,328),160.,dark,x>700)
			divider(427,110,536)
			divider(853,110,536)
		host.ROSE:
			for i in 8:
				plate(Vector2(160+320*(i%4),178+251*(i>>2)),87.,dark)
			for x in [320.,640.,960.]:divider(x,103,545)
			draw_line(Vector2(33,316),Vector2(1247,316),line)
		host.CYCLES,host.CUT:
			plate(Vector2(362,321),208.,dark,true)
			divider(717,98,548)
		host.FOLIO:
			for i in 8:
				plate(Vector2(160+320*(i%4),188+244*(i>>2)),84,dark)
			for x in [320.,640.,960.]:divider(x,109,548)
			draw_line(Vector2(33,322),Vector2(1247,322),line)

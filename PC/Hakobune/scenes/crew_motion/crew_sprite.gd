extends AnimatedSprite2D
## Presentation only. Use move_by() with the world-space displacement already
## computed by the game. The renderer never moves units, modifies HP or grants loot.
const Sheets := preload("sheets.gd")
const SHADE := preload("art/shadow.png")
signal cue(action: String, facing: String, kind: String, frame_index: int, at_local: Vector2)
var spec: Dictionary
var heading := 0
var action := ""
var playhead := -1
var seconds := 0.0
var fx := Sprite2D.new()
var shade := Sprite2D.new()
var layers := true
var cached := {}

func setup(data: Dictionary, frames: SpriteFrames) -> void:
	spec=data
	sprite_frames=frames
	centered=false
	offset=-Vector2(data.foot[0],data.foot[1])
	texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	shade.texture=SHADE
	shade.show_behind_parent=true
	add_child(shade)
	fx.centered=false
	fx.offset=offset
	fx.region_enabled=true
	add_child(fx)
	for info in spec.actions.values():
		if info.has("fx"): cached[info.fx]=load(info.fx)
	start("idle",0)

func start(what: String, facing: int, restart:=false) -> void:
	if not spec.actions.has(what) or facing<0 or facing>=8: return
	if not restart and action==what and heading==facing: return
	var keep_stride:=action==what and what=="walk" and not restart
	action=what
	heading=facing
	animation=StringName(what+"_"+Sheets.DIRECTIONS[facing])
	var cfg: Dictionary=spec.actions[what]
	fx.texture=cached.get(cfg.get("fx",""))
	if keep_stride:
		frame=playhead%cfg.timeline.size()
		_draw_layers()
		return
	seconds=0
	playhead=-1
	advance_time(0)

func _draw_layers() -> void:
	fx.visible=layers and fx.texture!=null
	shade.visible=layers
	if fx.visible:
		var cell:=Vector2(spec.cell[0],spec.cell[1])
		fx.region_rect=Rect2(Vector2(frame,heading)*cell,cell)

func position_in_frame(i:int) -> Vector2:
	var clip:Dictionary=spec.actions[action]
	if not clip.has("track_px"): return Vector2.ZERO
	var xy:Array=clip.track_px[Sheets.DIRECTIONS[heading]][i]
	return Vector2(xy[0],xy[1])+offset

func advance_time(dt:float) -> void:
	if dt<0: return
	var cfg:Dictionary=spec.actions[action]
	seconds+=dt
	var end:=floori(seconds*cfg.fps+0.000001)
	var n:int=cfg.timeline.size()
	if not cfg.loop: end=mini(end,n-1)
	while playhead<end:
		playhead+=1
		frame=playhead%n
		for kind in cfg.events:
			if int(cfg.events[kind])==frame:
				cue.emit(action,Sheets.DIRECTIONS[heading],kind,frame,position_in_frame(frame))
	_draw_layers()

func move_by(distance: Vector2, dt: float) -> void:
	if distance.is_zero_approx():
		start("idle",heading)
		advance_time(dt)
		return
	var ground:=Vector2(distance.x,distance.y/spec.ground_y_ratio)
	start("walk",Sheets.direction(ground,heading))
	advance_time(ground.length()/spec.stride_px)

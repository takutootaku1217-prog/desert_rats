extends RefCounted
## Stopped-site GatherPoints share their data, coordinates and Y-sort order
## with the existing harvesting AI. No second harvest list or inventory.
const KIT := preload("res://assets/vista/layby.png")
const ROW := {"tree":0,"rock":1,"vein":2}
const ICON_WIDTH := 80.0

static func show_point(point:Node2D) -> void:
	var stage:int = point.frame()
	var tree:bool = point.kind=="tree"
	var height := 78.0 if tree else 47.0
	if stage==1:height *= .8
	if stage==2:height = 21.0
	var mouse := point.get_local_mouse_position()
	var over := Rect2(-38,-height,76,height+7).has_point(mouse)
	if over:
		var blocker := point.get_viewport().gui_get_hovered_control()
		over = blocker==null or blocker.mouse_filter!=Control.MOUSE_FILTER_STOP
	var tint := Color(1.28,1.20,1.16) if over else Color.WHITE
	var area := Rect2(-ICON_WIDTH*.5,-74,ICON_WIDTH,ICON_WIDTH)
	var source := Rect2(96*stage,96*ROW[point.kind],96,96)
	point.draw_texture_rect_region(KIT,area,source,tint)
	var tf := point.get_global_transform_with_canvas()
	var scale := tf.get_scale()
	var zoom := maxf(.01,scale.x)
	var claimed:bool = is_instance_valid(point.claimed_by)
	if claimed and stage<2:
		# The agent can already be on the way here. Show a quiet remaining
		# strip under the object without opening three overlapping labels.
		var pct := clampf(float(point.remaining)/maxf(1,point.max_amount),0,1)
		point.draw_rect(Rect2(-30,6,60,4/zoom),Color("112333"))
		point.draw_rect(Rect2(-29,6,58*pct,3/zoom),Color("9bf4ba"))
	if not over:return
	var title := "%s  残り %d" % [GameData.ITEM_NAMES[point.item],point.remaining]
	var hint:String = point.game.gather_point_hint(point)
	if claimed:hint = "%s が集めています" % point.claimed_by.char_name
	var font := GameData.font()
	var wide := maxf(font.get_string_size(title,0,-1,18).x,font.get_string_size(hint,0,-1,16).x)
	var w := ceilf(wide)+32.0
	var screen := point.get_viewport_rect().size
	var x := clampf(tf.origin.x-w*.5,10,screen.x-w-10)
	var y := clampf(tf.origin.y-height*zoom-79,12,screen.y-72)
	point.draw_set_transform((Vector2(x,y)-tf.origin)/scale,0,Vector2.ONE/scale)
	point.draw_rect(Rect2(0,0,w,64),Color("09242bf5"))
	point.draw_rect(Rect2(0,0,w,64),Color("d8bc76"),false,2)
	point.draw_string(font,Vector2(0,26),title,HORIZONTAL_ALIGNMENT_CENTER,w,18,Color("ffe899"))
	point.draw_string(font,Vector2(0,51),hint,HORIZONTAL_ALIGNMENT_CENTER,w,16,Color("fffce5"))
	point.draw_set_transform(Vector2.ZERO)

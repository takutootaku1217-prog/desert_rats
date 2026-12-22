extends RefCounted
## Restore the harbour's sight line. Only the three businesses live in the
## street. Journey plans and the special contracts unfold together on request.
const B=preload("res://ui/voyage/brass.gd")
const SIGNS:={"missions":"request","market":"market","service":"fix","depart":"map"}
var ui
var paper:Panel
var errands:Button
var gangway:Button
var note:Control
var pulse:Control
var row:Panel
var _caption:Label
var _cover:ColorRect
var _bottom:Control
var _status:Control
var _dim:ColorRect
var _work:Button
var _crew:Button
var _resume:Button

# Make the building itself available, without a giant second button obscuring
# the painting. Keep the real sign as the only source of disabled/pressed state.
class Frontage extends BaseButton:
	var sign:Button
	var hit:PackedVector2Array
	var label_point:Vector2
	var caption:String

	func attach(parent:Control,button:Button,polygon:PackedVector2Array,where:Vector2,title:String) -> void:
		sign=button
		hit=polygon
		label_point=where
		caption=title
		var box:=Rect2(hit[0],Vector2.ZERO)
		for point in hit:box=box.expand(point)
		for i in hit.size():hit[i]-=box.position
		position=box.position
		size=box.size
		clip_contents=false
		mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
		focus_mode=Control.FOCUS_NONE
		parent.add_child(self)
		parent.move_child(self,0)
		pressed.connect(_activate)
		sign.mouse_entered.connect(queue_redraw)
		sign.mouse_exited.connect(queue_redraw)

	func _has_point(point:Vector2) -> bool:
		return is_instance_valid(sign) and sign.is_visible_in_tree() and not sign.disabled and Geometry2D.is_point_in_polygon(point,hit)

	func _activate() -> void:
		if is_instance_valid(sign) and sign.is_visible_in_tree() and not sign.disabled:
			sign.pressed.emit()

	func _draw() -> void:
		if not is_instance_valid(sign) or sign.disabled:return
		if not is_hovered() and not sign.is_hovered():return
		var tip:=label_point-position
		if is_pressed():tip.y+=3
		for y in 8:
			var d:=9-y
			draw_rect(Rect2(tip.x-d-2,tip.y+y+2,d*2+4,3),Color("172637"))
			draw_rect(Rect2(tip.x-d,tip.y+y,d*2,1),Color("fff3ae"))
		# For the gangway the real sign is in the bottom toolbar.
		if caption!="" and is_hovered():
			var font:=GameData.font()
			var w:=font.get_string_size(caption,HORIZONTAL_ALIGNMENT_LEFT,-1,19).x
			var rect:=Rect2(tip.x-w*.5-13,tip.y-38,w+26,36)
			draw_rect(rect,Color("112634f5"))
			draw_rect(rect,Color("f8d492"),false,2)
			draw_string(font,rect.position+Vector2(13,25),caption,HORIZONTAL_ALIGNMENT_LEFT,-1,19,Color("fff0cc"))

func build(owner,gang:Button) -> void:
	ui=owner
	var root:Control=ui._overlay
	var street:Control=ui._facilities
	gangway=gang
	gang.reparent(street,false)
	ui._guide_toggle.reparent(street,false)
	# Put the calm, non-interactive instruments behind the labels.
	var mast:=B.board(root,Rect2(18,16,292,52))
	root.move_child(mast,1)
	var home:=TextureRect.new()
	home.texture=B.icon("harbor")
	home.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	B.put(mast,home,Rect2(13,11,30,30))
	home.mouse_filter=Control.MOUSE_FILTER_IGNORE
	B.put(mast,B.text("停泊中",16,B.MINT),Rect2(224,3,64,46))
	ui._title.position=Vector2(72,20)
	ui._title.add_theme_font_size_override("font_size",24)
	_status=B.board(root,Rect2(327,16,744,52),Color("789289"))
	root.move_child(_status,2)
	ui._summary.position=Vector2(345,16)
	ui._summary.size=Vector2(706,52)
	ui._summary.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	ui._summary.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	ui._summary.clip_text=true
	ui._summary.add_theme_color_override("font_color",B.IVORY)
	place(ui._save_button,Rect2(1088,16,174,52),"save","保存","plain")
	ui._save_button.tooltip_text="旅の記録を保存する・前の記録を開く・新しく始める"
	_resume=B.button("続きから遊ぶ","go",_resume_now,"on",19)
	B.put(street,_resume,Rect2(1040,79,222,48))
	_resume.hide()
	place(ui._street_buttons["market"],Rect2(45,290,183,50),"market","市場　売買")
	place(ui._street_buttons["missions"],Rect2(326,245,236,50),"request","交易所　依頼")
	place(ui._street_buttons["service"],Rect2(1011,392,222,50),"fix","給油と修理")
	_bottom=B.board(street,Rect2(16,637,1248,72),Color("567873"),Color("102631f5"))
	street.move_child(_bottom,1)
	place(gangway,Rect2(30,648,170,50),"inside","舟の中へ")
	Frontage.new().attach(street,gangway,PackedVector2Array([Vector2(69,427),Vector2(383,438),Vector2(466,455),Vector2(507,503),Vector2(500,547),Vector2(399,563),Vector2(68,525)]),Vector2(294,468),"舟の中へ")
	Frontage.new().attach(street,ui._street_buttons.market,PackedVector2Array([Vector2(18,260),Vector2(104,242),Vector2(317,317),Vector2(318,390),Vector2(183,414),Vector2(18,418)]),Vector2(137,342),"")
	Frontage.new().attach(street,ui._street_buttons.missions,PackedVector2Array([Vector2(346,322),Vector2(425,290),Vector2(549,290),Vector2(568,321),Vector2(561,392),Vector2(341,409)]),Vector2(520,302),"")
	Frontage.new().attach(street,ui._street_buttons.service,PackedVector2Array([Vector2(1036,321),Vector2(1268,293),Vector2(1279,586),Vector2(1190,601),Vector2(988,575),Vector2(988,486)]),Vector2(1116,444),"")
	_work=B.button("製作","work",owner._open_craft_from_town)
	B.put(street,_work,Rect2(211,648,148,50))
	_crew=B.button("仲間","crew",owner._open_crew_from_town)
	B.put(street,_crew,Rect2(370,648,148,50))
	errands=B.button("旅の計画","menu",toggle,"plain")
	B.put(street,errands,Rect2(529,648,167,50))
	place(ui._guide_toggle,Rect2(707,648,167,50),"guide","案内を休む","plain")
	if ui._street_buttons.has("depart"):
		place(ui._street_buttons.depart,Rect2(921,648,326,50),"map","4つの採集地へ　→","gold",21)
	note=B.board(root,Rect2(96,582,1088,46),Color("77948d"),Color("112936f7"))
	root.move_child(note,3)
	pulse=TextureRect.new()
	pulse.texture=B.icon("guide")
	B.put(note,pulse,Rect2(14,11,24,24))
	ui._area_hint.position=Vector2(152,582)
	ui._area_hint.size=Vector2(1016,46)
	ui._area_hint.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	ui._area_hint.clip_text=true
	ui._area_hint.add_theme_color_override("font_color",B.IVORY)
	ui._footer.position=Vector2(280,657)
	ui._footer.size=Vector2(720,42)
	ui._footer.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	ui._footer.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	ui._footer.add_theme_font_size_override("font_size",18)
	row=B.board(root,Rect2(248,657,784,42))
	root.move_child(row,4)
	_cover=ColorRect.new()
	_cover.color=Color("04192b78")
	B.put(street,_cover,Rect2(0,75,1280,503))
	_cover.gui_input.connect(_close_if_click)
	paper=B.board(street,Rect2(382,244,516,330))
	paper.name="Plans"
	_caption=B.text("旅の計画",23,B.GOLD)
	B.put(paper,_caption,Rect2(22,10,156,50))
	preload("res://scripts/voyage_watch/soundscape.gd").add_control(paper,ui.game,Rect2(181,14,181,44))
	B.put(paper,B.button("閉じる","back",hide_menu,"plain"),Rect2(374,14,124,44))
	var plans:Array=[ui._street_buttons.growth,street.get_node("FirstWinchGoal"),ui._station_plan_button,street.get_node("FactoryPlan"),ui._cook_returned_meat]
	for i in plans.size():
		var b:Button=plans[i]
		b.reparent(paper,false)
		place(b,Rect2(18,68+51*i,480,44),["work","load","fuel","map","inside"][i],b.text,"sea",18)
	_dim=ColorRect.new()
	_dim.color=Color("0b162872")
	_dim.mouse_filter=Control.MOUSE_FILTER_STOP
	B.put(root,_dim,Rect2(0,75,1280,645))
	root.move_child(_dim,3)
	ui._panel.add_theme_stylebox_override("panel",B.plate(B.BOARD,B.EDGE,17))
	hide_menu()

func place(b:Button,box:Rect2,sign:String,title:String,tone:="sea",px:=19) -> void:
	b.text=title
	b.custom_minimum_size=Vector2(0,44)
	B.dress(b,sign,tone,px)
	b.position=box.position
	b.size=box.size

func _resume_now() -> void:
	ui.game.save_ui.offer_continue()

func greet() -> void:
	_resume.visible=SaveGame.exists(ui.game.save_ui.path)
	if _resume.visible:_resume.tooltip_text="保存した旅　"+ui.game.save_ui._preview(ui.game.save_ui.path)

func leave() -> void:
	_resume.hide()
	hide_menu()

func toggle() -> void:
	if paper.visible:
		hide_menu()
	else:
		paper.size.y=336 if ui._cook_returned_meat.visible else 284
		paper.position.y=574-paper.size.y
		_cover.show()
		paper.show()
		B.dress(errands,"menu","on")

func _close_if_click(e:InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed:
		_cover.accept_event()
		hide_menu()

func hide_menu() -> void:
	_cover.hide()
	paper.hide()
	B.dress(errands,"menu","plain")

func update(active:bool,target:String,hint:String) -> void:
	var dialog:bool=ui._panel.visible
	if dialog:hide_menu()
	_dim.visible=dialog
	row.visible=dialog
	ui._footer.visible=dialog
	ui._guide_toggle.visible=not dialog
	gangway.visible=not dialog
	note.visible=active and hint!=""
	pulse.visible=note.visible
	ui._area_hint.visible=note.visible
	note.position.y=74 if dialog else 582
	note.size.y=38 if dialog else 46
	pulse.position.y=(note.size.y-24)*.5
	ui._area_hint.position.y=note.position.y
	ui._area_hint.size.y=note.size.y
	ui._area_hint.text=hint
	ui._area_hint.tooltip_text=hint
	ui._save_button.text="続き・保存" if SaveGame.exists(ui.game.save_ui.path) else "記録と保存"
	for key in SIGNS:
		if not ui._street_buttons.has(key):continue
		var b:Button=ui._street_buttons[key]
		B.dress(b,SIGNS[key],"gold" if (active and key==target) else ("on" if key=="depart" else "sea"),21 if key=="depart" else 19)

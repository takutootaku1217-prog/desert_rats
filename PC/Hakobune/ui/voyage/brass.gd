extends RefCounted
## Enamel signs on the carriage and the quay. Never consume input on a caption.
const IVORY := Color("fff3d2")
const GOLD := Color("ffd382")
const MINT := Color("a2f1ce")
const MUTED := Color("c2d5d3")
const ALERT := Color("ffb094")
const DARK := Color("122630")
const BOARD := Color("102632f9")
const EDGE := Color("c5995b")
const ATLAS := preload("res://assets/canal/signals.png")
const KEYS := ["harbor","map","inside","outside","work","crew","market","fix","request","menu","save","guide","hold","go","fuel","hull","load","bell","small","plus","minus","back","time","check"]
static var _icons := {}
static var _faces := {}

static func icon(key:String) -> Texture2D:
	if key.is_empty(): return null
	if not _icons.has(key):
		var index := KEYS.find(key)
		if index<0: return null
		var part := AtlasTexture.new()
		part.atlas=ATLAS
		part.region=Rect2(index*24,0,24,24)
		part.filter_clip=true
		_icons[key]=part
	return _icons[key]

static func plate(color:Color=BOARD, edge:Color=EDGE, margin:int=0, line:int=2) -> StyleBoxFlat:
	var p := UIKit.box(color,edge,line,margin)
	p.set_corner_radius_all(6)
	p.shadow_color=Color("0a111cac")
	p.shadow_size=3
	p.shadow_offset=Vector2(0,3)
	return p

static func card(panel:Control) -> void:
	panel.add_theme_stylebox_override("panel",plate())

static func text(label:String,px:int=18,tint:Color=IVORY) -> Label:
	var t:=UIKit.lbl(label,px,tint)
	t.mouse_filter=Control.MOUSE_FILTER_IGNORE
	t.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	return t

static func button(label:String,key:String,cb:Callable,tone:String="sea",px:int=18) -> Button:
	var b:=UIKit.button(label,cb)
	b.custom_minimum_size.y=44
	dress(b,key,tone,px)
	return b

static func dress(b:Button,key:String="",tone:String="sea",px:int=18) -> void:
	var stamp:=key+"/"+tone+"/"+str(px)
	if b.get_meta("enamel","")==stamp:return
	b.set_meta("enamel",stamp)
	b.icon=icon(key)
	b.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	b.add_theme_font_size_override("font_size",px)
	b.add_theme_constant_override("h_separation",7)
	b.alignment=HORIZONTAL_ALIGNMENT_CENTER
	b.icon_alignment=HORIZONTAL_ALIGNMENT_LEFT
	var light:=tone=="gold"
	if not _faces.has(tone):
		var paints:Array={
			"gold":["ffcd73","ffe69d","e6a84e","fff0b7"],
			"plain":["203646","32536a","122435","709599"],
			"danger":["743832","944639","5a2820","ffb88d"],
			"on":["0d605e","1e7063","124c49","a7efd2"],
			"sea":["17494d","236166","0e353e","cbac72"]
		}.get(tone,["193143","31495a","0e202a","96aaa8"])
		var styles:={}
		for j in 4:
			var outline := Color(paints[3]) if j!=1 else Color("fff2c9")
			var face := plate(Color(paints[j]) if j!=3 else Color("263741"),outline if j!=3 else Color("546773"),4,2)
			face.content_margin_left=9
			face.content_margin_right=9
			face.content_margin_top=7 if j==2 else 4
			face.content_margin_bottom=1 if j==2 else 4
			face.border_width_bottom=2 if j==2 else 3
			face.shadow_offset.y=1 if j==2 else 3
			styles[["normal","hover","pressed","disabled"][j]]=face
		_faces[tone]=styles
	for state in _faces[tone]:
		b.add_theme_stylebox_override(state,_faces[tone][state])
	for channel in ["font_color","font_pressed_color","font_hover_pressed_color","font_hover_color","font_focus_color"]:
		b.add_theme_color_override(channel,DARK if light else IVORY)
	b.add_theme_color_override("font_disabled_color",Color("afbfbe"))

static func put(root:Control,c:Control,r:Rect2):
	if c.get_parent()==null:root.add_child(c)
	c.position=r.position
	c.size=r.size
	return c

static func board(root:Control,box:Rect2,edge:Color=EDGE,background:Color=BOARD) -> Panel:
	var p:=Panel.new()
	p.add_theme_stylebox_override("panel",plate(background,edge))
	put(root,p,box)
	return p

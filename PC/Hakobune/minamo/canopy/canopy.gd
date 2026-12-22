extends RefCounted
## Minamo 3.0.1  |  independent foliage comparison
## Keep the original camera plate, occlusion data and character textures intact.
## One switch updates the rendered art, pointer heights and all figure shaders.
## No writes to profiles or original resources.
var original:Texture2D
var painted:Texture2D
var original_depth:Image
var painted_depth:Image
var enabled:=false
var available:=false
var stopped:=false
var viewpoint:=-1
var start_msec:=0

# Hero position (metres), projected centre, px / m, facing. Jumping between
# views is optional. Changing A / B itself never moves the player or the lens.
const STOPS:=[
	[Vector2(15.55,-14.5),Vector2(20.55,-15.19),62.0,3],
	[Vector2(-21.45,1.60),Vector2(-24.58,-2.47),62.0,5],
	[Vector2(29.71,-.22),Vector2(31.30,-3.92),62.0,3],
	[Vector2(-7.35,20.68),Vector2(-1.65,12.39),62.0,3]
]

func begin(st):
	var then:=Time.get_ticks_msec()
	var plate=load(st.baked("terraces"))
	var colour=load("res://minamo/canopy/harvest.webp")
	var heights=load("res://minamo/canopy/heights.webp")
	if not (plate is Image and colour is Image and heights is Image) or plate.get_size()!=colour.get_size() or st.data.get_size()!=heights.get_size():
		push_error("The comparison needs both original image imports and the two canopy layers.")
		return
	original=st.INK
	original_depth=st.data
	var frame:Image=plate.duplicate()
	frame.clear_mipmaps()
	var fmt=frame.get_format()
	frame.convert(Image.FORMAT_RGBA8)
	frame.blend_rect(colour,Rect2i(Vector2i.ZERO,colour.get_size()),Vector2i.ZERO)
	frame.convert(fmt)
	frame.generate_mipmaps()
	painted=ImageTexture.create_from_image(frame)
	painted_depth=original_depth.duplicate()
	# Alpha stores a material tag (25 = moving water, 185 = glazing, etc).
	# Zero is deliberately reserved for unchanged data. Do not alpha-blend.
	painted_depth.blit_rect_mask(heights,heights,Rect2i(Vector2i.ZERO,heights.get_size()),Vector2i.ZERO)
	available=true
	start_msec=Time.get_ticks_msec()-then
	set_style(st,true)

func set_style(st,value:bool):
	if not available or value==enabled:return
	enabled=value
	st.metal.set_shader_parameter("foliage_painted",value)
	st.INK=painted if enabled else original
	st.data=painted_depth if enabled else original_depth
	st.MASK.update(st.data)
	st.base.queue_redraw()
	st.cover_at=st.Routes.NONE
	st.paint(0.)

func look(st,k:int):
	var i=posmod(k,STOPS.size()+1)
	st.cancel()
	st.entries.direct("")
	st.foot_sound=0.
	viewpoint=i
	if i==STOPS.size():
		st.zoom_to(0,true)
		st.centre_on(st.WORLD_ORIGIN,st.SCALE[0])
		return
	var shot=STOPS[i]
	var q:Vector2=shot[0]
	if not st.nav.open(q):
		q=st.nav.nearest(q,1.25)
		if q==st.nav.NONE:return
	st.hero.place(q,shot[3])
	st.zoom_to(2,true)
	st.centre_on(shot[1],shot[2])

func choose(ui,cmd:String):
	var st=ui.street
	if cmd=="a" or cmd=="b" or cmd=="flip":
		set_style(st,(not enabled) if cmd=="flip" else cmd=="b")
	elif cmd=="freeze":
		stopped=not stopped
	else:
		ui.pump_request=false
		ui.repeat_gate=""
		ui.clear_keys()
		look(st,viewpoint+1 if cmd=="next" else int(cmd))
	ui.queue_redraw()

func resume(st):
	stopped=false
	if viewpoint>=0:
		st.focus_override=false
		viewpoint=-1

func toolbar(ui):
	if not available:return
	var st=ui.street
	if st.study!=0 or ui.calm:return
	if ui.tall:
		ui.button("grove:flip","B 木と果実" if enabled else "A 現行",ui.area(14,495,206,58),"sea" if enabled else "dark","",23)
		ui.button("grove:next","次の場所",ui.area(227,495,199,58),"dark","",22)
		ui.button("grove:freeze","再生" if stopped else "停止",ui.area(434,495,191,58),"gold" if stopped else "dark","",22)
		return
	ui.button("grove:a","A  現行",ui.area(442,17,99,52),"dark" if enabled else "gold","",19,"元の街  [Y]")
	ui.button("grove:b","B  木と果実",ui.area(545,17,147,52),"gold" if enabled else "dark","",19,"2D の小物  [Y]")
	for j in 4:
		var title=["温室","商店","木立","川辺"][j]
		ui.button("grove:"+str(j),title,ui.area(705+70*j,17,67,52),"sea" if viewpoint==j and st.focus_override else "dark","",18,title+" に移動  [U]")
	ui.button("grove:freeze","再生" if stopped else "停止",ui.area(993,17,66,52),"sea" if stopped else "dark","",18,"動きを再開する  [I]" if stopped else "動きを止める  [I]")

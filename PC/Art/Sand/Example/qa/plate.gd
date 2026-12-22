extends SceneTree
## Book plate from the lossless PNGs. Not a capture of gameplay.
## godot --path PC/Hakobune -s .../plate.gd -- NEW_BAKE OUTPUT_DIRECTORY
const Folio=preload("res://dunes/aogami/folio.gd")
const Book=preload("res://dunes/aogami/book.gd")
var folio=Folio.new()
var dest:String
var bake:String
var tex={}
var art:SubViewport
var page:Node2D
const Ink=Color("163f42")
const Bronze=Color("ae662f")
const Faint=Color("aa6c325b")
const Paper=Color("ffedc5")
const Lichen=Color("a9ceac")
const Gold=Color("f4c075")

func _initialize():
	var options=OS.get_cmdline_user_args()
	bake=options[0]
	dest=options[1]
	go.call_deferred()

func plate(c,path:String,anchor:Vector2,pixels:float,a=1.0):
	for is_shadow in [true,false]:
		var prefix="_s" if is_shadow else ""
		var raw=bake+"/"+path+prefix+".png"
		if not tex.has(raw):
			var img=Image.load_from_file(raw)
			img.fix_alpha_edges()
			img.generate_mipmaps()
			tex[raw]=ImageTexture.create_from_image(img)
		var size_xy=Vector2.ONE*pixels*(Book.SHAPE if is_shadow else 1.)
		c.draw_texture_rect(tex[raw],Rect2(anchor-Book.PIN*size_xy,size_xy),false,Color(1,1,1,(.71 if is_shadow else 1.)*a))

func leaf(c,base:Vector2,ang:float,length:float,tint:Color):
	var unit=Vector2.RIGHT.rotated(ang)
	var side=unit.orthogonal()
	var polygon=PackedVector2Array()
	for i in 19:
		var u=i/18.
		polygon.append(base+unit*u*length+side*(.36-.38*u)*sin(PI*u)*length)
	for i in 18:
		var u=1.-i/18.
		polygon.append(base+unit*u*length-side*(.065+.05*u)*sin(PI*u)*length)
	c.draw_colored_polygon(polygon,tint)
	var hint=Color(.96,.83,.54,.48)
	c.draw_line(base,base+unit*length*.82+side*length*.036,hint,1.3,true)

func wind(c,p:Vector2,s:float,mirror:bool):
	c.draw_set_transform(p,0,Vector2(-s if mirror else s,s))
	var color=Color("64907691")
	for j in 3:
		var stroke=Curve2D.new()
		stroke.add_point(Vector2(-10.,j*21.),Vector2.ZERO,Vector2(83.-j*10,4+j*6))
		stroke.add_point(Vector2(222.-j*30,j*9.-57.),Vector2(-56.,24.),Vector2(51.,-20.))
		c.draw_polyline(stroke.get_baked_points(),color,2.2-j*.34,true)
	leaf(c,Vector2(116,-11),-.75,64,Color("588877"))
	leaf(c,Vector2(184,-12),-.25,44,Color("9aaf6f"))
	leaf(c,Vector2(49,54),-.1,78,Color("689677a0"))
	folio.diamond(c,Vector2(196,19),7,Bronze)
	folio.diamond(c,Vector2(215,26),3,Bronze)
	c.draw_set_transform(Vector2.ZERO)

func draw_page():
	var c=page
	var f=folio
	c.draw_texture_rect(f.grad,Rect2(0,0,1440,1800),false)
	f.compass(c,Vector2(717,656),435.,.22)
	c.draw_line(Vector2(40,660),Vector2(1400,660),Color("c090471c"),2.,true)
	wind(c,Vector2(82,452),1.13,false)
	wind(c,Vector2(1354,391),.85,true)
	f.sprig(c,Vector2(178,1047),-1.,Color("94643068"))
	f.sprig(c,Vector2(1262,1047),1.,Color("94643068"))
	plate(c,"book/B/Masters/aogami/aogami",Vector2(695,863),1152.)
	c.draw_rect(Rect2(0,0,1440,190),Ink)
	c.draw_rect(Rect2(0,184,1440,6),Gold)
	f.box(c,Rect2(74,49,122,85),Gold,Color("ffe4a9"),28,2)
	f.font(c,"23",135,112,61,Ink,true,true)
	f.font(c,"アオガミオオカミ",228,119,76,Paper,true)
	c.draw_line(Vector2(897,45),Vector2(897,137),Color("eec38c83"),2.,true)
	f.font(c,"ハコ舟　 生物図鑑",948,76,32,Gold,true)
	f.font(c,"風の匂いを追う森の狼",945,134,41,Paper,true)
	for i in 5:
		var colors=["f4d7a0","b2ca81","599989","315a73","20293f"]
		c.draw_circle(Vector2(1183+39*i,1011),15,Color(colors[i]),true,-1,true)
		c.draw_circle(Vector2(1183+39*i,1011),15,Color("6c532b77"),false,1.4,true)
	f.rule(c,Vector2(69,1135),523,Faint)
	f.rule(c,Vector2(848,1135),523,Faint)
	f.font(c,"8 方向",720,1151,43,Ink,true,true)
	c.draw_line(Vector2(61,1465),Vector2(1379,1465),Faint,1.,true)
	for x in [390,720,1050]:
		c.draw_line(Vector2(x,1197),Vector2(x,1730),Faint,1.,true)
		f.diamond(c,Vector2(x,1465),5.,Bronze)
	for i in 8:
		var px=225+330*(i%4)
		var py=1381+282*floori(i/4.)
		plate(c,"render/B/Masters/aogami/aogami_"+Book.CODE[i],Vector2(px-3,py),268.)
		f.font(c,Book.SIGN[i],px-139,py-161,26,Bronze)
		f.font(c,Book.JP[i]+"  "+Book.CODE[i],px-108,py-161,24,Ink)
	f.rule(c,Vector2(66,1758),1308,Faint)
	c.draw_rect(Rect2(0,1789,1440,11),Ink)

func go():
	art=SubViewport.new()
	art.size=Vector2i(1440,1800)
	art.disable_3d=true
	art.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	root.add_child(art)
	page=Node2D.new()
	art.add_child(page)
	page.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	page.draw.connect(draw_page)
	page.queue_redraw()
	await process_frame
	await RenderingServer.frame_post_draw
	await process_frame
	await RenderingServer.frame_post_draw
	var img=art.get_texture().get_image()
	print(img.get_size())
	if img.save_png(dest+"/Fieldbook.png")!=OK or img.save_jpg(dest+"/Fieldbook.jpg",.96)!=OK:
		quit(1)
		return
	quit()

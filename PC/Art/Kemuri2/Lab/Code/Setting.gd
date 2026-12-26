extends Node2D
## Static room art is redrawn only on a view change.
const GROVE=preload("res://Art/grove.webp")
const JADE=preload("res://Art/Jade.webp")
const FIELD=Rect2(0,0,1280,720)
var host
var parchment
var plum
var plates={}

func wash(c0:String,c1:String)->GradientTexture2D:
	var noise=Gradient.new()
	noise.colors=PackedColorArray([Color(c0),Color(c1)])
	var tx=GradientTexture2D.new()
	tx.gradient=noise
	tx.fill_from=Vector2(.44,.43)
	tx.fill_to=Vector2(1.03,1.06)
	tx.fill=GradientTexture2D.FILL_RADIAL
	tx.width=640
	tx.height=360
	tx.use_hdr=false
	return tx

func _ready():
	parchment=wash("fff1d0","f5dbad")
	plum=wash("42203f","1d1026")

func plate(p:Vector2,r:float,dark:bool,strong:bool=false):
	var shade=Color("ffcb80") if dark else Color("924a34")
	var line=Color(shade,.18 if strong else .12)
	var secondary=Color(shade,.12 if strong else .081)
	for s in [1.0,.966,.815]:draw_arc(p,r*s,0,TAU,160,secondary if s==.815 else line,1.,true)
	for i in 64:
		var angle=TAU*i/64.
		var axis=Vector2.from_angle(angle)
		var length=.89 if i%8==0 else (.93 if i%4==0 else .952)
		draw_line(p+axis*(r*length),p+axis*(r*.966),line if i%4==0 else secondary,1,true)
		if i%16==0:
			draw_circle(p+axis*r,3.,line,true,-1,true)
			draw_line(p+axis*(r+4),p+axis*(r+17),line,1,true)
		elif i%8==0:draw_circle(p+axis*(r*.868),1.9,secondary,true,-1,true)

func divider(x:float,first:=91.,end:=558.):
	var c=Color("a96543",.27) if host.mood==0 else Color("f4bc89",.23)
	draw_line(Vector2(x,first),Vector2(x,end),c)
	for y in [first-6,end+6]:
		draw_colored_polygon(PackedVector2Array([Vector2(x,y-3),Vector2(x+2.5,y),Vector2(x,y+3),Vector2(x-2.5,y)]),c)

func pane(pos:Vector2,span:Vector2,inner:bool):
	var b=StyleBoxFlat.new()
	b.set_corner_radius_all(12)
	b.bg_color=Color("fce5bf",.24) if host.mood==0 else Color("643758",.13)
	b.set_border_width_all(1)
	b.border_color=Color("985c35",.27) if host.mood==0 else Color("ecc48b",.15)
	if inner:
		b.bg_color=Color("251725")
		b.border_color=Color("9c6548")
	draw_style_box(b,Rect2(pos,span))

func _draw():
	if not host:return
	var texture=GROVE if host.variant==0 else JADE
	var dark:bool=host.mood==1
	if host.stage in [host.F,host.M]:
		draw_texture_rect(texture,FIELD,false)
		return
	draw_texture_rect(plum if dark else parchment,FIELD,false)
	match host.stage:
		host.V:
			for i in 3:plate(Vector2(216+424*i,317),166,dark,i==host.style)
			divider(427,105,536)
			divider(852,105,536)
		host.Z:
			plate(Vector2(344,323),239,dark,true)
			divider(695,112,536)
			pane(Vector2(730,141),Vector2(495,228),true)
			var zoom:=.5 if host.zoom_out else 1.
			var sz=Vector2(489,222)
			var ratio=texture.get_width()/1280.
			var size=sz*ratio/zoom
			var src=Rect2(Vector2(645,409 if host.variant==0 else 351)*ratio-size*.5,size)
			draw_texture_rect_region(texture,Rect2(Vector2(733,144),sz),src)
		host.G:
			for i in 8:
				plate(Vector2(160+320*(i%4),201+254*floorf(i/4.)),91,dark)
			for x in [320,640,960]:divider(x,86,554)
			draw_line(Vector2(28,321),Vector2(1252,321),Color("f5b880",.15) if dark else Color("aa6941",.25))
		host.L:
			for i in 6:
				var pos=Vector2(21+422*(i%3),79+floorf(i/3.)*251)
				pane(pos,Vector2(393,234),false)
				plate(pos+Vector2(196,124),86,dark)

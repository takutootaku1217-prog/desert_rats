extends Control
## Shared drawing, hit areas and type. Coordinates are always in a 1280 x 720
## design space. The same exact rects draw and receive input on desktop/touch.
const BOOK=preload("res://minamo/ui/Serif.otf")
const GOTHIC=preload("res://minamo/ui/Sans.otf")
const INK=Color("33201a")
const TEA=Color("714630")
const FAINT=Color("8e633b")
const SEA=Color("16464a")
const INLET=Color("102c34")
const DEEP=Color("0d232a")
const MOSS=Color("286c59")
const ROUGE=Color("a33120")
const OCHRE=Color("b77839")
const BRASS=Color("d49548")
const HONEY=Color("ffd586")
const SUN=Color("ffb538")
const PEARL=Color("fff3ce")
const LIGHT=Color("ffffef")
const PAPER=Color("f6dfab")
const THIN=Color("d6b77b")
const VELVET=Color("552825")
const FOAM=Color("9ce3ca")
const MUTED=Color("afc2b6")
const RED=Color("ff9f7c")
const PINE=Color("1e665e")
const ICON_FILE="res://minamo/ui/svg/"
const GOODS="res://minamo/art/items/"
var keys:Array=[]
var focus_id:String=""
var down_id:String=""
var mouse_point=Vector2(-100,-100)
var trays={}
var images={}
var fontcache={}
var tooltips={}
var frame_hints:=[]
var problems:Dictionary={}
var diagnostics:=false
var outside=""
var hand_cursor:=false
var kb:=false
var kb_id:=""
var page_id:=""
var tall:=false
var zone:=Transform2D.IDENTITY
func slot(x:=0.,y:=0.,ratio:=1.):
	zone=Transform2D(0.,Vector2.ONE*ratio,0.,Vector2(x,y))
	draw_set_transform_matrix(zone)
func pic(path:String)->Texture2D:
	if not images.has(path):
		var raw:Texture2D=load(path)
		# In the original first-town atlas a constant matte is the colour key.
		# Decode only the 48px swatches with that known palette at runtime.
		if path.begins_with(GOODS) and raw.get_width()==48:
			var data=raw.get_image()
			var key=data.get_pixel(0,0).to_html()
			if key in ["252c37ff","30342eff"]:
				data.convert(Image.FORMAT_RGBA8)
				var base=data.get_pixel(0,0)
				for y in data.get_height():
					for x in data.get_width():
						if data.get_pixel(x,y)==base:data.set_pixel(x,y,Color(0,0,0,0))
				data.fix_alpha_edges()
				raw=ImageTexture.create_from_image(data)
		images[path]=raw
	return images[path]
func img(logo:String,at:Vector2,w:float,tint:=Color.WHITE):
	var path=logo.trim_prefix("@")
	if logo.begins_with("@"):path=GOODS+path+".png"
	elif not logo.begins_with("res:"):path=ICON_FILE+logo+".svg"
	draw_texture_rect(pic(path),Rect2((at-Vector2.ONE*(w*.5)).round(),Vector2(w,w)),false,tint)
func area(x:float,y:float,w:float,h:float):
	return Rect2(x,y,w,h)
func pill(r:Rect2,paint:Color,stroke:=Color.TRANSPARENT,edge:=0,radius:=6,shade:=0):
	var k=str(paint.to_rgba32())+"."+str(stroke.to_rgba32())+"."+str(edge)+"."+str(radius)+"."+str(shade)
	if not trays.has(k):
		var s=StyleBoxFlat.new()
		s.bg_color=paint
		# Trim has no centre. Avoid blending large transparent rectangles.
		s.draw_center=paint.a>0. or shade>0
		s.border_color=stroke
		s.set_border_width_all(edge)
		s.set_corner_radius_all(radius)
		s.corner_detail=5
		s.anti_aliasing=radius>=3
		if shade>0:
			s.shadow_offset=Vector2(0,2)
			s.shadow_color=Color(.08,.025,.037,.52)
			s.shadow_size=shade
		trays[k]=s
	draw_style_box(trays[k],r)
func swatch(c:Color,a:float)->Color:return Color(c,a)
func tw(txt:String,pt:int,face:Font=GOTHIC):
	if not fontcache.has(pt):fontcache[pt]={}
	var bucket:Dictionary=fontcache[pt]
	var name=txt+("@" if face==BOOK else "")
	if bucket.size()>1024:bucket.clear()
	if not bucket.has(name):bucket[name]=face.get_string_size(txt,HORIZONTAL_ALIGNMENT_LEFT,-1,pt).x
	return bucket[name]
func tx(txt:String,r:Rect2,pt:int,col:=INK,align:=0,face:Font=GOTHIC,shadow:=false):
	if txt.is_empty():return
	var n=pt
	var width=tw(txt,n,face)
	while width>r.size.x+1 and n>12:
		n-=1
		width=tw(txt,n,face)
	var x=r.get_center().x-width*.5 if align==0 else (r.position.x if align<0 else r.end.x-width)
	var y=r.get_center().y+(face.get_ascent(n)-face.get_descent(n))*.5-.6
	var p=Vector2(roundf(x),roundf(y))
	if diagnostics:
		var real_box=zone*Rect2(x,r.position.y,width,r.size.y)
		var screen=Vector2(640.,1280.) if tall else Vector2(1280.,720.)
		if n<pt-2 or width>r.size.x+1 or real_box.position.x<-.5 or real_box.position.y<-.5 or real_box.end.x>screen.x+1. or real_box.end.y>screen.y+.5:
			var warn="%s %sp→%sp %s %s"%[page_id,pt,n,str(r),txt]
			if not problems.has(warn):problems[warn]=true;print("TYPE ",warn)
	if shadow:draw_string(face,p+Vector2(0,2),txt,HORIZONTAL_ALIGNMENT_LEFT,-1,n,Color(.1,.02,.02,.7))
	draw_string(face,p,txt,HORIZONTAL_ALIGNMENT_LEFT,-1,n,col)
func textlines(txt:String,w:float,pt:int,f:Font=GOTHIC):
	var lines=[]
	for part in txt.split("\n"):
		var t=""
		for ch in part:
			if not t.is_empty() and tw(t+ch,pt,f)>w:
				lines.append(t);t=""
			t+=ch
		lines.append(t)
	return lines
func para(txt:String,r:Rect2,n:=19,col:=INK,align:=-1,max_rows:=2,h:=27,f:Font=GOTHIC):
	var lines=textlines(txt,r.size.x,n,f)
	while lines.size()>max_rows and n>14:
		n-=1
		lines=textlines(txt,r.size.x,n,f)
	if diagnostics and lines.size()>max_rows:
		var prb=page_id+" "+str(r)+" "+txt
		if not problems.has(prb):problems[prb]=true;print("LINES ",prb)
	var y=r.get_center().y-lines.size()*h*.5
	for line in lines:
		tx(line,Rect2(r.position.x,y,r.size.x,h),n,col,align,f)
		y+=h
func blip(id:String,r:Rect2,tip:="",points:=PackedVector2Array(),tabstop:=true):
	if id.is_empty():return
	if tall and zone!=Transform2D.IDENTITY:
		r=zone*r
		if not points.is_empty():points=zone*points
	keys.append({"id":id,"rect":r,"shape":points,"tab":tabstop})
	if not tip.is_empty():tooltips[id]=tip
func polygon(id:String,vertices:Array):
	var p=PackedVector2Array()
	for i in range(0,vertices.size(),2):p.append(Vector2(vertices[i],vertices[i+1]))
	var r=Rect2(p[0],Vector2.ZERO)
	for pt in p:r=r.expand(pt)
	blip(id,r,"",p,false)
func which(at:Vector2):
	for i in range(keys.size()-1,-1,-1):
		var e=keys[i]
		if e.rect.has_point(at) and (e.shape.size()==0 or Geometry2D.is_point_in_polygon(at,e.shape)):return e.id
	return outside
func over(id:String)->bool:return not id.is_empty() and (id==down_id or (id==kb_id if kb else id==focus_id))
func dot(x:float,y:float,d:float,col:Color):
	draw_circle(Vector2(x,y),d,col,true,-1,true)
func jewel(x:float,y:float,d:float,col:Color):
	draw_colored_polygon(PackedVector2Array([Vector2(x,y-d),Vector2(x+d,y),Vector2(x,y+d),Vector2(x-d,y)]),col)
func starline(x1:float,x2:float,y:float,col:Color,diam:=4.):
	var cx=(x1+x2)*.5
	draw_line(Vector2(x1,y),Vector2(cx-9,y),col,1.)
	draw_line(Vector2(cx+9,y),Vector2(x2,y),col,1.)
	jewel(cx,y,diam,col)
func decorative(r:Rect2,c:Color):
	for x in [r.position.x+10,r.end.x-10]:
		for y in [r.position.y+10,r.end.y-10]:
			dot(x,y,3.,Color("65361f"));dot(x,y-.7,2.35,c)
			dot(x-.5,y-1.,.94,PEARL)
func board(r:Rect2,base:=INLET,trim:=BRASS,rr:=10,screws:=false):
	pill(r,base,INK,2,rr,4)
	pill(r.grow(-2),Color.TRANSPARENT,trim,2,maxi(1,rr-2))
	pill(r.grow(-5),Color.TRANSPARENT,swatch(trim,.55),1,maxi(1,rr-4))
	if screws:decorative(r,trim)
func paper(r:Rect2):
	pill(r,PAPER,INK,3,13,7)
	pill(r.grow(-3),Color.TRANSPARENT,OCHRE,3,10)
	pill(r.grow(-8),Color.TRANSPARENT,THIN,1,6)
	decorative(r.grow(-3),BRASS)
func arrow(p:Vector2,face:float,c:Color,width:=2.8,h:=8.):
	var a=p+Vector2(-face*h*.4,-h)
	var b=p+Vector2(face*h*.48,0.)
	var d=p+Vector2(-face*h*.4,h)
	draw_polyline([a,b,d],c,width,true)
func button(id:String,title:String,r:Rect2,tone:="dark",icon:="",n:=20,tip:=""):
	var hot=over(id)
	var fill:Color=SEA
	var trim:Color=BRASS
	var ink:Color=PEARL
	match tone:
		"dark":fill=INLET
		"sea":fill=PINE;ink=LIGHT;trim=HONEY
		"rust":fill=Color("913d28");ink=LIGHT
		"gold":fill=Color("e89831");ink=Color("381d16");trim=Color("ffdf8f")
		"paper":fill=PEARL;ink=TEA;trim=OCHRE
		"light":fill=Color("f1d39b");ink=INK;trim=Color("ae773d")
		"disabled":fill=Color("655849");ink=Color("f4e6c8");trim=Color("aa8e66")
	if hot:
		fill=fill.lightened(.105) if down_id!=id else fill.darkened(.13)
		trim=LIGHT
	pill(r,INK,INK,1,8,2)
	var t=r.grow(-1.5)
	if down_id==id and id!="":t.position.y+=1.25
	pill(t,fill,trim,2,7)
	draw_line(Vector2(t.position.x+7,t.position.y+4),Vector2(t.end.x-7,t.position.y+4),swatch(LIGHT,.4 if tone=="gold" else .15),1.)
	if hot and kb:pill(t.grow(3.),Color.TRANSPARENT,LIGHT,2,8)
	if icon=="":
		if title=="<" or title==">":arrow(t.get_center(),-1. if title=="<" else 1.,ink)
		else:tx(title,t.grow(-5),n,ink,0)
	else:
		var iw=minf(t.size.y-9.,n*1.62)
		if title=="":img(icon,t.get_center(),iw+2)
		else:
			var twidth=minf(tw(title,n),t.size.x-iw-16)
			var span=iw+6+twidth
			var x=t.get_center().x-span*.5
			img(icon,Vector2(x+iw*.5,t.get_center().y),iw)
			tx(title,Rect2(x+iw+6,t.position.y,twidth,t.size.y),n,ink,0)
	blip(id,r,tip)
func gauge(r:Rect2,fraction:float,ink:Color):
	pill(r,Color("3b2924"),Color("b48041"),1,4)
	if fraction>.001:
		var inner=r.grow(-2)
		inner.size.x=maxf(4,inner.size.x*clampf(fraction,0.,1.))
		pill(inner,ink,Color.TRANSPARENT,0,3)
		var light=inner.grow(-1)
		light.size.y=minf(3,light.size.y*.38)
		draw_rect(light,swatch(LIGHT,.36))
func shade_all(amount:=.67):
	draw_rect(Rect2(0,0,640,1280) if tall else Rect2(0,0,1280,720),Color(.036,.069,.083,amount))
func clear_hits():
	keys.clear()
	tooltips.clear()
	outside=""
func frame():
	clear_hits()
	frame_hints.clear()
	if fontcache.size()>40:fontcache.clear()

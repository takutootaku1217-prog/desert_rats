extends RefCounted
## Optional small hand-animated details over the static interior paintings.
## Resting faces are unmodified. Only the eyelids, reflections and individual
## lantern/antenna light strokes are drawn. All coordinates are in the 720p view.
var pen:CanvasItem
var clock:float
var quiet=Color("241a18")

func blink(period:float,offset:float,duration:=.195)->float:
	var a=absf(fposmod(clock-offset+period*.5,period)-period*.5)
	return 1.-smoothstep(.12*duration,.5*duration,a)

func eyelid(x,y,rx,ry,closure,skin,curve=1.,ink=Color("21130e")):
	if closure<=0.:return
	pen.draw_set_transform(Vector2(x,y),0.,Vector2(1.,ry/rx))
	pen.draw_circle(Vector2.ZERO,rx+1.,skin,true,-1,true)
	var h=1.-.86*closure
	pen.draw_set_transform(Vector2(x,y),0.,Vector2(1.,(ry/rx)*h))
	pen.draw_circle(Vector2.ZERO,rx,ink,true,-1,true)
	pen.draw_set_transform(Vector2.ZERO)
	if closure>.54:
		var w=rx+1.2
		pen.draw_polyline(PackedVector2Array([Vector2(x-w,y-curve),Vector2(x-w*.5,y+.08),Vector2(x+w*.5,y+.25),Vector2(x+w,y-curve)]),ink,1.6,true)
	elif closure<.38:
		pen.draw_circle(Vector2(x-rx*.28,y-ry*h*.36),.78,Color(.98,.96,.75,.63-.99*closure),true,-1,true)

func visor(x,y,r,b,edge,col,roll=0.):
	if b<=0:return
	pen.draw_set_transform(Vector2(x,y),roll)
	pen.draw_rect(Rect2(-r.x-1.7,-r.y-1.3,2.*r.x+3.4,r.y*2.+2.6),edge)
	var k=1.-.86*b
	pen.draw_line(Vector2(-r.x,0),Vector2(r.x,0),col,r.y*2.*k,true)
	pen.draw_line(Vector2(1.-r.x,-r.y*k*.39),Vector2(1.6-r.x,-r.y*k*.39),Color(1.,1.,.9,.65),2.*k,true)
	pen.draw_set_transform(Vector2.ZERO)

func flash(x,y,w,period,offset,color=Color("fff9d1")):
	var b=fposmod(clock-offset,period)
	if b>.8:return
	var k=sin(b/.8*PI)
	var size=w*k*k*k
	if size<.38:return
	var pos=Vector2(x,y)
	var u=Vector2(.84,.20)*size
	var v=Vector2(-.35,1.)*size
	var c=Color(color,k*.86)
	pen.draw_colored_polygon(PackedVector2Array([pos-u,pos-.15*(u+v),pos-v,pos+.13*(u-v),pos+u,pos+.2*(u+v),pos+v,pos+.18*(v-u)]),c)

func draw(where:String,t:float,canvas:CanvasItem):
	pen=canvas;clock=t
	match where:
		"inn":
			var b=blink(4.73,2.08)
			visor(430,363,Vector2(4.,5.),b,Color("181215"),Color("fff6ea"))
			visor(469,360,Vector2(3.7,4.6),b,Color("181215"),Color("fff6ea"))
			var h=blink(5.88,3.1)
			visor(188,461,Vector2(4.,7.),h,Color("211722"),Color("bfeeff"),-.07)
			visor(217,460,Vector2(3.2,6.8),h,Color("211722"),Color("bfeeff"),-.07)
			flash(531,386,7.25,5.7,1.5)
			flash(449,497,6.,6.85,3.17)
		"market":
			flash(504,336,10.,3.71,1.2)
			flash(354,248,8.,4.55,2.8)
			flash(277,404,7.,6.84,3.55)
			flash(721,279,6.,8.18,2.05)
		"garage":
			var b=blink(4.38,2.08,.172)
			eyelid(376.,465.,4.35,4.65,b,Color("df8656"))
			eyelid(426.6,467.,4.6,5.1,b,Color("df885d"))
			flash(169,478,9.,4.2,.41,Color("ffe3b3"))
			flash(221,458,7.,4.2,.54)
			flash(384,420,5.4,8.,2.1)
			flash(316,442,6.,5.33,2.8)
		"mill":
			var b=blink(4.09,2.08,.225)
			eyelid(384.5,390.5,5.7,6.5,b,Color("53c2c0"))
			eyelid(428.,380.9,5.,6.35,b,Color("60c5bf"))
			var p=blink(6.83,4.02)
			visor(210.5,459.,Vector2(3.95,7.),p,Color("372221"),Color("ffce15"),-.06)
			visor(236.4,452.4,Vector2(3.9,7.),p,Color("352121"),Color("ffce15"),-.06)
			flash(333,505,6.,3.83,2.5,Color("d9ffff"))
			flash(160,372,7.,2.08,.08)
		"glass":
			var b=blink(5.81,2.08,.242)
			eyelid(350.,364.3,4.55,4.55,b,Color("97af59"))
			eyelid(410.,361.,4.9,4.8,b,Color("98af51"))
			var p=blink(5.37,3.81)
			visor(215.,488.,Vector2(3.86,7.6),p,Color("392122"),Color("11eee6"),-.12)
			visor(240.,481.,Vector2(3.87,7.5),p,Color("362021"),Color("11eee6"),-.12)
			flash(130,353,8.,4.74,.42)
			flash(391,317,5.,7.32,3.3)
		"cabin":
			var b=blink(4.96,2.08,.19)
			if b>0.:
				# Preserve the slant of each glowing rectangle and its darker rim.
				hood(Vector2(349,379),Vector2(9,-3.),Vector2(-1.,12.8),b)
				hood(Vector2(400.2,360.),Vector2(5.8,-2.86),Vector2(-.45,12.4),b)
			flash(332,391,5.,5.33,.22)
			flash(552,396,7.,6.08,3.02)
			flash(599,412,6.,6.08,3.11)
			flash(414,535,5.,4.41,2.5)

func hood(o:Vector2,h:Vector2,v:Vector2,b:float):
	var u=h*1.23
	var w=v*1.11
	pen.draw_colored_polygon(PackedVector2Array([o-u-w,o+u-w,o+u+w,o-u+w]),Color("362022"))
	w=v*(1.-.88*b)
	pen.draw_colored_polygon(PackedVector2Array([o-h-w,o+h-w,o+h+w,o-h+w]),Color("ffdc16"))
	var z=o-h*.51-w*.5
	if b<.72:pen.draw_circle(z,1.38,Color("fff6ad"),true,-1,true)

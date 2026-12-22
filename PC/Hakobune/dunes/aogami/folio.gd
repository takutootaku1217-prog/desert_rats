extends RefCounted
## 1280 x 720. Buttons, compass, print borders and type are drawn by Godot.
const Book=preload("book.gd")
const Sans=preload("Sans.otf")
const Title=preload("Serif.otf")
const GROUNDS=[preload("res://dunes/field/Valley.png"),preload("res://dunes/field/Jade.webp"),preload("res://dunes/field/grove.webp")]
const MAPS=["草地","翡翠の谷","巨樹の森床"]
const NAMES=["基本姿勢","待機","歩行","匂いを追う","全周"]
const FG=Color("142f37")
const DEEP=Color("102830")
const TURQ=Color("176466")
const BLUE=Color("39726d")
const RUST=Color("9a4a27")
const CREAM=Color("fff3d4")
const PALE=Color("b8d9d5")
const GOLD=Color("ffcd78")
const STROKE=Color("a6783f6b")
const SUNK=Color("a165324b")
const LIGHT=Color("fff5d991")
const PREVIEW=Rect2(739,147,480,190)
const PATHS=["close","grid","field","turn"]
const ACT=["pose","idle","walk","scent"]
const ICONS=["Z","G","F","R"]
const LABELS=["拡大","8方向","野外","全周"]
const HOTS=["P","Q","W","E"]
var grad=GradientTexture2D.new()
var skin={}
var boxes={}
const TOOL=[
	["play","Space","停止",24,145],["prev",",","戻る",177,91],["next",".","送る",276,91],
	["slow","T","低速",383,104],["shade","S","影",495,84],["dust","D","砂",587,84]
]
func _init():
	var g=Gradient.new()
	g.offsets=PackedFloat32Array([0,.6,1.0])
	g.colors=PackedColorArray([Color("fff5d8"),Color("f8e7c5"),Color("efcf9e")])
	grad.gradient=g
	grad.width=740
	grad.height=368
	grad.fill=GradientTexture2D.FILL_RADIAL
	grad.fill_from=Vector2(.43,.45)
	grad.fill_to=Vector2(1.06,1.26)

func area(i:int)->Rect2:
	return Rect2(21+(i%4)*310,80+floori(i/4.)*244,308,241)

func _define(id:String,r:Rect2):
	boxes[id]=r
	return r

func pick(p:Vector2,room):
	if room.clean:return "clean"
	for k in boxes:
		if boxes[k].has_point(p):return k
	if p.y>70 and p.y<578:
		if room.where==1:
			for j in 8:
				if area(j).has_point(p):return "cell"+str(j)
		if room.where==0 and PREVIEW.has_point(p):return "field"
		if room.where==0 and p.x>693:return ""
		return "drag"
	return ""

func box(c,r:Rect2,tint:Color,line=Color.TRANSPARENT,radius=6,w=1):
	var k=[tint,line,radius,w]
	if not skin.has(k):
		var b=StyleBoxFlat.new()
		b.bg_color=tint
		b.border_color=line
		b.set_border_width_all(w)
		b.set_corner_radius_all(radius)
		skin[k]=b
	c.draw_style_box(skin[k],r)

func font(c,s:String,x:float,y:float,n:int,col:Color,serif=false,center=false):
	var f=Title if serif else Sans
	if center:x-=roundf(f.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,n).x*.5)
	c.draw_string(f,Vector2(roundf(x),roundf(y)),s,HORIZONTAL_ALIGNMENT_LEFT,-1,n,col)

func diamond(c,p:Vector2,r:float,col:Color):
	c.draw_colored_polygon(PackedVector2Array([p+Vector2(-r,0),p+Vector2(0,-r),p+Vector2(r,0),p+Vector2(0,r)]),col)

func rule(c,p:Vector2,length:float,col:Color):
	c.draw_line(p+Vector2(9,0),p+Vector2(length-9,0),col,1.,true)
	for at in [p,p+Vector2(length,0)]:diamond(c,at,3.4,col)

func compass(c,p:Vector2,r:float,opacity:float,facing=-1.):
	var tone=Color(.64,.403,.177,opacity)
	for a in [r,r-6,r-27]:c.draw_arc(p,a,0,TAU,176,tone,1.25,true)
	for j in 96:
		var v=Vector2.UP.rotated(j*TAU/96.)
		var major=j%12==0
		c.draw_line(p+v*(r-8),p+v*(r-(26 if major else (20 if j%3==0 else 13))),tone,2. if major else 1.,true)
		if major:
			var d=j/12
			diamond(c,p+v*(r-32),4.,tone)
			if facing<0.:continue
			font(c,Book.CODE[d],p.x+v.x*(r+20),p.y+v.y*(r+20)+6,16,TURQ if int(floorf((facing+22.5)/45.))%8==d else FG,false,true)
	if facing>=0.:
		var v=Vector2.UP.rotated(deg_to_rad(facing))
		var h=v.orthogonal()
		c.draw_colored_polygon(PackedVector2Array([p+v*(r-23),p+h*9,p-v*16,p-h*9]),TURQ)
		c.draw_colored_polygon(PackedVector2Array([p-v*(r-23),p+h*9,p+v*16,p-h*9]),RUST)
		c.draw_circle(p,8.,FG,true,-1,true)
		c.draw_circle(p,4.,GOLD,true,-1,true)

func sprig(c,p:Vector2,sgn=1.,tint=Color("ae80373c")):
	# A small hand-shaped laurel on the plate.
	var x=Vector2(sgn,0)
	var y=Vector2.DOWN
	var before=p
	for i in 6:
		var at=p+x*i*11-y*(i*i*1.05)
		c.draw_line(before,at,tint,1.8,true)
		if i>0:
			var axis=(at-before).normalized()
			for v in [-1.,1.]:
				var leaf=axis.rotated(sgn*v*.87)
				c.draw_colored_polygon(PackedVector2Array([at,at+leaf*7+leaf.orthogonal()*3,at+leaf*(18-i*.9),at+leaf*8-leaf.orthogonal()*3]),tint)
		before=at

func paper(c,room):
	if room.where==2:
		c.draw_texture_rect(GROUNDS[room.terrain],Rect2(0,0,1280,720),false)
		return
	c.draw_texture_rect(grad,Rect2(0,0,1280,720),false)
	match room.where:
		0:
			compass(c,Vector2(360,326),234.,.155)
			rule(c,Vector2(43,326),633,Color("a877351f"))
			c.draw_line(Vector2(689,112),Vector2(689,539),STROKE,1.,true)
			for pt in [Vector2(689,104),Vector2(689,547)]:diamond(c,pt,4.5,STROKE)
			var f=PREVIEW
			box(c,f.grow(5),FG,Color("916241"),6,2)
			var tex=GROUNDS[room.terrain]
			var u=tex.get_size()/Vector2(1280,720)
			var anchor:Vector2=room.TRAILS[room.terrain]
			var source=Rect2((anchor-Vector2(240,122)).clamp(Vector2.ZERO,Vector2(1280,720)-f.size),f.size)
			c.draw_texture_rect_region(tex,f,Rect2(source.position*u,source.size*u))
			rule(c,Vector2(739,430),477,STROKE)
		1:
			for x in [330,640,950]:
				c.draw_line(Vector2(x,90),Vector2(x,557),STROKE,1.,true)
			c.draw_line(Vector2(26,323),Vector2(1255,323),STROKE,1.,true)
			for x in [330,640,950]:diamond(c,Vector2(x,323),4.,Color("ac7548"))
		3:
			compass(c,Vector2(640,326),238.,.18)
			for x in [210,1070]:
				rule(c,Vector2(x-96,184),192,STROKE)
				rule(c,Vector2(x-96,483),192,STROKE)
			sprig(c,Vector2(202,448),-1.)
			sprig(c,Vector2(218,448))

func keycap(c,r:Rect2,key:String,selected:bool):
	box(c,r,Color("e7a753") if selected else Color("102a31"),Color("e5a14e") if selected else Color("526f75"),4)
	font(c,key,r.get_center().x,r.get_center().y+5.5,15,DEEP if selected else GOLD,false,true)

func btn(c,room,id:String,r:Rect2,cap:String,title:String,on=false,px=18):
	_define(id,r)
	var hot=room.hover==id
	var col=DEEP if on else CREAM
	box(c,r,GOLD if on else (Color("345d63") if hot else Color("20434a")),Color("ffdf99") if on or hot else Color("49656b"),6,1)
	var center=r.get_center()
	if cap!="":
		var n=51 if cap=="Space" else 24
		keycap(c,Rect2(r.position.x+8,center.y-12,n,24),cap,on)
		center.x+=n*.5+5.
	font(c,title,center.x,center.y+float(px)*.36,px,col,false,true)

func top(c,room):
	c.draw_rect(Rect2(0,0,1280,71),DEEP)
	c.draw_rect(Rect2(0,69,1280,2),Color("bd874c"))
	box(c,Rect2(25,16,51,36),GOLD,Color("ffdf97"),12)
	font(c,"23",50,42,23,DEEP,true,true)
	font(c,"アオガミオオカミ",92,45,30,CREAM,true)
	c.draw_line(Vector2(354,20),Vector2(354,50),Color("668889"),1.)
	font(c,"ハコ舟　生物図鑑",378,42,18,PALE,true)
	for i in 4:
		btn(c,room,PATHS[i],Rect2(603+137*i,13,128,43),ICONS[i],LABELS[i],room.where==i)
	btn(c,room,"clean",Rect2(1155,13,101,43),"H","隠す",false,17)

func close_info(c,room):
	var d=room.direction
	font(c,"風の匂いを追う森の狼",736,120,28,FG,true)
	btn(c,room,"map",Rect2(1042,88,181,42),"M",MAPS[room.terrain],false,17)
	box(c,Rect2(750,158,79,28),Color("102b32dc"),Color("bad2ba66"),4)
	font(c,"等倍  1×",789,178,15,CREAM,false,true)
	if room.hover=="field":box(c,PREVIEW.grow(3),Color.TRANSPARENT,GOLD,6,3)
	font(c,"拡大",53,119,17,BLUE)
	font(c,Book.JP[d]+"  "+Book.CODE[d],53,152,24,FG,true)
	font(c,"左右にドラッグで回転",46,550,15,Color("775636"))
	font(c,"野外の大きさ",736,383,20,TURQ)
	font(c,"1コマ   164 × 164 px",1016,383,18,FG)
	font(c,"上の景色を選ぶと、野外で観察できます。",736,413,16,Color("705234"))
	var lines=[
		["輪郭", "青緑のたてがみは、首から背へ三段に重なる。","尾の先には淡い月色の毛が残る。"],
		["待機", "耳を片方ずつ動かし、周りの音を拾う。","息をするたび、首もとの毛が上下する。"],
		["歩行", "鼻先を低く保ち、足音を忍ばせて進む。","野外では、足の運びに合わせて前進する。"],
		["匂いを追う", "風上に耳を向け、片方の前足をそっと上げる。","鼻を二度ひくつかせると、尾まで風が抜ける。"]
	][room.clip]
	font(c,lines[0],736,469,22,TURQ,true)
	font(c,lines[1],736,506,19,FG)
	font(c,lines[2],736,539,19,FG)

func grid_info(c,room):
	for j in 8:
		var r=area(j)
		var focus=room.direction==j
		if room.hover=="cell"+str(j):box(c,r.grow(-3),Color.TRANSPARENT,Color("538777"),7,2)
		var p=r.position+Vector2(12.,13.)
		var col=TURQ if focus else Color("664427")
		font(c,Book.SIGN[j],p.x,p.y+18,19,col)
		font(c,Book.JP[j]+"  "+Book.CODE[j],p.x+27,p.y+18,17,col)
		if focus:
			c.draw_line(p+Vector2(0,26),p+Vector2(70,26),TURQ,2.,true)

func tour_info(c,room):
	var degree=room.frame*3.75
	var d=floori((room.frame+6)/12.)%8
	compass(c,Vector2(1070,328),90.,.61,degree)
	font(c,"全周観察",210,248,22,TURQ,true,true)
	font(c,"%06.2f°"%degree,210,323,44,FG,true,true)
	font(c,Book.JP[d]+"    /    "+Book.CODE[d],210,372,23,RUST,false,true)
	font(c,"ドラッグで角度を調整",1070,526,16,FG,false,true)
	font(c,"96コマ   /   4秒",210,526,16,FG,false,true)

func bottom(c,room):
	c.draw_rect(Rect2(0,578,1280,142),DEEP)
	c.draw_rect(Rect2(0,578,1280,2),Color("ba894d"))
	for m in 4:
		var left=[24,163,271,379][m]
		btn(c,room,ACT[m],Rect2(left,594,[131,100,100,167][m],43),HOTS[m],NAMES[m],room.method()==m,17)
	var d=room.shots[0].d if room.where in [2,3] else room.direction
	for j in 8:
		btn(c,room,"dir"+str(j),Rect2(567+87*j,594,80,43),"",Book.SIGN[j]+" "+Book.JP[j],j==d,16)
	for data in TOOL:
		var id=data[0]
		var text=data[2]
		var on=false
		match id:
			"play":
				on=room.frozen or room.method()==0
				text="再生" if on else "停止"
			"slow":on=room.slow
			"shade":on=room.shade
			"dust":on=room.dust
		btn(c,room,id,Rect2(data[3],655,data[4],43),data[1],text,on,17)
	if room.where==2:btn(c,room,"map",Rect2(694,655,175,43),"M",MAPS[room.terrain],false,17)
	elif room.where==1:btn(c,room,"scale",Rect2(694,655,175,43),"","等倍  1×" if not room.native_grid else "拡大に戻す",room.native_grid,17)
	elif room.where==3:font(c,"1 秒に 24 コマ",711,682,17,PALE)
	else:font(c,"方位キー   1 ～ 8",708,682,17,PALE)
	var m=room.method()
	var n=Book.CELL_COUNT[m]
	var f=room.frame
	var at=Vector2(896,678)
	var z=242.
	c.draw_line(at,at+Vector2(z,0),Color("39565a"),4.)
	var fill=at+Vector2(z*float(f)/maxf(1,n-1),0)
	c.draw_line(at,fill,GOLD,4.)
	diamond(c,fill,6.,GOLD)
	font(c,"%02d / %02d"%[f+1,n] if room.shots[0].m==m else "転回",1201,685,18,CREAM,false,true)

func fore(c,room):
	boxes.clear()
	if room.clean:
		if room.where==1:grid_info(c,room)
		if room.where==0:
			font(c,"アオガミオオカミ",739,411,32,FG,true)
			font(c,"風の匂いを追う森の狼",739,479,22,TURQ,true)
			font(c,Book.JP[room.direction]+"  /  "+Book.CODE[room.direction],739,517,19,RUST)
		return
	match room.where:
		0:close_info(c,room)
		1:grid_info(c,room)
		3:tour_info(c,room)
	top(c,room)
	bottom(c,room)
	if not room.book.errors.is_empty():
		box(c,Rect2(162,270,956,130),FG,GOLD)
		font(c,"素材を開けませんでした。フォルダーをすべて展開してください。",640,326,22,CREAM,false,true)
		font(c,str(room.book.errors[0]),640,371,18,GOLD,false,true)

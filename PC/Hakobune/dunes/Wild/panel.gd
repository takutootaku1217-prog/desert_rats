extends RefCounted
## Labels, hit regions and the inspection table are drawn independently of the actors.
const Sans=preload("res://dunes/ui/Sans.otf")
const Serif=preload("res://dunes/ui/Serif.otf")
const Pages=preload("pages.gd")
const INK=Color("241620")
const DUSK=Color("34222b")
const TEA=Color("48303a")
const FG=Color("fff0c9")
const MUTE=Color("cdad8d")
const GOLD=Color("ffc66e")
const SUN=Color("eb9844")
const PAPER=Color("faedce")
const DARK=Color("462735")
const RUST=Color("a5452d")
const MUTED=Color("885442")
const COUNTER=["01","02","11"]
const LINES=[["鼻先を低く保ち、角で風を読む。","後脚で押し出し、短く飛び込む。"],["長い耳で風を捉え、後脚をたたむ。","跳んでいる間は耳を後ろに流す。"],["足を地面に据え、岩の背を押し出す。","骨の棘を前へ傾けて身を守る。"]]
const SCROLL=["基本姿勢","待機","移動","固有動作","全周回転"]
var s
var boxes:Array=[]
var panels:={}
func init(ref):s=ref
func hit(point:Vector2)->int:
	for j in range(boxes.size()-1,-1,-1):
		if boxes[j][0].has_point(point):return boxes[j][1]
	return -1
func window(c,r:Rect2,fill:Color,border:=Color.TRANSPARENT,rounding:=6):
	var id=str(fill)+str(border)+str(rounding)
	if not panels.has(id):
		var b=StyleBoxFlat.new()
		b.set_corner_radius_all(rounding);b.bg_color=fill;b.anti_aliasing=rounding>1
		if border.a>0.:
			b.set_border_width_all(1);b.border_color=border
		panels[id]=b
	c.draw_style_box(panels[id],r)
func text(c,msg,x,y,size,color:=FG,center:=false,serif:=false):
	var font:Font=Serif if serif else Sans
	var q=Vector2(x,y)
	if center:q.x-=roundf(font.get_string_size(str(msg),HORIZONTAL_ALIGNMENT_LEFT,-1,size).x*.5)
	c.draw_string(font,q.round(),str(msg),HORIZONTAL_ALIGNMENT_LEFT,-1,size,color)
func stroke(c,x,y,u,v,color,w=1.):
	c.draw_line(Vector2(x,y),Vector2(u,v),color,w,true)
func diamond(c,x,y,r,col):
	c.draw_colored_polygon(PackedVector2Array([Vector2(x-r,y),Vector2(x,y-r),Vector2(x+r,y),Vector2(x,y+r)]),col)
func compass(c,x,y):
	var p:=Vector2(x,y)
	c.draw_arc(p,16.,0,TAU,48,GOLD,1.6,true)
	c.draw_arc(p,12.,0,TAU,48,Color(GOLD,.26),.88,true)
	for j in 4:
		var v:=Vector2.from_angle(PI*.5*j)
		c.draw_line(p+v*14,p+v*21,GOLD,1.8,true)
	var vec=Vector2(.42,-.907)
	var right=vec.orthogonal()*4.
	c.draw_colored_polygon(PackedVector2Array([p+vec*14,p+right,p-right]),SUN)
	c.draw_colored_polygon(PackedVector2Array([p-vec*14,p+right,p-right]),FG)
	c.draw_circle(p,2.,DUSK,true,-1.,true)

const PLATE=Color("f9ebd2")
const RULE=Color("dabb95")
const DEEP=Color("321f29")
const INSET=Color("1b111d")
const VIEWS=["野外","8方向","拡大","全周","向き"]
func button(c,code:int,r:Rect2,cap,on:bool=false,k:String="",fs:int=16,kind:int=0):
	boxes.append([r,code])
	var hover:bool=r.has_point(s.pointer)
	var board:=Color("4a3037")
	var border:=Color("865655",.78)
	var text_colour=FG
	var accent=GOLD
	if kind==1:
		board=Color("36232d");border=Color("6f4948",.76)
	elif kind==2:
		board=Color("2c1a25");border=Color("4d3543")
	elif kind==3:
		board=Color("35212bf4");border=Color("a9774e")
	if on:
		board=GOLD
		border=Color("ffdea1")
		text_colour=INK;accent=Color("5a3624")
	elif hover:
		board=Color("67423e");border=GOLD
	window(c,r,board,border,7)
	var p=r.get_center()
	var offset:=0.
	if k!="":
		var w=22. if k.length()==1 else 52.
		var index=r.position.x+8.
		window(c,Rect2(index,p.y-11,w,22),Color("60281b",.15) if on else Color("1a101c",.86),Color.TRANSPARENT,4)
		text(c,k,index+w*.5,p.y+5,13,accent,true)
		offset=w*.5+3.
	text(c,cap,p.x+offset,p.y+fs*.36,fs,text_colour,true)

func paper(c):
	c.draw_rect(Rect2(0,0,1280,720),PLATE)
	if s.ui_off:return
	for j in 3:
		var mid=171+j*157
		c.draw_rect(Rect2(0,mid-72,s.EDGES[0],157),Color("ecd1a9",.58))
		if j==s.target:c.draw_rect(Rect2(0,mid-72,5,157),RUST)
		stroke(c,22,mid-72,1258,mid-72,RULE)
		text(c,COUNTER[j],46,mid-8,16,RUST,true)
		text(c,Pages.NAMES[j],46,mid+24,17,DARK,true,true)
	for d in 8:
		var x=(s.EDGES[d]+s.EDGES[d+1])*.5
		var active=s.face==d
		if active:window(c,Rect2(x-62,67,124,28),Color("efcf9b"),Color.TRANSPARENT,5)
		stroke(c,s.EDGES[d],66,s.EDGES[d],575,Color("98351c",.145))
		text(c,Pages.SIGN[d]+"  "+Pages.JP[d]+"   "+Pages.CODE[d],x,88,17,RUST if active else DARK,true)
	stroke(c,20,570,1260,570,Color(RULE,.66))
func easel(c):
	c.draw_rect(Rect2(0,0,1280,720),PLATE)
	var i=s.current()
	if s.where==s.COMPARE:
		for j in 3:
			var x=217+j*416
			if j:stroke(c,x-204,86,x-204,564,Color(RULE,.82))
			var d=posmod(s.direction(i)+j-1,8)
			var label=Pages.JP[d]+"  "+Pages.CODE[d]
			if s.ui_off:
				text(c,label,x,84,24,DARK,true,true)
				continue
			window(c,Rect2(x-100,78,200,35),RUST if j==1 else DARK,Color.TRANSPARENT,6)
			text(c,label,x,103,20,FG,true,true)
			stroke(c,x-166,393,x-72,393,RULE)
			stroke(c,x+72,393,x+166,393,RULE)
			text(c,"等倍 1×",x,399,16,MUTED,true)
		return
	if s.ui_off:return
	if s.target<0:
		for j in 3:
			var x=211+j*414
			text(c,COUNTER[j]+"  "+Pages.NAMES[j],x,532,26,DARK,true,true)
			text(c,Pages.ROLES[j],x,561,16,MUTED,true)
	else:
		stroke(c,711,107,711,546,RULE)
		text(c,COUNTER[i]+"   /   "+Pages.ROLES[i],776,140,18,RUST)
		text(c,Pages.NAMES[i],774,195,43,DARK,false,true)
		stroke(c,776,222,1214,222,RULE)
		for j in 2:text(c,LINES[i][j],775,259+30*j,20,DARK)
		text(c,"通常倍率　1×",988,513,18,MUTED,true)
		text(c,("等倍の絵  ×3" if s.pixel_zoom else "高精細"),365,556,16,MUTED,true)
		if s.where==s.CLOSE:button(c,KEY_X,Rect2(1035,147,174,43),"高精細" if s.pixel_zoom else "等倍を拡大",false,"X")
func title(c):
	c.draw_rect(Rect2(0,0,1280,61),DEEP)
	compass(c,36,30)
	text(c,"砂原の三種",72,40,25,FG,false,true)
	stroke(c,218,13,218,47,Color("8f6853"))
	text(c,"B    厚みを残すセル塗り",249,39,19,GOLD)
	for j in 5:
		var order=[1,0,2,4,3][j]
		button(c,[KEY_G,KEY_F,KEY_Z,KEY_V,KEY_R][j],Rect2(637+j*99,10,93,40),VIEWS[order],s.where==order,["G","F","Z","V","R"][j],16,1)
	button(c,KEY_H,Rect2(1138,10,81,40),"隠す",false,"H",15,1)
	button(c,KEY_SLASH,Rect2(1226,10,39,40),"?",false,"",19,1)
	stroke(c,0,60,1279,60,Color("ba7a42"))
func controls(c):
	c.draw_rect(Rect2(0,587,1280,133),DEEP)
	stroke(c,0,587,1280,587,Color("bc8051"))
	for i in 4:
		button(c,KEY_0+i,Rect2(14+119*i,599,111,43),("全員" if i==0 else Pages.NAMES[i-1]),s.target==i-1,str(i),16,0)
	for d in 8:
		var x=499+96*d
		var active=s.indicated()==d
		button(c,7000+d,Rect2(x,599,89,43),Pages.SIGN[d]+" "+Pages.JP[d],active,"",16,1)
	for i in 4:
		button(c,[KEY_P,KEY_Q,KEY_W,KEY_E][i],Rect2(14+119*i,656,111,46),["姿勢","待機","移動","固有動作"][i],s.method()==i,["P","Q","W","E"][i],16,0)
	var ended=s.method()==s.SIGNATURE and s.seconds>=s.end_time()
	button(c,KEY_SPACE,Rect2(499,656,151,46),"再生" if s.still or ended else "一時停止",false,"Space",16)
	button(c,KEY_COMMA,Rect2(659,656,45,46),"◀",false,"",14,1)
	button(c,KEY_PERIOD,Rect2(710,656,45,46),"▶",false,"",14,1)
	button(c,KEY_T,Rect2(765,656,93,46),"低速",s.slow,"T",16,1)
	button(c,KEY_S,Rect2(868,656,79,46),"影",s.shadows,"S",16,1)
	if s.where==s.FIELD:
		button(c,KEY_D,Rect2(954,656,79,46),"砂",s.dust,"D",16,1)
		button(c,KEY_M,Rect2(1043,656,216,46),s.MAPS[s.field]+"  ▶",false,"M",16,1)
	else:
		var m=s.method()
		var n=int(s.selected.n)+1
		if m==s.STAND:
			text(c,"絵を選んで向きを比較",1103,684,16,MUTE,true)
		else:
			var total=Pages.CELL_COUNT[m]
			var x0=984
			text(c,"%s　  %02d / %02d"%[SCROLL[m],n,total],1110,680,16,FG,true)
			window(c,Rect2(x0,691,252,4),TEA,Color.TRANSPARENT,2)
			window(c,Rect2(x0,691,252.*n/total,4),GOLD,Color.TRANSPARENT,2)
func help(c):
	c.draw_rect(Rect2(0,0,1280,720),Color("23111dd6"))
	window(c,Rect2(209,65,862,582),PLATE,Color("e6ba7d"),17)
	text(c,"砂原の三種",256,123,34,DARK,false,true)
	text(c,"見比べ方",486,122,22,RUST)
	button(c,KEY_SLASH,Rect2(913,86,112,44),"閉じる",false,"?")
	stroke(c,256,151,1025,151,RULE)
	var line=[
		["F1","旅の入口に戻ります。"],
		["G   V","8方向の絵を押して、隣り合う向きを見比べます。"],
		["F   M","野外を等倍で確認。M で背景を切り替えます。"],
		["Z   X   R","拡大、等倍の絵を3倍、全周を96コマで表示。"],
		["0   1   2   3","全員または1体。左右キーで向きを変えます。"],
		["P   Q   W   E","姿勢、待機、移動、固有動作。E で何度でも再生。"],
		["Space   ,   .","一時停止と再生、1コマ戻す・送る。T で低速。"],
		["S   D   N","影と野外の砂、名前の表示を切り替えます。"],
		["H   Esc","操作を隠す・戻す。隠した画面を押しても戻ります。"]]
	for j in line.size():
		text(c,line[j][0],259,188+44*j,18,RUST)
		text(c,line[j][1],468,188+44*j,19,DARK)
	stroke(c,256,567,1025,567,RULE)
	text(c,"ハコ舟　　1280 × 720　　Godot 4.7.2",258,615,17,MUTED)
	text(c,"表示前の値　"+str(s.fps)+" FPS",794,615,17,MUTED)
func paint(c):
	boxes.clear()
	if s.ui_off:return
	title(c)
	if s.where==s.FIELD and s.show_names:
		for a in s.tag_frames:
			var pt=a.p+Vector2(-65,-153)
			pt.y=maxf(pt.y,65.)
			window(c,Rect2(pt,Vector2(130,29)),Color("2a1420e5"),Color("f4c179"),5)
			text(c,COUNTER[a.i]+"　"+Pages.NAMES[a.i],pt.x+65,pt.y+21,15,FG,true)
	controls(c)
	if s.guide:
		boxes.clear()
		help(c)

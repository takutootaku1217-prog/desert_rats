extends Node2D
## In-game review desk. Entire interface can be hidden with H.
const Book=preload("res://Code/Library.gd")
const Sans=preload("res://Art/Sans.otf")
const Serif=preload("res://Art/Serif.otf")
const NAV=["3方式","拡大","8方向","野外","分解","負荷"]
const KEY=["V","Z","G","F","L","M"]
const TITLES=["立体焼き出し","シェーダー","複合"]
const NOTES=["8方向に焼いた体と影","静止した体に流れをつける","体の動きに流れと粒子を重ねる"]
const LAYERS=["本体の焼き出し","流れのマスク","本体＋流れ","離れていく煙","金色の目","合成結果"]
const SIGNS=["↑","↗","→","↘","↓","↙","←","↖"]
const ABC=["A","B","C"]
const GOLD=Color("ffcf7e")
const MILK=Color("fff1d8")
const BISQUE=Color("efd5b8")
const FADE=Color("d5a98b")
const LINE=Color("794e56")
const PANEL=Color("28192c")
const INK=Color("2d1926")
const DIM=Color("4a2c40")
const BORDER=Color("734659")
const FLAG=Color("ffc86d")
const GOLDEN=Color("d98d45")
const BLACK=Color("1b1122")
var host
var txt:Color
var sub:Color
var pen:Color
var boxes:={}
var targets:=[]
var over:=""
var stage:int
var lower:=false

func track(p:Vector2):
	var now=pick(p)
	if now!=over:
		over=now
		Input.set_default_cursor_shape(Input.CURSOR_POINTING_HAND if not over.is_empty() else Input.CURSOR_ARROW)
		queue_redraw()

func pick(p:Vector2)->String:
	if host.hide_ui and not host.help and not host.profile:return ""
	for item in targets:
		if item[0].has_point(p):return item[1]
	return ""

func rectangle(r:Rect2,bg:Color,stroke:Color=Color.TRANSPARENT,radius:=7,weight:=1):
	if radius==0 and stroke.a==0.:
		draw_rect(r,bg)
		return
	var tag=bg.to_html()+stroke.to_html()+str(radius)+"-"+str(weight)
	if not boxes.has(tag):
		var s=StyleBoxFlat.new()
		s.set_corner_radius_all(radius)
		s.bg_color=bg
		s.set_border_width_all(weight)
		s.border_color=stroke
		s.anti_aliasing=true
		boxes[tag]=s
	draw_style_box(boxes[tag],r)

func words(t:String,x:float,y:float,size:int,c:Color,classic:=false,wide:float=-1.,anchor:int=HORIZONTAL_ALIGNMENT_LEFT):
	var face=Serif if classic else Sans
	var height=(face.get_ascent(size)-face.get_descent(size))*.5
	draw_string(face,Vector2(roundf(x),roundf(y+height)),t,anchor,wide,size,c)

func center(t:String,x:float,y:float,size:int,c:Color,classic:=false):
	var face=Serif if classic else Sans
	var w=face.get_string_size(t,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x
	words(t,x-w*.5,y,size,c,classic)

func sep(x:float,y:float,h:=26.):
	draw_line(Vector2(x+.5,y-h*.5),Vector2(x+.5,y+h*.5),LINE)

func lozenge(cx:float,cy:float,r:float,c:Color):
	draw_colored_polygon(PackedVector2Array([Vector2(cx,cy-r),Vector2(cx+r,cy),Vector2(cx,cy+r),Vector2(cx-r,cy)]),c)

func tag(r:Rect2,text:String,col:=MILK,size:=16):
	rectangle(r,Color("261727",.91),Color("ffc68a",.42),7)
	center(text,r.get_center().x,r.get_center().y-1,size,col)

func button(key:String,r:Rect2,letter:String,text:String,on:=false,fs:=17):
	var hover=over==key
	var bg=(Color("ffdc90") if hover else GOLD) if on else (Color("634054") if hover else Color("432b40"))
	rectangle(r,bg,(Color("ffdc9a") if on else (BISQUE if hover else BORDER)),7)
	var edge=r.position.x
	var width=r.size.x
	var y=r.get_center().y-1.
	if not letter.is_empty():
		var badge=24. if letter.length()==1 else (54. if letter.length()>3 else 36.)
		var h=clampf(r.size.y-13,18,24)
		rectangle(Rect2(edge+7,y+1-h*.5,badge,h),Color("e7aa57") if on else Color("2e1c30"),Color.TRANSPARENT,4)
		center(letter,edge+7+badge*.5,y,13,Color("5b311b") if on else GOLD)
		edge+=badge+7
		width-=badge+7
	center(text,edge+width*.5,y,fs,INK if on else MILK)
	targets.append([r,key])

func header():
	rectangle(Rect2(0,0,1280,61),PANEL,Color.TRANSPARENT,0)
	draw_line(Vector2(0,61.5),Vector2(1280,61.5),Color("c48354"),2.)
	rectangle(Rect2(22,14,52,33),GOLD,Color("ffde9a"),14)
	center("31",48,29,22,INK,true)
	words("ケムリウロ",88,29,28,MILK,true)
	sep(250,30.,27)
	words("ハコ舟",269,28,21,GOLD,true)
	words("生物図鑑",347,30,15,BISQUE,true)
	var x=440.
	for i in 6:
		var width:float=[115.,103.,120.,101.,101.,101.][i]
		button("#"+str(i),Rect2(x,10,width,41),KEY[i],NAV[i],stage==i,17)
		x+=width+9
	var fps="–" if host.fps<1 else str(host.fps)
	center(fps+" fps",1159,29,16,BISQUE)
	button("help",Rect2(1214,11,43,39),"","?",false,21)

func caption(i:int,x:float):
	var w=Serif.get_string_size(TITLES[i],HORIZONTAL_ALIGNMENT_LEFT,-1,26).x
	var left=roundf(x-w*.5-25.)
	var active:bool=host.style==i
	rectangle(Rect2(left,94,35,31),FLAG if active else (INK if host.mood==0 else DIM),BORDER if not active else GOLDEN,7)
	center(ABC[i],left+17.5,108,21,INK if active else GOLD,true)
	words(TITLES[i],left+48,108,26,txt,true)
	if active:
		var w2=134.
		draw_line(Vector2(x-w2,77),Vector2(x+w2,77),pen,1)
		lozenge(x,77,4,pen)
	center(NOTES[i],x,527,17,sub)

func info():
	var i:int=host.style
	var a:int=host.clock.direction
	var cc=Book.CLIPS.find(host.clock.name)
	words(ABC[i]+"   "+TITLES[i],733,103,25,txt,true)
	button("day",Rect2(1033,86,189,37),"X","巨樹の森床" if host.variant==0 else "翡翠の谷",false,16)
	tag(Rect2(749,159,115,32),"野外  "+("0.5×" if host.zoom_out else "1×"),MILK,16)
	words(Book.ACTION[cc],733,403,26,txt,true)
	words(SIGNS[a]+" "+Book.NAMES[a]+"  "+Book.CODES[a],916,403,18,sub)
	button("zoom",Rect2(1066,386,156,35),"Tab","等倍" if host.zoom_out else "引き 0.5×",host.zoom_out,15)
	draw_line(Vector2(734,433),Vector2(1220,433),Color(pen,.42))
	lozenge(1221,433,4,pen)
	var tips=[
		["頭の渦から尾へ、紫の煙がほどける。","金色の目は流れに合わせて細くなる。"],
		["体を低くして、進む方向に目を向ける。","後ろへ流れる煙は、先のほうから細くなる。"],
		["進んでいた煙が遅れて揺れ戻る。","大きな渦から静かな流れへ戻る。"],
		["目を細めて煙を引き寄せる。","ためた力を放ち、体が前へ伸びる。"],
		["衝撃で煙が乱れ、目を閉じる。","中心の影から、渦の形を取り戻す。"],
		["尾がほどけ、目の光が消える。","再出現を押すと、周りの煙が集まる。"],
		["小さな渦が集まり、中心に影が生まれる。","目が開き、流れが戻る。"],
		["輪郭と色を読むための基準姿勢。","Y キーでコマ間の位置補正を切り替え。"]]
	words(tips[cc][0],734,466,18,txt)
	words(tips[cc][1],734,501,18,txt)
	words("左右にドラッグして向きを変更",734,549,15,sub)

func grid():
	for j in 8:
		var x=160+320*(j%4)
		var y=95+254*floorf(j/4.)
		if j==host.clock.direction:
			rectangle(Rect2(x-72,y-14,144,30),Color("ffc472"),Color("dd944e"),13)
			center(SIGNS[j]+"  "+Book.NAMES[j]+"  "+Book.CODES[j],x,y-1,17,INK)
		else:center(SIGNS[j]+"  "+Book.NAMES[j]+"  "+Book.CODES[j],x,y-1,17,txt)
	if host.composition:return
	tag(Rect2(1118,535,141,32),"等倍" if host.one_grid else "拡大  1.54×",GOLD,15)
	targets.append([Rect2(1118,532,141,37),"zoom"])

func field():
	var z="引き 0.5×" if host.zoom_out else "等倍 1×"
	tag(Rect2(20,81,335,41),("巨樹の森床" if host.variant==0 else "翡翠の谷")+"   /   "+ABC[host.style]+"    "+z)
	button("old",Rect2(865,81,157,40),"N","既存4体",host.show_old,16)
	button("zoom",Rect2(1032,81,127,40),"Tab","倍率",host.zoom_out,16)
	button("clear",Rect2(1169,81,91,40),"","中央",false,17)
	if host.show_old:
		for j in 4:
			var p=host.old_anchor(j)
			var l=Book.PREVIOUS[j].length()*15.+27.
			tag(Rect2(p.x-l*.5,p.y+16,l,28),Book.PREVIOUS[j],MILK,14)
	if host.steering:
		draw_arc(host.route,12,0,TAU,32,INK,5,true)
		draw_arc(host.route,12,0,TAU,32,GOLD,2,true)
	var here=host.actual
	lozenge(here.x,here.y+17,6,INK)
	lozenge(here.x,here.y+17,3,GOLD)
	tag(Rect2(359,531,562,36),"方向キーか地面のクリックで移動　　N  比較切り替え　　H  全画面",MILK,15)

func layers():
	for i in 6:
		var xy=Vector2(41+422*(i%3),101+floorf(i/3.)*251)
		words("%02d"%[i+1],xy.x,xy.y,15,pen,true)
		words(LAYERS[i],xy.x+32,xy.y,17,txt,true)
		if i==1:center("赤・緑  向き　　青  揺れやすさ",xy.x+177,292,14,sub)
		if i==3:center("独立した粒子",xy.x+177,543,14,sub)

func stress():
	tag(Rect2(21,78,494,40),"同時表示  "+str(host.people)+" 体 　 方式 "+ABC[host.style]+" 　 "+("0.5×" if host.zoom_out else "1×")+"　  粒子  "+str(host.shed))
	for i in 4:
		button("~"+str(i),Rect2(735+i*93,78,83,40),"",str(host.NUMBERS[i])+" 体",host.count==i,17)
	button("economy",Rect2(533,78,179,40),"K","軽量  C・煙",host.settings.get("lean",false),16)
	button("zoom",Rect2(1110,78,146,40),"Tab","倍率",host.zoom_out)
	var calls=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
	var mb=host.book.used/1048576.
	var ms=1000./maxi(1,host.fps)
	button("group",Rect2(96,528,147,37),"I","まとめ描き",host.batch_allowed,16)
	tag(Rect2(255,528,876,37),"表示間隔  %.2f ms       描画  %d 回        シート保持  %.1f MiB       Enter  個体数"%[ms,calls,mb],MILK,16)

func footer():
	draw_rect(Rect2(0,583,1280,137),PANEL)
	draw_line(Vector2(0,582.5),Vector2(1280,582.5),Color("c48354"),2.)
	var local=host.clock
	var x:=20.
	for i in 7:
		var w=130. if i==6 else 100.
		button("@"+str(i),Rect2(x,597,w,38),str(i+1),Book.ACTION[i],local.name==Book.CLIPS[i])
		x+=w+8
	sep(801,616)
	button("play",Rect2(820,597,153,38),"Space","再生" if local.frozen else "一時停止",local.frozen,16)
	button("slow",Rect2(981,597,104,38),"T","低速",local.rate<1.)
	button("tour",Rect2(1093,597,164,38),"R","連続再生",host.slideshow,16)
	for i in 3:
		button("&"+str(i),Rect2(20+i*54,645,47,36),"",ABC[i],i==host.style,17)
	sep(195,663)
	for j in 8:
		button("%"+str(j),Rect2(211+j*84,645,77,36),"",SIGNS[j]+" "+Book.NAMES[j],local.direction==j,15)
	sep(890,663)
	for i in 4:
		var key=["day","shade","dust","media"][i]
		var active=[bool(host.variant if stage in [host.F,host.M,host.Z] else host.mood),host.settings.shadow,host.settings.particles,host.settings.medium!=0][i]
		var label=["景色" if stage in [host.F,host.M,host.Z] else "背景","影","粒子",host.book.media[host.settings.medium].name][i]
		var width=[92,72,91,74][i]
		button(key,Rect2([904,1004,1084,1183][i],645,width,36),["X","S","D",""][i],label,active,15)
	var clip=host.book.clips[local.name]
	var toggle="補正あり" if host.settings.match else "補正なし"
	var action=Book.ACTION[Book.CLIPS.find(local.name)]
	words("方式  "+ABC[host.style]+"    /    "+action+"    /    "+Book.NAMES[local.direction]+" "+Book.CODES[local.direction],22,699,14,BISQUE)
	words("Y  "+toggle+"       ,   .  コマ送り",315,699,14,FADE)
	words("H   隠す",560,699,14,FADE)
	var progress=local.fraction()
	draw_line(Vector2(678,701),Vector2(1074,701),LINE,3)
	draw_line(Vector2(678,701),Vector2(678+396*progress,701),GOLD,3)
	lozenge(678+396*progress,701,5,GOLD)
	words("%.2f s     %02d / %02d"%[local.time,local.index()+1,clip.n],1092,699,15,MILK)

func guide():
	targets.clear()
	draw_rect(Rect2(0,0,1280,720),Color("120c17",.77))
	rectangle(Rect2(203,95,874,524),PANEL,FADE,17,2)
	button("close",Rect2(947,119,104,37),"","閉じる",false,16)
	if host.profile:
		words("流れの材質",252,142,29,GOLD,true)
		words("同じケムリウロで動きだけを比較。B・Cに反映します。",252,194,19,MILK)
		var label=["渦を巻き、膨らみながら離れていく","先が伸び、明るい筋が上へ走る","淡い層がゆっくり横へ流れる","うねりと反射、遅れて落ちるしずく"]
		for i in 4:
			var row=234+76*i
			button("*"+str(i),Rect2(254,row,130,53),"",host.book.media[i].name,host.settings.medium==i,21)
			words(label[i],417,row+24,19,MILK)
		words("O  順に切り替え　　　設定ファイル   Art / Materials.json",252,565,16,FADE)
	else:
		words("観察のしかた",252,142,29,GOLD,true)
		var rows=[["V  /  Z  /  G","3方式の比較、拡大、8方向。比較欄を押すと拡大。"],
			["F  /  Tab  /  N","野外、倍率切り替え、既存4体。方向キーで移動。"],
			["L  /  M  /  Enter","描画の分解、同時表示、個体数。K で軽量。"],
			["A  /  B  /  C","焼き出し、静止画＋流れ、焼き出し＋流れ＋粒子。"],
			["1 〜 7  /  P  /  R","動作、基準姿勢、連続再生。消失後は 7 で再出現。"],
			["Space  /  T  /  ,  .","一時停止、低速、コマ送り。左右ドラッグで回転。"],
			["X  /  S  /  D  /  E","背景、影、粒子、目。O で流れの材質を変更。"],
			["H  /  Esc  /  Y","表示の切り替え、戻る、コマ間の位置補正。"]]
		for i in rows.size():
			var y=205+i*48
			words(rows[i][0],250,y,18,GOLD)
			words(rows[i][1],465,y,17,MILK)
			if i!=rows.size()-1:draw_line(Vector2(252,y+26),Vector2(1028,y+26),DIM)

func _draw():
	if not host:return
	targets.clear()
	stage=host.stage
	if host.hide_ui and not host.help and not host.profile:
		return
	txt=INK if host.mood==0 else MILK
	sub=Color("714130") if host.mood==0 else BISQUE
	pen=Color("a45527") if host.mood==0 else GOLD
	if host.composition:
		movie()
		return
	header()
	match stage:
		host.V:
			for i in 3:caption(i,216+i*424.)
		host.Z:info()
		host.G:grid()
		host.F:field()
		host.L:layers()
		host.M:stress()
	footer()
	if host.help or host.profile:guide()

func movie():
	# The same live scene at 1280x720, with the review controls replaced by
	# lightweight captions. Scripted footage and keyboard recordings are separate.
	draw_rect(Rect2(0,0,1280,62),PANEL)
	draw_line(Vector2(0,61),Vector2(1280,61),Color("bc7e59"),2.)
	rectangle(Rect2(26,14,52,34),GOLD,Color("ffde9a"),15)
	center("31",52,29,21,INK,true)
	words("ケムリウロ",96,29,29,MILK,true)
	sep(270,30)
	words("ハコ舟   生物図鑑",290,29,18,GOLD,true)
	words(host.caption,550,29,20,MILK,true,696,HORIZONTAL_ALIGNMENT_RIGHT)
	var d:int=host.clock.direction
	match host.stage:
		host.V:
			for i in 3:caption(i,216+i*424.)
		host.G:grid()
		host.L:layers()
		host.Z:
			words("C   複合   /   南西",736,104,23,txt,true)
			tag(Rect2(751,163,136,34),"野外   等倍",BISQUE)
			words("煙のように現れては消える幻の影",734,432,25,txt,true)
			draw_line(Vector2(736,473),Vector2(1201,473),Color(pen,.6))
			lozenge(1202,473,4,pen)
			words("本体の重なり、渦の動き、金色の目。",734,516,20,sub)
		host.F:
			tag(Rect2(28,82,240,42),"巨樹の森床   /   "+("0.5×" if host.zoom_out else "等倍 1×"),MILK,18)
			if host.show_old:
				for j in 4:
					var p=host.old_anchor(j)
					var l=Book.PREVIOUS[j].length()*17.+26.
					tag(Rect2(p.x-l*.5,p.y+17,l,30),Book.PREVIOUS[j],MILK,16)
			else:
				tag(Rect2(1096,82,157,42),SIGNS[d]+"   "+Book.NAMES[d]+"  "+Book.CODES[d],GOLD,20)
	draw_rect(Rect2(0,583,1280,137),PANEL)
	draw_line(Vector2(0,583),Vector2(1280,583),Color("b37853"),2.)
	words(host.special,48,632,29,GOLD,true)
	sep(309,636,41)
	words(host.note,343,635,22,MILK)
	var val=clampf(host.portion,0.,1.)
	draw_line(Vector2(50,684),Vector2(1230,684),LINE,3)
	draw_line(Vector2(50,684),Vector2(50+1180*val,684),GOLD,3)
	lozenge(50+1180*val,684,5,GOLD)

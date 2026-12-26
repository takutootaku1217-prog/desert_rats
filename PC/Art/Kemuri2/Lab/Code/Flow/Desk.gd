extends "res://Code/Panel.gd"
# Buttons are drawn from the same rectangles used for hit testing.
const Rig=preload("res://Code/Flow/Rig.gd")
const Pig=preload("res://Code/Flow/Pigment.gd")
const MINT=Color("85e2cb")
const PEACH=Color("ffae7b")
const DEEP=Color("201425")
const BAR=Color("2d1c31")
const PURE=Color("fff2dc")
const NAMES=["頭頂","胴の渦","尾の煙"]
const FEATURES=["流路","UV変形","消散","メッシュ","粒子"]
const LEADS=["上昇し、内側へ返る","大きく外を回って巻き込む","後ろへ伸び、先からほどける"]
const SECONDS=["1/4","1/2","1","1.5"]
const MODE_NAMES=["旧 C","A　粒子","B　流れ","C　複合"]
const VIEW_HOTKEYS=["V","T","G","B","L","F","M"]
const BIOS=["同じ姿勢と時刻で比較","同一の原画・角度・縮尺","北から時計回り","発生と消散の重なり","7層と5つの技術","操作できるフィールド","個体数と表示負荷","7層と合成結果"]

func mark(cx:float,cy:float,s:float,c:Color):
	draw_arc(Vector2(cx,cy),s,.36,TAU-.30,56,c,1.26,true)
	var path:=PackedVector2Array()
	for j in 52:
		var a:=float(j)/51.
		var v:=(.73-.615*a)*s
		path.append(Vector2(cx+.87*v*cos(6.95*a-3.03),cy+v*sin(6.95*a-3.03)-s*.07))
	draw_polyline(path,c,1.85,true)
	lozenge(cx+.96*s,cy,2.8,c)
	lozenge(cx,cy-s,2.0,c)

func inkbutton(id:String,x:float,y:float,w:float,h:float,label:String,active:=false,fs:=16,hint:="",accent:=GOLD):
	var rect:=Rect2(x,y,w,h)
	var hover:=id==over
	var on:=accent.lightened(.13) if hover else accent
	var card:=Color("5e4056") if hover else Color("3a263b")
	rectangle(rect,on if active else card,on if active else (Color("b08875") if hover else Color("634055")),7)
	var tc:=DEEP if active else PURE
	if not hint.is_empty():
		var sw:=maxf(19.,Sans.get_string_size(hint,HORIZONTAL_ALIGNMENT_LEFT,-1,12).x+8)
		rectangle(Rect2(x+7,y+(h-21)*.5,sw,21),Color("261223",.17) if active else Color("29182c"),Color.TRANSPARENT,4)
		center(hint,x+7+sw*.5,y+h*.5-1,12,DEEP if active else GOLD)
		center(label,x+w*.5+(sw+7)*.5,y+h*.5-1,fs,tc)
	else:
		center(label,x+w*.5,y+h*.5-1,fs,tc)
	targets.append([rect,id])

func motif(x:float,y:float,span:float,c:Color):
	draw_line(Vector2(x-span*.5,y),Vector2(x-5,y),Color(c,.42),1)
	draw_line(Vector2(x+5,y),Vector2(x+span*.5,y),Color(c,.42),1)
	lozenge(x,y,3.4,c)

func top():
	draw_rect(Rect2(0,0,1280,64),DEEP)
	draw_rect(Rect2(0,62,1280,2),Color("bb865e"))
	mark(34,31,16,GOLD)
	words("31",60,30,24,GOLD,true)
	words("ケムリウロ",100,30,26,PURE,true)
	sep(249,31,25.)
	var page:int=host.stage
	if cinema_active():
		words(host.caption if host.caption!="" else BIOS[page],272,31,21,GOLD,true)
		var detail:String=Book.ACTION[Book.CLIPS.find(host.clock.name)]
		if page not in [2,6]:detail+="   /   "+Book.NAMES[host.clock.direction]
		var speed:float=host.clock.rate
		detail+="    "+("1/4 速" if speed==.25 else ("1/2 速" if speed==.5 else "等速"))
		var span:=Sans.get_string_size(detail,HORIZONTAL_ALIGNMENT_LEFT,-1,17).x
		words(detail,1246-span,31,17,PURE)
		return
	var x:=266.
	for i in 7:
		var w:float=[118.,102.,106.,116.,94.,94.,94.][i]
		var on:bool=page==i or (page==7 and i==4)
		inkbutton("page/"+str(i),x,13,w,37,host.STAGES[i],on,16,VIEW_HOTKEYS[i])
		x+=w+7.
	var rate=roundi(host.current_fps)
	center("%d FPS"%rate if rate>0 else "計測中",1106,31,14,BISQUE)
	inkbutton("screen",1154,13,62,37,"隠す",false,14)
	inkbutton("help",1225,13,39,37,"？",host.help,17)

func cinema_active()->bool:
	return host.cinema

func keyline():
	var y:=583.
	draw_rect(Rect2(0,y,1280,720-y),DEEP)
	draw_rect(Rect2(0,y,1280,2),Color("ae775a"))
	words("動作",19,616,16,GOLD)
	for i in 7:
		inkbutton("clip/"+str(i),68+113*i,597,106,38,Book.ACTION[i],host.clock.name==Book.CLIPS[i],16,str(i+1))
	sep(864,616,30.)
	inkbutton("reel",879,597,111,38,"通し再生",host.tour,15,"P")
	inkbutton("pause",999,597,111,38,"再開" if host.clock.frozen else "一時停止",host.clock.frozen,16)
	inkbutton("tick/-1",1119,597,64,38,"戻す",false,15)
	inkbutton("tick/1",1192,597,68,38,"進む",false,15)
	words("向き",19,677,16,GOLD)
	for i in 8:
		inkbutton("dir/"+str(i),68+90*i,658,84,38,SIGNS[i]+" "+Book.NAMES[i],host.clock.direction==i,15)
	inkbutton("orbit",796,658,58,38,"周回",host.orbit,14)
	sep(864,677,30.)
	words("速度",878,676,16,GOLD)
	for j in 4:
		inkbutton("rate/"+str(j),925+64*j,658,58,38,SECONDS[j]+"×",host.clock.rate==[.25,.5,1.,1.5][j],15)
	inkbutton("bg",1188,658,72,38,"明色" if host.mood else "暗色",host.mood==1,15)
	# Frame position, not an elapsed simulation clock.
	draw_rect(Rect2(19,709,1241,2),Color("50304b"))
	var pos:float=host.clock.fraction()*1241.
	draw_rect(Rect2(19,709,pos,2),GOLD)
	lozenge(19+pos,710.,3.,GOLD)

func cinema_footer():
	var left:=33.
	draw_rect(Rect2(0,585,1280,135),BAR)
	draw_rect(Rect2(0,585,1280,2),Color("ab785c"))
	var name:String=Book.ACTION[Book.CLIPS.find(host.clock.name)]
	words(name,left+7,639,25,GOLD,true)
	sep(156,642,32.)
	words(host.note,183,641,20,PURE)
	draw_rect(Rect2(40,685,1200,3),Color("704559"))
	draw_rect(Rect2(40,685,maxf(.01,1200.*host.fill),3),GOLD)
	lozenge(40+1200*host.fill,686.,4.,GOLD)

func pill(cx:float,cy:float,label:String,w:float,on:=false):
	var c:=Color("543056") if on else Color("412638")
	rectangle(Rect2(cx-w*.5,cy-14,w,28),c,Color("d7a270",.46),14)
	center(label,cx,cy-1,14,GOLD if on else PURE)

func notice(x:float,key:String,subline:String,selected:=false):
	var tint:=Color("ffe0a6") if host.mood else Color("68313b")
	center(key,x,95,22,tint if selected else txt,true)
	center(subline,x,546,16,sub)
	motif(x,116,130.,pen)

func compare():
	notice(320,"改良前     /     39efde5","C　立体焼き出し・流れ・粒子")
	notice(960,"改良後     /     第 2 段階","C　部位別の渦・煙 A と B の交代",true)
	if not cinema_active():
		inkbutton("frame",577,533,126,34,"拡大へ" if host.framed else "等倍へ",host.framed,15,"Tab")
		inkbutton("arrows",1140,82,111,34,"流路",host.show_arrows,15,"Y")

func alternatives():
	for j in 3:
		notice(216+j*424,["A   粒子主体","B   シェーダー主体","C   複合"][j],["共通の本体に離煙を増やす","流路と濃淡で輪郭を動かす","立体の渦とメッシュ変形を加える"][j],j==2)
	if not cinema_active():
		inkbutton("frame",1137,82,123,34,"拡大へ" if host.framed else "等倍へ",host.framed,15,"Tab")

func compass():
	for j in 8:
		var pos:=Vector2(47+320*(j%4),100+251*(j>>2))
		var chosen:bool=j==host.clock.direction and not cinema_active()
		if chosen:pill(pos.x,pos.y,SIGNS[j]+"   "+Book.CODES[j],62.,true)
		else:
			center(SIGNS[j]+"  "+Book.CODES[j],pos.x,pos.y,15,txt,true)
			motif(pos.x,pos.y+14,47.,pen)
		center(Book.NAMES[j],pos.x,pos.y+31,17,txt,true)
		if not cinema_active():targets.append([Rect2(pos.x-39,pos.y-30,305.,226.),"dir/"+str(j)])
	if not cinema_active():
		for j in 4:inkbutton("mode/"+str(j),402+93*j,552,87,27,MODE_NAMES[j],host.mode==j,13)
		inkbutton("frame",782,552,99,27,"拡大へ" if host.framed else "等倍へ",host.framed,13)

func stages(q:float)->String:
	if q<.14:return "発生"
	if q<.30:return "膨張"
	if q<.46:return "巻き込み"
	if q<.60:return "伸長"
	if q<.73:return "変形"
	return "消散"

# A shared time axis over one nominal local cycle. This plot is the
# pre-dissolve opacity control. The separate QA table measures visible area.
func handover(site:int,body):
	var p:Dictionary=host.deck.settings[0]
	var period:float=float(p.period)/float(p.rate[site])
	var time:float=body.timing.x
	var hues:=[PEACH if host.mood else Color("ac4b2d"),MINT if host.mood else Color("126c65")]
	var line:=Color(pen,.30)
	var axis:=Vector2(772.,487.)
	const SPAN=442.
	const MAG=64.
	var size:=float([.98,.93,.94][site])
	var plots=[PackedVector2Array(),PackedVector2Array()]
	for i in 101:
		var x:=i*.01
		var sample:=time+(x-.4)*period
		var age:=Pig.cycle(sample,site,p)
		var u:=Pig.envelope(age.x,p).z*size
		var v:=Pig.envelope(age.y,p).z*size
		var h:=minf(u,v)*MAG
		var pos:=axis+Vector2(x*SPAN,0.)
		if h>.5:draw_line(pos,pos-Vector2(0.,h),Color(pen,.35),4.45)
		plots[0].append(pos-Vector2(0.,u*MAG))
		plots[1].append(pos-Vector2(0.,v*MAG))
	draw_line(axis,axis+Vector2(SPAN,0),line)
	for i in 5:
		var foot:=axis+Vector2(SPAN*i*.25,0.)
		draw_line(foot,foot-Vector2(0.,MAG+4.),line)
	var cursor:=axis+Vector2(SPAN*.4,0)
	draw_line(cursor+Vector2(0,6),cursor-Vector2(0.,MAG+10),txt,1.2)
	center("今",cursor.x,508,14,txt)
	for i in 2:
		var pos:Vector2=plots[i][40]
		draw_polyline(plots[i],hues[i],2.6,true)
		draw_circle(pos,5,Color("311b31"),true,-1.,true)
		draw_circle(pos,3.7,hues[i],true,-1.,true)
		words(["煙 A","煙 B"][i],1098+75*i,378,16,hues[i])
	words("縦線は今の時刻。色の重なる間に次の煙が育ちます。",753,548,16,sub)

func banks():
	var part:int=host.track
	var body=host.primary()
	if not body:return
	center("煙の交代    /    "+NAMES[part],357,95,22,txt,true)
	motif(357.,116.,144.,pen)
	center(LEADS[part],357,548,17,sub)
	for j in 2:
		var x:=850.+j*247.
		pill(x,103.,"煙 "+["A","B"][j],82.,j==0)
		if body.ages.size()==6:
			var tile=host.bodies[host.used[j+1]]
			var age:Vector4=tile.ages[part*2+j]
			if not tile.enabled:age.w=0.
			var t:=stages(age.x)
			center(t+"    "+str(roundi(age.x*100.))+"%",x,283,17,txt)
			rectangle(Rect2(x-94,307,188,8),Color("79556a",.35),Color.TRANSPARENT,4)
			if age.w>.01:rectangle(Rect2(x-94,307,188.*clampf(age.w,0.,1.),8),Color("ce783e") if not j else Color("28978c"),Color.TRANSPARENT,4)
	draw_line(Vector2(754,348),Vector2(1226,348),Color(pen,.5))
	if cinema_active():
		words("重なる時間と合成の強さ",753,378,18,txt,true)
		handover(part,body)
		return
	words("時差と濃さ",753,378,18,txt,true)
	words("数字は各煙の経過率、帯の長さは合成の強さ",753,412,15,sub)
	for i in 3:
		inkbutton("track/"+str(i),753+i*161,447,153,38,NAMES[i],part==i)
	for i in 4:
		inkbutton("bank/"+str(i),753+i*121,496,113,37,Rig.PHASES[i],host.pair==i,15)
	inkbutton("detail",754,542,232,31,"選択部位だけ" if host.chosen_layers==127 else "全身に戻す",host.chosen_layers!=127,14)
	inkbutton("arrows",996,542,233,31,"流路を重ねる",host.show_arrows,14)

func tuner():
	var v=host.tune
	var sel:int=v.tab
	var cfg:Dictionary=v.live[host.medium]
	center("調整    /    "+str(cfg.name),357,95,22,txt,true)
	motif(357,116,144.,pen)
	center("調整は分解画面だけに反映。元の設定は変わりません。",357,549,15,sub)
	words("煙と流れ",747,101,21,txt,true)
	inkbutton("tune",1093,84,148,36,"分解へ戻る",true,15,"U")
	for j in 5:
		inkbutton("tab/"+str(j),747+100*j,136,94,36,v.NAMES[j],sel==j,15)
	var form=v.list_rows()
	for j in 6:
		var a=form[j]
		var y=205.+46.*j
		var value:float=v.datum(cfg,a[1])
		var k=(value-a[2])/(a[3]-a[2])
		var reset=(v.datum(v.original[host.medium],a[1])-a[2])/(a[3]-a[2])
		var tag_id="slider/"+str(j)
		var col:Color=(MINT if host.mood else Color("137772")) if over==tag_id or j==v.slider else pen
		var x0:float=v.LEFT
		var x1:float=v.RIGHT
		var here:=lerpf(x0,x1,clampf(k,0.,1.))
		words(a[0],748,y-1,16,txt)
		draw_line(Vector2(x0,y),Vector2(x1,y),Color(pen,.29),5,true)
		draw_line(Vector2(x0,y),Vector2(here,y),col,5,true)
		lozenge(lerpf(x0,x1,reset),y+9,2.8,sub)
		draw_circle(Vector2(here,y),8.3,col,true,-1.,true)
		draw_circle(Vector2(here,y),4.2,PURE,true,-1.,true)
		center(v.label(value,a[5]),1212,y-1,14,txt)
		targets.append([Rect2(x0-12,y-19,x1-x0+24,38),tag_id])
	var hint="◆ は初期値。発生と消散は各部の周期に対する割合です。"
	if sel==1:hint="◆ は初期値。粒子の数は等倍での上限です。"
	if sel>1:hint="◆ は初期値。横は右、縦は下にいくほど正の値です。"
	words(hint,747,485,15,sub)
	inkbutton("defaults",747,517,227,39,"この材質を初期値へ",false,15)
	inkbutton("copy",985,517,256,39,"コピーしました" if v.copied else "設定をコピー   JSON",v.copied,15)

func cutaway():
	if host.tune.enabled:
		tuner()
		return
	center("描画の分解",357,95,22,txt,true)
	motif(357.,116.,144.,pen)
	center("各層を表示・非表示にして確かめます",357,549,16,sub)
	words("描画レイヤー",747,103,21,txt,true)
	inkbutton("tune",938,85,141,34,"流れの調整",false,15,"U")
	inkbutton("all",1092,85,152,34,"分解一覧",false,15,"O")
	for i in 7:
		var x:=747+(i%2)*252
		var y:=135+(i>>1)*44
		var on:bool=(host.chosen_layers&(1<<i))!=0
		inkbutton("cut/"+str(i),x,y,163,36,Rig.LABELS[i],on,16,"●" if on else "－")
		inkbutton("only/"+str(i),x+168,y,73,36,"単独",false,14)
	inkbutton("reset",999,267,241,36,"全項目を元に戻す",false,15)
	words("流れの技術",747,336,20,txt,true)
	for i in 5:
		inkbutton("fx/"+str(i),747+i*100,363,95,36,FEATURES[i],(host.chosen_effects&(1<<i))!=0,15,"",MINT)
	for j in 4:
		inkbutton("bank/"+str(j),747+j*125,416,120,36,Rig.PHASES[j],host.pair==j,15)
	words("材質の試作",747,489,20,txt,true)
	for i in 4:inkbutton("medium/"+str(i),747+i*125,517,120,39,host.deck.settings[i].name,host.medium==i,16)

func folio():
	for i in 8:
		var title:String=Rig.LABELS[i] if i<7 else "合成"
		var x:=160+320*(i%4)
		var y:=283+244*(i>>2)
		center("%02d    "%(i+1)+title,x,y,17,txt,true)
		if not cinema_active():targets.append([Rect2(x-132,y-175,264,196),"only/"+str(i)])
	if not cinema_active():inkbutton("all",560,541,160,33,"個別の調整へ",false,14,"O")

func wilderness():
	var group:bool=host.stage==host.DENSITY
	var where:String=host.WOODS[host.variant] if host.field_follows and not group else host.SOURCES[host.variant]
	var z:float=host.SCALES[host.zoom]
	var magnification=("%.1f" % z).trim_suffix(".0")
	if host.paired:
		draw_rect(Rect2(638,63,4,522),DEEP)
		draw_line(Vector2(640,63),Vector2(640,585),GOLD,1.)
		var y:=84. if cinema_active() else 129.
		for j in 2:
			tag(Rect2(24+640*j,y,241,36),("改良前    39efde5" if j==0 else "改良後    第 2 段階")+"   /   "+magnification+" 倍",PURE if j==0 else GOLD,16)
		if cinema_active():return
	if cinema_active():
		tag(Rect2(26,84,228,36),where+"    "+magnification+" 倍",PURE,16)
		return
	for i in 4:
		inkbutton("mode/"+str(i),21+i*105.,79,98,35,MODE_NAMES[i],i==host.mode and not host.paired,15)
	if group:
		for i in 4:inkbutton("count/"+str(i),454+i*91,79,84,35,str(host.SIZES[i])+" 体",host.count==i,15)
		inkbutton("eco",852,79,122,35,"C 軽量",host.compact and host.mode==3,15,"I")
		inkbutton("zoom/"+("0" if z==1. else "1"),986,79,127,35,"個体 ×"+magnification,z<1.,15)
		inkbutton("field",1122,79,138,35,host.SOURCES[host.variant],false,15)
		var calls:=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
		var txt1="%d 体　 / 　離煙 %d　 / 　描画 %d 回　 / 　" % [host.people,host.particles,calls]+("約 %.1f ms"%(1000./host.current_fps) if host.current_fps>=1. else "計測中")
		tag(Rect2(26,527,551,37),txt1,PURE,16)
		if host.compact and host.mode==3:tag(Rect2(596,527,179,37),"まとめ描き" if host.packed else "個別描画",GOLD,15)
	else:
		for i in 4:inkbutton("zoom/"+str(i),455+i*80,79,74,35,["0.5×","等倍","2×","3×"][i],host.zoom==i,15)
		inkbutton("field",805,79,129,35,where,false,15,"X")
		inkbutton("others",942,79,111,35,"既存4体",host.show_others and not host.paired,15,"N")
		inkbutton("cam",1061,79,112,35,"広域" if host.field_follows else "固定",host.field_follows,15,"E")
		inkbutton("home",1181,79,77,35,"中央",false,15)
		tag(Rect2(26,527,494,37),"WASD・クリックで移動  /  E で背景切替  /  ホイールで倍率",PURE,15)
		inkbutton("dual",1020,527,234,37,"1体に戻る" if host.paired else "野外で新旧比較",host.paired,16,"C")

func route():
	if not host.show_arrows or host.stage not in [host.COMPARE,host.CYCLES]:return
	var body=host.bodies[host.used[1 if host.stage==host.COMPARE else 0]]
	if not body.enabled:return
	var d=host.clock.direction
	if host.clock.fading>.001 and absf(host.clock.turn_span)>.001:return
	var offset:Vector2=body.position+body.radius*(Vector2(body.head.x,body.head.y)-host.deck.pose[d])
	for i in 3:
		if host.stage==host.CYCLES and i!=host.track:continue
		# Keep both path guides during hand-over. A hard switch here
		# would falsely suggest a one-frame change in the animal.
		var a:float=body.ages[i*2].w
		var b:float=body.ages[i*2+1].w
		for j in 2:
			var alpha:=clampf((a if j==0 else b)/maxf(.30,a+b),0.,1.)
			if alpha<.035:continue
			var data=host.deck.tracks[d][i*2+j]
			var xy=PackedVector2Array()
			var n:=int(data.size()/2)
			var last:=floori(n*[.78,.82,.86][i])
			for k in range(floori(n*.21),last):
				var p=Vector2(data[2*k],data[2*k+1])
				if i==0:p.y+=.061
				if i==2:
					var dist:Vector2=p-host.deck.pose[d]
					p-=dist*.093*smoothstep(.05,.41,dist.length())
				xy.append(offset+(p-Book.PIN)*body.radius)
			var tip=xy[-1]
			var delta=tip-xy[-2]
			if delta.length()<.25:continue
			var scale_hint:float=clampf(body.radius/570.,.56,1.)
			var tails=PackedVector2Array([tip-delta.normalized().rotated(.64)*14*scale_hint,tip,tip-delta.normalized().rotated(-.64)*14*scale_hint])
			for path in [xy,tails]:
				draw_polyline(path,Color("2a1136",.40*alpha),6.3*scale_hint,true)
				draw_polyline(path,Color("fff9ec",.93*alpha),3.3*scale_hint,true)

func legend():
	draw_rect(Rect2(0,0,1280,720),Color("170f20",.81))
	rectangle(Rect2(163,84,954,540),BAR,Color("b8806e"),18)
	mark(214,140,20,GOLD)
	words("ケムリウロ　流動観察室",253,139,28,GOLD,true)
	inkbutton("back",963,119,115,38,"閉じる",true,16,"Esc")
	var rows=[
	["V    T    G","新旧比較、3方式、8方向。視点と経過時間をそろえて再生します。"],
	["B    L    O    U","煙の交代を 1/4 速で表示、層の切り替え、7層の一覧、流れの調整。"],
	["F    M","野外を移動、または同時に表示する数を変更。J で旧版、K で改良版。"],
	["1 ～ 7    P","動作を選択。P ですべての動作を順に再生します。"],
	["← →    R    Y","向きの変更、自動周回、新旧比較や煙の交代に流路を表示。"],
	["Space    ,    .","一時停止、1/30 秒戻す・進める。Q で 1/4 速と等速を切り替えます。"],
	["Tab    Z    H","表示倍率、明暗、操作部の表示。Esc で操作部を戻します。"],
	["野外","WASD・クリックで移動。E 広域と固定、X 場所、N 既存4体、C 新旧比較。"]]
	for i in rows.size():
		var y:=201+i*48
		draw_line(Vector2(206,y-23),Vector2(1071,y-23),Color(LINE,.55))
		words(rows[i][0],209,y,17,MINT)
		words(rows[i][1],376,y,16,PURE)

func _draw():
	if not host:return
	targets.clear()
	stage=host.stage
	txt=Color("ffebcc") if host.mood else INK
	sub=Color("edc7ab") if host.mood else Color("684039")
	pen=Color("e3ac77") if host.mood else Color("af6945")
	if host.hide_ui and not host.cinema:
		if host.help:legend()
		return
	top()
	match stage:
		0:compare()
		1:alternatives()
		2:compass()
		3:banks()
		4:cutaway()
		5,6:wilderness()
		7:folio()
	route()
	if cinema_active():cinema_footer()
	else:keyline()
	if host.help:
		targets.clear()
		legend()

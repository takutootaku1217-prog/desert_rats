extends RefCounted
## A paused illustrated leaf opened from the existing expedition map.
## Draw from the notebook alone: this view cannot inspect a living animal.
const Log = preload("sightings.gd")
const Life = preload("res://living_art/living.gd")
const Names = Log.Ecology.SPECIES
const Size = {"hare":2.42, "bug":3.10, "boar":2.39, "neck":1.39, "goat":2.11, "glider":3.05}
const Sketch = {
	"hare":["赤実のそばで、長い耳に注目。","いっせいに走り出したら、近くで狩りが始まったのかも。"],
	"boar":["鼻先で土を返し、低い木の葉をかじる。","こちらから手を出さなければ、おとなしい。"],
	"goat":["角を下げたら、正面から離れよう。","突進には横へ。大岩にぶつかると、足が止まる。"],
	"bug":["赤い道すじが見えたら、横によけよう。","弱っているほど、食料で仲間になりやすい。"],
	"neck":["高い枝の葉が好き。鼻で押されてもケガはしない。","観察した相手に食料を４つ。戦わず仲間にできる。"],
	"glider":["小さな獲物を追う。体を低くしたら飛びかかる合図。","飛びかかりは横へ。かみつきは丸い印の外へ。"]}
const Help = {
	"bug":"掘る人についていくと、岩に当たる一打が強くなる。",
	"neck":"一緒に歩くと、見える所の赤実を鼻先で知らせる。"}
const LEAF=Color("183c39")
const JADE=Color("93e7bd")
const CREAM=Color("fff3d7")
const AMBER=Color("ffce77")
const BRASS=Color("b29a60")
const DARK=Color("102c2e")
var kind:=""
var offset:=0
var notes:=false

func select(choice:String,entries:Dictionary):
	notes=false
	if entries.has(choice):kind=choice
	elif not entries.has(kind):kind="" if entries.is_empty() else entries.keys()[0]
	offset=0

func _caption(flags:int)->String:
	if flags&Log.JOINED:return "仲間になった"
	if flags&Log.STUDIED:return "観察した"
	return "見つけた"

func _special(key:String,flags:int)->String:
	if flags&Log.RARE:
		if key=="bug":return "金殻・琥珀斑" if flags&Log.STRIPE else "金殻"
		return Log.Ecology.MARKS.get(key,"金毛")
	return "琥珀斑" if flags&Log.STRIPE else ""

func _portrait(c:Node2D,key:String,pos:Vector2,factor:float):
	var width:=60.*factor
	c.draw_set_transform(pos,0.,Vector2(width,width*.16))
	c.draw_circle(Vector2.ZERO,1.,Color("020e1399"))
	c.draw_set_transform(Vector2.ZERO)
	Life.draw(c,key,pos,7,Size[key]*factor,"idle",.22)

func _clues(ui,clues:Array):
	# Only the place and the report seen by the crew. No target or live map link.
	ui.plate(Rect2(173,136,934,513),LEAF)
	ui.txt(Vector2(199,179),"見つけた手がかり",23,AMBER)
	ui.txt(Vector2(762,178),"新しいものから５つまで",17,JADE,316,HORIZONTAL_ALIGNMENT_RIGHT)
	ui.txt(Vector2(199,216),"見つけたときの記録です。今もそこにいるとはかぎりません。",18,CREAM,880)
	ui.c.draw_rect(Rect2(191,237,898,38),DARK)
	ui.txt(Vector2(253,262),"見つけた場所",17,JADE)
	ui.txt(Vector2(466,262),"残っていたもの",17,JADE)
	for i in clues.size():
		var y:=316+i*65
		if i>0:ui.c.draw_line(Vector2(198,y-40),Vector2(1081,y-40),ui.EDGE)
		ui.txt(Vector2(199,y),"%02d"%(i+1),16,JADE,38,HORIZONTAL_ALIGNMENT_CENTER)
		ui.txt(Vector2(253,y),clues[i][0],19,AMBER,202)
		ui.txt(Vector2(466,y),clues[i][1],19,CREAM,612)
	ui.txt(Vector2(199,626),"その場所に行ったら、地面の足あとをたどってみよう。",17,JADE,880)

func draw(ui):
	var entries:Dictionary=ui.f.wild.notebook.entries
	var clues:Array=ui.f.wild.notebook.clues
	var c:Node2D=ui.c
	ui.plate(Rect2(147,38,986,642),Color("0e2729fe"),BRASS)
	ui.txt(Vector2(183,87),"翡翠の谷　生き物の野帳",25,AMBER)
	ui.txt(Vector2(486,85),"生き物 %d 種"%entries.size(),18,JADE,139)
	if not clues.is_empty():
		ui.btn(Rect2(632,55,158,44),"生き物に戻る" if notes else "手がかり %d"%clues.size(),"clues",false,AMBER)
	ui.btn(Rect2(801,55,163,44),"地図に戻る","back_map",false,JADE)
	ui.btn(Rect2(975,55,132,44),"閉じる","close")
	c.draw_line(Vector2(172,115),Vector2(1108,115),BRASS)
	if notes and not clues.is_empty():
		_clues(ui,clues)
		return
	if entries.is_empty():
		ui.txt(Vector2(187,311),"まだ生き物の姿を見ていません",24,CREAM,905,HORIZONTAL_ALIGNMENT_CENTER)
		var hint:="仲間と歩いて、生き物を見つけよう。" if clues.is_empty() else "上の「手がかり」を開いて、足あとを探しに行こう。"
		ui.txt(Vector2(187,377),hint,19,JADE,905,HORIZONTAL_ALIGNMENT_CENTER)
		return
	var y:=136
	for key:String in entries:
		var r:=Rect2(173,y,297,79)
		ui.regions["animal."+key]=r
		var flags:int=entries[key][1]
		var lit:=r.has_point(ui.f.mouse)
		var selected:=key==kind
		ui.plate(r,Color("315653") if selected or lit else LEAF,AMBER if selected else (CREAM if lit else ui.EDGE))
		if selected:c.draw_rect(Rect2(173,y,5,79),AMBER)
		_portrait(c,key,Vector2(220,y+58),.35)
		ui.txt(Vector2(269,y+32),Names[key],19,CREAM,168)
		ui.txt(Vector2(269,y+60),_caption(flags),16,JADE)
		if flags&(Log.RARE|Log.STRIPE):ui.txt(Vector2(435,y+59),"★",18,AMBER)
		y+=87
	if not entries.has(kind):return
	var row:Array=entries[kind]
	var flags:int=row[1]
	ui.plate(Rect2(493,136,613,513),LEAF)
	ui.plate(Rect2(516,157,564,184),Color("264b43"),Color("456455"))
	_portrait(c,kind,Vector2(654,305),1.27)
	ui.txt(Vector2(782,212),Names[kind],26,CREAM,285)
	ui.txt(Vector2(782,253),_caption(flags),19,JADE)
	var mark:=_special(kind,flags)
	if mark!="":ui.txt(Vector2(782,300),"★ "+mark+" も発見",18,AMBER,288)
	ui.txt(Vector2(520,381),"見かけた場所",20,AMBER)
	# Old records share a single district mask for both kinds of markings.
	var both:bool=kind=="bug" and (flags&Log.RARE)!=0 and (flags&Log.STRIPE)!=0
	var legend:="★はどちらかを見た場所。今もいるとはかぎりません" if both else "今いる場所とはかぎりません"
	ui.txt(Vector2(679,381),legend,16,JADE,403)
	var areas:Array=[]
	for j in Log.Sites.NAMES.size():
		var mask:=1<<j
		if row[0]&mask:areas.append(("★ " if row[2]&mask else "")+Log.Sites.NAMES[j])
	if areas.is_empty():ui.txt(Vector2(520,433),"この探検より前の記録　場所は不明",17,CREAM)
	var pages:=maxi(1,ceili(areas.size()/4.))
	offset=posmod(offset,pages)
	for j in mini(4,areas.size()-offset*4):
		var name:String=areas[offset*4+j]
		ui.txt(Vector2(521+j%2*210,420+floori(j/2.)*32),name,18,AMBER if name.begins_with("★") else CREAM,207)
	if pages>1:ui.btn(Rect2(947,400,134,46),"次へ %d / %d"%[offset+1,pages],"animal_more",false,JADE,16)
	c.draw_line(Vector2(517,474),Vector2(1082,474),ui.EDGE)
	ui.txt(Vector2(520,511),Sketch[kind][0],18,CREAM,565)
	if flags&(Log.STUDIED|Log.JOINED):
		ui.txt(Vector2(520,553),Sketch[kind][1],18,JADE,565)
		if flags&Log.JOINED:ui.txt(Vector2(520,611),Help[kind],18,AMBER,565)
	else:
		ui.txt(Vector2(520,569),"もっと知るには",17,AMBER)
		ui.txt(Vector2(520,604),"２人とも少し離れ、相手を左クリック。２秒ほど見守ろう。",17,JADE,564)

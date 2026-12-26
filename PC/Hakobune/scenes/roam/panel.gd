extends RefCounted
## The field pauses while this book is open. Only the crew marked on the left
## receive orders. Direct control and the recipient of a job are independent.
const FRAME := Rect2(140, 44, 1000, 632)
const INK := Color("112f32")
const DEEP := Color("0b2327")
const PAPER := Color("fff6db")
const AMBER := Color("ffcf75")
const MINT := Color("99e9ca")
const FAINT := Color("bed7ce")
const LINE := Color("416963")
const SAND := Color("f3ac83")
const TABS := ["仕事", "戦う時", "集める", "装備・設置", "操作のヒント"]
const ROLE := ["追従", "待機", "自動作業", "自由行動", "運搬", "護衛", "舟へ帰還", "再開"]
const TASK := [
	["ついていく", "もう１人と歩く"],
	["待つ", "今の仕事を中断"],
	["近くで作業", "この辺で見つけた物"],
	["自由に作業", "広い範囲で見つけた物"],
	["荷物を運ぶ", "箱の中身を舟へ"],
	["付きそう", "もう１人を護衛し続ける"],
	["舟へ行く", "荷を持って舟へ"],
	["再開する", "中断した仕事に戻る"],
]
const POLICY := ["積極攻撃", "中立", "護衛", "無抵抗", "逃げろ"]
const RULES := [
	["先に攻撃", "近くの生き物に向かう。餌付け中は見守る"],
	["身を守る", "自分を狙う敵にだけ反撃し、仕事に戻る"],
	["仲間を守る", "仕事の近くで、仲間を狙う敵にも反撃する"],
	["戦わない", "反撃せず、敵の攻撃をよける"],
	["逃げる", "荷を持って舟に逃げる。再開で仕事に戻る"],
]
const MODE := ["選んだ人", "おまかせ", "手分け", "荷車", "集荷箱"]
const EFFECT := [
	"選んだ人が、指定した木や岩だけを採って舟へ運びます。",
	"選んだ人にかかわらず、得意な１人が取りに行きます。",
	"選んだ人が、指定した場所の周りで同じ素材を集めます。",
	"２人で分担。近くの箱から荷車でまとめて運ぶ。遠い鉱脈に。",
	"２人で分担。箱から人の足で運ぶ。荷車が通れない道に。",
]
const FACES := [
	preload("res://nezu_all/d_frames.tres"),
	preload("res://scenes/crew_motion/art/goggles.tres"),
]
var f
var page := 0
var _buttons := []
var _known := {}
var _wanted := -1
var _amount := 3

func _init(field):
	f = field

func show(section: int = 0) -> void:
	f.menu = "orders"
	page = clampi(section, 0, TABS.size()-1)
	_buttons.clear()
	# Show the remembered resource types only. Never query off-screen stock,
	# paths to hidden deposits or positions of moving targets for this list.
	_known.clear()
	for s in f.nodes.all:
		if s.known and s.item >= 0:
			_known[s.item] = int(_known.get(s.item, 0)) + (0 if s.get("seen_empty",false) else 1)
	if not _known.has(_wanted):
		_wanted = -1 if _known.is_empty() else int(_known.keys()[0])

func click(p: Vector2) -> void:
	if not FRAME.has_point(p):
		f.menu = ""
		return
	for b in _buttons:
		if not b.rect.has_point(p):
			continue
		# Do not retain actions from another page through a rapid double click.
		_buttons = []
		match b.action:
			"close": f.menu = ""
			"tab": page = b.arg
			"scope": f.set_mask(b.arg)
			"pilot": f.set_active(b.arg)
			"mode": f.mode = b.arg
			"item": _wanted = b.arg
			"count": _amount = clampi(_amount + b.arg, 1, 99)
			"goal":
				f.menu = ""
				f.jobs.set_target(f.mask, _wanted, _amount)
			"role":
				f.menu = ""
				f.jobs.set_role(f.mask, ROLE[b.arg])
			"policy":
				f.menu = ""
				f.jobs.set_policy(f.mask, POLICY[b.arg])
			"box":
				f.menu = ""
				f.build_box()
			"bridge":
				f.menu = ""
				f.build_bridge()
			"upgrade":
				f.menu = ""
				f.upgrade(b.arg)
			"mark":
				f.menu = ""
				f.mark()
			"home": f.menu = "return"
		return

func _line(c, text: String, r: Rect2, pt: int = 18, color: Color = PAPER, center: bool = false) -> void:
	var font: Font = f.font
	var size := pt
	while size > 14 and font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT,-1,size).x > r.size.x:
		size -= 1
	if size == 14:
		var shorter := text
		while shorter.length() > 1 and font.get_string_size(shorter,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x > r.size.x:
			shorter = shorter.left(-2) + "…"
		text = shorter
	var top := roundf(r.get_center().y + (font.get_ascent(size)-font.get_descent(size))*0.5)
	c.draw_string(font, Vector2(r.position.x,top),text,HORIZONTAL_ALIGNMENT_CENTER if center else HORIZONTAL_ALIGNMENT_LEFT,r.size.x,size,color)

func _box(c, r: Rect2, fill: Color, edge: Color) -> void:
	c.draw_rect(r,fill)
	c.draw_rect(r,edge,false,1.0)

func _button(c, r: Rect2, title: String, action: String, arg: int = 0, chosen: bool = false, primary: bool = false) -> Color:
	var over := r.has_point(f.mouse as Vector2)
	var accent := AMBER if primary else MINT
	var fill := Color("26494b")
	if over: fill = Color("346265")
	if chosen: fill = Color("1c534b")
	if primary: fill = Color("ffe5a7") if over else AMBER
	_box(c, r, fill, PAPER if over else (accent if chosen or primary else Color("698d85")))
	if chosen: c.draw_rect(Rect2(r.position, Vector2(5,r.size.y)),accent)
	_buttons.append({"rect":r, "action":action, "arg":arg})
	var color := INK if primary else (MINT if chosen else PAPER)
	if not title.is_empty():
		_line(c, title, r.grow(-6),19,color,true)
	return color

func _who() -> String:
	return "全員" if f.mask == 3 else f.crew[0 if f.mask==1 else 1].name

func _footer() -> String:
	if page==0:
		# The scout can look up their partner's next step without first
		# switching pilots. Name that person even in the team view.
		for i in ([0,1] if f.mask!=2 else [1,0]):
			var advice: String = f.ui.work_hint(i)
			if advice.is_empty():continue
			var name: String = f.crew[i].name
			if not (f.mask & (1<<i)):return "左で"+name+"を選ぶ　｜　"+advice
			return name+"　｜　"+advice
	return "左の顔で仕事を頼む人を選ぶ。操作する人は左下か、閉じてから Tab で交代。"

func draw(c: Node2D) -> void:
	_buttons.clear()
	c.draw_rect(Rect2(0,0,1280,720), Color("031619a9"))
	c.draw_rect(Rect2(146,52,1000,632),Color("04101478"))
	_box(c,FRAME,INK,Color("d7b675"))
	c.draw_rect(Rect2(141,45,998,62),DEEP)
	_line(c,"仲間への指示",Rect2(168,54,215,45),26,AMBER)
	_line(c,"操作中　" + str(f.crew[f.active].name), Rect2(410,54,223,45),18,FAINT)
	_line(c,"時間停止中",Rect2(820,54,121,45),16,MINT)
	_button(c,Rect2(963,54,150,44),"戻る　Esc","close")
	for k in TABS.size():
		_button(c,Rect2(168+190*k,119,182,45),TABS[k],"tab",k,page==k)
	c.draw_line(Vector2(436,188),Vector2(436,596),LINE)
	_sidebar(c)
	match page:
		0: _work(c)
		1: _policy(c)
		2: _gather(c)
		3: _gear(c)
		4: _help(c)
	c.draw_line(Vector2(168,610),Vector2(1111,610),LINE)
	_line(c, _footer(), Rect2(168,618,680,45),16,FAINT)
	_button(c,Rect2(868,620,244,44),"全員で駅へ戻る　›","home")

func _sidebar(c) -> void:
	_line(c,"指示する相手",Rect2(168,183,230,34),20,AMBER)
	for i in 2:
		var j: Dictionary = f.crew[i]
		var chosen: bool = (f.mask & (1 << i)) != 0
		var y := 228 + 104 * i
		var ink := _button(c,Rect2(168,y,244,94),"","scope",1<<i,chosen)
		c.draw_circle(Vector2(207,y+31),24,DEEP)
		c.draw_texture_rect_region(FACES[i].get_frame_texture(&"idle_S",0), Rect2(183,y+7,48,48),Rect2(24,17,48,48))
		_line(c, j.name, Rect2(240,y+4,100,32),19,ink)
		_line(c, "✓ 指示" if chosen else "", Rect2(341,y+4,66,32),16,MINT)
		_line(c, f.ui.crew_label(i), Rect2(240,y+33,164,26),16,PAPER)
		_line(c, "HP %d"%ceili(j.hp),Rect2(183,y+60,84,29),15, SAND if j.hp<40 else FAINT)
		_line(c,"バッグ %d / %d"%[j.bag.slots().size(),j.bag.capacity()],Rect2(275,y+60,132,29),15,FAINT)
	_button(c,Rect2(168,436,244,44),"✓ 全員" if f.mask==3 else "全員を選ぶ","scope",3,f.mask==3)
	_line(c,"操作する人を交代",Rect2(168,487,240,32),16,FAINT)
	for i in 2:
		_button(c,Rect2(168+i*126,524,118,46),f.crew[i].name,"pilot",i,i==f.active)

func _work(c) -> void:
	_line(c, _who()+" に仕事を頼む",Rect2(460,180,620,36),21,AMBER)
	for i in TASK.size():
		var x := 460 + (i%2)*330
		var y := 226 + floori(i*0.5)*57
		var on := true
		for j in 2:
			if (f.mask & (1<<j)) and f.crew[j].role != ROLE[i]: on = false
		var ink := _button(c, Rect2(x,y,321,48),"","role",i,on)
		_line(c,TASK[i][0],Rect2(x+13,y,122,48),18,ink)
		_line(c,TASK[i][1],Rect2(x+137,y,178,48),16,FAINT)
	c.draw_line(Vector2(460,462),Vector2(1112,462),LINE)
	_line(c,"木や岩を右クリックした時の集め方",Rect2(460,470,648,34),19,AMBER)
	for i in MODE.size():
		var chosen: bool = i == f.mode
		_button(c, Rect2(460+132*i,510,124,46),("✓ " if chosen else "")+MODE[i],"mode",i,chosen)
	_line(c,EFFECT[f.mode],Rect2(460,562,650,38),17,MINT)

func _policy(c) -> void:
	_line(c,_who() + " の戦い方",Rect2(460,181,648,38),21,AMBER)
	for i in RULES.size():
		var y := 228 + 59*i
		var marked := ""
		for j in f.crew:
			if j.policy == POLICY[i]: marked += str(j.name)+" "
		var ink := _button(c,Rect2(460,y,651,51),"","policy",i,not marked.is_empty())
		_line(c,RULES[i][0],Rect2(474,y,113,51),18,ink)
		_line(c,RULES[i][1],Rect2(588,y,380,51),17,PAPER)
		_line(c,marked,Rect2(978,y,122,51),16,MINT,true)
	_line(c,"右端は今の戦い方。HPが%d以下になると、舟で手当てします。"%FieldOperations.RETREAT_HP,Rect2(460,536,650,30),17,FAINT)
	_line(c,"危険が迫ったら、画面上の「護衛」で応援。安全になると元の仕事に戻ります。",Rect2(460,568,650,30),17,MINT)

func _gather(c) -> void:
	_line(c, "見つけた素材を " + _who() + " に頼む",Rect2(460,180,650,38),21,AMBER)
	if _known.is_empty():
		_line(c,"まだ何も見つかっていません。",Rect2(460,260,650,54),23,PAPER,true)
		_line(c,"谷を歩いて、木や岩に近づいてみましょう。",Rect2(460,318,650,44),18,MINT,true)
		return
	var k := 0
	for item in _known:
		var x := 460 + (k%3)*220
		var y := 224 + floori(k/3.0)*53
		var chosen: bool = item == _wanted
		var ink := _button(c,Rect2(x,y,211,46),"","item",item,chosen)
		c.draw_texture_rect(GameData.item_tex(item),Rect2(x+10,y+7,32,32),false)
		_line(c, ("✓ " if chosen else "")+f.item_name(item),Rect2(x+52,y,152,46),18,ink)
		k+=1
	var available: int = _known[_wanted]
	var found := "前に見た場所　%dか所"%available if available else "もう一度、素材を探してみよう"
	_line(c,found,Rect2(464,436,354,34),17,MINT if available else SAND)
	_line(c, "舟で使える数　%d"%f.stock(_wanted),Rect2(826,436,280,34),17,FAINT)
	_line(c, "舟に届ける目安",Rect2(460,481,163,48),18,PAPER)
	_button(c,Rect2(625,481,46,48),"−","count",-1)
	_line(c,"%d個"%_amount,Rect2(673,481,78,48),21,PAPER,true)
	_button(c,Rect2(753,481,46,48),"＋","count",1)
	if available:
		_button(c, Rect2(819,481,292,48),f.item_name(_wanted)+"を集める","goal",0,false,true)
	else:
		_line(c,"今は頼めません",Rect2(819,481,292,48),18,SAND,true)
	_line(c,"場所は見つけた時の記録です。１か所分まとめて運びます。",Rect2(460,542,650,48),17,FAINT)

func _gear(c) -> void:
	_line(c,"舟の材料を使う",Rect2(460,180,220,38),21,AMBER)
	var i := 0
	for item in [GameData.Item.WOOD, GameData.Item.STONE, GameData.Item.IRON]:
		var x := 720 + i*130
		c.draw_texture_rect(GameData.item_tex(item),Rect2(x,183,34,34),false)
		_line(c, "%s %d"%[f.item_name(item),f.stock(item)],Rect2(x+38,182,88,36),17,PAPER)
		i += 1
	for j in 2:
		var y := 229+j*80
		var person: Dictionary = f.crew[j]
		var bag = person.bag
		var cost: Dictionary = bag.cost()
		var rank: String = ["標準の工具","鉄製ピッケル","澄晶刃"][clampi(f.pick(j),1,3)-1]
		if f.pick(j)==2 and f.main.workers[j].tools.get("mine",-1)==GameData.Item.ADV_PICK: rank="高性能ピッケル"
		if f.boots and f.boot_owner==j: rank+="・磯靴"
		_line(c,"%s　%s"%[person.name,rank],Rect2(461,y,398,31),18,MINT)
		var costs: PackedStringArray = []
		for item in cost:
			costs.append("%s%d"%[f.item_name(item),cost[item]])
		_line(c,"バッグ　%d枠　%s"%[bag.capacity(),"最大" if cost.is_empty() else "必要　"+"・".join(costs)],Rect2(461,y+30,402,28),17,PAPER)
		if not cost.is_empty():
			_button(c,Rect2(869,y+5,242,46),"バッグを%d枠に広げる"%bag.SIZES[bag.level+1],"upgrade",j)
	c.draw_line(Vector2(460,384),Vector2(1110,384),LINE)
	for m in 2:
		var y := 402 + 74*m
		var icon := GameData.Item.STORAGE_BOX if m==0 else GameData.Item.WOOD
		c.draw_texture_rect(GameData.item_tex(icon),Rect2(461,y+7,36,36),false)
		var label := "集めた荷物をまとめる" if m==0 else "みんなの近道をつくる"
		_line(c,label,Rect2(507,y-7,347,35),18,MINT)
		_line(c,str(f.build_hint(m==0)),Rect2(507,y+23,379,34),17,PAPER)
		_button(c,Rect2(898,y,213,48),"箱を置く" if m==0 else "橋をかける","box" if m==0 else "bridge")
	_line(c,"操作中の %s の近くに設置します。"%f.crew[f.active].name, Rect2(460,552,650,38),17,FAINT)

func _help(c) -> void:
	_line(c,"探索のヒント",Rect2(460,180,425,39),21,AMBER)
	_button(c,Rect2(910,180,201,43),"目印をつける","mark")
	var rows := [
		["W A S D","歩くと仕事を中断。「再開」で戻ります"],
		["左クリック","仲間や物を選ぶ。加入した生き物には同行先を指示"],
		["右クリック","歩く・採取・攻撃。Ctrl＋右で歩くだけ"],
		["左ドラッグ／Shift＋右","仲間をまとめて選ぶ　／　次の行動を予約"],
		["E　／　Space","近くを順に調べる・拾う　／　よける"],
		["M　／　ホイール","地図を見る　／　拡大・縮小"],
		["中ボタンをドラッグ","見回す。未探索の場所は歩くまで見えません"],
		["Q　／　Esc","指示を出す　／　戻る"],
	]
	for i in rows.size():
		var y := 234+i*45
		c.draw_rect(Rect2(460,y,193,39),DEEP)
		_line(c,rows[i][0],Rect2(465,y,183,39),17,MINT,true)
		_line(c,rows[i][1],Rect2(670,y,440,39),17,PAPER)

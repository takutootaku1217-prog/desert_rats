extends Node
## Disposable crew and terrain. Use the live frontier and the real contact
## geometry, weapons and workers. A drill has no return/save adapter.
const Field=preload("frontier.gd")
const ARENA:=Vector2(540,5900)
const MODES:=["防御比較","集団戦","救護"]
const TIPS:=[
	"赤い予告を見て防御 G　下の A / B で同じ初期配置に戻る",
	"左ドラッグで味方選択　右ドラッグで配置　攻撃で敵を囲む",
	"モモを選択 → 回復 → 味方をクリック・囲む・全員"]
var game
var field
var layer:=CanvasLayer.new()
var paused:=true
var mode:=0
var first:=[-1.,-1.]
var measured:=false
var automatic:=false

func _ready():
	# Suppress SaveUI's startup dialog only for synchronous construction.
	# Do not leave a global save override installed when F1 suspends us.
	var disabled:=SaveGame.disabled
	var skip:=SaveUI.skip_start_once
	SaveGame.disabled=true
	game=preload("res://scenes/main.tscn").instantiate()
	add_child(game)
	SaveGame.disabled=disabled
	SaveUI.skip_start_once=skip
	game.director.enabled=false
	game.set_meta("range_origin_seed",12456)
	game.workers[1].char_name="ニコ"
	var extra:=Worker.new()
	extra.setup(game,"射手","grey",game.workers[0].priorities,3)
	extra.weapon=GameData.Item.RIFLE
	game.add_child(extra)
	game.workers.append(extra)
	game.visible=false
	_disable(game)
	layer.layer=250
	add_child(layer)
	_build()

func _disable(node:Node):
	node.process_mode=Node.PROCESS_MODE_DISABLED
	if node is CanvasLayer:node.visible=false
	for child in node.get_children():_disable(child)

func _bug(offset:Vector2,aggressive:bool):
	var wild=field.wild
	var k:int=wild._spawn("bug",ARENA+offset,-1,true)
	var m:Dictionary=wild.all[k]
	m.ready=true
	m.known=true
	m.aggressive=aggressive
	m.temper="執念深い" if aggressive else "巣守り"
	m.hunger=.12
	m.duration=120.
	m.speed=74.
	m.power=1.
	m.sense=235. if aggressive else 105.
	m.facing=2
	wild.awake.append(k)

func _build():
	if field:field.free()
	field=Field.new()
	field.drill=self
	field.tactics.automatic=automatic
	field.prepare(game)
	layer.add_child(field)
	field.tracking=false
	field.camera=ARENA
	field.zoom=1.55
	field.active=2 if mode==2 else 1
	field.mask=1<<field.active
	paused=true
	measured=false
	for m in field.wild.all:m.dead=true
	field.wild.awake.clear()
	field.wild.rng.seed=32041
	field.nodes.all.clear()
	field.nodes.timers.clear()
	field.nodes.bins.clear()
	field.nodes.loose_rows.clear()
	var offsets:=[Vector2(-199,-67),Vector2(-44,18),Vector2(-205,94),Vector2(-278,12)]
	if mode==1:offsets=[Vector2(-124,-53),Vector2(-124,77),Vector2(-243,77),Vector2(-243,-53)]
	if mode==2:offsets=[Vector2(100,-58),Vector2(185,59),Vector2(-203,20),Vector2(6,86)]
	for i in field.crew.size():
		var c:Dictionary=field.crew[i]
		c.pos=ARENA+offsets[i]
		c.face=Vector2.RIGHT
		c.hp=[76.,52.,100.,83.][i] if mode==2 else 100.
		c.status="位置維持"
		field.display.last[i]=c.pos
		field.wild.previous[i]=c.pos
	field.jobs.set_role(15,"位置維持")
	if mode==0:_bug(Vector2(166,18),true)
	elif mode==1:
		_bug(Vector2(145,-68),false)
		_bug(Vector2(94,25),true)
		_bug(Vector2(185,100),false)
	field.fog.update()
	print("PRACTICE ready ",mode," auto=",automatic," center=",ARENA)

func reset():
	if field.closing:return
	automatic=field.tactics.automatic
	field.closing=true
	paused=true
	call_deferred("_build")

func hit(i:int,raw:float,actual:float):
	if mode!=0 or i!=1 or measured:return
	measured=true
	first[int(automatic)]=actual
	print("PRACTICE first mode=","B" if automatic else "A"," incoming=",raw," damage=",actual," t=",snappedf(field.clock,.01))

func key(k:int)->bool:
	if field.menu!="":return false
	match k:
		KEY_P:return act("play")
		KEY_BACKSPACE:return act("reset")
		KEY_B:
			field.ui.act("defense")
			return true
	return false

func act(command:String)->bool:
	match command:
		"play":
			paused=not paused
			print("PRACTICE pause=",paused," mode=",mode)
		"reset":reset()
		"drill0","drill1","drill2":
			mode=int(command.right(1))
			reset()
		_:return false
	return true

func _score(index:int)->String:
	return "─" if first[index]<0 else "%.1f"%first[index]

func top(u):
	u.plate(Rect2(16,14,178,49),u.INK,u.GOLD)
	u.txt(Vector2(32,46),"戦闘演習",20,u.GOLD)
	u.txt(Vector2(125,45),"F1 戻る",14,u.MINT)
	for i in MODES.size():
		u.btn(Rect2(204+i*106,14,100,49),MODES[i],"drill%d"%i,mode==i,u.MINT,17)
	u.plate(Rect2(529,14,436,49))
	var label:="ニコの初撃被害　 A  %s　 /　 B  %s"%[_score(0),_score(1)]
	if mode!=0:label="　".join(field.crew.map(func(c):return c.name+" "+str(ceili(c.hp))))
	u.txt(Vector2(537,46),label,17,u.PAPER,420,HORIZONTAL_ALIGNMENT_CENTER)
	u.btn(Rect2(976,14,130,49),"やり直す","reset",false,u.GOLD,17)
	u.btn(Rect2(1117,14,147,49),"開始  P" if paused else "一時停止  P","play",paused,u.GOLD,18)
	var hint:String=TIPS[mode]
	var tip:String=u.combat.hover()
	if tip:hint=tip
	if field.clock<field.until:hint=field.headline
	if field.pending!="":hint=u.combat.hint()
	if mode==0 and not paused and field.pending=="":
		var m:Dictionary=field.wild.all[-1]
		if m.state=="warn":
			hint="突進予告　" + ("B　自動で防御" if automatic else "A　防御ボタン または G で構える")
	var rect:=Rect2(276,76,728,40)
	u.plate(rect,u.INK,u.EDGE)
	u.txt(Vector2(284,103),hint,17,u.MINT,712,HORIZONTAL_ALIGNMENT_CENTER)
	u.regions["drill_hint"]=rect

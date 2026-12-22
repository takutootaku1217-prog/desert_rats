extends Node2D

const MOTION := preload("res://scenes/canyon/components/quarry_mining_visual.gd")
const FONT = preload("res://scenes/quarry_8dir/art/ui.otf")
const DIR := ["南","南東","東","北東","北","北西","西","南西"]
const ENG := ["S","SE","E","NE","N","NW","W","SW"]
const HIT := [Vector2(52,116),Vector2(87,111),Vector2(103,96),Vector2(94,79),Vector2(98,75),Vector2(33,79),Vector2(24,96),Vector2(40,111)]
const FACE := [Vector2(0,1),Vector2(0.85,0.53),Vector2(1,0),Vector2(0.85,-0.53),Vector2(0,-1),Vector2(-0.85,-0.53),Vector2(-1,0),Vector2(-0.85,0.53)]
const POSE := [0,0,0,0,1,1,1,2,2,2,2,2,2,3,4,4,4,5,5,6,6,7,7,7]
const PIVOT := Vector2(64,100)
# Nico impact points after the authored foot-anchor normalization.
const NIKO_HIT := [Vector2(72,102),Vector2(97,103),Vector2(107,101),Vector2(97,99),Vector2(88,96),Vector2(30,99),Vector2(20,101),Vector2(30,103)]
const AVATARS := ["黄色目","フードのニコ"]
const ACTIONS := ["待機","歩行","運搬","採掘"]
const PERIOD := 1.0
const CONTACT := 14.0/24.0
const SIZE := Vector2(1280,720)
const WORLD := Rect2(24,108,896,535)
const CAR := Vector2(220,523)
const ROAD := Vector2(460,516)
const ROAD_W := Vector2(414,516)
const ROAD_E := Vector2(507,516)
const ROCKS := [Vector2(377,371),Vector2(650,302),Vector2(742,214)]
const NAMES := ["石","鉄鉱石","硬い鉄鉱脈"]
const MAT_FOR := [0,1,1]
const CARGO_LIMIT := 12

var textures: Array[Texture2D] = []
var remaining: Array[int] = [8,8,8]
var ground: Array[int] = [0,0]
var cargo: Array[int] = [0,0]
var bank: Array[int] = [0,0]
var made_iron := false
var at_base := true
var lens := false
var avatar := 0
var gallery_avatar := 0
var gallery_action := 3
var detail := -1
var road_blocked := false
var haul_waiting := false
var cargo_limit := CARGO_LIMIT
var miner_facing := 2
var porter_facing := 2
var miner_walk := false
var porter_walk := false
var node_index := 0
var heading := 2
var clock := 0.0
var world_time := 0.0
var single := -1.0
var demo_loop := false
var paused := false
var phase := 0
var status := "石を選んで採掘。地面 → 車載 → 倉庫を確認。"
var miner := Vector2(290,450)
var mark := Vector2.ZERO
var porter := CAR
var ledger: Array[Dictionary] = []
var bill := 0
var seeds: Array[Dictionary] = []
var drops: Array[Dictionary] = []
var holding: Dictionary = {}
var retreat := false
var record := false
var rec_clock := 0.0
var rec_step := 0
var ending := 0.0

func _ready() -> void:
	for filename in ["stone","ore","ingot"]:
		textures.append(load("res://scenes/quarry_8dir/art/%s.png" % filename) as Texture2D)
	var rng := RandomNumberGenerator.new()
	rng.seed = 910443
	for i in range(440):
		seeds.append({"p":Vector2(rng.randf_range(36,908),rng.randf_range(121,630)), "t":rng.randi_range(0,99),"n":rng.randi_range(0,3)})
	record = "--demo" in OS.get_cmdline_user_args()
	set_process(not "--test" in OS.get_cmdline_user_args())

func start(the_node: int) -> bool:
	if the_node < 0 or the_node >= ROCKS.size() or phase != 0 or retreat:
		return false
	if remaining[the_node] <= 0:
		status = "鉱脈は掘り切った。"
		return false
	if the_node == 2 and not made_iron:
		status = "硬い鉱脈には鉄製ピッケルが必要。"
		return false
	node_index = the_node
	if phase == 0 and cargo[0]+cargo[1]+ground[0]+ground[1]+holding.get("amount",0) >= cargo_limit:
		status = "車載枠がいっぱい。回収して帰還しよう。"
		return false
	mark = mining_stance(node_index,avatar,heading)
	clock = 0.0
	phase = 1
	at_base = false
	status = "%sへ移動中" % NAMES[node_index]
	return true

func produce() -> void:
	var kind: int = MAT_FOR[node_index]
	var used: int = cargo[0]+cargo[1]+ground[0]+ground[1]+int(holding.get("amount",0))
	var n := mini(mini(2 if made_iron else 1, cargo_limit-used),remaining[node_index])
	if n <= 0:
		return
	ground[kind] += n
	remaining[node_index] -= n
	var p: Vector2 = ROCKS[node_index]+Vector2(-3,18)
	drops.push_back({"type":kind,"amount":n,"p":p,"age":0.0})
	ledger.push_back({"event":"impact","dir":ENG[heading],"kind":kind,"n":n})
	status = "%s ×%d が足元に落ちた" % [NAMES[kind],n]

func order_return() -> void:
	if retreat:
		return
	retreat = true
	if phase == 1 or (phase == 2 and clock < CONTACT):
		phase = 0
		clock = 0
	status = "採掘を止めた。積み込み後に帰還。"

func upgrade() -> bool:
	if not at_base or retreat or phase != 0 or bank[1] < 3 or made_iron:
		return false
	bank[1] -= 3
	bill += 3
	ledger.push_back({"event":"upgrade","ore_spent":3})
	made_iron = true
	status = "鉄製ピッケル装備：採掘 +1／硬い鉱脈に対応"
	return true

func hit_for(style: int, h: int) -> Vector2:
	return NIKO_HIT[h] if style == MOTION.NIKO else HIT[h]

func mining_contact(index: int, h: int) -> Vector2:
	return ROCKS[index]-FACE[h]*15+Vector2(0,-6)

func mining_stance(index: int, style: int, h: int) -> Vector2:
	return mining_contact(index,h)-(hit_for(style,h)-PIVOT)*0.86

func field_used() -> int:
	return cargo[0]+cargo[1]+ground[0]+ground[1]+int(holding.get("amount",0))

func change_limit() -> bool:
	var requested := 3 if cargo_limit == CARGO_LIMIT else CARGO_LIMIT
	if field_used() > requested:
		status = "荷を減らすには、回収して帰還してから。"
		return false
	cargo_limit = requested
	status = "積載上限 %d。足元・手荷物も枠に含む。" % cargo_limit
	return true

func change_road() -> void:
	road_blocked = not road_blocked
	status = "落石：鉱脈側の運搬路を閉鎖。" if road_blocked else "落石を除去。運搬を再開できる。"

func reset_trial() -> void:
	remaining.assign([8,8,8])
	ground.assign([0,0])
	cargo.assign([0,0])
	bank.assign([0,0])
	drops.clear()
	holding.clear()
	ledger.clear()
	phase = 0
	clock = 0.0
	world_time = 0.0
	made_iron = false
	at_base = true
	retreat = false
	road_blocked = false
	haul_waiting = false
	cargo_limit = CARGO_LIMIT
	miner = Vector2(290,450)
	porter = CAR
	miner_facing = 2
	porter_facing = 2
	miner_walk = false
	porter_walk = false
	bill = 0
	status = "試作を初期状態に戻した。"

func face_movement(before: Vector2, after: Vector2, previous: int) -> int:
	var d := after-before
	return MOTION.heading(Vector2(d.x,d.y/0.68),previous) if d.length_squared()>0.0025 else previous

func haul_toward(target: Vector2, speed: float, dt: float) -> void:
	var east := porter.x >= ROAD.x
	var wants_east := target.x >= ROAD.x
	var next := target
	if east != wants_east:
		var own := ROAD_E if east else ROAD_W
		var other := ROAD_W if east else ROAD_E
		if road_blocked:
			next = own
			if not haul_waiting:
				status = "落石で運搬が停止。荷はその場に保持。"
			haul_waiting = true
		elif (porter.x > ROAD_E.x if east else porter.x < ROAD_W.x) or absf(porter.y-ROAD.y) > 0.05:
			next = own
		else:
			next = other
	var before := porter
	porter = porter.move_toward(next,speed*dt)
	porter_walk = before.distance_squared_to(porter)>0.004
	porter_facing = face_movement(before,porter,porter_facing)

func sim(dt: float) -> void:
	if lens or paused:
		return
	world_time += dt
	miner_walk = false
	porter_walk = false
	if not road_blocked:
		haul_waiting = false
	for drop in drops:
		drop.age += dt
	if phase == 1:
		var before := miner
		miner = miner.move_toward(mark, 155.0*dt)
		miner_walk = before.distance_squared_to(miner)>0.004
		miner_facing = face_movement(before,miner,miner_facing)
		if miner.is_equal_approx(mark):
			phase = 2
			clock = 0
			miner_facing = heading
			status = "%sを採掘（%s向き）" % [NAMES[node_index],DIR[heading]]
	elif phase == 2:
		var prev := clock
		clock += dt
		if prev < CONTACT and clock >= CONTACT:
			produce()
		if clock >= PERIOD:
			phase = 0
			clock = 0.0
	if not holding.is_empty():
		haul_toward(CAR,168.0,dt)
		if porter.distance_to(CAR) < 0.5:
			cargo[holding.type] += holding.amount
			ledger.push_back({"event":"load","kind":holding.type,"n":holding.amount})
			status = "荷をハコ舟に積んだ。まだ倉庫には入っていない。"
			holding = {}
	elif not drops.is_empty() and drops[0].age >= 0.24:
		var g := drops[0]
		haul_toward(g.p,158.0,dt)
		if porter.distance_to(g.p) < 0.5:
			ground[g.type] -= g.amount
			holding = drops.pop_front()
	elif retreat and phase == 0 and drops.is_empty() and holding.is_empty():
		var before := miner
		miner = miner.move_toward(CAR+Vector2(56,10), 200.0*dt)
		miner_walk = before.distance_squared_to(miner)>0.004
		miner_facing = face_movement(before,miner,miner_facing)
		if miner.distance_to(CAR+Vector2(56,10)) < 0.5:
			for k in range(2):
				bank[k] += cargo[k]
				cargo[k] = 0
			ledger.push_back({"event":"return","stone":bank[0],"ore":bank[1]})
			status = "帰還完了。車載分を倉庫に入庫した。"
			retreat = false
			at_base = true

func _process(dt: float) -> void:
	if record:
		record_controls(dt)
	if lens:
		if not paused and (demo_loop or single >= 0):
			single += dt
			if single >= PERIOD:
				single = 0 if demo_loop else -1
	else:
		sim(dt)
	queue_redraw()

func gallery_card(i: int) -> Rect2:
	return Rect2(40+i%4*218,124+floori(i/4.0)*252,207,239)

func gallery_direction(i: int) -> Rect2:
	return Rect2(43+109*i,581,100,41)

func hit_button(pos: Vector2) -> void:
	if Rect2(809,47,156,39).has_point(pos):
		reset_trial()
		return
	if Rect2(982,47,133,39).has_point(pos):
		lens = false
		paused = false
		return
	if Rect2(1119,47,137,39).has_point(pos):
		lens = true
		single = 0.0
		demo_loop = true
		return
	if lens:
		for i in range(2):
			if Rect2(947+144*i,155,138,40).has_point(pos):
				gallery_avatar = i
				return
		for i in range(4):
			if Rect2(947+73*i,212,65,40).has_point(pos):
				gallery_action = i
				single = 0.0
				return
		for i in range(8):
			var r := gallery_card(i) if detail < 0 else gallery_direction(i)
			if r.has_point(pos):
				detail = i
				return
		if Rect2(943,460,287,49).has_point(pos):
			single = 0.0
			demo_loop = false
			paused = false
		elif Rect2(943,517,287,49).has_point(pos):
			paused = not paused
		elif Rect2(943,574,287,46).has_point(pos):
			detail = -1
		return
	for i in range(2):
		if Rect2(947+144*i,151,138,35).has_point(pos) and phase == 0 and not retreat:
			avatar = i
			return
	if Rect2(946,594,137,33).has_point(pos):
		change_road()
		return
	if Rect2(1091,594,140,33).has_point(pos):
		change_limit()
		return
	for i in range(8):
		if Rect2(947+i%4*73,204+floori(i/4.0)*48,66,41).has_point(pos) and phase == 0 and not retreat:
			heading = i
			return
	for i in range(3):
		if Rect2(946,315+52*i,285,44).has_point(pos):
			start(i)
			return
		if pos.distance_to(ROCKS[i]) < 38:
			start(i)
			return
	if Rect2(946,482,285,47).has_point(pos):
		order_return()
	elif Rect2(946,536,285,47).has_point(pos):
		upgrade()

func _input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
		hit_button(get_global_mouse_position())
	elif ev is InputEventScreenTouch and ev.pressed and not ProjectSettings.get_setting("input_devices/pointing/emulate_mouse_from_touch",true):
		hit_button(ev.position)
	elif ev is InputEventKey and ev.pressed and not ev.echo:
		if ev.keycode >= KEY_1 and ev.keycode <= KEY_8:
			if lens:
				detail = ev.keycode-KEY_1
			elif phase == 0 and not retreat:
				heading = ev.keycode-KEY_1
		match ev.keycode:
			KEY_TAB: hit_button(Vector2(1020 if lens else 1160,65))
			KEY_SPACE:
				if lens: hit_button(Vector2(1000,475))
				else: start(node_index)
			KEY_R:
				if not lens: order_return()
			KEY_U:
				if not lens: upgrade()
			KEY_F:
				if lens:
					gallery_action = 3
					single = CONTACT + 0.002
					paused = true
			KEY_0:
				if lens: detail = -1
			KEY_LEFT, KEY_RIGHT:
				if lens:
					var current := clampi(floori(single*24.0),0,23)
					var step_frame := -1 if ev.keycode == KEY_LEFT else 1
					single = (clampi(current+step_frame,0,23)+0.001)/24.0
					paused = true
			KEY_B:
				if not lens: change_road()

func record_controls(dt: float) -> void:
	rec_clock += dt
	if rec_step == 0 and rec_clock > 1.0:
		hit_button(Vector2(1160,63)); rec_step += 1
	elif rec_step == 1 and rec_clock > 6.3:
		hit_button(Vector2(1040,63)); rec_step += 1
	elif rec_step == 2 and rec_clock > 7.0:
		hit_button(ROCKS[0]); rec_step += 1
	elif rec_step >= 3 and rec_step <= 5 and rec_clock > 9.0+(rec_step-3)*1.5 and phase == 0:
		hit_button(ROCKS[1]); rec_step += 1
	elif rec_step == 6 and phase == 0:
		hit_button(Vector2(1000,505)); rec_step += 1
	elif rec_step == 7 and bank[1] == 3 and not retreat:
		rec_step += 1
	elif rec_step == 8 and rec_clock > 23.3 and not retreat:
		hit_button(Vector2(1000,556)); rec_step += 1
	elif rec_step == 9 and rec_clock > 24.3:
		hit_button(ROCKS[2]); rec_step += 1
	elif rec_step == 10 and phase == 0 and rec_clock > 29.3:
		hit_button(Vector2(1000,505)); rec_step += 1
	elif rec_step == 11 and not retreat:
		ending = rec_clock + 2.0
		rec_step += 1
	elif rec_step == 12 and rec_clock > ending:
		print("DEMO_RESULT ",JSON.stringify({"ledger":ledger,"bank":bank,"tool":made_iron,"remaining":remaining}))
		get_tree().quit()

const INK := Color("#131d19")
const PANEL := Color("#202c25")
const LINE := Color("#445146")
const LIGHT := Color("#f1ecd1")
const MUTED := Color("#b4bfaa")
const AMBER := Color("#f1c47d")
const MINT := Color("#a9c196")

func _label(p: Vector2, s: String, size: int, c: Color = LIGHT) -> void:
	draw_string(FONT, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, c)

func box(r: Rect2, color: Color = PANEL, stroke: Color = LINE) -> void:
	draw_rect(r,color)
	draw_rect(r,stroke,false,1)

func btn(r: Rect2, label_text: String, active: bool = false, faded: bool = false) -> void:
	box(r, Color("#d4ad6f") if active else Color("#2c3b32"), Color("#eccc8e") if active else LINE)
	_label(r.position+Vector2(11,r.size.y/2+6),label_text,15,INK if active else (Color("#849187") if faded else LIGHT))

func poly(p: Vector2, s: float, verts: Array, c: Color) -> void:
	var out := PackedVector2Array()
	for q in verts:
		out.append((p+Vector2(q[0],q[1])*s).round())
	draw_colored_polygon(out,c)

func oval(p: Vector2, rad: Vector2, col: Color) -> void:
	var v := PackedVector2Array()
	for i in range(20):
		var a := i*TAU/20.0
		v.append((p+Vector2(cos(a)*rad.x,sin(a)*rad.y)).round())
	draw_colored_polygon(v,col)

func stone(p: Vector2, s: float, ore: bool, vein: bool = false) -> void:
	oval(p+Vector2(3,5)*s,Vector2(28,10)*s,Color("#323a31"))
	poly(p,s,[[-27,2],[-23,-14],[-11,-25],[7,-27],[22,-20],[29,-4],[26,7],[5,12],[-16,9]],Color("#292d2b"))
	poly(p,s,[[-25,0],[-22,-13],[-10,-23],[7,-25],[20,-19],[11,-10],[-8,-8]],Color("#8e8f77") if not ore else Color("#76735f"))
	poly(p,s,[[-25,0],[-8,-8],[11,-10],[7,3],[4,10],[-16,7]],Color("#626659") if not ore else Color("#575448"))
	poly(p,s,[[7,3],[11,-10],[20,-19],[27,-4],[24,6],[4,10]],Color("#464c44"))
	poly(p,s,[[-18,-13],[-9,-20],[6,-22],[14,-18],[7,-17],[-5,-15],[-10,-11]],Color("#a4a18a") if not ore else Color("#9b8c68"))
	poly(p,s,[[-20,-7],[-10,-10],[-4,-7],[-8,-3],[-3,1],[-7,1],[-13,-5]],Color("#4a5046"))
	if ore:
		poly(p,s,[[-17,-13],[-8,-17],[-5,-14],[3,-16],[13,-14],[17,-10],[8,-9],[4,-3],[-6,-3],[-12,-6]],Color("#9f4e34"))
		poly(p,s,[[-14,-13],[-7,-16],[-3,-12],[5,-14],[12,-12],[8,-10],[3,-10],[-2,-6],[-8,-7]],Color("#db935f"))
		poly(p,s,[[2,1],[10,-3],[12,-1],[18,-5],[15,2],[8,6],[2,6]],Color("#aa5937"))
	if vein:
		draw_line(p+Vector2(-9,-23)*s,p+Vector2(12,-19)*s,Color("#edb877"),2)

func terrain() -> void:
	box(WORLD,Color("#323b2c"))
	poly(Vector2.ZERO,1,[[25,311],[90,239],[241,185],[358,164],[489,133],[747,124],[918,172],[918,520],[827,591],[689,640],[25,640]],Color("#65694b"))
	poly(Vector2.ZERO,1,[[25,404],[155,335],[291,301],[456,306],[570,245],[672,236],[765,270],[918,245],[918,529],[818,602],[633,640],[25,640]],Color("#737553"))
	poly(Vector2.ZERO,1,[[25,451],[165,410],[313,428],[439,435],[533,389],[636,360],[769,395],[917,372],[917,524],[807,589],[606,640],[25,640]],Color("#7d7c56"))
	poly(Vector2.ZERO,1,[[25,553],[170,505],[311,529],[425,493],[477,407],[563,334],[641,327],[720,348],[772,414],[719,476],[587,529],[514,588],[346,641],[25,641]],Color("#8f845f"))
	poly(Vector2.ZERO,1,[[25,596],[190,538],[307,551],[413,514],[458,436],[569,362],[646,355],[716,373],[739,417],[699,460],[577,510],[490,559],[324,619],[235,641],[25,641]],Color("#a3976f"))
	poly(Vector2.ZERO,1,[[25,623],[213,572],[301,585],[414,552],[495,497],[572,469],[695,439],[726,419],[710,454],[574,499],[476,565],[330,615],[241,642],[25,642]],Color("#887952"))
	for seed in seeds:
		var p: Vector2 = seed.p
		var t: int = seed.t
		if p.y < 190 and p.x < 280: continue
		if t < 24:
			draw_line(p,p+Vector2(2+seed.n,1),Color("#635f49"),1)
		elif t < 65:
			draw_line(p,p+Vector2(2+seed.n*2,-1),Color("#b1a07a42"),1)
		elif t > 93 and (p.y < 300 or p.x > 805 or p.x < 95):
			grass(p,seed.n)
	for i in range(19):
		var x := 28+i*45
		var y := 237-i*4+int(20*sin(i*0.78))
		cliff(Vector2(x,y),0.92+0.15*cos(i*1.3))
	for i in range(8):
		cliff(Vector2(895-11*i,196+35*i),1.0+0.15*cos(i))
	for i in range(7):
		grass(Vector2(54+17*i,445+13*cos(i)),i%4)
		grass(Vector2(798+9*i,526+10*cos(i)),i%4)
	for p in [Vector2(98,431),Vector2(125,387),Vector2(470,321),Vector2(551,279),Vector2(839,469),Vector2(757,541),Vector2(311,598)]:
		stone(p,0.30,false)
	for i in range(6):
		var mp := Vector2(387+i*40,517-i*25)
		draw_line(mp,mp+Vector2(13,-6),Color("#d7c68b51"),2)
	for i in range(3):
		var pt: Vector2 = ROCKS[i]
		var scale_a := 1.0+0.08*i
		stone(pt+Vector2(-25,5),0.61,i>0)
		stone(pt+Vector2(21,4),0.66,i>0)
		stone(pt,scale_a,i>0,i==2)
		box(Rect2(pt+Vector2(-47,-65),Vector2(106,27)),INK,LINE)
		_label(pt+Vector2(-38,-47),NAMES[i],13,AMBER if i==2 else LIGHT)
	box(Rect2(42,126,188,49),Color("#27372d"),LINE)
	_label(Vector2(54,147),"C  古い採石場",16)
	_label(Vector2(54,166),"固定クォータービュー",11,MUTED)

func grass(p: Vector2,n: int) -> void:
	draw_line(p,p+Vector2(-4,-4-n),Color("#3d5437"),2)
	draw_line(p,p+Vector2(3,-8-n),Color("#6e8251"),2)
	draw_line(p,p+Vector2(7,-3),Color("#abb479"),1)
	draw_line(p,p+Vector2(-7,-2),Color("#788254"),1)

func cliff(p: Vector2,s: float) -> void:
	poly(p,s,[[-22,-33],[9,-43],[36,-31],[44,-11],[34,3],[19,19],[-18,12],[-24,-3]],Color("#434b38"))
	poly(p,s,[[-22,-33],[9,-43],[36,-31],[42,-13],[23,-4],[-8,-12],[-24,-3]],Color("#666e4e"))
	poly(p,s,[[-21,-32],[9,-42],[28,-34],[33,-28],[5,-33],[-12,-24]],Color("#828969"))
	poly(p,s,[[-24,-3],[-8,-12],[-3,4],[-18,12]],Color("#536045"))
	poly(p,s,[[-8,-12],[23,-4],[19,19],[-3,13]],Color("#4b5640"))
	poly(p,s,[[23,-4],[42,-13],[34,3],[19,19]],Color("#3a4435"))

func car() -> void:
	var p := CAR+Vector2(-44,-23)
	oval(p+Vector2(-38,11),Vector2(95,29),Color("#4f5039"))
	poly(p,1,[[-115,-10],[-87,10],[14,10],[55,-17],[45,-30],[-66,-29]],Color("#262c26"))
	poly(p,1,[[-96,-33],[-85,-58],[11,-61],[55,-43],[48,-16],[16,1],[-82,-4],[-113,-18]],Color("#514638"))
	poly(p,1,[[-113,-18],[-82,-3],[14,1],[14,-24],[-85,-28],[-106,-42]],Color("#8e734d"))
	poly(p,1,[[-102,-46],[-67,-65],[15,-63],[48,-49],[12,-30],[-78,-33]],Color("#b49a68"))
	poly(p,1,[[-50,-63],[-33,-83],[17,-81],[34,-57],[10,-48],[-40,-50]],Color("#63766c"))
	poly(p,1,[[-44,-61],[-30,-77],[15,-76],[26,-60],[10,-54],[-35,-55]],Color("#91aaa0"))
	poly(p,1,[[-94,-45],[-62,-52],[-47,-45],[-47,-33],[-78,-34]],Color("#deaa57"))
	poly(p,1,[[14,-24],[55,-43],[48,-16],[16,1]],Color("#6b5538"))
	for j in range(7):
		oval(p+Vector2(-91+16*j,-1+0.3*j),Vector2(7,9),Color("#2d332e"))
		oval(p+Vector2(-91+16*j,-1+0.3*j),Vector2(4,5),Color("#727160"))
	poly(CAR,1,[[-14,-4],[13,-12],[35,-2],[14,10],[-10,7]],Color("#594e34"))
	draw_line(CAR+Vector2(-10,3),CAR+Vector2(20,-6),AMBER,2)
	_label(CAR+Vector2(-132,41),"ハコ舟  /  搬入口",14,INK)

func mining_sprite(p: Vector2,s: float,dir_index: int,frame: int,use_fx: bool,style: int) -> void:
	var o := (p-PIVOT*s).round()
	draw_texture_rect_region(MOTION.mining_body(style),Rect2(o,Vector2(160,128)*s),MOTION.body_region(dir_index,frame))
	if use_fx:
		draw_texture_rect_region(MOTION.mining_fx(style),Rect2(o,Vector2(160,144)*s),MOTION.fx_region(dir_index,frame))

func moving_sprite(p: Vector2,s: float,style: int,dir_index: int,frame: int,loaded: bool) -> void:
	var texture := MOTION.CARRY if loaded else MOTION.WALK
	var o := (p-PIVOT*s).round()
	draw_texture_rect_region(texture,Rect2(o,Vector2(160,128)*s),MOTION.locomotion_region(style,dir_index,frame))

func hauling_sprite() -> void:
	var gait := floori(world_time*11.0)%8 if porter_walk else 0
	var loaded := not holding.is_empty()
	oval(porter+Vector2(0,1),Vector2(14,6),Color("#524f37"))
	moving_sprite(porter,0.72,1-avatar,porter_facing,gait if loaded else (gait+1 if porter_walk else 0),loaded)
	if loaded:
		icon(holding.type,porter+Vector2(17,-30),20)
	if haul_waiting and not porter_walk:
		box(Rect2(porter+Vector2(-24,-92),Vector2(52,23)),INK,AMBER)
		_label(porter+Vector2(-16,-75),"待機",13,AMBER)

func draw_quarry_aim() -> void:
	var from := mining_stance(node_index,avatar,heading)
	var to := mining_contact(node_index,heading)
	oval(from,Vector2(16,7),Color("#33716baa"))
	draw_arc(from,12,0,TAU,20,Color("#9ef5dacc"),2)
	var line_dir := (to-from).normalized()
	draw_line(from+line_dir*9,to,Color("#9ef5dacc"),2)
	draw_line(to,to-line_dir*8+line_dir.orthogonal()*4,Color("#b9f8d9"),2)
	draw_line(to,to-line_dir*8-line_dir.orthogonal()*4,Color("#b9f8d9"),2)

func draw_haul_choke() -> void:
	for i in range(0,8,2):
		var a := ROAD_W.lerp(ROAD_E,float(i)/8.0)
		var b := ROAD_W.lerp(ROAD_E,float(i+1)/8.0)
		draw_line(a,b,Color("#ed9b6d") if road_blocked else Color("#ded19c"),3)
	for p in [ROAD_W,ROAD_E]:
		oval(p,Vector2(6,4),Color("#d6d0aa"))
	if not road_blocked: return
	for i in range(4):
		stone(ROAD+Vector2(-13+9*i,i%2*8),0.46+i%2*0.08,false)
	box(Rect2(ROAD+Vector2(-69,20),Vector2(138,30)),INK,Color("#ef8a63"))
	_label(ROAD+Vector2(-58,40),"落石：運搬路閉鎖",15,Color("#efaa79"))

func icon(k: int,p: Vector2,n: float) -> void:
	var t := textures[k]
	if t != null:
		draw_texture_rect(t,Rect2(p.round(),Vector2(n,n)),false)
	else:
		stone(p+Vector2(n/2,n/2),n/67.0,k>0)

func portrait(actor: Vector2, s: float, i: int, f: int) -> void:
	if gallery_action != 3:
		var gait := floori(float(f)/3.0)
		moving_sprite(actor,s,gallery_avatar,i,0 if gallery_action == 0 else (gait+1 if gallery_action == 1 else gait),gallery_action==2)
		return
	var h: Vector2 = actor+(hit_for(gallery_avatar,i)-PIVOT)*s
	var side: Vector2 = FACE[i]
	var rock_pt: Vector2 = h+side*13*s/1.43+Vector2(0,8)
	if i<2 or i==7:
		mining_sprite(actor,s,i,f,false,gallery_avatar)
		stone(rock_pt,0.35*s,false)
		var o := (actor-PIVOT*s).round()
		draw_texture_rect_region(MOTION.mining_fx(gallery_avatar),Rect2(o,Vector2(160,144)*s),MOTION.fx_region(i,f))
	else:
		stone(rock_pt,0.35*s,false)
		mining_sprite(actor,s,i,f,true,gallery_avatar)

func gallery() -> void:
	box(WORLD,Color("#28352d"))
	var f := clampi(floori(single*24.0),0,23)
	if detail >= 0:
		box(Rect2(40,124,861,437),Color("#303e34"),LINE)
		_label(Vector2(58,164),"%s  /  %s  /  %s %s" % [AVATARS[gallery_avatar],ACTIONS[gallery_action],ENG[detail],DIR[detail]],23,MINT)
		var a := Vector2(457,459)
		poly(a,1,[[-222,1],[0,-105],[222,0],[0,98]],Color("#394e41"))
		oval(a,Vector2(84,21),Color("#253a31"))
		portrait(a,3.25,detail,f)
		for i in range(8):
			btn(gallery_direction(i),ENG[i]+" "+DIR[i],i==detail)
		return
	for i in range(8):
		var r := gallery_card(i)
		var p := r.position
		box(r,Color("#35483d") if gallery_action==3 and f==14 else Color("#303e34"),LINE)
		_label(p+Vector2(12,30),"%02d  %s  %s" % [i+1,ENG[i],DIR[i]],17,MINT)
		var actor := p+Vector2(103,167)
		oval(actor,Vector2(45,12),Color("#253029"))
		portrait(actor,1.43,i,f)
		draw_line(p+Vector2(12,217),p+Vector2(195,217),LINE,1)
		var bcolor := AMBER if gallery_action==3 and f>=14 else MINT
		draw_line(p+Vector2(12,217),p+Vector2(12+183.0*f/23.0,217),bcolor,3)

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO,SIZE),INK)
	_label(Vector2(26,33),"HAKOBUNE   /   FIELD LAB  02",14,AMBER)
	_label(Vector2(26,76),"古い採石場｜採掘と回収",34)
	_label(Vector2(800,33),"QUARTER VIEW   /   GODOT",13,MUTED)
	btn(Rect2(809,47,156,39),"試作をリセット")
	btn(Rect2(982,47,133,39),"現地試遊",not lens)
	btn(Rect2(1119,47,137,39),"8方向比較",lens)
	box(Rect2(931,108,325,535))
	if lens:
		gallery()
		_label(Vector2(947,138),"モーション比較",23)
		for i in range(2):
			btn(Rect2(947+144*i,155,138,40),AVATARS[i],gallery_avatar==i)
		for i in range(4):
			btn(Rect2(947+73*i,212,65,40),ACTIONS[i],gallery_action==i)
		_label(Vector2(947,298),"F%02d  /  %s" % [clampi(floori(single*24),0,23),"着弾 F14" if gallery_action==3 else "24 FPS"],23,AMBER)
		_label(Vector2(947,346),"カードを選ぶと拡大。",16,MUTED)
		_label(Vector2(947,374),"左右キーで1コマずつ。",16,MUTED)
		_label(Vector2(947,402),"比較中は現地の時刻を停止。",15,MUTED)
		btn(Rect2(943,460,287,49),"1回再生  [SPACE]",true)
		btn(Rect2(943,517,287,49),"再開" if paused else "一時停止   [F：着弾で止める]")
		btn(Rect2(943,574,287,46),"8方向一覧へ戻る  [0]",false,detail<0)
	else:
		terrain()
		draw_haul_choke()
		draw_quarry_aim()
		car()
		for drop in drops:
			var sizef := 34.0
			var p: Vector2 = drop.p + Vector2(-6+drop.type*13,-5)
			var b := clampf(drop.age/0.25,0,1)
			oval(p+Vector2(11,13),Vector2(12,4),Color("#544f38"))
			icon(drop.type,p+Vector2(0,-sin(b*PI)*20)-Vector2(5,11),sizef)
		oval(miner,Vector2(20,7),Color("#524f37"))
		var f := clampi(floori(clock*24.0),0,23) if phase == 2 else 0
		if porter.y < miner.y or phase==2: hauling_sprite()
		if phase==2:
			mining_sprite(miner,0.86,heading,f,true,avatar)
		else:
			moving_sprite(miner,0.82,avatar,miner_facing,1+floori(world_time*11)%8 if miner_walk else 0,false)
		if porter.y >= miner.y and phase!=2: hauling_sprite()
		_label(Vector2(947,139),"採掘する仲間",21)
		for i in range(2):
			btn(Rect2(947+144*i,151,138,35),AVATARS[i],avatar==i)
		_label(Vector2(947,199),"%s %s  /  %sピッケル  /  鉄鉱石 %d・3" % [ENG[heading],DIR[heading],"鉄製" if made_iron else "石製",bank[1]],12,MUTED)
		for i in range(8):
			btn(Rect2(947+i%4*73,204+floori(i/4.0)*48,66,41),ENG[i],heading==i)
		for i in range(3):
			btn(Rect2(946,315+52*i,285,44),"       %s   残り %d%s" % [NAMES[i],remaining[i],"   鉄のみ" if i==2 and not made_iron else ""],i==node_index and phase>0,i==2 and not made_iron)
			icon(MAT_FOR[i],Vector2(950,321+52*i),30)
		btn(Rect2(946,482,285,47),"回収して帰る  [R]",retreat)
		btn(Rect2(946,536,285,47),"鉄製ピッケルを作る  [U]",at_base and bank[1]>=3 and not made_iron,not at_base or made_iron or bank[1]<3)
		btn(Rect2(946,594,137,33),"落石を除去" if road_blocked else "落石を起こす",road_blocked)
		btn(Rect2(1091,594,140,33),"積載  %d / %d" % [field_used(),cargo_limit],cargo_limit<CARGO_LIMIT)
	box(Rect2(24,654,1232,44))
	if lens:
		_label(Vector2(40,682),"試遊に戻ると採掘・運搬・入庫を再開。",16,MUTED)
	else:
		_label(Vector2(40,682),status,15,AMBER)
		for i in range(4):
			var arr: Array = [ground,[int(holding.get("amount",0)) if holding.get("type",-1)==0 else 0,int(holding.get("amount",0)) if holding.get("type",-1)==1 else 0],cargo,bank][i]
			var x := 552+i*171
			if i>0: draw_line(Vector2(x-8,663),Vector2(x-8,691),LINE,1)
			_label(Vector2(x,681),["足元","運搬","車載","倉庫"][i],13,MUTED)
			icon(0,Vector2(x+36,664),25)
			_label(Vector2(x+60,681),str(arr[0]),15)
			icon(1,Vector2(x+95,664),25)
			_label(Vector2(x+119,681),str(arr[1]),15)

extends Node2D
## The valley's second landing. A trip shares the campaign crew, warehouse
## and bags. The gate blocks saves and other world actions until we return.
signal returned(receipt:String)
const I=GameData.Item
const Pack=preload("../valley/field_pack.gd")
const Record=preload("record.gd")
const SIZE=Vector2(12800,7200)
const BASE=Vector2(880,5800)
const MID=Vector2(640,360)
const BOX_COST={I.WOOD:2,I.STONE:1}
const PLANK_COST={I.WOOD:2,I.IRON:1}
var main
var warehouse
var seed_value:int
var clock:=0.0
var elapsed:=0.0
var boots:=false
var boot_owner:=0
var tip:=false
var veil:=false
var wheels:=false
var creel:=false
var terrain=preload("terrain.gd").new(self)
var nodes=preload("forage.gd").new(self)
var wild=preload("fauna.gd").new(self)
var jobs=preload("crew_orders.gd").new(self)
var tactics=preload("tactics.gd").new(self)
var drill
var scenery=preload("discoveries.gd").new(self)
var panel=preload("panel.gd").new(self)
var fog=preload("chart.gd").new(self)
var cues=preload("contact.gd").new(self)
var display=preload("actors.gd").new(self)
var ui=preload("trail.gd").new(self)
var crew:Array=[]
var boxes:Array=[]
var shipped:Dictionary={}
# Report the whole receipt, but like the short trip do not grant growth
# for unloading a previous expedition when the crew first arrives.
var landed_on_entry:=0
var landed_total:=0
# This outing only. The save stores the resulting growth, not a claimable timer.
var work_seconds:=0.
var places:Dictionary={}
var pin:=Vector2(-1,-1)
var trips:=[]
var pending:=""
var active:=0
var mask:=1
var mode:=0
var returning:=false
var closing:=false
var camera:=BASE
var zoom:=1.13
var mouse:=Vector2.ZERO
var pointing_until:=-1.
var font:Font
var menu:=""
var hud:Node2D
var selected:=""
var lost_name:=""
var lost_until:=-1.
var target:=-1
var hover:=""
var hover_id:=-1
var tracking:=true
var click_pos:=Vector2(-1,-1)
var beacon_time:=0.0
var headline:=""
var until:=0.0
var discovery:=""
var reported_at:=-10.
# A single delayed, high-value observation. Locations are snapshots of
# the witness, never handles to a wild animal outside the visible area.
var sighting:=""
var sighting_at:=Vector2.INF
var sighting_expiry:=-1.
var sighting_left:=0.
var sighting_was_shown:=false
var sighting_draw_time:=-1.
var latest:=Vector2.ZERO
var cursor_from:=Vector2.ZERO
var button:=0
var drag:=false
var down_hit:=""
var passed:=0.
var track_log:=0.
var perf_count:=0
var sampled_at:=0
var perf_time:=0
var elapsed_delta:=0.
var start_state:Dictionary
var log_fps:=0.0

func prepare(game):
	main=game
	warehouse=main.storage.inventory
	font=GameData.font()
	var v:Dictionary=game.get_meta("jade_valley",{})
	start_state=game.get_meta(Record.KEY,{}).duplicate(true)
	seed_value=int(start_state.seed) if start_state.has("seed") else Record.origin(game)
	elapsed=float(start_state.get("elapsed",0.))+maxf(0,game.director.elapsed-float(start_state.get("depart",game.director.elapsed)))
	boots=v.get("boots",false)
	tip=v.get("tip",false)
	veil=v.get("veil",false)
	wheels=v.get("wind",{}).get("wheels",false)
	creel=main.storage.count_of(I.THORN_CREEL)>0
	for i in mini(4,game.workers.size()):
		trips.append(0)
		var bag=Pack.new()
		if i<2 and v.has("packs"):bag.restore(v.packs[i])
		if i>=2 and start_state.get("extra_packs",[]).size()>i-2:
			bag.restore(start_state.extra_packs[i-2])
		var who=game.workers[i]
		var policy:="中立"
		var saved:Array=start_state.get("policies",[])
		if i<saved.size() and saved[i].name==who.char_name:policy=saved[i].policy
		crew.append({"pos":BASE+Vector2(-14+46*(i%2),24+46*floori(i/2.)),"name":who.char_name,"face":Vector2.DOWN,
			"action":"idle","phase":0.,"hp":float(who.hp),"bag":bag,"policy":policy,"role":"待機","status":"待機"})
	for b in start_state.get("boxes",[]):
		var bag=Pack.new(GatherDB.CARRY_MAX)
		bag.restore(b.bag)
		boxes.append({"pos":b.pos,"bag":bag})
	places=start_state.get("places",{})
	pin=start_state.get("pin",Vector2(-1,-1))
	camera=crew[0].pos

func _ready():
	texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	var t:=Time.get_ticks_msec()
	jobs.setup({})
	terrain.setup(start_state.get("land",{}))
	fog.setup(start_state.get("map",""))
	nodes.setup(start_state.get("nodes",{}))
	scenery.setup(start_state.get("landmarks",{}))
	terrain.stock_outposts()
	wild.setup(start_state.get("wild",{}),scenery.find_cut)
	cues.setup()
	display.setup()
	hud=Node2D.new()
	add_child(hud)
	hud.draw.connect(func():ui.draw(hud))
	for i in crew.size():
		if crew[i].bag.total()>0:deposit(i)
	landed_on_entry=landed_total
	print("RANGE enter ms=",Time.get_ticks_msec()-t," seed=",seed_value," tiles=",fog.total," spots=",nodes.all.size()," fauna=",wild.all.size()," pick=",pick(0)," cargo=",warehouse.count(I.IRON_ORE)," bridges=",terrain.built," boxes=",boxes.size())
	start_state.clear()
	sampled_at=Time.get_ticks_usec()
	set_process_input(true)

func visible_at(p:Vector2)->bool:
	if not Rect2(Vector2.ZERO,SIZE).has_point(p):return false
	var seen:=false
	for c in crew:
		if c.pos.distance_squared_to(p)<=370.*370. and terrain.in_sight(c.pos,p):
			seen=true
			break
	if not seen:return false
	if scenery.under_roof(p):return scenery.inside()
	return true

func discovered(p:Vector2)->bool:return fog.known(p)
func screen(p:Vector2)->Vector2:return MID+(p-camera)*zoom
func world(p:Vector2)->Vector2:return camera+(p-MID)/zoom
func bounds()->Rect2:return Rect2(camera-MID/zoom,MID*2/zoom)
func stock(k:int)->int:return maxi(0,main.warehouse_discard_limit(k))
func pay(cost:Dictionary)->bool:
	for item in cost:
		if stock(item)<cost[item]:return false
	return main.storage.take_set(cost)
func item_name(k:int)->String:return GameData.ITEM_NAMES[k]
func pick(i:int)->int:
	return (3 if tip else 2) if i>=0 and i<crew.size() and main.workers[i].tools.get("mine",-1) in [I.PICKAXE,I.ADV_PICK] else 1
func notice(s:String,seconds:float=3.0):
	headline=s
	until=clock+seconds
func rumor(text:String,at:Vector2=Vector2.INF):
	if text.is_empty() or returning:return
	if sighting==text and sighting_expiry>clock:
		if at==sighting_at or terrain.area(at)==terrain.area(sighting_at):return
	sighting=text
	sighting_at=at
	sighting_expiry=clock+23.
	sighting_left=4.2
	sighting_was_shown=false
	sighting_draw_time=-1.

func read_sighting(available:bool)->bool:
	if sighting.is_empty():return false
	if sighting_expiry<=clock or returning or sighting_left<=.0:
		sighting=""
		return false
	# Only count exposure on unobstructed game frames. No scrollback or
	# forced camera jumps while deciding on a threat or crossing a ford.
	if not available or (not sighting_was_shown and clock-reported_at<2.8):
		sighting_draw_time=-1.
		return false
	if sighting_draw_time>=0.:
		sighting_left-=minf(.18,clock-sighting_draw_time)
	sighting_draw_time=clock
	if not sighting_was_shown:
		sighting_was_shown=true
		print("RANGE sighting ",sighting," at=",sighting_at," t=",snappedf(clock,.01))
	return true

func report(s:String,p:Vector2)->bool:
	if clock<.6 or clock-reported_at<2.8 or (not sighting.is_empty() and sighting_expiry>clock):return false
	discovery=s
	latest=p
	reported_at=clock
	print("RANGE report ",s," ",p," t=",snappedf(clock,.01))
	return true

func nearest_box(p:Vector2)->int:
	var id:=-1
	var dist:=INF
	for i in boxes.size():
		var d:float=boxes[i].pos.distance_squared_to(p)
		if d<dist:
			dist=d
			id=i
	return id

func deposit(i:int, cargo:Pack=null)->bool:
	var c:Dictionary=crew[i]
	if clock>0. and c.pos.distance_to(BASE)>48:return false
	var bag:Pack=c.bag if cargo==null else cargo
	var changes:PackedStringArray=[]
	for item in bag.stock.counts.keys():
		var n:=mini(bag.count(item),main.storage.free_for(item))
		if n<=0:continue
		var got:int=main.storage.add_item(item,n,Inventory.SOURCE_EXPEDITION)
		if got<=0:continue
		bag.stock.take_n(item,got)
		shipped[item]=shipped.get(item,0)+got
		landed_total+=got
		changes.append(item_name(item)+" ×"+str(got))
	if not changes.is_empty():
		trips[i]+=1
		cues.landed()
		notice(c.name+" が舟へ　"+"・".join(changes))
		print("RANGE dock ",c.name," ",changes," ore_stock=",warehouse.count(I.IRON_ORE)," trips=",trips," t=",snappedf(clock,.01))
	if bag.total()>0: notice("舟が満載　残りはバッグに保管" if bag==c.bag else "舟が満載　残りは荷車に保管")
	return bag.total()==0

func upgrade(i:int)->bool:
	var b:Pack=crew[i].bag
	var cost:=b.cost()
	if cost.is_empty():return false
	var need:={}
	for key in cost:
		var n:int=cost[key]-b.count(key)
		if n>0:need[key]=n
	if not need.is_empty() and not pay(need):
		notice("素材が足りません　バッグと舟を確認")
		return false
	for key in cost:b.stock.take_n(key,cost[key]-need.get(key,0))
	b.level+=1
	notice(crew[i].name+" のバッグが%d枠になった"%b.capacity())
	return true

func site()->int:
	var dist:=INF
	var k:=-1
	for i in terrain.bridges.size():
		if i in terrain.built or not discovered(terrain.bridges[i]):continue
		var d:float=crew[active].pos.distance_to(terrain.bridges[i])
		if d<dist:
			k=i
			dist=d
	return k

func build_hint(box:bool)->String:
	if not box:
		if site()<0:return "川辺で、橋をかけられる場所を探そう"
		var dist:float=crew[active].pos.distance_to(terrain.bridges[site()])
		if dist>225:return "橋の印へあと%d歩　木材2・鉄1"%ceili((dist-225)/32.)
	else:
		if boxes.size()>=5:return "５か所に設置済み"
		var k:=nearest_box(crew[active].pos)
		if k>=0 and boxes[k].pos.distance_to(crew[active].pos)<86:return "前の箱から少し離れよう"
		if not terrain.walkable(crew[active].pos,active,true):return "荷車の通る道に置こう"
	var cost:Dictionary=BOX_COST if box else PLANK_COST
	for item in cost:
		if stock(item)<cost[item]:return "舟に%sがあと%d必要"%[item_name(item),cost[item]-stock(item)]
	return "ここに設置　木材２・石１" if box else "全員で渡れる橋　木材２・鉄１"

func build_box()->bool:
	var hint:=build_hint(true)
	if not hint.begins_with("ここに") or not pay(BOX_COST):
		notice(hint)
		return false
	boxes.append({"pos":crew[active].pos.round(),"bag":Pack.new(GatherDB.CARRY_MAX)})
	notice("箱を置いた　Q で荷車か手運びを選ぼう")
	print("RANGE box ",boxes.back().pos)
	return true

func build_bridge()->bool:
	var hint:=build_hint(false)
	if not hint.begins_with("全員") or not pay(PLANK_COST):
		notice(hint)
		return false
	var k:=site()
	terrain.build(k)
	print("RANGE bridge ",k," cost=",PLANK_COST)
	notice("開通！　荷車も通れるようになりました")
	return true

func all_mask()->int:
	var result:=0
	for i in crew.size():
		if crew[i].hp>jobs.RETREAT and not jobs.state[i].resting:result|=1<<i
	return result

func set_mask(m:int):
	if mask!=m:selected=""
	mask=m & ((1<<crew.size())-1)
	pending=""

func set_active(i:int):
	active=i
	set_mask(1<<i)
	tracking=true
	camera=terrain.frame(crew[i].pos,crew[i].pos,zoom)
	selected=""
	notice(crew[i].name+" を操作中",1.3)

func hurt(i:int,amount:float,source:Vector2):
	var c:Dictionary=crew[i]
	if c.hp<=0 or c.pos.distance_to(BASE)<70:return
	var before:=ceili(c.hp)
	var raw:=amount
	amount=tactics.receive(i,amount)
	jobs.hurt(i,amount,source)
	if drill and amount>0:drill.hit(i,raw,amount)
	cues.hit(i,source,amount)
	if c.hp<=jobs.RETREAT:return
	if amount<raw:
		notice("%s が防御　被害 %.1f → %.1f"%[c.name,raw,amount],1.8)
	elif amount<=0:
		notice(c.name+" が鼻で押された　けがはありません",1.8)
	else:
		notice("%s が攻撃を受けた　体力 %d → %d　危ない時は舟へ"%[c.name,before,ceili(c.hp)],2.2)

func mark():
	pin=crew[active].pos.round()
	notice("目印を地図に残しました")

func go_base():
	if drill:
		menu=""
		notice("演習は F1 で旅の入口へ戻れます")
		return
	menu=""
	selected=""
	returning=true
	pending=""
	button=0
	drag=false
	tracking=true
	jobs.pause_for_recall()
	notice("全員で戻ります。舟に着いたら駅へ帰ります")
	print("RANGE recall ",clock)

func cancel_recall():
	if not returning or closing:return
	returning=false
	jobs.pause_for_recall()
	notice("帰還を中止　前の仕事は「再開」で続けられます")

func _leave():
	for i in crew.size():
		deposit(i)
		main.workers[i].hp=clampf(crew[i].hp,1,100)
	if not Record.commit(self):
		returning=false
		notice("探索記録の確認が必要です。帰還を中止しました")
		return
	closing=true
	var part:=PackedStringArray()
	for item in shipped:part.append("%s%d"%[item_name(item),shipped[item]])
	print("RANGE returned ",shipped," trips=",trips," explored=",fog.total," pos=",crew[0].pos," t=",clock)
	var delivery:="谷の探索　"+"・".join(part) + ("を舟へ　" if not part.is_empty() else "")+"記録した土地 %d"%places.size()
	returned.emit(ui.return_receipt(delivery))

func _process(delta:float):
	if closing or main.craft_ui.is_open():return
	var t:=Time.get_ticks_usec()
	mouse=get_viewport().get_mouse_position()
	var dt:=minf(.18,delta)
	if menu.is_empty() and (not drill or not drill.paused):
		var v:=Vector2(int(Input.is_physical_key_pressed(KEY_D))-int(Input.is_physical_key_pressed(KEY_A)),int(Input.is_physical_key_pressed(KEY_S))-int(Input.is_physical_key_pressed(KEY_W))).normalized() if not returning else Vector2.ZERO
		if v!=Vector2.ZERO:tracking=true
		var left:=dt
		while left>.000001:
			var sub:=minf(left,1./30.)
			left-=sub
			clock+=sub
			elapsed+=sub
			terrain.tick(sub)
			nodes.tick(sub)
			wild.tick(sub)
			for i in crew.size():jobs.control(i,v if i==active else Vector2.ZERO,sub)
			jobs.tick(sub)
			if jobs.supply_step and not returning:work_seconds+=sub
		if tracking and not drag:
			var actor:Vector2=crew[active].pos
			var look:=actor
			if not scenery.inside() and actor.y>=4860.:
				var height:=1.-smoothstep(82.,440.,actor.distance_to(Vector2(2760,4890)))
				look.y-=height*minf(157./zoom,215.)
			camera=terrain.frame(actor,look,zoom)
		else:camera=camera.clamp(MID/zoom,SIZE-MID/zoom)
		fog.update()
		display.tick(dt)
		if returning and jobs.at_home():
			_leave()
			return
		var h:=hit_test(mouse) if ui.at(mouse)=="" else ["",-1]
		hover=h[0]
		hover_id=h[1]
		if selected=="gate" and not terrain.passes.exits(crew[active].pos).has(route_choice):selected=""
		if selected=="mob" and not visible_at(wild.all[target].pos):
			# Keep a short inert card under the cursor. A late click on the
			# former attack/feed control must not land in the field.
			lost_name=wild.all[target].name
			if OS.is_debug_build():print("RANGE lost sight ",target," t=",snappedf(clock,.01))
			target=-1
			selected="lost"
			lost_until=clock+2.6
		elif selected=="lost" and clock>=lost_until:
			selected=""
		if selected=="node" and (nodes.all[target].empty or not visible_at(nodes.all[target].pos)):selected=""
		# Pause holds the world transform and the last draw list. UI still
		# redraws on hover; live terrain and actors resume on the first tick.
		queue_redraw()
	elif drill and drill.paused and menu.is_empty():
		var hit:=hit_test(mouse) if ui.at(mouse)=="" else ["",-1]
		hover=hit[0]
		hover_id=hit[1]
		queue_redraw()
	hud.queue_redraw()
	perf_count+=1
	perf_time+=Time.get_ticks_usec()-t
	if t-sampled_at>5000000:
		log_fps=1000000.*perf_count/(t-sampled_at)
		print("RANGE perf fps=",snappedf(log_fps,.1)," update_ms=",snappedf(.001*perf_time/perf_count,.01)," t=",snappedf(clock,.01)," tiles=",fog.total," p=",crew[0].pos.round()," ",crew[1].pos.round()," view=",camera.round()," mag=",zoom," hp=",crew[0].hp," menu=",menu)
		sampled_at=t
		perf_count=0
		perf_time=0

func _draw():
	if not hud:return
	draw_rect(Rect2(Vector2.ZERO,MID*2),Color("0f282b"))
	draw_set_transform((MID-camera*zoom).round(),0,Vector2.ONE*zoom)
	terrain.draw(self)
	scenery.draw(self)
	display.draw(self)

func hit_test(s:Vector2,order:=false)->Array:
	var p:=world(s)
	# A left click selects the frontmost friendly. Attack and harvest
	# commands can still reach a target whose feet overlap a friendly.
	if not order:
		var friend:=-1
		for i in crew.size():
			if not Rect2(crew[i].pos-Vector2(17,45),Vector2(34,50)).has_point(p):continue
			if friend<0 or crew[i].pos.y>crew[friend].pos.y:friend=i
		if friend>=0:return ["crew",friend]
	# Keep the nose of a browsing animal tappable. Select the foreground
	# silhouette when two bodies overlap, without enlarging the whole herd.
	var front:=-1
	var depth:=-INF
	for k in wild.awake:
		var m:Dictionary=wild.all[k]
		if m.dead or m.pos.y<depth or m.pos.distance_squared_to(p)>15876.:continue
		var local:Vector2=(p-m.pos)/m.size
		var size:=Vector2(26,23)
		match m.kind:
			"neck":size=Vector2(43,43)
			"goat":size=Vector2(28,28)
			"glider":size=Vector2(29,20)
			"hare":size=Vector2(18,20)
		local.y-=clampf(local.y,15.-size.y*2.,-10.)
		if (local/Vector2(size.x,16.)).length_squared()<=1. and visible_at(m.pos):
			front=k
			depth=m.pos.y
	# A resting hunter often overlaps its kill. Respect the foot ordering of
	# actors.draw. The outer padding on a moving animal's hit area can still
	# extend past its snout and cover an otherwise exposed meal. In that
	# fringe allow a click closer to the body, protecting the hunter's core.
	if front>=0 and wild.ecology.remains.is_empty():return ["mob",front]
	var site_id:int=nodes.at(p)
	if front>=0:
		if site_id>=0:
			var site_node:Dictionary=nodes.all[site_id]
			if site_node.art=="meat" and site_node.cycle>0 and site_node.cycle<=wild.all.size():
				var body:Dictionary=wild.all[site_node.cycle-1]
				var at:Vector2=(p-body.pos)/body.size-Vector2(0,-7)
				var prey_r:float=(at/Vector2(18,10)).length_squared()
				if prey_r<=1.:
					if site_node.pos.y>=depth:return ["node",site_id]
					var live:Dictionary=wild.all[front]
					var offset:Vector2=(p-live.pos)/live.size-Vector2(0,-12)
					var live_r:float=(offset/Vector2(17,12)).length_squared()
					if live_r>1. and live_r>prey_r*1.4:return ["node",site_id]
		return ["mob",front]
	if site_id>=0:return ["node",site_id]
	# The parked ship stays on the surveyed map even when no one is
	# nearby. This is a fixed landmark, never a report about wildlife.
	if not visible_at(p) and not visible_at(p+Vector2(0,45)):
		if display.on_ship(p) and discovered(p):return ["dock",-1]
		return ["",-1]
	for i in boxes.size():
		if p.distance_to(boxes[i].pos-Vector2(0,18))<28:return ["box",i]
	for i in terrain.bridges.size():
		if i not in terrain.built and visible_at(terrain.bridges[i]) and p.distance_to(terrain.bridges[i])<46:return ["bridge",i]
	var flag:=flag_at(p)
	if flag>=0:return ["gate",flag]
	if display.on_ship(p):return ["dock",-1]
	return ["",-1]

func focus(p:Vector2):
	# The beacon for a report is never a move order. Dismiss any pending
	# "go here" card before panning away from the player's chosen ground.
	if selected=="point":selected=""
	camera=p.clamp(MID/zoom,SIZE-MID/zoom)
	tracking=false

func walk_to(p:Vector2,more:bool):
	click_pos=p
	beacon_time=clock+1.2
	jobs.move(mask,p,more)
	selected=""
	if mask & (1<<active):tracking=true
	print("RANGE move ",mask," ",p.round()," t=",clock)

func inspect_first(m:Dictionary)->bool:
	return m.kind=="neck" and not m.tamed and m.target<0 and m.state not in wild.BATTLE and m.state!="alert"

# When a bystander crosses a kill, keep its left-click silhouette, but
# don't open a fight with an unselected animal on a gather click.
func underfoot_food(m:Dictionary,s:Vector2)->int:
	if wild.ecology.remains.is_empty() or m.target>=0 or m.state in wild.BATTLE or m.state=="alert":return -1
	if selected=="mob" and target==m.id:return -1
	var p:=world(s)
	var k:int=nodes.at(p)
	if k<0:return -1
	var n:Dictionary=nodes.all[k]
	if n.art!="meat" or not n.known or not wild.ecology.remains.has(n.cycle-1):return -1
	var prey:Dictionary=wild.all[n.cycle-1]
	var at:Vector2=(p-prey.pos)/prey.size-Vector2(0,-7)
	return k if (at/Vector2(18,10)).length_squared()<=1. else -1

func select(s:Vector2,quick:bool,more:bool):
	var hit:=hit_test(s,quick or pending in ["area","attack"])
	if pending!="":
		if quick:pending=""
		elif pending=="attack" and hit[0]=="mob":
			jobs.attack(mask,hit[1],more)
			pending=""
		elif pending=="aid" and hit[0]=="crew":
			tactics.aid(mask,1<<hit[1])
		elif pending in ["follow","guard"] and hit[0]=="crew":
			jobs.follow(mask,hit[1],"護衛" if pending=="guard" else "追従")
			pending=""
		elif pending=="area" and hit[0]=="node":
			jobs.gather(mask,hit[1],2)
			pending=""
		return
	if hit[0]=="crew" and not quick:
		set_mask(mask ^ (1<<hit[1]) if more else 1<<hit[1])
		selected=""
		return
	if quick and mask==0:
		notice("仲間を選んでください")
		return
	if quick and (hit[0]=="" or hit[0]=="crew"):
		walk_to(world(s),more)
		return
	# A tall grazer may step across a navigation click. Leave the current
	# work intact on first contact. A second right-click or the attack button
	# is still deliberate. Never add this step to a response to danger.
	if quick and hit[0]=="mob" and not (selected=="mob" and target==hit[1]):
		var grazer:Dictionary=wild.all[hit[1]]
		var pickup:=underfoot_food(grazer,s)
		if pickup>=0:
			hit=["node",pickup]
		elif inspect_first(grazer):
			selected="mob"
			target=hit[1]
			notice("観察する相手を選んだ　攻撃はもう一度右クリック",2.8)
			print("RANGE observe first ",target," t=",snappedf(clock,.01))
			return
	selected=hit[0]
	target=hit[1]
	if selected=="gate":route_choice=terrain.passes.exits(crew[active].pos)[target]
	if selected.is_empty():
		click_pos=world(s)
		selected="point"
	elif quick:execute(more)
	print("RANGE select ",selected," ",target," order=",quick," t=",snappedf(clock,.01))

func execute(more:=false):
	if mask==0:return
	match selected:
		"gate":take_pass(more)
		"node":
			jobs.gather(mask,target,mode,more)
			selected=""
			print("RANGE gather ",mask," #",target," mode=",mode," t=",clock)
		"point":walk_to(click_pos,more)
		"dock":
			jobs.dock(mask,more)
			click_pos=BASE
			beacon_time=clock+1.2
			selected=""
			if mask & (1<<active):tracking=true
		"mob":
			jobs.attack(mask,target,more)
			print("RANGE attack ",mask," #",target," t=",clock)
		"bridge":build_bridge()
		"box":jobs.set_role(mask,"運搬")

# A second E can pick a moving animal even when a berry bush or a trunk
# is closer. Stable order inside one group keeps the key from ping-ponging
# between two animals as they move. E never issues an attack.
func _inspect_nearby(p:Vector2,site_id:int)->bool:
	var visible_ids:Array[int]=[]
	var range2:=225.*225.
	var nearest:=-1
	var best:=INF
	for k in wild.awake:
		var m:Dictionary=wild.all[k]
		if m.dead or m.tamed or not m.known:continue
		var d:=p.distance_squared_to(m.pos)
		if d>range2 or not Rect2(12,75,1256,454).has_point(screen(m.pos)):continue
		if not visible_at(m.pos):continue
		visible_ids.append(k)
		if d<best:
			best=d
			nearest=k
	if nearest==-1:return false
	var candidate:=nearest
	if selected=="mob" and visible_ids.has(target):
		visible_ids.sort()
		var idx:=visible_ids.find(target)+1
		if idx>=visible_ids.size() and site_id>=0:return false
		candidate=visible_ids[idx%visible_ids.size()]
	elif site_id>=0:
		if selected!="node" or target!=site_id:
			if clock>=until:notice("生き物を見たいときは、もう一度 E",2.6)
			return false
		# With a stationary site we can loop via the site. Start with
		# the lowest ID so all visible animals are reachable in one lap.
		candidate=visible_ids.min()
	selected="mob"
	target=candidate
	print("RANGE inspect mob ",target," nearby=",visible_ids.size()," t=",snappedf(clock,.01))
	if visible_ids.size()>1 and clock>=until:notice("E で近くの生き物を順に選べます",2.6)
	return true

func interact():
	var relic:int=scenery.within()
	if relic>=0 and not (scenery.examined & (1<<relic)):
		scenery.investigate(relic)
		return
	var p:Vector2=crew[active].pos
	var closest:=92.
	var which:=-1
	for k in nodes.nearby(Rect2(p-Vector2(94,94),Vector2(188,188))):
		var n:Dictionary=nodes.all[k]
		if not n.empty and p.distance_to(n.pos)<closest and visible_at(n.pos):
			which=k
			closest=p.distance_to(n.pos)
	# Keep loose cargo and the original bridge interaction available.
	if which<0 and site()>=0 and p.distance_to(terrain.bridges[site()])<230:
		panel.show(3)
		return
	if (which<0 or not nodes.all[which].loose) and _inspect_nearby(p,which):return
	if which>=0:
		selected="node"
		target=which
		if nodes.all[which].loose:jobs.gather(1<<active,which,0)
	else:notice("近くに調べられるものはありません")

func zoom_view(direction:float):
	zoom=clampf(zoom*pow(1.2,direction),.73,2.)
func _key(k:int):
	if drill and drill.key(k):return
	if k==KEY_ESCAPE and menu=="" and (pending!="" or drag):
		button=0
		drag=false
		pending=""
		return
	if menu=="fieldbook" and k in [KEY_ESCAPE,KEY_M]:
		menu="chart" if k==KEY_ESCAPE else ""
		button=0
		drag=false
		return
	if k==KEY_ESCAPE or (k==KEY_Q and menu=="orders") or (k==KEY_M and menu=="chart"):
		if menu!="":menu=""
		elif selected!="":selected=""
		else:tracking=true
		button=0
		drag=false
		return
	if menu!="":return
	if returning:
		if k==KEY_Q:ui.act("cancel_back")
		return
	match k:
		KEY_G:ui.act("brace")
		KEY_R:ui.act("aid")
		KEY_T:ui.act("attack")
		KEY_Q:ui.act("orders")
		KEY_M:
			pending=""
			menu="chart"
		KEY_TAB:set_active((active+1)%crew.size())
		KEY_E:
			pending=""
			interact()
		KEY_SPACE:jobs.dodge(active)
		KEY_1,KEY_2,KEY_3,KEY_4:
			if k-KEY_1<crew.size():set_active(k-KEY_1)
		KEY_F:ui.act("feed")
		KEY_V:ui.act("equip")
		KEY_HOME:tracking=true

func open_craft() -> void:
	if drill:return
	if main and not closing and not returning and menu=="":
		var member:int=ui._feeder()
		main.craft_ui.open_field(self,member,crew[member].bag)

func _notification(what:int):
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT:
		button=0
		drag=false
		down_hit=""

func _input(event:InputEvent):
	if closing or not hud:return
	if main and main.craft_ui.is_open():return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode==KEY_K:
		get_viewport().set_input_as_handled()
		open_craft()
		return
	if event is InputEventKey:
		if event.pressed and not event.echo:_key(event.keycode)
	elif event is InputEventMouseMotion:
		mouse=event.position
		pointing_until=clock+2.6
		if button!=0 and mouse.distance_to(cursor_from)>8 and down_hit.is_empty() and menu=="":drag=true
		if drag and button==MOUSE_BUTTON_MIDDLE:focus(camera-event.relative/zoom)
	elif event is InputEventMouseButton:
		mouse=event.position
		if event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			if event.pressed and menu=="" and not drag and ui.at(mouse)=="":zoom_view(1 if event.button_index==MOUSE_BUTTON_WHEEL_UP else -1)
		elif event.pressed:
			cursor_from=mouse
			button=event.button_index
			drag=false
			down_hit=ui.at(mouse)
		elif button==event.button_index:
			button=0
			var region:String=ui.at(mouse)
			if menu!="":
				if event.button_index==MOUSE_BUTTON_RIGHT:menu=""
				elif event.button_index==MOUSE_BUTTON_LEFT and cursor_from.distance_to(mouse)<9 and down_hit==region:
					if menu=="orders":panel.click(mouse,event.shift_pressed)
					elif region=="map":
						var p:Vector2=ui.chart_view.position+(mouse-ui.MAP.position)/ui.MAP.size*ui.chart_view.size
						if discovered(p):
							if event.shift_pressed:pin=p
							else:focus(p)
							menu=""
					else:ui.act(region,event.shift_pressed)
			elif drag and not returning:
				if event.button_index==MOUSE_BUTTON_RIGHT:
					if pending!="":pending=""
					elif region.is_empty():tactics.line(world(cursor_from),world(mouse),true)
				elif event.button_index==MOUSE_BUTTON_LEFT:
					var r:=Rect2(cursor_from,mouse-cursor_from).abs()
					var found:=0
					for i in crew.size():
						if r.has_point(screen(crew[i].pos-Vector2(0,16))):found|=1<<i
					if pending=="attack":tactics.priority(r)
					elif pending=="aid" and found:tactics.aid(mask,found)
					elif found and pending=="":set_mask(mask^found if event.shift_pressed else found)
			elif not down_hit.is_empty() or not region.is_empty():
				if region==down_hit and event.button_index==MOUSE_BUTTON_LEFT:ui.act(region,event.shift_pressed)
			elif not returning and event.button_index in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT]:
				if event.button_index==MOUSE_BUTTON_RIGHT and event.ctrl_pressed and pending=="":
					walk_to(world(mouse),event.shift_pressed)
				else:
					select(mouse,event.button_index==MOUSE_BUTTON_RIGHT,event.shift_pressed)
			drag=false
	else:return
	get_viewport().set_input_as_handled()

# A pennant is a request to cross the adjacent cut, never a fast travel.
# Only the two drawn posts are clickable. Bare ground retains free movement.
var route_choice:Dictionary={}
func flag_at(point:Vector2)->int:
	var doors:Array=terrain.passes.exits(crew[active].pos)
	for i in doors.size():
		var door:Dictionary=doors[i]
		if door.sluice or door.span<64:continue
		for side:int in [-1,1]:
			var foot:Vector2=door.mouth+door.dir.orthogonal()*(door.span+9)*side
			if not Rect2(foot-Vector2(13,55),Vector2(40,59)).has_point(point):continue
			if not visible_at(foot):continue
			if terrain.floor_map[terrain._id(terrain._cell(foot))] in [terrain.WATER,terrain.WADE]:continue
			return i
	return -1

func route_title(d:Dictionary)->String:
	var heading:=["東","南","西","北"][posmod(roundi(d.dir.angle()*2./PI),4)] as String
	if places.has(d.to):return heading+"へ　"+d.to
	var hints:={"巨骨の草原":"骨のアーチ","巨木の森":"大きな木陰","双瀑の峡谷":"滝の音","水没庭園の湖":"石の柱","翡翠の渓流":"川音","黄金樹の丘":"金色の梢"}
	return heading+"の道　"+hints.get(d.to,"まだ見ぬ土地")

func take_pass(more:bool):
	var d:=route_choice
	if d.is_empty() or not terrain.passes.exits(crew[active].pos).has(d):
		notice("別の場所に移動しました。近くの旗を選ぼう")
		selected=""
		return
	var destination:Vector2=d.pos+d.dir*16.
	for step in [80.,48.]:
		var q:Vector2=d.pos+d.dir*step
		if terrain.walkable(q,active) and terrain.area(q)==d.to:
			destination=q
			break
	walk_to(destination,more)

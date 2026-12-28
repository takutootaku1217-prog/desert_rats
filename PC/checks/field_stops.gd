extends SceneTree
## Use the actual short expedition and its clock, including scripted encounters,
## team/relay scheduling, pickups, and the same snapshot as a normal return.
const Stop=preload("res://scenes/valley/expedition.tscn")
const I=GameData.Item
var failed:=0
var checks:=0
var f
var g
func check(ok:bool,label:String):
	checks+=1
	if not ok:failed+=1
	print("PASS " if ok else "FAIL ",label)

func run_for(seconds:float):
	for step in ceili(seconds*10):
		if f.closing:break
		f._process(.1)

func _initialize():run.call_deferred()
func run():
	var start=preload("res://scenes/quarry_winch_trial.tscn").instantiate()
	root.add_child(start)
	g=start.get_child(0)
	g.close_other_panels(null)
	g.process_mode=Node.PROCESS_MODE_DISABLED
	g.visible=false
	for place in ["valley","wind","tidal","grove"]:
		f=Stop.instantiate()
		if place!="valley":f.set(place,true)
		f.prepare(g)
		root.add_child(f)
		f.set_process(false)
		var team=f.team
		var hero=team.who(0)
		var pal=team.who(1)
		team.command("全員")
		check(team.mask==3,place+" all")
		team.select(1,true)
		team.command("追従")
		team.choose(hero.actor)
		check(team.duties[1].get("kind")=="追従",place+" follow")
		team.select(1,false)
		team.command("追従")
		team.choose(pal.actor)
		check(team.duties[0].is_empty(),place+" cycle")
		team.picking=""
		team.command("位置維持")
		run_for(.5)
		check(team.duties[0].get("kind")=="位置維持",place+" hold")
		var pack=f.packs[0]
		if place=="valley":
			var maple=f.resources.filter(func(s):return s.art=="maple")[0]
			team.command("範囲採取")
			team.choose(maple.pos-Vector2(0,8))
			while not team.duties[0].is_empty() and f.clock<50.:run_for(.2)
			check(pack.count(I.WOOD)>3 and f.delivered.get(I.WOOD,0)==0 and team.duties[0].is_empty(),"several deposits, no idle unloading")
			check(pal.actor.distance_to(hero.actor)<80 and pal.actor.distance_to(hero.actor)>20,"follower spacing")
			check(f.send_pack(0),"manual load requested")
			run_for(7.)
			check(not pack.total() and f.delivered.get(I.WOOD,0)>3,"manual dock")
		if place=="wind":
			var loose=f.Spot.new(300,440,"wood",3)
			f.resources.append(loose)
			pack.stock.add(I.WOOD,179)
			f._stow(hero,loose)
			check(pack.full() and loose.amount==2 and f.resources.has(loose),"partial bundle")
			pack.stock.take_n(I.WOOD,180)
			f._stow(hero,loose)
			check(pack.count(I.WOOD)==2 and not f.resources.has(loose),"remaining two, exactly once")
			# Repeat at gameplay speed through the walk, pickup and deposit
			# callbacks. Do not directly credit the original bundle twice.
			g.storage.capacity_bonus+=300
			pack.stock.add(I.WOOD,177)
			var bundle=f.Spot.new(320,488,"wood",3)
			f.resources.append(bundle)
			var initial:int=g.storage.count_of(I.WOOD)
			var free:int=g.storage.free_for(I.WOOD)
			f._before_order(hero)
			f._collect_at(hero,bundle)
			var pending:=false
			for beat in 120:
				run_for(.1)
				if pack.unloading and pack.waiting==bundle and pack.total()==180 and bundle.amount==2:pending=true
				if not f.resources.has(bundle):break
			check(pending,"full pack reserves remaining ground bundle")
			check(free>0 and free<180 and g.storage.count_of(I.WOOD)==initial+free and pack.total()==182-free and not f.resources.has(bundle) and not pack.unloading,"short expedition retrieves two after partial unload without losing leftovers")
			check(not f.send_pack(0) and pack.total()==182-free,"no empty round trips to full warehouse")
			g.storage.capacity_bonus+=1100
			check(f.send_pack(0),"manual retry after making room")
			run_for(4.)
			check(g.storage.count_of(I.WOOD)==initial+182 and pack.total()==0,"all 182 units accounted for once")
			pack.stock.add(I.WOOD,179)
			var last=f.Spot.new(320,488,"wood",3)
			f.resources.append(last)
			f._before_order(hero)
			f._collect_at(hero,last)
			run_for(10.)
			check(g.storage.count_of(I.WOOD)==initial+182+180 and pack.total()==2 and not f.resources.has(last) and not pack.unloading,"short expedition returns for last two after full unload")
		team.command("全員")
		team.command("位置維持")
		var a:=Vector2(257,487)
		var b:=Vector2(333,498)
		var line:Array=team.place_line(a,b)
		check(line.size()==2 and line.all(func(q):return q.p.is_finite()) and line[0].p.distance_to(line[1].p)>45.,place+" short line reachable")
		var event:=InputEventMouseButton.new()
		event.position=f.to_global(a)
		event.button_index=MOUSE_BUTTON_RIGHT
		event.pressed=true
		f._input(event)
		var ready:bool=f.direct.formation_start==event.position
		event.pressed=false
		event.position=f.to_global(b)
		f._input(event)
		check(ready and not f.direct.formation_start.is_finite() and team.duties[0].get("center")==line[0].p and team.duties[1].get("center")==line[1].p,place+" right stroke dispatch")
		run_for(4.)
		check(hero.actor.distance_to(line[0].p)<16. and pal.actor.distance_to(line[1].p)<16.,place+" posted")
		f.recall()
		run_for(15.)
		check(f.closing and f.Record.valid(g.get_meta(f.Record.KEY,{})),place+" return and record")
		f.queue_free()
		await process_frame
	start.queue_free()
	await process_frame
	await process_frame
	print("STOPS_END checks=",checks," failed=",failed)
	quit(1 if failed else 0)

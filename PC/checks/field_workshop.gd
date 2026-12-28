extends SceneTree
## A real ore vein and two real maples feed the ship's existing work queues.
## Run with --fixed-fps 30. Only the map seed and unrelated jobs are fixed.
const Field=preload("res://scenes/roam/frontier.gd")
const I=GameData.Item
var checks:=0
var failed:=0
var g

func check(ok:bool,note:String):
	checks+=1
	if not ok:failed+=1
	print("PASS " if ok else "FAIL ",note)

func stock(item:int)->int:return g.storage.count_of(item)

func _initialize():run.call_deferred()

func run():
	var voyage=preload("res://scenes/quarry_winch_trial.tscn").instantiate()
	root.add_child(voyage)
	g=voyage.get_node("Main")
	g.set_meta(Field.Record.ORIGIN,12456)
	# Exclude line-map gathering during this stock balance check.
	for w in g.workers:w.set_priority(GameData.Job.GATHER,0)
	check(paused and g.workshop_levels.level("workbench")==1 and g.workshop_levels.level("furnace")==1,"fresh harbour and Lv.1 installations")
	check(stock(I.WOOD)+stock(I.IRON_ORE)+stock(I.IRON)+stock(I.PICKAXE)==0,"no starting materials or iron pick")
	var field=Field.new()
	field.prepare(g)
	root.add_child(field)
	field.set_process(false)
	field._process(1./30.)
	var orders=field.jobs
	orders.follow(2,0)
	orders.gather(1,0,0)
	orders.gather(4,2,2)
	for frame in 30*18:
		field._process(1./30.)
		if field.crew[2].bag.count(I.WOOD)>=6 and field.crew[0].bag.count(I.IRON_ORE)>=3:break
	check(field.crew[0].bag.count(I.IRON_ORE)==3 and field.nodes.all[0].empty,"single vein, ore held until ordered")
	check(field.crew[2].bag.count(I.WOOD)>=6 and field.nodes.all[2].empty,"wood from multiple sites")
	check(orders.state[1].job.get("leader",-1)==0 and not field.landed_total,"guard still follows and nobody has unloaded")
	orders.dock(7,false)
	for frame in 30*10:
		field._process(1./30.)
		if field.trips==[1,0,1]:break
	var wood:=stock(I.WOOD)
	check(wood>=6 and stock(I.IRON_ORE)==3 and field.trips==[1,0,1],"both deposits reach the campaign warehouse once")
	field.go_base()
	for frame in 30*10:
		if field.closing:break
		field._process(1./30.)
	check(field.closing and g.has_meta(Field.Record.KEY) and stock(I.WOOD)==wood and stock(I.IRON_ORE)==3,"party return commits without a second deposit")
	field.free()
	var before:float=g.base.fuel
	check(g.workshop_levels.request("workbench").ok,"order bench upgrade")
	check(g.request_order("tool_pick",1)==1 and not g.work_orders.pending().has("smelt"),"reserve the tool behind the upgrade, no separate smelting order")
	var requested=SaveGame.capture(g)
	check(SaveGame.validate(requested,g),"campaign save with returned crew and pending workshop")
	g.close_other_panels(null)
	var seen:=[]
	for frame in 30*145:
		await process_frame
		for r in g.processor.active_recipes():
			var step:String=r.id+"/"+r.get("component_for","")
			if step not in seen:seen.append(step)
		if stock(I.PICKAXE)>0:break
	print("WORKSHOP trace=",seen," fuel=",before," -> ",g.base.fuel," wood=",wood," -> ",stock(I.WOOD))
	check(seen==["smelt/upgrade:workbench:2","upgrade:workbench:2/","smelt/tool_pick","tool_pick/"],"two automatic smelts, upgrade and manufacture in sequence")
	check(g.workshop_levels.level("workbench")==2 and g.workshop_levels.level("furnace")==1,"only the requested station upgraded")
	check(stock(I.IRON_ORE)==1 and stock(I.IRON)==0 and stock(I.WOOD)==wood-3,"exact ore, ingot and wood balance")
	check(is_equal_approx(before-g.base.fuel,6.),"two Lv.1 furnace operations consume six fuel")
	check(stock(I.PICKAXE)==1 and g.work_orders.pending().is_empty(),"one finished pick delivered with no queued duplicates")
	g.town_ui.open()
	var completed=SaveGame.capture(g)
	check(SaveGame.validate(completed,g) and SaveGame.apply(g,completed),"restore the completed voyage")
	check(g.has_meta(Field.Record.KEY) and g.workshop_levels.level("workbench")==2 and stock(I.PICKAXE)==1 and stock(I.IRON_ORE)==1 and stock(I.WOOD)==wood-3,"field, grade and warehouse after restore")
	print("WORKSHOP_END checks=",checks," failed=",failed)
	quit(1 if failed else 0)

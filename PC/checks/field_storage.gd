extends SceneTree
## Run twice with a disposable XDG_DATA_HOME, second time with -- read.
const Field=preload("res://scenes/roam/frontier.gd")
const Pack=preload("res://scenes/valley/field_pack.gd")
const I=GameData.Item
const SLOT="user://field-storage-check.json"
var failed:=0
var checks:=0
func check(ok:bool,label:String):
	checks+=1
	if not ok:failed+=1
	print("PASS " if ok else "FAIL ",label)
func _initialize():run.call_deferred()
func run():
	var start=preload("res://scenes/quarry_winch_trial.tscn").instantiate()
	root.add_child(start)
	var g=start.get_child(0)
	g.close_other_panels(null)
	g.process_mode=Node.PROCESS_MODE_DISABLED
	g.visible=false
	var read:=OS.get_cmdline_user_args().has("read")
	if read:
		var data=SaveGame.read(SLOT)
		check(not data.is_empty() and SaveGame.apply(g,data),"separate process restore")
	var f=Field.new()
	f.prepare(g)
	root.add_child(f)
	f.set_process(false)
	var a=f.crew[0].bag
	var b=f.crew[2].bag
	if read:
		check(f.crew.map(func(c):return c.policy)==["積極攻撃","無抵抗","中立"],"individual policies including pre-retreat preference")
		check(f.jobs.state.all(func(runner):return runner.job.is_empty() and runner.guard_until==0 and runner.aid_target<0),"combat targets and blocks never serialized")
		check(a.count(I.WOOD)==61 and b.count(I.WOOD)==125,"two personal stocks after boarding")
		check(b.slots()==[[I.WOOD,60],[I.WOOD,60],[I.WOOD,5]],"three stacks")
		check(f.boxes.size()==1 and f.boxes[0].bag.count(I.STONE)==8,"box restored")
		check(f.nodes.all[0].hp==2,"partial deposit damage")
		check(f.nodes.all.any(func(n):return n.pos==f.BASE+Vector2(180,95) and n.loose and n.amount==1 and n.item==I.WOOD and not n.empty),"ground remainder restored")
		check(g.storage.free_for(I.WOOD)==0,"hold still full")
		check(g.storage.count_of(I.STONE)==2 and f.stock(I.STONE)==0 and not f.pay({I.STONE:1}),"pending reservation survives reload")
		check(g.cancel_manual_craft("tool_hammer")==1 and f.stock(I.STONE)==2,"cancel restored order once")
		var before:int=g.storage.count_of(I.WOOD)
		g.storage.inventory.take_n(I.WOOD,10)
		f.crew[2].pos=f.BASE
		f.deposit(2)
		f.deposit(2)
		check(g.storage.count_of(I.WOOD)==before and b.count(I.WOOD)==115,"only 10 received once")
	else:
		var kit=Pack.new()
		for step in Pack.SIZES.size():
			kit.level=step
			check(kit.fits(I.WOOD,60*Pack.SIZES[step]) and not kit.fits(I.WOOD,60*Pack.SIZES[step]+1),"slots at level "+str(step))
		var prior:int=f.stock(I.WOOD)
		g.storage.add_item(I.WOOD,2)
		g.storage.add_item(I.STONE,2)
		check(g.request_order("tool_hammer",1)==1,"real craft order")
		check(f.stock(I.WOOD)==prior+1 and f.stock(I.STONE)==0 and not f.pay({I.STONE:1}),"reserved materials protected")
		check(g.cancel_manual_craft("tool_hammer")==1 and f.stock(I.STONE)==2,"cancel releases stock")
		check(f.pay({I.WOOD:2,I.STONE:2}) and f.stock(I.WOOD)==prior,"field payment uses only released stock")
		var point=f.BASE+Vector2(180,95)
		var cut=f.nodes._add(point,"maple",3,0)
		var k:int=f.nodes.all.size()-1
		cut.hp=1
		cut.known=true
		f.crew[1].pos=point
		var satchel=f.crew[1].bag
		satchel.stock.add(I.WOOD,179)
		f.jobs.gather(2,k,0)
		check(f.nodes.hit(k,1) and satchel.full() and cut.empty and cut.amount==3,"last free unit filled without reducing regrowth")
		var rest:int=f.jobs.state[1].job.k
		check(rest!=k and f.nodes.all[rest].loose and f.nodes.all[rest].amount==2 and not f.nodes.hit(rest,1),"retained remainder cannot be taken twice")
		satchel.stock.take_n(I.WOOD,1)
		check(f.nodes.hit(rest,1) and satchel.full() and f.nodes.all[rest].amount==1,"partial loose pickup")
		satchel.stock.take_n(I.WOOD,180)
		f.crew[1].pos=f.BASE
		check(a.capacity()==3 and a.fits(I.WOOD,180) and not a.fits(I.WOOD,181),"starter capacity")
		check(GatherDB.CARRY_MAX==3 and Pack.SIZES==[3,5,8],"unchanged line and slot counts")
		a.stock.add(I.WOOD,61)
		a.stock.add(I.STONE,2)
		check(not a.fits(I.MEAT,1) and a.fits(I.WOOD,59) and not a.fits(I.WOOD,60),"mixed slots")
		var recipe=GameData.recipe_by_id("tool_hammer")
		check(a.can_make(recipe) and a.make_one(recipe) and a.count(I.WOOD)==60 and a.count(I.HAMMER)==1,"craft after freeing slot")
		var snapshot=a.save_data()
		check(not a.make_one(recipe) and snapshot==a.save_data(),"failed craft atomic")
		a.stock.take_n(I.HAMMER,1)
		a.stock.add(I.WOOD,1)
		b.stock.add(I.WOOD,125)
		var box=Pack.new(GatherDB.CARRY_MAX)
		box.stock.add(I.STONE,8)
		f.boxes.append({"bag":box,"pos":f.BASE})
		f.nodes.all[0].hp=2
		g.storage.add_item(I.STONE,2)
		check(g.request_order("tool_hammer",1)==1 and f.stock(I.STONE)==0,"reserve before save")
		var free:int=g.storage.free_for(I.WOOD)
		g.storage.add_item(I.WOOD,free)
		f.crew[2].pos=f.BASE
		check(not f.deposit(2) and b.total()==125,"full warehouse")
		var before=b.save_data()
		f.jobs.move(4,Vector2(-80,-80))
		check(f.jobs.state[2].job.is_empty() and b.save_data()==before,"blocked order")
		f.jobs.set_policy(1,"積極攻撃")
		f.jobs.set_policy(2,"無抵抗")
		f.jobs.set_policy(2,"逃げろ")
		f.tactics.aid(4,3)
		f.tactics.command_guard(1)
		check(Field.Record.commit(f),"record crew and terrain")
		var sample:Dictionary=g.get_meta(Field.Record.KEY).duplicate(true)
		sample.policies[0].policy="bogus"
		check(not Field.Record.valid(sample),"ignore invalid combat enum")
		sample.erase("policies")
		check(Field.Record.valid(sample),"field v1 without stances still valid")
		var data=SaveGame.capture(g)
		check(SaveGame.validate(data,g),"save validator")
		check(SaveGame._write_validated(g,data,SLOT,false),"write disposable save")
	print("STORAGE_END checks=",checks," failed=",failed)
	f.queue_free()
	start.queue_free()
	await process_frame
	await process_frame
	quit(1 if failed else 0)

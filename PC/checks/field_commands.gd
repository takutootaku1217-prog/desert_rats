extends SceneTree
## Real input events on the actual viewport. Only the supervised meadow,
## extra worker, resource yields and storage headroom are test fixtures.
## -- video spaces out the first clicks and hovers over the live pack.
const Field=preload("res://scenes/roam/frontier.gd")
const I=GameData.Item
const Pack=preload("res://scenes/valley/field_pack.gd")
var f
var video:=OS.get_cmdline_user_args().has("video")
var slow:=true
var failed:=0
var checks:=0
func check(good:bool,label:String):
	checks+=1
	if not good:failed+=1
	print("PASS " if good else "FAIL ",label)
func wait_field(t:float):
	var until:float=f.clock+t
	while f.clock<until:await process_frame
func click(p:Vector2,right:=false,shift:=false,start:=Vector2.INF):
	var e=InputEventMouseButton.new()
	e.position=p if start==Vector2.INF else start
	if video:
		Input.warp_mouse(e.position)
		if slow:await wait_field(.27)
	e.button_index=MOUSE_BUTTON_RIGHT if right else MOUSE_BUTTON_LEFT
	e.shift_pressed=shift
	e.pressed=true
	Input.parse_input_event(e)
	await process_frame
	if start!=Vector2.INF:
		var drag=InputEventMouseMotion.new()
		drag.position=p
		drag.relative=p-start
		if video:Input.warp_mouse(p)
		Input.parse_input_event(drag)
		await process_frame
		if video and slow:await wait_field(.46)
	e=e.duplicate()
	e.position=p
	e.pressed=false
	Input.parse_input_event(e)
	await process_frame
	await process_frame
	if video and slow:await wait_field(.25)
func button(key:String,shift:=false):
	await click(f.ui.regions[key].get_center(),false,shift)
func foot(i:int)->Vector2:return f.screen(f.crew[i].pos-Vector2(0,18))
func _initialize():run.call_deferred()
func run():
	var start=preload("res://scenes/quarry_winch_trial.tscn").instantiate()
	root.add_child(start)
	var game=start.get_child(0)
	game.set_meta("range_origin_seed",12456)
	game.close_other_panels(null)
	game.process_mode=Node.PROCESS_MODE_DISABLED
	game.visible=false
	var extra=Worker.new()
	extra.setup(game,"射手","grey",game.workers[0].priorities,3)
	extra.weapon=I.RIFLE
	game.add_child(extra)
	game.workers.append(extra)
	f=Field.new()
	f.prepare(game)
	var layer=CanvasLayer.new()
	layer.layer=250
	root.add_child(layer)
	layer.add_child(f)
	# Only the landing meadow is used. No wildlife until the combat check.
	for m in f.wild.all:m.dead=true
	f.tracking=false
	f.nodes.all.clear()
	f.nodes.bins.clear()
	f.nodes.loose_rows.clear()
	for j in 5:
		var n=f.nodes._add(f.BASE+Vector2(115+36*j,115),"twig",[30,30,1,59,1][j],0)
		n.known=true
		n.seen_amount=n.amount
		print("SITE ",j," ",n.pos," accessible=",f.jobs._accessible(0,n.pos))
	f.nodes._add(f.BASE+Vector2(90,-115),"pebble",1,0).known=true
	var bag=f.crew[0].bag
	var r=f.jobs.state
	await wait_field(.3)
	print("READY")
	await click(foot(2))
	check(f.mask==4,"solo")
	await click(foot(3),false,true)
	check(f.mask==12,"shift add")
	await click(foot(2),false,true)
	check(f.mask==8,"shift remove")
	await click(Vector2(726,430),false,false,Vector2(665,290))
	check(f.mask==10,"drag")
	await button("follow")
	await click(foot(0))
	check(r[1].job.get("leader")==0 and r[3].job.get("leader")==0,"two escorts")
	await button("scope0")
	await button("follow")
	await button("scope1")
	check(r[0].job.is_empty(),"cycle refused")
	await button("scope1")
	await click(Vector2(425,415),true)
	check(r[1].job.get("type")=="move" and r[3].job.get("leader")==0,"separate")
	await button("follow")
	await button("scope0")
	check(r[1].job.get("leader")==0,"regroup")
	await button("all")
	check(f.mask==15,"all")
	await click(Vector2(510,468),true)
	await wait_field(2.6)
	var clear:=true
	for i in 4:
		for j in i:
			if f.crew[i].pos.distance_to(f.crew[j].pos)<30:clear=false
	check(clear and r.all(func(x):return x.job.is_empty()),"formation")
	await button("stay")
	await button("scope1")
	await button("scope3",true)
	await button("follow")
	await button("scope0")
	await button("scope0")
	f.tracking=false
	f.camera=Vector2(866,5824)
	bag.stock.add(I.STONE,1)
	await button("area")
	await click(f.screen(f.nodes.all[0].pos)-Vector2(0,5))
	check(r[0].job.get("radius")==330.,"area click")
	slow=false
	if video:Input.warp_mouse(f.ui.regions.scope0.get_center())
	var seen60:=false
	var seen61:=false
	var stayed:=true
	var end:float=f.clock+18
	while f.clock<end and not f.nodes.all[4].empty:
		if bag.count(I.WOOD)==60:seen60=bag.slots().size()==2
		if bag.count(I.WOOD)==61:seen61=bag.slots().size()==3
		if not f.nodes.all[3].empty and (r[0].haul or f.trips[0]):stayed=false
		if f.trips[0] and game.storage.free_for(I.WOOD)==0:
			check(bag.count(I.WOOD)+f.warehouse.count(I.WOOD)==120,"partial warehouse conservation")
			game.storage.capacity_bonus+=300
		await process_frame
	await wait_field(.9)
	check(seen60 and seen61 and stayed,"60,61 mixed before full")
	check(f.nodes.all[4].empty and bag.count(I.WOOD)==1 and f.warehouse.count(I.WOOD)==120,"unload and return")
	check(r[0].job.is_empty() and bag.total()==1,"exhausted keeps cargo")
	check(f.crew[1].pos.distance_to(f.crew[0].pos)<110 and f.crew[3].pos.distance_to(f.crew[0].pos)<130,"escorts close")
	await button("scope0")
	await click(f.screen(f.nodes.all[5].pos)-Vector2(0,4),true)
	await wait_field(.2)
	var k=f.wild._spawn("bug",f.crew[0].pos+Vector2(-146,-52),-1,true)
	var m=f.wild.all[k]
	m.known=true
	f.wild.awake.append(k)
	await button("scope0")
	await button("scope1",true)
	await button("scope3",true)
	await click(f.screen(m.pos)-Vector2(0,10),true)
	if video:Input.warp_mouse(Vector2(1020,466))
	check(r[0].job.get("type")=="fight" and r[0].queue.size()==1,"fight interrupts gathering")
	var ranged:=false
	var melee:=false
	end=f.clock+16.
	while f.clock<end and not m.dead:
		if r[3].animation=="attack" and m.pos.distance_to(f.crew[3].pos)>50:ranged=true
		if r[1].animation=="attack" and m.pos.distance_to(f.crew[1].pos)<42:melee=true
		await process_frame
	check(ranged and melee and m.dead,"front and rear attack")
	await wait_field(7.)
	check(f.nodes.all[5].empty and bag.count(I.STONE)==1,"resume work after fight")
	# Use the same UI to send two leader / follower pairs to opposite sides
	# of the meadow after combat. Keep the recorded 4-person example short.
	if not video:
		await button("scope1")
		await button("follow")
		await button("scope0")
		await button("scope3")
		await button("follow")
		await button("scope2")
		await button("scope0")
		await click(f.screen(f.BASE+Vector2(-182,-85)),true)
		await button("scope2")
		await click(f.screen(f.BASE+Vector2(134,118)),true)
		await wait_field(6.)
		check(f.crew[0].pos.distance_to(f.crew[2].pos)>300.,"independent leaders reach opposite waypoints")
		check(r[1].job.get("leader")==0 and r[3].job.get("leader")==2 and f.crew[1].pos.distance_to(f.crew[0].pos)<85. and f.crew[3].pos.distance_to(f.crew[2].pos)<118.,"two parties stay with separate leaders")
		await button("scope2")
		await button("follow")
		await button("scope1")
		await button("scope0")
		await button("follow")
		await button("scope3")
		check(not r[0].job.has("leader") and r[2].job.get("leader")==1,"four-member follow cycle refused")
		await button("all")
		await button("stay")
	var p=Pack.new()
	p.stock.add(I.WOOD,60)
	var box=Pack.new(GatherDB.CARRY_MAX)
	f.jobs._transfer(p,box)
	check(box.total()==9 and p.total()==51,"box keeps original limit")
	var cart=r[1].wagon
	f.jobs._transfer(p,cart)
	check(cart.total()==24 and p.total()==27,"wagon keeps original limit")
	check(Pack.valid(p.save_data()) and not Pack.valid(p.save_data(),GatherDB.CARRY_MAX),"separate validators")
	f.jobs.follow(2,0)
	f.crew[0].hp=0
	await wait_field(.2)
	check(not r[1].job.has("leader"),"downed leader")
	f.queue_free()
	start.queue_free()
	await process_frame
	await process_frame
	print("FIELD_END checks=",checks," failed=",failed)
	quit(1 if failed else 0)

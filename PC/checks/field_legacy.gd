extends SceneTree
## Same file, two separate source trees, same empty test-only XDG_DATA_HOME.
## Pass "-- old" to the unmodified project at the stated commit.
const Field = preload("res://scenes/roam/frontier.gd")
const Pack = preload("res://scenes/valley/field_pack.gd")
const I = GameData.Item
const PATH = "user://legacy-field-migration-check.json"
var checks = 0
var failed = 0
func check(ok:bool, label:String):
	checks += 1
	if not ok:failed += 1
	print("PASS " if ok else "FAIL ",label)
func _initialize():run.call_deferred()
func run():
	var start = preload("res://scenes/quarry_winch_trial.tscn").instantiate()
	root.add_child(start)
	var g = start.get_child(0)
	g.close_other_panels(null)
	g.process_mode=Node.PROCESS_MODE_DISABLED
	g.visible=false
	var old=OS.get_cmdline_user_args().has("old")
	if not old:
		var record=SaveGame.read(PATH)
		check(not record.is_empty() and SaveGame.apply(g,record),"current game applies original SHA file")
		check(not g.get_meta(Field.Record.KEY,{}).has("extra_packs"),"no backfilled crew in original file")
	else:g.set_meta("range_origin_seed",149211)
	var f=Field.new()
	f.prepare(g)
	root.add_child(f)
	f.set_process(false)
	var a=f.crew[0].bag
	var b=f.crew[1].bag
	if old:
		a.stock.add(I.WOOD,9)
		b.level=1
		b.stock.add(I.IRON_ORE,6)
		b.stock.add(I.STONE,7)
		check(f.crew.size()==2 and a.full() and a.slots().size()==3 and not a.fits(I.WOOD,1),"old three 3-unit starter slots")
		check(b.capacity()==5 and b.slots().size()==5,"old five slots filled with two materials")
		var box=Pack.new()
		box.stock.add(I.STONE,9)
		f.boxes.append({"pos":f.BASE,"bag":box})
		f.nodes.all[0].hp=2
		g.storage.add_item(I.WOOD,2)
		g.storage.add_item(I.STONE,2)
		check(g.request_order("tool_hammer",1)==1,"old order accepted")
		g.storage.add_item(I.WOOD,g.storage.free_for(I.WOOD))
		check(g.storage.free_for(I.WOOD)==0 and box.full(),"old station bin and warehouse full")
		check(Field.Record.commit(f),"old map validated")
		var data=SaveGame.capture(g)
		check(SaveGame.validate(data,g) and SaveGame._write_validated(g,data,PATH,false),"old disposable file created without overwrite")
	else:
		check(f.crew.size()==3 and f.crew[2].bag.total()==0,"third member joins empty")
		check(a.capacity()==3 and a.count(I.WOOD)==9 and a.slots()==[[I.WOOD,9]] and a.fits(I.WOOD,171) and not a.fits(I.WOOD,172),"old 9 consolidated into 1 slot")
		check(b.capacity()==5 and b.count(I.IRON_ORE)==6 and b.count(I.STONE)==7 and b.slots().size()==2,"5 upgraded slots, both materials conserved")
		check(f.boxes.size()==1 and f.boxes[0].bag.full() and f.boxes[0].bag.count(I.STONE)==9 and not f.boxes[0].bag.fits(I.STONE,1),"old station bin retains 9-unit ceiling")
		check(g.storage.free_for(I.WOOD)==0 and f.nodes.all[0].hp==2 and f.seed_value==149211,"full warehouse, location and partial damage restored")
		check(f.stock(I.STONE)==0 and g.cancel_manual_craft("tool_hammer")==1 and f.stock(I.STONE)==2,"old reservation still protected and cancellable")
		check(Field.Record.commit(f) and SaveGame.validate(SaveGame.capture(g),g),"migrated snapshot is valid")
		check(not SaveGame.read(PATH).is_empty(),"original still readable")
	f.queue_free()
	start.queue_free()
	await process_frame
	await process_frame
	print("MIGRATION_END old=",old," checks=",checks," failed=",failed)
	quit(1 if failed else 0)

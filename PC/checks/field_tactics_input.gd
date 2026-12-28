extends SceneTree
## Run with a visible viewport. Feed mouse events through the normal input
## pump. Never inject a hit, a position, a target, an item or a health value.
var checks:=0
var failed:=0
var arena
var f:
	get:return arena.field

func check(ok:bool,note:String):
	checks+=1
	if not ok:failed+=1
	print("PASS " if ok else "FAIL ",note)

func settle():
	await process_frame
	await process_frame
	await process_frame

func mouse(p:Vector2,right:=false,drag_from:=Vector2.INF,shift:=false):
	var e:=InputEventMouseButton.new()
	e.button_index=MOUSE_BUTTON_RIGHT if right else MOUSE_BUTTON_LEFT
	e.position=drag_from if drag_from.is_finite() else p
	e.pressed=true
	e.shift_pressed=shift
	Input.parse_input_event(e)
	await process_frame
	if drag_from.is_finite():
		var m:=InputEventMouseMotion.new()
		m.position=p
		m.relative=p-drag_from
		m.shift_pressed=shift
		Input.warp_mouse(p)
		Input.parse_input_event(m)
		await settle()
	e=e.duplicate()
	e.pressed=false
	e.position=p
	Input.parse_input_event(e)
	await settle()

func button(key:String):
	if not f.ui.regions.has(key):
		check(false,"button exists "+key)
		return
	await mouse(f.ui.regions[key].get_center())

func wait_sim(seconds:float):
	var end:float=f.clock+seconds
	while f.clock<end and not arena.paused:await process_frame

func foot(i:int)->Vector2:return f.screen(f.crew[i].pos-Vector2(0,19))
func mob(k:int)->Vector2:return f.screen(f.wild.all[k].pos-Vector2(0,12))

func _initialize():run.call_deferred()
func run():
	var original:=SaveGame.disabled
	arena=preload("res://scenes/roam/Practice.tscn").instantiate()
	root.add_child(arena)
	await settle()
	check(f.mask==2 and arena.paused and f.clock==0. and original==SaveGame.disabled,"isolated drill leaves global save switch unchanged")
	await button("play")
	await wait_sim(4.05)
	await button("play")
	check(arena.measured and is_equal_approx(arena.first[0],9.),"A without command takes full first hit")
	await button("reset")
	check(arena.paused and f.clock==0. and f.crew[1].hp==100.,"full reset")
	await button("play")
	await wait_sim(2.55)
	await button("brace")
	check(f.tactics.guarding(1),"manual button before contact")
	await wait_sim(1.3)
	await button("play")
	check(arena.measured and is_equal_approx(arena.first[0],2.7),"A manual guard")
	await button("defense")
	check(arena.paused and f.tactics.automatic and f.crew[1].hp==100. and arena.first[1]<0,"switch to B resets under identical conditions")
	await button("play")
	await wait_sim(4.05)
	await button("play")
	check(arena.measured and is_equal_approx(arena.first[0],arena.first[1]),"B blocks without user input")
	await button("drill1")
	await mouse(foot(0))
	await mouse(foot(3),false,Vector2.INF,true)
	check(f.mask==9,"individual and additive click")
	await button("policy")
	await button("stance2")
	check(f.crew[0].policy=="無抵抗" and f.crew[3].policy=="無抵抗" and f.crew[1].policy=="中立","batch stance preserves other members")
	await mouse(Vector2(502,530),false,Vector2(192,156))
	check(f.mask==15 and f.pending=="","ordinary left rectangle selects allies")
	await button("policy")
	await button("stance1")
	await mouse(Vector2(554,510),true,Vector2(570,200))
	check(f.tactics.preview.size()==4 and f.jobs.state.all(func(r):return r.job.get("type")=="stay" and r.job.has("line")),"right line preview and assignment")
	await button("play")
	await wait_sim(2.2)
	await button("play")
	var posted:=true
	for i in 4:
		if f.crew[i].pos.distance_to(f.jobs.state[i].job.to)>5.:posted=false
	check(posted,"all members reach planned positions")
	await button("attack")
	await mouse(Vector2(1018,569),false,Vector2(685,159))
	check(f.mask==15 and f.jobs.state.all(func(r):return r.job.get("type")=="fight" and r.job.get("priority",[]).size()==2),"enemy rectangle while preserving crew selection")
	await button("play")
	await wait_sim(19.)
	await button("play")
	check(f.wild.all[-1].dead and f.wild.all[-2].dead and f.wild.all[-3].dead,"three enemies defeated")
	check(f.jobs.state.all(func(r):return r.job.get("type")=="stay" and r.job.has("line")),"returns to line")
	await button("reset")
	await button("all")
	await mouse(mob(-2),true)
	check(f.jobs.state.all(func(r):return r.job.get("k")==f.wild.all.size()-2),"right click group focus")
	await button("scope3")
	await button("attack")
	await mouse(mob(-1))
	check(f.jobs.state[3].job.get("k")==f.wild.all.size()-1 and f.jobs.state[0].job.get("k")==f.wild.all.size()-2,"individual retarget")
	await button("attack")
	await mouse(Vector2(515,385),true)
	check(f.pending=="" and f.jobs.state[3].job.type=="fight","right cancel does not order movement")
	await button("drill2")
	await button("aid")
	await mouse(foot(0))
	check(f.mask==4 and f.jobs.state[2].job.get("patients")==1,"single patient selected on field")
	await button("play")
	await wait_sim(2.4)
	await button("play")
	check(f.crew[0].hp>76. and f.crew[1].hp==52.,"single heals only indicated member")
	await button("aid")
	await mouse(Vector2(1010,491),false,Vector2(744,152))
	check(f.mask==4 and f.jobs.state[2].job.get("patients")==3,"two patient rectangle")
	await button("play")
	await wait_sim(2.05)
	await button("play")
	check(f.crew[1].hp>52. and f.jobs.state[2].aid_target==1,"low health first")
	await button("aid")
	await button("aid_all")
	check(f.jobs.state[2].job.patients==15,"all including self")
	await button("aid")
	await button("aid_auto")
	check(f.jobs.state[2].job.patients==0,"automatic care")
	await button("follow")
	await button("scope1")
	check(f.jobs.state[2].job.get("leader")==1 and not f.jobs.state[2].job.has("patients"),"card follow supersedes aid")
	await button("scope0")
	await button("aid")
	check(f.pending=="" and f.jobs.state[0].job.type=="stay","no medic, order refused")
	arena.queue_free()
	await settle()
	print("TACTICS_INPUT_END checks=",checks," failed=",failed)
	quit(1 if failed else 0)

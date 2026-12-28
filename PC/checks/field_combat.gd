extends SceneTree
## Deterministic regression using the same frontier, workers, movement,
## attack frames, threat cues and food payment as a real visit. The
## terrain is real. The enemy layout and the simulation clock are fixed.
const Field=preload("res://scenes/roam/frontier.gd")
const I=GameData.Item
const CENTER=Vector2(540,5900)
const DT=1./30.
var failed:=0
var checks:=0
var f
var g
var team
var jobs
var r
var wild
var t
var start
var size:int
func check(ok:bool,label:String):
	checks+=1
	if not ok:failed+=1
	print("PASS " if ok else "FAIL ",label)

func seconds(time:float,animals:=false):
	for frame in ceili(time*30):
		f.clock+=DT
		f.elapsed+=DT
		if animals:wild.tick(DT)
		jobs.tick(DT)

func fresh():
	wild.all.resize(size)
	wild.awake.clear()
	wild.gone.clear()
	wild.falling.clear()
	wild.ecology.remains.clear()
	wild.companions.clear()
	wild.protected=-1
	wild.sweep=.1
	wild.rng.seed=32041
	f.nodes.all.clear()
	f.nodes.bins.clear()
	f.nodes.loose_rows.clear()
	f.nodes.timers.clear()
	f.tracking=false
	f.zoom=1.5
	f.camera=CENTER
	f.mask=1
	f.selected=""
	f.pending=""
	f.returning=false
	t.automatic=false
	r.clear()
	jobs.setup({})
	for i in team.size():
		var c:Dictionary=team[i]
		c.pos=CENTER+[Vector2.ZERO,Vector2(-70,-58),Vector2(-140,50),Vector2(-198,-50)][i]
		c.face=Vector2.RIGHT
		c.action="idle"
		c.status="待機"
		c.policy="中立"
		c.role="待機"
		c.hp=100.
		c.bag=Field.Pack.new()
		wild.previous[i]=c.pos

func animal(p:Vector2,kind:="bug")->Dictionary:
	var k:int=wild._spawn(kind,p,-1,true)
	var m:Dictionary=wild.all[k]
	m.known=true
	m.ready=true
	m.duration=120.
	m.aggressive=false
	m.hunger=.05
	m.speed=74.
	wild.awake.append(k)
	return m

func stances():
	fresh()
	var m:=animal(CENTER+Vector2(30,0))
	seconds(.6)
	check(m.hp==100. and r[0].reactive==-1,"interception ignores neutral wildlife")
	m.target=2
	m.state="chase"
	seconds(.5)
	check(m.hp==100.,"no unassigned chase on another party's behalf")
	m.target=0
	seconds(.6)
	check(m.hp<100.,"interception on commitment")
	m.target=-1
	m.state="idle"
	seconds(.8)
	var hp:float=m.hp
	seconds(1.)
	check(m.hp==hp and r[0].reactive==-1,"stop on disengagement")
	jobs.set_policy(3,"無抵抗")
	m.target=0
	m.state="chase"
	seconds(1.)
	check(m.hp==hp and team[1].policy=="無抵抗" and team[2].policy=="中立","selected noncombat only")
	jobs.attack(1,m.id)
	seconds(.75)
	check(m.hp<hp and team[0].policy=="無抵抗","noncombat accepts explicit order without changing policy")
	fresh()
	m=animal(CENTER+Vector2(54,0))
	var second:=animal(CENTER+Vector2(134,35))
	m.hp=5.
	second.hp=5.
	jobs.set_policy(1,"積極攻撃")
	seconds(3.)
	check(m.dead and second.dead,"offensive reacquires")
	fresh()
	m=animal(CENTER+Vector2(28,0))
	var other:=animal(CENTER+Vector2(110,0))
	jobs.set_policy(1,"積極攻撃")
	jobs.move(1,CENTER+Vector2(0,139))
	seconds(.75)
	check(m.hp==100. and team[0].pos.y>CENTER.y+65,"direct walk overrides automatic engagement")
	jobs.set_role(1,"位置維持")
	var anchor:Vector2=team[0].pos
	seconds(2.)
	check(team[0].pos==anchor and m.hp==100. and other.hp==100.,"hold refuses chase")
	jobs.attack(1,m.id)
	m.hp=3.
	seconds(4.)
	check(m.dead and team[0].pos.distance_to(anchor)<6. and r[0].job.type=="stay","direct attack closes and restores anchor")
	fresh()
	m=animal(CENTER+Vector2(36,0))
	m.target=0
	m.state="chase"
	jobs.follow(2,0)
	seconds(1.5)
	check(m.target==1 and r[1].job.get("leader")==0,"shield protects its assigned leader")
	jobs.set_policy(2,"無抵抗")
	jobs.move(2,CENTER+Vector2(0,-137))
	seconds(3.)
	check(not r[1].job.has("leader") and team[1].pos.distance_to(CENTER+Vector2(0,-137))<6,"individual movement detaches")
	jobs.follow(2,0)
	seconds(2.)
	check(r[1].job.get("leader")==0 and team[1].pos.distance_to(team[0].pos)<97,"rejoin after detachment")
	fresh()
	m=animal(CENTER+Vector2(35,0))
	jobs.set_policy(1,"積極攻撃")
	jobs.set_policy(1,"逃げろ")
	jobs.attack(1,m.id)
	seconds(.5)
	check(team[0].policy=="逃げろ" and team[0].pos.distance_to(f.BASE)<CENTER.distance_to(f.BASE) and m.hp==100.,"flight supersedes attack")
	fresh()
	m=animal(CENTER+Vector2(32,0))
	jobs.attack(1,m.id)
	f.hurt(0,72.,m.pos)
	seconds(.75)
	check(r[0].resting and not (f.all_mask() & 1) and m.hp==100. and not t.guard(0),"critical HP preempts attack and defense")
	fresh()
	m=animal(CENTER+Vector2(33,0))
	jobs.attack(1,m.id)
	seconds(.1)
	f.go_base()
	seconds(.6)
	check(m.hp==100. and team[0].pos.distance_to(f.BASE)<CENTER.distance_to(f.BASE),"recall cancels pending contact")
	f.cancel_recall()

func perception():
	fresh()
	var m:=animal(CENTER+Vector2(168,0))
	m.aggressive=true
	m.sense=140.
	seconds(1.,true)
	check(m.target<0 and m.state=="idle","outside individual perception")
	m.sense=170.
	seconds(.5,true)
	check(m.state=="alert" and m.target==-1,"enter sight, warning before attack")
	seconds(.65,true)
	check(m.state=="chase" and m.target==0 and m.pos.x<m.home.x,"aggressive commits and closes")
	m.pursuit=75.
	seconds(.1,true)
	check(m.target==-1 and m.state=="home","short pursuit respected")
	fresh()
	m=animal(CENTER+Vector2(164,0))
	m.sense=208.
	m.leash=120.
	m.aggressive=true
	seconds(1.2,true)
	check(m.target==-1 and m.cool>0,"home limit independent of sight")
	fresh()
	m=animal(CENTER+Vector2(92,0))
	m.temper="巣守り"
	seconds(2.5,true)
	check(m.target==-1 and team[0].hp==100.,"nonaggressive wildlife stays neutral")
	team[0].pos=m.pos-Vector2(30,0)
	wild.strike(m.id,0)
	check(m.target==0 and m.state=="chase","preserve natural retaliation")
	fresh()
	m=animal(CENTER+Vector2(74,0),"goat")
	m.temper="威嚇好き"
	seconds(1.6,true)
	check(m.target<0 and m.cool>0,"display-only goat")
	fresh()
	m=animal(CENTER+Vector2(180,0),"goat")
	m.aggressive=true
	m.sense=186.
	m.pursuit=160.
	seconds(1.45,true)
	check(m.target<0 and m.cool>0,"secondary encounter obeys individual pursuit")

func selection():
	fresh()
	var a:=animal(CENTER+Vector2(87,0))
	var b:=animal(CENTER+Vector2(135,92))
	var neutral:=animal(CENTER+Vector2(51,-100))
	a.hp=15.
	b.hp=15.
	var protected:=animal(CENTER+Vector2(100,23))
	protected.bond=33
	protected.owner=0
	var friend:=animal(CENTER+Vector2(60,42))
	friend.tamed=true
	var npc:=animal(CENTER+Vector2(54,58))
	npc.friendly=true
	var safe:=animal(CENTER+Vector2(82,78))
	safe.npc=true
	f.mask=15
	var rect:=Rect2(f.screen(CENTER+Vector2(38,-28)),Vector2(210,239))
	f.pending="attack"
	t.priority(rect)
	check(f.mask==15 and f.pending=="" and r.all(func(v):return v.job.get("k")==a.id and v.job.priority.size()==1 and v.job.priority[0].k==b.id),"attack box snapshots eligible IDs and preserves allied selection")
	seconds(.72)
	check(a.hp<15. and b.hp==15. and neutral.hp==100.,"focus hits first only, no area damage")
	seconds(3.)
	check(a.dead and b.dead and neutral.hp==100. and r.all(func(v):return v.job.is_empty()),"ordered targets exhausted, outside untouched")
	check(protected.hp==100. and friend.hp==100. and npc.hp==100. and safe.hp==100.,"bonded, tamed, friendly and NPC ignored")
	for ally in [friend,npc,safe]:
		team[0].pos=ally.pos-Vector2(28,0)
		jobs.attack(1,ally.id)
		wild.strike(ally.id,0)
		check(r[0].job.is_empty() and ally.hp==100.,"friendly attack rejected at order and contact "+str(ally.id))
	fresh()
	a=animal(CENTER+Vector2(25,0))
	b=animal(CENTER+Vector2(33,25))
	a.hp=2.
	jobs.attack(1,a.id,false,[t.target(b.id)])
	b.generation+=1
	seconds(1.)
	check(a.dead and b.hp==100. and r[0].job.is_empty(),"slot reuse cannot inherit priority")
	fresh()
	a=animal(CENTER+Vector2(31,0))
	jobs.attack(1,a.id)
	seconds(.1)
	a.tamed=true
	seconds(.7)
	check(a.hp==100. and r[0].job.is_empty(),"tame between swing and contact")
	fresh()
	a=animal(CENTER+Vector2(48,0))
	a.hp=4.
	var n:Dictionary=f.nodes._add(CENTER+Vector2(0,27),"twig",3,0)
	n.known=true
	jobs.gather(1,0,0)
	seconds(.2)
	jobs.attack(1,a.id)
	seconds(4.)
	check(a.dead and n.empty and team[0].bag.count(I.WOOD)==3,"manual battle interrupts and resumes harvesting exactly once")

func _initialize():run.call_deferred()
func run():
	start=preload("res://scenes/quarry_winch_trial.tscn").instantiate()
	root.add_child(start)
	g=start.get_child(0)
	g.set_meta("range_origin_seed",12456)
	g.close_other_panels(null)
	g.process_mode=Node.PROCESS_MODE_DISABLED
	g.visible=false
	var extra:=Worker.new()
	extra.setup(g,"射手","grey",g.workers[0].priorities,3)
	extra.weapon=I.RIFLE
	g.add_child(extra)
	g.workers.append(extra)
	f=Field.new()
	f.prepare(g)
	root.add_child(f)
	f.set_process(false)
	team=f.crew
	jobs=f.jobs
	r=jobs.state
	wild=f.wild
	t=f.tactics
	size=wild.all.size()
	for m in wild.all:m.dead=true
	stances()
	perception()
	selection()
	medical()
	deployment()
	defense()
	feeding()
	print("COMBAT_END checks=",checks," failed=",failed)
	f.queue_free()
	start.queue_free()
	await process_frame
	await process_frame
	quit(1 if failed else 0)

func medical():
	fresh()
	check(t.capable(2) and not t.capable(0) and not t.capable(1) and not t.capable(3),"medical rank required")
	var meals:int=f.stock(I.FOOD)
	team[0].hp=78.
	team[1].hp=52.
	team[2].pos=CENTER+Vector2(-235,0)
	t.aid(3,1)
	seconds(.2)
	check(r[0].job.is_empty() and r[1].job.is_empty() and team[0].hp==78.,"no unqualified aid")
	t.aid(15,1)
	var start_at:Vector2=team[2].pos
	seconds(.4)
	check(r[2].aid_target==0 and team[2].pos.distance_to(start_at)>26. and team[0].hp==78. and not r[2].job.has("leader"),"out of range walks without following or free healing")
	seconds(1.4)
	check(team[0].hp>78. and team[1].hp==52. and team[2].pos.distance_to(team[0].pos)<=t.AID_RANGE,"single patient even with a lower HP teammate")
	var pulse:float=r[2].aid_ready
	t.aid(4,3)
	seconds(.1)
	check(r[2].aid_target==1 and r[2].aid_ready==pulse,"lowest percentage and no cooldown reset on reassignment")
	seconds(2.)
	check(team[1].hp>52. and r[2].job.patients==3,"specified group")
	team[3].hp=33.
	t.aid(4,15)
	seconds(2.)
	check(r[2].aid_target==3 and team[3].hp>33.,"all chooses lower outside previous group")
	t.aid(4,0)
	seconds(1.6)
	check(r[2].aid_target==3 and r[2].job.patients==0,"automatic local triage")
	for c in team:c.hp=100.
	seconds(.2)
	pulse=r[2].aid_ready
	var last:Vector2=team[2].pos
	team[0].pos+=Vector2(150,0)
	seconds(2.5)
	check(r[2].aid_target==-1 and r[2].aid_ready==pulse and team[2].pos==last and meals==f.stock(I.FOOD),"all healthy, no cast, chase or food charge")
	team[2].hp=99.
	seconds(.1)
	check(team[2].hp==100. and is_equal_approx(r[2].gained,1.),"new damage wakes healer and caps final pulse")
	jobs.follow(4,0)
	team[0].hp=76.
	seconds(4.)
	check(team[0].hp==76. and r[2].job.get("leader")==0,"follow is not a healing order")
	fresh()
	team[0].pos=Vector2(-500,-500)
	team[0].hp=37.
	team[1].hp=76.
	t.aid(4,3)
	seconds(.7)
	check(team[0].hp==37. and team[1].hp>76. and r[2].aid_target==1,"skip unreachable patient and treat reachable one")
	fresh()
	team[0].hp=45.
	team[2].pos=team[0].pos+Vector2(-60,0)
	f.nodes._add(CENTER-Vector2(30,0),"granite",3,0)
	t.aid(4,1)
	seconds(.1)
	check(team[0].hp==45.,"no healing through rock")
	seconds(3.)
	check(team[0].hp>45. and f.terrain.melee_clear(team[2].pos,team[0].pos),"approach around rock")
	fresh()
	team[0].hp=60.
	t.aid(4,1)
	var m:=animal(team[2].pos+Vector2(30,0))
	m.hp=5.
	jobs.attack(4,m.id)
	seconds(2.)
	check(m.dead and r[2].job.get("type")=="aid" and team[0].hp>60.,"resume aid after explicit engagement")
	fresh()
	team[0].hp=60.
	t.aid(4,1)
	team[2].hp=29.
	seconds(.4)
	check(r[2].resting and team[0].hp==60.,"retreat over healing")

func deployment():
	fresh()
	f.mask=15
	var a:=CENTER+Vector2(42,-110)
	var b:=CENTER+Vector2(42,110)
	var plan:Array=t.line(a,b).duplicate(true)
	check(plan.size()==4 and r.all(func(v):return v.job.is_empty()),"preview is non-mutating")
	var final:Array=t.line(a,b,true)
	check(plan==final and r.all(func(v):return v.job.get("type")=="stay"),"preview commits same line")
	seconds(3.)
	var gap:=INF
	var arrived:=true
	for i in team.size():
		arrived=arrived and team[i].pos.distance_to(r[i].job.to)<=5. and absf(team[i].pos.x-a.x)<5.1
		for j in i:gap=minf(gap,team[i].pos.distance_to(team[j].pos))
	check(arrived and gap>=63.,"walk onto line with gaps")
	var sniper=team[3]
	var origin:Vector2=sniper.pos
	var m:=animal(origin+Vector2(168,0))
	m.target=0
	m.state="chase"
	seconds(1.2)
	check(m.hp<100. and sniper.pos==origin,"deployed rifle covers ally from post")
	m.pos+=Vector2(100,0)
	seconds(1.2)
	check(sniper.pos==origin and r[3].reactive==-1,"no pursuit beyond rifle range")
	t.respond(3,m)
	check(r[3].animation!="dodge","automatic response cannot break a line")
	f.hurt(3,6.,origin+Vector2(35,0))
	seconds(.8)
	check(sniper.pos.distance_to(r[3].job.to)<=5.,"returns after forced recoil")
	fresh()
	f.mask=15
	final=t.line(CENTER,CENTER+Vector2(2,1),true)
	gap=INF
	for i in final.size():
		for j in i:gap=minf(gap,final[i].p.distance_to(final[j].p))
	check(gap>=48. and final.all(func(row):return row.p!=t.NONE),"short stroke expands rather than stacking")
	fresh()
	f.mask=3
	f.nodes._add(a,"granite",3,0)
	team[2].pos=b
	final=t.line(a,b,true)
	check(final.size()==2 and final.all(func(row):return row.p!=t.NONE and row.p.distance_to(a)>=23. and row.p.distance_to(b)>=48.),"avoid deposit and unselected ally")
	var previous:Dictionary=r[0].job
	final=t.line(Vector2(-500,-100),Vector2(-500,200),true)
	check(final.all(func(row):return row.p==t.NONE) and is_same(previous,r[0].job),"impossible placement retains old orders")
	final=t.line(Vector2(20,5820),Vector2(20,5970),true)
	check(final.size()==2 and final.all(func(row):return row.p.x>=32 and f.terrain.walkable(row.p,row.i)),"search near impassable edge")
	fresh()
	jobs.set_role(3,"位置維持")
	jobs.follow(2,0)
	check(r[1].job.get("leader")==0,"follow overrides hold")
	f.mask=3
	t.line(a,b,true)
	check(not r[1].job.has("leader") and r[1].job.type=="stay","line overrides follow")

func guard_trial(mode:String)->float:
	fresh()
	t.automatic=mode=="auto"
	team[0].pos=CENTER-Vector2(187,84)
	team[1].pos=CENTER
	wild.previous=team.map(func(c):return c.pos)
	jobs.set_role(15,"位置維持")
	var m:=animal(CENTER+Vector2(210,0))
	m.sense=235.
	m.aggressive=true
	m.temper="執念深い"
	seconds(2.8,true)
	check(m.state=="warn" and m.target==1 and team[1].hp==100.,"same incoming lane "+mode)
	if mode=="manual":t.command_guard(2)
	seconds(1.42,true)
	var damage:float=100.-team[1].hp
	print("GUARD sample ",mode," damage=",damage," saved=",r[1].saved)
	return damage

func defense():
	var base:=guard_trial("none")
	var a:=guard_trial("manual")
	var b:=guard_trial("auto")
	check(is_equal_approx(base,9.) and a>0 and a<base and is_equal_approx(a,b),"A and B share mitigation and both take damage")
	fresh()
	t.command_guard(3)
	check(t.guarding(0) and t.guarding(1) and not t.guarding(2),"manual selected group")
	f.hurt(0,10.,CENTER+Vector2(20,0))
	f.hurt(1,10.,CENTER+Vector2(20,0))
	check(team[0].hp<team[1].hp and team[1].hp<100. and not t.guarding(1),"front-line modifier, one hit only")
	f.hurt(1,10.,CENTER+Vector2(20,0))
	check(is_equal_approx(team[1].hp,87.) and not t.guard(1),"second hit unreduced, cannot spam")
	seconds(t.RECOVERY+.1)
	check(t.guard(1),"cooldown clears")
	seconds(t.WINDOW+.1)
	f.hurt(1,10.,CENTER+Vector2(20,0))
	check(is_equal_approx(team[1].hp,77.) and not t.guard(1),"expired stance not invincible")
	fresh()
	t.automatic=true
	t.command_guard(3)
	check(not t.guarding(0) and not t.guarding(1),"B waits for cue")
	var m:=animal(CENTER+Vector2(60,0),"neck")
	t.respond(0,m)
	check(not t.guarding(0),"harmless nudge cannot spend auto guard")
	m=animal(CENTER+Vector2(60,0),"bug")
	m.target=0
	t.respond(1,m)
	t.respond(3,m)
	check(t.guarding(1) and not t.guarding(3),"different incidental guard behavior with rifle")
	fresh()
	t.automatic=true
	m=animal(CENTER+Vector2(20,0))
	m.target=0
	m.feeds=1
	m.pulse=0
	wild._post_dash(m)
	seconds(.74,true)
	check(team[0].hp<100 and team[0].hp>97. and r[0].saved>0,"automatic guard on committed pulse")
	fresh()
	t.command_guard(2)
	f.go_base()
	check(not t.guarding(1),"recall supersedes guard")
	f.cancel_recall()

func feeding():
	fresh()
	var m:=animal(CENTER+Vector2(38,0))
	m.hp=14.
	jobs.set_policy(15,"積極攻撃")
	jobs.attack(3,m.id)
	var meals:int=f.stock(I.FOOD)
	check(meals>=2 and wild.feed(m.id,0,I.FOOD),"existing food request")
	seconds(1.3,true)
	check(m.hp==m.max_hp and m.bond>0 and f.stock(I.FOOD)==meals-1 and r[1].job.is_empty(),"one real food charge and attacks cancelled")
	jobs.attack(2,m.id)
	seconds(.9,true)
	check(m.hp==m.max_hp and r[1].job.is_empty(),"nonowner cannot hit bonded animal under assault")
	jobs.attack(1,m.id)
	seconds(.45)
	check(m.hp<m.max_hp and m.hp>0.,"owner can deliberately weaken for next meal")
	m.hp=4.
	check(wild.feed(m.id,0,I.FOOD),"second offer")
	seconds(1.45,true)
	check(m.tamed and wild.companions.has(m.id) and m.hp==m.max_hp and f.stock(I.FOOD)==meals-2,"taming completed and charged twice")
	jobs.attack(15,m.id)
	seconds(2.,true)
	check(m.hp==m.max_hp and r.all(func(v):return v.reactive<0),"companion safe under assault and explicit focus")
	fresh()
	m=animal(CENTER+Vector2(38,0))
	m.hp=50.
	meals=f.stock(I.FOOD)
	check(wild.feed(m.id,0,I.FOOD),"prepare cancelled feeding")
	seconds(.3,true)
	jobs.set_policy(1,"逃げろ")
	seconds(1.,true)
	check(f.stock(I.FOOD)==meals and m.bond==0 and wild.protected==-1,"retreat cancels feeding without charge")

extends SceneTree
## Deterministic simulation of field jobs with real terrain/routes and stock.
## Only the resource layout, hazards and clock are controlled by this check.
const Field=preload("res://scenes/roam/frontier.gd")
const Pack=preload("res://scenes/valley/field_pack.gd")
const I=GameData.Item
var failed:=0
var checks:=0
var f
var jobs
var game
var r
var team
func check(ok:bool,label:String):
	checks+=1
	if not ok:failed+=1
	print("PASS " if ok else "FAIL ",label)
func seconds(t:float):
	for n in ceili(t*30):
		f.clock+=1./30.
		f.elapsed+=1./30.
		jobs.tick(1./30.)
func site(offset:Vector2,n:int,art:="twig")->int:
	var p=f.nodes._add(f.BASE+offset,art,n,0)
	p.known=true
	p.seen_amount=n
	# Loose cargo intentionally reuses an exhausted world's row.
	return f.nodes.all.find_custom(func(node):return is_same(node,p))
func _initialize():run.call_deferred()
func run():
	var start=preload("res://scenes/quarry_winch_trial.tscn").instantiate()
	root.add_child(start)
	game=start.get_child(0)
	game.set_meta("range_origin_seed",12456)
	game.close_other_panels(null)
	game.process_mode=Node.PROCESS_MODE_DISABLED
	game.visible=false
	game.storage.capacity_bonus=800
	f=Field.new()
	f.prepare(game)
	root.add_child(f)
	f.set_process(false)
	jobs=f.jobs
	r=jobs.state
	team=f.crew
	for m in f.wild.all:m.dead=true
	f.wild.awake.clear()
	f.nodes.all.clear()
	f.nodes.bins.clear()
	f.nodes.loose_rows.clear()
	f.nodes.timers.clear()
	var a=site(Vector2(115,115),3)
	var b=site(Vector2(170,115),3)
	var far=site(Vector2(-300,0),1)
	var bad=site(Vector2(370,115),1)
	check(not jobs._accessible(0,f.nodes.all[bad].pos) and f.nodes.all[bad].pos.distance_to(f.nodes.all[b].pos)<330.,"in-range resource in impassable river")
	jobs.gather(1,a,0)
	seconds(5.)
	check(f.nodes.all[a].empty and not f.nodes.all[b].empty and r[0].job.is_empty() and not f.trips[0],"single target")
	jobs.gather(1,b,2)
	seconds(6.)
	check(f.nodes.all[b].empty and not f.nodes.all[far].empty and team[0].bag.count(I.WOOD)==6 and not f.trips[0],"bounded collection")
	jobs.dock(1,false)
	seconds(5.)
	check(game.storage.count_of(I.WOOD)==6 and team[0].bag.total()==0,"manual dock once")
	var center=site(Vector2(140,95),3)
	var blocked=site(Vector2(198,97),1)
	f.nodes.all[blocked].tier=3
	var reachable=site(Vector2(90,120),2)
	jobs.gather(1,center,2)
	seconds(6.)
	check(f.nodes.all[reachable].empty and not f.nodes.all[blocked].empty and not f.nodes.all[bad].empty and team[0].bag.total()==5,"skip locked tier and inaccessible")
	team[0].bag.stock.add(I.STONE,1)
	team[0].bag.stock.add(I.FOOD,1)
	var ore=site(Vector2(144,115),2,"ore")
	jobs.gather(1,ore,2)
	seconds(9.)
	check(f.nodes.all[ore].empty and team[0].bag.count(I.IRON_ORE)==2 and team[0].bag.total()==2 and f.trips[0]==2,"distinct fourth item triggers unload")
	jobs.dock(1,false)
	seconds(4.)
	var box=Pack.new(GatherDB.CARRY_MAX)
	f.boxes.append({"pos":f.BASE+Vector2(100,70),"bag":box})
	for mode in [3,4]:
		var initial:int=game.storage.count_of(I.WOOD)
		var first:=site(Vector2(120,130),3)
		for n in 11:site(Vector2(148+25*(n%5),85+32*floori(n/5.)),3)
		jobs.gather(7,first,mode)
		seconds(50.)
		var total:int=game.storage.count_of(I.WOOD)-initial
		print("RELAY mode=",mode," received=",total," box=",box.total()," stocks=",team.map(func(c):return c.bag.total())," carts=",r.map(func(s):return s.wagon.total())," calls=",r.map(func(s):return s.loaded_trips))
		check(total==36 and not box.total() and r.all(func(s):return s.job.is_empty() and s.wagon.total()==0),"relay completion "+str(mode))
		if mode==3:check(r.any(func(s):return s.loaded_trips>0),"cart actually used")
	var first=team[0]
	var shield=team[1]
	var medic=team[2]
	check(jobs.formation_role(0)=="近接" and jobs.formation_role(1)=="防御" and jobs.formation_role(2)=="支援","campaign roles")
	game.storage.add_item(I.RIFLE,1)
	check(game.equip_weapon(game.workers[0],I.RIFLE) and jobs.formation_role(0)=="遠距離" and game.storage.count_of(I.RIFLE)==0,"equipment selects ranged role")
	check(game.unequip_weapon(game.workers[0]) and jobs.formation_role(0)=="近接" and game.storage.count_of(I.RIFLE)==1,"equipment restored")
	first.pos=f.BASE+Vector2(200,130)
	shield.pos=first.pos+Vector2(-55,0)
	medic.pos=first.pos+Vector2(10,-100)
	jobs.follow(2,0)
	jobs.set_policy(1,"逃げろ")
	seconds(.1)
	check(not r[1].job.has("leader"),"escape clears follow")
	jobs.set_policy(1,"中立")
	first.hp=0.
	seconds(.1)
	check(r[2].assisting and not r[1].assisting and f.all_mask()==6,"support prioritizes downed crew")
	seconds(2.)
	check(first.hp>=20. and r[0].resting,"support rescues and injured returns")
	seconds(13.)
	check(first.hp>=65 and not r[0].resting,"recover")
	first.pos=f.BASE+Vector2(115,105)
	shield.pos=first.pos+Vector2(46,0)
	medic.pos=first.pos+Vector2(-80,0)
	var k:int=f.wild._spawn("bug",first.pos+Vector2(156,0),-1,true)
	var mob=f.wild.all[k]
	mob.known=true
	mob.state="chase"
	mob.target=0
	mob.hp=120.
	f.wild.awake.append(k)
	jobs.set_role(7,"位置維持")
	var post:Vector2=shield.pos
	seconds(2.)
	check(shield.pos==post and mob.hp==120.,"hold ignores remote aggressor")
	jobs.follow(2,0)
	var safe:=site(medic.pos-f.BASE+Vector2(-20,0),2,"pebble")
	jobs.gather(4,safe,0)
	seconds(2.5)
	check(f.nodes.all[safe].empty and medic.bag.count(I.STONE)==2,"untargeted gatherer continues safely")
	check(mob.hp<120. and mob.target==1 and r[1].job.get("leader")==0,"defender intercepts for leader")
	mob.dead=true
	seconds(2.)
	check(shield.pos.distance_to(first.pos)<89 and r[1].job.get("leader")==0,"guard returns to leader")
	# A stationary target makes spacing directly measurable without relying
	# on the timing of a particular wild animal's dodge.
	var enemy:int=f.wild._spawn("bug",f.BASE+Vector2(-100,110),-1,true)
	var rival=f.wild.all[enemy]
	f.wild.awake.append(enemy)
	rival.known=true
	for i in 3:team[i].pos=rival.pos+Vector2(-2+i*2,-100)
	jobs.attack(7,enemy)
	seconds(2.2)
	var clearance:=INF
	for i in 3:
		for j in i:clearance=minf(clearance,team[i].pos.distance_to(team[j].pos))
	print("MELEE clearance=",clearance," HP=",rival.hp)
	check(clearance>=31. and rival.hp<rival.max_hp and team.all(func(c):return c.pos.distance_to(rival.pos)<=42.),"shared melee target has separate positions")
	jobs.set_role(7,"位置維持")
	var stone:=site(Vector2(-100,72),3,"granite")
	first.pos=rival.pos+Vector2(0,-41)
	var health:float=rival.hp
	check(not jobs.can_strike(0,rival.pos),"rock blocks a hit within weapon range")
	f.wild.strike(enemy,0)
	check(health==rival.hp,"no damage through rock")
	jobs.attack(7,enemy)
	seconds(2.)
	check(rival.hp<health and f.nodes.all[stone].hp==4,"group flanks intact rock")
	rival.dead=true
	jobs.set_role(7,"位置維持")
	medic.pos=f.BASE+Vector2(-164,115)
	var dest:Vector2=f.BASE+Vector2(-222,128)
	jobs.move(4,dest)
	f.go_base()
	seconds(.2)
	f.cancel_recall()
	var interrupted:Vector2=medic.pos
	seconds(1.)
	check(not f.returning and r[2].hold and r[2].job.get("type")=="move" and medic.pos==interrupted and medic.bag.count(I.STONE)==2,"cancel recall keeps load and job paused")
	jobs.set_role(4,"再開")
	seconds(3.)
	check(not r[2].hold and r[2].job.is_empty() and medic.pos.distance_to(dest)<7. and medic.bag.count(I.STONE)==2,"cancelled recall resumes without duplicating cargo")
	# Exercise three real personal stacks with normal three-unit drops.
	# The 61st pile is collected only after the 180-unit delivery.
	var piles:=[]
	for row in 61:
		piles.append(site(Vector2(-40+29*(row%8),-115+29*floori(row/8.)),3,"wood"))
	check(piles.size()==61 and piles.all(func(id):return id>=0 and f.nodes.all[id].art=="wood" and piles.count(id)==1),"all 61 pile handles distinct, including reused row")
	var stored:int=game.storage.count_of(I.WOOD)
	var trips:int=f.trips[0]
	jobs.gather(1,piles[36],2)
	var early:=false
	var peak:=0
	for step in 1500:
		seconds(.1)
		peak=maxi(peak,first.bag.total())
		if f.trips[0]>trips and peak!=180:early=true
		if r[0].job.is_empty():break
	check(not early and peak==180 and f.trips[0]==trips+1 and game.storage.count_of(I.WOOD)-stored==180,"61 ordinary piles unload exactly once at 180")
	check(piles.all(func(id):return f.nodes.all[id].empty) and first.bag.count(I.WOOD)==3 and r[0].job.is_empty() and not f.nodes.all[far].empty,"183 units conserved, last 3 stay with owner")
	jobs.dock(1,false)
	seconds(5.)
	# Exercise the actual blocked-cart fallback with no usable personal slot.
	# Eight three-unit stacks must remain as collectible, saved world objects.
	first.bag.stock.add(I.WOOD,180)
	r[0].wagon.stock.add(I.STONE,24)
	jobs._secure_cart(0)
	check(jobs.cargo_pack(0)==r[0].wagon and r[0].wagon.full() and r[0].wagon.slots().size()==8 and first.bag.full(),"24-unit cart separate from 180-unit personal pack")
	jobs._park_load(0)
	jobs._park_load(0)
	var stacks=f.nodes.all.filter(func(n):return n.loose and not n.empty and n.item==I.STONE)
	check(not r[0].loaded and r[0].wagon.total()==0 and first.bag.count(I.WOOD)==180 and stacks.size()==8 and stacks.all(func(n):return n.amount==3),"parking a blocked cart twice leaves exactly eight ground bundles")
	check(Field.Record.commit(f),"blocked cart bundles included in valid world snapshot")
	f.queue_free()
	start.queue_free()
	await process_frame
	await process_frame
	print("ORDERS_END checks=",checks," failed=",failed)
	quit(1 if failed else 0)

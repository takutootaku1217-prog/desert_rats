extends RefCounted
## Field-only directives. CrewOrders still owns travel, work, weapons, rescue
## and cooldowns. No inventory or town state is copied into these orders.
const POLICIES := ["中立","積極攻撃","無抵抗"]
const LABELS := {"中立":"迎撃","積極攻撃":"攻勢","護衛":"護衛","無抵抗":"非戦闘","逃げろ":"退避"}
const AID_RANGE := 82.
const AID_INTERVAL := 1.15
const AID_BASE := CrewStatusDB.HP_REST_RATE*8.
const GAP := 49.
const WINDOW := 1.45
const RECOVERY := 4.2
const BLOCK := .55
const FRONT_BONUS := .15
const NONE := Vector2(-1,-1)

var f
var automatic := false
var preview := []
var last_line := []
var line_time := -1.
var formation := 0

func _init(field):
	f=field

func policy(i:int)->String:
	return LABELS.get(f.crew[i].policy,"迎撃")

func available(i:int)->bool:
	return not f.returning and f.all_mask() & (1<<i) and f.crew[i].policy!="逃げろ"

func selected()->int:
	var out:=0
	for i in f.crew.size():
		if f.mask & (1<<i) and available(i):out|=1<<i
	return out

func _first_aid(w)->bool:
	return "first_aid" in w.skills or SkillDB.skill_name("first_aid") in w.skills

func capable(i:int)->bool:
	var w=f.main.workers[i]
	return w.ranks.get(GameData.Field.MEDIC,0)>0 or _first_aid(w)

func medics()->int:
	var members:=selected()
	for i in f.crew.size():
		if not capable(i):members &= ~(1<<i)
	return members

func aid(mask:int,patients:int):
	var sent:=0
	for i in f.crew.size():
		if not mask & (1<<i) or not available(i) or not capable(i):continue
		f.jobs._issue(i,{"type":"aid","role":"回復","patients":patients})
		sent+=1
	if sent==0:
		f.pending=""
		f.notice("保健の心得がある仲間を選択")
		return
	f.pending=""
	f.selected=""
	f.notice("回復　"+patient_label(patients))
	print("ROAM aid medics=",mask," patients=",patients," t=",snappedf(f.clock,.01))

func patient_label(patients:int)->String:
	if patients==0:return "自動"
	if patients==(1<<f.crew.size())-1:return "全員"
	var names:=PackedStringArray()
	for i in f.crew.size():
		if patients & (1<<i):names.append(f.crew[i].name)
	return "・".join(names)

func _can_treat(a:Vector2,b:Vector2)->bool:
	return a.distance_squared_to(b)<=AID_RANGE*AID_RANGE and f.terrain.melee_clear(a,b)

# Try a position on the reachable side of a bank, even when only the
# recipient has boots. Never pulse through rock or the wall of a ruin.
func _aid_post(i:int,target:Vector2)->Vector2:
	var src:Vector2=f.crew[i].pos
	var toward:=target.direction_to(src)
	for angle in [0.,.72,-.72,1.5,-1.5,2.3,-2.3,PI]:
		var p:=target+toward.rotated(angle)*(AID_RANGE-10.)
		if _can_treat(p,target) and f.jobs._accessible(i,p) and not f.terrain.route(src,p,i).is_empty():return p
	if f.jobs._accessible(i,target) and not f.terrain.route(src,target,i).is_empty():return target
	return NONE

func tick_aid(i:int,dt:float):
	var c:Dictionary=f.crew[i]
	var r=f.jobs.state[i]
	var mask:int=r.job.patients
	if not capable(i):
		f.jobs._finish(i)
		return
	var chosen:=-1
	var least:=1.
	var blocked:=false
	for j in f.crew.size():
		var ally:Dictionary=f.crew[j]
		if mask!=0 and not (mask & (1<<j)):continue
		if ally.hp<=0 or ally.hp>=CrewStatusDB.MAX_HP:continue
		if r.aid_skip.get(j,0.)>f.clock:
			blocked=true
			continue
		var ratio:float=ally.hp/CrewStatusDB.MAX_HP
		if ratio<least:
			least=ratio
			chosen=j
	if chosen!=r.aid_target:
		r.reset_path()
		r.aid_target=chosen
	if chosen<0:
		c.status="回復経路なし" if blocked else "回復待機"
		return
	var patient:Dictionary=f.crew[chosen]
	var p:Vector2=patient.pos
	if not _can_treat(c.pos,p):
		if r.dest==NONE or not _can_treat(r.dest,p) or f.clock>=r.aid_route_at:
			r.aid_post=_aid_post(i,p)
			r.aid_route_at=f.clock+.42
		if r.aid_post==NONE or f.jobs._go(i,r.aid_post,.25,dt,patient.name+"の元へ")<0:
			r.aid_skip[chosen]=f.clock+1.5
			r.aid_target=-1
			r.reset_path()
			c.status="回復経路なし"
		return
	r.reset_path()
	c.status=patient.name+"を回復"
	if i!=chosen:c.face=c.pos.direction_to(p)
	if f.clock<r.aid_ready:return
	var w=f.main.workers[i]
	var rate:float=w.field_mult(GameData.Field.MEDIC)
	if _first_aid(w):rate*=1.+SkillDB.SKILLS["first_aid"].value
	var amount:=minf(CrewStatusDB.MAX_HP-patient.hp,AID_BASE*rate)
	if amount<=0:return
	patient.hp+=amount
	r.aid_ready=f.clock+AID_INTERVAL
	r.aid_pulse=f.clock
	r.aid_last=chosen
	var receiver=f.jobs.state[chosen]
	receiver.treated=f.clock
	receiver.gained=amount
	if OS.is_debug_build():print("ROAM heal ",i," -> ",chosen," amount=",amount," hp=",patient.hp)

# One successful block per stance, recovery starts when the stance begins.
# A/B changes only when the same action is requested. No i-frames.
func guarding(i:int)->bool:
	return f.jobs.state[i].guard_until>f.clock and available(i)

func guard(i:int)->bool:
	var r=f.jobs.state[i]
	if not available(i) or r.guard_ready>f.clock or r.frozen>f.clock or r.loaded:return false
	if r.animation in ["hit","dodge"] or r.assisting:return false
	r.guard_until=f.clock+WINDOW
	r.guard_ready=f.clock+RECOVERY
	r.interrupt()
	f.crew[i].status="防御中"
	print("ROAM guard ",i," mode=","B" if automatic else "A"," t=",snappedf(f.clock,.01))
	return true

func command_guard(mask:int):
	if automatic:
		f.notice("B 自動防御中　切替で A 手動へ")
		return
	var n:=0
	for i in f.crew.size():
		if mask & (1<<i) and guard(i):n+=1
	if n==0:f.notice("防御の準備中",1.)

func respond(i:int,m:Dictionary,pulse:=false):
	if guarding(i):return
	var member=f.main.workers[i]
	# The front line braces for incidental hits too. Ranged allies keep
	# firing unless directly threatened by a lane, bite or strong pulse.
	if automatic and m.kind!="neck" and (m.target==i or not member.weapon_is_ranged() or (pulse and m.power>=1.)):
		if guard(i):return
	if pulse or f.jobs.state[i].job.get("type")=="stay":return
	if f.crew[i].policy in ["中立","護衛","無抵抗","逃げろ"]:f.jobs.dodge(i)

func receive(i:int,amount:float)->float:
	var r=f.jobs.state[i]
	if amount<=0 or not guarding(i):return amount
	var fraction:=BLOCK+(FRONT_BONUS if f.jobs.formation_role(i)=="防御" else 0.)
	r.guard_until=0.
	r.blocked=f.clock
	r.saved=amount*clampf(fraction,0.,.85)
	print("ROAM block ",i," incoming=",amount," saved=",r.saved," t=",snappedf(f.clock,.01))
	return amount-r.saved

# A priority list is a snapshot of visible individuals. Slot generations
# prevent a repopulated animal inheriting an old order.
func target(k:int)->Dictionary:
	var m:Dictionary=f.wild.all[k]
	return {"k":k,"gen":m.generation,"center":m.pos}

func priority(rect:Rect2):
	var group:=[]
	var origin:=Vector2.ZERO
	var count:=0
	var mask:=selected()
	for i in f.crew.size():
		if mask & (1<<i):
			origin+=f.crew[i].pos
			count+=1
	if not count:return
	origin/=count
	for k in f.wild.awake:
		if not f.jobs._valid_mob(k):continue
		var m:Dictionary=f.wild.all[k]
		if m.bond>0 or m.react>0 or f.wild.protected==k or not f.visible_at(m.pos):continue
		if rect.has_point(f.screen(m.pos-Vector2(0,14))):group.append(target(k))
	if group.is_empty():
		f.notice("囲んだ中に攻撃できる相手がいません")
		return
	group.sort_custom(func(a,b):return origin.distance_squared_to(a.center)<origin.distance_squared_to(b.center))
	var first:Dictionary=group.pop_front()
	f.jobs.attack(mask,first.k,false,group)
	f.pending=""
	f.notice("優先攻撃　%d体"%[group.size()+1])
	print("ROAM priority ",first.k," + ",group," mask=",mask)

func _free(i:int,p:Vector2,taken:Array)->bool:
	if not f.jobs._accessible(i,p) or f.display.on_ship(p):return false
	# Terrain cells alone do not include intact ore, standing trees or
	# field crates. Reject a footprint on top of any of those.
	for k in f.nodes.nearby(Rect2(p-Vector2(24,24),Vector2(48,48))):
		var site:Dictionary=f.nodes.all[k]
		if not site.empty and (site.art in f.nodes.MINES or site.art in f.nodes.TREES) and site.pos.distance_squared_to(p)<23.*23.:return false
	for box in f.boxes:
		if box.pos.distance_squared_to(p)<24.*24.:return false
	for q in taken:
		if p.distance_squared_to(q)<(GAP-1.)*(GAP-1.):return false
	for k in f.wild.awake:
		var m:Dictionary=f.wild.all[k]
		if not m.dead and m.pos.distance_squared_to(p)<32.*32. and f.visible_at(m.pos):return false
	return not f.terrain.route(f.crew[i].pos,p,i).is_empty()

func _slot(i:int,p:Vector2,axis:Vector2,taken:Array)->Vector2:
	if _free(i,p,taken):return p
	for radius in [26.,50.,76.]:
		for turn in [2,-2,0,4,1,-1,3,-3]:
			var q:Vector2=p+axis.rotated(turn*PI/4.)*radius
			if _free(i,q,taken):return q
	return NONE

func line(a:Vector2,b:Vector2,commit:=false)->Array:
	var mask:=selected()
	var key:=[a,b,mask]
	if not commit and last_line==key and f.clock-line_time<.16:return preview
	preview=[]
	last_line=key
	line_time=f.clock
	var axis:=a.direction_to(b)
	if axis.is_zero_approx():return preview
	var members:=[]
	var taken:=[]
	for i in f.crew.size():
		var r=f.jobs.state[i]
		if mask & (1<<i) and not r.loaded:
			members.append(i)
		else:
			taken.append(f.crew[i].pos)
			if r.job.has("to"):taken.append(r.job.to)
	if members.size()<2:
		if commit:f.notice("配置は荷車を運んでいない仲間を２人以上選択")
		return preview
	# Project onto the line to minimize crossings, independent of drag direction.
	members.sort_custom(func(i,j):return f.crew[i].pos.dot(axis)<f.crew[j].pos.dot(axis))
	var interval:=maxf(GAP,a.distance_to(b)/(members.size()-1))
	var middle:=(a+b)*.5
	if commit:formation+=1
	var placed:=0
	for index in members.size():
		var i:int=members[index]
		var ideal:=middle+axis*((index-(members.size()-1)*.5)*interval)
		var p:=_slot(i,ideal,axis,taken)
		preview.append({"i":i,"p":p,"ideal":ideal})
		if p==NONE:
			taken.append(f.crew[i].pos)
			continue
		taken.append(p)
		placed+=1
		if commit:f.jobs._issue(i,{"type":"stay","role":"位置維持","to":p,"line":formation})
	if commit:
		f.selected=""
		f.notice("配置　%d人　射程内のみ応戦"%placed if placed==members.size() else "配置 %d / %d　通れない仲間は元の指示を継続"%[placed,members.size()])
		print("ROAM line ",preview)
	return preview

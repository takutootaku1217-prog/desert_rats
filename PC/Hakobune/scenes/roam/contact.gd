extends RefCounted
## Local cues only. Nothing here owns an attack timer, position, or inventory.
const Sound = preload("foley.gd")
var mix:=Sound.new()
var steps:=[0.,0.]
var last_heavy:={}
var last_rustle:={}
var prints:=[]
var canopies:={}
var nearby:=[]
var actor_mark:=[]
var quarry_mark:=[]
const RUSTLE_LIFE:=.19
var delivery:=-30.
var f

func _init(field):
	f=field

func setup():
	mix.setup(f)
	while steps.size()<f.crew.size():steps.append(0.)

func strike(p:Vector2,kind:String):
	if mix.pool.is_empty() or not f.visible_at(p):return
	if kind in ["rich","vein","core","crystal"]:mix.play("iron",f.screen(p),-10.,1.14 if kind in ["core","crystal"] else .93)
	elif kind in ["granite","moss"]:mix.play("stone",f.screen(p),-10.)
	elif kind in ["maple","fir","oak"]:mix.play("chop",f.screen(p),-10.)
	else:mix.play("leaf",f.screen(p),-13.)

func tell(m:Dictionary,act:String):
	if mix.pool.is_empty() or not f.visible_at(m.pos):return
	var p:Vector2=f.screen(m.pos)
	if act=="warn":
		match m.kind:
			"neck":mix.play("puff",p,-11.,.72)
			"goat":mix.play("bleat",p,-12.)
			_:mix.play("hiss",p,-9.)
	elif act=="stun" and m.get("crashed",false):mix.play("clatter",p,-8.)
	elif act=="windup":mix.play("leaf",p,-12.)
	elif act=="rush":mix.play("swipe" if m.kind=="glider" else "thump",p,-12.)

func hit(i:int,source:Vector2,damage:float):
	var p:Vector2=f.crew[i].pos
	if not f.bounds().has_point(p):return
	actor_mark.append([f.clock,p,p.direction_to(source),damage>0])
	mix.play("snap" if damage>0 else "thump",f.screen(p),-10. if damage>0 else -18.)

func quarry_strike(jaws:Vector2,prey:Vector2,flying:bool):
	# Keep both ends of the actual contact. Do not attach a cue to an
	# animal as it runs into the fog, or play a sound for an unseen hunt.
	var view:Rect2=f.bounds()
	if not view.has_point(jaws) or not view.has_point(prey):return
	if not f.visible_at(jaws) or not f.visible_at(prey):return
	quarry_mark.append([f.clock,jaws,prey,flying])
	mix.play("quarry",f.screen(prey),-17. if flying else -18.,1.09 if flying else .76)

func landed():
	delivery=f.clock
	mix.play("dock",Vector2(930,130),-15.)

func _print(p:Vector2,heavy:bool,splash:bool):
	if prints.size()>=22:prints.pop_front()
	prints.append([f.clock,p,heavy,splash])

func steps_at(i:int,travel:float):
	if travel<=0. or mix.pool.is_empty():return
	steps[i]+=travel
	var span:=28. if f.jobs.using_cart(i) else 24.
	if steps[i]<span:return
	steps[i]=fmod(steps[i],span)
	var p:Vector2=f.crew[i].pos
	var cell:int=f.terrain.floor_map[f.terrain._id(f.terrain._cell(p))]
	var kind:String=f.terrain.zone(p)
	var sound:="step"
	if cell==f.terrain.WADE or (kind=="marsh" and cell==0):sound="water"
	elif cell in [f.terrain.BRIDGE,f.terrain.FOOT,f.terrain.SLAB] or kind in ["cave","rock"]:sound="stone"
	elif kind=="forest":sound="leaf"
	mix.play(sound,f.screen(p),-24. if i==f.active else -31.,1.06 if i else .96)
	if sound=="water":_print(p,false,true)

func tick():
	while not quarry_mark.is_empty() and f.clock-quarry_mark[0][0]>=RUSTLE_LIFE:quarry_mark.pop_front()
	while not prints.is_empty() and f.clock-prints[0][0]>.62:prints.pop_front()
	while not actor_mark.is_empty() and f.clock-actor_mark[0][0]>.26:actor_mark.pop_front()
	for k in canopies.keys():
		if f.clock-canopies[k]>.39:canopies.erase(k)
	nearby.clear()
	var frame:Rect2=f.bounds().grow(70.)
	for k in f.wild.awake:
		var m:Dictionary=f.wild.all[k]
		if m.dead or not frame.has_point(m.pos) or not f.visible_at(m.pos):continue
		# Forests should still provide cover for healthy, undisturbed residents.
		var focus:bool=(f.selected=="mob" and f.target==k) or (f.hover=="mob" and f.hover_id==k)
		if focus or m.tamed or m.rare or m.hp<m.max_hp or m.target>=0 or m.state in [
			"alarm","circle","chase",
			"warn","rush","thrust","pounce","jump","hunt","windup","bite","startle","flee","stun","attack","feed","react","prowl","alert"]:
			nearby.append(m)
		if m.kind!="neck" or m.state not in ["walk","roam","friend","move","home","approach","pursue","flee"]:continue
		var last:Vector2=last_heavy.get(k,m.pos)
		if not last_heavy.has(k):last_heavy[k]=m.pos
		if last.distance_squared_to(m.pos)<900.:continue
		last_heavy[k]=m.pos
		mix.play("thump",f.screen(m.pos),-22.,.85)
		_print(m.pos,true,false)

func foliage(k:int,r:Rect2,foot:Vector2,tree:=true)->float:
	# Negative keys are distant firs, already drawn behind the actors.
	# Lower their contrast only where a visible silhouette would blend in.
	var distant:=k<0
	var alpha:=.46 if distant else .30
	for m:Dictionary in nearby:
		var point:Vector2=m.pos
		if not distant and point.y>foot.y+1.:continue
		if absf(point.x-foot.x)>r.size.x*.5:continue
		var high:float=54. if m.kind=="neck" else (21. if m.kind=="hare" else 30.)
		if not (r.has_point(point-Vector2(0,11)*m.size) or r.has_point(point-Vector2(0,high)*m.size)):continue
		var moving:bool=m.state in ["flee","walk","hunt","rush","chase","roam","pounce","prowl"]
		if tree and moving and not distant and not canopies.has(k) and f.clock-float(last_rustle.get(k,-5.))>2.:
			mix.play("leaf",f.screen(foot),-21.)
			last_rustle[k]=f.clock
		canopies[k]=f.clock
		return alpha
	return lerpf(alpha,1.,smoothstep(.05,.38,f.clock-float(canopies[k]))) if canopies.has(k) else 1.

func ground(c:Node2D):
	for row in prints:
		var at:Vector2=row[1]
		var t:float=(f.clock-row[0])/.62
		if row[3]:
			for j in 2:
				var ring:=PackedVector2Array()
				for n in 8:
					var a:=n*.36+PI*j
					ring.append((at+Vector2.from_angle(a)*Vector2(1.,.43)*(7.+t*20.)).round())
				c.draw_polyline(ring,Color(.76,.97,1.,.78*(1.-t)),2.)
		for n in 5:
			var q:=at+Vector2((n-2)*(4.+t*7.),n%2*3.-(14. if row[3] else 8.)*sin(PI*t))
			var shade:=Color(.67,.94,1.,.83*(1.-t)) if row[3] else Color(.92,.75,.54,.56*(1.-t))
			c.draw_rect(Rect2(q.round(),Vector2(2+n%2,3) if row[3] else Vector2(5,4)),shade)

func _scatter(c:Node2D,row:Array):
	var t:float=(f.clock-row[0])/RUSTLE_LIFE
	var a:Vector2=row[1]
	var b:Vector2=row[2]
	if t<0. or t>=1. or not f.visible_at(a) or not f.visible_at(b):return
	var direction:=a.direction_to(b)
	var seat:=b-direction*6.-Vector2(0,13.)
	var fade:=1.-t*t
	if t<.47:
		c.draw_rect(Rect2(seat.round()-Vector2(3,2),Vector2(6,4)),Color(1.,.98,.78,fade))
	# Leaves from a rushing wing; rounded grit from the burrower's impact.
	for i:int in [-1,0,1]:
		var drift:Vector2=direction*(3.+(i+1)*2.)+Vector2(18.*i,-12.+6.*i*i)
		var p:Vector2=(seat+drift*(.34+t)+Vector2(0,-11.*sin(PI*t))).round()
		var rim:=Color(.14,.23,.13,fade)
		var lit:=Color(1.,.91,.60,fade)
		if row[3]:
			var v:=Vector2(4+absi(i),i*4-1)
			c.draw_line(p-v,p+v,rim,5.)
			c.draw_line(p-v*.8,p+v*.8,Color(.84,.98,.46,fade) if i else lit,3.)
		else:
			c.draw_rect(Rect2(p-Vector2(4,3),Vector2(8,6)),rim)
			c.draw_rect(Rect2(p-Vector2(3,2),Vector2(6,4)),lit)
			c.draw_rect(Rect2(p-Vector2(3,0),Vector2(6,2)),Color(.84,.6,.34,fade))

func foreground(c:Node2D):
	for mark in quarry_mark:_scatter(c,mark)
	for row in actor_mark:
		var t:float=(f.clock-row[0])/.26
		var at:Vector2=row[1]+row[2]*9.-Vector2(0,18.)
		for j in 6:
			var a:=Vector2.from_angle(TAU*j/6.+.2)
			var shade:=Color(1.,.84,.56,1.-t) if row[3] else Color(.88,.99,.94,.7-t*.7)
			c.draw_line((at+a*(6.+13.*t)).round(),(at+a*(12.+18.*t)).round(),shade,2.)
	var age:float=f.clock-delivery
	if age>=0. and age<.75:
		for j in 5:
			var q:Vector2=f.BASE+Vector2(32+j*8,-29.-age*41.-5.*sin(j*2.))
			var tint:=Color(.95,.92,.56,sin(PI*age/.75))
			c.draw_rect(Rect2(q.round(),Vector2(2,7)),tint)
			c.draw_rect(Rect2((q+Vector2(-2,2)).round(),Vector2(6,2)),tint)

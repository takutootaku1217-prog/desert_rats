extends Node2D
## Small non-combatants. All observations refer to live field state.
## No extra inventory or collision bodies; the hunt and crew keep priority.
const Sheet:=preload("../crew_motion/sheets.gd")
const ANIMALS:={
	64:preload("res://jade_wildlife/64/actor.tscn"),
	65:preload("res://jade_wildlife/65/actor.tscn"),
	67:preload("res://jade_wildlife/67/actor.tscn"),
	68:preload("res://jade_wildlife/68/actor.tscn"),
	69:preload("res://jade_wildlife/69/actor.tscn")
}
const NAMES:={64:"ムギウサギ",65:"カワマル",67:"ヤブドリ",68:"コケイノシシ",69:"ホタルオ"}
var f
var species:int
var art:AnimatedSprite2D
var marks:=PackedVector2Array()
var trail:=PackedVector2Array()
var stop:=0
var elapsed:=0.0
var action:="idle"
var next_call:=0.0
var facing:=1
var stride:=0.0
var pulse:=-1.0
var distance_moved:=0.0
var startled:=false
var focus
var signal_point:Vector2
var calls:=0
var tracking:=false
var last_report:=""

static func ranges(field)->Array:
	var list:Array=[]
	if field.grove:
		list=[[64,178,380,234,363,340,421],[64,277,387,305,431,384,440],
			[68,920,358,858,432,979,389],[67,1002,465,963,537,901,489]]
	elif field.tidal:
		list=[[65,407,530,411,559,405,580],[69,793,293,876,241,936,273]]
	elif field.wind:
		list=[[67,965,494,949,569,907,592]]
	else:
		list=[[64,264,362,344,324,402,351],[65,464,368,528,360,486,313],
			[68,764,407,808,380,870,375]]
	return list

func install(field,data:Array)->void:
	f=field
	species=data[0]
	art=ANIMALS[species].instantiate()
	add_child(art)
	art.stop()
	for j in range(1,data.size(),2):marks.append(Vector2(data[j],data[j+1]))
	# Revisited habitats can find the animal elsewhere in the same patch.
	stop=(f.resources.size()+species)%marks.size()
	position=marks[stop]
	signal_point=position
	next_call=f.clock+.55+species%4*.37
	show_pose()

func _draw()->void:
	draw_set_transform(Vector2(0,-3),0.0,Vector2(1.0,.38))
	draw_circle(Vector2.ZERO,12,Color("36223485"))

func show_pose()->void:
	var clip:=StringName(action+"_"+Sheet.DIRECTIONS[facing])
	if clip!=art.animation: art.animation=clip
	var count:=art.sprite_frames.get_frame_count(clip)
	var frame:=floori(elapsed*art.sprite_frames.get_animation_speed(clip))
	art.frame=floori(stride*count)%count if action=="walk" else mini(frame,count-1)
	art.position=Vector2.ZERO
	if species==64 and action=="special":
		art.position.y=-roundf(7.0*sin(PI*clampf((elapsed-.24)/.72,0,1)))

func react(what:String)->void:
	action=what
	elapsed=0
	if what!="walk":trail.clear()

func look(at:Vector2)->void:
	var dir:=position.direction_to(at)
	if dir.length_squared()>.1:facing=Sheet.direction(dir,facing)

func nearest(wanted:Array,max_dist:float):
	var nearest_spot
	for spot in f.resources:
		if not wanted.has(spot.art):continue
		var d:=position.distance_to(spot.pos)
		if d<max_dist:
			max_dist=d
			nearest_spot=spot
	return nearest_spot

func next_point(avoid:Vector2=Vector2.ZERO)->void:
	var dest:=(stop+1)%marks.size()
	if avoid!=Vector2.ZERO:
		for i in marks.size():
			if marks[i].distance_squared_to(avoid)>marks[dest].distance_squared_to(avoid):dest=i
	stop=dest
	trail=f.paths.route(position,marks[stop])
	if trail.is_empty():react("idle")
	else:react("walk")

func leg(dt:float)->void:
	if trail.is_empty():
		react("sense")
		return
	var to:Vector2=trail[0]
	if position.distance_to(to)<.03:
		trail.remove_at(0)
		return
	var gaze:=trail[mini(4,trail.size()-1)]
	var d:=to-position
	look(gaze)
	var delta:=d.normalized()
	var scalar:=Vector2(delta.x/16.0,delta.y/9.033).length()
	var speed:float=(2.35 if startled else 1.5)/scalar
	var was:=position
	position=position.move_toward(to,speed*dt)
	distance_moved+=position.distance_to(was)
	stride=fmod(stride+position.distance_to(was)*scalar,1.0)

func hint()->String:
	match species:
		64:
			if focus and f.resources.has(focus):return "草むらの"+focus.title()+"に合図"
			return "枝や小石を探している"
		65:
			if not f.tidal:return "浅瀬は徒歩　荷車は南の橋"
			if f.paths.bridged:return "浮桟橋なら潮の影響なし"
			return "南の砂州は満ち潮" if f.COAST.flood(f.clock) else "南の砂州が渡りやすい"
		67:
			if f.joined or f.defeated:return "巣はもう安全"
			return "巣の近くで鳴く　西の箱が安全"
		68:
			match sniff():
				"ore":return "地面に残る鉄鉱石のにおい"
				"rich":return "鉄製ピッケルで掘れる岩に反応"
				"vein":return "東の鉄のにおいを追っている"
			return "鉄のにおいが消えたようだ"
		69:
			if focus and f.resources.has(focus):
				if focus.art=="core" and not f.tip:return "深層の光　澄晶刃で採掘"
				return focus.title()+"の方に尾灯"
			return "掘れる晶柱を探している"
	return ""

# Tracks a neglected ore bundle before unbroken veins. No reward is
# spawned by sniffing or by the F6 and F13 soil effects.
func ore_scent():
	for kind in ["ore","rich","vein"]:
		var point=nearest([kind],365)
		if point:return point
	return null

func sniff()->String:
	var s=ore_scent()
	return s.art if s else ""

func start_call()->void:
	signal_point=position
	focus=null
	match species:
		64:
			focus=nearest(["vinebud","fruit"],195) if f.grove else nearest(["twig","pebble"],161)
			if focus:signal_point=focus.pos
		65:
			signal_point=Vector2(505,607) if f.tidal else Vector2(560,360)
		67:
			if f.joined or f.defeated:
				next_point()
				return
			signal_point=f.encounter.pos
		68:
			focus=ore_scent()
			if focus:signal_point=focus.pos
		69:
			focus=nearest(["core" if f.tip else "crystal"],352)
			if not focus:focus=nearest(["core","crystal"],370)
			if focus:signal_point=focus.pos
	look(signal_point)
	react("special")

func cue()->void:
	pulse=0.0
	if focus and not f.resources.has(focus):
		pulse=-1
		focus=null
		return
	calls+=1
	var info:=hint()
	if OS.is_debug_build() and last_report!=info:
		print("BANK ",species," ",info," near=",position.round()," signal=",signal_point," at=",snappedf(f.clock,.01))
	last_report=info

func step(dt:float)->void:
	if f.returning:return
	elapsed+=dt
	if pulse>=0:
		pulse+=dt
		if pulse>1.4:pulse=-1
	if focus and not f.resources.has(focus):
		pulse=-1
		focus=null
	var first:Vector2=f.encounter.hunter
	var close:Vector2=first if first.distance_squared_to(position)<f.actor.distance_squared_to(position) else f.actor
	if not startled and close.distance_squared_to(position)<43*43:
		startled=true
		look(close)
		react("startle")
	if startled and position.distance_to(close)>105:startled=false
	if species==67 and not f.defeated and not f.joined:
		var danger:bool=f.relay.site==0 and f.relay.active() or f.encounter.phase!=f.Tame.Phase.WILD
		if danger and not tracking and action!="startle":
			start_call()
			next_call=f.clock+6.0
		tracking=danger
	if species==65 and f.tidal:
		# First tail slap (F10) coincides with the new tide, then a smaller splash at F15.
		var until:float=f.COAST.PERIOD-fmod(f.clock,f.COAST.PERIOD)
		var in_time:=until<=10.0/12
		if in_time and not tracking and action!="startle":start_call()
		tracking=in_time
	if action=="startle":
		if elapsed>.49:next_point(close)
	elif action=="special":
		var t:=10.0/12 if species in [65,69] else .5
		if elapsed>=t and elapsed-dt<t:cue()
		if elapsed>=20.0/12:
			next_call=f.clock+4.7+stop*.63
			next_point()
	elif action=="walk":
		leg(dt)
	elif f.clock>=next_call and not (species==65 and f.tidal):
		start_call()
	elif action=="sense" and elapsed>1.33:
		react("idle")
	elif action=="idle" and elapsed>1.52:
		next_point()
	show_pose()

func under_pointer(point:Vector2)->bool:
	return point.distance_squared_to(position-Vector2(0,16))<22*22

func paint_effect()->void:
	if pulse<0 or f.returning:return
	var t:=pulse/1.4
	var base:=position-Vector2(0,15)
	if species==68:
		root_soil()
		return
	if species==65:
		for i in 2:
			var u:=pulse-i*5.0/12
			if u<0 or u>1:continue
			var q:=position+position.direction_to(signal_point)*16
			f.draw_set_transform(q,0,Vector2(1,.48))
			f.draw_arc(Vector2.ZERO,7+u*18,0,TAU,16,Color(.67,1.,1.,.87*(1-u)),2)
			f.draw_set_transform(Vector2.ZERO)
			for p in [-1.,1.]:
				var d:=q+Vector2(p*(3+10*u),-14*sin(PI*u))
				f.draw_rect(Rect2(d,Vector2(3,4)),Color(.8,.98,1.,1-u))
		return
	if species==67:
		if f.defeated or f.joined:return
		for k in 3:
			var a:=Vector2(0,-1).rotated((k-1)*.6)
			var p:=base+a*(26+sin(PI*t)*4)
			f.draw_line(p,p+a*7,Color(1.,.74,.18,1.-t),3)
		return
	if not focus:return
	var shade:=Color("fff29c") if species==64 else Color("9fffe9")
	shade.a=1-t
	var q:=signal_point
	if species==69:
		q=base.lerp(signal_point,smoothstep(0,.7,t))
		q.y-=sin(PI*minf(1,t/.7))*26
	for k in 4:
		var a:=Vector2.UP.rotated(k*PI/2)
		f.draw_line(q+a*2,q+a*(7+2*sin(PI*t)),shade,2.0)


func root_soil()->void:
	var direction:=position.direction_to(signal_point)
	if direction==Vector2.ZERO:direction=Vector2.DOWN
	for pass_index in 2:
		var t:=pulse-pass_index*7.0/12.0
		if t<0.0 or t>.42:continue
		var u:=t/.42
		var snout:=position+direction*18.0
		for i in [-1,0,1]:
			var q:Vector2=snout+direction*((10+3*i)*u)+direction.orthogonal()*(i*9*u)
			q.y-=(9-2*i)*sin(PI*u)
			f.draw_rect(Rect2(q.round(),Vector2(3,3)),Color("754128") if i==0 else Color("bb7840"))
	if not focus or not f.resources.has(focus):return
	if f.encounter.phase in [f.Tame.Phase.WARN,f.Tame.Phase.WINDUP]:return
	# From the second dirt kick, mark the actual item with a shadowed
	# glint. Never draw over a worker's feet, or over an attack warning.
	for j in [f.worker,f.encounter.job]:
		if j.actor.distance_to(signal_point)<40:return
	var u:float=(pulse-.32)/1.06
	if u<0 or u>1:return
	var q:Vector2=signal_point-Vector2(0,27 if focus.art=="ore" else 58)
	q.y-=roundf(4*sin(PI*u))
	var a:=minf(1,sin(PI*u)*2.)
	var rim:=Color(.19,.18,.12,a)
	var star:=Color(1,.85,.27,a)
	for size in [1,0]:
		var pad:int=size*2
		f.draw_rect(Rect2(q-Vector2(1+pad,8+pad),Vector2(3+2*pad,17+2*pad)),rim if size else star)
		f.draw_rect(Rect2(q-Vector2(6+pad,1+pad),Vector2(13+2*pad,3+2*pad)),rim if size else star)
		f.draw_rect(Rect2(q-Vector2(3+pad,3+pad),Vector2(7+2*pad,7+2*pad)),rim if size else star)
	f.draw_rect(Rect2(q-Vector2(1,3),Vector2(3,7)),Color(1,1,.9,a))

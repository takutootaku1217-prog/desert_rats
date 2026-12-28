extends RefCounted
## Draw the same authored eight-direction frames in the field's footpoint order.
const Hatchet=preload("res://living_art/hatchet.gd")
const View=preload("../valley/view.gd")
const Sheets=preload("../crew_motion/sheets.gd")
const FRAMES=[preload("res://nezu_all/d_frames.tres"),preload("../crew_motion/art/goggles.tres")]
const BOX=preload("res://assets/canyon_recovery/v2/props/item_storage_box.png")
const SHOW={GameData.Item.IRON_ORE:"ore",GameData.Item.WOOD:"wood",GameData.Item.STONE:"stone",GameData.Item.FOOD:"berries",GameData.Item.PRISM:"gem",GameData.Item.MEAT:"meat",GameData.Item.TIDE_FLAX:"flax",GameData.Item.CARAPACE:"shell"}
const GOLD=Color("ffdc80")
const MINT=Color("8ff5d8")
const INK=Color("0b232c")
var f
var specs:=[]
var fx:={}
var last:=[]
var silhouettes:={}
var strides:=[0.,0.]

func _init(field):f=field
func setup():
	for p in ["res://nezu_all/d_full.json","res://scenes/crew_motion/art/goggles.json"]:
		var clip=JSON.parse_string(FileAccess.get_file_as_string(p))
		for row in clip.actions.values():
			if row.has("fx"):fx[row.fx]=load(row.fx)
		specs.append(clip)
	for c in f.crew:last.append(c.pos)
	while specs.size()<f.crew.size():
		specs.append(specs[specs.size()%2])
		strides.append(0.)
func tick(dt:float):
	for i in f.crew.size():
		var a=f.crew[i]
		var d:Vector2=a.pos-last[i]
		d.y/=specs[i].ground_y_ratio
		if a.action=="walk":
			strides[i]+=d.length()/specs[i].stride_px
			f.cues.steps_at(i,d.length())
		last[i]=a.pos
	f.cues.tick()

func _ellipse(c:Node2D,p:Vector2,w:float,h:float,tint:Color):
	var points:=PackedVector2Array()
	for j in 14:points.append(p+Vector2.from_angle(TAU*j/14.)*Vector2(w,h))
	c.draw_colored_polygon(points,tint)

func _hero(c:Node2D,i:int):
	var a:Dictionary=f.crew[i]
	var p:Vector2=a.pos.round()
	var what:String="hurt" if a.action=="hit" else a.action
	var brace:bool=f.tactics.guarding(i)
	if brace:what="ready"
	if not specs[i].actions.has(what):what="idle"
	var cfg:Dictionary=specs[i].actions[what]
	var h:=Sheets.direction(a.face,0)
	var anim:StringName=what+"_"+Sheets.DIRECTIONS[h]
	var n:int=FRAMES[i%2].get_frame_count(anim)
	var step:=clampi(int(floor(a.phase*n)),0,n-1)
	if what in ["idle","walk"]:
		step=floori((f.clock if what=="idle" else strides[i])*cfg.fps)%n
	var cell:Texture2D=FRAMES[i%2].get_frame_texture(anim,step)
	var where:=Rect2(p-Vector2(48,66),Vector2(96,96))
	if brace:
		var t:float=f.tactics.WINDOW-(f.jobs.state[i].guard_until-f.clock)
		var sink:=roundf(5.*smoothstep(0.,.16,t))
		where.position.y+=sink
		where.size.y-=sink
		step=clampi(floori(t*cfg.fps),0,n-1)
		cell=FRAMES[i%2].get_frame_texture(anim,step)
	if f.mask & (1<<i):
		_ellipse(c,p,19,8,INK)
		_ellipse(c,p,18,7,GOLD if i==f.active else MINT)
	_ellipse(c,p,16,6,Color("231929a4"))
	var cart:bool=f.jobs.using_cart(i)
	if cart:c.draw_texture_rect(View.CART,Rect2(p+Vector2(8,-30),Vector2(44,44)),false)
	var k:int=f.jobs.state[i].swing
	var cut:bool=what=="mine" and k>=0 and k<f.nodes.all.size() and f.nodes.all[k].art in ["maple","oak","fir"]
	if cut:Hatchet.draw(c,i%2,h,step,where,cell)
	else:c.draw_texture_rect(cell,where,false,[Color.WHITE,Color.WHITE,Color("ffacd6"),Color("a1d7ff")][i])
	if not cut and cfg.has("fx"):
		c.draw_texture_rect_region(fx[cfg.fx],where,Rect2(Vector2(step,h)*96,Vector2(96,96)))
	var slots:Array=f.jobs.cargo_pack(i).slots()
	if slots:
		var icon:Texture2D=View.ART.get(SHOW.get(slots[0][0],"wood"))
		c.draw_texture_rect(icon,Rect2(p+ (Vector2(14,-36) if cart else Vector2(-26,-29)),Vector2(25,25)),false)

# Keep the tool's full overhead arc clear. A healthy worker already has
# a selection ring, a pointer and a health gauge on the command strip.
func _beacon(c:Node2D,i:int):
	var a:Dictionary=f.crew[i]
	var p:Vector2=a.pos.round()
	var hurt:bool=a.hp<99.95
	var active:bool=i==f.active
	# The two original walk cycles are reused. A small numbered tab
	# distinguishes extra party members even while they swing an axe.
	if i>=2:
		var at:=p+Vector2(17,-44)
		c.draw_rect(Rect2(at-Vector2(9,10),Vector2(18,20)),INK)
		c.draw_rect(Rect2(at-Vector2(8,9),Vector2(16,18)),Color("ffb9d7") if i==2 else Color("a1d7ff"))
		c.draw_string(f.font,at+Vector2(-8,5),str(i+1),HORIZONTAL_ALIGNMENT_CENTER,16,14,INK)
	if not active and not hurt:return
	var y:=p-Vector2(0,59)
	# Put the active member on the upper row when both are on one tile.
	for other in f.crew:
		if active and other!=a and absf(other.pos.x-p.x)<34. and absf(other.pos.y-p.y)<21. and other.hp<99.95:
			y.y=minf(y.y,other.pos.y-79.)
	if hurt:
		c.draw_rect(Rect2(y-Vector2(16,3),Vector2(32,5)),INK)
		c.draw_rect(Rect2(y-Vector2(15,2),Vector2(roundf(30*a.hp/100.),3)),MINT if a.hp>30 else Color.ORANGE_RED)
	if active:
		var pt:Vector2=y-Vector2(0,(10 if hurt else 0)+roundf(sin(4*f.clock)*1.5))
		c.draw_colored_polygon([pt+Vector2(-9,-7),pt+Vector2(9,-7),pt+Vector2(0,4)],INK)
		c.draw_colored_polygon([pt+Vector2(-6,-6),pt+Vector2(6,-6),pt+Vector2(0,1)],GOLD)

# Test the solid part of the sprite, not its transparent margins. The crew
# and cargo travel behind the mooring and their drop point on every trip.
func _prop(c:Node2D,t:Texture2D,r:Rect2,depth:float):
	var covered:=PackedVector2Array()
	for member in f.crew:
		var foot:Vector2=member.pos
		if foot.y>depth or not r.grow(36).has_point(foot):continue
		for point in [foot-Vector2(0,30),foot-Vector2(0,17),foot-Vector2(0,9)]:
			if not r.has_point(point):continue
			if _painted(t,r,point):
				covered.append(foot-Vector2(0,21))
				break
	if covered.is_empty():
		c.draw_texture_rect(t,r,false)
		return
	# Keep the boilers, wheels and the far side of the deck visible.
	# Only a small mesh around each hidden silhouette becomes translucent.
	var steps:=Vector2i((r.size/12.).ceil())
	var vertices:=PackedVector2Array()
	var uvs:=PackedVector2Array()
	var colors:=PackedColorArray()
	for y in steps.y+1:
		for x in steps.x+1:
			var uv:=Vector2(x,y)/Vector2(steps)
			var q:Vector2=r.position+r.size*uv
			var alpha:=1.
			for center in covered:
				var d:=((q-center)*Vector2(1.,.78)).length()
				alpha=minf(alpha,lerpf(.19,1.,smoothstep(16.,36.,d)))
			vertices.append(q)
			uvs.append(uv)
			colors.append(Color(1,1,1,alpha))
	for y in steps.y:
		var row:=y*(steps.x+1)
		for x in steps.x:
			var a:=row+x
			var b:=a+steps.x+1
			if colors[a].a==1. and colors[a+1].a==1. and colors[b].a==1. and colors[b+1].a==1.:
				if x>0 and colors[a-1].a==1. and colors[b-1].a==1.:continue
				var stop:=x+1
				while stop<steps.x and colors[row+stop+1].a==1. and colors[row+steps.x+stop+2].a==1.:stop+=1
				var w:=stop-x
				c.draw_primitive([vertices[a],vertices[a+w],vertices[b+w],vertices[b]],
					[Color.WHITE],[uvs[a],uvs[a+w],uvs[b+w],uvs[b]],t)
			else:
				c.draw_primitive([vertices[a],vertices[a+1],vertices[b+1],vertices[b]],
					[colors[a],colors[a+1],colors[b+1],colors[b]],
					[uvs[a],uvs[a+1],uvs[b+1],uvs[b]],t)

func _box(c:Node2D,k:int):
	var b=f.boxes[k]
	var p:Vector2=b.pos
	_ellipse(c,p,20,7,Color("261a3475"))
	_prop(c,BOX,Rect2(p-Vector2(22,40),Vector2(44,42)),p.y)
	c.draw_rect(Rect2(p+Vector2(-20,-59),Vector2(3,45)),INK)
	c.draw_colored_polygon([p+Vector2(-17,-58),p+Vector2(6,-58),p+Vector2(-2,-52),p+Vector2(6,-46),p+Vector2(-17,-46)],MINT)
	c.draw_rect(Rect2(p-Vector2(18,4),Vector2(36,6)),INK)
	c.draw_rect(Rect2(p-Vector2(17,3),Vector2(34.*b.bag.slots().size()/b.bag.capacity(),4)),GOLD)
func _focus(c:Node2D,p:Vector2,r:float):
	var color:=GOLD.lightened(.16)
	c.draw_arc(p,r,0,TAU,32,INK,4.)
	c.draw_arc(p,r,0,TAU,32,color,2.)
# One cached silhouette for both visibility and click-through. Only the
# painted truck receives an order. Gaps around the mast are ground.
func _painted(t:Texture2D,r:Rect2,p:Vector2)->bool:
	if not silhouettes.has(t):
		var mask:=BitMap.new()
		mask.create_from_image_alpha(t.get_image(),.32)
		silhouettes[t]=mask
	return silhouettes[t].get_bitv(Vector2i((p-r.position)/r.size*t.get_size()))

func on_ship(p:Vector2)->bool:
	var rect:=View.ship_rect(f.BASE-Vector2(60,6))
	return rect.has_point(p) and _painted(View.SHIP,rect,p)

func draw(c:Node2D):
	var area:Rect2=f.bounds().grow(130)
	var rows:=[]
	var ship:Vector2=f.BASE-Vector2(60,6)
	if area.has_point(ship):rows.append([ship.y,0,0])
	if area.has_point(f.BASE):rows.append([f.BASE.y,6,0])
	if f.clock<f.beacon_time:
		c.draw_arc(f.click_pos,7+fmod(f.clock*15.,12.),0,TAU,20,GOLD,2.)
	for i in f.crew.size():
		var r=f.jobs.state[i]
		if r.flash>f.clock:c.draw_line(f.crew[i].pos-Vector2(0,22),r.shot-Vector2(0,12),GOLD,2.)
		if f.mask & (1<<i) and r.job.get("type") in ["move","stay"] and not r.hold and f.crew[i].pos.distance_to(r.job.to)>5.:
			var q:Vector2=r.job.to
			c.draw_dashed_line(f.crew[i].pos,q,Color("8ff5d899"),1.5,7.)
			c.draw_circle(q,10,INK,false,4.)
			c.draw_circle(q,10,MINT,false,2.)
			c.draw_circle(q,3,GOLD)
		if area.has_point(f.crew[i].pos):rows.append([f.crew[i].pos.y,1,i])
	for k in f.nodes.nearby(area):
		var n=f.nodes.all[k]
		if f.visible_at(n.pos):rows.append([n.pos.y,2,k])
	f.cues.ground(c)
	f.wild.draw_ground(c,rows,area)
	for k in f.boxes.size():
		if area.has_point(f.boxes[k].pos):rows.append([f.boxes[k].pos.y,4,k])
	f.scenery.sort_objects(rows,area)
	rows.sort_custom(func(a,b):return a[0]<b[0])
	for row in rows:
		var j:int=row[2]
		match row[1]:
			0:
				_prop(c,View.SHIP,View.ship_rect(ship),ship.y)
			6:_prop(c,BOX,Rect2(f.BASE+Vector2(28,-47),Vector2(48,48)),f.BASE.y)
			1:_hero(c,j)
			2:
				f.nodes.draw_one(c,j)
			3:
				if (f.selected=="mob" and f.target==j) or (f.hover=="mob" and f.hover_id==j):
					_focus(c,f.wild.all[j].pos,26)
				f.wild.draw_one(c,j)
			4:_box(c,j)
			5:f.scenery.paint_object(c,j)
	f.cues.foreground(c)
	for i in f.crew.size():
		if area.has_point(f.crew[i].pos):_beacon(c,i)

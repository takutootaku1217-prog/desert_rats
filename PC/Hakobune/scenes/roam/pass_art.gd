extends RefCounted
## The deck, lamps and gate stones sit behind actors. Their centers always
## follow the navigation cells; only the rope, pennants and spray move.
const DECK := Rect2(2592,4128,320,32)
const EAST := Rect2(7072,3744,800,64)
const WOOD := [Color("bf854b"),Color("c7955e"),Color("935639"),Color("d6a36d")]
const STONE := [Color("bcba8a"),Color("d6d1a4"),Color("98a58d"),Color("a9b58e")]

static func draw(c:Node2D,m):
	var f=m.f
	var view:Rect2=f.bounds().grow(65)
	if view.intersects(DECK.grow(305)):
		for p:Vector2 in m.passes.piers:
			for j in 4:
				var q:=p+Vector2(j*8,0)
				c.draw_rect(Rect2(q,Vector2(8,32)),Color("4a3325"))
				c.draw_rect(Rect2(q+Vector2(1,1),Vector2(7,29)),WOOD[j])
				c.draw_rect(Rect2(q+Vector2(1,1),Vector2(2,29)),Color("d9a855"))
		_suspension(c,f.clock,m.winds)
	if view.intersects(EAST.grow(8)):_causeway(c,view,f.clock,m.sluice,m.art.glow)
	# No permanent text in the landscape. The two knotted pennants flank
	# the walkable gap, so they are legible in either direction.
	var at:Vector2=f.crew[f.active].pos
	var placed:Array[Vector2]=[]
	for door in m.passes.exits(at):
		if door.sluice or door.span<64 or not view.grow(door.span).has_point(door.pos):continue
		var side:Vector2=door.dir.orthogonal()
		for n in [-1,1]:
			var point:Vector2=door.mouth+side*(door.span+9)*n
			if not view.has_point(point) or not Rect2(Vector2.ZERO,m.SIZE).has_point(point):continue
			if m.floor_map[m._id(m._cell(point))] in [m.WATER,m.WADE]:continue
			if placed.any(func(p):return p.distance_squared_to(point)<2304.):continue
			placed.append(point)
			_post(c,point,f.clock,m.art.glow)

static func _post(c:Node2D,p:Vector2,time:float,glow:Texture2D):
	if glow:c.draw_texture_rect(glow,Rect2(p-Vector2(28,10),Vector2(56,25)),false,Color("22233de4"))
	c.draw_rect(Rect2(p-Vector2(12,8),Vector2(24,10)),Color("484738"))
	c.draw_rect(Rect2(p-Vector2(10,9),Vector2(19,8)),Color("939574"))
	c.draw_rect(Rect2(p-Vector2(9,10),Vector2(16,3)),Color("d9c38a"))
	c.draw_rect(Rect2(p-Vector2(5,51),Vector2(11,47)),Color("4d3025"))
	c.draw_rect(Rect2(p-Vector2(3,49),Vector2(6,43)),Color("936039"))
	c.draw_rect(Rect2(p-Vector2(3,45),Vector2(2,33)),Color("d79b4a"))
	for y in [14,17,39,42,44]:
		c.draw_rect(Rect2(p-Vector2(6,y),Vector2(13,2)),Color("e0c477"))
	var tip:=p+Vector2(24,-38+roundf(2.5*sin(time*4.+p.y)))
	var flag:=PackedVector2Array([p+Vector2(4,-46),tip,tip-Vector2(6,-4),tip+Vector2(0,9),p+Vector2(4,-32)])
	c.draw_colored_polygon(flag,Color("c64d2b"))
	c.draw_line(flag[0],tip,Color("ffca62"),2)
	var light:=p-Vector2(0,28)
	c.draw_rect(Rect2(light-Vector2(6,6),Vector2(13,14)),Color("713f32"))
	c.draw_rect(Rect2(light-Vector2(4,4),Vector2(9,10)),Color("ffbd41"))
	c.draw_rect(Rect2(light-Vector2(2,3),Vector2(4,7)),Color("fff9bd"))
	if glow:c.draw_texture_rect(glow,Rect2(light-Vector2(20,21),Vector2(40,42)),false,Color(1,.75,.25,.42+.12*sin(time*3.)))

static func _suspension(c:Node2D,time:float,wind:bool):
	var x:=DECK.position.x-16
	var y:=DECK.get_center().y
	var sway:=sin(time*(7. if wind else 2.))*(2. if wind else .45)
	# Flights cut into the banks meet the suspension anchors on both sides.
	for bank:int in [-1,1]:
		for j in 7:
			var edge:=x+176+(181+13*j)*bank
			var q:=Vector2(edge-8,y-22+roundf(j*.8))
			var r:=absi(hash(int(edge)))
			c.draw_rect(Rect2(q+Vector2(-1,0),Vector2(17,49)),Color("433b36"))
			c.draw_rect(Rect2(q,Vector2(16,44)),Color("726750"))
			for k in 2:
				var p:=q+Vector2(0,k*21)
				c.draw_rect(Rect2(p,Vector2(14,20)),STONE[(r>>k)%4])
				c.draw_rect(Rect2(p,Vector2(14,2)),Color("f0db99"))
				c.draw_rect(Rect2(p+Vector2(11,4),Vector2(3,15)),Color("887b59"))
				c.draw_rect(Rect2(p+Vector2(2,(r>>k)%13+3),Vector2(5,2)),Color("c7b784"))
			if r%3==0:
				c.draw_rect(Rect2(q-Vector2(2,2),Vector2(14,4)),Color("43863b"))
				c.draw_rect(Rect2(q-Vector2(1,4),Vector2(10,3)),Color("b6cf4d"))
	for j in 32:
		var u:=j/31.
		var sag:=roundf(10.*4.*u*(1.-u)+sway*sin(PI*u))
		var p:=Vector2(x+11*j,y-24+sag)
		var r:=absi(hash(j))
		c.draw_rect(Rect2(p+Vector2(-1,25),Vector2(13,38)),Color("20374c73"))
		c.draw_rect(Rect2(p-Vector2(1,0),Vector2(12,44)),Color("402e25"))
		c.draw_rect(Rect2(p+Vector2(0,r%3),Vector2(10,38)),WOOD[r%4])
		c.draw_rect(Rect2(p+Vector2(0,2),Vector2(8,2)),Color("f9dd8c"))
		c.draw_rect(Rect2(p+Vector2(2,r%11+9),Vector2(1,16)),Color("7143277d"))
		c.draw_rect(Rect2(p+Vector2(2,31),Vector2(7,4)),Color("69392685"))
	for bank:int in [-1,1]:
		var points:=PackedVector2Array()
		for k in 33:
			var u:=k/32.
			var p:=Vector2(x+11*k,y-1+17*bank+roundf(4.*u*(1.-u)*(9.+sway)-4.))
			var top:=p+Vector2(0,-44+roundf(20.*sin(PI*u)))
			points.append(top)
			if k%3==1:
				c.draw_line(p,top,Color("4c3928"),3)
				c.draw_line(p+Vector2.RIGHT,top+Vector2.RIGHT,Color("dda955"),1)
			if k==0 or k==32:
				c.draw_rect(Rect2(p-Vector2(8,55),Vector2(16,62)),Color("412621"))
				c.draw_rect(Rect2(p-Vector2(6,54),Vector2(11,58)),Color("85512d"))
				c.draw_rect(Rect2(p-Vector2(6,53),Vector2(4,55)),Color("cb8e4a"))
				c.draw_rect(Rect2(p-Vector2(7,55),Vector2(14,4)),Color("f2c575"))
				for h in [4,7,10,36,39,42,45]:
					c.draw_rect(Rect2(p-Vector2(9,h),Vector2(18,2)),Color("d6ae66"))
		c.draw_polyline(points,Color("523320"),5)
		c.draw_polyline(points,Color("d4a760"),2)
	if wind:
		for j in 24:
			var t:=fposmod(time*1.25+j*.141,1.)
			var p:=Vector2(3000.-t*468.,4078.+(j*37)%118+6.*sin(t*9.+j))
			c.draw_line(p,p+Vector2(18+j%23,-4),Color(.79,1.,1.,sin(t*PI)*.58),1.5)

static func _causeway(c:Node2D,view:Rect2,time:float,raised:bool,glow:Texture2D):
	if not raised:
		# The bronze sockets remain just below the surface before the seal turns.
		for x in range(7088,7873,80):
			for y in [3752,3804]:
				var p:=Vector2(x,y)
				c.draw_rect(Rect2(p-Vector2(8,5),Vector2(16,11)),Color("23485c9c"))
				c.draw_rect(Rect2(p-Vector2(6,5),Vector2(10,3)),Color("91d2b8a4"))
				c.draw_line(p,p+Vector2(10+6*sin(time*2.+x),0),Color("b1fff8ad"),2)
		return
	c.draw_rect(Rect2(7064,3752,818,76),Color("132f42a0"))
	c.draw_rect(Rect2(7064,3744,818,75),Color("39474a"))
	for j in 20:
		var x:=7072+j*40
		if not view.grow(60).has_point(Vector2(x,3776)):continue
		var r:=absi(hash(x))
		c.draw_rect(Rect2(x,3808,38,10),Color("687367"))
		for k in 3:
			var p:=Vector2(x,3745+k*21)
			c.draw_rect(Rect2(p,Vector2(39,20)),STONE[(r>>k)%4])
			c.draw_rect(Rect2(p,Vector2(38,2)),Color("f6edc7"))
			c.draw_rect(Rect2(p+Vector2(0,17),Vector2(39,3)),Color("6b806a99"))
			c.draw_rect(Rect2(p+Vector2(7+r%12,10),Vector2(12,3)),Color("79857361"))
	for y in [3757,3790]:
		c.draw_rect(Rect2(7064,y,818,6),Color("785e46"))
		c.draw_rect(Rect2(7064,y,818,2),Color("f5d38f"))
	for y in [3746,3810]:
		c.draw_rect(Rect2(7064,y-5,818,6),Color("5c7b76"))
		c.draw_rect(Rect2(7064,y-6,818,2),Color("f6df98"))
		for x in range(7072,7873,100):
			var p:=Vector2(x,y)
			c.draw_rect(Rect2(p-Vector2(8,21),Vector2(17,27)),Color("354e54"))
			c.draw_rect(Rect2(p-Vector2(10,21),Vector2(20,9)),Color("939873"))
			c.draw_rect(Rect2(p-Vector2(10,24),Vector2(20,4)),Color("f4e4b1"))
			c.draw_rect(Rect2(p-Vector2(3,12),Vector2(7,10)),Color("a3f9cc"))
			if glow:c.draw_texture_rect(glow,Rect2(p-Vector2(20,30),Vector2(42,44)),false,Color(.4,1,.87,.48+.13*sin(x+time*2.)))

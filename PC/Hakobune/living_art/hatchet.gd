extends RefCounted
## Only for chopping. Both sheets use the same 24 frames, eight headings,
## pivot and impact key as the original mine clips. Draw the arc behind
## the hood or pack. The field already handles bark chips and sound.
const TEXTURES := [preload("res://living_art/hatchet_nezu.png"),preload("res://living_art/hatchet_nico.png")]
## Projected edge centre at frames 10..14, in S SE E NE N NW W SW order.
## The heel is the original contact marker. See art/living/hatchet.
const EDGE := [
	[Vector2(84,43),Vector2(83,44),Vector2(75,53),Vector2(62,66),Vector2(47,84)],
	[Vector2(79,29),Vector2(81,31),Vector2(81,40),Vector2(80,58),Vector2(69,78)],
	[Vector2(71,16),Vector2(73,17),Vector2(79,25),Vector2(85,42),Vector2(81,65)],
	[Vector2(60,10),Vector2(62,11),Vector2(67,15),Vector2(74,29),Vector2(73,51)],
	[Vector2(20,7),Vector2(21,8),Vector2(29,13),Vector2(41,22),Vector2(52,43)],
	[Vector2(17,19),Vector2(16,20),Vector2(14,24),Vector2(15,33),Vector2(24,51)],
	[Vector2(21,29),Vector2(19,29),Vector2(15,36),Vector2(10,46),Vector2(15,62)],
	[Vector2(28,33),Vector2(26,35),Vector2(25,43),Vector2(19,59),Vector2(24,77)],
	[Vector2(66,41),Vector2(66,43),Vector2(62,51),Vector2(54,67),Vector2(46,81)],
	[Vector2(74,31),Vector2(75,32),Vector2(77,41),Vector2(77,58),Vector2(70,76)],
	[Vector2(66,21),Vector2(68,21),Vector2(75,28),Vector2(84,43),Vector2(80,64)],
	[Vector2(48,16),Vector2(49,17),Vector2(57,19),Vector2(69,30),Vector2(72,50)],
	[Vector2(30,20),Vector2(30,20),Vector2(34,21),Vector2(42,26),Vector2(50,44)],
	[Vector2(22,31),Vector2(21,31),Vector2(19,31),Vector2(19,35),Vector2(26,49)],
	[Vector2(30,41),Vector2(28,42),Vector2(21,44),Vector2(12,50),Vector2(16,62)],
	[Vector2(48,45),Vector2(47,47),Vector2(39,52),Vector2(27,63),Vector2(24,75)],
]

static func _sample(track:Array,time:float)->Vector2:
	var k:=mini(3,floori(time))
	var p:Vector2=track[k]
	return p.cubic_interpolate(track[k+1],track[maxi(0,k-1)],track[mini(k+2,4)],time-k)

static func _trail(c:Node2D,where:Rect2,path:Array,step:int)->void:
	var scale:=where.size/96.
	var stop:=minf(4.,step-10.)
	var start:=maxf(.1,step-11.74)
	var fade:=.34 if step==15 else 1.
	var a:=where.position+_sample(path,start)*scale
	var colour:=Color("ffc878")
	var edge:=Color("fff4c4")
	# Five short segments make a tapered, warm cutting stroke. No glow.
	for j in range(1,6):
		var t:=j*.2
		var b:=where.position+_sample(path,lerpf(start,stop,t))*scale
		colour.a=fade*(.12+.36*t)
		edge.a=fade*(.27+.57*t)
		if a.distance_squared_to(b)>.2:
			c.draw_line(a,b,colour,(1.+t*2.45)*scale.x)
			c.draw_line(a,b,edge,scale.x)
		a=b

static func draw(c:Node2D,i:int,h:int,step:int,where:Rect2,cell:Texture2D)->void:
	if i<0 or i>=TEXTURES.size() or h<0 or h>=8 or step<0 or step>=24:
		if cell:c.draw_texture_rect(cell,where,false)
		return
	if step>=12 and step<=15:_trail(c,where,EDGE[i*8+h],step)
	var rect:=Rect2(Vector2(step,h)*96.,Vector2(96.,96.))
	c.draw_texture_rect_region(TEXTURES[i],where,rect)

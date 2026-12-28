extends RefCounted
## One luminance cell per 64 px. Visibility is queried independently of view.
const N=Vector2i(200,114)
const CELL=64
const R=370.0
var surveyed:Array[Vector2i]=[]
var data:Image
var tex:ImageTexture
var veil:ColorRect
var f
var total:=0
var room:=["",""]
var first_frame:=true
var last:=[Vector2(-200,-200),Vector2(-200,-200)]
var shader_mat:ShaderMaterial

func _init(field):
	f=field

func setup(saved:String):
	while last.size()<f.crew.size():
		last.append(Vector2(-200,-200))
		room.append("")
	if saved.is_empty():
		data=Image.create(N.x,N.y,false,Image.FORMAT_L8)
		data.fill(Color.BLACK)
	else:
		var a:=Marshalls.base64_to_raw(saved)
		data=Image.create_from_data(N.x,N.y,false,Image.FORMAT_L8,a)
		for k in a.size():
			if a[k]>0:
				surveyed.append(Vector2i(k%N.x,k/N.x))
				total+=1
	tex=ImageTexture.create_from_image(data)
	veil=ColorRect.new()
	veil.mouse_filter=Control.MOUSE_FILTER_IGNORE
	veil.size=Vector2(1280,720)
	shader_mat=ShaderMaterial.new()
	shader_mat.shader=preload("mist.gdshader")
	veil.material=shader_mat
	f.add_child(veil)
	shader_mat.set_shader_parameter("survey",tex)
	update()

func known(p:Vector2)->bool:
	return Rect2(Vector2.ZERO,f.SIZE).has_point(p) and data.get_pixel(int(p.x/CELL),int(p.y/CELL)).r>.5

func update():
	var changed:=false
	for i in f.crew.size():
		var p:Vector2=f.crew[i].pos
		if p.distance_squared_to(last[i])<64:continue
		last[i]=p
		var base:=Vector2i(p/CELL)
		for y in range(maxi(base.y-6,0),mini(base.y+7,N.y-1)):
			for x in range(maxi(base.x-6,0),mini(base.x+7,N.x)):
				var center:=Vector2(x*CELL+32,y*CELL+32)
				if data.get_pixel(x,y).r<.5 and p.distance_squared_to(center)<R*R and f.terrain.in_sight(p,center):
					data.set_pixel(x,y,Color.WHITE)
					surveyed.append(Vector2i(x,y))
					total+=1
					changed=true
		var area:String=f.terrain.area(p)
		if room[i]!=area:
			print("PASS crossing actor=",i," from=",room[i]," to=",area," t=",snappedf(f.clock,.01)," pos=",p.round()," load=",f.jobs.cargo_pack(i).total()," shipped=",f.shipped)
			if not first_frame and i==f.active and f.tracking:
				f.ui.entered(room[i],area)
			room[i]=area
		if not f.places.has(area):
			f.places[area]=p.round()
			print("RANGE zone ",area," actor=",i," t=",snappedf(f.clock,.01))
			if f.clock>1:f.report("新しい土地　"+area,p)
	first_frame=false
	if changed:tex.update(data)
	shader_mat.set_shader_parameter("origin",f.camera)
	shader_mat.set_shader_parameter("mag",f.zoom)
	_window()
	shader_mat.set_shader_parameter("a",f.crew[0].pos)
	shader_mat.set_shader_parameter("b",f.crew[1].pos)
	shader_mat.set_shader_parameter("third",f.crew[2].pos if f.crew.size()>2 else f.crew[0].pos)
	shader_mat.set_shader_parameter("fourth",f.crew[3].pos if f.crew.size()>3 else f.crew[0].pos)

# Only an approaching explorer lifts the veil in front of tall silhouettes.
# Do not survey these pixels or put anything new in the field notebook.
const VISTAS:=[
	[Vector2(2760,4890),Vector2(2760,4600),Vector2(590,455),520.],
	[Vector2(2610,5710),Vector2(2720,5645),Vector2(737,425),590.],
	[Vector2(6590,3800),Vector2(6590,3710),Vector2(710,500),720.],
	[Vector2(915,4655),Vector2(917,4500),Vector2(385,354),465.],
	[Vector2(10752,1312),Vector2(10752,1190),Vector2(475,343),550.]
]
# Clip decoration work to terrain that can reach at least one pixel of the
# surveyed image. This changes no discovery, camera, path or world simulation.
# Also keep the wide vista behind each landmark even outside recorded cells.
var terrain_clip := Rect2()
var last_screen := Rect2()
var last_total := -1
var last_clip := Rect2()
func _terrain_clip() -> Rect2:
	var screen:Rect2 = f.bounds()
	if last_total == total and last_screen == screen:
		return last_clip
	var margin := screen.grow(48.0)
	var a := Vector2i((margin.position / CELL).floor()).max(Vector2i.ZERO)
	var b := Vector2i((margin.end / CELL).ceil()).min(N)
	var lo := b
	var hi := a
	for y in range(a.y, b.y):
		for x in range(a.x, b.x):
			if data.get_pixel(x,y).r > .5:
				lo = lo.min(Vector2i(x,y))
				hi = hi.max(Vector2i(x+1,y+1))
	last_screen = screen
	last_total = total
	last_clip = Rect2(Vector2(lo*CELL),Vector2((hi-lo)*CELL)).grow(44.) if hi.x>lo.x else Rect2()
	return last_clip

func _window():
	terrain_clip = _terrain_clip()
	var eye:Vector2=f.crew[f.active].pos
	if f.scenery.under_roof(eye):
		# Let the wet northern wall come into view inside the chamber only.
		# This changes neither the discovery pixels nor allowed targeting.
		var chamber:=Rect2(2310,4202,900,762)
		terrain_clip=terrain_clip.merge(chamber)
		shader_mat.set_shader_parameter("vista",Vector4(2760,4556,1./412.,1./354.))
		shader_mat.set_shader_parameter("daylight",.86)
		return
	for entry in VISTAS:
		var distance:=eye.distance_to(entry[0])
		if distance>=entry[3] or (entry==VISTAS[0] and (eye.y<4850 or f.scenery.inside())):continue
		var center:Vector2=entry[1]
		var radii:Vector2=entry[2]
		var vista := Rect2(center-radii,radii*2.).grow(46.)
		terrain_clip = terrain_clip.merge(vista) if terrain_clip.has_area() else vista
		shader_mat.set_shader_parameter("vista",Vector4(center.x,center.y,1./radii.x,1./radii.y))
		shader_mat.set_shader_parameter("daylight",1.-smoothstep(100.,entry[3],distance))
		return
	shader_mat.set_shader_parameter("daylight",0.)

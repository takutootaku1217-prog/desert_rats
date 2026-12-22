extends Node2D
## Shared Stage. Minamo v3 uses a projected depth field outdoors. The original
## illustrations, animated interiors and paper map are still available as rooms.
var street=preload("res://minamo/terrace/street.gd").new()
const Residents=preload("res://minamo/map/residents.gd")
const Pond=preload("res://minamo/map/pond.gdshader")
const PLATES=["water","chart","market","inn","garage","glass","mill","cabin","atlas"]
var art={}
var here="water"
var clock=0.
var people=Residents.new()
var base=Sprite2D.new()
var drawing=Node2D.new()
var layers={}
var things={}
var lamp:Texture2D
var puff:Texture2D
var depot=false
var upgrades={}
var fittings=preload("res://minamo/map/fittings.gd").new()
func equipment(mods,fixed):
	upgrades=mods
	depot=fixed
	fittings.sync("" if here=="water" else here,mods,fixed)
	street.mods=mods
	street.fixed=fixed
	drawing.queue_redraw()
var evening=0.
var late=0.
var detail=preload("res://minamo/map/details.gd").new()
var room_light=preload("res://minamo/map/interior.gd").new()
func light(mix0,mix1):
	evening=mix0;late=mix1
	street.lighting(evening,late)
	room_light.hour(here,evening,late)
var running:=true
var talked_to:=-1
var escape_after=0.
func warm_resources()->Array:
	# All requests are complete before _ready binds textures. Retain their
	# references briefly, then the regular rooms own them through load().
	# This also works on single-threaded builds, which use synchronous load.
	var held=[]
	if OS.get_processor_count()<2 or OS.has_feature("web") or DisplayServer.get_name()=="headless":return held
	var files=PackedStringArray()
	for name_ in street.BAKED:files.append(street.baked(name_))
	for tag in PLATES:
		if tag!="water":files.append("res://minamo/art/"+tag+".webp")
	for k in Residents.KIND.size():
		for slot in 2:
			for shadow in [false,true]:files.append(Residents.sheet(k,slot,shadow))
	var issued=PackedStringArray()
	for path in files:
		if ResourceLoader.load_threaded_request(path)==OK:issued.append(path)
	for path in issued:held.append(ResourceLoader.load_threaded_get(path))
	return held
func _ready():
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	base.centered=false
	add_child(base)
	# Keep the plates cached. Re-entering a shop does not reload it.
	for k in PLATES:
		if k!="water":art[k]=load("res://minamo/art/"+k+".webp")
	street.people=people
	add_child(street)
	lamp=soft_dot(false)
	puff=soft_dot(true)
	setup("market",Pond,[[68,330],[222,323],[216,360],[148,345],[104,392],[70,380]])
	setup("inn",Pond,[[12,353],[145,345],[136,361],[112,375],[62,375]])
	add_child(fittings)
	add_child(drawing)
	drawing.connect("draw",_paint)
	add_child(room_light)
	change("water")
func soft_dot(soft:bool):
	var grad=Gradient.new()
	var g=GradientTexture2D.new()
	g.width=64;g.height=64
	grad.colors=PackedColorArray([Color.WHITE,Color(1,1,1,.59),Color(1,1,1,.0)])
	grad.offsets=PackedFloat32Array([0.,.37 if soft else .19,1.])
	g.gradient=grad
	g.fill=GradientTexture2D.FILL_RADIAL;g.fill_from=Vector2(.5,.5);g.fill_to=Vector2(1.,.5)
	return g
# Fixed meshes for the masks. Re-showing a Polygon2D can re-upload indices
# through the generic vertex update path on GLES. Build and triangulate once.
func surface(place:String,points:PackedVector2Array)->MeshInstance2D:
	var item=MeshInstance2D.new()
	item.texture=art[place]
	var geom=ArrayMesh.new()
	var uv=PackedVector2Array()
	for vertex in points:uv.append(vertex/Vector2(1280,720))
	var cells=[]
	cells.resize(Mesh.ARRAY_MAX)
	cells[Mesh.ARRAY_VERTEX]=points
	cells[Mesh.ARRAY_TEX_UV]=uv
	cells[Mesh.ARRAY_INDEX]=Geometry2D.triangulate_polygon(points)
	assert(cells[Mesh.ARRAY_INDEX].size()>=3)
	geom.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,cells)
	item.mesh=geom
	add_child(item)
	layers[item]=place
	return item
func setup(place:String,mat:Shader,ps:Array):
	var points=PackedVector2Array()
	for p in ps:points.append(Vector2(p[0],p[1]))
	var item=surface(place,points)
	var shader=ShaderMaterial.new()
	shader.shader=mat
	item.material=shader
func change(key:String):
	if key not in PLATES:return
	here=key
	var outside=here=="water"
	base.visible=not outside
	drawing.visible=not outside
	street.visible=outside
	fittings.sync("" if outside else key,upgrades,depot)
	if not outside:base.texture=art[key]
	for n in layers:n.visible=layers[n]==here
	room_light.hour(here,evening,late)
	drawing.queue_redraw()
	talked_to=-1
func _process(dt):
	if not running or here=="water":return
	clock+=minf(dt,.1)
	if here not in ["atlas","chart"]:drawing.queue_redraw()
func shine(x:float,y:float,diam:float,col:Color,wh=Vector2.ONE):
	var w=diam*wh
	drawing.draw_texture_rect(lamp,Rect2(Vector2(x,y)-w*.5,w),false,col)
func steam(x,y,scale=1.,drift=0.,n:=8):
	for i in n:
		var t=fposmod(clock*.366+(i*.6293),1.)
		var u=x+scale*(drift*t + sin(t*5.4+i*4.73+clock*.35)*t*11+sin(i*4.6)*7.)
		var v=y-55*t*scale
		var r=scale*(6.+17.*t)
		drawing.draw_texture_rect(puff,Rect2(u-r*.48,v-r,r*.95,r*1.7),false,Color(1,.932,.79,sin(t*PI)*.31))
func foamy(x,y,w,h,intensity=1.,n:=24):
	for i in n:
		var p=fposmod(clock*(1.52+.31*sin(i))+.91837*i,1.)
		var q=sin(i*813.12+1.)*w
		var ax=(1.+.34*p)*q
		var up=(h+h*.48*sin(i*3.4))*4.*p*(p-1.)
		drawing.draw_circle(Vector2(x+ax,y+up),.55+.76*(sin(3.*i)*.5+.5),Color(.88,1.,1.,intensity*sin(PI*p)*.89),true,-1,true)
func sparks(x,y,n):
	for i in n:
		var p=fposmod(clock*(1.3+.34*sin(i))+i*.313,1.)
		var q=sin(i*9.19)
		var a=Vector2(x+q*42.*p,y+p*(p*86.-116.+sin(i*4.)*39.))
		drawing.draw_line(a,a+Vector2(1.8*q,2.6*(p*1.7-1.1)),Color(1,.74+.24*sin(i),.27,.8*sin(p*PI)),1.6,true)
func ripple(x,y,w,n=12):
	for i in n:
		var t=fposmod(clock*.76+i*.6723,1.)
		var xy=Vector2(x+w*sin(3*i+1.76),y+sin(i*.918)*4+t*13.)
		drawing.draw_arc(xy,lerpf(1.,16.,t),-3.0+PI*(i%2),-.13+PI*(i%2),14,Color(.68,.93,1.,.49*(1.-t)),1.,true)
func lamp_list(rows):
	var n=0
	for p in rows:
		n+=1
		var f=sin(clock*2.42+n*3)+.36*sin(clock*6.+n*12)
		shine(p[0],p[1],p[2]*(1.+.06*f),Color(1.,.58,.095,(.15+evening*.29)+f*.055))
		shine(p[0],p[1],.31*p[2],Color(1,.92,.54,.16+f*.06))
func _paint():
	var glow=clock
	match here:
		"inn":
			steam(277,494,.83,23)
			steam(334,514,.66,21)
			steam(525,375,.55,15)
			lamp_list([[130,132,91],[371,83,96],[832,373,77],[766,489,65],[928,559,69],[553,412,60]])
		"market":
			lamp_list([[637,137,91],[801,191,64],[412,135,65],[272,82,61],[484,354,42]])
			shine(516,345,52,Color(1.,.55,.22,.18+.12*sin(glow*2.8)))
			foamy(185,319,25,9,.61,20)
		"mill":
			lamp_list([[356,69,120],[628,58,92],[1129,433,167],[708,518,55]])
			steam(695,350,1.,24)
			foamy(225,364,32,22,.87,33)
			sparks(1149,462,11)
		"garage":
			lamp_list([[797,120,99],[497,23,50],[632,249,47],[1085,389,71],[233,121,54]])
			if upgrades.get("turbo",false):steam(162,79,.64,8,6)
			steam(399,237,.65,25)
			steam(169,111,.86,10)
			if sin(glow*.87)>.84:sparks(681,351,5)
		"glass":
			lamp_list([[414,118,75],[596,199,36],[301,127,48],[968,381,60]])
			steam(277,390,.53,-19)
		"cabin":
			lamp_list([[73,219,83],[433,39,86],[739,302,57],[613,371,41]])
			shine(428,168,29+14*sin(glow*2),Color(1.,.88,.54,.47))
	if here=="water":return
	detail.draw(here,clock,drawing)
	# Faint motes in the lit air, seeded and independent of menus.
	if here in ["atlas","chart"]:return
	for i in 33:
		var t=glow*.51+float(i)*31.4141
		var p=Vector2(fposmod(float(i)*287.54+sin(t)*24.,1280.),fposmod(756.-fposmod(t*10.4,745.)+sin(t*.57)*7.,720.))
		var a=smoothstep(.45,1.,sin(t*2.9))
		if a>.05:drawing.draw_circle(p,1.4,Color(1.,.91,.59,a*.63),true,-1,true)

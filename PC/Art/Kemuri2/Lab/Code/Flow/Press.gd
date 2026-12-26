extends "res://Code/Flock.gd"
## Optional Level of Detail for dense, looping crowds. The 8 headings, 16
## pose keys, 6 × 25 rolls per angle and the gold sockets remain live.
## Do not freeze the first actor or render the crowd to one baked movie.
const Breezes=preload("res://Code/Flow/Press.gdshader")
const Pig=preload("res://Code/Flow/Pigment.gd")
var deck
var stamp:ImageTexture
var plan:ImageTexture
var bytes=0
var vao:MultiMeshInstance2D
var cfg=[]
var signs={}
var total=0
var resets=0

func _init(archive,sheet):
	super(archive)
	deck=sheet

func arrange()->bool:
	if stamp:return true
	var src={}
	Pig.decode("Loom",src)
	if not src.has("image"):return false
	var buffer=src.image
	var r=JSON.parse_string(FileAccess.get_file_as_string("res://Current/Weave.json"))
	if r==null or r.size[0]!=buffer.get_width() or r.size[1]!=buffer.get_height() or r.tiles.size()!=1714:return false
	var span=Vector2(buffer.get_size())
	var data=Image.create(64,56,false,Image.FORMAT_RGBAF)
	# 48 projected bank boxes and per-frame active extents inside the
	# sparse two-pose page. Pixels are stored premultiplied, once.
	for n in r.tiles.size():
		var entry:Array=r.tiles[n]
		var corner=Vector2(entry[0],entry[1])/Vector2(entry[6],entry[7])
		var aperture=Vector2(entry[2],entry[3])/Vector2(entry[6],entry[7])
		var address=Vector2(entry[4],entry[5])/span
		var footprint=Vector2(entry[2],entry[3])/span
		data.set_pixel(n%64,n/64,Color(corner.x,corner.y,aperture.x,aperture.y))
		data.set_pixel(n%64,27+n/64,Color(address.x,address.y,footprint.x,footprint.y))
	for j in 8:
		for k in 6:
			var u=deck.meta["N"+str(j)].banks[k]
			var p:Vector2=deck.pose[j]-Atlas.PIN
			data.set_pixel(j*6+k,54,Color(u[0]-p.x-Atlas.PIN.x,u[1]-p.y-Atlas.PIN.y,u[2]-u[0],u[3]-u[1]))
			var path=deck.release_points[j][k]
			data.set_pixel(j*6+k,55,Color(path.x,path.y,path.z,path.w))
	stamp=ImageTexture.create_from_image(buffer)
	plan=ImageTexture.create_from_image(data)
	bytes=buffer.get_data_size()+data.get_data_size()
	return true

func patch(n:int,distant:bool):
	var id=n+(100 if distant else 0)
	if layers.has(id):return layers[id]
	var points=PackedVector2Array()
	var tex=PackedVector2Array()
	var indices=PackedInt32Array()
	# Shadow → heart → wake / crown / mantle → smoke flecks → lenses.
	var sections=[0,1,7,6,3,2,5,4]
	for j in n:sections.append(8+j)
	sections.append_array([14,15])
	for j in sections:
		var res=1
		if j==1:res=2 if distant else 3
		elif j>=2 and j<=7:res=1 if distant else 2
		var k=points.size()
		for y in res+1:
			for x in res+1:
				var uv=Vector2(x,y)/float(res)
				var i=k+x+y*(res+1)
				points.append(Vector2(2*j,0)+uv)
				tex.append(uv)
				if x<res and y<res:
					indices.append_array(PackedInt32Array([i,i+1,i+res+2,i,i+res+2,i+res+1]))
	var arrays=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=points
	arrays[Mesh.ARRAY_TEX_UV]=tex
	arrays[Mesh.ARRAY_INDEX]=indices
	var m=ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	layers[id]=m
	return m

func bind_section(action:String,direction:int,places:Array,edge:float,opts:Dictionary)->bool:
	if not arrange():return false
	var speck=deck.settings[0]
	var media=book.media[0]
	var distant=edge<119.
	var reduction=(.34 if distant else 1.)*(.67 if places.size()>20 else 1.)*.45
	drops=clampi(roundi(speck.puffs*reduction),0,6) if opts.particles else 0
	if not vao:
		vao=MultiMeshInstance2D.new()
		vao.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
		vao.material=ShaderMaterial.new()
		add_child(vao)
	var mat:ShaderMaterial=vao.material
	mat.shader=Breezes
	if not signs.has(action):
		signs[action]=constants(book.clips[action])
		extra+=64*84*16
	vao.texture=stamp
	mat.set_shader_parameter("tables",signs[action])
	mat.set_shader_parameter("layout_map",plan)
	mat.set_shader_parameter("linework",Pig.Routes)
	mat.set_shader_parameter("noise_map",Stream)
	mat.set_shader_parameter("first",128 if action=="move" else 0)
	mat.set_shader_parameter("spec",Vector4(edge,speck.offset,speck.birth,speck.erosion))
	mat.set_shader_parameter("style",Vector4(media.density,speck.irregular,speck.alpha,speck.warp))
	var gear=PackedVector4Array()
	for j in 3:gear.append(Vector4(speck.rate[j]/speck.period,speck.start[j],speck.drag[j],speck.amplitude[j]))
	mat.set_shader_parameter("order",gear)
	mat.set_shader_parameter("puffs",Vector4(media.rate,speck.rise,speck.density,speck.inertia))
	var pile=MultiMesh.new()
	pile.transform_format=MultiMesh.TRANSFORM_2D
	pile.use_custom_data=true
	pile.mesh=patch(drops,distant)
	pile.custom_aabb=AABB(Vector3(-240,-260,-1),Vector3(1820,1250,2))
	pile.instance_count=places.size()
	for j in places.size():
		pile.set_instance_transform_2d(j,Transform2D(0.,places[j]))
		pile.set_instance_custom_data(j,Color(fposmod(j*.618033989,1.),float(j),float(posmod(j+direction,8)),1.))
	vao.multimesh=pile
	total=pile.instance_count
	resets+=1
	return true

func present(t,edge:float,opts:Dictionary,places:Array)->bool:
	if not t.name in ["idle","move"] or (t.fading>0. and t.old.get("action")!=t.name):return false
	if not opts.shadow or not opts.eyes:return false
	var q=[t.name,t.direction,edge,places.size(),opts.particles,places[0],places[-1]]
	if q!=cfg:
		if not bind_section(t.name,t.direction,places,edge,opts):
			return false
		cfg=q
	vao.material.set_shader_parameter("playhead",Vector4(t.time/t.duration(),t.global_time,t.puff_time,0.))
	show()
	return true

extends Node2D
## Optional MultiMesh path. One ordered instanced draw with 8 pages, no full-frame cache.
## Restricted to Smoke, idle or move, with coherent playback. Transitional
## poses, other media and individual actions still use Vapour.gd.
const Atlas=preload("res://Code/Library.gd")
const Jet=preload("res://Code/Clouds.gdshader")
const Stream=preload("res://Art/Flow.png")
const Coil=preload("res://Art/Wisps.png")
const Lens=preload("res://Art/Amber.png")
const LIMIT=60
var book
var fields=[]
var layers={}
var configuration=[]
var flight=""
var moving=false
var uniform_time:=Vector4.ZERO
var method=3
var drops=0
var extra=0

func _init(atlas):
	book=atlas
	hide()

# A compound mesh contains one quad per sublayer. Each face is projected and
# cropped in the vertex shader before covering pixels. Instances vary by phase.
func mesh(shade:bool,eyes:int,count:int)->ArrayMesh:
	var code=int(shade)+2*eyes+8*count
	if layers.has(code):return layers[code]
	var points=PackedVector2Array()
	var uv=PackedVector2Array()
	var faces=PackedInt32Array()
	var indices=[]
	if shade:indices.append(0)
	indices.append(1)
	for j in count:indices.append(2+j)
	if eyes>0:indices.append(14)
	if eyes>1:indices.append(15)
	for layer in indices:
		var n=points.size()
		for corner in [Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.DOWN]:
			points.append(Vector2(layer*2,0.)+corner)
			uv.append(corner)
		faces.append_array(PackedInt32Array([n,n+1,n+2,n,n+2,n+3]))
	var data=[]
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX]=points
	data[Mesh.ARRAY_TEX_UV]=uv
	data[Mesh.ARRAY_INDEX]=faces
	var page=ArrayMesh.new()
	page.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
	layers[code]=page
	return page

func rng_table()->Image:
	var img=Image.create(64,84,false,Image.FORMAT_RGBAF)
	var rng=RandomNumberGenerator.new()
	# Compatibility MultiMesh stores custom channels as truncated 16-bit
	# floats. Round seed inputs the same way before using the spiral hash.
	var tuples=Image.create(64,12,false,Image.FORMAT_RGBAH)
	for i in LIMIT:
		var offset=fposmod(i*.618033989,1.)
		img.set_pixel(i,6,Color(fposmod(i*.61803399,1.),0.,0.,1.))
		rng.seed=310801+i*17389
		for k in 12:
			tuples.set_pixel(i,k,Color(fposmod(k*.618034+offset,1.),rng.randf(),rng.randf(),rng.randf()))
	tuples.convert(Image.FORMAT_RGBAF)
	img.blit_rect(tuples,Rect2i(0,0,64,12),Vector2i(0,72))
	return img

func constants(clip:Dictionary)->ImageTexture:
	var pixels=rng_table()
	for dir in 8:
		var row=dir*9
		var wind=Atlas.ground(dir).normalized()
		for i in 17:
			var sheet=clip if i<16 else book.clips.pose
			var e=sheet.eyes[dir][i%16]
			var r=sheet.rect[dir][i%16]
			pixels.set_pixel(i,row,Color(e[0],e[1],e[2],e[3]))
			pixels.set_pixel(i,row+1,Color(e[6],e[7],e[8],e[9]))
			pixels.set_pixel(i,row+2,Color(e[4],e[5],e[10],e[11]))
			pixels.set_pixel(i,row+3,Color(r[0],r[1],r[2],r[3]))
			pixels.set_pixel(i,row+4,Color(r[4],r[5],r[6],r[7]))
			pixels.set_pixel(i,row+5,Color(sheet.keys[i%16][1],wind.x,wind.y,1.))
	return ImageTexture.create_from_image(pixels)

func remove_pages():
	for layer in fields:layer.free()
	fields.clear()
	extra=0
	configuration.clear()
	hide()

func page(dir:int,clip:Dictionary,positions:Array,opts:Dictionary,edge:float):
	var section=MultiMeshInstance2D.new()
	section.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	var program=ShaderMaterial.new()
	program.shader=Jet
	section.material=program
	section.texture=book.directional_page(flight,1)
	program.set_shader_parameter("pigment",section.texture)
	program.set_shader_parameter("floor_map",book.directional_page(flight,0))
	program.set_shader_parameter("tables",constants(clip))
	extra+=64*84*16
	var aligned=method in [0,2] and opts.match
	program.set_shader_parameter("match_motion",aligned)
	if aligned:program.set_shader_parameter("motion",book.directional_page(flight,3))
	program.set_shader_parameter("approach",method)
	program.set_shader_parameter("midflight",moving)
	program.set_shader_parameter("air",Stream)
	program.set_shader_parameter("amber",Lens)
	program.set_shader_parameter("coil",Coil)
	var p=book.media[0]
	program.set_shader_parameter("hardness",p.hardness)
	program.set_shader_parameter("physics",Vector4(p.rate,p.rise,p.sway,p.inertia))
	program.set_shader_parameter("palette",Vector4(edge,p.distortion,p.density,p.glow))
	var batch=MultiMesh.new()
	batch.transform_format=MultiMesh.TRANSFORM_2D
	batch.use_custom_data=true
	var eyes=2 if opts.eyes else 0
	batch.mesh=mesh(opts.shadow,eyes,drops)
	batch.custom_aabb=AABB(Vector3(-260,-260,-2.),Vector3(1800,1240,4))
	batch.instance_count=positions.size()
	for j in positions.size():
		var i=j
		batch.set_instance_transform_2d(j,Transform2D(0.,positions[i]))
		batch.set_instance_custom_data(j,Color(fposmod(i*.61803399,1.),float(i),float(posmod(dir+i,8)),1.))
	section.multimesh=batch
	add_child(section)
	fields.append(section)

func play(t,edge:float,opts:Dictionary,positions:Array,how:int):
	var clip=book.clips[t.name]
	var now=[t.name,t.direction,edge,positions.size(),opts.shadow,opts.eyes,opts.particles,how,opts.match]
	if now!=configuration:
		remove_pages()
		configuration=now
		method=how
		moving=t.name=="move"
		flight="pose" if method==1 else t.name
		drops=0
		if method==3 and opts.particles:drops=1 if edge<119. else 3
		if method==2 and opts.particles:
			var reduction=.25 if edge<119. else 1.
			if positions.size()>20:reduction*=.67
			drops=clampi(roundi(book.media[0].particles*reduction),0,12)
		page(t.direction,clip,positions,opts,edge)
		show()
	uniform_time=Vector4(t.time/clip.period,t.global_time,t.puff_time,0.)
	for item in fields:item.material.set_shader_parameter("playhead",uniform_time)
	return drops*positions.size()

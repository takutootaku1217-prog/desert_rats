extends RefCounted
## One mesh for each uninterrupted stretch of wagon road in one drawing sector.
## The two ruts, soil and pebbles stay interleaved in their original paint order.
## Only geometry is cached. No background baking, camera cache or survey changes.
var tile:ImageTexture
var limit:Vector2
var white:Vector2
var meshes:Dictionary={}
var vertices:=PackedVector2Array()
var shades:=PackedColorArray()
var uv:=PackedVector2Array()
var indices:=PackedInt32Array()

func _init(soil:Texture2D):
	var src:=soil.get_image()
	var w:=src.get_width()
	var h:=src.get_height()
	# Put an opaque swatch outside the soil sample for the solid tyre strokes.
	var atlas:=Image.create(w+4,h,false,Image.FORMAT_RGBA8)
	atlas.fill(Color.TRANSPARENT)
	atlas.blit_rect(src,Rect2i(0,0,w,h),Vector2i.ZERO)
	atlas.fill_rect(Rect2i(w+1,0,3,h),Color.WHITE)
	limit=Vector2(float(w)/float(w+4),1)
	white=Vector2((w+2.5)/(w+4),.5)
	tile=ImageTexture.create_from_image(atlas)

func _quad(p:Vector2,dx:Vector2,dy:Vector2,col:Color,soil:=false):
	var k:=vertices.size()
	vertices.append_array(PackedVector2Array([p,p+dx,p+dx+dy,p+dy]))
	for i in 4:shades.append(col)
	if soil:
		uv.append_array(PackedVector2Array([Vector2.ZERO,Vector2(limit.x,0),limit,Vector2.DOWN]))
	else:
		for i in 4:uv.append(white)
	indices.append_array(PackedInt32Array([k,k+1,k+2,k,k+2,k+3]))

func _stamp(row:Array)->void:
	var p:Vector2=row[0]
	var dir:Vector2=row[1]
	var side:=dir.orthogonal()
	var r:=absi(hash(Vector2i(p)))%65536
	var w:float=(39.+6.*cos(row[3]*.24)+r%9)*1.22
	p+=side*(r%5-2)
	_quad(p-Vector2(.5,.41)*w,Vector2(w,0),Vector2(0,w*.82),Color(1,1,.92,.71),true)
	for turn in [-1,1]:
		var q:Vector2=p+side*(turn*10.)-dir*7
		_quad(q-side,dir*14,side*2,Color("97553348"))
		_quad(q+Vector2(0,2)-side*.5,dir*14,side,Color("ffdfa747"))
	if r%4==0:
		var peb:=p+side*(w*.34 if r%8==0 else -w*.36)
		_quad(peb,Vector2(r%6+3,0),Vector2(0,4),Color("7154318b"))
		_quad(peb,Vector2(r%6+2,0),Vector2(0,2),Color("efda989b"))

func draw(c:Node2D,points:Array,sector:Vector2i,at:int)->int:
	var id:=Vector3i(sector.x,sector.y,at)
	if not meshes.has(id):
		var style:int=points[at][2]
		var end:=at
		while end<points.size() and points[end][2]==style:
			_stamp(points[end])
			end+=1
		var arrays:=[]
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX]=vertices
		arrays[Mesh.ARRAY_COLOR]=shades
		arrays[Mesh.ARRAY_TEX_UV]=uv
		arrays[Mesh.ARRAY_INDEX]=indices
		var batch:=ArrayMesh.new()
		batch.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
		meshes[id]=[batch,end]
		vertices.clear()
		shades.clear()
		uv.clear()
		indices.clear()
	var stretch:Array=meshes[id]
	c.draw_mesh(stretch[0],tile)
	return stretch[1]

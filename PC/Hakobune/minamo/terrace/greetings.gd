extends Node2D
## Real door leaves, projected at the same pitch as the master room.
## Only their swept envelope and the light on the landing are drawn.
## All static foreground objects remain holdouts from the ray bake.
const Lamp=preload("res://minamo/terrace/doorlight.gdshader")
const SHEET="res://minamo/terrace/assets/halls.webp"
var book:Texture2D
var table:Dictionary
var stops:Dictionary={}
var street
var floor_lights={}
var lamps:GradientTexture2D
var railpins:PackedVector2Array
var phase_ids:PackedInt32Array
var signals:PackedVector2Array
var near_field=""
var sundial=Vector2.ZERO
var garage_frame=-1
var effects:=true

func begin(layer):
	street=layer
	book=load(SHEET)
	table=JSON.parse_string(FileAccess.get_file_as_string("res://minamo/terrace/assets/halls.json"))
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	z_index=8
	for key in street.nav.data.doors:
		stops[key]=0.
		if not table.door.has(key):continue
		var d=table.door[key]
		var child=Node2D.new()
		add_child(child)
		child.visible=false
		child.z_index=-1
		var mat=ShaderMaterial.new()
		mat.shader=Lamp
		mat.set_shader_parameter("measure",street.MASK)
		var sill=Vector3(d.threshold[0],d.threshold[1],d.threshold[2])
		mat.set_shader_parameter("sill",sill)
		mat.set_shader_parameter("heading",Vector2(d.forward[0],d.forward[1]))
		child.material=mat
		var bounds=Rect2(street.pos3(d.threshold)-Vector2(4.,.57),Vector2(8.,5.15))
		child.draw.connect(func():child.draw_rect(bounds,Color.WHITE))
		floor_lights[key]=child
	lamps=street.animation.grad(true)
	# The floor guide follows the real pairs of bronze sleepers in garage.py.
	var bay=street.nav.data.bay_frame
	var face=Vector2(bay.axis[0],bay.axis[1])
	var right=face.orthogonal()
	var origin=Vector2(bay.center[0],bay.center[1])+face*(.5*bay.length)
	for sign_ in [-1.,1.]:
		for i in range(21,10,-1):
			var p=origin+face*(-14.3+i*.713)+right*sign_*1.799
			var q=street.Routes.project3(Vector3(p.x,p.y,.115))
			var on=street.metadata(q)
			var z=(on.r8*256+on.g8)/1024.-6.
			if z<.169:railpins.append(q);phase_ids.append(21-i)
		for i in 5:
			var dx=(i+.5)*.514
			var z=bay.min_z+bay.rise*sqrt(1.-pow(dx/bay.radius,2.))-.34
			var p=origin+face*.173+right*dx*sign_
			var q=street.Routes.project3(Vector3(p.x,p.y,z))
			var on=street.metadata(q)
			if (on.r8*256+on.g8)/1024.-6.<z+.176:signals.append(q)

func pose(site:String)->int:
	var n=stops[site]
	return clampi(roundi(smoothstep(0.,1.,n)*(table.frames-1)),0,table.frames-1)
func direct(id:String):
	for k in stops:stops[k]=1. if id==k else 0.
	queue_redraw()
func tick(dt:float,place:String):
	var redraw=false
	for k in stops:
		var open=(effects and place==k and street.hero.pos.distance_to(street.nav.door(k)) < (1.765 if stops[k]>.04 else 1.433))
		var target=1. if open else 0.
		if stops[k]==target:continue
		stops[k]=move_toward(stops[k],target,dt/(.694 if open else .871))
		redraw=true
	if redraw:queue_redraw()

func bounce(p:Vector2,height:float)->Vector2:
	if near_field=="":return Vector2.ZERO
	var d=table.door[near_field]
	var rel=p-Vector2(d.threshold[0],d.threshold[1])
	if rel.length_squared()>23. or absf(d.threshold[2]-height)>1.35:return Vector2.ZERO
	var forward=Vector2(d.forward[0],d.forward[1])
	var side=absf(rel.dot(forward.orthogonal()))
	var along=rel.dot(forward)
	var gain=(1.-smoothstep(.48,1.89,side))*(1.-smoothstep(1.11,4.69,along))*smoothstep(-.27,.45,along)
	if gain<.002:return Vector2.ZERO
	var open=float(pose(near_field))/(table.frames-1)
	return Vector2(gain*open,-rel.normalized().x)

func sync(lens:Vector3,hour:Vector2,t:float):
	if sundial!=hour:
		sundial=hour
		queue_redraw()
	near_field=""
	for key in floor_lights:
		var lamp=floor_lights[key]
		var on=float(pose(key))/(table.frames-1)
		lamp.visible=on>.01 and effects
		if not lamp.visible:continue
		near_field=key
		var d=table.door[key]
		var scale_=.51 if key=="cabin" else (.68 if key=="market" else .58)
		var base=street.nav.data.doors[key].p
		var opening=1.-cos(1.454*on)
		lamp.material.set_shader_parameter("lens",lens)
		lamp.material.set_shader_parameter("grade",maxf(hour.x*.706,hour.y))
		lamp.material.set_shader_parameter("gate",Vector4(.44*d.width,opening,base[2],scale_*(.58+hour.x*.148+hour.y*.276)))
	var q=floori(t*24)
	if q!=garage_frame:
		garage_frame=q
		if stops.garage>0:queue_redraw()

func amber(at:Vector2,r:float,w:float,col:Color):
	var x=Vector2(r,r*.81)
	draw_texture_rect(lamps,Rect2(at-x,2.*x),false,Color(col,w))
func guide_tracks(amount:float):
	var sec=garage_frame/24.
	var hue=Color("ff963c")
	var green=Color("86ffd3")
	var live=green if street.fixed else hue
	for i in railpins.size():
		var p=railpins[i]
		var beat=fposmod(sec*.696-phase_ids[i]*.113,1.)
		var power=(1.-smoothstep(.0,.364,absf(beat-.48)))*.74+.24
		amber(p,.63,amount*power*.67,live)
		draw_line(p-Vector2(.136,.036),p+Vector2(.136,.036),Color(live,power*amount),.081,true)
	for p in signals:
		var strength=amount*(.72+.16*sin(8.6*sec+p.x*1.8))
		amber(p,.539,strength,live)
		amber(p,.167,strength,Color("fffdbe"))

func _draw():
	if not effects:return
	for k in stops:
		var f=pose(k)
		if f<=0:continue
		if k=="garage":
			guide_tracks(smoothstep(0.,.87,stops[k]));continue
		var d=table.door[k]
		var cell=Vector2(d.region[2],d.region[3])
		var from=Rect2(Vector2(d.region[0]+cell.x*f,d.region[1]),cell)
		var target=Rect2(Vector2(d.origin[0],d.origin[1]),cell/table.ppm)
		var tint=Color.WHITE.lerp(Color(1.058,.912,.818),sundial.x).lerp(Color(.962,.801,.783),sundial.y)
		tint.a=smoothstep(.0,.19,stops[k])
		draw_texture_rect_region(book,target,from,tint)

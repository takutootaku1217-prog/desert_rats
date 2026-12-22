extends Node2D
## Mill race, spray, lower basin wakes, lamps and loose leaves.
## Effect artwork is clipped by the same projected positions as the masonry.
const Chute=preload("res://minamo/terrace/chute.gdshader")
var street
var crest=ShaderMaterial.new()
var ribbon=MeshInstance2D.new()
var spray=Node2D.new()
var swirls=MeshInstance2D.new()
var foam=ShaderMaterial.new()
var drops=Node2D.new()
var parcel=PackedVector4Array()
var air=Node2D.new()
var amber:GradientTexture2D
var mist:GradientTexture2D
var strikes=[]
var smokestacks=[]
var strips=[]
var visible_lights=[]
var time=0.
var evening=0.
var late=0.
var visible_area:Rect2
var reach:Rect2
var active_water=false
var prior=-1
var axle:Vector3
var front:Vector3
var radial:Vector3
var pitch_radius:float
var water:float
var omega:float
var face:Vector2
var right:Vector2
var col:=Color.WHITE

func grad(core:bool):
	var g=Gradient.new()
	g.colors=PackedColorArray([Color.WHITE,Color(1,1,1,.63 if core else .42),Color(1,1,1,.21 if core else .094),Color(1,1,1,0.)])
	g.offsets=PackedFloat32Array([0.,.124 if core else .244,.483 if core else .654,1.])
	var dot_=GradientTexture2D.new()
	dot_.width=80
	dot_.height=80
	dot_.gradient=g
	dot_.fill=GradientTexture2D.FILL_RADIAL
	dot_.fill_from=Vector2(.5,.5)
	dot_.fill_to=Vector2(1.,.5)
	return dot_

func begin(layer):
	street=layer
	amber=grad(true)
	mist=grad(false)
	var raw=street.nav.data
	var mount=raw.wheel
	axle=Vector3(mount.p[0],mount.p[1],mount.p[2])
	front=Vector3(mount.axis[0],mount.axis[1],mount.axis[2])
	radial=Vector3(front.y,-front.x,0.)
	pitch_radius=mount.r-.16
	omega=TAU/(street.SECTOR*mount.sectors)
	water=raw.water_level
	var clock=raw.fx.dial[0]
	face=street.pos3(clock.at)
	right=street.pos3(clock.right)-face
	for l in raw.lamps:
		var p=street.pos3(l)
		var geo=street.metadata(p)
		if (geo.r8*256+geo.g8)/1024.-6.>l[2]+.34:continue
		visible_lights.append([p,l[3],l[4]])
	for c in raw.fx.smoke:
		var p=street.pos3(c.at)
		var geo=street.metadata(p)
		if (geo.r8*256+geo.g8)/1024.-6.>c.at[2]+.24:continue
		smokestacks.append([p,c.scale])
	var attr=[]
	attr.resize(Mesh.ARRAY_MAX)
	var mesh=ArrayMesh.new()
	var v=PackedVector2Array()
	var uv=PackedVector2Array()
	var colors=PackedColorArray()
	var index=PackedInt32Array()
	var n=raw.chute.size()
	var m=raw.chute[0].size()
	for i in range(n):
		var arc=0.
		var last=Vector3.ZERO
		var strip=PackedVector2Array()
		for j in range(m):
			var t=raw.chute[i][j]
			var p=Vector3(t[0],t[1],t[2])
			if j>0:arc+=p.distance_to(last)
			last=p
			var q=street.pos3(t)
			v.append(q);strip.append(q)
			uv.append(Vector2(i/float(n-1),arc))
			colors.append(Color((p.z+2.)/12.,0.,0.,1.))
			if j==m-1:strikes.append(q)
			if i>0 and j>0:
				var k=i*m+j
				index.append_array([k-m-1,k-m,k,k,k-1,k-m-1])
		strips.append(strip)
	attr[Mesh.ARRAY_VERTEX]=v
	attr[Mesh.ARRAY_TEX_UV]=uv
	attr[Mesh.ARRAY_COLOR]=colors
	attr[Mesh.ARRAY_INDEX]=index
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,attr)
	ribbon.mesh=mesh
	crest.shader=Chute
	crest.set_shader_parameter("measure",street.MASK)
	ribbon.material=crest
	ribbon.z_index=street.dial.z_index+1
	spray.z_index=street.dial.z_index+2
	air.z_index=3602
	add_child(ribbon)
	add_child(spray)
	prepare_wakes()
	reach=projected_water()
	drops.z_index=spray.z_index
	add_child(drops)
	drops.draw.connect(whitewater)
	add_child(air)
	spray.draw.connect(cascade)
	air.draw.connect(glow)
func projected_water()->Rect2:
	# One conservative envelope for the turning vane, tangential throw,
	# detached spray and ripples. Use the actual axis rather than the old
	# hotspot rectangle, which was inflated a second time for smoke.
	var axis=street.Routes.project3(axle)
	var square=Rect2(axis-Vector2(8.57,5.36),Vector2(12.13,14.18))
	for supply in 2:
		for side in [0.,1.]:
			square=square.merge(Rect2(feeder(supply,side)-Vector2(.81,.91),Vector2(4.02,1.82)))
	for arc in strips:
		for p in arc:square=square.expand(p)
	for impact in strikes:
		square=square.merge(Rect2(impact-Vector2(2.,1.55),Vector2(6.2,4.04)))
	return square.grow(.24)

func prepare_wakes():
	# Static index and edge grids. Centre positions come from the actual
	# service chute. We transfer 14 groups of four floats per new image.
	var points=PackedVector2Array()
	var local=PackedVector2Array()
	var indices=PackedInt32Array()
	parcel.resize(14)
	for eddy in 14:
		for row in 19:
			for col_index in 4:
				# Non-degenerate rest bounds for camera culling.
				points.push_back(wake(eddy,.5)+Vector2(-2.2 if col_index<2 else 2.2,-1.1 if row<10 else 1.1))
				local.push_back(Vector2(eddy,row))
		for section in [[1,2],[1,0],[2,3]]:
			for row in 18:
				var a=(eddy*19+row)*4+int(section[0])
				var b=(eddy*19+row)*4+int(section[1])
				if row==17 and (section[0]==2 or section[1]==0):
					indices.append_array([a,b,b+4,b+4,a+4,a])
				else:
					indices.append_array([a,b,a+4,a+4,b,b+4])
	var arrays=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=points
	arrays[Mesh.ARRAY_TEX_UV]=local
	arrays[Mesh.ARRAY_INDEX]=indices
	swirls.mesh=ArrayMesh.new()
	swirls.mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	foam.shader=preload("res://minamo/terrace/basin_rings.gdshader")
	swirls.material=foam
	swirls.z_index=spray.z_index
	add_child(swirls)

func stamp_wakes():
	var ink=Color("befdf3")*col
	for i in 14:
		var u=fposmod(time*(.432+.091*sin(i))+i*.736,1.)
		var p=wake(i,u)
		parcel[i]=Vector4(p.x,p.y,u,sin(i*49.35)*2.-u*.42)
	foam.set_shader_parameter("centres",parcel)
	foam.set_shader_parameter("water_ink",Vector3(ink.r,ink.g,ink.b))

func reveal(gap:Vector3):
	crest.set_shader_parameter("opening",gap)
func show_time(t:float,hour:Vector2):
	time=t;evening=hour.x;late=hour.y
	col=Color.WHITE.lerp(Color(1.,.851,.782),evening).lerp(Color(.51,.603,.745),late)
	# Off-screen proof plates can be larger than the 1280 x 720 game viewport.
	# Keep the clipping in metres so the right-hand lamps are still visible.
	var field=Rect2(street.world_at(Vector2.ZERO),get_viewport_rect().size/street.ratio)
	visible_area=field.grow(4.)
	var in_view=field.intersects(reach)
	if in_view!=active_water or prior==-1:
		prior=-1
		active_water=in_view
		spray.visible=in_view
		drops.visible=in_view
		swirls.visible=in_view
		ribbon.visible=in_view
	crest.set_shader_parameter("hour",hour)
	crest.set_shader_parameter("ticks",time)
	if int(time*30)!=prior:
		prior=int(time*30)
		air.queue_redraw()
		if active_water:
			spray.queue_redraw()
			drops.queue_redraw()
			stamp_wakes()
func puff(node,p:Vector2,r:float,c:Color,stretch:=1.,bright:=false):
	var d=Vector2(r,r*stretch)
	node.draw_texture_rect(amber if bright else mist,Rect2(p-d,2.*d),false,c)
func ring(p:Vector2,size:Vector2,t:float,color:Color,phase:float):
	var pts=PackedVector2Array()
	for j in 17:
		var a=phase+j*.239
		pts.append(p+Vector2(cos(a),sin(a))*size*t)
	spray.draw_polyline(pts,color,.036,true)
# A parcel is born at the mouth of a turning bucket. At time now it has
# been in the air for 'age'. Use the release angle, not today's position,
# plus the tangential velocity, drift out of the cask and gravity.
func jet(now:float,age:float,channel:float)->Vector3:
	var a=now-omega*age
	var u=pitch_radius*cos(a)
	var h=pitch_radius*sin(a)
	var w=1.289+channel*.026
	var start=axle+radial*u+front*w+Vector3(0.,0.,h)
	var speed=radial*(-omega*h-.39-.26*channel)+front*(.42+.36*channel)
	speed.z=u*omega-.646
	return start+age*speed-Vector3(0.,0.,4.905*age*age)
func sluices(ice:Color):
	var step=TAU/24.
	var turn=fposmod(time*omega,step)
	# Include approaching/exiting buckets so drops stay in the air even
	# after their vane has left the feed.
	for i in range(7,18):
		var a=turn+i*step
		var c=sin(a*18.3)*.346+.547
		var last=Vector3.ZERO
		var points=PackedVector2Array()
		var colors=PackedColorArray()
		var streak=PackedVector2Array()
		var streak_col=PackedColorArray()
		var sample_count=0
		for j in 25:
			var age=j*.061
			var q=jet(a,age,c)
			var f=a-omega*age
			var finish=q.z<=water
			if finish:
				if j==0:break
				q=last.lerp(q,clampf((water-last.z)/(q.z-last.z),0.,1.))
			last=q
			var p=street.Routes.project3(q)
			var w=smoothstep(1.865,2.775,f)*(1.-smoothstep(3.35,4.08,f))
			var curd=.51+.25*sin(4.868*a+28.*age-time*22.)+.26*cos(12.5*a+34.8*age-time*28.3)
			var alpha=w*(.51+.39*curd)
			if w>.008 or sample_count:
				if not sample_count and j>=1:
					var s=street.Routes.project3(jet(a,age-.061,c))
					points.append(s);colors.append(Color(ice,0.))
					streak.append(s);streak_col.append(Color(ice,0.))
				points.append(p)
				var hue=Color(.125,.636,.729,1.)*col
				colors.append(Color(hue.lerp(ice,.22+.71*curd),alpha))
				streak.append(p+.04*Vector2(cos(f*17.+age*7.5),curd))
				streak_col.append(Color(ice,alpha*.891))
				sample_count+=1
			if finish:
				if alpha>.05:
					puff(spray,p,.631,Color(ice,alpha*.83),.55)
					var slide=fposmod(time*1.54+a,1.)
					ring(p,Vector2(.743,.31),.39+slide,Color(ice,.716*alpha*sin(slide*PI)),a)
				break
		if points.size()>=2:
			spray.draw_polyline_colors(points,colors,.115+.113*c,true)
			spray.draw_polyline_colors(streak,streak_col,.047,true)
# Metered wake. Both high fittings and swirl locations are registered from
# the actual service run, so turning the entire mill cannot strand a wave.
func feeder(i:int,s:float)->Vector2:
	var t=street.nav.data.penstock[i]
	var down=Vector3(t[0],t[1],t[2])+radial*.068*s
	down.z-=s*s*.121
	return street.Routes.project3(down)
func wake(i:int,s:float)->Vector2:
	var j=clampi(strikes.size()-6+i%6,0,strikes.size()-1)
	return strikes[j]+Vector2(.418+sin(i*13.28)*.317+(i%5)*.273+s*.29,.583+sin(i*.37)*.213+s*.625)
func headwaters(ice:Color):
	for i in 2:
		var p=feeder(i,0.)
		if not visible_area.has_point(p):continue
		var q=feeder(i,1.)
		var d=Vector2(radial.x,radial.y*street.Routes.K)
		var edge=Vector2(front.x,front.y*street.Routes.K)
		# Fresh water runs down from the elbow onto the bronze lip.
		for j in 8:
			var phase=(j*.89+time*7.4+i*1.37)
			var a=(d*cos(j*.418)+edge*sin(j*.418))*.227
			a.y=absf(a.y)
			spray.draw_line(p+a,q+a+d*.054,Color(ice,.345+.224*sin(phase)),.067,true)
		puff(spray,q+d*.32+Vector2(0,.036),.492,Color(ice,.59+.039*sin(time*7.)),.381)
		for j in 15:
			var t=fposmod(j*.3466+time*.652,1.)
			var start=q+edge*(.306*cos(j*4.27))+.236*d
			var clear=d*(1.8+sin(j*4.7)*.538)
			var a=start+(clear+.211*edge*sin(i*4.7+t*5.13))*t
			var foam=Color(ice,.814*pow(1.-t,.52)*smoothstep(0.,.14,t))
			if street.metadata(a).a8==25:
				spray.draw_line(a,a+.143*d,foam,.047,true)
func cascade():
	if not active_water:return
	var ice=Color("befdf3")*col
	sluices(ice)
	headwaters(ice)
func whitewater():
	if not active_water:return
	var ice=Color("befdf3")*col
	var flecks=PackedVector2Array()
	var fleck_colors=PackedColorArray()
	for i in 96:
		var p=strikes[posmod(13*i,strikes.size())]
		p+=Vector2(.57+sin(i*16.71)*.851,cos(i*11.25)*.37+.32)
		var f=fposmod(i*.414+time*(.9+.39*sin(i*.41)),1.)
		var radius=.256+f*.347
		p+=Vector2(f*.38,-f*.242+f*f*.241)
		puff(drops,p,radius,Color(ice,(1.-f)*.642),.674)
		if i%2==0:
			flecks.push_back(p+Vector2(.164,0.))
			flecks.push_back(p-Vector2(.12,0.))
			fleck_colors.push_back(Color(ice,sin(PI*f)*.816))
	drops.draw_multiline_colors(flecks,fleck_colors,.04,true)
	for i in 94:
		var t=fposmod(time*(1.08+.601*cos(i*5.11))+i*.16877,1.)
		var p=strikes[posmod(i*11,strikes.size())]+Vector2(.079,.117)
		var b=i*.8389
		var dest=Vector2(cos(b)*.833+.48,sin(b)*.86+.85)
		var q=p+t*dest+Vector2(0.,t*(t-1.)*(2.4+sin(i*3.)*1.9))
		var len0=Vector2(-dest.x*.035,.124*(.55-t))
		var c=Color(ice,clampf(sin(PI*t)*1.3,0.,1.))
		drops.draw_line(q,q+len0,c,.024+.031*abs(cos(i*6.41)),true)
	flecks.clear();fleck_colors.clear()
	for i in 43:
		var flow=fposmod(time*.89+i*.476,1.)
		var z=strips[(i*13)%strips.size()]
		var a=minf(float(z.size()-1)-.01,1.852+pow(flow,.927)*12.96)
		var p=z[int(a)].lerp(z[int(a)+1],fmod(a,1.))
		p.x-=sin(i*31.66)*.071
		var d=(z[int(a)+1]-z[int(a)]).normalized()
		flecks.push_back(p-d*(.062+.13*cos(i*2.)))
		flecks.push_back(p+d*.059)
		fleck_colors.push_back(Color(ice,.21+.59*abs(sin(i*31.81))))
	drops.draw_multiline_colors(flecks,fleck_colors,.031,true)
func arms()->Array[Vector2]:
	var hr=TAU*fposmod(float(street.civic_time),720.)/720.
	var minute=TAU*fposmod(float(street.civic_time),60.)/60.
	var sky=Vector2(0.,-street.Routes.H)
	return [(.446*sin(hr))*right+(.446*cos(hr))*sky,(.567*sin(minute))*right+(.567*cos(minute))*sky]
func intact(p:Vector2)->float:
	if street.cover<.002:return 1.
	var v=p-street.hero.footprint+Vector2(0.,.75)
	return 1.-street.cover*(1.-smoothstep(1.86,4.24,(v*Vector2(.79,1.08)).length()))
func clock_hands():
	if not visible_area.has_point(face):return
	var density=intact(face)
	if density<.007:return
	var pair=arms()
	for j in 2:
		var arm=pair[j]
		air.draw_line(face-.125*arm,face+arm,Color(Color("342223"),density),.076 if j==0 else .048,true)
	air.draw_circle(face,.083,Color(Color("392631"),density),true,-1.,true)
	air.draw_circle(face,.045,Color(Color("ffbf42"),density),true,-1.,true)
func glow():
	clock_hands()
	for t in visible_lights:
		var p=t[0]
		if not visible_area.has_point(p):continue
		var pulse=sin(p.x*4.35-time*4.22)+sin(p.y*3.07+time*3.1)
		var a=(.14+evening*.136+late*.275)*t[2]*(.941+pulse*.062)*intact(p)
		puff(air,p,t[1]*(.76+evening*.23+late*.295),Color(1.,.47,.094,a),1.,true)
		puff(air,p,t[1]*.334,Color(1.,.856,.414,a*.813),1.,true)
	for stack in smokestacks:
		var xy=stack[0]
		if not visible_area.has_point(xy):continue
		var scale0=stack[1]
		for i in range(12):
			var t=fposmod(time*.243+float(i)/12.,1.)
			var x=(t*.65+t*t*2.56+.372*sin(9.*t+time*.83+xy.x)*t)*scale0
			var y=t*3.416*scale0
			var color=Color(.98-t*.14,.92-t*.076,.777+t*.137,clampf(1.13-t,0.,1.)*.221*scale0)*col*Color(1.,1.,1.,intact(xy))
			puff(air,xy+Vector2(x,-y+.12),scale0*(.315+t*.854),color,1.065)
	if street.fixed:
		var pt=street.pos3(street.nav.data.fx.pump[0].at)
		puff(air,pt,.819,Color(.11,1.,.718,.49+.113*sin(time*2.8)))
		air.draw_circle(pt,.082,Color(.8,1.,.777))
	var leaves=PackedVector2Array()
	var tint=PackedColorArray()
	for i in range(34):
		var t=fposmod(time*.095+float(i)*.2473,1.)
		var coast=1 if i%2 else -1
		var centre=Vector2(coast*(32.+3.644*cos(5.216*i)),-15.24+sin(i*9.858)*18.)
		var p=centre+Vector2(sin(time*1.71+i)*.756-5.22*t*coast,t*5.2)
		if not visible_area.has_point(p):continue
		var d=Vector2(.143*cos(time*2.977+i),.063*sin(i+time*1.33))
		leaves.append(p-d);leaves.append(p+d)
		tint.append(Color(1.,.53+.22*sin(i*8.386),.116,sin(PI*t)*.878)*col)
	if not tint.is_empty():air.draw_multiline_colors(leaves,tint,.067,true)
	if late>.13:
		var sparks=[]
		var spots=street.nav.data.fx.mote
		for i in spots.size():
			var p=street.pos3(spots[i].at)
			if not visible_area.has_point(p):continue
			p+=Vector2(sin(i*13.1365+time*.975)*.436,.275*cos(i*2.741+time*1.481))
			var a=late*smoothstep(-.13,.96,sin(i*5.671+time*2.66))
			if a<.001:continue
			puff(air,p,.319,Color(.916,1.,.267,a*.72))
			sparks.append([p,a])
		for light in sparks:
			air.draw_circle(light[0],.043,Color(1.,1.,.619,light[1]*.9))

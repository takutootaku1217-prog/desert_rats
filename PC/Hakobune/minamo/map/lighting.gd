extends ColorRect
## The camera is fixed, so the scene's lighting can be authored in the same
## coordinate space as the lamps. The precomputed map is small (640x360).
const FX=preload("res://minamo/map/twilight.gdshader")
const EMITTERS=[
[114,280,102,63],[88,393,69,74],[177,336,104,54],[260,302,87,56],[183,233,70,32],
[364,200,44,34],[501,137,31,18],[451,288,45,49],[527,96,43,16],[702,230,56,47],
[679,294,63,45],[757,272,47,52],[787,136,35,35],[851,97,26,29],[969,93,43,31],
[1024,249,104,72],[1091,273,132,48],[1182,273,84,58],[1132,365,152,54],
[965,364,66,34],[1087,516,77,70],[1135,485,81,65],[1196,513,76,84],[1249,412,68,31],
[439,518,28,42],[746,431,42,34],[375,409,24,38],[201,548,110,53],[318,549,78,47],
[376,560,49,69],[800,278,28,22],[453,239,25,23],[988,488,27,28],[866,63,66,32],
[1010,523,17,19],[855,306,28,27],[101,188,36,39],[264,180,28,38],[1148,62,92,49],
[702,136,42,31],[1036,143,69,59],[1111,116,81,49],[91,469,76,34]]
const BOUNCE=[
[94,418,150,71],[229,389,130,53],[307,345,117,52],[222,563,164,63],[366,587,85,43],[447,556,65,48],
[449,293,70,46],[757,294,101,72],[739,476,70,47],[411,428,43,48],[1009,388,144,53],
[1104,539,168,79],[1020,556,111,72],[936,477,52,53],[1095,258,138,79],[345,218,80,47],
[383,358,44,32],[894,375,79,48],[1244,478,94,71],[978,492,51,38],[244,542,112,89]]
const REFLECT=[
[453,372,44,42],[678,389,56,72],[740,354,41,47],[807,398,42,29],[414,384,51,36],[746,420,36,32]]
func _ready():
	size=Vector2(1280,720)
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	var shader=ShaderMaterial.new()
	shader.shader=FX
	var a=Image.create(640,360,false,Image.FORMAT_RGB8)
	for coord in EMITTERS:pool(a,coord,0)
	for coord in BOUNCE:pool(a,coord,1)
	for coord in REFLECT:pool(a,coord,2)
	shader.set_shader_parameter("lamps",ImageTexture.create_from_image(a))
	material=shader
	visible=false
func pool(a:Image,spot:Array,channel:int):
	var x0=spot[0]/2.;var y0=spot[1]/2.
	var w=spot[2]/2.;var h=spot[3]/2.
	for y in range(maxi(0,int(y0-h)),mini(360,int(y0+h+1.))):
		for x in range(maxi(0,int(x0-w)),mini(640,int(x0+w+1.))):
			var t=1.-pow((x-x0)/w,2)-pow((y-y0)/h,2)
			if t<=0:continue
			var c=a.get_pixel(x,y)
			c[channel]=minf(1.,c[channel]+t*t*(2.0-t))
			a.set_pixel(x,y,c)
func update_light(town,amount,late):
	visible=town and amount>.001
	if visible:
		material.set_shader_parameter("hour_mix",amount)
		material.set_shader_parameter("night_mix",late)

func patrol(crowd):
	var points=PackedVector4Array()
	var cells=PackedVector4Array()
	for a in crowd.actors:
		if a.height<27.:continue
		var frame=posmod(floori(a.phase*[1,16,32][a.mode]),[1,16,32][a.mode])
		var page=0 if a.mode==0 else (1 if a.mode==1 else 2+int(frame/16))
		var body=crowd.texture(a.kind,page,false)
		material.set_shader_parameter("figure"+str(points.size()),body)
		var sz=a.size*128.
		var xy=a.p-a.size*crowd.ANCHOR
		points.append(Vector4(xy.x,xy.y,1./sz,1./sz))
		var col=a.d if page==0 else frame%16
		var row=0 if page==0 else a.d
		cells.append(Vector4(col*128./body.get_width(),row*128./body.get_height(),128./body.get_width(),128./body.get_height()))
	while points.size()<5:
		points.append(Vector4(-1280.,-720.,1.,1.))
		cells.append(Vector4.ZERO)
	material.set_shader_parameter("people",points.slice(0,5))
	material.set_shader_parameter("poses",cells.slice(0,5))

extends RefCounted
## The only movers in town. The player's pointer never changes any path.
## Distances are integrated on the ground plane before selecting a frame.
const KIND=["yellow","pico","punch","carry","eco"]
const NAMES=["黄色目","ピコル","パンチ","キャリーボット","エコボット"]
const ROLES=["青緑のフードの旅人","通信の行商人","修理の職人","運搬・補給係","温室の世話係"]
const HOME=["cabin","mill","garage","market","glass"]
const HINTS=[
	"窓際でフィルと地図を広げている。\n次の寄り道は、緑の谷か巨骨の草原か。",
	"水車の音を聞き分け、水門番に伝える。\n調子がいい日は、アンテナをゆらす。",
	"見積もりは口から出てくる小さな紙。\nチビットと二人で舟を持ち上げる。",
	"橋と市場をつないで働く荷運びの達人。\n重いものほど荷台の下に積む。",
	"背中のガラスの中で苗を育てている。\nモッサの温室まで水を届けに行く。"]
const ACTION=["挨拶","受信","修理","荷運び","水やり"]
const DIRS=["北","北東","東","南東","南","南西","西","北西"]
const DIMS=[136.,136.,136.,128.,118.]
const WIDTH=[164.,144.,145.,345.575191895,138.]
const TEMPO=[.67,.69,.80,1.05,.61]
const TASK=[2.18,1.92,1.56,2.04,2.4]
const K=0.56456555222708
const SERIES=["pose","walk","work0","work1","pick0","pick1"]
const ANCHOR=Vector2(64,96)
const SHADOW=Vector2(48,30.57142857)
const ADJUST=[1.,.94,.96,.91,.90]
var bodies:Dictionary={}
var actors=[]
var spot:Texture2D
var timing=RandomNumberGenerator.new()

class Visitor:
	var kind:int
	var path:PackedVector2Array
	var p:Vector2
	var next:int=1
	var forward:=1
	var phase:=0.
	var mode:=0
	var d:=4
	var last:=-1
	var delay:=0.
	var job:=0.
	var stride:=0.
	var speed:=1.
	var size:=1.
	var height:=0.
	var tag:=""
	var turn:=0.
	func _init(idx:int,points:Array,heading:int,wait:float,t:String,pace:=1.):
		kind=idx
		tag=t
		for i in range(0,points.size(),2):path.append(Vector2(points[i],points[i+1]))
		p=path[0]
		speed=pace
		d=heading
		delay=wait
	func bounds():
		return Rect2((p-Vector2(28,height+3)).round(),Vector2(56,height+13))

func _init():
	timing.seed=773241
	# Lanes deliberately leave the foreground paving visible.
	actors=[
		Visitor.new(0,[557,573,640,583,705,574,767,552,828,526,779,559,727,581,656,604,602,608,558,591,490,565,461,555],4,2.9,"square"),
		Visitor.new(1,[845,483,892,455,934,440,973,412,949,430,911,454,865,480,817,495,750,516,687,521],5,.45,"quay"),
		Visitor.new(2,[1088,583,1066,604,1047,615,1001,619,968,615,951,581,934,551,903,545,917,557,947,580,967,614,1015,620,1051,616,1096,585,1110,571],5,1.6,"bay"),
		Visitor.new(3,[406,505,478,525,530,524,581,524,629,513,572,506,502,503,435,496,376,477,303,445,257,431],3,.2,"cargo",1.13),
		Visitor.new(4,[217,403,246,387,277,363,324,337,348,324,303,352,266,382,245,405,213,420,195,433],3,.85,"stall"),
		Visitor.new(3,[247,219,273,225,300,224,333,233,356,228,329,228,278,220,234,220,217,222],2,.3,"arcade",.83),
		Visitor.new(4,[870,149,895,137,927,128,963,130,918,131,894,138,879,146],6,2.1,"orchard",.85)]
	var grad=Gradient.new()
	grad.colors=PackedColorArray([Color(.15,.07,.06,.63),Color(.16,.08,.09,.43),Color(.16,.08,.07,.0)])
	grad.offsets=PackedFloat32Array([0.,.53,1.])
	var m=GradientTexture2D.new()
	m.width=64;m.height=32;m.gradient=grad;m.fill=GradientTexture2D.FILL_RADIAL
	m.fill_from=Vector2(.5,.5);m.fill_to=Vector2(1.,.5)
	spot=m
	for a in actors:resize(a)
static func sheet(kind:int,page:int,shade:bool)->String:
	return "res://minamo/people/"+KIND[kind]+"_"+SERIES[page]+("_s" if shade else "")+".png"
# The 8 headings and 16-frame walks stay warm. A task has four larger
# sheets (body + ground, first half + second half). Look ahead at the
# actual patrol destination; no proxy frames or sprite edits during loading.
# Each optional sheet has a single owner. Do not expose the texture to the
# main thread until its decoding job has really ended. The job never touches
# the scene tree or mutates the shared cache.
class SheetRead:
	extends RefCounted
	var path:String
	var task:int=-1
	var result:Texture2D

	func begin(url:String)->bool:
		path=url
		task=WorkerThreadPool.add_task(decode,true,"Minamo work pose")
		return task>=0

	func decode():
		# The work atlases use ordinary lossless 2D imports. Read only
		# a private local texture in the worker. Never store a ctex name:
		# the editor can regenerate the import at another path.
		var link=ConfigFile.new()
		if link.load(path+".import")!=OK:return
		var file:String=link.get_value("remap","path","")
		if not file.ends_with(".ctex"):return
		var tex=CompressedTexture2D.new()
		if tex.load(file)==OK:result=tex

	func complete()->bool:
		return WorkerThreadPool.is_task_completed(task)

	func finish()->Texture2D:
		var err=WorkerThreadPool.wait_for_task_completion(task)
		task=-1
		if err==OK and result!=null:return result
		# Custom importers / pack remapping may lack a default path.
		# Fall back to Godot on the main thread with the original URL.
		push_warning("Task sheet fallback "+path)
		return load(path)

var loading:Dictionary[int,SheetRead]={}
var expires:Dictionary={}
var wall:=0.
var brought:=0
var late_loads:=0
var allowance:=0
var threaded:=false

func take(k:int)->Texture2D:
	var job:SheetRead=loading[k]
	var value=job.finish()
	loading.erase(k)
	bodies[k]=value
	brought+=1
	return value

func texture(kind:int,page:int,shade:bool):
	var id=kind*12+page*2+int(shade)
	if page>=2:expires[id]=wall+.74
	if not bodies.has(id):
		if loading.has(id):
			if not loading[id].complete():late_loads+=1
			return take(id)
		if threaded and page>=2:late_loads+=1
		bodies[id]=load(sheet(kind,page,shade))
	return bodies[id]

func warmup():
	threaded=OS.get_processor_count()>=2 and not OS.has_feature("web") and DisplayServer.get_name()!="headless"
	for i in KIND.size():
		for page in 2:
			texture(i,page,true)
			texture(i,page,false)

func next_job(kind:int,tool:=false):
	# Only the traveller has a pair of original mining sheets.
	if tool and kind!=0:return
	var first=4 if tool else 2
	for j in 4:
		var id=kind*12+first*2+j
		expires[id]=wall+.74
		if bodies.has(id) or loading.has(id) or allowance<=0:continue
		var url=sheet(kind,first+int(j/2),bool(j%2))
		var request=SheetRead.new()
		if request.begin(url):
			loading[id]=request
			allowance-=1

func schedule(dt:float,actors_on_stage:Array,book:int,cycle:int):
	if not threaded:return
	wall+=dt
	for k in loading.keys():
		if loading[k].complete():take(k)
	# Stagger decodes and uploads. On opening the optional folio, preheat
	# both sides of that resident's demonstration before the user taps it.
	allowance=1 if loading.is_empty() else 0
	if book>=0:
		if cycle==3:next_job(book,true)
		next_job(book)
		if book==0 and cycle!=3:next_job(book,true)
	for a in actors_on_stage:
		if a.kind>=5 or a.pilot:continue
		var prepare=a.mode==2 or a.bustling>0.
		if a.left()>0 and a.destination%2==0:
			var ahead=maxf(.98,2.08*a.stride*a.pace/a.TEMPO[a.kind])
			if a.pos.distance_squared_to(a.leg[-1])<=ahead*ahead:prepare=true
		if prepare:next_job(a.kind)
	for k in expires.keys():
		if expires[k]<wall and not loading.has(k):
			expires.erase(k)
			bodies.erase(k)

func finish_loading():
	# Drain every outstanding request, even on a quick exit during a job.
	for k in loading.keys():take(k)
	threaded=false


func resize(a:Visitor):
	var base=clampf(.235+(a.p.y-180.)*.00122,.205,.80)
	if a.p.y<250:base*=.82
	a.size=base*ADJUST[a.kind]
	a.height=82*a.size
func advance(delta:float):
	for v in actors:
		var a:Visitor=v
		resize(a)
		if a.delay>0:
			a.delay-=delta
			if a.job>0:
				a.mode=2
				a.phase=(TASK[a.kind]-a.job)/TASK[a.kind]
				a.job=maxf(0,a.job-delta)
			else:
				a.mode=0
				a.phase=0
				if a.tag=="square" and a.last<0 and a.delay<2.35 and a.delay>2.28:a.job=TASK[0]
			continue
		var destination=a.path[a.next]
		var unit=Vector2(1,K)
		var ground=(destination-a.p)/unit
		var target=posmod(roundi((ground.angle()+PI*.5)/(PI*.25)),8)
		if target!=a.d:
			a.turn+=delta
			a.mode=0
			if a.turn>=.088:
				a.d=posmod(a.d+(1 if posmod(target-a.d,8)<=4 else -1),8)
				a.turn=0
			continue
		var rate=DIMS[a.kind]*WIDTH[a.kind]*a.size/896.
		var step=minf(ground.length(),rate*delta*a.speed/TEMPO[a.kind])
		a.stride+=step/rate
		a.p+=ground.normalized()*step*unit
		a.phase=fposmod(a.stride,1.)
		a.mode=1
		a.turn=0
		if ground.length()<=step+.00001:
			a.p=destination
			a.last=a.next
			var stop=a.next==0 or a.next==a.path.size()-1
			if stop:a.forward*=-1
			if stop or timing.randf()<.27:
				a.job=TASK[a.kind] if stop or timing.randf()<.76 else 0.
				a.delay=timing.randf_range(.75,2.95)+a.job
				a.mode=0
			a.next+=a.forward
	actors.sort_custom(func(a,b):return a.p.y<b.p.y)

func hero_at(at:Vector2)->int:
	for i in range(actors.size()-1,-1,-1):
		var a=actors[i]
		if a.height>27 and a.bounds().has_point(at):return a.kind
	return -1

func draw_visitor(canvas:CanvasItem,idx:int,foot:Vector2,d:int,clip:int,f:float,size:float,lit:=Color.WHITE,shadow_strength:=.8):
	var frame=posmod(floori(f*[1,16,32,32][clip]),[1,16,32,32][clip])
	var page=0 if clip==0 else (1 if clip==1 else (4 if clip==3 else 2)+int(frame/16))
	var cell=Vector2(d,0) if clip==0 else Vector2(posmod(frame,16),d)
	var k=size*DIMS[idx]*1472./(192.*896.)
	var gl=Vector2(144,80)
	var sz=Vector2(128,128)
	if shadow_strength>0:
		canvas.draw_texture_rect_region(texture(idx,page,true),Rect2(foot-SHADOW*k,gl*k),Rect2(cell*gl,gl),Color(1,1,1,shadow_strength))
		var ss=Vector2(64,18)*size*(1.2 if idx in [3,4] else 1.)
		canvas.draw_texture_rect(spot,Rect2(foot-ss*.5,ss),false,Color(1,1,1,shadow_strength*.65))
	canvas.draw_texture_rect_region(texture(idx,page,false),Rect2(foot-ANCHOR*size,sz*size),Rect2(cell*sz,sz),lit)
func show(canvas:CanvasItem):
	for w in actors:
		var a:Visitor=w
		# cool shade by the arcade, full sun near the dock
		var shade=clampf((265.-a.p.y)*.002,0,.2)
		var c=Color(1.,.994,.967).lerp(Color(.67,.83,.98),shade*2.4)
		draw_visitor(canvas,a.kind,a.p,a.d,a.mode,a.phase,a.size,c,.83-shade)

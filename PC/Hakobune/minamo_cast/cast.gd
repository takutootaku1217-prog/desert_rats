extends RefCounted
## Reusable Minamo atlas reader. No game state or save access.
const IDS := ["yellow", "pico", "punch", "carry", "eco"]
const NAMES := ["黄色目", "ピコル", "パンチ", "キャリーボット", "エコボット"]
const ROLES := ["青緑のフードの旅人", "通信の行商人", "修理の職人", "運搬・補給係", "温室の世話係"]
const JOB := ["挨拶", "受信", "修理", "荷運び", "水やり"]
const DIRS := ["北","北東","東","南東","南","南西","西","北西"]
const PARTS := ["pose","walk","work0","work1","pick0","pick1"]
const DIM := [136.,136.,136.,128.,118.]
const WIDTH := [164.,144.,145.,345.575191895,138.]
const WALK := [.67,.69,.80,1.05,.61]
const ACT := [2.18,1.92,1.56,2.04,2.40]
const GROUND_Y := 0.56456555222708
const CONTACT := Vector2(64,96)
const SHADE_AT := Vector2(48,30.57142857)
const SHADOW := Vector2(144,80)
const CELL := Vector2(128,128)
const HIT := 14./24.
const OLD_POSES := [0,0,0,0,1,1,1,2,2,2,2,2,2,3,4,4,4,5,5,6,6,7,7,7]
const COUNTS := [1,16,32,32]
const PATH := "res://minamo_cast/people/"
var textures:Dictionary = {}
var contact:GradientTexture2D
var calls := 0

func _init() -> void:
	var gradient := Gradient.new()
	gradient.colors=PackedColorArray([Color(.15,.07,.06,.63),Color(.16,.08,.09,.43),Color(.16,.08,.07,0)])
	gradient.offsets=PackedFloat32Array([0.,.53,1.])
	contact=GradientTexture2D.new()
	contact.width=64
	contact.height=32
	contact.gradient=gradient
	contact.fill=GradientTexture2D.FILL_RADIAL
	contact.fill_from=Vector2(.5,.5)
	contact.fill_to=Vector2(1.,.5)

static func duration(k:int,mode:int) -> float:
	if mode==1:return WALK[k]
	if mode==2:return ACT[k]
	if mode==3:return 1.
	return 1.5

static func stride(k:int,zoom:float)->float:
	return DIM[k]*WIDTH[k]*zoom/896.

static func frame_for(mode:int,phase:float) -> int:
	phase=fposmod(phase,1.)
	if mode==3:
		# At 14/24 s the 32-frame reprojection hits pose 16.
		phase=.5*phase/HIT if phase<HIT else .5+.5*(phase-HIT)/(1.-HIT)
	return clampi(floori(phase*COUNTS[mode]),0,COUNTS[mode]-1)

static func sample(mode:int,d:int,frame:int)->Vector3i:
	if mode==0:return Vector3i(0,d,0)
	var page:=1 if mode==1 else ((2 if mode==2 else 4) + (frame >> 4))
	return Vector3i(page,frame%16,d)

func tex(k:int,page:int,shadow:bool)->Texture2D:
	var key:=k*20+page*2+int(shadow)
	if not textures.has(key):
		var path:String=PATH+IDS[k]+"_"+PARTS[page]+("_s" if shadow else "")+".png"
		textures[key]=load(path)
	return textures[key]

func cast_shadow(c:CanvasItem,k:int,foot:Vector2,sz:float,shade:Texture2D,xy:Vector2,alpha:float=.82) -> void:
	var mul:float=sz*DIM[k]*1472./(192.*896.)
	c.draw_texture_rect_region(shade,Rect2(foot-SHADE_AT*mul,SHADOW*mul),Rect2(xy*SHADOW,SHADOW),Color(1,1,1,alpha))
	var ss:=Vector2(64,18)*sz*(1.2 if k>=3 else 1.)
	c.draw_texture_rect(contact,Rect2(foot-ss*.5,ss),false,Color(1,1,1,alpha*.65))

func draw_at(c:CanvasItem,k:int,foot:Vector2,d:int,mode:int,phase:float,zoom:float=1.,shadow:bool=true)->void:
	assert(k>=0 and k<5 and d>=0 and d<8 and mode>=0 and mode<=3)
	if k!=0 and mode==3:mode=0
	var cell:=sample(mode,d,frame_for(mode,phase))
	var pos:=Vector2(cell.y,cell.z)
	foot=foot.round()
	if shadow:cast_shadow(c,k,foot,zoom,tex(k,cell.x,true),pos)
	c.draw_texture_rect_region(tex(k,cell.x,false),Rect2(foot-CONTACT*zoom,CELL*zoom),Rect2(pos*CELL,CELL))
	calls+=1

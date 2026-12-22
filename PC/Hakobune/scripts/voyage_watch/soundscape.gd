extends Node
## 舟と水車の生活音。作業進捗の区間を読むだけで、注文や乱数や保存には触れない。
const B=preload("res://ui/voyage/brass.gd")
const TRACK=preload("res://assets/soundrail/track.wav")
const MILL=preload("res://assets/soundrail/mill.wav")
const SHOTS={
	"ring":preload("res://assets/soundrail/ring.wav"),
	"plate":preload("res://assets/soundrail/plate.wav"),
	"plane":preload("res://assets/soundrail/plane.wav"),
	"bolt":preload("res://assets/soundrail/bolt.wav"),
	"rasp":preload("res://assets/soundrail/rasp.wav"),
	"steam":preload("res://assets/soundrail/steam.wav")
}
const LEVELS={"ring":-14.0,"plate":-19.0,"plane":-16.0,"bolt":-15.0,"rasp":-22.0,"steam":-24.0}
const KNOBS=["生活音　なし","生活音　小","生活音　標準"]
const MIX=[0.0,0.34,1.0]
var level:=2
var g
var mill:AudioStreamPlayer
var track:AudioStreamPlayer
var taps:Array[AudioStreamPlayer]=[]
var next_voice:=0
var last_cut_ms:=-10000
var _focus:=true
var _time:=0.0

static func add_control(host:Control,game,box:Rect2)->void:
	var key:=B.button(KNOBS[2],"bell",func():
		var mix=game.get_meta("cabin_audio",null)
		if is_instance_valid(mix):mix.step_level(),"sea",17)
	key.name="CabinSounds"
	key.tooltip_text="水車・走行・手仕事の音の大きさを切り替えます。警報は別に鳴ります。"
	B.put(host,key,box)
	key.add_to_group("cabin_sounds")

func _ready()->void:
	g=get_parent()
	process_mode=Node.PROCESS_MODE_ALWAYS
	if DisplayServer.get_name()=="headless":
		set_process(false)
		return
	track=_voice(TRACK)
	mill=_voice(MILL)
	for i in 4:taps.append(_voice(null))

func _voice(sample)->AudioStreamPlayer:
	var a:=AudioStreamPlayer.new()
	a.stream=sample
	a.volume_db=-80.0
	add_child(a)
	return a

func step_level()->void:
	level=posmod(level-1,3)
	for button in get_tree().get_nodes_in_group("cabin_sounds"):
		if g.is_ancestor_of(button):
			button.text=KNOBS[level]
			B.dress(button,"bell","plain" if not level else "sea",17)
	for a in taps:a.stop()
	if level:_hit("plane",0.96,0.0)

func _notification(what:int)->void:
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT:_focus=false
	elif what==NOTIFICATION_APPLICATION_FOCUS_IN:_focus=true

func _bed(node:AudioStreamPlayer,gain:float,dt:float)->void:
	var goal:float=gain*MIX[level] if _focus else 0.
	if goal<0.0002 and not node.playing:return
	if not node.playing:node.play()
	var amp:=lerpf(db_to_linear(node.volume_db),goal,1.0-exp(-dt*6.5))
	if goal<0.0002 and amp<0.0005:
		node.stop()
		node.volume_db=-80.0
	else:node.volume_db=linear_to_db(maxf(0.0001,amp))

func _process(dt:float)->void:
	_time+=dt
	if _time<0.043:return
	dt=minf(_time,0.15)
	_time=0.0
	var town:=false
	var speed:=0.0
	if g.is_visible_in_tree() and not g.game_over:
		town=g.town_ui.is_open()
		if not town and not get_tree().paused and TravelLanePresentation.active(g):
			speed=clampf(g.scroll_speed/60.0,0.,1.5)
	var ext:bool=g.base_view.is_exterior()
	track.pitch_scale=lerpf(track.pitch_scale,0.72+speed*0.28,minf(1.,dt*3.4))
	_bed(track,(0.156 if ext else 0.062)*minf(1.,speed*1.6),dt)
	_bed(mill,0.105 if town else 0.0,dt)

func _hit(key:String,pitch:float,bias:float)->void:
	if taps.is_empty() or not _focus or not level:return
	var voice:=taps[next_voice]
	next_voice=(next_voice+1)%taps.size()
	voice.stream=SHOTS[key]
	voice.pitch_scale=pitch
	voice.volume_db=LEVELS[key]+bias+linear_to_db(MIX[level])
	voice.play()

# Kitchen and Workshop render the corresponding poses at these phase boundaries.
# Trigger by crossings so a slow frame, pause or resumed order cannot duplicate a hit.
static func _beat(a:float,b:float,first:float,gap:float,n:int)->bool:
	var index:=maxi(0,floori((a-first)/gap)+1)
	var mark:=first+index*gap
	return index<n and a<mark and b>=mark

static func _forge(a:float,b:float)->String:
	if _beat(a,b,.235+.195*.61,.195,3):return "ring"
	return "steam" if a<.82 and b>=.82 else ""

static func _saw(a:float,b:float)->String:
	return "rasp" if _beat(a,b,.025,.25,4) else ""

static func cue(id:String,metal:bool,a:float,b:float)->String:
	if b<=a:return ""
	match id:
		"cook":
			if _beat(a,b,.4/30.,.04,9):return "plane"
			if a<.64 and b>=.64:return "steam"
			if a<.915 and b>=.915:return "plate"
			return ""
		"smelt","smelt_batch":return _forge(a,b)
		"tool_wood_pick","tool_wood_axe","storage_box","firewood":return _saw(a,b)
		"tool_pick","tool_iron_axe","simple_spear","rifle","handcart","haul_frame":
			if b<.26:return _saw(a/.26,b/.26)
			if b<.78:return _forge((a-.26)/.52,(b-.26)/.52)
			return "bolt" if a<.89 and b>=.89 else ""
		"tallow":return "steam" if a<.54 and b>=.54 else ""
		"repair_hide","bed_pack","thorn_creel":return ""
	if metal and b<.69:return _forge(a/.69,b/.69)
	return "bolt" if _beat(a,b,.10,.40,3) else ""

func progress(task:Dictionary,prev:float,now:float)->void:
	if taps.is_empty() or not level or not _focus or not g.is_visible_in_tree() or g.town_ui.is_open():return
	var denom:float=task.time
	if denom<=0. or not g.travel_hud.deck or not g.travel_hud.deck.is_visible_in_tree():return
	var id:String=task.get("id","")
	var key:=cue(id,task.get("in",{}).has(GameData.Item.IRON),prev/denom,now/denom)
	if key.is_empty():return
	if key=="plane":
		var t:=Time.get_ticks_msec()
		if t-last_cut_ms<61:return
		last_cut_ms=t
	var bias:float=-15. if g.base_view.is_exterior() else (1.5 if g.travel_hud.deck.focus else -2.)
	_hit(key,1.+.034*sin(now*17.),bias)

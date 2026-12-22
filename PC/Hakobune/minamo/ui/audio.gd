extends Node
const TUNES={"market":"coin","inn":"supper","garage":"bolt","glass":"leaf","cabin":"opened","mill":"stone","chart":"leaf","atlas":"dock","water":"leave"}
var taps:=[]
var effects:={}
var m=AudioStreamPlayer.new()
var river=AudioStreamPlayer.new()
var quiet=false
var place="water"
var idx=0
var room=0.
var soles=AudioStreamPlayer.new()
var boot_sounds:Array[AudioStreamWAV]=[]
var heel=0
var dock=0.
var dock_target=0.
func _ready():
	for i in 5:
		var a=AudioStreamPlayer.new()
		add_child(a)
		taps.append(a)
	for key in ["coin","denied","dock","leave","opened","ring","select","leaf","stone","supper","visitor","water","bolt","plate"]:
		effects[key]=load("res://minamo/audio/"+key+".wav")
	add_child(m);add_child(river)
	add_child(soles)
	for which in 3:
		for variant in 3:boot_sounds.append(impression(which,variant))
	m.stream=load("res://minamo/audio/canal.ogg")
	m.stream.loop=true
	m.volume_db=-10
	river.stream=load("res://minamo/audio/brook.wav")
	river.stream.loop_mode=AudioStreamWAV.LOOP_FORWARD
	river.stream.loop_end=int(river.stream.get_length()*river.stream.mix_rate)
	river.volume_db=-12
	hush(quiet)
func hush(flag):
	quiet=flag
	if quiet:
		for a in taps:a.stop()
		m.stop();river.stop();soles.stop()
	else:
		if not m.playing:m.play()
		if not river.playing:river.play()
func _process(dt):
	if quiet:return
	var outdoor=place in ["water","market","mill"]
	room=move_toward(room,0. if outdoor else 1.,dt*1.65)
	m.volume_db=lerpf(-9.5,-10.8,room)
	dock=move_toward(dock,dock_target,dt*1.5)
	river.volume_db=lerpf(-14.+5.5*dock,-26.0,room)
func ping(key:String,gain:=0.):
	if quiet or not effects.has(key):return
	idx=posmod(idx+1,taps.size())
	var a=taps[idx]
	a.stream=effects[key]
	a.volume_db=gain+(-8 if key in ["select","visitor"] else -4)
	a.play()
func enter(where):
	place=where
	ping(TUNES[place],-3.)


# Self-contained foley. Three subtly different impacts per surface.
# contact = damped sine modes, scuff = band-passed noise just after impact.
func impression(material:int,seed_no:int)->AudioStreamWAV:
	var rate=22050
	var frames=roundi([.222,.232,.18][material]*rate)
	var values:=PackedFloat32Array()
	var rng=RandomNumberGenerator.new()
	rng.seed=635+seed_no*6274+material*119
	var tone:float=[129.,102.,82.][material]*[.97,1.05,1.][seed_no]
	var overtone:float=[792.,293.,910.][material]+rng.randf_range(-16.,16.)
	var decay:float=[39.,24.,46.][material]
	var rub:float=[.68,.40,.99][material]
	var wide=0.
	var thin=0.
	var peak=0.
	var t=0.
	for i in frames:
		t=float(i)/rate
		var x=rng.randf_range(-1.,1.)
		wide+=.53*(x-wide)
		thin+=.13*(x-thin)
		var contact=.59*sin(TAU*t*tone+.83*(1.-exp(-88.*t)))*exp(-decay*t)
		contact+=.39*sin(TAU*t*overtone)*exp(-1.38*decay*t)
		var scuff=(wide-thin)*rub*(exp(-22.*t)+1.14*exp(-97.*absf(t-.044)))
		var a=(contact+scuff)*smoothstep(0.,.0014,t)*smoothstep(0.,.015,(frames-1-i)/float(rate))
		values.append(a)
		peak=maxf(absf(a),peak)
	var pcm=PackedByteArray()
	pcm.resize(frames*2)
	for i in frames:pcm.encode_s16(i*2,roundi(values[i]*(13744./peak)))
	var sound=AudioStreamWAV.new()
	sound.mix_rate=rate
	sound.format=AudioStreamWAV.FORMAT_16_BITS
	sound.data=pcm
	return sound
func track(kind:String,n:int)->AudioStreamWAV:
	var mat=1 if kind in ["bridge","pier"] else (2 if kind in ["lane","outer"] else 0)
	return boot_sounds[mat*3+posmod(n,3)]
func step(kind:String,strength:float):
	if quiet or place!="water" or not is_node_ready():return
	soles.stream=track(kind,heel)
	soles.pitch_scale=1.02 if heel%2==0 else .967
	soles.volume_db=linear_to_db(clampf(strength,.25,1.))-12.7
	heel=posmod(heel+1,6)
	soles.play()

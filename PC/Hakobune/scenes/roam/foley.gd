extends RefCounted
## Hand-synthesized Foley. Point sounds live in screen space, owned by the
## field. Pool limits prevent a crowd of grazing animals from clipping a cue.
const WAV := {
	"step":preload("foley/step.wav"),"stone":preload("foley/stone.wav"),
	"thump":preload("foley/thump.wav"),"water":preload("foley/water.wav"),
	"leaf":preload("foley/leaf.wav"),"dock":preload("foley/dock.wav"),
	"puff":preload("foley/puff.wav"),"bleat":preload("foley/bleat.wav"),
	"hiss":preload("foley/hiss.wav"),"clatter":preload("foley/clatter.wav"),
	"quarry":preload("foley/quarry.wav"),
	"snap":preload("foley/snap.wav"),"swipe":preload("foley/swipe.wav"),
	"iron":preload("foley/iron.wav"),"chop":preload("foley/chop.wav")
}
var pool:Array[AudioStreamPlayer2D]=[]
var previous:={}
var index:=0

func setup(owner:Node):
	if not pool.is_empty() or DisplayServer.get_name()=="headless":return
	for n in 6:
		var player:=AudioStreamPlayer2D.new()
		player.max_distance=1020
		player.attenuation=1.18
		player.panning_strength=.68
		owner.add_child(player)
		pool.append(player)

func play(key:String,point:Vector2,db:float=-14.,speed:float=1.)->void:
	if pool.is_empty() or not Rect2(-22,-22,1324,764).has_point(point):return
	var now:=Time.get_ticks_msec()
	if now-int(previous.get(key,-999))<80:return
	var chosen:AudioStreamPlayer2D
	for n in pool.size():
		var channel:=pool[(n+index)%pool.size()]
		if not channel.playing or (channel.volume_db<db-5. and (not chosen or chosen.volume_db>channel.volume_db)):
			chosen=channel
			if not channel.playing:break
	if not chosen:return
	previous[key]=now
	index=(index+1)%pool.size()
	chosen.stream=WAV[key]
	chosen.pitch_scale=speed
	chosen.position=point
	chosen.volume_db=db
	chosen.play()

extends RefCounted

## A single transport feeds every view; only the shader phase is per animal.
const Book=preload("res://Code/Library.gd")
var library
var name:="idle"
var time:=0.0
var global_time:=0.0
var puff_time:=0.0
var direction:=5
var old:={}
var fading:=0.0
var frozen:=false
var auto_return:=true
var ended:=false
var rate:=1.0
var handoff:=0.12
var turn_start:=0.
var turn_span:=0.

# Track a continuous angle in eighths of a turn, even if another key arrives
# before the previous arc has finished. Slots stay on 3D-baked headings.
func bearing()->float:
	if fading<=0.:return float(direction)
	var u:=clampf(1.-fading,0.,1.)
	return turn_start+turn_span*lerpf(u,smoothstep(0.,1.,u),.28)


func _init(book):
	library=book

func duration()->float:
	return library.clips[name].period

func fraction()->float:
	return clampf(time/duration(),0.,1.)

func index()->int:
	var clip=library.clips[name]
	return mini(clip.n-1,floori(fraction()*(clip.n if clip.loop else clip.n-1)+.0001))

func snapshot()->Dictionary:
	return {"action":name,"time":time,"dir":direction}

func begin(action:String,force:=false,d:=-1,at:=0.0):
	if not library.clips.has(action):return
	if d<0:d=direction
	d=posmod(d,8)
	if not force and action==name and direction==d and (not ended or action=="vanish"):
		return
	var last:=bearing()
	var contiguous:bool=(action=="form" and name=="vanish" and ended) or (ended and action=="idle")
	old={} if contiguous else snapshot()
	fading=0. if contiguous else 1.
	turn_start=last if name==action else roundf(last)
	turn_span=wrapf(float(d)-turn_start,-4.,4.)
	handoff=.24 if action=="form" else .142
	if absf(turn_span)>.0001:
		handoff=.124+.085*maxf(absf(turn_span)-1.,0.)
	direction=d
	name=action
	time=at
	ended=false

func seek(action:String,unit:float,d:int):
	direction=posmod(d,8)
	name=action
	time=clampf(unit,0.,1.)*duration()
	fading=0
	old.clear()
	ended=unit>=1. and not library.clips[name].loop

func turn(d:int):
	d=posmod(d,8)
	if d==direction:return
	if frozen:
		direction=d
		fading=0.0
		old.clear()
	else:begin(name,true,d,time)

func tick(delta:float):
	if frozen:return
	var dt:float=delta*rate
	global_time+=dt
	var velocity:=1.0
	if name=="form" and not ended:
		velocity=lerpf(-1.,1.,smoothstep(.82,.99,fraction()))
	puff_time+=dt*velocity
	fading=maxf(0.,fading-dt/handoff)
	if fading<=0. and not old.is_empty():old.clear()
	if ended:return
	time+=dt
	var clip:Dictionary=library.clips[name]
	if time>=clip.period:
		if clip.loop:
			time=fposmod(time,float(clip.period))
		else:
			var carry=time-clip.period
			time=clip.period
			ended=true
			if name!="vanish" and auto_return and name!="pose":
				begin("idle",true,direction,carry)

func step(sense:int):
	frozen=true
	var clip:Dictionary=library.clips[name]
	if clip.n<=1:
		seek(name,0.,direction)
		return
	var k=index()+sense
	k=posmod(k,int(clip.n)) if clip.loop else clampi(k,0,int(clip.n)-1)
	seek(name,k/(float(clip.n) if clip.loop else float(clip.n)-1.),direction)

func blend()->float:
	return 1.-smoothstep(0.,1.,fading)

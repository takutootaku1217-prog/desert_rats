extends RefCounted
## Independent scratch profiles. The reference and benchmark pages never read
## edits made here. A JSON export is an explicit clipboard action only.
const NAMES=["交代","質感","頭頂","胴の渦","尾の煙"]
const GENERAL=[
	["周期","period",1.6,8.,.05," 秒"],
	["煙 B の時差","offset",.34,.64,.005,"%"],
	["発生の長さ","birth",.09,.38,.005,"%"],
	["消散の長さ","erosion",.31,.64,.005,"%"],
	["リズムの揺れ","irregular",0.,1.35,.01,""],
	["煙の濃さ","alpha",.25,1.,.01,"%"]]
const SURFACE=[
	["輪郭の硬さ","edge",0.,1.,.01,"%"],
	["UV の歪み","warp",0.,1.60,.01,""],
	["明るさ","emission",0.,.50,.005,""],
	["離れる粒子","puffs",0.,24.,1.," 粒"],
	["粒子の浮力","rise",-.04,.24,.002,""],
	["粒子の濃さ","density",0.,1.4,.02,"%"]]
const SITE=[
	["流れの横成分","steer_x",-.92,.92,.01,""],
	["流れの縦成分","steer_y",-1.20,1.20,.01,""],
	["速さ","rate",.34,1.85,.01," 倍"],
	["渦の強さ","swirl",.06,1.9,.01,""],
	["輪郭の変形幅","amplitude",.08,1.6,.01,""],
	["移動の余韻","drag",.10,2.,.01,""]]
const LEFT=902.
const RIGHT=1160.
var original:Array
var live:Array
var tab:=0
var slider:=-1
var copied:=false
var enabled:=false

func _init(spec:Array):
	original=spec
	live=original.duplicate(true)

func list_rows()->Array:
	return GENERAL if tab==0 else (SURFACE if tab==1 else SITE)

func datum(cfg:Dictionary,key:String)->float:
	if tab<2:return float(cfg[key])
	if key.begins_with("steer"):return float(cfg.steer[tab-2][int(key=="steer_y")])
	return float(cfg[key][tab-2])

func reset(pos:int):
	live[pos]=original[pos].duplicate(true)
	copied=false

func report(pos:int)->String:
	var record:Dictionary=live[pos].duplicate(true)
	record.erase("_origin")
	return JSON.stringify(record,"  ",false,true)

func change(pos:int,idx:int,x:float,t:float):
	var cfg:Dictionary=live[pos]
	var info=list_rows()[idx]
	var name:String=info[1]
	var unit=clampf((x-LEFT)/(RIGHT-LEFT),0.,1.)
	var target=clampf(snappedf(lerpf(info[2],info[3],unit),info[4]),info[2],info[3])
	# Hold each phase during a speed/period drag, even far into a session.
	if name in ["period","rate"]:
		if not cfg.has("_origin"):cfg["_origin"]=[0.,0.,0.]
		for j in 3:
			var old=float(cfg.rate[j])/float(cfg.period)
			var replacement=float(target if name=="rate" and j==tab-2 else cfg.rate[j])/float(target if name=="period" else cfg.period)
			cfg["_origin"][j]+=(old-replacement)*t
	if tab<2:cfg[name]=int(target) if name=="puffs" else target
	elif name.begins_with("steer"):cfg.steer[tab-2][int(name=="steer_y")]=target
	else:cfg[name][tab-2]=target
	copied=false

func label(v:float,unit:String)->String:
	if unit=="%":return ("%2.1f"%(v*100.)).trim_suffix(".0")+"%"
	if unit==" 粒":return str(int(v))+unit
	return ("%.3f"%v).trim_suffix("0")+unit

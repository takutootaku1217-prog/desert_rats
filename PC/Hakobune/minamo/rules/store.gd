extends RefCounted
## Two alternating generations. Only the older slot is ever replaced. Temporary
## files are verified again through the same read path before being promoted.
const C=preload("config.gd")
const Ledger=preload("ledger.gd")
const FORMAT="minamo-3"
var folder:String
var generation:int=0
var last_warning:=""
var blocked:=false
func _init(location:="user://v1"):
	assert(location in ["user://v1","user://test-disposable-town"])
	folder=location

static func _int(a:Variant,low:int,high:int)->bool:
	return (a is int or a is float) and is_finite(a) and a>=low and a<=high and floor(a)==a

func _shape(parsed:Variant,model:Variant)->Variant:
	if model is Dictionary:
		if not parsed is Dictionary or parsed.size()!=model.size():return null
		var output={}
		for k in model:
			var sub=_shape(parsed.get(k),model[k])
			if sub==null:return null
			output[k]=sub
		return output
	if model is Array:
		if not parsed is Array or parsed.size()!=model.size():return null
		var a=[]
		for i in model.size():
			var sub=_shape(parsed[i],model[i])
			if sub==null:return null
			a.append(sub)
		return a
	if model is int:return int(parsed) if _int(parsed,0,2000000000) else null
	if typeof(model)==typeof(parsed):return parsed
	return null

func normalize(parsed)->Dictionary:
	var s=_shape(parsed,C.start())
	if s==null or not s.order in ["","wood","stone"] or s.fuel>C.MAX_TANK:return {}
	if s.tired.max()>C.MAX_FATIGUE or s.parts.values().max()>C.MAX_HP:return {}
	if s.trips!=s.visits.jade+s.visits.tree+s.visits.bones:return {}
	if s.bag.recovery_winch+int(s.mods.winch)>1:return {}
	if Ledger.new().mass(s)>C.CAPACITY:return {}
	for key in s.nodes:
		if s.nodes[key]>s.time+C.REFRESH:return {}
	return s

func _payload(x:Variant)->Dictionary:
	if not x is Dictionary or x.get("v")!=FORMAT:return {}
	if not _int(x.get("gen"),1,2000000000) or not _int(x.get("facing"),0,7):return {}
	for k in ["x","y","zoom"]:
		if not (x.get(k) is float or x.get(k) is int) or not is_finite(x[k]):return {}
	if x.x< -36 or x.x>36 or x.y< -32 or x.y>32 or x.zoom<.76 or x.zoom>2.01 or not x.get("mute") is bool:return {}
	if not _int(x.get("walker"),0,6) or int(x.walker) not in [0,5,6]:return {}
	var s=normalize(x.get("state"))
	if s.is_empty():return {}
	return {"gen":int(x.gen),"state":s,"at":Vector2(x.x,x.y),"facing":int(x.facing),"zoom":float(x.zoom),"mute":x.mute,"walker":int(x.get("walker",0))}

func _parse(text:String)->Variant:
	var parsed=JSON.new()
	if parsed.parse(text)!=OK:return null
	return parsed.data
func _read(path:String)->Dictionary:
	if not FileAccess.file_exists(path):return {}
	var fd=FileAccess.open(path,FileAccess.READ)
	if fd==null or fd.get_length()>131072:return {}
	var wrap=_parse(fd.get_as_text())
	fd.close()
	if not wrap is Dictionary or not wrap.get("payload") is String:return {}
	if wrap.payload.sha256_text()!=wrap.get("sha256"):return {}
	return _payload(_parse(wrap.payload))

func read_data()->Dictionary:
	var best={}
	var invalid=false
	for name in ["a.json","b.json"]:
		var f=folder.path_join(name)
		var x=_read(f)
		if x.is_empty() and FileAccess.file_exists(f):invalid=true
		if x.get("gen",0)>best.get("gen",0):best=x
	generation=int(best.get("gen",0))
	blocked=best.is_empty() and invalid
	last_warning=""
	if invalid:last_warning="記録を読めません。元のファイルは保護中です" if blocked else "記録の一部を読めず、正常な控えから復帰しました"
	return best

func isolate_broken()->bool:
	# Only called after confirming a new game. Do not destroy either corrupt
	# slot, or replace a healthy record created by a different process.
	if not blocked:return true
	if not read_data().is_empty():
		blocked=true
		return false
	var suffix=".broken-%s-%d"%[str(int(Time.get_unix_time_from_system())),Time.get_ticks_usec()]
	for f in ["a.json","b.json"]:
		var p=folder.path_join(f)
		if not FileAccess.file_exists(p):continue
		if FileAccess.file_exists(p+suffix):return false
		if DirAccess.rename_absolute(p,p+suffix)!=OK:return false
	var check=read_data()
	return check.is_empty() and not blocked

func write_data(s:Dictionary,p:Vector2,facing:int,zoom:float,mute:bool,walker:=0)->bool:
	if blocked:return false
	for filename in ["a.json","b.json"]:
		var latest=_read(folder.path_join(filename))
		if latest.get("gen",0)>generation:
			last_warning="新しい記録があります。ほかの画面を閉じて起動し直してください。"
			return false
	var x={"state":s,"gen":generation+1,"v":FORMAT,"x":p.x,"y":p.y,"facing":facing,"zoom":zoom,"mute":mute,"walker":walker}
	if _payload(x).is_empty():return false
	if DirAccess.make_dir_recursive_absolute(folder)!=OK:return false
	var path=folder.path_join("a.json" if generation%2==0 else "b.json")
	var tmp=path+".pending-"+str(OS.get_process_id())
	var fd=FileAccess.open(tmp,FileAccess.WRITE)
	if fd==null:return false
	var text=JSON.stringify(x,"",true,true)
	fd.store_string(JSON.stringify({"payload":text,"sha256":text.sha256_text()}))
	fd.flush()
	var ok=fd.get_error()==OK
	fd.close()
	if not ok or _read(tmp).get("gen")!=x.gen:return false
	if FileAccess.file_exists(path):
		var old=_read(path)
		if old.get("gen",0)>generation:return false
		if old.is_empty():
			var bad=path+".broken-"+str(int(Time.get_unix_time_from_system()))+"-"+str(Time.get_ticks_usec())
			if FileAccess.file_exists(bad):return false
			if DirAccess.rename_absolute(path,bad)!=OK:return false
		elif DirAccess.remove_absolute(path)!=OK:return false
	if DirAccess.rename_absolute(tmp,path)!=OK:return false
	generation+=1
	return true

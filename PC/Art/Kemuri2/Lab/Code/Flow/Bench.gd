extends RefCounted
## Uncapped frame_post_draw timing on a visible 1280x720 root Viewport.
## No readback, capture, movie writer, fake FPS or headless driver.
## The sampler deliberately feeds the same 1/30-second poses to every
## condition. Wall-clock deltas come from the monotonic OS timer only.
var entry
var h
var view:Viewport
var rid:RID
var tree
var root:String
var samples:FileAccess
var cases:FileAccess
var errors=[]
var stats={}
var tick:=1./30.
var frames:=90
var warmup:=20
var measure:=true
var galleries:=false
# Number of actor slots includes the two isolated plume samples on B.
const ROOMS={"Pair":2,"Set":3,"Wheel":8,"Crossing":3,"WoodsOld":1,"Woods":1,"RiverOld":1,"River":1,"RiverDuo":2}
const WHICH={"Floor":-1,"OldC":0,"OldDirect":0,"A":1,"B":2,"C":3,"Light":3,"DirectLight":3}

func _init(driver):
	entry=driver
	h=entry.host
	view=entry.get_viewport()
	tree=entry.get_tree()
	rid=view.get_viewport_rid()

func flag(name:String,fallback:String)->String:
	return entry.opt("--"+name,fallback)

func check(ok:bool,why:String):
	if not ok:
		if not errors.has(why):errors.append(why)
		push_error("31 "+why)

func stored()->int:
	return int(h.book.used)+int(h.deck.bytes)+(int(h.bundle.bytes+h.bundle.extra) if h.bundle!=null else 0)+(int(h.previous_group.extra) if h.previous_group!=null else 0)

func setup(code:String,clip:String,n:int,scale_id:int):
	h.release_pool()
	h.book.clear_sheets()
	h.deck.close()
	h.clock.seek(clip,0.,5)
	h.clock.global_time=0.
	h.clock.puff_time=0.
	h.clock.auto_return=false
	h.clock.rate=1.
	h.clock.frozen=false
	h.legacy_batch=code!="OldDirect"
	h.compact=code=="Light" or code=="DirectLight"
	h.instanced=code!="DirectLight"
	if galleries:
		h.variant=1 if code.begins_with("River") else 0
		h.field_follows=true
		h.show_page({"Pair":h.COMPARE,"Set":h.METHODS,"Wheel":h.ROSE,"Crossing":h.CYCLES}.get(code,h.FIELD))
		h.mode=0 if code.ends_with("Old") else 3
		h.paired=code=="RiverDuo"
		h.framed=scale_id==1 and code!="Crossing"
		h.show_others=false
		h.hide_ui=false
		h.clock.seek(clip,0.,5)
		h.clock.global_time=0.
		h.clock.puff_time=0.
		h.clock.auto_return=false
	else:
		h.show_page(h.FIELD if code=="Floor" else h.DENSITY)
		h.mode=maxi(0,WHICH[code])
		h.field_follows=false
		h.variant=0
	h.zoom=scale_id
	h.count=maxi(0,h.SIZES.find(n))
	if n==0:h.actual=Vector2(-4000.,-4000.)
	h.resample(true)

func sample(code:String,action:String,n:int,zi:int):
	var initial:=Time.get_ticks_usec()
	setup(code,action,n,zi)
	await RenderingServer.frame_post_draw
	var first=(Time.get_ticks_usec()-initial)*.001
	for u in warmup:
		h.clock.tick(tick)
		h.resample()
		await RenderingServer.frame_post_draw
	var reads=h.book.reads+h.deck.reads
	var live_bytes=stored()
	var m=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED)
	var mem=OS.get_static_memory_usage()
	var rows=[]
	var time=[]
	var calls=0.
	var cpu=0.
	var gpu=0.
	var logic=0.
	var late=0
	var bigger=0
	var min_count=999
	var max_count=0
	var start=Time.get_ticks_usec()
	var stamp=start
	for j in frames:
		var before=Time.get_ticks_usec()
		h.clock.tick(tick)
		h.resample()
		var work=Time.get_ticks_usec()-before
		await RenderingServer.frame_post_draw
		var now=Time.get_ticks_usec()
		var dt=now-stamp
		stamp=now
		var rc=RenderingServer.viewport_get_measured_render_time_cpu(rid) if measure else 0.
		var rg=RenderingServer.viewport_get_measured_render_time_gpu(rid) if measure else 0.
		var draws=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
		cpu+=rc
		gpu+=rg
		calls+=draws
		logic+=work*.001
		time.append(dt*.001)
		min_count=mini(h.people,min_count)
		max_count=maxi(h.people,max_count)
		if dt>1000000./60.:late+=1
		if dt>1000000./30.:bigger+=1
		rows.append([j,dt,work,rc,rg,draws,h.people,h.particles])
	var elapsed=(stamp-start)*1.0e-6
	var collected=h.book.reads+h.deck.reads-reads
	var scale=float(h.SCALES[zi])
	if galleries and h.stage!=h.FIELD and not h.framed:
		scale=float({"Pair":388,"Set":288,"Wheel":181,"Crossing":399}[code])/160.
	time.sort()
	var mid=(time[(frames-1)/2]+time[frames/2])*.5
	check(min_count==n and max_count==n,"Animal count "+code+"/"+str(n))
	check(collected==0,"Unexpected plate upload during measurement "+code)
	check((h.book.failed+h.deck.failed)==0,"Failed image read")
	check((code=="Light" or (code=="OldC" and n>=10))==h.packed,"Draw path "+code+" / "+str(n))
	check(calls>=frames,"No background")
	var fmt=("%s,%s,%d,%.5f," if galleries else "%s,%s,%d,%.1f,")
	var row=(fmt+"%d,%.4f,%.4f,%.4f,%.4f,%.4f,%.4f,%.4f,%.4f,%.4f,%.2f,%d,%d,%d,%d,%d,%d,%d,%.2f,%d")%[
		code,action,n,scale,frames,frames/elapsed,1000.*elapsed/frames,mid,time[ceili(.95*frames)-1],time[ceili(.99*frames)-1],time[-1],
		logic/frames,cpu/frames,gpu/frames,calls/frames,m,live_bytes,mem,h.particles,collected,late,bigger,first,int(h.packed)]
	print("31 SAMPLE ",row)
	cases.store_line(row)
	cases.flush()
	for v in rows:
		samples.store_line((fmt%[code,action,n,scale])+("%d,%d,%d,%.4f,%.4f,%d,%d,%d"%v))
	samples.flush()

func run():
	if DisplayServer.get_name()=="headless" or OS.has_feature("movie"):
		printerr("Please use a real window without movie mode.")
		tree.quit(15)
		return
	var stamp=Time.get_datetime_string_from_system(true).replace(":","-")
	root=flag("dest","user://Bench/"+stamp)
	DirAccess.make_dir_recursive_absolute(root)
	if FileAccess.file_exists(root.path_join("Runs.csv")):
		printerr("Choose a new output folder")
		tree.quit(7)
		return
	frames=clampi(int(flag("frames","90")),6,1800)
	warmup=clampi(int(flag("warmup","18")),3,600)
	measure="--bare" not in entry.flags
	galleries="--rooms" in entry.flags
	Engine.max_fps=0
	h.hide_ui=true
	h.cinema=false
	h.manual=true
	var file=FileAccess.open(root.path_join("Machine.json"),FileAccess.WRITE)
	cases=FileAccess.open(root.path_join("Runs.csv"),FileAccess.WRITE)
	samples=FileAccess.open(root.path_join("Samples.csv"),FileAccess.WRITE)
	if not file or not cases or not samples:
		printerr("Could not open the benchmark directory")
		tree.quit(4)
		return
	stats={"utc":stamp,"system":OS.get_name(),"system_version":OS.get_version(),"distribution":OS.get_distribution_name(),
		"engine":Engine.get_version_info().string,"render":RenderingServer.get_current_rendering_method(),
		"threads":OS.get_processor_count(),"processor":OS.get_processor_name(),"memory":OS.get_memory_info().get("physical",0),
		"debug":OS.is_debug_build(),"device":RenderingServer.get_video_adapter_name(),"driver":DisplayServer.get_name(),
		"api":RenderingServer.get_video_adapter_api_version(),"vsync":DisplayServer.window_get_vsync_mode(),
		"pixel_size":str(view.get_visible_rect().size),"limit":Engine.max_fps,"timer_queries":measure,
		"warmup":warmup,"frame_count":frames,"animation_step":tick,"raw_frames":false,"stage":("interactive" if galleries else "density")}
	print("31 DEVICE ",stats)
	check(view.get_visible_rect().size==Vector2(1280,720),"Viewport size")
	cases.store_line("method,action,count,zoom,n,fps,mean_ms,p50_ms,p95_ms,p99_ms,max_ms,script_ms,render_cpu_ms,render_device_ms,calls,texture_bytes,sheets_bytes,static_bytes,puffs,read_delta,over60,over30,first_ms,multimesh")
	samples.store_line("method,action,count,zoom,index,usec,update_usec,cpu_ms,device_ms,calls,seen,puffs")
	RenderingServer.viewport_set_measure_render_time(rid,measure)
	if galleries:
		var codes:Array=ROOMS.keys()
		if "--reverse" in entry.flags:codes.reverse()
		for code in codes:
			var views:Array=[1,2] if code in ["Pair","Set","Wheel"] else ([1] if code=="Crossing" else [0,1,2,3])
			if "--reverse" in entry.flags:views.reverse()
			for z in views:
				await sample(code,"idle",ROOMS[code],z)
	var actions=[] if galleries else Array(flag("action","idle,move").split(","))
	for act in actions:
		check(act in ["idle","move"],"Only idle and move loop")
		if act not in ["idle","move"]:continue
		for code in flag("methods","Floor,OldC,A,B,C,Light").split(","):
			if not WHICH.has(code):
				check(false,"Unknown method "+code)
				continue
			if code=="Floor":
				await sample(code,act,0,1)
				continue
			for z in flag("scales","1,0.5").split(","):
				for q in flag("counts","1,10,30,60").split(","):
					if int(q) in h.SIZES:await sample(code,act,int(q),int(float(z)>.8))
					else:check(false,"Unsupported count "+q)
	RenderingServer.viewport_set_measure_render_time(rid,false)
	stats.errors=errors
	stats.completed=Time.get_datetime_string_from_system(true)
	file.store_line(JSON.stringify(stats,"  "))
	file.close()
	samples.close()
	cases.close()
	print("31 BENCH END errors=",errors.size()," -> ",ProjectSettings.globalize_path(root))
	tree.quit(0 if errors.is_empty() else 5)

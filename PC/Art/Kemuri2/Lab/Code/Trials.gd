extends Node

## Opt-in measurements of real display frames. These only write to this
## isolated lab's user:// folder. Regular F5 never activates this file.
const Book=preload("res://Code/Library.gd")
var host
var viewport:RID
var errors:Array[String]=[]
var arguments:PackedStringArray
var root="user://Inspection/"
var quick:=false
var verify_count:=0
var seen:=0

func start(args:PackedStringArray)->bool:
	arguments=args
	quick="--quick" in args
	if not ("--sheet" in args or "--bench" in args or "--tests" in args or "--photos" in args or "--film" in args):return false
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(root))
	viewport=get_viewport().get_viewport_rid()
	host.hide_ui=true
	Engine.max_fps=0
	call_deferred("run")
	return true

func check(ok:bool,why:String):
	verify_count+=1
	if not ok:
		push_error(why)
		errors.append(why)

func run():
	print("31-EVIDENCE  ",ProjectSettings.globalize_path(root))
	check(DisplayServer.get_name()!="headless","The visual tests require a display.")
	check(get_viewport().get_visible_rect().size==Vector2(1280,720),"Viewport")
	if errors.size()>0:
		get_tree().quit(2)
		return
	if "--sheet" in arguments:
		var pos=arguments.find("--sheet")
		if pos+2<arguments.size():
			var flat=preload("res://Code/Sheet.gd").new()
			await flat.export_atlas(self,arguments[pos+1],arguments[pos+2])
		else:check(false,"Usage --sheet A|B|C idle|move|brake|attack|hit|vanish|form|pose|all")
	if "--bench" in arguments:await measure()
	if "--photos" in arguments or "--film" in arguments or "--tests" in arguments:
		await review()
	check(host.book.failed==0,"Incomplete frame")
	print("31-RESULT  ",verify_count," checks  ",errors.size()," failures  ",host.book.reads," sheets")
	get_tree().quit(0 if errors.is_empty() else 3)

func frame(step:float=0.):
	host.advance(step)
	host.display()
	if not host.hide_ui:host.panel.queue_redraw()
	await RenderingServer.frame_post_draw
	seen+=1

func reset_bodies():
	host.flock.remove_pages()
	for body in host.bodies:body.reset_cache()
	host.book.clear_sheets()

func median(samples:Array)->float:
	var k=samples.size()/2
	return (samples[k]+samples[k-1])*.5 if samples.size()%2==0 else samples[k]

func measure():
	var budget="--lean" in arguments
	host.batch_allowed=not ("--single-draws" in arguments)
	var cycle="move" if "--move" in arguments else "idle"
	var bare="--bare" in arguments
	var base_only="--floor" in arguments
	var prefix=root+("floor-" if base_only else "")+("lean-" if budget else "")+("move-" if cycle=="move" else "")+("bare-" if bare else "")
	var file=FileAccess.open(prefix+"bench.csv",FileAccess.WRITE)
	var samples=FileAccess.open(prefix+"timings.csv",FileAccess.WRITE)
	var machine=FileAccess.open(prefix+"machine.json",FileAccess.WRITE)
	machine.store_string(JSON.stringify({
		"utc":Time.get_datetime_string_from_system(true),"engine":Engine.get_version_info().string,
		"os":OS.get_name(),"os_build":OS.get_version(),"cpu":OS.get_processor_name(),
		"threads_visible":OS.get_processor_count(),"adapter":RenderingServer.get_video_adapter_name(),
		"rendering_api":RenderingServer.get_video_adapter_api_version(),
		"resolution":[1280,720],"scenario":cycle,"use_instances":host.batch_allowed,"test_lean":budget,"timers":not bare,
		"background_only":base_only,"warmup":(5 if quick else 27),"quick":quick}, "  ")+"\n")
	machine.close()
	var target=12 if quick else 100
	var slack=5 if quick else 27
	print("Engine ",Engine.get_version_info().string," / ",OS.get_name()," / ",OS.get_processor_name()," / ",RenderingServer.get_video_adapter_name())
	print("No capture. No overlaid controls. Resolution 1280x720. Vsync and limiter off. ",cycle,", independent phases. Timers ",not bare," / floor only ",base_only)
	file.store_line("method,count,zoom,n,FPS,mean_ms,p50_ms,p95_ms,p99_ms,max_ms,render_cpu_ms,render_gpu_ms,draws,textures_bytes,sheet_bytes,alloc_bytes,puffs,read_delta")
	samples.store_line("method,count,zoom,index,usec,cpu_ms,gpu_ms,draws")
	host.show_old=false
	host.switch(host.F if base_only else host.M)
	if base_only:host.actual=Vector2(-600,-600)
	host.eco=budget
	host.make(60)
	host.clock.seek(cycle,0.,5)
	host.clock.rate=1.
	host.settings.shadow=true
	host.settings.particles=true
	host.settings.medium=0
	host.refresh()
	RenderingServer.viewport_set_measure_render_time(viewport,not bare)
	for z in 2:
		for how in 3:
			if budget and how!=2:continue
			for num in 4:
				if base_only and (z!=0 or how!=0 or num!=0):continue
				if "--ends" in arguments and (z>0 or how==1 or num in [1,2]):continue
				reset_bodies()
				host.style=how
				host.count=num
				host.zoom_out=z==1
				host.clock.seek(cycle,.0,5)
				host.clock.global_time=0.
				host.clock.puff_time=0.
				host.refresh()
				for i in slack:await frame(.01666666667)
				var then=Time.get_ticks_usec()
				var stamp=then
				var values=[]
				var cpu:=0.
				var gpu:=0.
				var draw_sum=0
				var recorded=[]
				var reads:int=host.book.reads
				var step=.01666667
				var expect:int=0 if base_only else host.NUMBERS[num]
				var reps:int=target
				while values.size()<reps or (not quick and (stamp-then)<2400000):
					await frame(step)
					var now=Time.get_ticks_usec()
					var us=now-stamp
					stamp=now
					step=minf(us*1e-6,.1)
					values.append(us/1000.)
					var rc=0. if bare else RenderingServer.viewport_get_measured_render_time_cpu(viewport)
					var rg=0. if bare else RenderingServer.viewport_get_measured_render_time_gpu(viewport)
					var draws=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
					cpu+=rc
					gpu+=rg
					draw_sum+=draws
					recorded.append([us,rc,rg,draws])
				var n=values.size()
				var elapsed=(stamp-then)*1e-6
				values.sort()
				check(host.people==expect,"Visible count "+str(host.people))
				check(host.book.reads==reads,"Unexpected sheet upload in sample window")
				var mem=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED)
				var text="%s,%d,%.1f,%d,%.3f,%.4f,%.4f,%.4f,%.4f,%.4f,%.4f,%.4f,%.2f,%d,%d,%d,%d,%d"%[
					"0" if base_only else ("K" if budget else "ABC"[how]),expect,host.gain(),n,n/elapsed,elapsed*1000./n,median(values),values[ceili(.95*n)-1],values[ceili(.99*n)-1],
					values[n-1],cpu/n,gpu/n,float(draw_sum)/n,mem,host.book.used,OS.get_static_memory_usage(),host.shed,host.book.reads-reads]
				print("31-BENCH ",text)
				file.store_line(text)
				file.flush()
				for j in n:
					samples.store_line("%s,%d,%.1f,%d,%d,%.4f,%.4f,%d"%["0" if base_only else ("K" if budget else "ABC"[how]),expect,host.gain(),j,recorded[j][0],recorded[j][1],recorded[j][2],recorded[j][3]])
	file.close()
	samples.close()
	RenderingServer.viewport_set_measure_render_time(viewport,false)
	host.eco=false

func review():
	if "--tests" in arguments or "--photos" in arguments:
		var tools=preload("res://Code/Review.gd").new()
		await tools.run(self)
	if "--film" in arguments:
		var director=preload("res://Code/Showcase.gd").new()
		var tag=arguments.find("--film")+1
		if tag>=arguments.size():check(false,"Provide the film name.")
		else:await director.record(self,arguments[tag])

extends SceneTree
## UI-on complement to the steady-state workload. Measures wall intervals
## in the actual game scene. This is not a display latency measurement.
const PROJECT=preload("res://Observatory.tscn")
const SECONDS=[1.45,1.13,.92,1.78,.91,1.62,1.70]
const LABELS=["compare","eight","field"]
var points=[]
var host
var errors=0
var counts:=0
var sample_count:=0
var instrumentation:bool

func _init():
	call_deferred("run")

func run():
	if DisplayServer.get_name()=="headless":
		printerr("This probe needs a render surface.")
		quit(2)
		return
	var where=ProjectSettings.globalize_path("user://Inspection/")
	DirAccess.make_dir_recursive_absolute(where)
	host=PROJECT.instantiate()
	root.add_child(host)
	instrumentation="sync_calls" in host.book
	var modes=[host.V,host.G,host.F]
	for _i in 45:
		await RenderingServer.frame_post_draw
	if not host.book.progressive or host.tester or root.get_visible_rect().size!=Vector2(1280,720):
		errors+=1
	for j in modes.size():
		host.command("#"+str(modes[j]))
		for _i in 30:
			await RenderingServer.frame_post_draw
		for pass_id in 2:
			for clip_id in 7:
				var first_reads=0
				var elapsed_io=host.book.sync_us if instrumentation else 0
				var decodes=host.book.sync_calls if instrumentation else 0
				var prior=host.book.reads
				var seq=[]
				var stamp=Time.get_ticks_usec()
				var start=stamp
				host.command("@"+str(clip_id))
				if host.stage!=modes[j] or host.clock.name!=host.TOUR[clip_id]:
					errors+=1
				while (stamp-start)<SECONDS[clip_id]*1e6 or seq.size()<2:
					await RenderingServer.frame_post_draw
					var now=Time.get_ticks_usec()
					var elapsed=now-stamp
					stamp=now
					if seq.is_empty():first_reads=host.book.reads-prior
					if seq.is_empty() and host.clock.name!=host.TOUR[clip_id]:
						errors+=1
					seq.append(elapsed)
				var first=seq[0]
				seq.sort()
				var n=seq.size()
				var mean=(stamp-start)*.001/n
				var late=0
				for us in seq:
					if us>50000:late+=1
				var row=[LABELS[j],pass_id+1,host.TOUR[clip_id],n,first*.001,mean,
					seq[ceili(n*.95)-1]*.001,seq.back()*.001,late,host.book.reads-prior,host.book.used]
				var detail="%s,%d,%s,%d,%.3f,%.3f,%.3f,%.3f,%d,%d,%d"%row
				if instrumentation:
					detail+=",%d,%d,%.3f"%[first_reads,host.book.sync_calls-decodes,(host.book.sync_us-elapsed_io)*.001]
				points.append(detail)
				sample_count+=n
				counts+=late
			print("SWITCH   ",LABELS[j],"   round ",pass_id+1,"   ",points.back())
	var dest=FileAccess.open(where+"switches.csv",FileAccess.WRITE)
	if not dest:
		printerr("Failed to save the report in ",where)
		quit(4)
		return
	dest.store_line("view,round,action,n,first_ms,mean_ms,p95_ms,max_ms,over50,new_sheets,end_bytes"+(",first_reads,sync_calls,sync_ms" if instrumentation else ""))
	for row in points:dest.store_line(row)
	dest.close()
	if "warm_bytes" in host.book:
		print("WARM ",host.book.warm_bytes," bytes, ",host.book.warm_used," hits, ",host.book.warm_skipped," skipped")
	errors+=host.book.failed
	if host.book.peak>host.book.LIMIT:errors+=1
	print("SWITCH END   ",errors," errors   ",sample_count," frames   ",counts,
		" over 50 ms   peak ",host.book.peak," bytes   ",where)
	quit(0 if errors==0 else 3)

extends SceneTree
## Standalone room test at project settings. Wall-clock intervals between actual
## rendered frames, not requested movie FPS. Do not use --headless here.
const Scene=preload("res://dunes/aogami/Room.tscn")
func _initialize():
	go.call_deferred()

func go():
	var config={"engine":Engine.get_version_info().string,"os":OS.get_name(),"device":RenderingServer.get_video_adapter_name(),"fps_cap":Engine.max_fps,"viewport":[root.size.x,root.size.y],"samples":[]}
	if DisplayServer.get_name()=="headless" or root.size!=Vector2i(1280,720):quit(2);return
	var g=Scene.instantiate()
	root.add_child(g)
	await process_frame
	await RenderingServer.frame_post_draw
	for route in [["close","idle"],["grid","walk"],["grid","scent"],["scale","walk"],["field","walk"],["turn"]]:
		for id in route:g.operate(id)
		var seen={}
		var previous=-1
		var skipped=0
		var series=PackedFloat64Array()
		var until=Time.get_ticks_usec()+900000
		while Time.get_ticks_usec()<until:await RenderingServer.frame_post_draw
		var before=Time.get_ticks_usec()
		var last=before
		until=before+4400000
		var uploads=g.book.fetched
		while last<until:
			await RenderingServer.frame_post_draw
			var now=Time.get_ticks_usec()
			series.append((now-last)*.001)
			last=now
			if g.shots[0].m!=g.method():
				previous=-1
			elif g.frame!=previous:
				if previous>=0:skipped+=posmod(g.frame-previous-1,g.Book.CELL_COUNT[g.method()])
				previous=g.frame
				seen[previous]=true
		series.sort()
		var dur=(last-before)*.000001
		var row={"scene":" / ".join(route),"seconds":snappedf(dur,.001),"frames":series.size(),"avg_fps":snappedf(series.size()/dur,.01),"p95_ms":snappedf(series[floori(.95*series.size())],.01),"max_ms":snappedf(series[-1],.01),"skipped_steps":skipped,"distinct_samples":seen.size(),"HD_decodes":g.book.fetched-uploads,"CPU_static_MiB":snappedf(OS.get_static_memory_usage()/1048576.,.1),"library_textures_MiB":snappedf((g.book.used+g.book.high_bytes+g.book.row_cache.size()*g.Book.STRIP_BYTES)/1048576.,.1)}
		config.samples.append(row)
		print(JSON.stringify(row))
	if OS.get_cmdline_user_args().size()>0:
		var name=OS.get_cmdline_user_args()[0]
		if FileAccess.file_exists(name):quit(2);return
		var log_file=FileAccess.open(name,FileAccess.WRITE)
		log_file.store_string(JSON.stringify(config,"  ")+"\n")
		log_file.close()
	var ok=g.book.errors.is_empty()
	g.free()
	quit(0 if ok else 1)

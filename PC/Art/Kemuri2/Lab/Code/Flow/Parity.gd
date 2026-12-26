extends RefCounted

## Confirm the comparison's left side is rendered by the stock 39efde5 C
## with unchanged clock and ID. Compare two real renders at the same pixels.
const Stock=preload("res://Code/Vapour.gd")
const Test=preload("res://Code/Flow/Rig.gd")
const Atlas=preload("res://Code/Library.gd")
var rows:FileAccess
var h
var v
var reference=[]
var control=[]
var passed:=0
var total:=0
var tested:=0
var errs=[]
var distinct:={}

func _init(host):
	h=host
	v=h.get_viewport()

func sample(part:String, frame:int, edge:float, all_views:bool):
	var n:=8 if all_views else 1
	var options=h.settings.duplicate(true)
	options.grid=all_views
	for j in 8:
		var at=Vector2(160+320*(j%4),215+340*(j>>2)) if all_views else Vector2(618,452)
		for a in [reference[j],control[j]]:
			if j>=n:
				a.hide()
				continue
			a.position=at
			a.place(h.clock,2,j if all_views else h.clock.direction,edge,options)
		control[j].hide()
	await RenderingServer.frame_post_draw
	var before:PackedByteArray=v.get_texture().get_image().get_data()
	for j in n:
		reference[j].hide()
		control[j].visible=control[j].enabled
	await RenderingServer.frame_post_draw
	var after:PackedByteArray=v.get_texture().get_image().get_data()
	var same:=before==after and before.size()==1280*720*4
	total+=1
	tested+=n
	passed+=int(same)
	var digest:=hash(before)
	distinct[digest]=true
	if not same:errs.append([part,frame])
	rows.store_line("%s\t%d\t%d\t%d\t%d\t%d\t%d"%[part,frame,n,int(edge),digest,hash(after),int(same)])

func capture(out:String):
	if DisplayServer.get_name()=="headless":
		h.get_tree().quit(15)
		return
	Engine.max_fps=0
	h.canvas.hide()
	h.ui.hide()
	v.transparent_bg=true
	DirAccess.make_dir_recursive_absolute(out)
	var path:=out.path_join("Control.tsv")
	if FileAccess.file_exists(path):
		h.get_tree().quit(9)
		return
	rows=FileAccess.open(path,FileAccess.WRITE)
	if not rows:
		h.get_tree().quit(10)
		return
	rows.store_line("name\tframe\tcount\tpitch\tstock\tleft_panel\tidentical")
	for j in 8:
		var a=Stock.new(h.book,0)
		var b=Test.new(h.book,h.deck,0,0)
		for actor in [a,b]:
			actor.z_index=j+2
			h.add_child(actor)
		reference.append(a)
		control.append(b)
	var c=h.clock
	c.auto_return=false
	var stamp:=.124
	for tag in Atlas.CLIPS:
		var clip=h.book.clips[tag]
		for q in clip.n:
			c.seek(tag,float(q)/float(clip.n if clip.loop else maxi(1,clip.n-1)),5)
			c.global_time=stamp
			c.puff_time=stamp
			await sample(tag,q,160.,true)
			stamp+=1./15.
		print("31 CONTROL ",tag," ",total," / ",passed)
	c.seek("idle",.26,5)
	c.global_time=2.24
	c.puff_time=2.24
	for j in 8:
		c.turn(c.direction+1)
		for q in 7:
			c.tick(1./45.)
			await sample("yaw",j*7+q,481.,false)
	for j in 8:
		c.turn(j)
		c.begin("move",true,j)
		for q in 8:
			c.tick(1./30.)
			await sample("tiny",j*8+q,80.,false)
	rows.close()
	if distinct.size()<190 or h.book.failed>0 or h.deck.failed>0:errs.append(["cache",h.book.failed,h.deck.failed])
	var result={"utc":Time.get_datetime_string_from_system(true),"engine":Engine.get_version_info().string,
		"device":RenderingServer.get_video_adapter_name(),"comparisons":total,"bit_exact":passed,
		"readbacks":total*2,"poses":tested,"unique_images":distinct.size(),"errors":errs}
	var report=FileAccess.open(out.path_join("Control.json"), FileAccess.WRITE)
	report.store_line(JSON.stringify(result,"  "))
	report.close()
	print("31 CONTROL FINAL ",passed," / ",total,", failures ",errs.size())
	h.get_tree().quit(0 if errs.is_empty() else 6)

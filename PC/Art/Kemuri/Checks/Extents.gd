extends SceneTree
## Check that restricting the shaded area during an action handoff leaves
## the visible silhouette intact. Use two draws at identical coordinates.
## Change only the culling rectangles. Read every alpha pixel; no UI.
const Atlas=preload("res://Code/Library.gd")
const Clock=preload("res://Code/Player.gd")
const Body=preload("res://Code/Vapour.gd")
const SIDE=208
const WIDTH=8*SIDE
const SHOTS=[
	["idle","move",.74,0],["move","brake",.30,0],["brake","attack",.41,0],
	["attack","hit",.56,0],["hit","vanish",.42,0],["vanish","form",.62,0],
	["form","move",.46,0],["idle","attack",.18,0],["attack","idle",.30,0],
	["move","move",.45,1],["move","move",.61,4],["attack","attack",.48,6]]
var opts={"shadow":true,"particles":false,"eyes":false,"medium":0,"grid":false,"crowd":1,"match":true}
var view
var library
var figures=[]
var out
var errors:=0
var results:=0
var maximum:=0
var tolerance_hits:=0
var area_ratio:=0.

func _init():
	call_deferred("test")

func test():
	if DisplayServer.get_name()=="headless":
		quit(2)
		return
	var dest=ProjectSettings.globalize_path("user://Inspection/")
	DirAccess.make_dir_recursive_absolute(dest)
	out=FileAccess.open(dest+"extents.csv",FileAccess.WRITE)
	if not out:
		quit(3)
		return
	out.store_line("method,prior,next,turn,progress,draw_fraction,alpha_peak,changed_over_8")
	library=Atlas.new()
	view=SubViewport.new()
	view.size=Vector2i(WIDTH,SIDE)
	view.transparent_bg=true
	view.disable_3d=true
	view.render_target_update_mode=SubViewport.UPDATE_DISABLED
	root.add_child(view)
	for j in 8:
		var holder=Node2D.new()
		view.add_child(holder)
		holder.position=Vector2((j+.5)*SIDE,SIDE*.5+160.*(Atlas.PIN.y-.5))
		var unit=Body.new(library)
		holder.add_child(unit)
		figures.append(unit)
	for method in 3:
		for cue in SHOTS:
			for u in [.16,.50,.85]:
				await inspect(method,cue,u)
		print("31-EXTENTS ",method," ",results," pairs, ",tolerance_hits," differences over threshold")
	out.close()
	library.close()
	errors+=library.failed
	if tolerance_hits>0:errors+=1
	print("31-EXTENTS END   ",results," pairs   alpha peak ",maximum,"   area ratio ",area_ratio/results,
		"   count over 8 ",tolerance_hits,"   errors ",errors)
	quit(0 if errors==0 else 4)

func inspect(method:int,cue:Array,u:float):
	var predicted=0.
	for d in 8:
		var clock=Clock.new(library)
		clock.seek(cue[0],cue[2],d)
		clock.global_time=1.512+u*.17
		clock.begin(cue[1],true,d+cue[3],clock.time if cue[0]==cue[1] else 0.)
		clock.tick(clock.handoff*u)
		var unit=figures[d]
		unit.place(clock,method,clock.direction,160.,opts)
		if not unit.enabled:errors+=1
		var b=unit.mat.get_shader_parameter("bounds")
		var r=unit.under.get_shader_parameter("bounds")
		predicted+=(b.z-b.x)*(b.w-b.y)+(r.z-r.x)*(r.w-r.y)*Atlas.SHADOW*Atlas.SHADOW
	var fraction=predicted/(8.*(1.+Atlas.SHADOW*Atlas.SHADOW))
	view.render_target_update_mode=SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	var image=view.get_texture().get_image()
	var data=image.get_data()
	for unit in figures:
		unit.mat.set_shader_parameter("bounds",Vector4(0,0,1,1))
		unit.under.set_shader_parameter("bounds",Vector4(0,0,1,1))
	view.render_target_update_mode=SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	var full=view.get_texture().get_image().get_data()
	var n=WIDTH*SIDE*4
	var peak=0
	var changed=0
	for i in range(3,n,4):
		var delta=absi(data[i]-full[i])
		if delta>peak:peak=delta
		if delta>8:changed+=1
	out.store_line("%s,%s,%s,%d,%.2f,%.6f,%d,%d"%["ABC"[method],cue[0],cue[1],cue[3],u,fraction,peak,changed])
	results+=8
	area_ratio+=8.*fraction
	tolerance_hits+=changed
	maximum=maxi(maximum,peak)

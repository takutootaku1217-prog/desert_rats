extends RefCounted
## Optional printer for applications without Godot shaders.
## Outputs 8 headings across, up to 16 instants down. The normal renderer is
## reused at the exploration scale, with its eyes but no floor shadow. A has
## no time noise and is suitable for looping. B/C record one finite take.
const Book=preload("res://Code/Library.gd")
const Body=preload("res://Code/Vapour.gd")
const Clock=preload("res://Code/Player.gd")
const EDGE=160
const COLS=8
const LIMIT=16
var view
var cell
var bodies=[]

func straight(img:Image)->Image:
	# Transparent viewports contain premultiplied color. PNG expects straight.
	img.convert(Image.FORMAT_RGBA8)
	var data=img.get_data()
	for i in range(3,data.size(),4):
		var alpha=data[i]
		if alpha==255 or alpha==0:continue
		for j in range(i-3,i):
			data[j]=mini(255,roundi(float(data[j])*255./alpha))
	return Image.create_from_data(img.get_width(),img.get_height(),false,Image.FORMAT_RGBA8,data)

func export_atlas(trial,style:String,name:String):
	var names=["A","B","C"]
	var method=names.find(style)
	var library=trial.host.book
	if method<0 or (name!="all" and name not in Book.CLIPS):
		trial.check(false,"Invalid sheet method or clip")
		return
	trial.reset_bodies()
	var t=Clock.new(library)
	cell=EDGE if method==0 else 224
	view=SubViewport.new()
	view.disable_3d=true
	view.transparent_bg=true
	view.render_target_update_mode=SubViewport.UPDATE_DISABLED
	view.size=Vector2i(cell*COLS,cell)
	trial.add_child(view)
	for d in COLS:
		var actor=Body.new(library)
		view.add_child(actor)
		actor.position=Book.PIN*EDGE+Vector2(cell*d,0)+Vector2.ONE*((cell-EDGE)*.5)
		bodies.append(actor)
	var options={"shadow":false,"eyes":true,"particles":true,"medium":0,"grid":true,"match":true,"crowd":1}
	var store=trial.root+"Sheets/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(store))
	for action in Book.CLIPS:
		if name!="all" and action!=name:continue
		var clip=library.clips[action]
		var steps=maxi(1,clip.n if clip.loop else clip.n-1)
		t.global_time=0.
		t.puff_time=0.
		t.auto_return=false
		t.seek(action,0.,5)
		for base in range(0,clip.n,LIMIT):
			var count=mini(LIMIT,clip.n-base)
			var page=Image.create(cell*COLS,cell*count,false,Image.FORMAT_RGBA8)
			for j in count:
				var index=base+j
				if index>0:t.tick(float(clip.period)/steps)
				t.seek(action,float(index)/steps,5)
				for d in COLS:
					bodies[d].place(t,method,d,EDGE,options)
				view.render_target_update_mode=SubViewport.UPDATE_ONCE
				await RenderingServer.frame_post_draw
				var tile=view.get_texture().get_image()
				if tile.get_format()!=Image.FORMAT_RGBA8:tile.convert(Image.FORMAT_RGBA8)
				page.blit_rect(tile,Rect2i(Vector2i.ZERO,view.size),Vector2i(0,cell*j))
			var label="%s-%s-%02d.png"%[style,action,base]
			var pic=straight(page)
			var used=pic.get_used_rect()
			trial.check(used.has_area(),"Empty "+label)
			trial.check(used.position.x>0 and used.end.x<cell*COLS,"Lateral margin "+label)
			trial.check(pic.save_png(store+label)==OK,"Output "+label)
			print("31-SHEET ",label," ",pic.get_size()," ",count," rows")
	bodies.clear()
	view.queue_free()
	await trial.get_tree().process_frame

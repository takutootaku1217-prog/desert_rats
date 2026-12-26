extends RefCounted
## Optional coverage on an actual display. No game progress or save operations.
const Book=preload("res://Code/Library.gd")
const View=preload("res://Code/Vapour.gd")
const LABEL=["待機","移動","停止","攻撃","被弾","消失","再出現"]
var driver
var h
var t

func run(source):
	driver=source
	h=driver.host
	t=h.clock
	if "--tests" in driver.arguments:
		await visual_tests()
		await correspondence()
		await transitions()
		await steering()
	reset()
	if "--photos" in driver.arguments:await photos()
	reset()

func reset():
	t.frozen=false
	t.rate=1.
	t.global_time=0.
	t.puff_time=0.
	t.auto_return=true
	h.show_old=true
	h.variant=0
	h.style=2
	h.eco=false
	h.batch_allowed=true
	h.zoom_out=false
	h.one_grid=false
	h.composition=false
	h.slideshow=false
	h.mood=0
	h.hide_ui=true
	h.settings.medium=0
	h.settings.match=true
	h.settings.particles=true
	h.settings.shadow=true
	h.settings.eyes=true
	h.reset()
	h.switch(h.V)
	t.seek("idle",0,5)
	h.refresh()

func capture()->Image:
	return h.get_viewport().get_texture().get_image()

func check(pass_condition:bool,subject:String):
	driver.check(pass_condition,subject)

func visual_tests():
	reset()
	h.switch(h.G)
	h.one_grid=true
	h.refresh()
	t.seek("vanish",1.,5)
	await driver.frame()
	var clear=capture()
	var line=FileAccess.open(driver.root+"pixels.tsv",FileAccess.WRITE)
	line.store_line("method\taction\tdir\tindex\tchanged_pixels\tvisible_eyes\tparticles")
	for m in 3:
		driver.reset_bodies()
		h.style=m
		for a in 7:
			var action=Book.CLIPS[a]
			t.seek(action,[.10,.51,.46,.53,.17,.32,.68][a],5)
			await driver.frame()
			var img=capture()
			check(h.people==8,"Missing view in "+action)
			for d in 8:
				var item=h.bodies[d]
				var label="ABC"[m]+" "+action+" "+Book.CODES[d]
				var n=0
				var cx=roundi(item.position.x)
				var cy=roundi(item.position.y)
				for y in range(cy-115,cy+40):
					for x in range(cx-90,cx+90):
						var color=img.get_pixel(x,y)-clear.get_pixel(x,y)
						if absf(color.r)+absf(color.g)+absf(color.b)>.22:n+=1
				check(n>360,"Almost blank "+label+" "+str(n))
				check(item.enabled and item.visible,"Visibility "+label)
				check(item.count==(12 if m==2 else 0),"Particle allocation "+label)
				if a in [0,1,2,3]:check(item.visible_lights==[0,0,1,2,2,2,1,0][d],"Eyes "+label)
				line.store_line("%s\t%s\t%s\t%d\t%d\t%d\t%d"%["ABC"[m],action,Book.CODES[d],t.index(),n,item.visible_lights,item.count])
		for action in ["vanish","form"]:
			t.seek(action,1. if action=="vanish" else 0.,5)
			await driver.frame()
			check(h.people==0 and h.shed==0,"Invisible "+action)
			check(capture().get_data()==clear.get_data(),"Residual colour "+action)
		if m==1:
			for key in h.book.live:check(key.begins_with("pose-"),"Static method used animated page")
	line.close()
	print("31-PIXELS 3 methods x 7 clips x 8 directions. Same clear frame, no UI.")
	# Hold the model still with skin and shadow disabled separately.
	h.switch(h.Z)
	h.settings.shadow=false
	t.seek("pose",0.,5)
	h.style=0
	await driver.frame()
	var before=capture().get_data()
	await driver.frame(.41)
	check(capture().get_data()==before,"Motion on rigid A pose")
	h.style=1
	await driver.frame()
	before=capture().get_data()
	await driver.frame(.41)
	check(capture().get_data()!=before,"Static B surface")
	h.style=2
	var table=[]
	for k in 4:
		h.settings.medium=k
		await driver.frame()
		var sample=capture().get_data()
		for s in table:check(sample!=s,"Material did not vary")
		table.append(sample)
	h.settings.medium=0
	h.settings.eyes=false
	h.settings.particles=false
	await driver.frame()
	check(not h.bodies[0].ground.visible and not h.bodies[0].gaze.visible and h.shed==0,"Layer switches")
	h.switch(h.L)
	await driver.frame()
	check(h.people==6 and h.bodies[3].count>0,"Dissection view")
	t.seek("attack",.51,3)
	t.frozen=true
	await driver.frame()
	before=capture().get_data()
	await driver.frame(.080)
	check(capture().get_data()==before,"Time advanced while paused")
	t.frozen=false
	reset()
	h.switch(h.F)
	h.settings.particles=true
	await driver.frame()
	check(h.show_old and h.book.old.size()==4,"Reference frames")
	for j in 4:check(h.book.old[j].size()==16,"Reference count")
	for d in 8:
		t.seek("idle",.1,d)
		await driver.frame()
		var expected=[0,0,1,2,2,2,1,0][d]
		var spot=h.bodies[0]
		check(spot.visible_lights==expected,"Normal eyes")
		check(spot.count==12 and spot.radius==160,"Normal scale")
		h.zoom_out=true
		await driver.frame()
		check(spot.visible_lights==expected and spot.count==3 and spot.radius==80,"Distant scale")
		h.zoom_out=false
	h.actual=Vector2(-300,0)
	await driver.frame()
	check(h.people==0 and h.shed==0,"Off-screen effect")
	h.reset()
	h.switch(h.M)
	h.count=3
	await driver.frame()
	check(h.people==60 and h.shed==480,"Crowd density")
	h.zoom_out=true
	await driver.frame()
	check(h.people==60 and h.shed==120,"Distant density")
	h.command("economy")
	await driver.frame()
	check(h.people==60 and h.shed==60 and h.flock.fields.size()==1,"Budget smoke")
	h.zoom_out=false
	await driver.frame()
	check(h.people==60 and h.shed==180 and h.flock.extra==86016,"Budget sheet use")
	h.options(1)
	await driver.frame()
	check(h.people==60 and h.shed==0 and h.flock.visible and h.flock.method==1,"Leave economy")
	h.options(2)
	h.settings.medium=1
	await driver.frame()
	check(h.bodies[0].last_method==2,"Material priority")
	h.settings.medium=0
	h.command("economy")
	await driver.frame()
	check(h.people==60 and h.shed==480 and h.flock.visible and h.flock.method==2,"Restore full smoke")
	check(not is_equal_approx(h.flock.fields[0].multimesh.get_instance_custom_data(1).r,h.flock.fields[0].multimesh.get_instance_custom_data(4).r),"Synchronised phases")
	check(h.book.peak<=Book.LIMIT,"Page cache limit")
	print("31-LAYERS Methods, static pose, material presets, field references, counts and distance")

func correspondence():
	reset()
	h.switch(h.M)
	h.count=3
	h.eco=true
	h.refresh()
	var out=FileAccess.open(driver.root+"instance-pairs.csv",FileAccess.WRITE)
	out.store_line("style,clip,scale,frame,mean_absolute_channel,large_changes,threshold,instances")
	for kind in 4:
		h.eco=kind==3
		h.style=mini(2,kind)
		for action in ["idle","move"]:
			for z in 2:
				h.zoom_out=z==1
				for q in 2:
					t.seek(action,.137+.419*q,5)
					t.global_time=t.time
					t.puff_time=t.time
					h.batch_allowed=false
					await driver.frame()
					var base=capture()
					h.batch_allowed=true
					await driver.frame()
					var batch=capture()
					if z==0 and q==0:
						check(batch.save_jpg(driver.root+"Batch-"+"ABCK"[kind]+action+".jpg",.96)==OK,"Batch evidence")
						check(base.save_jpg(driver.root+"Single-"+"ABCK"[kind]+action+".jpg",.96)==OK,"Individual evidence")
					# Use a fixed 2x2 sample grid on the same ground, no UI.
					var total=0.
					var diff=0
					var n=0
					for y in range(44,645,2):
						for x in range(20,1260,2):
							var delta=base.get_pixel(x,y)-batch.get_pixel(x,y)
							var v=255.*(absf(delta.r)+absf(delta.g)+absf(delta.b))/3.
							total+=v
							if v>18.:diff+=1
							n+=1
					var instances=0
					for chunk in h.flock.fields:instances+=chunk.multimesh.instance_count
					var msg="%s,%s,%.1f,%d,%.4f,%d,18,%d"%["ABCK"[kind],action,h.gain(),t.index(),total/n,diff,instances]
					out.store_line(msg)
					print("31-PAIR ",msg)
					check(instances==60,"Wrong instance count")
					check(total/n<.35 and diff<180,"Instance alignment "+msg)
	out.close()
	h.cue("attack")
	await driver.frame(.2)
	check(not h.flock.visible and h.people==60 and h.bodies[0].last_method==3,"Individual attack fallback")
	await driver.frame(1.5)
	check(h.flock.visible and h.people==60 and t.name=="idle","Return to instancing")

func transitions():
	reset()
	h.switch(h.G)
	h.one_grid=true
	t.seek("pose",0.,1)
	for j in [1,-1]:
		t.step(j)
		check(is_finite(t.time) and t.index()==0 and t.frozen,"Single-cell frame step")
	t.frozen=false
	t.seek("move",.999,4)
	await driver.frame(.005)
	check(t.name=="move" and t.time>0 and t.time<.005,"Periodic move")
	t.step(-1)
	check(t.index()==15 and t.frozen,"Step backwards")
	t.step(1)
	check(t.index()==0,"Step forwards")
	t.frozen=false
	for name in Book.CLIPS:
		t.seek(name,.12,5)
		var period=t.duration()
		t.tick(period)
		var rest=not h.book.clips[name].loop
		if rest and not name in ["pose","vanish"]:check(t.name=="idle","Return "+name)
		elif rest:check(t.ended,"Did not stop "+name)
		else:check(t.name==name and is_equal_approx(t.fraction(),.12),"Loop timing "+name)
	t.seek("idle",.2,5)
	for a in 7:
		h.cue(Book.CLIPS[a])
		await driver.frame(.042)
		check(t.name==Book.CLIPS[a],"Interrupted cue "+str(a))
		await driver.frame(.234)
		check(is_zero_approx(t.fading) and t.old.is_empty(),"Stuck fade")
	t.seek("vanish",1.,5)
	h.cue("form")
	await driver.frame()
	check(h.people==0,"Reappeared too early")
	await driver.frame(.73)
	check(h.people==8,"No reform")
	await driver.frame(.79)
	check(t.name=="idle" and h.people==8,"No idle after re-form")
	h.command("tour")
	for i in 7:
		check(h.tour_step==i and t.name==Book.CLIPS[i],"Playlist "+str(i))
		await driver.frame(h.TOUR_SECONDS[i]+.0001)
	check(h.tour_step==0 and t.name=="idle","Playlist loop")
	h.command("tour")
	print("31-TRANSPORT Endpoints, interrupted actions, one-shots and playlist")

func steering():
	reset()
	h.switch(h.F)
	h.show_old=false
	for d in 8:
		h.reset()
		t.seek("idle",0.,posmod(d-1,8))
		var p0=h.actual
		var expected=Book.ground(d)
		for j in 12:
			h.steer(1./60.,Vector2(sin(d*PI/4),-cos(d*PI/4)))
			await driver.frame(1./60.)
		check(t.name=="move" and t.direction==d and h.people==1,"Heading "+str(d))
		check((h.actual-p0).normalized().dot(expected.normalized())>.996,"Direction mismatch")
		var p=h.actual
		h.steer(1./60.)
		await driver.frame(1./60.)
		check(t.name=="brake" and (h.actual-p).dot(expected)>0.,"Inertia")
		for j in 18:
			h.steer(.05)
			await driver.frame(.05)
		check(t.name=="idle" and h.velocity.is_zero_approx(),"Did not settle")
	for d in 8:
		h.point(d)
		await driver.frame(.041)
		check(t.direction==d and t.fading>0.,"Turn did not blend")
		await driver.frame(.09)
		check(is_zero_approx(t.fading),"Turn stuck")
	# Test a reversal, an interruption and an unassisted one-step turn
	# with each of the three display modes on the actual field.
	for mode in 3:
		h.style=mode
		driver.reset_bodies()
		t.seek("move",.32,6)
		await driver.frame()
		t.turn(2)
		check(absf(t.turn_span)==4.,"Half-turn span")
		await driver.frame(t.handoff*.5)
		var turn_mid=t.bearing()
		var spot=h.bodies[0]
		check(spot.yaw_active and spot.visible,"Missing turn guide")
		check(absf(turn_mid-4.)<.02,"Opposite views blended directly")
		check(spot.visible_lights==2,"Gaze lost rounding the front")
		t.turn(7)
		check(is_equal_approx(t.bearing(),turn_mid),"Turn interruption")
		await driver.frame(t.handoff+.001)
		check(not spot.yaw_active and spot.visible and t.direction==7,"Stuck turn")
		t.turn(0)
		h.settings.match=false
		await driver.frame(.05)
		check(not spot.yaw_active and spot.visible,"Guide switch")
		h.settings.match=true
		await driver.frame(.04)
		check(spot.yaw_active,"Could not re-enable turn guide")
		await driver.frame(.09)
		check(is_zero_approx(t.fading),"Turn failed to settle")
		if mode==1:
			for page in h.book.live:check(page.begins_with("pose-"),"B turn loaded animated sheets")
	h.style=2
	driver.reset_bodies()
	print("31-MOVEMENT Eight projected headings, drifting stops and turn interpolation")

func image(name:String,stage:int,action:String,u:float,az:int,bg:int,title:String,topic:String,description:String):
	h.switch(stage)
	h.composition=true
	h.hide_ui=false
	h.mood=bg
	h.caption=title
	h.special=topic
	h.note=description
	h.portion=u
	t.global_time=1.37
	t.puff_time=1.37
	t.seek(action,u,az)
	h.refresh()
	await driver.frame()
	var shot=capture()
	check(shot.get_width()==1280 and shot.get_height()==720,"Capture size")
	check(shot.save_jpg(driver.root+name+".jpg",.97)==OK,"Write "+name)

func photos():
	reset()
	await image("Cover",h.Z,"idle",.087,5,0,"31   /   立体焼き出し ＋ 流れ ＋ 粒子","ケムリウロ","暗い芯に目を残し、外側の紫の煙を渦に沿って流します。")
	await image("Methods",h.V,"attack",.53,5,0,"描画3方式   /   同時刻・同じ角度","攻撃   /   放出","目を基準にして、放出直後の煙の広がりを見比べます。")
	await image("Side",h.V,"move",.16,2,1,"描画3方式   /   東","移動   /   東","輪郭の厚みと、後ろへ流れる煙の先に注目してください。")
	await image("Compass",h.G,"idle",.09,5,0,"C   複合   /   8方向","01   待機","真横では片目、背面では渦の重なりで向きが分かります。")
	await image("Parts",h.L,"idle",.098,5,1,"C   複合   /   6つの表示","描画の分解","本体の色、流れ、粒子、目を分けて、右下で重ねます。")
	h.actual=Vector2(644,420)
	for k in 2:
		h.zoom_out=k==1
		await image(["Grove","Far"][k],h.F,"idle",.091,5,0,"巨樹の森床   /   既存4体と待機","等倍    1×" if not k else "引き    0.5×","中央がケムリウロ。左右の4体は本編の待機を同じ倍率で再生。")
	print("31-STILLS 7 live scenes at 1280x720")

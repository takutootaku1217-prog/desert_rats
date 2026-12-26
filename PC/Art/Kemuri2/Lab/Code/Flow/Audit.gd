extends RefCounted
## App-level tests. Calls normal scene commands and reads the renderer.
## Does not pretend to be a keyboard, a screen recording or a benchmark.
const P=preload("res://Code/Flow/Pigment.gd")
var host
var clock
var viewport
var folder:String
var count:=0
var frames:=0
var errors=[]
var group:=""
var tally={}
var seen=[]
var run:FileAccess

func _init(h):
	host=h
	clock=h.clock
	viewport=h.get_viewport()

func ask(test:bool,label:String):
	count+=1
	var name=group+" / "+label
	tally[group]=1+tally.get(group,0)
	if not test:
		errors.append(name)
		if errors.size()<12:push_error(name)
	run.store_line("%d\t%s\t%d\t%d"%[count,name,int(test),frames])

func render():
	host.resample(true)
	await RenderingServer.frame_post_draw
	frames+=1

func snap(tag:String)->int:
	var image=viewport.get_texture().get_image()
	ask(image.get_size()==Vector2i(1280,720),tag+" 1280x720")
	var hash_id=hash(image.get_data())
	return hash_id

func pages():
	group="pages"
	for i in 8:
		host.command("page/"+str(i))
		await render()
		var id=snap(str(i))
		ask(not seen.has(id),"distinct frame "+str(i))
		seen.append(id)
		ask(host.stage==i,"page index "+str(i))
		var r=host.ui.targets
		var ok:bool=not r.is_empty()
		for entry in r:
			if not Rect2(0,0,1280,720).encloses(entry[0]):ok=false
			if host.ui.pick(entry[0].get_center())!=entry[1]:ok=false
		ask(ok,"buttons are inside frame and reachable "+str(i))
		if i==3:ask(is_equal_approx(clock.rate,.25),"quarter time on entry")
		if i==4:ask(is_equal_approx(clock.rate,1.),"speed on exit")
	ask(host.used.size()==8,"folio 7+1")
	host.command("only/2")
	ask(host.stage==4 and host.chosen_layers==4,"folio to isolated mantle")
	host.command("help")
	await render()
	ask(host.ui.pick(Vector2(980,135))=="back" and host.ui.pick(Vector2(321,29)).is_empty(),"help modal")
	host.command("back")
	host.command("reset")

func controls():
	group="clock"
	host.show_page(host.COMPARE)
	clock.seek("idle",.23,5)
	clock.global_time=.71
	clock.puff_time=.71
	host.command("pause")
	await render()
	var ref=snap("held")
	var t0=clock.global_time
	var v0=clock.puff_time
	host.advance(.33)
	await render()
	ask(snap("repeat")==ref,"pause incl. particles is pixel stable")
	host.nudge(1)
	await render()
	ask(snap("step")!=ref,"one frame moved")
	host.nudge(-1)
	await render()
	ask(is_equal_approx(clock.global_time,t0) and is_equal_approx(clock.puff_time,v0),"time restored")
	ask(snap("reverse")==ref,"one frame restored pixels")
	for act in ["form","idle","move","brake","attack","hit","vanish"]:
		for q in [.12,.86,.97]:
			clock.seek(act,q,5)
			t0=clock.global_time
			var age=clock.time
			var echo=clock.puff_time
			host.nudge(1)
			if act=="form" and q<.85:ask(clock.puff_time<echo,"inward particles")
			host.nudge(-1)
			ask(is_equal_approx(age,clock.time) and is_equal_approx(t0,clock.global_time) and is_equal_approx(echo,clock.puff_time),act+" reversible step "+str(q))
		clock.seek(act,.011,5)
		var early=clock.time
		var birth=clock.puff_time
		host.nudge(-1)
		host.nudge(1)
		ask(absf(clock.time-early)<.000001 and absf(clock.puff_time-birth)<.000001,act+" early edge reversed")
	clock.frozen=false
	clock.auto_return=true
	clock.seek("idle",0.,5)
	host.command("reel")
	var history=[]
	for i in 451:
		host.advance(1./30.)
		if history.is_empty() or history[-1]!=clock.name:history.append(clock.name)
		if i%15==0:await render()
	ask(history.slice(0,8)==["idle","move","brake","attack","hit","vanish","form","idle"],"one complete seven-action tour "+str(history))
	host.command("reel")
	clock.seek("vanish",1.,5)
	await render()
	ask(host.people==0,"fully invisible at end of vanish")
	host.command("clip/6")
	await render()
	ask(host.people==0,"begins from empty form")
	host.advance(.91*clock.duration())
	await render()
	ask(host.people==2 and host.primary().visible_lights==2,"two revived characters with eyes")
	clock.seek("idle",.38,5)

func layers():
	group="layers"
	host.show_page(host.CUT)
	var masks=[]
	host.hide_ui=true
	for j in 7:
		host.command("only/"+str(j))
		await render()
		var a=host.primary()
		ask(host.chosen_layers==(1<<j),"mask "+str(j))
		ask(a.heart.visible==(j==0) and a.ground.visible==(j==6),"body or shadow "+str(j))
		ask(a.gaze.visible==(j==4) and a.sparks.visible==(j==5),"eyes or particles "+str(j))
		ask(a.fronds[0].visible==(j>=1 and j<=3),"smoke fork "+str(j))
		var key=snap("layer "+str(j))
		ask(key not in masks,"isolated render "+str(j))
		masks.append(key)
	host.command("reset")
	await render()
	var base=snap("composite")
	for j in 5:
		var tag="fx/"+str(j)
		host.command(tag)
		await render()
		ask(snap("muted "+tag)!=base,"individual effect is visible "+tag)
		host.command(tag)
		await render()
		ask(snap("restored "+tag)==base,"individual effect restored "+tag)
	host.hide_ui=false
	host.show_page(host.CYCLES)
	for j in 3:
		host.command("track/"+str(j))
		host.command("detail")
		await render()
		ask(host.settings.layers==(2<<j),"focused channel "+str(j))
		for k in 4:
			host.command("bank/"+str(k))
			await render()
			var a=host.primary()
			ask(host.pair==k and a.ages.size()==6,"A/B controls "+str(k))
			if k in [1,2]:ask(a.ages[2*j+2-k].w==0.,"solo other side is muted")
		host.command("detail")
	host.command("back")

func knobs():
	group="controls"
	var deck=JSON.stringify(host.deck.settings)
	host.show_page(host.CUT)
	clock.seek("idle",.39,5)
	clock.global_time=842.108
	clock.puff_time=841.34
	var v=host.tune
	host.command("tune")
	await render()
	ask(v.enabled,"parameter panel visible")
	for m in 4:
		host.command("medium/"+str(m))
		for j in 5:
			host.command("tab/"+str(j))
			await render()
			var cfg=v.live[m]
			for k in 6:
				var item=v.list_rows()[k]
				var old=[]
				for site in 3:old.append(P.cycle(clock.global_time,site,cfg))
				v.change(m,k,lerpf(v.LEFT,v.RIGHT,.69),clock.global_time)
				var read=v.datum(cfg,item[1])
				ask(read>=item[2] and read<=item[3],"bounds "+str(m)+"/"+str(j)+"/"+str(k))
				if item[1] in ["rate","period"]:
					for site in 3:
						ask(old[site].distance_to(P.cycle(clock.global_time,site,cfg))<.0002,"preserve age on rate edit")
			await render()
			var q=JSON.parse_string(v.report(m))
			ask(q is Dictionary and not q.has("_origin") and q.name==cfg.name,"clean reusable JSON")
			if j==1:ask(host.particles==roundi(cfg.puffs),"particle count")
		host.command("defaults")
		ask(JSON.stringify(v.live[m])==JSON.stringify(host.deck.settings[m]),"restore material "+str(m))
	ask(JSON.stringify(host.deck.settings)==deck,"stock presets unchanged")
	host.command("back")
	ask(not v.enabled,"dismiss tuning")

func navigation():
	group="field"
	host.show_page(host.FIELD)
	host.field_follows=true
	host.show_others=true
	clock.seek("idle",0.,5)
	clock.frozen=false
	for j in 2:
		host.variant=j
		host.actual=host.LOCATIONS[j]
		for k in [0,1,2,3]:
			host.command("zoom/"+str(k))
			await render()
			ask(host.primary().radius==160.*host.SCALES[k],"local scale "+str(k))
			ask(host.canvas.meadow and host.friends.visible and host.nearby.visible,"ground and Y-sort peer passes")
			var p=host.actual
			var dest=host.screen(p)+Vector2(95,33)
			host.goto_screen(dest)
			var finish=host.target
			for i in 56:
				host.walk(Vector2.ZERO,1./30.)
				host.advance(1./30.)
			await render()
			ask(finish.distance_to(host.actual)<1.1 and p!=host.actual,"click target")
			ask(not host.travel and host.motion==Vector2.ZERO,"stop at click")
			host.command("home")
		for i in 8:
			var k=Vector2.UP.rotated(i*PI/4.)
			host.walk(k,1./30.)
			host.advance(.21)
			await render()
			ask(clock.direction==i and clock.name=="move","walk heading "+str(i))
		host.walk(Vector2.ZERO,1./30.)
		await render()
		ask(clock.name=="brake","inertia")
		host.advance(1.)
		host.command("cam")
		await render()
		ask(not host.field_follows,"fixed stock background")
		host.command("dual")
		clock.seek("idle",.18,5)
		await render()
		ask(host.paired and host.field_follows and host.divide.visible and not host.friends.visible,"wide landscape in both halves")
		for k in [1,0,2,3]:
			host.command("zoom/"+str(k))
			await render()
			ask(host.used==[0,3001],"old and new over the terrain")
			ask(host.bodies[3001].position-host.bodies[0].position==Vector2(640,0),"equal registration")
			ask(host.bodies[3001].radius==host.bodies[0].radius,"equal size")
			host.goto_screen(Vector2(296,358))
			var same=host.target
			host.goto_screen(Vector2(936,358))
			ask(same==host.target,"left and right pointer registration")
			host.command("home")
		host.command("dual")
		await render()
		ask(not host.paired and host.mode==3 and not host.divide.visible,"return to the new version")

func density():
	group="load"
	host.show_page(host.DENSITY)
	clock.seek("idle",.24,5)
	host.compact=true
	for z in [0,1]:
		for i in 4:
			host.count=i
			host.zoom=z
			await render()
			ask(host.packed and host.people==host.SIZES[i],"number "+str(i))
			ask(host.bundle.vao.multimesh.instance_count==host.SIZES[i],"actual submitted count "+str(i))
	host.count=1
	for clip in host.Book.CLIPS.slice(0,7):
		clock.seek(clip,.42,5)
		await render()
		ask(host.packed==(clip in ["idle","move"]),"LOD selection "+clip)
		if not host.packed:ask(not host.bundle.visible,"no stale MultiMesh "+clip)
	clock.seek("idle",.13,5)
	for m in [0,1,2,3]:
		host.command("mode/"+str(m))
		await render()
		ask(host.packed==(m in [0,3]) and host.people==10,"mode switch "+str(m))
		if m!=0 and host.previous_group:ask(not host.previous_group.visible,"no duplicate old draw")
	host.show_page(host.COMPARE)
	await render()
	ask(not host.bundle.visible and host.people==2,"leave crowd")
	host.release_pool()
	ask(host.used.is_empty() and host.bodies.size()==0 and host.bundle==null,"actor teardown")

func start(dest:String):
	folder=dest
	DirAccess.make_dir_recursive_absolute(folder)
	Engine.max_fps=0
	run=FileAccess.open(dest.path_join("Inspection.tsv"),FileAccess.WRITE)
	if not run or DisplayServer.get_name()=="headless":
		host.get_tree().quit(10)
		return
	run.store_line("case\ttest\tpassed\treadback_step")
	await pages()
	await controls()
	await layers()
	await knobs()
	await navigation()
	await density()
	group="lifetime"
	ask(not host.book.failed and not host.deck.failed,"no missing pages")
	ask(viewport.get_visible_rect().size==Vector2(1280,720),"1280 x 720")
	run.close()
	var result={"date_utc":Time.get_datetime_string_from_system(true),"engine":Engine.get_version_info().string,"renderer":RenderingServer.get_video_adapter_name(),"samples":frames,"assertions":count,"counts":tally,"errors":errors}
	var f=FileAccess.open(dest.path_join("Inspection.json"),FileAccess.WRITE)
	f.store_line(JSON.stringify(result,"  "))
	f.close()
	print("31 AUDIT ",count," / ",frames," / ",tally," / failures ",errors.size())
	host.get_tree().quit(0 if errors.is_empty() else 8)

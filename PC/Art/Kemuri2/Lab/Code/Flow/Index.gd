extends RefCounted
## Shot lists use the same interactive models and presentation routines.
## No overlays are composited into these files outside the engine.
const Rates=[.5,1.,2.,3.]
const labels=[
 "頭頂は上へ、胴は内側へ。尾は外へ流れ、透けながらほどけます。",
 "進む方向と反対側へ煙が伸びます。",
 "止まった後、遅れて尾の渦が戻ります。",
 "一度縮んだ体が、前へ大きく広がります。",
 "渦が乱れたあと、金色の目の周りから形が戻ります。",
 "本体も外側の渦も薄くなり、小さな煙にほどけて消えます。",
 "煙が集まり、暗い体の中に金色の目が戻ります。"]
const secs=[5.4,2.35,1.08,1.84,1.04,1.79,1.97]
const roll_names=["idle","move","brake","attack","hit","vanish","form"]
var h
var view
var room
var cursor:=0
var sink
var rate:=30
var output:String
var clip:String
var only:=-1
var step:=0.
var total:=0
var start:=0
var changing:=""
var head:=0
var tail:=-1
var part:=0
var crumb:FileAccess
var stride:=1
var written:=0

func _init(host):
	h=host
	view=host.get_viewport()
	room=host.get_tree()

func begin(name:String,fps:int,folder:String,raw:String,first:int,last:int):
	output=folder
	clip=name
	head=first
	tail=last
	h.cinema=true
	h.hide_ui=false
	h.current_fps=0
	h.clock.auto_return=false
	rate=fps
	step=1./fps
	if not raw.is_empty():
		sink=FileAccess.open(raw,FileAccess.WRITE)
		if not sink:
			push_error("Could not open requested movie stream")
			room.quit(12)
			return
	crumb=FileAccess.open(output.path_join(name+".tsv"),FileAccess.WRITE)
	crumb.store_line("index\tseconds\tscreen\tpose\tphase\theading\tclock\tvisible\tparticles\tvariant\tzoom\tspeed\tcaption\tsite\tphase_a\tphase_b\tgate_a\tgate_b")
	match clip:
		"Match":await comparison()
		"Three":await alternative()
		"Rose":await angles()
		"Banks":await cycle()
		"Field":await outdoors()
		"Twin":await twin()
		"Pieces":await layers()
		"First":await brief()
		_:
			push_error("Unknown sequence "+clip)
			room.quit(4)
			return
	if sink:sink.close()
	crumb.close()
	print("31 END ",name," frames ",cursor," emitted ",written," fps ",rate," atlas faults ",h.book.failed+h.deck.failed)
	room.quit(0 if h.book.failed+h.deck.failed==0 else 2)

func task(page:int,title:String,mood:int=0,d:int=5,initial:float=.22):
	h.show_page(page)
	h.cinema=true
	h.mood=mood
	h.caption=title
	h.clock.seek("idle",fposmod(initial,h.book.clips.idle.period)/h.book.clips.idle.period,d)
	h.clock.auto_return=false
	h.clock.global_time=initial
	h.clock.puff_time=initial
	h.clock.rate=1.
	h.current_fps=0.
	h.show_others=false
	h.show_arrows=false
	h.canvas.queue_redraw()
	h.ui.queue_redraw()

func draw():
	if cursor>=head and (tail<0 or cursor<tail) and (cursor-head)%stride==0:
		h.fill=float(cursor)/maxf(1.,total-1.)
		h.resample()
		h.ui.queue_redraw()
		await RenderingServer.frame_post_draw
		if sink:
			var image=view.get_texture().get_image()
			if image.get_format()!=Image.FORMAT_RGBA8:image.convert(Image.FORMAT_RGBA8)
			sink.store_buffer(image.get_data())
		var extra="\t\t\t\t"
		if h.stage==h.CYCLES:
			var list:PackedVector4Array=h.primary().ages
			var a:Vector4=list[h.track*2]
			var b:Vector4=list[h.track*2+1]
			extra="%s\t%.6f\t%.6f\t%.6f\t%.6f"%[["crown","mantle","wake"][h.track],a.x,b.x,a.w,b.w]
		crumb.store_line("%d\t%.4f\t%d\t%s\t%.5f\t%d\t%.5f\t%d\t%d\t%d\t%d\t%.3f\t%s"%[
			cursor,float(cursor)/rate,h.stage,h.clock.name,h.clock.fraction(),h.clock.direction,h.clock.global_time,h.people,h.particles,h.variant,h.zoom,h.clock.rate,h.caption]+"\t"+extra)
		written+=1
		if written%120==0:print("31 FILM ",clip," ",written," / ",total," @ ",Engine.get_frames_drawn())
	cursor+=1
	h.clock.tick(step)

func linger(length:float,detail:String):
	h.note=detail
	for t in roundi(length*rate):await draw()

func actions():
	for i in 7:
		if i>0:h.clock.begin(roll_names[i],true)
		await linger(secs[i],labels[i])

func count_tour()->int:
	var s:=0
	for t in secs:s+=roundi(t*rate)
	return s

func brief():
	total=rate*5
	task(h.COMPARE,"南西の待機   /   同じ時刻・同じ縮尺",0,5,.04)
	await linger(5.,labels[0])

func comparison():
	total=count_tour()+roundi(8.5*rate)
	task(h.COMPARE,"改良前と改良後   /   同じ時刻・同じ縮尺",0)
	await actions()
	h.clock.begin("idle",true)
	h.caption="南西の待機   /   明暗と輪郭"
	h.mood=1
	h.canvas.queue_redraw()
	await linger(3.5,"上の渦が薄く残っている間に、次の煙が別の位置から立ち上がります。")
	h.show_arrows=true
	await linger(2.6,"白線は設計した煙の道筋。色の濃い部分を追うと、巻く向きが分かります。")
	h.show_arrows=false
	h.framed=true
	await linger(2.4,"探索時の等倍。左右とも基準の 1 コマは 160 × 160 px です。")

func alternative():
	total=count_tour()+roundi(4.2*rate)
	task(h.METHODS,"3方式   /   同じ立体の本体から効果を比較",0)
	await actions()
	h.clock.begin("idle",true)
	h.mood=1
	h.canvas.queue_redraw()
	await linger(4.2,"同じ本体に、左は離煙、中央は流れ、右は立体の渦とメッシュ変形も加えます。")

func angles():
	total=count_tour()+roundi(10.0*rate)
	task(h.ROSE,"8 方向   /   同じ時刻の 7 動作",0)
	await actions()
	h.clock.begin("idle",true)
	h.framed=true
	await linger(2.,"8 方向を等倍で表示。背中側では金色の目が隠れます。")
	task(h.COMPARE,"方向転換   /   45 度ずつ",1,5)
	for i in 8:
		h.clock.turn(posmod(i+6,8))
		await linger(1.,"目の位置と地面の基準点を合わせながら、隣の向きへつなぎます。")

func cycle():
	# Start before B is born and linger through A releasing and forming again.
	var spans:=[11.,14.,9.]
	total=roundi(6.0*rate)
	for span in spans:total+=roundi(float(span)*rate)
	for i in 3:
		var cfg=h.deck.settings[0]
		var t0:float=(.392-float(cfg.start[i]))*float(cfg.period)/float(cfg.rate[i])
		if t0<0.:t0+=float(cfg.period)/float(cfg.rate[i])
		task(h.CYCLES,"二つの煙   /   4 分の 1 速",1,5,t0)
		h.clock.rate=.25
		h.track=i
		h.note=["上がった煙は、ひと回りして内側へ返ります。","胴を横切る大きな渦の内側へ、もう一本の煙が回り込みます。","尾を離れる薄い煙と次の煙が重なります。"][i]
		for j in roundi(float(spans[i])*rate):
			h.show_arrows=j<int(rate*1.45)
			await draw()
	task(h.CYCLES,"煙の見分け方   /   色分けは観察用",1,5,.12)
	h.clock.rate=.25
	h.track=0
	h.pair=3
	await linger(6.0,"橙が煙 A、青緑が煙 B。目と中心の色は固定した表示です。")

func outdoors():
	total=roundi(30.*rate)
	task(h.FIELD,"巨樹の森床   /   前回と同じ固定背景",0)
	h.show_others=true
	h.field_follows=false
	h.variant=0
	h.actual=h.LOCATIONS[0]
	h.zoom=1
	h.canvas.queue_redraw()
	h.friends.queue_redraw()
	h.nearby.queue_redraw()
	await linger(3.6,"左からザグラ、ハネリ、ケムリウロ、トゲラ、アオガミオオカミ。全員が等倍です。")
	task(h.FIELD,"広域   /   巨木の森",0)
	h.show_others=true
	h.field_follows=true
	h.variant=0
	h.actual=h.LOCATIONS[0]
	for i in 3:
		h.zoom=[1,0,2][i]
		h.canvas.queue_redraw()
		h.friends.queue_redraw()
		h.nearby.queue_redraw()
		await linger(2.9,["ここからは本編と同じ地形描画です。木と水辺の間に 5 体を配置しました。","0.5 倍。金色の目と流れる輪郭がどこまで見えるか比べます。","2 倍。背景、影、個体を同じ点を中心に拡大します。"][i])
	task(h.FIELD,"広域   /   翡翠の河原",0)
	h.zoom=1
	h.variant=1
	h.field_follows=true
	h.actual=Vector2(1544.,5824.)
	h.canvas.queue_redraw()
	await linger(2.2,"木の橋から河原へ。濃い中心と淡い外周に注目してください。")
	h.clock.begin("move",true,6)
	var origin:Vector2=h.actual
	for j in roundi(4.6*rate):
		var u=float(j)/rate
		if j==roundi(3.50*rate):h.clock.turn(7)
		h.actual=origin+Vector2(-126.*minf(3.5,u),0.)+Vector2(-.707,-.707)*maxf(0.,u-3.50)*126.
		h.canvas.queue_redraw()
		h.note="左へ進み、左上へ。尾が進行方向の反対側に残ります。"
		await draw()
	h.clock.begin("brake",true)
	await linger(1.3,"停止したあと、遅れて尾の渦が戻ってきます。")
	h.clock.begin("idle",true)
	for j in 3:
		h.zoom=[3,1,0][j]
		h.canvas.queue_redraw()
		await linger(3.2,["3 倍。金色の目は煙から独立して動きます。","等倍。固定の比較室と同じ 160 px 基準です。","0.5 倍。カメラを引いて、同じ位置で背景と輪郭を見比べます。"][j])

func twin():
	total=roundi(18.*rate)
	task(h.FIELD,"翡翠の河原   /   同じ地点・時刻・倍率",0)
	h.field_follows=true
	h.variant=1
	h.actual=h.LOCATIONS[1]
	h.paired=true
	for j in 4:
		h.zoom=[1,2,3,0][j]
		h.canvas.queue_redraw()
		await linger(3.3,["等倍。左右は同じ 640 px 幅の河原で、姿勢と時刻も揃えています。","2 倍。頭と胴で生まれた煙が、別々の渦を描きます。","3 倍。尾の端の消え方と、暗い本体に残る目を見比べます。","0.5 倍。小さなシルエットでも見分けられる動きを確認します。"][j])
	h.zoom=1
	h.clock.begin("move",true,6)
	var origin:Vector2=h.actual
	for j in roundi(3.4*rate):
		h.actual=origin+Vector2(-126.*float(j)/rate,0.)
		h.canvas.queue_redraw()
		h.note="川岸を西へ。進む方向と反対側に煙がたなびきます。"
		await draw()
	h.clock.begin("brake",true)
	await linger(1.4,"同じ位置で停止。体が止まったあとも、尾が遅れて戻ります。")

func layers():
	total=roundi(11.*rate)
	task(h.FOLIO,"7 層   /   本体・渦・尾・目・離煙・影",1)
	await linger(6.,"内部では 3 か所に煙 A と煙 B の両方が流れています。")
	task(h.FOLIO,"7 層   /   移動と余韻",0)
	h.clock.begin("move",true)
	await linger(2.4,"移動の間も金色の目と影は本体の流れに巻き込みません。")
	h.clock.begin("brake",true)
	await linger(1.,"尾が遅れて止まります。")
	h.clock.begin("idle",true)
	await linger(1.6,"待機に戻っても煙の循環は続きます。")

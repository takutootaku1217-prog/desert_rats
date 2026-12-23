extends RefCounted
## Camera scripts for --write-movie. No pre-rendered video or swapped-in mock UI.
const Book=preload("res://Code/Library.gd")
const SHORT=["待機","移動","停止","攻撃","被弾","消失","再出現"]
const DESCRIBE=[
	"中心の影を保ち、尾と頭上の煙が違う速さでほどけます。",
	"目が先に進み、煙の先が後ろに流れます。",
	"移動の勢いが残った煙が揺れ戻ります。",
	"身を縮めて力をため、前へ放ち、元の渦に戻ります。",
	"渦が乱れ、金色の目を細めてから形を取り戻します。",
	"外側の筋がちぎれ、目の光と中心の影が消えます。",
	"散った煙が集まり、影の中に目が開きます。"]
var driver
var room
var shots:=0
var step:=1./30.
var movie:=""
var sheet=""
var rows:=[]
var seconds:=0.

func scene(stage:int,dir:int=5,lighting:int=0):
	room.switch(stage)
	room.mood=lighting
	room.style=2
	room.clock.seek("idle",0.,dir)
	room.clock.frozen=false
	room.clock.rate=1.
	room.clock.auto_return=true
	room.refresh()

func label(title:String,note:String):
	room.special=title
	room.note=note
	rows.append([shots,title,note])

func advance(dt:float,progress:float):
	room.portion=progress
	await driver.frame(dt)
	shots+=1

func section(clip:String,period:float,title:String,text:String,rate:float=1.):
	label(title,text)
	if clip!="":room.clock.begin(clip,true)
	var length=roundi(period*30.)
	for i in length:
		await advance(step*rate,(i+1.)/length)

func cycle(times:Array,rates:Array):
	for i in 7:
		await section(Book.CLIPS[i],times[i],"%02d   %s"%[i+1,SHORT[i]],DESCRIBE[i],rates[i])

func compare():
	scene(room.V)
	room.caption="描画3方式   /   同じ角度・同じ再生時刻"
	await cycle([3.2,3.,1.7,3.5,1.8,2.7,3.1],[1.,1.,.61,.51,.49,.61,.61])
	scene(room.V,2,1)
	room.caption="描画3方式   /   東からの輪郭"
	await section("move",2.1,"移動   /   東","暗い背景で、背面からほどける煙と輪郭を比べます。")
	await section("brake",1.45,"停止   /   東","尾の揺れが落ち着くまでをゆっくり再生します。",.64)
	await section("attack",3.2,"攻撃   /   東","顔が先に動き、後ろの煙が追いつきます。",.54)
	scene(room.L,5,1)
	room.caption="C   複合   /   描画の分解"
	await section("idle",3.2,"6つの表示","右下が合成結果。目と影は煙の流れから分けています。")
	await section("vanish",2.2,"消失","周りの煙から薄くなり、最後に中心の影が消えます。",.70)
	await section("form",2.6,"再出現","煙が集まり、目と影が戻ります。",.72)
	scene(room.Z,5,1)
	room.caption="C   複合   /   図鑑と野外"
	await section("idle",3.2,"拡大と等倍","右は探索時の基準サイズ。1コマは160×160 pxです。")

func directions():
	scene(room.G)
	room.caption="C   複合   /   8方向を同時再生"
	await cycle([2.8,2.65,1.35,2.65,1.4,2.2,2.5],[1.,1.,.78,.67,.7,.76,.80])
	scene(room.F,0)
	room.caption="C   複合   /   野外での方向転換"
	room.show_old=false
	room.actual=Vector2(449,484)
	room.velocity=Vector2.ZERO
	room.refresh()
	for k in 8:
		var direction=Vector2(sin(k*PI*.25),-cos(k*PI*.25))
		label("移動   /   "+Book.NAMES[k],"進む方向を45度ずつ変え、目と尾の向きを確かめます。")
		for i in 27:
			room.steer(step,direction)
			await advance(step,(k*27+i+1.)/(8.*27))
	for i in 35:
		room.steer(step)
		if i==0:label("停止","揺れ戻りから待機へ移ります。")
		await advance(step,(i+1.)/35.)
	room.show_old=true
	room.book.load_comparison()
	room.caption="C   複合   /   既存4体と同じ画面で"
	for v in 2:
		room.zoom_out=(v==1)
		room.actual=Vector2(640,401)
		room.refresh()
		room.clock.seek("idle",0.,5)
		await section("",2.67,"等倍    1×" if not v else "引き    0.5×","手前の4体は既存の待機アニメーションです。")
		await section("attack",1.93,"攻撃","目の明るさと煙の動きを野外の背景で確認します。")
	room.zoom_out=false

func detail():
	scene(room.Z,5,1)
	room.caption="C   複合   /   煙の質感と目の動き"
	await cycle([3.3,2.6,1.42,2.8,1.6,2.5,2.8],[1.,.95,.68,.64,.53,.67,.71])
	room.caption="同じ形で流れだけを比較   /   材質の試験"
	for i in 4:
		var profile=room.book.media[i]
		room.settings.medium=i
		room.clock.global_time=0.
		room.clock.puff_time=0.
		room.clock.seek("idle",0.,5)
		await section("",2.76,profile.name,["渦を巻きながら膨らみ、細かい煙がほどけます。","縁を上に伸ばし、明るい部分だけを揺らします。","濃度を抑え、薄い層を横に流します。","小さなうねりと、遅れて落ちるしずくを加えます。"][i])
	room.settings.medium=0

func record(trials,which:String):
	driver=trials
	room=driver.host
	movie=which
	room.hide_ui=false
	room.composition=true
	room.show_old=false
	room.variant=0
	room.refresh()
	if which=="abc":await compare()
	elif which=="directions":await directions()
	elif which=="detail":await detail()
	else:driver.check(false,"Unknown movie")
	var out=FileAccess.open(driver.root+which+".tsv",FileAccess.WRITE)
	out.store_line("first_render_frame\ttitle\tnote")
	for row in rows:out.store_line("%d\t%s\t%s"%row)
	out.close()
	print("31-FILM  ",movie,"  ",shots,"  frames  ",shots/30.,"s")

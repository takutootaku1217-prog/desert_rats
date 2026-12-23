extends SceneTree
## Two contact sheets rendered directly in Godot. No screenshot compositing.
## Run outside the project in the same way as Continuity.gd.
const Book=preload("res://Code/Library.gd")
const Clock=preload("res://Code/Player.gd")
const Body=preload("res://Code/Vapour.gd")
const INK=Color("30182e")
const PLUM=Color("26132a")
const GOLD=Color("ffc870")
const IVORY=Color("fff0d4")
const BERRY=Color("8d3f32")
const LINEN=Color("f8e5c7")
const RIM=Color("e1bc91")
const SIZE=Vector2i(1280,720)
const KEY=["idle","move","brake","attack","attack","hit","vanish","form"]
const STATE=["待機","移動","停止","攻撃　ため","攻撃　放出","被弾","消失","再出現"]
const TIMES=[.095,.18,.43,.33,.53,.30,.56,.61]
const BADGES=["01","02","03","04","04","05","06","07"]
var book
var view
var failed=0

class Board extends Node2D:
	var material_page:bool
	var profiles:Array
	var ok:=true
	const sans=preload("res://Art/Sans.otf")
	const serif=preload("res://Art/Serif.otf")
	func label(s:String,x:float,y:float,z:int,c:Color,anchor:=0.,accent:=false):
		var f:Font=serif if accent else sans
		for i in s.length():
			if not f.has_char(s.unicode_at(i)):
				print("Missing glyph ",s[i])
				ok=false
		var start=x-anchor*f.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,z).x
		draw_string(f,Vector2(roundf(start),y),s,HORIZONTAL_ALIGNMENT_LEFT,-1,z,c)
	func box(x,y,w,h,c):
		draw_rect(Rect2(x,y,w,h),c)
	func _draw():
		box(0,0,1280,720,PLUM)
		draw_circle(Vector2(49,41),23,GOLD)
		label("31",49,49,20,INK,.5,true)
		label("ケムリウロ",95,53,33,IVORY,0.,true)
		box(284,23,1,36,BERRY)
		label("4つの材質" if material_page else "7動作",310,50,24,GOLD)
		label("ハコ舟    /    C   複合    /    南西",1246,49,19,GOLD,1.)
		box(0,81,1280,2,GOLD)
		if material_page:
			box(0,83,1280,341,LINEN)
			for i in 4:
				var x=160+i*320
				var p=profiles[i]
				if i:
					box(x-160,105,1,295,RIM)
					box(x-160,444,1,247,Color("56314a"))
				label(p.name,x,133,31,INK,.5,true)
				label("0%d"%(i+1),x-117,129,17,BERRY)
				box(x-119,620,238,1,Color("714157"))
				label("流速  %.2f"%p.rate,x,658,20,IVORY,.5)
				label("粒子  %d     /     変形量  %.3f"%[p.particles,p.distortion],x,691,16,GOLD,.5)
		else:
			box(0,83,1280,637,LINEN)
			box(0,400,1280,1,RIM)
			for i in 8:
				var x=160+(i%4)*320
				var y=83+floori(i/4.)*317
				if i%4:box(x-160,y+20,1,277,RIM)
				label(BADGES[i],x-131,y+43,18,BERRY)
				label(STATE[i],x,y+45,23,INK,.5,true)
				draw_line(Vector2(x-87,y+292),Vector2(x+87,y+292),RIM,2.)
				var point=x-87+174*TIMES[i]
				draw_line(Vector2(x-87,y+292),Vector2(point,y+292),BERRY,2.)
				draw_circle(Vector2(point,y+292),4,BERRY)

func _init():
	call_deferred("test")

func place(board,x,y,edge,medium,clip,t):
	var clock=Clock.new(book)
	clock.auto_return=false
	clock.seek(clip,0.,5)
	clock.global_time=1.15
	clock.puff_time=1.15
	clock.tick(t*book.clips[clip].period)
	var who=Body.new(book)
	board.add_child(who)
	who.position=Vector2(x,y)
	who.place(clock,2,5,edge,{"shadow":true,"particles":true,"eyes":true,
		"medium":medium,"grid":true,"crowd":1,"match":true})
	if not who.visible or who.count!=book.media[medium].particles:failed+=1

func test():
	if DisplayServer.get_name()=="headless":
		printerr("A live render server is required")
		quit(2)
		return
	var dest=ProjectSettings.globalize_path("user://Inspection/")
	DirAccess.make_dir_recursive_absolute(dest)
	book=Book.new()
	view=SubViewport.new()
	view.size=SIZE
	view.disable_3d=true
	view.render_target_update_mode=SubViewport.UPDATE_DISABLED
	root.add_child(view)
	for page in ["Substances","Motions"]:
		var board=Board.new()
		board.material_page=page=="Substances"
		board.profiles=book.media
		view.add_child(board)
		if board.material_page:
			for d in 4:
				place(board,149+d*320,334,304,d,"idle",.12)
				place(board,154+d*320,560,160,d,"idle",.12)
		else:
			for i in 8:
				place(board,154+i%4*320,306+floori(i/4.)*317,267,0,KEY[i],TIMES[i])
		view.render_target_update_mode=SubViewport.UPDATE_ONCE
		await RenderingServer.frame_post_draw
		var shot=view.get_texture().get_image()
		if not board.ok or shot.get_size()!=SIZE or shot.save_jpg(dest+page+".jpg",.965)!=OK:
			failed+=1
		board.free()
	book.close()
	failed+=book.failed
	print("31-SAMPLES  ",failed," errors  ",dest)
	quit(0 if failed==0 else 3)

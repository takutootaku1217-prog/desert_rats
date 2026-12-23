extends SceneTree
## Optical checks, not timing measurements. Render the body, then just its eyes.
## The sampled animation and the flow have different clocks. Keep the sampled
## phase exactly fixed and advance only the global phase by whole clips.
const Atlas=preload("res://Code/Library.gd")
const Player=preload("res://Code/Player.gd")
const Body=preload("res://Code/Vapour.gd")
const SIDE=240
const COLUMNS=8
const N=COLUMNS*3
const PHASES=[.15625,.40625,.65625,.90625]
const D=5
const OPTIONS={"grid":false,"match":true,"shadow":false,"particles":false,
		"eyes":true,"crowd":1,"medium":0}
var atlas
var arena:SubViewport
var dest:String
var figures=[]
var report:FileAccess
var errors:=0
var pair_count:=0
const NIGHT=Color("28172c")
const GOLD=Color("ffca70")
const IVORY=Color("ffecd0")
const TINT=Color("9ee6e0")
const PINK=Color("ff9a99")
const COAL=Color("301831")
const PAGE=Color("fae9cb")
const RUST=Color("91412e")

class Legend extends Node2D:
	const FACE=preload("res://Art/Sans.otf")
	const MIN=preload("res://Art/Serif.otf")
	var ok:=true
	func write(s:String,x:int,y:int,size:int,c:Color,center:=false,serif:=false):
		var f:Font=MIN if serif else FACE
		for n in s.length():
			if not f.has_char(s.unicode_at(n)):
				ok=false
				print("Glyph ",s[n])
		var left=x
		if center:left-=roundi(f.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x*.5)
		draw_string(f,Vector2(left,y),s,HORIZONTAL_ALIGNMENT_LEFT,-1,size,c)
	func _draw():
		draw_rect(Rect2(0,0,1280,720),NIGHT)
		draw_circle(Vector2(46,39),22,GOLD)
		write("31",46,47,20,COAL,true,true)
		write("ケムリウロ",87,51,33,IVORY,false,true)
		draw_line(Vector2(274,22),Vector2(274,58),RUST,1.)
		write("同じ姿で煙は動くか",301,49,24,GOLD)
		write("ハコ舟     /     待機   + 2.56 s     /     南西",861,47,18,IVORY)
		draw_rect(Rect2(0,76,1280,2),GOLD)
		draw_rect(Rect2(0,78,712,589),PAGE)
		for i in 3:
			var y=124+181*i
			draw_line(Vector2(21,y),Vector2(688,y),Color("e4c7a4"),1.)
			draw_line(Vector2(735,y),Vector2(1259,y),Color("59304a"),1.)
			draw_rect(Rect2(25,y+51,38,31),COAL)
			write("ABC"[i],44,y+74,19,GOLD,true)
			write(["立体焼き出し","シェーダー","複合"][i],25,y+118,22,COAL,false,true)
		write("0.40 s",306,110,20,RUST,true)
		write("2.96 s",574,110,20,RUST,true)
		write("芯の色の違い",842,110,19,GOLD,true)
		write("輪郭の違い",1110,110,19,GOLD,true)
		write("目の位置は同じ     /     影と粒子を隠す",28,701,17,IVORY)
		draw_circle(Vector2(749,694),6,GOLD)
		write("色の違い",764,701,16,GOLD)
		draw_circle(Vector2(1000,694),6,PINK)
		write("濃く",1014,701,16,PINK)
		draw_circle(Vector2(1133,694),6,TINT)
		write("薄く",1148,701,16,TINT)

func _init():
	call_deferred("run")

func clock_for(tag:String,d:int,u:float,turn:int):
	var c=Player.new(atlas)
	c.seek(tag,u,d)
	c.global_time=(u+turn)*c.duration()
	c.puff_time=c.global_time
	return c

func draw_at(tag:String,size:int,u:float,turn:int,eyes:bool)->Image:
	for d in COLUMNS:
		var clock=clock_for(tag,d,u,turn)
		for k in 3:
			var animal=figures[k*COLUMNS+d]
			animal.get_parent().position=Vector2(SIDE*(d+.5),SIDE*(k+.5)+size*(Atlas.PIN.y-.5))
			animal.place(clock,k,d,float(size),OPTIONS,Body.EYES if eyes else Body.MOTION)
			if not animal.visible or animal.count!=0:errors+=1
	arena.render_target_update_mode=SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	var image=arena.get_texture().get_image()
	if image.get_format()!=Image.FORMAT_RGBA8:errors+=1
	return image

func slot(i:int)->Rect2i:
	return Rect2i(i%COLUMNS*SIDE,floori(i/float(COLUMNS))*SIDE,SIDE,SIDE)

func measure(x:PackedByteArray,y:PackedByteArray,eyes0:Image,eyes1:Image,id:int,size:int)->Array:
	var r=slot(id)
	var eye=eyes0.get_region(r).get_data()
	var same=eye==eyes1.get_region(r).get_data()
	var lit=eye.count(0)<eye.size()
	var sum_alpha:=0
	var diff:=0
	var inner:=0
	var rgb:=0
	var stride:=2 if size>=160 else 1
	for v in range(r.position.y,r.end.y,stride):
		var src=4*(v*COLUMNS*SIDE+r.position.x)
		for p in range(src,src+SIDE*4,stride*4):
			var aa=x[p+3]
			var ab=y[p+3]
			if aa+ab==0:continue
			sum_alpha+=maxi(aa,ab)
			diff+=absi(aa-ab)
			if mini(aa,ab)<245:continue
			inner+=1
			rgb+=absi(x[p]-y[p])+absi(x[p+1]-y[p+1])+absi(x[p+2]-y[p+2])
	if not same or inner==0 or sum_alpha==0:errors+=1
	if id<COLUMNS and (diff!=0 or rgb!=0):errors+=1
	if id>=COLUMNS and (diff==0 or rgb==0):errors+=1
	return [sum_alpha,diff,inner,rgb,int(lit),int(same)]

func inspect(tag:String,size:int):
	for u in PHASES:
		var body:PackedByteArray
		var eyes:Image
		for turn in 4:
			var next:Image=await draw_at(tag,size,u,turn,false)
			var next_body=next.get_data()
			var next_eyes:Image=await draw_at(tag,size,u,turn,true)
			if turn>0:
				for id in N:
					var values=[tag,size,"ABC"[floori(id/float(COLUMNS))],Atlas.CODES[id%COLUMNS],u,turn]
					values.append_array(measure(body,next_body,eyes,next_eyes,id,size))
					report.store_csv_line(PackedStringArray(values.map(func(v):return str(v))))
					pair_count+=1
			body=next_body
			eyes=next_eyes

# Gold: mean absolute RGB change in opaque points. Pink/cyan: signed alpha.
# Faint purple in both diagrams is a guide to the object's position.
func differences(parent:Node2D,k:int,a:Image,b:Image):
	var first=a.get_region(slot(k*COLUMNS+D)).get_data()
	var next=b.get_region(slot(k*COLUMNS+D)).get_data()
	var maps=[]
	for i in 2:
		var im=Image.create(SIDE,SIDE,false,Image.FORMAT_RGBA8)
		im.fill(Color.TRANSPARENT)
		maps.append(im)
	for v in SIDE:
		for u in SIDE:
			var p=4*(v*SIDE+u)
			var aa=first[p+3]
			var ab=next[p+3]
			if aa+ab==0:continue
			var common=Color(.34,.21,.40,maxi(aa,ab)*.002)
			var inner:=0.
			if mini(aa,ab)>=245:
				for channel in 3:inner+=absi(first[p+channel]-next[p+channel])/48.
			maps[0].set_pixel(u,v,common.lerp(GOLD,minf(1.,inner)))
			maps[1].set_pixel(u,v,common.lerp(PINK if ab>aa else TINT,minf(1.,absi(ab-aa)/68.)))
	for i in 2:
		var ink=Sprite2D.new()
		ink.texture=ImageTexture.create_from_image(maps[i])
		ink.position=Vector2(842.+268*i,218.+k*181)
		parent.add_child(ink)

func specimen():
	var a:Image=await draw_at("idle",224,PHASES[0],0,false)
	var b:Image=await draw_at("idle",224,PHASES[0],1,false)
	for figure in figures:figure.get_parent().free()
	figures.clear()
	arena.size=Vector2i(1280,720)
	arena.transparent_bg=false
	var board=Legend.new()
	arena.add_child(board)
	for k in 3:
		differences(board,k,a,b)
		for t in 2:
			var fig=Body.new(atlas)
			board.add_child(fig)
			fig.position=Vector2(306+268*t,218.+181*k+224*(Atlas.PIN.y-.5))
			fig.place(clock_for("idle",D,PHASES[0],t),k,D,224.,OPTIONS)
	arena.render_target_update_mode=SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	if not board.ok or arena.get_texture().get_image().save_jpg(dest+"Loops.jpg",.977)!=OK:errors+=1
	board.free()

func run():
	if DisplayServer.get_name()=="headless":
		printerr("Use a real display surface for this check.")
		quit(2)
		return
	Engine.max_fps=0
	dest=ProjectSettings.globalize_path("user://Inspection/")
	DirAccess.make_dir_recursive_absolute(dest)
	atlas=Atlas.new()
	arena=SubViewport.new()
	arena.disable_3d=true
	arena.transparent_bg=true
	arena.render_target_update_mode=SubViewport.UPDATE_DISABLED
	arena.size=Vector2i(COLUMNS*SIDE,3*SIDE)
	root.add_child(arena)
	for id in N:
		var anchor=Node2D.new()
		var shape=Body.new(atlas)
		arena.add_child(anchor)
		anchor.add_child(shape)
		figures.append(shape)
	report=FileAccess.open(dest+"loops.csv",FileAccess.WRITE)
	if not report:
		quit(3)
		return
	report.store_line("clip,edge,mode,heading,phase,end_cycle,union_alpha,abs_alpha,inner_pixels,abs_rgb,lit,eyes_equal")
	for tag in ["idle","move"]:
		for size in [160,80]:
			await inspect(tag,size)
			print("LOOPS ",tag," ",size," px ",pair_count," pairs ",errors," errors")
	report.close()
	await specimen()
	atlas.close()
	errors+=atlas.failed
	print("LOOPS END ",pair_count," pairs  ",errors," errors  ",dest)
	quit(0 if errors==0 and pair_count==1152 else 4)

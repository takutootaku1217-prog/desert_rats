extends SceneTree
## Read only. A 1:1 print proof of the four unscaled native sheets.
const Standard=preload("res://dunes/Wild/pages.gd")
const Wolf=preload("res://dunes/aogami/book.gd")
const Folio=preload("res://dunes/aogami/folio.gd")
var f=Folio.new()
var old=Standard.new()
var wolf=Wolf.new()
var layers=[]
var view=SubViewport.new()
const KEYS=["01","02","11","23"]
const LABELS=["ザグラ","ハネリ","トゲラ","アオガミオオカミ"]
const BG=Color("fbebce")

func _initialize():
	go.call_deferred()
func paper():
	var c=layers[0]
	c.draw_rect(Rect2(0,0,1584,886),BG)
	c.draw_rect(Rect2(0,0,1584,87),f.DEEP)
	f.font(c,"ハコ舟　 生物図鑑",35,56,32,f.CREAM,true)
	f.font(c,"8 方向　／　等倍 1×",1258,55,25,f.GOLD)
	f.font(c,"方位",83,133,21,f.BLUE)
	for i in 8:
		var x=290+i*172
		f.font(c,Wolf.SIGN[i]+" "+Wolf.JP[i]+"  "+Wolf.CODE[i],x,134,19,f.FG,false,true)
		c.draw_line(Vector2(x-86,97),Vector2(x-86,859),f.SUNK)
	for j in 4:
		var y=158+j*176
		if j==3:c.draw_rect(Rect2(0,y,1584,176),Color("d6e3c8"))
		c.draw_line(Vector2(24,y),Vector2(1560,y),f.STROKE)
		f.box(c,Rect2(32,y+50,51,30),f.TURQ if j==3 else Color("754932"),Color.TRANSPARENT,10)
		f.font(c,KEYS[j],57,y+72,20,f.CREAM,true,true)
		f.font(c,LABELS[j],31,y+112,20 if j==3 else 24,f.FG,true)
	c.draw_rect(Rect2(0,878,1584,8),f.DEEP)
func actors(sun):
	var c=layers[1 if sun else 2]
	for row in 4:
		var catalog=wolf if row==3 else old
		var i=row if row<3 else 0
		for d in 8:
			var a={"i":i,"d":d,"m":0,"n":0,"p":Vector2(290+d*172,276+row*176),"width":catalog.data[i].tile}
			catalog.draw_actor(c,a,sun,false)

func go():
	view.size=Vector2i(1584,886)
	view.disable_3d=true
	view.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	for callback in [paper,actors.bind(true),actors.bind(false)]:
		var c=Node2D.new()
		view.add_child(c)
		layers.append(c)
		c.draw.connect(callback)
		c.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST if layers.size()==3 else CanvasItem.TEXTURE_FILTER_LINEAR
		c.queue_redraw()
	await process_frame
	await RenderingServer.frame_post_draw
	await process_frame
	await RenderingServer.frame_post_draw
	var img=view.get_texture().get_image()
	var ok=old.count==1560 and wolf.count==520 and old.loads==24 and wolf.loads==8
	if ok:ok=img.save_png(OS.get_cmdline_user_args()[0]+"/Comparison.png")==OK
	print("Native comparison ",ok," ",img.get_size())
	old.close()
	wolf.close()
	quit(0 if ok else 2)

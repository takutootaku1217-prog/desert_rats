extends Node2D
## 港の仲間帳 / isolated PC preview. Nothing is read from user://.
const Cast=preload("res://minamo_cast/cast.gd")
const Port=preload("res://minamo_cast/quay.gd")
const Studio=preload("res://minamo_cast/book/studio.gd")
const Sans=preload("res://minamo_cast/book/ui/Sans.otf")
const Serif=preload("res://minamo_cast/book/ui/Serif.otf")
const Quay=preload("res://assets/canal/quay.webp")
const Mill=preload("res://assets/canal/mill.png")
const Pier=preload("res://assets/canal/pier.png")
const INK=Color("243335")
const DARK=Color("132e33")
const TEAL=Color("1d5052")
const PAPER=Color("fff3d6")
const PARCH=Color("edd6ad")
const HONEY=Color("faca77")
const BRASS=Color("bf914b")
const MUTE=Color("7c654e")
const RUST=Color("9d492b")
const MINT=Color("a2dac3")
const SEAL=[Color("27645c"),Color("a13f43"),Color("9e532e"),Color("805528"),Color("507144")]
const AXIS=["↑","↗","→","↘","↓","↙","←","↖"]
const TABS=["仲間帳","８方向","見くらべ","港の風景"]
const PACE=[1.,.50,.25]
const COMMANDS=["立ち姿","移動","仕事","採掘"]
const CENTERS=[148.,394.,640.,886.,1132.]
var port=Port.new()
var cast=port.painter
var studio=Studio.new()
var hot:Array=[]
var docked:=false
var tab:=0
var actor:=0
var angle:=36.
var anim:=0
var clock:=0.
var pause:=false
var shade:=true
var spin:=false
var rate:=0
var overlay:=true
var drag:=false
var origin:=0.
var old_angle:=0.
var hover:=""
var inks:=Node2D.new()

func _ready():
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	inks.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(inks)
	inks.draw.connect(_inking)
	if not docked:DisplayServer.window_set_title("ハコ舟　港の仲間帳")
	queue_redraw()

func _exit_tree():
	studio.release()

func _process(dt:float):
	if not pause and not drag:
		var delta:=minf(dt,.15)*float(PACE[rate])
		clock+=delta
		if tab==2 and spin and anim==0:angle=fposmod(angle+delta*13.,96.)
		queue_redraw()

func _facing()->int:return posmod(roundi(angle/12.),8)
func _clip(k:int)->int:return 0 if anim==3 and k!=0 else anim
func _phase(k:int)->float:return fposmod(clock/Cast.duration(k,_clip(k)),1.)
func _act(m:int):
	if m==3:actor=0
	anim=m
	clock=0.
	spin=false
	angle=12.*_facing()

func _tab(idx:int):
	tab=idx
	Input.set_default_cursor_shape(Input.CURSOR_ARROW)
	drag=false
	overlay=true
	hover=""
	if tab!=2:spin=false
	if tab==0:anim=0
	if tab==3:clock=0.
	if tab==1:angle=12.*_facing()

func _choose(k:int):
	actor=clampi(k,0,4)
	if actor!=0 and anim==3:_act(0)
	_tab(2)

func _go(id:String):
	var number:=int(id.get_slice("/",1))
	match id.get_slice("/",0):
		"tab":_tab(number)
		"cast":_choose(number)
		"view":
			angle=12.*(number%8)
			spin=false
			_choose(number/8)
		"d":
			spin=false
			angle=posmod(number,8)*12.
		"act":_act(number)
		"pause":pause=not pause
		"speed":rate=(rate+1)%3
		"shadow":shade=not shade
		"hud":overlay=not overlay
		"spin":
			if tab!=2:_choose(actor)
			if anim!=0:_act(0)
			spin=not spin
			if spin:pause=false
		"step":
			spin=false
			pause=true
			if anim==0:angle=fposmod(angle+number,96.)
			else:
				var n:int=24 if anim==3 else Cast.COUNTS[anim]
				clock=(floori(_phase(actor)*n+.0001)+number+.00001)/n*Cast.duration(actor,anim)
		"hit":
			_act(3)
			clock=Cast.HIT
			pause=true
	queue_redraw()

func _pick(at:Vector2)->String:
	for i in range(hot.size()-1,-1,-1):
		if hot[i][0].has_point(at):return hot[i][1]
	return ""

func _unhandled_input(event:InputEvent):
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_F,KEY_G,KEY_Z,KEY_V:
				_tab([KEY_F,KEY_G,KEY_Z,KEY_V].find(event.keycode))
			KEY_1,KEY_2,KEY_3,KEY_4,KEY_5:_choose(int(event.keycode-KEY_1))
			KEY_Q,KEY_W,KEY_E,KEY_D:
				if tab in [0,3]:_tab(1)
				_act([KEY_Q,KEY_W,KEY_E,KEY_D].find(event.keycode))
			KEY_SPACE:_go("pause")
			KEY_S:_go("shadow")
			KEY_T:_go("speed")
			KEY_R:_go("spin")
			KEY_H:
				if tab==3:_go("hud")
			KEY_LEFT,KEY_RIGHT:
				if tab!=2:_choose(actor)
				_go("d/"+str(_facing()+(1 if event.keycode==KEY_RIGHT else -1)))
			KEY_UP,KEY_DOWN:_choose(posmod(actor+(1 if event.keycode==KEY_DOWN else -1),5))
			KEY_COMMA,KEY_PERIOD:
				if tab!=2:_choose(actor)
				_go("step/"+str(1 if event.keycode==KEY_PERIOD else -1))
			KEY_ESCAPE:
				if not overlay:overlay=true
				else:_tab(0)
			KEY_X:
				_choose(0)
				_go("hit")
		queue_redraw()
	elif event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
		if event.pressed:
			var key:=_pick(event.position)
			if key=="drag":
				drag=true
				origin=event.position.x
				old_angle=angle
				spin=false
				_act(0)
				angle=old_angle
			elif key!="":_go(key)
			elif tab==3 and not overlay:overlay=true
		else:drag=false
		queue_redraw()
	elif event is InputEventMouseMotion:
		if drag:
			angle=fposmod(old_angle+(event.position.x-origin)*.22,96.)
			queue_redraw()
		var key:=_pick(event.position)
		if hover!=key:
			hover=key
			Input.set_default_cursor_shape(Input.CURSOR_POINTING_HAND if key!="" else Input.CURSOR_ARROW)
			queue_redraw()

func box(r:Rect2,c:Color,radius:=0,border:=Color.TRANSPARENT,bw:=1):
	if radius==0 and border.a<=0:
		draw_rect(r,c)
		return
	var panel:=StyleBoxFlat.new()
	panel.bg_color=c
	panel.set_corner_radius_all(radius)
	if border.a>0:
		panel.border_color=border
		panel.set_border_width_all(bw)
	draw_style_box(panel,r)

func say(s:String,x:float,y:float,size:int,c:Color=INK,title:=false,align:=0):
	var font:Font=Serif if title else Sans
	var extent:=font.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,size)
	var start:=Vector2(x-extent.x*(align+1)*.5,y+(font.get_ascent(size)-font.get_descent(size))*.5)
	draw_string(font,start.round(),s,HORIZONTAL_ALIGNMENT_LEFT,-1,size,c)

func diamond(pos:Vector2,sz:float,col:Color):
	draw_colored_polygon(PackedVector2Array([pos-Vector2(sz,0),pos-Vector2(0,sz),pos+Vector2(sz,0),pos+Vector2(0,sz)]),col)

func divider(x:float,end:float,y:float,c:Color):
	if end<=x:return
	var mid:=(x+end)*.5
	draw_line(Vector2(x,y),Vector2(mid-8,y),c,1.)
	diamond(Vector2(mid,y),4,c)
	draw_line(Vector2(mid+8,y),Vector2(end,y),c,1.)

func button(id:String,label:String,r:Rect2,on:=false,bright:=false,sz:=17):
	var h:=hover==id
	var bg:=HONEY if on else (Color("fff7df") if bright else Color("21464a"))
	if h:bg=bg.lightened(.10 if on or bright else .16)
	var outline:=Color("ffe5a2") if on or h else (Color("ba976d") if bright else Color("547071"))
	box(r,bg,7,outline,2 if h else 1)
	var center:=r.get_center()
	say(label,center.x,center.y-1,sz,INK if on or bright else PAPER)
	hot.append([r,id])

func stamp(pos:Vector2,sz:float):
	draw_arc(pos,sz,.0,TAU,64,HONEY,1.6,true)
	draw_arc(pos,sz*.76,.0,TAU,48,BRASS,1.,true)
	for i in 8:
		var dir:=Vector2.RIGHT.rotated(i*TAU/8.)
		draw_line(pos+dir*sz*.84,pos+dir*sz*1.14,HONEY,1.45,true)
	var v:=Vector2(.36,-.93)
	var w:=v.orthogonal()
	draw_colored_polygon(PackedVector2Array([pos+v*sz*.87,pos-w*sz*.24,pos+w*sz*.24]),PAPER)
	draw_colored_polygon(PackedVector2Array([pos-v*sz*.87,pos-w*sz*.24,pos+w*sz*.24]),BRASS)
	draw_circle(pos,sz*.11,DARK)

func header():
	box(Rect2(0,0,1280,72),DARK)
	box(Rect2(0,69,1280,3),BRASS)
	stamp(Vector2(43,35),21.)
	say("ハコ舟",80,34,29,PAPER,true,-1)
	draw_line(Vector2(183,17),Vector2(183,54),Color("9f8155"),1.)
	say("港の仲間帳",201,34,23,HONEY,true,-1)
	if docked:button("close","街へ戻る  Esc",Rect2(329,13,153,43),false,false,16)
	for i in 4:
		var x:=494.+i*191.
		var r:=Rect2(x,11,179,47)
		if i==tab:box(r,HONEY,7,Color("ffe1a5"))
		elif hover=="tab/"+str(i):box(r,TEAL,7)
		box(Rect2(x+12,22,27,26),Color("c78f44") if i==tab else Color("29494b"),4)
		say(["F","G","Z","V"][i],x+25,34,15,INK if i==tab else MINT)
		say(TABS[i],x+104,33,20,DARK if i==tab else PAPER)
		hot.append([r,"tab/"+str(i)])

func footer():
	box(Rect2(0,646,1280,74),DARK)
	box(Rect2(0,646,1280,2),BRASS)
	button("pause","Space   "+("再生" if pause else "一時停止"),Rect2(24,660,175,46),pause)
	button("speed","T    "+["等速","1/2 速","1/4 速"][rate],Rect2(211,660,115,46),rate!=0)
	button("shadow","S    影 "+("あり" if shade else "なし"),Rect2(338,660,126,46),shade)
	if tab==0:
		say("気になる仲間を選ぶと、ぐるっと回して見られます。",500,682,17,PAPER,false,-1)
		button("tab/1","８方向を見る   →",Rect2(1045,660,211,46),true)
	elif tab in [1,2]:
		for i in 4:
			var mylabel:String=COMMANDS[i] if i!=2 or tab==1 else Cast.JOB[actor]
			if i==3:mylabel="黄色目の採掘"
			button("act/"+str(i),["Q","W","E","D"][i]+"   "+mylabel,Rect2(518+i*173,660,160 if i<3 else 219,46),anim==i)
	else:
		say("はじまりの街    /    石畳の上の５人",503,682,18,PAPER,false,-1)
		button("hud","H   表示を隠す",Rect2(1058,660,198,46))


func roll():
	# One uninterrupted view of the original waterfront below the five portraits.
	draw_texture_rect(Quay,Rect2(0,-4,1280,720),false)
	box(Rect2(0,71,1280,341),PAPER)
	box(Rect2(0,410,1280,4),BRASS)
	for i in 5:
		var x:float=CENTERS[i]
		var cell:=Rect2(x-119,78,238,326)
		var id:="cast/"+str(i)
		var selected:=hover==id
		if selected:box(cell,Color("f4e1b9"),14,Color("ce984e"))
		if i!=0:
			draw_line(Vector2(x-123,118),Vector2(x-123,380),PARCH,1.)
			diamond(Vector2(x-123,246),3.5,BRASS)
		draw_arc(Vector2(x,208),102,PI*1.04,PI*1.96,56,Color("daba83"),1.25,true)
		draw_arc(Vector2(x,208),97,PI*1.2,PI*1.8,56,Color("e5c994"),1.1,true)
		draw_circle(Vector2(x,208),91,Color("f1deb5"))
		draw_circle(Vector2(x,208),86,Color("f8e8c7"))
		box(Rect2(x-24,90,48,25),SEAL[i],13)
		say("0"+str(i+1),x,101,15,PAPER)
		var dim:float=[306.,299.,309.,281.,270.][i]
		var y:float=317.-dim*([.769,.767,.778,.862,.868][i]-.5)
		studio.portrait(self,cast,i,Vector2(x,y),dim,shade)
		divider(x-90,x+90,327,Color("b9975e"))
		say(Cast.NAMES[i],x,351,25 if i<3 else 23,INK,true)
		say(Cast.ROLES[i],x,384,16,SEAL[i])
		hot.append([cell,id])
		var mid:=Vector2(x,[533.,554.,577.,597.,620.][i])
		var phase:=fposmod(clock/Cast.duration(i,2),1.)
		cast.draw_at(self,i,mid,3 if i<3 else 5,2,phase,1.,shade)
		hot.append([Rect2(mid-Vector2(68,100),Vector2(136,124)),id])
	box(Rect2(1045,428,211,37),Color("102a2cec"),7,Color("cca667"))
	say("街での仕事　 /　 等倍",1150,445,16,PAPER)

func matrix():
	box(Rect2(0,72,1280,575),PAPER)
	box(Rect2(0,72,1280,46),Color("eddbb9"))
	say("仕事" if anim==2 else ("採掘・立ち姿" if anim==3 else COMMANDS[anim]),94,93,18,TEAL,true)
	for dir in 8:
		var cx:=197+dir*134+67
		say(AXIS[dir]+"  "+Cast.DIRS[dir],cx,93,19,INK,true)
		draw_line(Vector2(cx-67,74),Vector2(cx-67,646),Color("cfb88b"))
	for k in 5:
		var top:=118.+k*105.6
		var clip:=_clip(k)
		if k%2==1:box(Rect2(0,top,1280,105.6),Color("ecd5a632"))
		draw_line(Vector2(0,top),Vector2(1280,top),Color("d5bd90"))
		say(Cast.NAMES[k],95,top+39,21 if k<3 else 19,SEAL[k],true)
		say(Cast.JOB[k] if clip==2 else COMMANDS[clip],95,top+70,15,MUTE)
		hot.append([Rect2(0,top,192,105),"cast/"+str(k)])
		for d in 8:
			var id:="view/"+str(8*k+d)
			var r:=Rect2(197+d*134,top,134,105)
			if hover==id:box(r.grow(-2),Color("f5d397"),8,BRASS,2)
			var scale0:float=.85 if clip==3 else (.89 if k>2 else .96)
			var y:float=top+([78.,79.,77.,73.,70.][k] if clip!=3 else 73.)
			cast.draw_at(self,k,Vector2(r.get_center().x,y),d,clip,_phase(k),scale0,shade)
			hot.append([r,id])

func detail():
	box(Rect2(0,72,1280,575),PAPER)
	for i in 5:
		button("cast/"+str(i),Cast.NAMES[i],Rect2(25+i*248,87,237,43),actor==i,true,19)
	var d:=_facing()
	var frac:=_phase(actor)
	var compare:=actor==0
	var k:=actor
	var motion:String=Cast.JOB[k] if anim==2 else COMMANDS[anim]
	var x:=281.
	var shadow_bg:=Color("efdeb9")
	box(Rect2(26,145,514,420),shadow_bg,16,Color("cab185"))
	hot.append([Rect2(26,145,514,420),"drag"])
	say(Cast.NAMES[k]+"　/　"+motion,48,174,21,DARK,true,-1)
	say(Cast.DIRS[d]+"  "+AXIS[d],513,174,18,TEAL,false,1)
	var feet:=Vector2(x,[437.,433.,428.,401.,402.][k])
	var size0:float=[424.,410.,405.,369.,364.][k]
	if anim==3:
		size0=337.
		feet.y=404.
	var hd:bool=studio.preview(self,cast,k,feet,size0,angle,anim,frac,shade)
	say(("全周  %02d / 96"%[posmod(roundi(angle),96)+1] if anim==0 else ("高精細" if hd else "街用の拡大"))+"    ・    左右にドラッグで回転",281,483,15,MUTE)
	button("d/"+str(d+7),"←",Rect2(43,510,64,41),false,true,23)
	button("step/-1","１コマ前",Rect2(115,510,96,41),false,true,15)
	button("spin","回転を止める" if spin else "自動回転",Rect2(219,510,131,41),spin,true,16)
	button("step/1","１コマ先",Rect2(358,510,96,41),false,true,15)
	button("d/"+str(d+1),"→",Rect2(462,510,61,41),false,true,23)
	var right:=904.
	say(Cast.ROLES[k],568,172,21,TEAL,true,-1)
	if compare:button("hit","X   採掘の当たり",Rect2(1067,149,186,43),anim==3 and pause and absf(frac-Cast.HIT)<.001,true,16)
	else:say("固有動作　"+Cast.JOB[k],1243,173,18,SEAL[k],false,1)
	divider(562,1248,201,BRASS)
	draw_line(Vector2(right,221),Vector2(right,464),PARCH,1.5)
	say("採掘の原画" if anim==3 and compare else (("歩きの原画" if anim==1 else "原画の立ち姿") if compare else "高精細の立ち姿"),732,230,18,MUTE,true)
	say("街用の絵　２倍",1077,230,18,MUTE,true)
	if not compare:
		studio.preview(self,cast,k,Vector2(733,409 if k<3 else 380),259. if k<3 else 232.,d*12.,0,0,shade)

	if anim==3:
		say("原画  %02d / 24"%(clampi(floori(frac*24.),0,23)+1),735,469,15,MUTE)
		say("立体版  %02d / 32"%(Cast.frame_for(anim,frac)+1),1074,469,15,MUTE)
		say("採掘の当たり　14 / 24 秒　　原画と立体版で同じ時刻に接地",right,520,17,RUST)
	else:
		say("街用の８方向",574,517,16,TEAL,false,-1)
		for i in 8:
			cast.draw_at(self,k,Vector2(743+i*66,529),i,anim,frac,.60,shade)
		if compare and anim==2:say("原画は静止見本です",732,461,14,MUTE)
	for i in 8:
		button("d/"+str(i),AXIS[i]+"   "+Cast.DIRS[i],Rect2(26+155*i,582,143,48),d==i,true,19)

func scenery():
	draw_texture_rect(Quay,Rect2(0,0,1280,720),false)
	# Matching mill and axle from the waterfront art.
	var frame:=floori(clock*16.)%24
	var src:=Rect2((frame%6)*244,(frame/6)*276,244,276)
	draw_texture_rect_region(Mill,Rect2(598,134,244,276),src,Color(.1,.06,.04,.55))
	draw_texture_rect_region(Mill,Rect2(593,128,244,276),src)
	draw_line(Vector2(739,270),Vector2(782,280),Color("362428"),24)
	draw_line(Vector2(739,270),Vector2(782,280),Color("a86f39"),17)
	draw_line(Vector2(740,264),Vector2(781,274),Color("ffe08a"),3)
	draw_texture(Pier,Vector2(719,248))
	port.show_shadows=shade
	port.show(self,clock)
	for sample in port.marks:
		var at:Vector2=sample[1]
		hot.append([Rect2(at-Vector2(33,69),Vector2(66,84)),"cast/"+str(sample[0])])

func _inking():
	if tab!=2:return
	if actor==0:studio.yellow_ink(inks,cast,Vector2(733,419),3.33,_facing(),anim,clock if anim==0 else _phase(0),shade)
	cast.draw_at(inks,actor,Vector2(1075,412 if actor<3 and anim!=3 else 395),_facing(),anim,_phase(actor),2.,shade)

func _draw():
	inks.queue_redraw()
	hot.clear()
	match tab:
		0:roll()
		1:matrix()
		2:detail()
		3:scenery()
	if tab!=3 or overlay:
		header()
		footer()

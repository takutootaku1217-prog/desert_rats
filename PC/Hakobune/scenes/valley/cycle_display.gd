extends RefCounted
## Status in screen space; the hazard marks below are in terrain coordinates.
const BAR := Rect2(350,83,324,33)
const FILTER := Rect2(969,164,283,48)
const BLUE:=Color("85e5f2")
const AMBER:=Color("ffbc62")
var flashes:=[]
var dock_until:=0.0
var docked_items:={}

func spark(s,tier:int) -> void:
	flashes.append([s,tier])

func docked(g,item:int,n:int) -> void:
	if g.clock>dock_until-.8: docked_items.clear()
	docked_items[item]=docked_items.get(item,0)+n
	dock_until=g.clock+1.75

func paint(g,c) -> void:
	var t:float=g.clock
	for row in flashes.duplicate():
		var s=row[0]
		var k:float=s.hit_age/.35
		if k>1:
			flashes.erase(row)
			continue
		var hue:Color=[Color.WHITE,g.hud.CREAM,AMBER,BLUE][row[1]]
		hue.a=1.0-k
		for i in 3+row[1]*2:
			var off:Vector2=Vector2.from_angle(-.13-i*2.9/(2+row[1]*2))*(10+row[1]*7)
			var p:Vector2=s.pos+Vector2(0,-17+9*k*k)+off*(.5+k)
			g.draw_line(p.round(),(p+off*.26).round(),hue,3)
	for s in c.fractured:
		var time:float=t-c.fractured[s]
		var warn:bool=time<c.WARN
		g.draw_arc(s.pos,36,-PI,PI,24,AMBER if warn else Color("fff3cfba"),2)
		for n in 16:
			var u:=fmod(time+n*.71,1.1)
			var p:Vector2=s.pos+Vector2(38*cos(n*19.0+u*.41),-44*u+7*sin(n))
			g.draw_rect(Rect2(p.round(),Vector2(3,4) if warn else Vector2(8,7)),Color("ffda75") if warn else Color("ebc793ab"))
	if g.wind:
		var post:=Vector2(494,375)
		g.draw_line(post,post-Vector2(0,36),Color("654236"),4)
		var flap:=post-Vector2(0,35)
		for i in 6:
			var d:=float(i)/6
			var o:=Vector2(5*i,(1 if c.gust else 16)*d+2*sin(t*6-i))
			g.draw_rect(Rect2((flap+o).round(),Vector2(5,10-4*d)),Color("ff7843") if i%2 else Color("ffffdd"))
		if c.alert or c.gust:
			for n in 22:
				var p:=Vector2(478+fmod(t*(150 if c.gust else 60)+n*79,256),122+(n*73)%300)
				g.draw_line(p,p+Vector2(30 if c.gust else 13,-7),Color("fffde3c9") if c.gust else AMBER,2)
	elif g.grove and (c.gust or c.alert):
		for s in g.resources:
			if s.art not in ["bower","fruit"] or not c.WOODS.has_point(s.pos): continue
			for i in 15:
				var p:Vector2=s.pos+Vector2(sin(i*29+t)*48,8-fmod(t*19+i*23,66))
				g.draw_rect(Rect2(p.round(),Vector2(4,4)),Color("dbf678df") if c.gust else AMBER)
	elif g.tidal and (c.gust or c.alert):
		for s in g.resources:
			if s.art=="rush" and s.pos==c.SHALLOWS:
				for i in 3:
					g.draw_arc(s.pos,21+fmod(i*6+t*9,17),0,PI,18,BLUE if c.gust else AMBER,2)
				break

func shown(h) -> bool:
	var f=h.game
	return not (f.returning or h.planning or h.bag_open() or h.choosing_site or f.encounter.menu or f.encounter.selected)

func over(h,p:Vector2) -> bool:
	return shown(h) and (BAR.has_point(p) or (h.game.grove and not h.game.veil and FILTER.has_point(p)))

func forecast(f,c) -> String:
	var text:=""
	if f.wind:
		text="強風　北・細坂で荷が重い" if c.gust else "風が弱い　次の強風まで"
		if c.alert: text="強風注意　北の橋と細坂"
		if f.paths.bridged: text="強風　南の渡し板は風裏" if c.gust else "南は風裏　次の強風まで"
	elif f.tidal:
		text="満潮　浅浜の株・砂州は潮待ち" if c.gust else "干潮　浅浜と砂州が開く"
		if c.cart_waiting: text="潮待ち　荷車は自動で再開"
		elif c.alert: text="満潮注意　南の砂州"
		elif f.paths.bridged and c.gust: text="満潮　荷車は浮桟橋で通行可"
	elif f.grove:
		if f.veil: return "面布を装着　胞子を防ぐ・谷でも有効"
		text="胞子　奥の赤実は自動で待機" if c.gust else "林縁は安全　胞子が舞うまで"
	else:
		if not c.stopped.is_empty(): return "粉じん　晴れたら自動で再開"
		if c.fractured.size() and not f.veil:
			var s=c.fractured.keys()[0]
			var a:float=f.clock-c.fractured[s]
			return "粉じん注意　作業を一時中断します" if a<c.WARN else "粉じん　晴れたら自動で再開"
		if c.last_hit: return c.last_hit+("　面布あり" if f.veil else "")
		if f.tip: return "澄晶刃　鉄製ピッケルで最短2打"
		if f.iron_pick(f.worker) or f.iron_pick(f.encounter.job): return "鉄製ピッケル　南東の硬い露頭へ"
		return "鉄の岩は4打　鉄製ピッケルで3打に"
	return text+"　%d秒"%ceili(c.remaining)

func display(h,c) -> void:
	if not shown(h): return
	var f=h.game
	var tint:Color=h.MINT
	if c.alert or c.gust or c.fractured.size(): tint=AMBER
	if (f.grove or not (f.wind or f.tidal)) and f.veil: tint=BLUE
	h._panel(BAR,h.INK,tint)
	if (f.wind or f.grove or f.tidal) and not (f.grove and f.veil):
		var period:float=(4.0 if c.gust else 5.0) if f.tidal else (c.STORM if c.gust else c.CYCLE-c.STORM)
		h.draw_rect(Rect2(362,111,roundf(296*c.remaining/period),2),tint)
	h._text(Vector2(363,105),forecast(f,c),15,tint)
	h._text(Vector2(651,105),"›",18,h.CREAM)
	if f.grove and not f.veil:
		var ready:bool=c.can_make()
		var hot:=FILTER.has_point(h.get_global_mouse_position())
		var gem:int=f.main.warehouse_discard_limit(f.GEM)
		var food:int=f.main.warehouse_discard_limit(f.FRUIT)
		var need:Dictionary=c.VEIL
		h._panel(FILTER,Color("20554b") if hot else h.INK,h.GOLD if ready else h.EDGE)
		h._text(Vector2(982,183),"面布　胞子と粉じんを防ぐ",15,h.CREAM)
		var cost:="澄晶%d/%d　食料%d/%d"%[gem,need[f.GEM],food,need[f.FRUIT]]
		if ready:
			h._button(Rect2(1174,169,71,38),"作る",true)
		elif not f.creel:cost="先に加工場で棘よけ籠を編もう"
		elif gem<need[f.GEM]:cost="干潟で澄晶をあと%d個集めよう"%(need[f.GEM]-gem)
		elif food<need[f.FRUIT]:cost="食料をあと%d個、舟に届けよう"%(need[f.FRUIT]-food)
		h._text(Vector2(982,203),cost,15,h.GOLD)
	for j in [f.worker,f.encounter.job]:
		var tag:String=c.stopped.get(j,"")
		if c.cart_waiting and f.relay.cart==j: tag="荷車・潮待ち"
		if not tag or f.busy(j): continue
		var foot:Vector2=f.to_global(j.actor)
		if foot.x<72 or foot.x>1208 or foot.y<216 or foot.y>619: continue
		var box:=Rect2(foot+Vector2(-54,-85),Vector2(108,25))
		if j.held or f.bag_for(j).total():
			var cargo:Rect2=h._cargo_label(foot)
			if cargo.has_area() and box.intersects(cargo):
				box.position.y=cargo.position.y-28
		if box.position.y<122 or (f.grove and f.creel and foot.x>548 and foot.x<678 and foot.y<287):
			box.position.y=foot.y+21
		h._panel(box,h.INK,AMBER)
		h._text(box.position+Vector2(10,18),tag,14,AMBER)
	if dock_until>f.clock and not docked_items.is_empty():
		var label:="舟に届いた"
		for k in docked_items: label+=" "+f.item_name(k)+"+"+str(docked_items[k])
		var width:float=h.FONT.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,15).x+20
		var p:=Vector2(24,438+roundf(7*(dock_until-f.clock)))
		h._panel(Rect2(p,Vector2(width,27)),h.INK,h.MINT)
		h._text(p+Vector2(10,19),label,15,h.MINT)

func guide(h) -> void:
	var f=h.game
	var lines:Array
	if f.wind:
		lines=["風鳴りの段丘","北の橋は荷車、細坂は徒歩。","強風は荷を積んだ帰路に響く。","南に渡し板を架けると風裏へ。","段丘の鉄鉱石を3個届けると","鉄輪と干潟用の磯靴が作れる。"]
	elif f.tidal:
		lines=["白潮の干潟","干潮は5秒。満潮は4秒。","浅浜の潮麻と南を通る荷車は","潮が引くと自動で再開する。","澄晶2と潮麻1で刃を作ると","深層へ。余った澄晶は森へ。"]
	elif f.grove:
		lines=["巨樹の森床","舟側の木材と結び蔓を加工室へ。","籠があればうろの赤実を1人で","運べる。外周なら籠なしでも可。","干潟の澄晶と食料で面布を作ると","胞子と谷の粉じんを防げる。"]
	else:
		lines=["翡翠の谷","川の手前は木と石を集めよう。","鉄鉱石は精錬して作業台へ。","鉄製ピッケルで硬い岩を掘れる。","干潟の刃なら普通の鉄も2打。","粉じん対策は森の面布で。"]
	h._panel(Rect2(924,278,332,276),h.INK,h.EDGE)
	h._text(Vector2(944,310),lines[0],19,h.GOLD)
	for i in range(1,6):
		h._text(Vector2(944,323+25*i),lines[i],16,h.CREAM)
	h.draw_line(Vector2(944,462),Vector2(1234,462),h.EDGE,1)
	h._text(Vector2(944,485),"再生　今回 ＋%dか所"%f.growth.restored,16,h.MINT)
	h._text(Vector2(944,511),"別の土地で作業して届けると回復",15,h.CREAM)
	h._text(Vector2(944,534),"基本24秒・晶柱とうろ72秒",15,h.CREAM)

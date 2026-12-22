extends "res://minamo/ui/transfer.gd"
## Estimate with the live rules, but never write a change to the ledger.
## The original vehicle and each optional 3D component have the same origin.
var sample_parts={}
var sample_focus:="plate"
var sample_contact:Texture2D
const DEMO_ITEMS=["plate","turbo","winch","wheels"]
func audition():
	sample_parts=s.mods.duplicate()
	sample_focus=DEMO_ITEMS[clampi(sel,0,3)] if tab==0 else "plate"
	if tab==0:sample_parts[sample_focus]=true
	if sample_contact==null:sample_contact=load("res://minamo/terrace/assets/standing.webp")
func sample_values(chosen):
	var live=economy.state.duplicate(true)
	live.mods=chosen.duplicate()
	var values=economy.stats(live)
	var mass=0
	for k in DEMO_ITEMS:
		if chosen[k]:mass+=C.MODS[k].weight
	var pickup=0
	for k in values.cargo:pickup+=values.cargo[k]
	return [values.defense,values.speed,values.fuel_rate,mass,pickup]
func trial_button(k:String,n:int,r:Rect2):
	var flag=sample_parts[k]
	var hot=over("toggle:"+k)
	var face=SEA if flag else Color("efd7a1")
	var label=PEARL if flag else INK
	var edge=HONEY if flag else OCHRE
	pill(r,face,INK if flag else edge,1,7,2)
	pill(r.grow(-2),Color.TRANSPARENT,edge,1,6)
	if hot or sample_focus==k:pill(r.grow(-3),Color.TRANSPARENT,HONEY if flag else TEA,2,6)
	var y=r.get_center().y
	var x=r.position.x
	if not tall:tx(str(n),area(x+3,y-18,32,36),16,HONEY if flag else TEA)
	img("@"+C.MODS[k].icon,Vector2(x+54,y),38.)
	tx(C.MODS[k].name,area(x+87,y-19,r.size.x-198,38),22 if tall else 20,label,-1,BOOK)
	var dot_x=r.end.x-79
	dot(dot_x,y,11.,Color("ffc457") if flag else FAINT)
	dot(dot_x,y,9.,HONEY if flag else Color("ecd49d"))
	if flag:
		draw_polyline([Vector2(dot_x-5,y),Vector2(dot_x-1,y+4),Vector2(dot_x+5,y-5)],INK,2.4,true)
	tx("表示" if flag else "なし",area(dot_x+15,y-22,55,44),18,HONEY if flag else TEA)
	blip("toggle:"+k,r)
func trial_values(ref:Array,displayed:Array,x:float,y:float,w:float):
	var headings=["防御","最高速","燃料消費","部品重量","回収数"]
	for j in 5:
		var v=y+j*35.
		if j%2==0:pill(area(x,v,w,34),Color("ebcc94"),Color.TRANSPARENT,0,3)
		tx(headings[j],area(x+13,v,.32*w,34),18,INK,-1)
		var suffix="%" if j==2 else ""
		var a=Ledger.value(ref[j])+suffix
		var b=Ledger.value(displayed[j])+suffix
		var delta=signf(float(displayed[j])-float(ref[j]))
		var tone=PINE if delta*(1 if j in [0,1,4] else -1)>0 else ROUGE
		if delta==0:tone=TEA
		tx(a,area(x+.34*w,v,.245*w,34),18,TEA,1)
		tx("→",area(x+.6*w,v,.114*w,34),18,TEA)
		tx(b,area(x+.705*w,v,.18*w,34),19,tone,1)
		if delta!=0:tx("▲" if delta>0 else "▼",area(x+.891*w,v,.094*w,34),16,tone)
func try_out():
	slot()
	var sw=640 if tall else 1280
	var sh=1280 if tall else 720
	draw_rect(area(0,0,sw,sh),DEEP)
	pill(area(0,-5,sw,82),INLET,BRASS,2,0)
	img("garage",Vector2(43,38),43)
	tx("ハコ舟の改造見本",area(81,8,304,59),29,PEARL,-1,BOOK)
	button("back","整備に戻る",area(sw-193,12,174,53),"sea","",20)
	if not tall:tx("1 〜 4　部品を切り替え",area(618,9,399,54),18,FOAM,1)
	var imgw=612. if tall else 768.
	var px=14. if tall else 20.
	var photo=area(px,99,imgw,imgw*760./1120.)
	board(photo,Color("dfc891"),BRASS,11,true)
	for j in 15:
		var y=photo.position.y+photo.size.y*(j+1.)/16.
		draw_line(Vector2(px+8,y),Vector2(px+imgw-8,y),Color("8f673726"),.78)
	for j in 23:
		var x=px+imgw*(j+1.)/24.
		draw_line(Vector2(x,108),Vector2(x,photo.end.y-8),Color("8f673726"),.78)
	draw_texture_rect(sample_contact,photo,false)
	street.service.card(self,photo,sample_parts)
	var wide=(imgw-20.)/3.
	var by=photo.end.y+13.
	var flags=[sample_parts.values().count(true)==0,sample_parts==s.mods,sample_parts.values().count(true)==4]
	for i in 3:
		button("display:"+["base","current","full"][i],["改造なし","今の装備","全て装着"][i],area(px+i*(wide+10.),by,wide,61),"sea" if flags[i] else "dark","",22 if tall else 20)
	var cx=14. if tall else 806.
	var cy=611. if tall else 98.
	var width=612. if tall else 454.
	var gap=width-38.
	var sheet_=area(cx,cy,width,604.)
	paper(sheet_)
	tx("部品を組み合わせる",area(cx+20,cy+10,gap*.71,48),24,INK,-1,BOOK)
	tx("見本だけ",area(cx+gap*.71+20,cy+10,gap*.28,48),17,TEA,1)
	for i in 4:
		trial_button(DEMO_ITEMS[i],i+1,area(cx+19,cy+60+i*59,gap,52))
	var ty=cy+296
	tx("翡翠の谷での見込み",area(cx+23,ty,gap*.49,38),17,TEA,-1)
	tx("今",area(cx+19+.495*gap,ty,.093*gap,38),17,TEA,1)
	tx("見本",area(cx+19+.738*gap,ty,.147*gap,38),17,PINE,1)
	trial_values(sample_values(s.mods),sample_values(sample_parts),cx+19,ty+38,gap)
	tx("この画面では費用も素材も使いません",area(cx+20,cy+509,gap,31),17,TEA)
	button("orderpart",C.MODS[sample_focus].name+"の見積もりへ",area(cx+19,cy+540,gap,48),"gold","",20)
	if tall:tx("装着を決めるのは整備画面です",area(20,1216,600,56),20,PEARL)

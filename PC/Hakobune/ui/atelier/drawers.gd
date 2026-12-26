extends RefCounted
const I:=GameData.Item
const Compare=preload("res://ui/craftdesk/comparison.gd")

static func orders(b,d)->void:
	var g=d.game
	b.plate(Rect2(55,49,1170,622),b.PLATE,b.GOLD)
	b.icon(b.B.icon("request"),Rect2(78,79,30,30))
	b.ink("注文と自動補充",Rect2(116,65,525,56),26)
	b.button("back","戻る  Esc",Rect2(1068,70,128,46),"plain",18,"back")
	var pages:=ceili(d.jobs.size()/4.0)
	if pages>1:
		b.button("prev","‹",Rect2(815,70,55,46),"plain",24)
		b.ink("%d / %d"%[d.page+1,pages],Rect2(875,70,112,46),17,b.IVORY,true)
		b.button("next","›",Rect2(991,70,55,46),"plain",24)
	b.draw_line(Vector2(80,129),Vector2(1195,129),b.LINE)
	if d.jobs.is_empty():
		b.ink("現在の注文はありません",Rect2(120,195,1040,93),22,b.SUB,true)
		b.ink("製作画面で品物を選ぶと、ここで進み具合を確認できます",Rect2(120,276,1040,51),17,b.SUB,true)
	for i in 4:
		var index:int=d.page*4+i
		if index>=d.jobs.size():break
		var row:Dictionary=d.jobs[index]
		var k:String=row.key
		var y:=142+i*75
		b.plate(Rect2(80,y,1117,67),b.TILE,b.GOLD if d.job_focus==k else b.LINE)
		b.art(d.catalog.row(k),Rect2(94,y+10,44,44))
		b.ink(row.name,Rect2(150,y+3,240,32),18)
		b.ink("残り %d"%row.n,Rect2(150,y+33,202,28),16,b.SUB)
		var text:String=row.label+("　"+row.who if row.who else "")
		b.ink(text,Rect2(409,y+5,338,38),17,b.MINT if row.stage else b.GOLD)
		b.progress(Rect2(409,y+48,307,5),row.p)
		if row.waiting>0:
			b.button("first/"+k,"最優先",Rect2(761,y+11,127,44),"plain",17,"go")
			b.button(("resume/" if row.paused else "hold/")+k,"再開" if row.paused else "保留",Rect2(898,y+11,124,44),"sea" if row.paused else "plain",17)
		elif row.editable and row.stage==2:
			b.button("first/"+k,"最優先",Rect2(761,y+11,127,44),"plain",17,"go")
		if row.editable:
			b.button("cancel/"+k,"待ち分を取消" if row.stage>=3 else "取り消す",Rect2(1032,y+11,150,44),"red",16)
		else:b.ink("作業中",Rect2(1032,y+10,150,44),16,b.SUB,true)
	b.draw_line(Vector2(80,451),Vector2(1195,451),b.LINE)
	b.ink("自動補充",Rect2(80,457,138,43),21)
	var notice:String=d.message()
	b.ink(notice if notice else "目標数を下回ると、仲間が材料のある分を補充します。",Rect2(222,456,956,35),16,b.GOLD if notice else b.SUB)
	var x:=80
	for it in [I.FOOD,I.FUEL,I.REPAIR_KIT]:
		var cfg:Dictionary=g.refill_settings.get(it,{})
		var on:bool=cfg.get("enabled",false)
		var suffix:="/"+str(it)
		b.plate(Rect2(x,504,362,142),b.DEEP)
		b.icon(ItemDB.tex(it),Rect2(x+14,515,43,43))
		b.ink(ItemDB.name_of(it),Rect2(x+68,516,169,39),19)
		b.button("refill"+suffix,"ON" if on else "OFF",Rect2(x+240,515,103,40),"sea" if on else "plain",17,"check" if on else "")
		b.ink("在庫 %d"%g.storage.count_of(it),Rect2(x+20,561,130,33),17,b.SUB)
		b.ink("目標数",Rect2(x+20,593,124,36),18)
		b.button("less"+suffix,"－",Rect2(x+152,569,48,52),"plain",21)
		b.ink(str(cfg.get("target",0)),Rect2(x+202,569,97,52),23,b.GOLD,true)
		b.button("plus"+suffix,"＋",Rect2(x+300,569,48,52),"plain",21)
		x+=375

static func details(b,d)->void:
	var e:Dictionary=d.detail
	var g=d.game
	var who=d.member()
	var icon:int=e.icon
	b.plate(Rect2(194,72,892,576),b.PLATE,b.GOLD)
	b.art(e,Rect2(225,93,79,79))
	b.ink(e.name,Rect2(322,91,555,45),26)
	b.ink(e.requirement,Rect2(322,137,555,36),18,b.GOLD)
	b.button("back","戻る  Esc",Rect2(921,101,131,45),"plain",18,"back")
	b.draw_line(Vector2(224,189),Vector2(1055,189),b.LINE)
	b.ink(e.desc,Rect2(229,202,826,38),19)
	b.ink("目安 %.1f秒 / 回　　%s"%[e.time,d.summary(e)],Rect2(229,248,826,40),17,b.SUB)
	if Compare.personal(icon):
		var comparison:Dictionary=Compare.preview(g,who,icon)
		b.ink("%s　%s　→　%s"%[who.char_name,comparison.current,comparison.candidate],Rect2(230,301,599,44),19,b.GOLD)
		if not d.in_field():b.button("actor","担当を変更",Rect2(852,300,185,44),"plain",17,"crew")
		var y:=356
		for entry in comparison.rows.slice(0,3):
			b.plate(Rect2(226,y,822,41),b.DEEP,b.LINE)
			b.ink(entry.name,Rect2(248,y,280,40),17)
			b.ink(entry.from+"　→　"+entry.to,Rect2(550,y,226,40),18)
			b.ink(entry.delta,Rect2(789,y,198,40),18,entry.color,true)
			y+=45
		b.ink(comparison.tip,Rect2(230,497,818,38),16,b.SUB)
	elif e.site=="furnace" or e.key=="smelt":
		for i in 3:
			b.ink(["Lv.1　鉄1個につき燃料3","Lv.2　燃料2　まとめ精錬を自動選択","Lv.3　燃料1　鋳造を解放"][i],Rect2(233,312+58*i,801,49),19,b.MINT if g.workshop_levels.level("furnace")>=i+1 else b.SUB)
	elif e.site=="workbench":
		for i in 3:
			b.ink(["Lv.1　木材・石・皮で基本の製作","Lv.2　鉄製工具・装甲・試作カービン","Lv.3　高性能ピッケル・機械部品の組立"][i],Rect2(233,312+58*i,801,49),19,b.MINT if g.workshop_levels.level("workbench")>=i+1 else b.SUB)
	elif e.key.begins_with("build:"):
		b.ink("材料の運搬から設置まで仲間に任せられます。",Rect2(235,314,798,48),18)
		if e.site=="parallel_bench":b.ink("加工枠 1 → 2　同時作業には2人必要です",Rect2(235,377,798,48),19,b.MINT)
	else:
		b.ink(ItemDB.effect_text(icon),Rect2(234,315,800,50),18,b.SUB)
		b.ink("1回の完成数　%d　　今回の完成数　%d"%[e.out,e.qty*e.out],Rect2(234,394,800,45),19,b.MINT)
	var hunt:String=d.hunt_choice()
	if hunt:b.button("hunt/"+hunt,"狩猟を依頼" if g.hunt_request_remaining(hunt)==0 else "狩猟を取り消す",Rect2(228,560,238,55),"sea")
	if d.pack_id():b.button("pack","設備を収納" if d.packing.is_empty() else "収納を確定",Rect2(745,560,300,55),"plain" if d.packing.is_empty() else "red")
	if icon==I.ARMOR_PLATE_KIT and not d.in_field():b.button("vehicle","装甲を比較",Rect2(776,560,266,55),"sea")
	if Compare.personal(icon) and (d.bag.count(icon)>0 if d.in_field() and d.bag else (not d.in_field() and g.storage.count_of(icon)>0)):
		b.button("equip","装備する",Rect2(825,560,220,55),"gold")
	if d.message():b.ink(d.message(),Rect2(228,533,790,25),16,b.GOLD)

extends "res://minamo/ui/city.gd"
## A counter has its own art, inventory and dialogue, but all previews, prices
## and state changes come from the same ledger. Drawing previews never spends.
const LISTS={
	"market":["買う","売る","納品依頼"],
	"garage":["改造","整備","備蓄","給油所"],
	"inn":["休憩と食事"],
	"mill":["資材を拾う","鉄の精錬"],
	"glass":["温室の恵み"]}
const ITEM_INFO={"ration":"舟旅の食事や、宿の持ち込み料理に。","repair_kit":"車庫の「備蓄」で舟を修理。","fuel":"車庫の「備蓄」で燃料を補給。","machine_parts":"交換用の歯車と小さな工具の組。","meat":"温室で旅の保存食に加工できる。","wood":"給油機の復旧や、交易商店への納品に。","stone":"給油機の土台や、交易商店への納品に。","iron_ore":"水車工房で鉄に精錬できる。","iron":"装甲やホイールの改造に必要。","hide":"装甲やターボの固定に使う丈夫な皮。","recovery_winch":"鉄鉱石も1個必要。車庫で取り付けよう。"}
const PART_IMG={"fuel":"@fuel","hull":"@armor_plate_kit","drive":"@machine_parts","machine":"@hammer"}
const REST_IMG={"short":"inn","meal":"@ration","night":"star","bench":"glass"}
const JAM_IMG={"pick":"glass","jam":"@ration","break":"inn"}
const PICK_IMG={"bridge":"mill","mine":"@iron_ore","wood":"@wood","stone":"@stone"}
const ROUTE_KEYS=["jade","bones","tree"]
const ROUTE_TINT={"jade":"315b51","bones":"904929","tree":"405b34"}
const FRAME=Rect2(733,85,529,619)
const LEFT=754.
const W=487.
const ROWS=4
var changed_qty=false
func options()->Array:
	var rows=[]
	match here:
		"market":
			if tab<2:
				var buying=tab==0
				var prices=C.BUY.merged(C.EXTRAS) if buying else C.SELL.merged(C.SURPLUS)
				var ids=prices.keys()
				if not buying:
					var held=ids.filter(func(k):return s.bag[k]>0)
					ids=held+ids.filter(func(k):return s.bag[k]==0)
				for k in ids:
					var right=money(prices[k])
					var have="所持 "+str(s.bag[k])
					if not buying and s.order==k:have="使用可 "+str(economy.available(k))
					rows.append(["buy" if buying else "sell",k,Ledger.label(k),"@"+k,right,have])
			elif s.order=="":
				for k in ["wood","stone"]:
					rows.append(["order",k,Ledger.label(k)+"を届ける","@"+k,"報酬 "+money(C.ORDER_REWARD),str(s.bag[k])+" / "+str(C.ORDER_COUNT)])
			else:
				rows.append(["deliver","",Ledger.label(s.order)+"を渡す","@"+s.order,"＋"+money(C.ORDER_REWARD),str(s.bag[s.order])+" / "+str(C.ORDER_COUNT)])
				rows.append(["cancel","","依頼を取り消す","market","無料",""])
		"garage":
			if tab==0:
				for k in C.MODS:
					var d=C.MODS[k]
					rows.append(["install",k,d.name,"@"+d.icon,"装着済み" if s.mods[k] else (money(C.FEES[k]) if C.FEES[k]>0 else "装着のみ"),d.up])
			elif tab==1 or tab==2:
				for k in C.PARTS:
					var val=s.fuel if k=="fuel" else s.parts[k]
					var action="stock" if tab==2 else ("depot" if s.fixed and k=="fuel" else "cash")
					var key=k if action!="depot" else ""
					var q=economy.quote(action,key)
					var title="給油" if k=="fuel" else C.PARTS[k]
					var item="fuel" if k=="fuel" else "repair_kit"
					var fee=("所持 "+str(s.bag[item])) if tab==2 else ("満タン" if val==100 else money(q.cost))
					rows.append([action,key,title,PART_IMG[k],fee,str(val)+" / 100"])
			else:
				if s.fixed:rows.append(["depot","","復旧した給油機","fuel","営業中",""])
				else:rows.append(["restore","","旧給油所の復旧","garage",money(C.RESTORE_CR),"故障中"])
		"inn":
			for k in C.SLEEP:
				var v=C.SLEEP[k]
				var eta=Ledger.minutes(economy.quote("rest",k).dt) if k!="night" else "朝8時まで"
				var cost=money(v.cr) if v.cr else ("食料 ×3" if k=="meal" else "無料")
				rows.append(["rest",k,v.name,REST_IMG[k],cost,eta])
		"mill":
			if tab==0:
				for k in C.CACHE:
					var d=C.CACHE[k]

					var item=Ledger.bundle(d.items,1,"  ")
					rows.append(["gather",k,d.name,PICK_IMG[k],item,""])
			else:rows.append(["smelt","iron","鉄鉱石を精錬する","@iron","鉱石 "+str(s.bag.iron_ore)+" 個",""])
		"glass":
			for k in C.RECIPES:
				var d=C.RECIPES[k]
				rows.append(["orchard",k,d.name,JAM_IMG[k],money(d.price) if d.price else "無料",Ledger.minutes(d.time)])
	return rows
func ticket()->Dictionary:
	if here=="atlas":return economy.quote("journey",ROUTE_KEYS[sel])
	var rows=options()
	if rows.is_empty():return {}
	var row=rows[clampi(sel,0,rows.size()-1)]
	return economy.quote(row[0],row[1],count)
func plates(labels:Array):
	var rw=floorf((W-5*(labels.size()-1))/labels.size())
	var x=LEFT
	if labels.size()==1:
		starline(x,x+114,127,FAINT)
		starline(x+W-114,x+W,127,FAINT)
		tx(labels[0],area(x+115,100,W-230,48),26,INK,0,BOOK)
		return
	for i in labels.size():
		button("tab:"+str(i),labels[i],area(x,102,rw,49),"sea" if tab==i else "paper","",20)
		x+=rw+5
func list_lines(rows:Array):
	for j in ROWS:
		var i=sheet*ROWS+j
		if i>=rows.size():break
		var r=rows[i]
		var bb=area(LEFT,160+j*54,W,51)
		var id="row:"+str(i)
		var active=sel==i
		var text=LIGHT if active else INK
		var other=FOAM if active else TEA
		var cash=HONEY if active else TEA

		var lack=(r[0]=="sell" and economy.available(r[1])==0) or (r[0]=="gather" and economy.left(r[1])!=0) or (r[0]=="orchard" and r[1]=="pick" and economy.left("citrus")!=0)
		if lack and not active:text=FAINT;other=FAINT
		pill(bb,(SEA if not over(id) else PINE) if active else (LIGHT if over(id) else Color("f9ebc6")),OCHRE if active or over(id) else Color("d9b77e"),2 if active or over(id) else 1,6)
		if active:
			pill(bb.grow(-3.),Color.TRANSPARENT,swatch(HONEY,.52),1,4)
			jewel(LEFT+10,bb.get_center().y,4,HONEY)
		if over(id) and kb:pill(bb.grow(1),Color.TRANSPARENT,INK,2,7)
		img(r[3],Vector2(LEFT+34,bb.get_center().y),40)
		tx(r[2],area(LEFT+61,bb.position.y,198,51),20,text,-1)
		if r[5]!="":tx(r[5],area(LEFT+259,bb.position.y,99,51),17,other,1)
		var pricebox=area(LEFT+361,bb.position.y,111,51) if r[5]!="" else area(LEFT+250,bb.position.y,222,51)
		var waiting=lack and r[0] in ["gather","orchard"]
		tx("準備中" if waiting else r[4],pricebox,19,cash,1)
		blip(id,bb)
	if rows.size()>ROWS:
		var pages=ceili(rows.size()/float(ROWS))
		button("prev","<",area(LEFT,378,64,47),"light")
		button("next",">",area(LEFT+W-64,378,64,47),"light")
		tx("品物　 %d  /  %d"%[sheet+1,pages],area(LEFT+88,378,W-176,47),18,TEA)
	elif rows.size()==1:
		var rect=area(LEFT,227,W,118)
		var m=rows[0][0]
		if m in ["restore","depot"]:
			pill(rect,Color("ead09a"),THIN,1,6)
			if m=="restore":
				img("mill",Vector2(LEFT+55,285),68)
				tx("水車工房で資材を集めよう",area(LEFT+107,238,368,43),21,INK,-1,BOOK)
				button("to:mill","橋の流れ着き場へ",area(LEFT+108,285,334,49),"dark","mill",19)
			else:
				img("fuel",Vector2(LEFT+54,285),66)
				tx("給油機が動いている！",area(LEFT+105,237,368,44),23,MOSS,-1,BOOK)
				tx("燃料25ごとに  8 Cr  →  6 Cr",area(LEFT+105,285,370,39),20,INK,-1)
		elif m=="smelt":
			pill(rect,Color("ead09a"),THIN,1,6)
			for u in [["@iron_ore",64,"鉱石 ×"+str(count)],["fuel",220,"燃料 ×"+str(3*count)],["@iron",402,"鉄 ×"+str(count)]]:
				img(u[0],Vector2(LEFT+u[1],267),54)
				tx(u[2],area(LEFT+u[1]-65,295,130,36),18,INK)
			tx("＋",area(LEFT+119,248,40,48),23,FAINT)
			arrow(Vector2(LEFT+310,273),1.,OCHRE)
	elif here=="market" and tab==2:
		var r=area(LEFT,284,W,81)
		pill(r,Color("ecd39e"),THIN,1,7)
		tx("納品に使う素材は、先に取り置きます。",area(LEFT+14,289,W-28,32),18,TEA)
		tx("足りない分は水車工房でも拾えます。",area(LEFT+14,323,W-28,32),18,TEA)
	elif here=="glass":
		starline(LEFT+42,LEFT+W-42,354,OCHRE)
func stepper():
	button("less","−",area(LEFT+5,437,56,52),"light","",26)
	tx(str(count),area(LEFT+66,437,77,52),26,INK)
	button("more","＋",area(LEFT+147,437,56,52),"sea","",24)
func metric(row:Array,r:Rect2,n:=19):
	var after=row[2]
	var before=row[1]
	var sign=(after-before)*(-1 if row[3] else 1)
	var col=INK if sign==0 else (MOSS if sign>0 else ROUGE)
	var x=r.position.x
	var w=r.size.x
	var ya=r.position.y;var h=r.size.y
	tx(row[0],area(x,ya,w*.36,h),n-1,TEA,-1)
	tx(Ledger.value(before)+row[4],area(x+w*.363,ya,w*.219,h),n,INK,1)
	arrow(Vector2(x+w*.645,r.get_center().y),1.,FAINT,2.,5.)
	tx(Ledger.value(after)+row[4],area(x+w*.675,ya,w*.266,h),n,col,1)
	if sign!=0:
		var v=Vector2(r.end.x-6,r.get_center().y)
		var up=1 if after>before else -1
		draw_colored_polygon(PackedVector2Array([v+Vector2(-5,4*up),v+Vector2(5,4*up),v+Vector2(0,-5*up)]),col)
func singlemetric(row:Array,y:float,n:=20):
	metric(row,area(LEFT+20,y,W-40,31),n)
func preview(q:Dictionary):
	var x=LEFT
	var kind=q.a
	var k=q.k
	var ordinary_trade=kind in ["buy","sell"]
	if not ordinary_trade:starline(x+12,x+W-12,386,OCHRE)
	if ordinary_trade:
		if k!="recovery_winch":stepper()
		else:tx("鉄鉱石 ×1 が必要",area(x,438,208,48),19,TEA)
		metric(["所持",s.bag[k],maxi(0,q.next.bag[k]),kind=="sell",""],area(x+227,430,251,34))
		metric(["重さ",economy.mass(),economy.mass(q.next),true,""],area(x+227,464,251,34))
		tx(ITEM_INFO[k],area(x+8,498,W-16,40),19,INK,-1)
		var before=s.credits
		var after=maxi(0,q.next.credits)
		metric(["所持金",before,after,false," Cr"],area(x+9,537,W-18,34),20)
		tx("積載   %d / %d"%[economy.mass(),C.CAPACITY],area(x+10,577,221,32),17,TEA,-1)
		gauge(area(x+222,586,W-240,16),economy.mass()/float(C.CAPACITY),PINE)
	elif kind in ["order","cancel","deliver"]:
		tx(q.name,area(x+10,391,W-20,42),24,INK,0,BOOK)
		para(q.note,area(x+24,440,W-48,67),19,TEA,0)
		var target=s.order if s.order!="" else k
		gauge(area(x+35,527,W-70,18),float(s.bag[target])/C.ORDER_COUNT,MOSS)
		tx("用意できた数    %d / %d"%[mini(C.ORDER_COUNT,s.bag[target]),C.ORDER_COUNT],area(x+14,553,W-28,45),21,INK)
	elif kind=="install":
		if s.mods[k]:
			tx(q.name+"　装着済み",area(x+8,444,W-16,54),23,MOSS,0,BOOK)
			para(q.note,area(x+8,501,W-16,74),19,TEA,0)
		else:
			tx("必要   "+Ledger.bundle(q.take),area(x+7,390,W-14,38),19,TEA,-1)
			for i in q.rows.size():singlemetric(q.rows[i],429+30*i)
			if q.rows.size()==0:return
			if k in ["plate","winch"]:tx("翡翠の谷へ行く場合の見込み",area(x+6,530,W-12,38),17,TEA)
			tx("作業 30分  ・  装着後は固定",area(x+3,572,W-6,34),18,TEA)
	elif kind in ["rest","orchard"]:
		var tired=kind=="rest" or k=="break"
		if tired:
			tx("みんなの疲労",area(x+9,391,208,38),20,INK,-1,BOOK)
			tx("少ないほど元気",area(x+243,391,228,38),17,TEA,1)
			for i in q.rows.size():singlemetric(q.rows[i],433+34*i)
		else:
			para(q.note,area(x+15,409,W-30,63),19,TEA,0)
			if q.rows:singlemetric(q.rows.front(),478)
			if not q.take.is_empty():tx("必要   "+Ledger.bundle(q.take),area(x+9,516,W-18,39),19,TEA)
		img("clock",Vector2(x+45,577),33)
		tx(Ledger.date_of(s.time)+"   →   "+Ledger.date_of(q.next.time),area(x+69,551,W-80,52),20,INK,-1)
	elif kind=="gather":
		para(q.note,area(x+11,394,W-22,62),20,INK,0)
		var i=0
		for item in q.give:
			singlemetric([Ledger.label(item),s.bag[item],q.next.bag[item],false," 個"],465+i*34)
			i+=1
		tx("15分  ・  ネズ吉の疲労 ＋3",area(x+10,539,W-20,33),18,TEA)
		tx("次の回収は3時間後",area(x+11,574,W-22,35),17,TEA)
	elif kind=="smelt":
		stepper()
		tx("作業時間  "+Ledger.minutes(q.dt),area(x+224,435,253,54),19,INK)
		for i in q.rows.size():singlemetric(q.rows[i],508+40*i)
	elif kind in ["cash","stock","depot"]:
		para(q.note,area(x+9,400,W-18,65),20,TEA,0)
		if q.rows:
			singlemetric(q.rows[0],482,22)
			gauge(area(x+27,528,W-54,19),float(q.rows[0][1])*.01,Color("229e88"))
		if kind=="stock":tx("必要   "+Ledger.bundle(q.take),area(x+27,557,W-55,46),20,INK)
		else:tx("支払い後    "+str(maxi(0,q.next.credits))+" Cr",area(x+5,558,W-10,40),20,TEA)
	elif kind=="restore":
		tx("復旧すると、給油料金が下がります。",area(x+10,394,W-20,51),21,INK)
		singlemetric(["燃料25",8,6,true," Cr"],454)
		var i=0
		for item in C.RESTORE:
			img("@"+item,Vector2(x+66+217*i,549),51)
			var have=economy.available(item)
			tx(Ledger.label(item),area(x+104+217*i,501,140,41),18,INK,-1)
			tx("%d / %d 個"%[have,q.take[item]],area(x+104+217*i,536,141,49),21,MOSS if have>=q.take[item] else ROUGE,-1)
			i+=1
	if not q.ok:
		var rr=area(LEFT+1,572,W-2,43)
		pill(rr,Color("f5cd93"),Color("bd7943"),1,7)
		tx(q.reason,rr.grow(-5),19,ROUGE)
func pay_bar(q:Dictionary):
	var extra=""
	if q.cost!=0:
		extra="　"+("＋" if q.cost<0 else "")+money(q.cost)
	elif q.a in ["buy","sell"] and q.ok:extra="　無料"
	var label=q.button+extra
	if q.a in ["buy","sell"] and q.n>1:label=str(q.n)+"個 "+label
	if not q.ok and q.a=="install" and s.mods[q.k]:label="装着済み"
	var r=area(LEFT+1,623,W-2,59)
	button("pay" if q.ok else "why",label,r,"gold" if q.ok else "disabled","coins" if extra!="" else "",23)
func counter():
	top()
	lower_right_switch()
	paper(FRAME)
	plates(LISTS[here])
	list_lines(options())
	intent=ticket()
	preview(intent)
	pay_bar(intent)
	var text=SAY[here][speech]
	if here=="garage" and s.fixed and speech==2:
		text="あの緑のしずくが営業中の目印だ。給油機に寄っていってくれよ。"
	if here=="mill" and s.fixed and speech==1:
		text="修理、おつかれさま。今度は商店に橋の木材を届けてみるかい？"

	if reply_for>0:
		text=sentence
	elif intent.a=="install" and speech==0:text=intent.note
	elif intent.a=="rest" and speech==0:text=intent.note
	talker(text,good or reply_for<=0)

func cabin():
	top()
	lower_right_switch()
	if not tall:blip("to:atlas",area(271,466,443,106),"地図を広げる")
	if not tall:blip("folk:0",area(100,250,237,233),"黄色目の住人帳",PackedVector2Array(),false)
	paper(FRAME)
	var x=LEFT
	var st=economy.stats()
	tx("ハコ舟の旅支度",area(x+40,104,W-80,39),26,INK,0,BOOK)
	starline(x+14,x+W-14,156,FAINT)
	img("fuel",Vector2(x+31,191),35)
	tx("燃料",area(x+59,170,65,40),20,INK,-1)
	tx(str(s.fuel)+" / 100",area(x+127,170,111,40),20,TEA,-1)
	gauge(area(x+254,182,W-270,17),s.fuel*.01,PINE)
	img("bag",Vector2(x+31,239),34)
	tx("積載",area(x+59,218,65,40),20,INK,-1)
	tx(str(st.mass)+" / "+str(C.CAPACITY),area(x+127,218,111,40),20,TEA,-1)
	gauge(area(x+254,230,W-270,17),float(st.mass)/C.CAPACITY,OCHRE)
	button("cargo","積み荷と装備を見る",area(x+12,269,W-24,48),"paper","cabin",19)
	starline(x+14,x+W-14,338,FAINT)
	tx("仲間の疲労",area(x+22,346,207,44),22,INK,-1,BOOK)
	tx("少ないほど元気",area(x+239,346,227,44),17,TEA,1)
	for i in C.CREW.size():
		var y=389+i*39
		var tired=s.tired[i]
		tx(C.CREW[i],area(x+20,y,124,37),20,INK,-1)
		gauge(area(x+152,y+11,235,16),tired*.01,ROUGE if tired>=80 else OCHRE)
		tx(str(tired),area(x+390,y,65,38),20,INK,1)
	button("to:inn","宿屋で休む",area(x+9,522,228,49),"sea","inn",19)
	button("to:garage","車庫で整備",area(x+246,522,231,49),"sea","garage",19)
	tx("日帰りの旅  %d 回  ・  訪れた街の施設  %d / 6"%[s.trips,seen(s.stamps)],area(x+2,578,W-4,37),18,TEA)
	button("to:atlas","近郊の地図を開く",area(x+2,623,W-4,59),"gold","map",23)
	talker(SAY["cabin"][speech])
func destination_map():
	var k=ROUTE_KEYS[sel]
	var start=Vector2(SITES.town[0]-17,SITES.town[1]-16)
	var finish=Vector2(SITES[k][0],SITES[k][1])
	var handles={"jade":[Vector2(139,424),Vector2(259,298)],"tree":[Vector2(286,391),Vector2(474,455)],"bones":[Vector2(186,285),Vector2(560,385)]}
	var h=handles[k]
	for i in 24:
		var t=float(i)/24.
		var p=start.bezier_interpolate(h[0],h[1],finish,t)
		dot(p.x,p.y,5.8,INK);dot(p.x,p.y,4.4,HONEY);dot(p.x,p.y,3.,ROUGE)
	for id in ROUTE_KEYS:
		var p=SITES[id]
		var q=Vector2(p[0],p[1])
		blip("route:"+id,Rect2(q-Vector2(109,67),Vector2(218,137)),"",PackedVector2Array(),false)
		if id==k:
			var m=swatch(Color("fff7c3"),.75)
			jewel(q.x,q.y-46,14,m);jewel(q.x,q.y-46,9,ROUGE)
		town_sign("route:"+id,C.ROUTES[id].name,id,p[0],p[1],190,"",Color(ROUTE_TINT[id]) if id!=k else ROUGE,s.visits[id]>0)
	town_sign("to:water","ミナモ","mill",SITES.town[0],SITES.town[1],155,"",INLET)
	if tall:return
	board(area(20,613,686,86),INLET,BRASS,11,true)
	tx("地図で行き先を選んで、日帰りの旅へ。",area(39,620,651,39),22,LIGHT,0,BOOK)
	tx("この試作では移動と採集をまとめて進め、街に戻ります。",area(39,658,651,29),18,HONEY)
func atlas():
	if not tall:destination_map()
	top()
	if tall:pass
	elif previous=="chart":button("to:water","街へ戻る",area(548,16,171,57),"dark","mill",21)
	else:button("to:chart","街の地図",area(548,16,171,57),"dark","map",21)
	paper(FRAME)
	intent=ticket()
	var q=intent
	var x=LEFT
	var k=q.k
	img(k,Vector2(x+37,137),53)
	tx(q.name,area(x+78,103,236,61),27,INK,-1,BOOK)
	tx("訪問  %d 回"%s.visits[k],area(x+316,110,146,48),18,TEA,1)
	starline(x+11,x+W-11,174,FAINT)
	tx(q.note,area(x+4,179,W-8,45),19,INK)
	pill(area(x+4,229,W-8,86),Color("fbeecd"),THIN,1,6)
	img("clock",Vector2(x+33,254),32)
	tx("往復  "+Ledger.minutes(q.dt),area(x+60,235,213,38),19,TEA,-1)
	tx("疲労  ＋"+str(C.ROUTES[k].tired),area(x+264,235,197,38),19,TEA,1)
	tx("帰着予定   "+Ledger.date_of(q.next.time),area(x+10,272,W-20,37),20,INK)
	for i in q.rows.size():singlemetric(q.rows[i],322+32*i,19)
	starline(x+11,x+W-11,461,FAINT)
	tx("持ち帰る積み荷",area(x+10,465,210,42),21,INK,-1,BOOK)
	tx("積載   %d / %d"%[economy.mass(q.next),C.CAPACITY],area(x+223,465,253,42),18,TEA,1)
	var i=0
	for id in q.give:
		var ix=x+6+(i%3)*159
		var iy=504+floori(i/3.)*35.
		img("@"+id,Vector2(ix+14,iy+18),32)
		tx(Ledger.label(id)+" ×"+str(q.give[id]),area(ix+32,iy,124,35),17,INK,-1)
		i+=1
	if not q.ok:
		var rr=area(x+2,577,W-4,37)
		pill(rr,Color("f5cd93"),OCHRE,1,6)
		tx(q.reason,rr.grow(-4),18,ROUGE)
	else:tx("行き先は上の地図で選べます" if tall else "行き先は左の地図で選べます",area(x,577,W,37),17,TEA)
	if not q.ok:
		var to="inn" if q.reason.contains("疲れ") else ("market" if q.reason.contains("積載") else "garage")
		button("to:"+to,PLACARD[to]+"へ行く",area(LEFT+1,623,W-2,59),"sea",to,22)
	else:pay_bar(q)
func memory_print(key:String,r:Rect2):
	# The trip is abbreviated, so we identify a scene from the returned log
	# by its own terrain. These are existing db33a853 art plates, not new maps.
	var base="res://minamo/art/post/"
	pill(r.grow(7),PEARL,OCHRE,2,4,3)
	match key:
		"jade":
			# A window on the upper cascade, outside the hunt and campsite.
			draw_texture_rect_region(pic(base+"jade_gorge.png"),r,Rect2(477,2,982,496))
		"tree":
			draw_texture_rect_region(pic(base+"grove.webp"),r,Rect2(37,26,1204,611))
		"bones":
			draw_texture_rect(pic(base+"horizon.webp"),r,false)
			var rib=area(r.position.x+5,r.position.y+r.size.y*.17,r.size.x-10,r.size.y*.75)
			draw_texture_rect(pic(base+"ivory.webp"),rib,false)
	draw_rect(r,swatch(TEA,.7),false,1.5)
func homecoming():
	shade_all(.71)
	var q=receipt
	var r=area(62,98,1156,524)
	paper(r)
	var x=103.
	img(q.k,Vector2(x+21,151),57)
	tx(q.name+"から帰着",area(x+67,117,445,62),29,INK,-1,BOOK)
	tx(Ledger.date_of(s.time),area(884,118,298,60),22,TEA,1)
	starline(x,x+1070,192,OCHRE)
	memory_print(q.k,area(x+1,218,520,264))
	tx("旅の手帖　第 %d 回"%s.trips,area(x,502,519,40),24,INK,0,BOOK)
	tx("所要 "+Ledger.minutes(q.dt)+"　・　この地を訪れた回数 "+str(s.visits[q.k]),area(x,545,519,39),19,TEA)
	x=666
	tx("持ち帰った積み荷",area(x+2,205,244,44),22,INK,-1,BOOK)
	tx("積載   %d / %d"%[economy.mass(),C.CAPACITY],area(x+276,205,234,44),19,TEA,1)
	var j=0
	for k in q.give:
		var y=260+int(j/2)*54
		var xx=x+1+(j%2)*262
		pill(area(xx,y,251,49),PEARL,THIN,1,6)
		img("@"+k,Vector2(xx+29,y+24),36)
		tx(Ledger.label(k),area(xx+57,y,119,49),19,INK,-1)
		tx("＋"+str(q.give[k]),area(xx+175,y,59,49),19,MOSS,1)
		j+=1
	starline(x+6,x+503,440,OCHRE)
	tx("燃料  −%d　　車体  −%d　　疲労  ＋%d"%[q.rows[0][1]-q.rows[0][2],q.rows[1][1]-q.rows[1][2],C.ROUTES[q.k].tired],area(x+6,454,503,49),19,TEA)
	button("to:market","売りに行く",area(x+3,525,165,61),"sea","market",19)
	button("to:inn","宿屋で休む",area(x+176,525,165,61),"sea","inn",19)
	button("return","街に戻る",area(x+349,525,165,61),"gold","mill",19)

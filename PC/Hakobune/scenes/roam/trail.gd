extends RefCounted
const INK=Color("0f292cfa")
const HUE=Color("204848")
const EDGE=Color("497573")
const PAPER=Color("fff5d9")
const GOLD=Color("ffd07c")
const MINT=Color("90ebc5")
const CORAL=Color("ff9983")
const MAP=Rect2(192,97,896,504)
const MINI=Rect2(1073,79,182,105)
const FIG=preload("actors.gd")
const I=GameData.Item
var f
var combat
var regions:={}
var c:Node2D
var chart:ImageTexture
var updated:=-1
var paper:Image
var relief:Image
var chart_source:ImageTexture
var survey_data:Image
var survey_box:=Rect2()
var wide:=false
var book:=preload("fieldbook.gd").new()
var chart_view:=Rect2(0,0,12800,7200)
var shown_place:=Vector2.INF
var drawn_menu:=""
var hazards:=[]
var threatened:=-1

func _init(field):
	f=field
	combat=preload("tactics_ui.gd").new(field)
func plate(r:Rect2,col:=INK,edge:=EDGE):
	c.draw_rect(r,col)
	c.draw_rect(r,edge,false,1.)
func txt(p:Vector2,s:String,sz:=17,col:=PAPER,width:=1240,align:=HORIZONTAL_ALIGNMENT_LEFT):
	var out:=s
	if f.font.get_string_size(out,HORIZONTAL_ALIGNMENT_LEFT,-1,sz).x>width:
		while out.length()>0 and f.font.get_string_size(out+"…",HORIZONTAL_ALIGNMENT_LEFT,-1,sz).x>width:
			out=out.left(-1)
		out+="…"
	c.draw_string(f.font,p,out,align,width,sz,col)
func btn(r:Rect2,s:String,key:String,lit:=false,tone:=GOLD,fs:=18):
	regions[key]=r
	var hover:=r.has_point(f.mouse)
	plate(r,tone if lit else (Color("32625c") if hover else HUE),PAPER if hover else (tone if lit else EDGE))
	if hover:c.draw_rect(r.grow(-3),INK if lit else GOLD,false,1)
	txt(Vector2(r.position.x+3,r.get_center().y+fs*.35),s,fs,INK if lit else PAPER,int(r.size.x)-6,HORIZONTAL_ALIGNMENT_CENTER)
func at(p:Vector2)->String:
	# Recall overrides all routes until cancelled. In particular the map's
	# walking shortcuts must not replace someone’s paused collection queue.
	if f.returning:
		return "cancel_back" if regions.has("cancel_back") and regions.cancel_back.has_point(p) else "block"
	if f.menu=="orders":return "book"
	if drawn_menu!=f.menu:return "block"
	for key in regions:
		if regions[key].has_point(p):return key
	if f.menu!="" or p.y<65 or (not f.returning and p.y>=614):return "block"
	return ""

func _escape_cmd()->String:
	# A mixed selection must never cancel a retreat under fire.
	for i in f.crew.size():
		if (f.mask & (1 << i)) and f.crew[i].policy!="逃げろ":
			return "retreat"
	return "restart"

func _feeder()->int:
	if f.mask & (1<<f.active):return f.active
	for i in f.crew.size():
		if f.mask & (1<<i):return i
	return f.active

func scope()->String:
	if not f.mask:return "未選択"
	if f.mask==f.all_mask():return "全員"
	if f.mask & (f.mask-1):return "選択班"
	return f.crew[_feeder()].name

func act(key:String,shift:=false):
	print("RANGE click ",key," t=",snappedf(f.clock,.01))
	if combat.act(key):return
	if key in ["retreat","restart","orders","equip","chart","craft","back"]:f.pending=""
	match key:
		"craft":f.open_craft()
		"orders","method":f.panel.show()
		"work_issue":
			if f.selected=="node" and f.mode in [1,3,4]:
				var why:String=f.jobs.auto_plan(f.target,f.mode).blocked
				f.notice(why if why!="" else "集められるようになりました")
		"inspect":f.scenery.investigate(f.scenery.within())
		"guide":f.panel.show(4)
		"collect":f.panel.show(2)
		"equip":f.panel.show(3)
		"all":f.set_mask(f.all_mask())
		"free","stay","follow","area","guard","deposit":
			if not f.mask:
				f.notice("仲間を選んでください")
				return
			f.selected=""
			f.pending="" if f.pending==key else key
			if key in ["free","stay","deposit"]:
				f.pending=""
				f.jobs.set_role(f.mask,{"free":"自由行動","stay":"位置維持","deposit":"舟へ帰還"}[key])
		"track","resume_view":f.tracking=true
		"pilot0","pilot1":f.set_active(int(key.right(1)))
		"scope0","scope1","scope2","scope3":
			var i:=int(key.right(1))
			if f.pending=="aid":f.tactics.aid(f.mask,1<<i)
			elif f.pending in ["follow","guard"]:
				f.jobs.follow(f.mask,i,"護衛" if f.pending=="guard" else "追従")
				f.pending=""
			else:f.set_mask((f.mask if shift else 0)^(1<<i))
		"chart":
			map_page=0
			f.menu="chart"
		"open_book":
			book.select("",f.wild.notebook.entries)
			f.menu="fieldbook"
		"back_map":f.menu="chart"
		"animal_more":book.offset+=1
		"clues":
			if f.menu=="fieldbook" and not f.wild.notebook.clues.is_empty():book.notes=not book.notes
		"more_places":map_page+=1
		"scale":wide=not wide
		"pin":f.mark()
		"clear":f.pin=Vector2(-1,-1)
		"close":f.menu=""
		"exec":f.execute(Input.is_key_pressed(KEY_SHIFT))
		"unselect":f.selected=""
		"back":f.menu="return"
		"yes":f.go_base()
		"cancel_back":f.cancel_recall()
		"retreat":f.jobs.set_policy(f.mask,"逃げろ")
		"restart":f.jobs.set_role(f.mask,"再開")
		"watch0","watch1","watch2","watch3":
			var i:=int(key.right(1))
			f.focus(f.crew[i].pos)
			f.click_pos=f.crew[i].pos
			f.beacon_time=f.clock+1.6
		"cover0","cover1","cover2","cover3":f.jobs.cover(int(key.right(1)),threatened)
		"escape0","escape1","escape2","escape3":
			var i:=int(key.right(1))
			if not f.returning:f.jobs.set_policy(1<<i,"逃げろ")
		"escort.-1","escort.0","escort.1","escort.2","escort.3":
			if f.selected=="mob" and f.wild.all[f.target].tamed:
				f.wild.assign(f.target,int(key.substr(7)))
		"jump":f.jobs.dodge(f.active)
		"feed":
			if f.selected!="mob":return
			var reason:String=f.wild.feed_reason(f.target,_feeder())
			if reason!="":f.notice(reason)
			else:f.menu="food"
		"plus":f.zoom_view(1)
		"minus":f.zoom_view(-1)
		"toward":
			if not shown_place.is_finite():return
			f.focus(shown_place)
			f.click_pos=shown_place
			f.beacon_time=f.clock+2.
		"me":
			f.menu=""
			f.focus(f.BASE)
		_:
			if key.begins_with("animal.") and f.menu=="fieldbook":
				book.select(key.substr(7),f.wild.notebook.entries)
				return
			if key.begins_with("walk.") and f.menu=="chart":
				var area=key.substr(5)
				if f.places.has(area) and f.discovered(f.places[area]):
					f.menu=""
					f.walk_to(f.places[area],false)
				return
			if key.begins_with("offer") and f.menu=="food":
				if f.wild.feed(f.target,_feeder(),int(key.substr(5))):f.menu=""

func _sync_chart():
	# A repaired crossing replaces the relief. A loaded expedition has a
	# different survey image, possibly with the very same number of cells.
	if chart_source!=f.terrain.art.small:
		chart_source=f.terrain.art.small
		relief=chart_source.get_image()
		updated=-1
	if updated<0 or survey_data!=f.fog.data or updated>f.fog.total:
		survey_data=f.fog.data
		updated=-1
		survey_box=Rect2(f.BASE,Vector2.ZERO)
		paper=Image.create(400,225,false,Image.FORMAT_RGB8)
		paper.fill(Color("173439"))
	if updated!=f.fog.total:
		# The chart and its automatic crop consume the same append-only list.
		# No exploration or visibility checks are inferred from this box.
		for j in range(maxi(updated,0),f.fog.total):
			var cell:Vector2i=f.fog.surveyed[j]
			survey_box=survey_box.expand(Vector2(cell)*64.+Vector2(32,32))
			var pixel:Vector2i=cell*2
			paper.blit_rect(relief,Rect2i(pixel,Vector2i(2,2)),pixel)
		if not chart:chart=ImageTexture.create_from_image(paper)
		else:chart.update(paper)
		updated=f.fog.total

func _map_view(full:bool)->Rect2:
	var view:=Rect2(Vector2.ZERO,f.SIZE)
	if full:
		if not wide and f.fog.total>0:
			var width:=clampf(maxf(survey_box.size.x+540.,(survey_box.size.y+430.)*16./9.),2688.,12800.)
			view.size=Vector2(width,width*9./16.)
			view.position=(survey_box.get_center()-view.size*.5).clamp(Vector2.ZERO,f.SIZE-view.size)
	else:
		view.size=Vector2(1664,960)
		view.position=(f.crew[f.active].pos-view.size/2).clamp(Vector2.ZERO,f.SIZE-view.size)
	return view

func _map(r:Rect2,full:bool):
	if f.terrain.art.small==null or f.terrain.art.dirty:
		f.terrain.overview(c,Rect2(-3,-3,1,1))
	_sync_chart()
	var view:=_map_view(full)
	if full:chart_view=view
	plate(r.grow(3),INK,EDGE)
	c.draw_texture_rect_region(chart,r,Rect2(view.position/32,view.size/32))
	if full:
		for j in 1+7:
			c.draw_line(r.position+Vector2(112*j,0),r.position+Vector2(112*j,504),Color("9cdfcf17"))
		for j in 5:
			c.draw_line(r.position+Vector2(0,100*j),r.position+Vector2(896,100*j),Color("9cdfcf17"))
		var labels:=[]
		for key in f.places:
			var p:Vector2=r.position+(f.places[key]-view.position)/view.size*r.size
			var tag:=Rect2(p+Vector2(0,-19),Vector2(112,22))
			tag.position=tag.position.clamp(r.position,r.end-tag.size)
			if labels.any(func(t):return t.intersects(tag)):continue
			plate(tag,Color("133534da"),Color("356363"))
			txt(tag.position+Vector2(3,17),key,15)
			labels.append(tag)
	_routes(view,r,full)
	if view.has_point(f.BASE):c.draw_rect(Rect2(r.position+(f.BASE-view.position)/view.size*r.size-Vector2(5,5),Vector2(10,10)),GOLD)
	for j in f.crew.size():
		var p:Vector2=r.position+(f.crew[j].pos-view.position)/view.size*r.size
		if r.has_point(p):
			c.draw_circle(p,6,INK)
			c.draw_circle(p,4,MINT if j!=f.active else Color.WHITE)
	if view.has_point(f.pin):
		var p:Vector2=r.position+(f.pin-view.position)/view.size*r.size
		c.draw_circle(p,7,CORAL,false,2)
		c.draw_line(p,p-Vector2(0,17),CORAL,2)
func _paused(i:int)->bool:
	var r=f.jobs.state[i]
	return r.hold and r.cover_until<0. and not r.resting and f.crew[i].policy!="逃げろ" and not r.job.is_empty()

# Only show an intervention when a discovered animal is targeting our party.
# The actor index is part of each hit region so an alert changing between
# pointer down/up cannot give an order to the other crew member.
func _danger():
	hazards.resize(f.crew.size())
	var who:=-1
	for i in f.crew.size():
		hazards[i]=f.jobs.danger_for(i)
		if hazards[i]<0:continue
		if who<0 or f.wild.all[hazards[who]].state in ["alert","chase"]:who=i
	threatened=who
	if who<0:return
	var helper:=1 if who==0 else 0
	for i in f.crew.size():
		if i!=who and f.jobs.cover_reason(i,who)=="":
			helper=i
			break
	var k:int=hazards[who]
	var m:Dictionary=f.wild.all[k]
	var ward:Dictionary=f.crew[who]
	var ally:Dictionary=f.crew[helper]
	var bg:=Rect2(268,71,788,55)
	plate(bg,INK,CORAL)
	var urgent:String="接近" if m.state=="chase" else "攻撃"
	if m.state=="alert":urgent="警戒中"
	txt(Vector2(278,105),"！"+ward.name+"　"+m.name+"が"+urgent,17,CORAL,326)
	btn(Rect2(611,77,114,43),"場所を見る","watch%d"%who,false,GOLD,16)
	var hint:String=f.jobs.cover_reason(helper,who)
	if f.wild.protects(k,helper) or m.bond>0:hint="餌付け中"
	if hint.is_empty():
		btn(Rect2(733,77,148,43),ally.name+"が護衛","cover%d"%(helper),false,MINT,16)
	else:
		txt(Vector2(733,104),hint,16,MINT,148,HORIZONTAL_ALIGNMENT_CENTER)
	if ward.policy=="逃げろ" or f.jobs.state[who].resting:
		txt(Vector2(889,104),"舟に逃げています",16,MINT,160,HORIZONTAL_ALIGNMENT_CENTER)
	else:
		btn(Rect2(889,77,160,43),ward.name+"を逃がす","escape%d"%who,true,CORAL,16)
	regions["block"]=bg

func _card(i:int)->Rect2:
	var width:=floori(620./f.crew.size())
	return Rect2(14+i*width,616,width-6,92)

# The dock stop is a large basin. A broken cart in that same basin may
# still be many steps away from the ship. Use each actual drop position.
func _drop_place(p:Vector2)->String:
	var span:float=p.distance_to(f.BASE)
	if span<=64.:return "停泊地の舟のそば"
	var area:String=f.terrain.area(p)
	if area!=f.terrain.area(f.BASE):return area
	var dir:int=posmod(roundi((p-f.BASE).angle()*4./PI),8)
	return "舟から%sへ約%d歩"%[["東","南東","南","南西","西","北西","北","北東"][dir],roundi(span/32.)]

# The station can fit two lines between the map cards and the return
# controls. The exact receipt remains available below them on hover.
func return_receipt(delivery:String)->String:
	var places:=PackedStringArray()
	var items:={}
	var bags:=0
	for a:Dictionary in f.crew:
		var n:int=a.bag.total()
		if n<=0:continue
		places.append(a.name+"のバッグ%d個"%n)
		bags+=n
		for k in a.bag.stock.counts:
			if a.bag.count(k)>0:items[k]=items.get(k,0)+a.bag.count(k)
	var ground:={}
	var left:=0
	for bundle:Dictionary in f.jobs.parked_stacks:
		if bundle.empty:continue
		var where:=_drop_place(bundle.pos)
		ground[where]=ground.get(where,0)+bundle.amount
		items[bundle.item]=items.get(bundle.item,0)+bundle.amount
		left+=bundle.amount
	if bags+left==0:return delivery
	for where in ground:places.append("%sの地面%d個"%[where,ground[where]])
	var qty:=0
	for n in f.shipped.values():qty+=int(n)
	var names:=PackedStringArray()
	for k in items:names.append("%s%d個"%[f.item_name(k),items[k]])
	var header:="谷の探索　舟へ%d個　｜　"%qty
	header+="満載　" if bags else "道に残した荷　"
	var details:="・".join(places)
	var first:=header+details
	if f.font.get_string_size(first,HORIZONTAL_ALIGNMENT_LEFT,-1,17).x>1160:
		first=header+"バッグ計%d個・地面計%d個　ここにマウスを合わせて場所を見る"%[bags,left]
	var next_step:="倉庫に空きを作り「自由探索」へ。" if bags else "谷の「自由探索」に戻ろう。"
	if bags:next_step+="バッグの荷は自動で舟へ。"
	if left:next_step+="地面の荷は「発見した素材」で集めよう。"
	var goods:="　残り　"+"・".join(names)
	if f.font.get_string_size(next_step+goods,HORIZONTAL_ALIGNMENT_LEFT,-1,17).x<=1160:next_step+=goods
	return first+"\n"+next_step+"\n残した物　"+"・".join(names)+"\n場所　"+details+"\n"+delivery

# Both views use the same short label. Put the full reason or next step in
# the existing hover line and order book rather than adding a notification.
func crew_label(i:int)->String:
	var text:String=f.crew[i].status
	if text.ends_with("が必要です"):return text.trim_suffix("です")
	if text==f.jobs.state[i].warning and text.length()>10:
		return "道が通れない Q"
	return text

func work_hint(i:int)->String:
	var a:Dictionary=f.crew[i]
	var r=f.jobs.state[i]
	var text:String=a.status
	if text=="舟がいっぱい":return "舟が満載。駅で荷物を売ろう"
	if text=="集荷箱が満杯　運搬待ち":return "箱が満杯。運ぶ人が来るまで待とう"
	if text!="" and text==r.warning:return text
	if r.job.get("type")!="work" or r.hold or r.resting or a.policy=="逃げろ":return ""
	if text==f.jobs.TRANSIT:return "仲間が舟に届けるまで待とう"
	if text==f.jobs.TAKEN:return "仲間に任せて、別の場所を探そう"
	if text==f.jobs.COLLECTED or text==f.jobs.SCOUT:
		if r.job.has("amount"):return "素材を見つけると自動で再開"
		if r.job.role=="自由行動":return "発見で再開　別の場所で「自由に作業」"
		if text==f.jobs.SCOUT:return "この辺りで木や岩を探そう"
		return "発見で再開　別の場所で「近くで作業」"
	if r.reactive>=0 and (text.begins_with("追う　") or text.begins_with("攻撃　")):
		return "応戦中。安全になれば仕事に戻る"
	return ""

# Hovering uses the real backpack and wagon. Show the destination only if
# a delivery actually follows, never count this cargo as shipped stock.
func _cargo_hint(i:int)->String:
	var a:Dictionary=f.crew[i]
	var r=f.jobs.state[i]
	var contents:=PackedStringArray()
	for item in a.bag.ITEMS:
		var count:int=a.bag.count(item)+r.wagon.count(item)
		if count>0:contents.append("%s×%d"%[f.item_name(item),count])
	var hint:String="%s　HP %d　1枠60個　"%[a.name,ceili(a.hp)]
	var why:=work_hint(i)
	if not why.is_empty() and contents.is_empty():
		return hint+why if why.length()<=17 else a.name+"　"+why
	if contents.is_empty():return hint+"荷物なし　"+a.role
	if a.status=="舟がいっぱい":hint+="舟が満載 "
	elif a.status=="集荷箱が満杯　運搬待ち":hint+="箱が満杯 "
	elif r.resting or a.policy=="逃げろ":hint+="舟へ "
	elif r.hold:hint+="持ち歩き "
	elif r.loaded or r.unloading or r.job.get("type") in ["carrier","home"]:hint+="舟へ "
	elif r.haul:hint+="箱へ " if r.job.box!=f.jobs.NONE else "舟へ "
	return hint+"・".join(contents)

# Right-click addresses the checked cards. WASD always drives the pilot.
# Keep the warning off the world target and out of the notification slot.
func _move_hint():
	if f.selected or f.pending or f.drag or f.hover not in ["","dock","crew"]:return
	if f.mouse.y<65 or f.mouse.y>=614 or at(f.mouse)!="":return
	var shift:=Input.is_key_pressed(KEY_SHIFT)
	if f.clock>f.pointing_until and not shift:return
	var pending:=false
	var full:=false
	for i in f.crew.size():
		if not (f.mask & (1<<i)):continue
		var r=f.jobs.state[i]
		if r.job.get("type","") in ["work","carrier","home","fight"] or not r.queue.is_empty():pending=true
		if r.queue.size()>=12:full=true
	var who:String=scope()
	var dock:bool=f.hover=="dock" and not Input.is_key_pressed(KEY_CTRL)
	var hint:=""
	if pending:
		var order:="荷下ろし" if dock else "移動"
		if full:hint="予約がいっぱい　右クリックで指示を変更"
		elif shift:hint=who+"に"+order+"を予約　右クリック"
		else:hint=who+"の仕事を"+order+"に変更　Shift＋右で予約"
	elif f.mask!=1<<f.active:hint="WASD は"+f.crew[f.active].name+"　右クリックは"+who+"に指示"
	if not hint:return
	var tip:=Rect2(16 if not regions.has("inspect") else 286,571,446,35)
	if tip.grow(8).has_point(f.mouse):tip.position.x=768
	var tone:=GOLD if pending and (not shift or full) else MINT
	plate(tip,INK,tone)
	txt(tip.position+Vector2(6,24),hint,16,tone,int(tip.size.x)-12,HORIZONTAL_ALIGNMENT_CENTER)

func _top():
	plate(Rect2(16,14,246,49),INK,Color("af996a"))
	txt(Vector2(30,46),"翡翠の谷",19,GOLD)
	txt(Vector2(124,45),f.terrain.area(f.crew[f.active].pos),16,MINT,132)
	var msg:String=f.jobs.goal_text()
	if not msg:
		var where:String=f.terrain.area(f.crew[f.active].pos)
		msg={
			"舟の停泊地":"北は森、東は川。赤い旗の間を抜けよう",
			"翡翠の渓流":"北の飛び石は徒歩。荷車は広い木の橋へ",
			"滝裏の洞窟":"奥の結晶は手で運ぼう。荷車は入口まで",
			"水没遺跡内部":"島の天球儀を調べて荷車の帰り道を探そう",
			"巨木の森":"木の根元に寄ってみよう。近くで E を押すと調査",
			"巨骨の草原":"骨の下では足跡を探そう。動物は左クリックで観察",
			"双瀑の峡谷":"滝の奥へは鉄製ピッケルを持って進もう",
			"水没庭園の湖":"北東に湖を渡る道。水際のアーチを調べよう"
		}.get(where,"M で地図を開くと、歩いた土地へ戻れる")
	var tip:String=combat.hover()
	if tip:msg=tip
	if f.clock<f.until:msg=f.headline
	if not f.returning:
		for i in f.crew.size():
			if _card(i).has_point(f.mouse):msg=_cargo_hint(i)
	var alert:String=f.terrain.alert
	if not f.returning:_danger()
	if f.pending!="":msg=combat.hint()
	if f.returning:msg="荷物を持って舟へ移動中"
	plate(Rect2(272,14,528,49),INK,EDGE)
	txt(Vector2(284,46),msg,18,PAPER,504,HORIZONTAL_ALIGNMENT_CENTER)
	var observed:bool=f.read_sighting(not regions.has("block") and alert.is_empty())
	if not regions.has("block") and (alert or observed or f.clock-f.reported_at<2.8):
		var line:String=alert if alert else (f.sighting if observed else f.discovery)
		shown_place=f.sighting_at if observed else f.latest
		var r:=Rect2(321,71,430,36)
		plate(r,INK,CORAL if alert else MINT)
		txt(r.position+Vector2(6,24),line,16,CORAL if alert else MINT,417,HORIZONTAL_ALIGNMENT_CENTER)
		regions["block" if alert or not shown_place.is_finite() else "toward"]=r
	plate(Rect2(810,14,258,49))
	txt(Vector2(820,45),"舟",17,GOLD)
	for j in 3:
		var item:int=[I.WOOD,I.STONE,I.IRON_ORE][j]
		c.draw_texture_rect(FIG.View.ART[FIG.SHOW[item]],Rect2(850+j*72,24,29,29),false)
		txt(Vector2(881+j*72,45),str(f.warehouse.count(item)),18,PAPER,42)
	if f.returning:btn(Rect2(1079,14,185,49),"帰還をやめる　Q","cancel_back")
	else:btn(Rect2(1079,14,185,49),"舟へ戻る　›","back")
	_map(MINI,false)
	if f.returning:return
	regions["chart"]=MINI
	btn(Rect2(1163,153,101,38),"製作 K","craft",false,MINT,16)
	txt(Vector2(1081,176),"M　地図",14,PAPER)
	btn(Rect2(1163,196,101,36),"装備 V","equip",false,MINT,16)
	for k in f.terrain.bridges.size():
		var pos:Vector2=f.terrain.bridges[k]
		if not f.visible_at(pos) or k in f.terrain.built:continue
		var q:Vector2=f.screen(pos)
		if q.y>125 and q.y<620:
			plate(Rect2(q-Vector2(52,39),Vector2(104,30)),INK,GOLD)
			txt(q-Vector2(46,18),"橋をかける",16,GOLD)
	if f.pin.x>=0:
		var pos:Vector2=f.screen(f.pin).clamp(Vector2(75,130),Vector2(970,527))
		plate(Rect2(pos-Vector2(55,20),Vector2(110,31)),INK,CORAL)
		txt(pos+Vector2(-48,1),"印まで%d歩"%ceili(f.pin.distance_to(f.crew[f.active].pos)/32),15,CORAL)
# A hover shows physical stacks. The card itself stays legible in a party
# of four. Nothing here owns stock or pauses the ongoing harvest.
func _pack_preview(i:int):
	var b=f.crew[i].bag
	if b.total()==0 or f.pending!="" or f.selected!="" or f.drag:return
	var slots:Array=b.slots()
	var width:int=124+b.capacity()*60
	var p:=Vector2(maxf(14.,_card(i).get_center().x-width*.5),537)
	plate(Rect2(p,Vector2(width,70)),INK,MINT)
	txt(p+Vector2(12,29),"個人バッグ",17,GOLD,100)
	txt(p+Vector2(12,53),"1枠 %d個"%b.STACK,15,MINT,100)
	for j in b.capacity():
		var start:=p+Vector2(114+j*60,8)
		plate(Rect2(start,Vector2(54,54)),HUE)
		if j>=slots.size():continue
		var row:Array=slots[j]
		c.draw_texture_rect(ItemDB.tex(row[0]),Rect2(start+Vector2(9,0),Vector2(35,35)),false)
		txt(start+Vector2(1,49),str(row[1]),16,GOLD if row[1]==b.STACK else PAPER,52,HORIZONTAL_ALIGNMENT_CENTER)

func _bottom():
	for i in f.crew.size():
		var rect:=_card(i)
		var x:=rect.position.x
		var w:=int(rect.size.x)
		var a:Dictionary=f.crew[i]
		var r=f.jobs.state[i]
		var picked:bool=f.mask & (1<<i)
		var tone:=GOLD if i==f.active else MINT
		regions["scope%d"%i]=rect
		plate(rect,Color("214940") if picked else INK,tone if picked else EDGE)
		if picked:c.draw_rect(Rect2(x,616,w,4),tone)
		txt(Vector2(x+8,642),("✓ " if picked else "")+a.name,16,tone if picked else PAPER,w-55)
		txt(Vector2(rect.end.x-52,642),f.jobs.formation_role(i),14,MINT,48)
		var status:=crew_label(i)
		if r.job.has("leader") and not r.hold and not r.resting and r.reactive<0 and not r.assisting and r.warning=="" and a.policy!="逃げろ":
			status=a.role+" › "+f.crew[r.job.leader].name
		elif r.job.get("type")=="work" and not r.hold and not r.resting and a.policy!="逃げろ" and not r.assisting:
			if r.job.role=="自由行動":status="自由・"+status
			elif r.job.radius==f.jobs.RANGE:status="範囲・"+status
		if f.tactics.guarding(i):status="防御中"
		elif r.job.get("type")=="aid" and not r.hold and not r.resting and a.policy!="逃げろ" and not r.assisting and r.aid_target<0 and r.warning=="" and a.status!="回復経路なし":
			status="回復待機・"+f.tactics.patient_label(r.job.patients)
		txt(Vector2(x+8,665),status,15,CORAL if hazards[i]>=0 else PAPER,w-14)
		var bag=a.bag
		var free:int=bag.capacity()-bag.slots().size()
		var full:bool=bag.full() or (r.haul and r.job.get("box")==f.jobs.NONE and not r.job.has("amount"))
		var label:String="満杯" if full else ("空%d枠"%free if free else "同種のみ")
		var stance:String=f.tactics.policy(i)
		txt(Vector2(x+8,689),_headcount(i)+" "+label,14,GOLD if full else MINT,w-57)
		txt(Vector2(rect.end.x-49,689),stance,13,CORAL if stance in ["攻勢","退避"] else GOLD,42,HORIZONTAL_ALIGNMENT_RIGHT)
		c.draw_rect(Rect2(x+8,697,w-16,4),EDGE)
		c.draw_rect(Rect2(x+8,697,(w-16)*a.hp/100.,4),MINT if a.hp>30 else CORAL)

func _icon(i:int,p:Vector2,color:Color):
	match i:
		0:
			for d in [Vector2(-5,3),Vector2(5,3),Vector2(0,-5)]:c.draw_circle(p+d,3,color)
		1:
			c.draw_line(p+Vector2(-6,6),p+Vector2(6,-6),color,2)
			c.draw_polyline([p+Vector2(-3,-6),p+Vector2(6,-6),p+Vector2(6,3)],color,2)
		2:
			for dx in [-6,1]:
				c.draw_polyline([p+Vector2(dx,-6),p+Vector2(dx+5,0),p+Vector2(dx,6)],color,2)
		3:
			for dx in [-4,3]:c.draw_rect(Rect2(p+Vector2(dx,-6),Vector2(3,13)),color)
		4:
			c.draw_circle(p,8,color,false,1.5)
			c.draw_circle(p,3,color)

func _choice():
	var k:int=f.target
	var type:String=f.selected
	if type=="":return
	if type=="lost":
		var area:=Rect2(264,530,752,74)
		plate(area,INK,EDGE)
		txt(Vector2(280,560),f.lost_name+"が見えなくなった",18,GOLD,614)
		txt(Vector2(280,588),"近くで姿が見えたら、E かクリックで選び直そう",16,MINT,614)
		btn(Rect2(918,546,84,43),"閉じる","unselect",false,MINT,16)
		regions["choice_bg"]=area
		return
	var title:=""
	var sub:=""
	var action:="集める"
	var eat:=false
	var escort:=false
	var food_ready:=false
	var food_label:="餌を渡す　F"
	var primary:=true
	var worker:=_feeder()
	var who:String=scope()
	var method:=""
	match type:
		"gate":
			title=f.route_title(f.route_choice)
			sub="旗の間を抜けて、先の道まで歩きます"
			action="通る"
		"node":
			var n=f.nodes.all[k]
			title=n.name+"　"+f.item_name(n.item)+" ×"+str(n.amount)
			method=f.panel.MODE[f.mode]
			if f.mode in [1,3,4]:
				var plan:Dictionary=f.jobs.auto_plan(k,f.mode)
				worker=plan.pick
				sub=plan.blocked
				who=f.crew[worker].name
				if sub!="":
					who="条件"
					action="確認"
					primary=false
				elif plan.solo:method="１人で運ぶ"
				elif f.mode in [3,4]:
					who="２人で"
					if plan.box<0:method="箱なし・手分け"
			elif f.mask & (f.mask-1) and f.mode==0:
				# One site takes one worker even if both cards are selected.
				who="１人で"
			if sub=="":sub=f.nodes.reason(k,worker)
			if n.get("keystone",false) and not f.scenery.opened:
				if sub=="":sub="耐久 %d/%d　壊すと荷車の近道が開く"%[n.hp,n.maximum]
				elif n.known and f.pick(worker)<n.tier:sub="鉄製ピッケルで壊すと荷車の近道が開く"
			elif sub=="":sub="耐久 %d / %d"%[n.hp,n.maximum] if not n.loose else "地面に落ちています"
		"mob":
			var m=f.wild.all[k]
			title=f.wild.animal_heading(k)
			sub=f.wild.explain(k)
			action="攻撃"
			var foods:Array=f.wild.foods(k)
			eat=not foods.is_empty()
			if eat:
				var reason:String=f.wild.feed_reason(k,worker)
				var feeder:int=f.wild.weakener(k)
				if feeder>=0:
					var name:String=f.crew[feeder].name
					sub="なつき %d％　攻撃は%sだけ"%[m.bond,name]
					if m.state in f.wild.BATTLE or m.state in ["alert","chase","feed"]:
						sub+="　"+f.wild.LABEL[m.state]
					if f.mask & (1<<feeder):
						who=name
					else:
						who="攻撃"
						action="条件を見る"
				elif f.wild.gauge(k)>0:sub+="　なつき %d％"%f.wild.gauge(k)
				if not reason.is_empty():
					food_label="餌の条件を見る"
					if f.wild.protected>=0:food_label="餌を渡し中"
					elif m.kind=="neck" and not m.studied:food_label="観察後に餌"
					elif m.kind=="bug" and m.hp>=m.max_hp:food_label="弱らせてから餌"
				else:
					food_ready=foods.any(func(row):return f.stock(row.item)>0)
					if not food_ready:food_label="餌の在庫を見る"
					elif feeder>=0:food_label=f.crew[worker].name+"が餌　F"
				primary=m.kind!="neck" and not food_ready and m.bond==0
			if not f.jobs._valid_mob(k):action=""
			if m.tamed and not m.dead:
				title=m.name+"　誰についていく？"
				escort=true
		"dock":
			title="停泊中のハコ舟"
			sub="荷物を降ろして、ここで待つ"
			action="舟へ"
		"point":
			title="ここへ移動"
			sub="右クリックならすぐに向かいます"
			action="行く"
		"bridge":
			title="川の渡し場"
			sub=f.build_hint(false)
			action="橋を作る"
		"box":
			title="荷物をまとめる箱　%d個"%f.boxes[k].bag.total()
			sub="荷車で舟に届けます"
			action="運ぶ"
	var bg:=Rect2(264,530,752,74)
	plate(bg,INK,EDGE)
	txt(Vector2(280,560),title,18,GOLD,342)
	txt(Vector2(280,588),sub,16,MINT,348)
	var key:="work_issue" if type=="node" and not primary else "exec"
	if action:btn(Rect2(630,546,159,43),who+"　"+action,key,primary,GOLD,16)
	if method:btn(Rect2(798,546,145,43),"Q　"+method,"method",false,MINT,15)
	if eat:btn(Rect2(798,546,145,43),food_label,"feed",food_ready,MINT,16)
	if escort:
		var lead:int=f.wild.all[k].get("escort",-1)
		btn(Rect2(630,546,72,43),"操作中","escort.-1",lead==-1,MINT,15)
		var width:=floori(242./f.crew.size())
		for i in f.crew.size():
			btn(Rect2(706+i*width,546,width-4,43),f.crew[i].name,"escort.%d"%i,lead==i,MINT,15)
	btn(Rect2(952,546,50,43),"×","unselect")
	regions["choice_bg"]=bg
func _modal():
	c.draw_rect(Rect2(0,0,1280,720),Color("06151ab0"))
	if f.menu=="orders":
		f.panel.draw(c)
	elif f.menu=="fieldbook":
		book.draw(self)
	elif f.menu=="chart":
		plate(Rect2(169,26,942,668))
		txt(Vector2(194,68),"旅の地図　%d 地域　歩いた広さ %.1f％"%[f.places.size(),f.fog.total*100./22600],21,GOLD)
		var count:int=f.wild.notebook.clues.size()
		btn(Rect2(620,39,180,41),"野帳　手がかり %d"%count if count else "生き物の野帳","open_book",false,MINT,17)
		btn(Rect2(810,39,142,41),"探した所" if wide else "谷全体","scale")
		btn(Rect2(961,39,126,41),"戻る","close")
		_map(MAP,true)
		regions["map"]=MAP
		txt(Vector2(192,633),"白は操作中　緑は仲間　■ 舟　▲ 見つけた出入口",16,MINT)
		txt(Vector2(192,666),"歩いた場所を押して見る。Shift＋クリックで目印",16)
		btn(Rect2(657,628,146,44),"今いる所に印","pin")
		btn(Rect2(812,628,113,44),"印を消す","clear")
		btn(Rect2(935,628,148,44),"舟を見る","me")
		var who:String=scope()
		plate(Rect2(1113,26,162,668))
		txt(Vector2(1123,63),who+"に指示",17,GOLD,148)
		txt(Vector2(1123,92),"歩いて戻る",18,MINT,148)
		var y:=109
		var order:=["舟の停泊地","翡翠の渓流","巨木の森","巨骨の草原","双瀑の峡谷","滝裏の洞窟","水没庭園の湖","水没遺跡内部"]
		for name in f.places:
			if name not in order:order.append(name)
		var known:=order.filter(func(a):return f.places.has(a) and f.discovered(f.places[a]))
		var pages:=maxi(1,ceili(known.size()/8.))
		map_page=map_page%pages
		for area in known.slice(8*map_page,8*map_page+8):
			btn(Rect2(1121,y,146,47),area,"walk."+area,false,MINT,16)
			y+=53
		if pages>1:btn(Rect2(1121,537,146,42),"次へ　%d / %d"%[map_page+1,pages],"more_places",false,GOLD,16)
		txt(Vector2(1125,607),"発見した場所の",15,PAPER,142)
		txt(Vector2(1125,629),"入口に向かう",15,PAPER,142)
		txt(Vector2(1125,661),"地図は見るだけ",15,GOLD,142)
		_notes()
	elif f.menu=="return":
		plate(Rect2(367,240,546,222))
		txt(Vector2(401,294),"全員で舟へ戻りますか？",24,GOLD)
		txt(Vector2(401,330),"荷物を運び、駅で旅を保存できます。箱はここに残ります。",16)
		txt(Vector2(401,357),"舟に着くまでは、帰還をやめて仕事を再開できます。",16,MINT)
		btn(Rect2(401,380,215,50),"探索を続ける","close")
		btn(Rect2(652,380,217,50),"駅へ戻る","yes",true)
	elif f.menu=="food":
		plate(Rect2(360,185,560,345))
		var animal:Dictionary=f.wild.all[f.target]
		txt(Vector2(389,233),f.crew[_feeder()].name+"が"+animal.name+"に渡す　時間停止中",20,GOLD,508)
		if animal.kind=="bug":
			txt(Vector2(389,430),"次に攻撃できるのは、最後に餌を渡した人だけです",17,MINT,508)
		for j in f.wild.foods(f.target).size():
			var row=f.wild.foods(f.target)[j]
			var n:int=f.wild.gauge(f.target)
			var food:int=f.stock(row.item)
			btn(Rect2(390,263+70*j,500,55),"%s　残り%d　　なつき %d → %d％"%[row.label,food,n,n+row.gain],"offer%d"%row.item,food>0,MINT)
		btn(Rect2(577,454,126,44),"戻る","close")

func draw(canvas:Node2D):
	c=canvas
	regions.clear()
	drawn_menu=f.menu
	if f.menu!="":
		_modal()
		return
	if not f.returning:combat.field(self)
	if f.pending=="area" and f.hover=="node" and f.hover_id>=0:
		c.draw_arc(f.screen(f.nodes.all[f.hover_id].pos),f.jobs.RANGE*f.zoom,0,TAU,96,MINT,2.)
	if not f.returning:combat.commands(self)
	if f.drill:
		hazards.resize(f.crew.size())
		for i in f.crew.size():hazards[i]=f.jobs.danger_for(i)
		f.drill.top(self)
	else:_top()
	if f.returning:return
	_bottom()
	_choice()
	if not f.drill:_journey()
	for i in f.crew.size():
		if _card(i).has_point(f.mouse):_pack_preview(i)
	var j:int=f.scenery.within()
	if j>=0 and not f.selected:
		var first:bool=not (f.scenery.examined & (1<<j))
		btn(Rect2(22,546,248,44),f.scenery.TITLES[j]+("　E" if first else "  ✓"),"inspect",first,MINT,17)
	if not f.drill:_move_hint()
	if f.clock<f.scenery.note_until and not regions.has("block") and not regions.has("toward"):
		var line:String=f.scenery.last_note
		plate(Rect2(290,73,694,36))
		txt(Vector2(298,98),line,18,MINT,678,HORIZONTAL_ALIGNMENT_CENTER)
		regions["block"]=Rect2(290,73,694,36)
	if f.hover=="dock" and not f.selected and not Input.is_key_pressed(KEY_CTRL):
		var point:Vector2=f.screen(f.BASE-Vector2(60,98))
		var tip:=_field_tip("舟で荷下ろし",point)
		plate(tip,INK,GOLD)
		txt(tip.position+Vector2(6,23),"舟で荷下ろし",16,GOLD,int(tip.size.x)-12,HORIZONTAL_ALIGNMENT_CENTER)
	if f.hover=="gate" and not f.selected:
		var routes:Array=f.terrain.passes.exits(f.crew[f.active].pos)
		if f.hover_id>=0 and f.hover_id<routes.size():
			var door:Dictionary=routes[f.hover_id]
			var tip:=Rect2(f.mouse.clamp(Vector2(130,137),Vector2(1140,584))-Vector2(123,65),Vector2(246,42))
			plate(tip,INK,GOLD)
			txt(tip.position+Vector2(6,27),f.route_title(door),16,GOLD,234,HORIZONTAL_ALIGNMENT_CENTER)
			var a:Vector2=f.screen(door.pos)
			for k in 3:
				var tip_pt:Vector2=a+door.dir*(k*15.+fmod(f.clock*23.,15.))
				var left:Vector2=door.dir.orthogonal()*7.
				c.draw_polyline(PackedVector2Array([tip_pt-door.dir*7.+left,tip_pt,tip_pt-door.dir*7.-left]),GOLD,3.)
	if f.hover in ["mob","node"] and f.selected=="":
		var obj:Dictionary=(f.wild.all if f.hover=="mob" else f.nodes.all)[f.hover_id]
		var title:String=obj.name
		if f.hover=="mob":
			if f.underfoot_food(obj,f.mouse)>=0:title+="　左で選ぶ・右で肉を拾う"
			elif f.inspect_first(obj):title+="　右で選ぶ"
		var tip:=_field_tip(title,f.screen(obj.pos))
		plate(tip)
		txt(tip.position+Vector2(6,23),title,16,GOLD,int(tip.size.x)-12,HORIZONTAL_ALIGNMENT_CENTER)

# Anchor at the feet. Keep the name clear of health bars, the intervention
# buttons, the minimap, and the controls used to inspect scenery.
func _field_tip(title:String,foot:Vector2)->Rect2:
	var width:=clampi(ceili(f.font.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,16).x)+20,126,338)
	var left:=clampf(roundf(foot.x-width*.5),10.,1270.-width)
	var top:=maxf(132.,roundf(foot.y+20.))
	if left+width>1064. and top<194.:top=194.
	if top>570. or (left<280. and top>508.):
		# Near the lower HUD use the side facing into the play area.
		left=roundf(foot.x)+84 if foot.x<640 else roundf(foot.x)-84-width
		top=clampf(roundf(foot.y)-34.,198.,570.)
		if left<280.:top=minf(508.,top)
	return Rect2(clampf(left,10.,1270.-width),top,width,33)

var crossed_at:=-5.0
var previous:=""
var current:=""
var map_page:=0

func entered(source:String,destination:String):
	previous=source
	current=destination
	crossed_at=f.clock

func _routes(view:Rect2,r:Rect2,full:bool):
	# Only exits seen on foot. On the local map a cut through a ridge is
	# easier to read than another label; the notebook offers a closer look.
	var seen:=[]
	for gate in f.terrain.passes.exits(f.crew[f.active].pos):
		if not view.has_point(gate.pos) or not f.discovered(gate.pos):continue
		var pt:Vector2=r.position+(gate.pos-view.position)/view.size*r.size
		if seen.any(func(a):return a.distance_squared_to(pt)<55.):continue
		seen.append(pt)
		var axis:Vector2=gate.dir
		var locked:bool=gate.sluice and not f.terrain.sluice
		var side:=axis.orthogonal()*(5. if full else 3.)
		var tri:=PackedVector2Array([pt+axis*6.,pt+side-axis*3.,pt-side-axis*3.])
		c.draw_colored_polygon(tri,CORAL if locked else GOLD)
		c.draw_line(pt-side-axis*3.,pt+side-axis*3.,INK,1.5)

func _journey():
	if f.tracking and f.clock-crossed_at<1.85 and not f.selected and f.clock>=f.scenery.note_until and not regions.has("block") and not regions.has("toward"):
		var w:=364
		var r:=Rect2(640-w/2,78,w,36)
		plate(r,Color("142e32e8"),GOLD)
		txt(r.position+Vector2(4,24),previous+"　→　"+current,16,GOLD,w-8,HORIZONTAL_ALIGNMENT_CENTER)
		regions["block"]=r
	# In a remote view, avoid a surprise order to the crew below the camera.
	if not f.tracking:
		btn(Rect2(23,75,224,40),"見回し中　仲間へ戻る","resume_view",false,MINT,16)

func _headcount(who:int)->String:
	var worker:Dictionary=f.crew[who]
	var current_bag=f.jobs.cargo_pack(who)
	var qty:int=current_bag.total()
	if current_bag!=worker.bag:qty+=worker.bag.total()
	return ("車 " if f.jobs.using_cart(who) else "荷 ")+str(qty)

# Field notes summarize only the last sighting in a named, visited basin.
# The moving map never queries present stock, spawn positions or regeneration.
var last_book:=""
var notes:Dictionary={}
var last_lookup:=-1.
const HIKER={
	"舟の停泊地":["すぐ届けるなら","舟のそばの岩へ","旗を押すと移動"],
	"翡翠の渓流":["飛び石は徒歩","増水なら南の橋","浅瀬は磯靴で"],
	"巨木の森":["大きな根の下に","小さな足跡","近づいて E"],
	"巨骨の草原":["骨の下は近道","獣を避けるなら","南の曲がり道"],
	"双瀑の峡谷":["吊り橋は風に注意","急がず回るなら","南の坂へ"],
	"滝裏の洞窟":["荷車は滝の外へ","結晶は手運び","落ち着いて帰ろう"],
	"水没庭園の湖":["石畳は西から","浅瀬は磯靴で","東は水門の先"],
	"水没遺跡内部":["天球儀を回して","荷車の道を開く","近づいて E"]
}
func _notes():
	var area:String=f.terrain.area(f.crew[f.active].pos)
	for key in regions:
		if key.begins_with("walk.") and regions[key].has_point(f.mouse):
			area=key.substr(5)
			break
	if area!=last_book or f.clock!=last_lookup:
		last_book=area
		last_lookup=f.clock
		notes.clear()
		for node in f.nodes.all:
			if not node.known or node.loose or f.terrain.area(node.pos)!=area:continue
			if not notes.has(node.item):notes[node.item]=0
			notes[node.item]+=1
	plate(Rect2(6,26,160,668))
	txt(Vector2(18,61),"野帳　見たもの",16,GOLD)
	txt(Vector2(18,93),area,17,PAPER,140)
	txt(Vector2(18,121),"素材と発見場所の数",14,MINT)
	var y:=132
	for item in notes:
		var r:=Rect2(14,y,144,41)
		c.draw_rect(r,Color("193a3d"))
		c.draw_texture_rect(GameData.item_tex(item),Rect2(19,y+7,27,27),false)
		txt(Vector2(48,y+26),f.item_name(item),15,PAPER,80)
		txt(Vector2(124,y+26),str(notes[item]),15,GOLD,29,HORIZONTAL_ALIGNMENT_RIGHT)
		y+=45
		if y>=452:break
	if notes.is_empty():txt(Vector2(19,168),"まだ記録なし",16,PAPER,134)
	c.draw_line(Vector2(17,490),Vector2(150,490),EDGE)
	var yy:=520
	for line in HIKER.get(area,["赤い旗は道しるべ","旗を押すと","先へ進めます"]):
		txt(Vector2(18,yy),line,15,MINT,138)
		yy+=25
	txt(Vector2(18,620),"右の地名に",15,GOLD)
	txt(Vector2(18,644),"カーソルを置いて",15,PAPER)
	txt(Vector2(18,668),"記録を切り替え",15,PAPER)

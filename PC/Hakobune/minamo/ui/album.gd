extends "res://minamo/ui/trial.gd"
## Each resident has 96 studio angles. Only the 8 real game directions are
## used for the actions and the live study in the lower box.
# db33a853 quarry_mining_visual.gd original pose order at 24fps.
const OLD_POSES=[0,0,0,0,1,1,1,2,2,2,2,2,2,3,4,4,4,5,5,6,6,7,7,7]
const STRIKE=14./24.
# 32 distinct poses in one second, sampled around the adopted contact at F14.
static func pick_time(t:float):
	return .5*t/STRIKE if t<STRIKE else .5+.5*(t-STRIKE)/(1.-STRIKE)
var who:=0
var angle:=36.0
var twirl:=false
var motion:=0
var gait:=0.
var flip_page:=0
var dragging:=false
var spin_origin:=0.
var spin_mode:=false
var strips:Dictionary={}
var inserts=preload("res://minamo/ui/folio.gd").new()
var latest:Array[String]=[]
func movement(idx:int,dir:int,clip:int,step:int):
	var key=Folk.KIND[idx]+"_"+str(dir)+"_"+str(0 if clip==1 else ((3 if clip==3 else 1)+int(step/16)))
	return page_image(key)
func page_image(key:String):
	if not strips.has(key):
		var bytes=inserts.bytes_for(key)
		if bytes.is_empty():return null
		var source=Image.new()
		if source.load_webp_from_buffer(bytes)!=OK:
			push_warning("Cannot decode movement strip "+key)
			return null
		strips[key]=ImageTexture.create_from_image(source)
	if latest.has(key):latest.erase(key)
	latest.append(key)
	while latest.size()>4:strips.erase(latest.pop_front())
	return strips[key]
func facing()->int:return posmod(roundi(angle/12.),8)
func album_advance(dt):
	if twirl and not dragging:angle=fposmod(angle+dt*14.,96.)
	gait=fposmod(gait+dt/([3.,Folk.TEMPO[who],Folk.TASK[who],1.][motion]),1.)
func open_lid(r:Rect2,heading:String,logo:String):
	paper(r)
	img(logo,Vector2(r.position.x+53,r.position.y+45),45)
	tx(heading,area(r.position.x+90,r.position.y+13,r.size.x-198,59),28,INK,-1,BOOK)
	button("close","閉じる",area(r.end.x-135,r.position.y+19,109,49),"dark","",19)
	starline(r.position.x+23,r.end.x-23,r.position.y+83,FAINT)
func album():
	draw_texture(pic("res://minamo/ui/folio_long.png" if tall else "res://minamo/ui/folio.png"),Vector2.ZERO)
	if tall:slot(-1.,-16.,.948)
	tx("ミナモの住人帳",area(77,51,252,46),23,TEA,-1,BOOK)
	tx("出会い  "+str(seen(s.visitors))+" / 5",area(406,53,192,43),18,FAINT,1)
	var h=Vector2(337,305)
	var bg=area(74,120,525,361)
	var elapsed=pick_time(gait) if motion==3 else gait
	var position_id=posmod(roundi(angle),96)
	var pose_number=position_id
	var patch:Texture2D
	var shade:Texture2D
	var tile=Vector2(144,80)
	var shade_slot=Vector2.ZERO
	if motion!=0 and not dragging:
		pose_number=floori(elapsed*(16. if motion==1 else 32.))
		patch=movement(who,facing(),motion,pose_number)
		var slot_no=1 if motion==1 else ((4 if motion==3 else 2)+int(pose_number/16))
		shade=plate.people.texture(who,slot_no,true)
		shade_slot=Vector2(pose_number%16,facing())
	else:
		patch=page_image(Folk.KIND[who]+"_spin_"+str(position_id/16))
		shade=pic("res://minamo/portrait/"+Folk.KIND[who]+"_ground.png")
		shade_slot=Vector2(position_id%12,int(position_id/12))
	var street_detail=patch==null or shade==null
	if street_detail:
		# A missing optional pack never replaces or alters a character asset.
		# The exact frames on the street and the smaller live preview are shared.
		var clip=0 if dragging else motion
		plate.people.draw_visitor(self,who,Vector2(h.x,362.),facing(),clip,elapsed,1.95,Color.WHITE,.85)
		tx("街と同じ素材",area(194,133,286,36),17,TEA)
	else:
		var w=patch.get_width()/4.
		var cell=Rect2(Vector2(pose_number%4,int(pose_number/4)%4)*w,Vector2(w,w))
		var dim=[411.,379.,348.,391.,343.][who]
		var loc=Vector2(h.x,[298,304,306,271,277][who])
		if motion==3 and not dragging:
			dim=314.
			loc.y=266
		# Anchor the contact and shadow to the very same projection as the mesh.
		var foot=loc+Vector2(0.,dim*(628./896.-.5))
		var scale_shadow=dim*1472./(192.*896.)
		var dest=Rect2(foot-Folk.SHADOW*scale_shadow,tile*scale_shadow)
		var crop_shadow=dest.intersection(bg.grow(-5))
		var uv=Rect2(shade_slot*tile+(crop_shadow.position-dest.position)/scale_shadow,crop_shadow.size/scale_shadow)
		var shadow_width=dim*(.63 if who>=3 else .42)
		draw_texture_rect(plate.people.spot,area(foot.x-shadow_width*.5,foot.y-14,shadow_width,34),false,Color(1,1,1,.42))
		draw_texture_rect_region(shade,crop_shadow,uv,Color(1.,1.,1.,.66))
		draw_texture_rect_region(patch,Rect2(loc-Vector2.ONE*dim*.5,Vector2.ONE*dim),cell)
	blip("spin",bg,"左右にドラッグして回す",PackedVector2Array(),false)
	tx(["立体見本","移動",Folk.ACTION[who],"採掘"][motion],area(94,130,138,36),18,TEA,-1)
	tx(Folk.DIRS[facing()],area(473,130,106,36),19,TEA,1)
	button("ccw","<",area(91,269,57,74),"paper")
	button("cw",">",area(525,269,57,74),"paper")
	tx("左右にドラッグで回転",area(103,428,246,44),18,TEA,-1)
	button("twirl","回転を止める" if twirl else "自動で回す",area(414,416,167,50),"sea" if twirl else "dark","",18)
	for i in 5:
		var id="folk:"+str(i)
		var x=74+i*107
		var r=area(x,495,97,109)
		var active=i==who
		pill(r,SEA if active else (LIGHT if over(id) else PEARL),HONEY if active else (TEA if over(id) else THIN),2,8)
		var crop=area(x-2,479,103,103)
		draw_texture_rect(pic("res://minamo/portrait/"+Folk.KIND[i]+".png"),crop,false)
		var label=Folk.NAMES[i] if i<=2 else ("キャリー" if i==3 else "エコ")
		tx(label,area(x+3,566,91,32),17,PEARL if active else TEA,0)
		blip(id,r)
	tx("拡大原画は Minamo-Motion.zip に収録" if street_detail else "絵を選ぶと、その住人をじっくり見られます",area(68,613,547,48),18,TEA)
	if tall:
		slot(-570.,613.,.948)
	var col=671.
	tx(Folk.NAMES[who],area(col,51,335,52),31,INK,-1,BOOK)
	tx(Folk.ROLES[who],area(col+1,105,473,36),19,TEA,-1)
	button("close","閉じる",area(1084,54,123,51),"dark","",19)
	para(Folk.HINTS[who],area(col+5,157,523,68),20,INK,-1,2,28)
	for j in 8:
		var id="face:"+str(j)
		var xx=col+j*67
		var active=j==facing()
		var small=area(xx,242,63,101)
		pill(small,PINE if active else (LIGHT if over(id) else Color("e7cb91")),OCHRE if active or over(id) else THIN,1,6)
		plate.people.draw_visitor(self,who,Vector2(xx+32,304),j,0,0.,.59,Color.WHITE,.68)
		tx(Folk.DIRS[j],area(xx+1,311,60,26),16,LIGHT if active else INK)
		blip(id,small)
	var d=facing()
	var xy=Vector2(1080,491)
	# A static original beside the live, directional sprite; no mirror maps.
	tx(("元の採掘" if motion==3 else "原画のドット") if who==0 else "街の倍率",area(681,385,244,33),18,TEA)
	tx(("立体版の採掘" if motion==3 else "今回の街での姿") if who==0 else "動きの拡大",area(954,385,237,33),18,TEA)
	if motion==3:
		var frm=mini(23,floori(gait*24.))
		var clip=area(160*OLD_POSES[frm],128*posmod(4-d,8),160,128)
		draw_texture_rect_region(pic("res://minamo/people/quarry.png"),area(743,398,140,112),clip)
		tx("既存の採掘絵  8ポーズ",area(678,504,250,32),16,TEA)
	elif who==0:
		var src=Rect2(0,posmod(4-d,8)*96,96,96)
		draw_texture_rect_region(pic("res://minamo/people/original.png"),area(731,390,144,144),src)
		tx("既存の待機絵  1.5倍",area(678,504,250,32),16,TEA)
	else:
		plate.people.draw_visitor(self,who,Vector2(805,491),d,motion,gait,.72,Color.WHITE,.86)
		tx("通常表示",area(681,504,244,32),16,TEA)
	plate.people.draw_visitor(self,who,xy-Vector2(0,8 if motion==3 else 0),d,motion,elapsed,(.77 if motion==3 else .89) if who==0 else 1.,Color.WHITE,.76)
	tx((("採掘見本" if motion==3 else "通常の約1.2倍") if who==0 else "拡大表示")+" ・ "+Folk.DIRS[d],area(951,504,246,32),16,TEA)
	var span=134 if who==0 else 179
	for j in (4 if who==0 else 3):
		button("act:"+str(j),["待機","移動",Folk.ACTION[who],"採掘"][j],area(col+span*j,554,span-8,50),"sea" if j==motion else "light","",19)
	button("to:"+Folk.HOME[who],PLACARD[Folk.HOME[who]]+"を訪ねる",area(col,613,529,49),"gold",Folk.HOME[who],20)
func cargo():
	shade_all()
	if tall:
		open_lid(area(9,20,622,1238),"積み荷と装備","bag")
		slot(-110.,-21.,1.1)
	else:open_lid(area(104,33,1072,654),"ハコ舟の積み荷と装備","bag")
	var x=135.
	var y=145.
	tx("品物",area(x,127,200,44),23,INK,-1,BOOK)
	tx("重さ   %d / %d"%[economy.mass(),C.CAPACITY],area(x+286,127,225,44),19,TEA,1)
	var i=0
	for k in C.ITEM_NAMES.keys():
		var p=Vector2(x+(i%2)*264,180+int(i/2)*63)
		var r=Rect2(p,Vector2(257,58))
		pill(r,Color("faeac4"),THIN,1,7)
		img("@"+k,p+Vector2(27,29),42)
		tx(C.ITEM_NAMES[k],area(p.x+53,p.y,153,58),18,TEA if s.bag[k]==0 else INK,-1)
		tx(str(s.bag[k]),area(p.x+209,p.y,35,58),19,INK,1)
		i+=1
	gauge(area(x,574,511,16),float(economy.mass())/C.CAPACITY,PINE if economy.mass()<308 else OCHRE)
	tx("取扱い中の依頼なし" if s.order=="" else ("納品用に取り置き    "+Ledger.label(s.order)+"  "+str(mini(s.bag[s.order],C.ORDER_COUNT))+" / 6"),area(x,599,517,46),18,TEA,-1)
	if tall:
		slot()
		starline(42,598,702,OCHRE)
		slot(-664.,581.,1.06)
	else:draw_line(Vector2(683,140),Vector2(683,640),THIN,2.)
	x=715
	tx("舟の状態",area(x,127,235,44),23,INK,-1,BOOK)
	tx(money(s.credits),area(x+243,127,174,44),21,TEA,1)
	for j in 4:
		var k=C.PARTS.keys()[j]
		y=177+j*40.
		var val=s.fuel if k=="fuel" else s.parts[k]
		tx(C.PARTS[k],area(x,y,132,38),19,INK,-1)
		gauge(area(x+130,y+11,234,16),val*.01,PINE if val>=25 else ROUGE)
		tx(str(val),area(x+371,y,52,38),19,TEA,1)
	starline(x,x+419,349,FAINT)
	var st=economy.stats()
	tx("装着中の改造",area(x,353,264,43),22,INK,-1,BOOK)
	var j=0
	for k in C.MODS:
		var ix=x+j%2*217
		var r=area(ix,403+int(j/2)*47,206,41)
		pill(r,MOSS if s.mods[k] else Color("e5c790"),THIN,1,6)
		tx(C.MODS[k].name,r,18,LIGHT if s.mods[k] else FAINT)
		j+=1
	tx("緑が装着済み",area(x,491,419,31),16,TEA,1)
	tx("防御  %d  ・  最高速  %d  ・  燃料消費  %s%%"%[st.defense,st.speed,Ledger.value(st.fuel_rate)],area(x,531,425,39),18,INK,-1)
	button("to:market","商店へ",area(x,590,207,56),"sea","market")
	button("to:garage","車庫へ",area(x+220,590,207,56),"sea","garage")
func actor_colour(r:Rect2):
	var label="人物を元の色で見る" if street.actors_lit else "人物に街の光を当てる"
	button("castshade",label+("" if tall else "   V"),r,"sea","eye",24 if tall else 19)
func period():
	shade_all()
	open_lid(area(223,128,834,463),"街の明かり","clock")
	tx("今は  "+Ledger.date_of(s.time),area(283,227,710,42),24,INK,0,BOOK)
	tx("見た目だけを切り替えます。舟の時計は進みません。",area(259,280,762,49),20,TEA)
	for i in 4:
		var r=area(266+i*191,356,174,78)
		button("sky:"+str(i),LIGHT_NAMES[i],r,"sea" if i==sky else "paper",["clock","star","mill","inn"][i],20)
	tx("宿や旅で時間を進めると、時計に合わせて街の灯りが変わります。",area(260,467,760,43),19,TEA)
	if here=="water":actor_colour(area(411,516,458,53))
	else:tx("見た目の指定は、ゲームを閉じると元に戻ります。",area(260,514,760,39),17,TEA)
func instructions():
	shade_all()
	open_lid(area(198,59,884,602),"水輪市ミナモの歩き方","map")
	var entries=[
		["mill","WASD・矢印キーで歩く　 Shift で早足　 入口で E を押すと入店"],
		["people","道や建物を押して移動。C で交代。歩いているロボットを押すと住人帳が開きます。"],
		["garage","水車工房で拾った木材と石を持って、車庫で給油機を復旧しましょう。"],
		["map","G で施設・散策を選択。地図の道にも印を置けます。M は店内へ直行。"],
		["eye","1・2・3　倍率　　 L　光　　 X　透かし　　 V　元の色　　 H　表示を隠す"]]
	for i in entries.size():
		var y=151+i*49
		img(entries[i][0],Vector2(256,y+27),38)
		tx(entries[i][1],area(299,y,733,52),20,INK,-1)
	if here=="water":
		for i in 3:
			var active=[precision,street.study==1,street.study==2][i]
			var label=["F2　計測","F3　通れる道","F4　立体比較"][i]
			button(["study:3","study:1","study:2"][i],label,area(232+274*i,414,264,49),"light" if active else "sea","",18)
	else:starline(230,1050,433,OCHRE)
	tx("Esc 戻る　 G 道順　 B 積み荷　 R 住人帳　 車庫で P 入庫図",area(230,468,820,52),19,TEA)
	button("mute","音を出す" if muted else "音を消す",area(232,531,209,57),"sea")
	button("save","記録する",area(451,531,210,57),"dark")
	button("reset","試作を初めから",area(671,531,372,57),"rust")
	tx("この試作だけに自動保存します。価格・配置・旅の条件は仮設定です。",area(231,596,813,43),17,TEA)
func reset_notice():
	shade_all()
	paper(area(284,168,712,388))
	tx("この街の記録を作り直しますか？",area(310,194,660,63),27,INK,0,BOOK)
	starline(325,955,267,OCHRE)
	para("この試作の所持金・改造・訪問記録が最初に戻ります。\n本編や以前の街の記録には影響しません。",area(321,293,638,116),20,TEA,0,3,33)
	button("close","やめる",area(331,453,300,65),"sea")
	button("confirm_reset","初めから遊ぶ",area(650,453,289,65),"rust")

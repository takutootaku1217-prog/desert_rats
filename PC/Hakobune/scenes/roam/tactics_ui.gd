extends RefCounted
## The overlay draws in HUD coordinates. Positions are decided once by the
## same terrain-aware planner used on release, never by the drawing layer.
const BLUE:=Color("91dbfa")
const GREEN:=Color("91ffc3")
const RED:=Color("ff9074")
const DARK:=Color("0c2429")
const GOLD:=Color("ffcf76")
const HELP:={
	"attack":"攻撃先をクリック・敵を左ドラッグで順番に指定",
	"aid":"回復先をクリック・左ドラッグで複数指定",
	"policy":"選択した仲間の戦闘方針",
	"area":"同じ素材を集める中心を左クリック",
	"follow":"追従先の仲間を左クリック",
	"guard":"護衛する仲間を左クリック"}
var f
var u:
	get:return f.ui
var c:Node2D

func _init(field):
	f=field

func hint()->String:
	return HELP.get(f.pending,"")+"　Esc 取消"

# Reuse the existing headline on hover instead of a permanent help row.
func hover()->String:
	if f.drag or f.pending!="":return ""
	match f.ui.at(f.mouse):
		"policy":return "戦闘方針　選択中の仲間にまとめて設定"
		"attack":return "T　攻撃する相手を指定。囲むと１体ずつ集中攻撃"
		"aid":return "R　保健担当が指定した仲間を継続回復"
		"brace":return "B　攻撃の予告に合わせて自動防御" if f.tactics.automatic else "G　構えて次の１撃を軽減"
		"defense":return "手動 A ／ 自動 B　切替で演習をリセット" if f.drill else "防御方式を全員切替　A 手動 ／ B 自動"
		"stay":return "現在位置を守る。右ドラッグで複数人を配置"
	return ""

func act(key:String)->bool:
	if f.drill and f.drill.act(key):return true
	match key:
		"attack","aid","policy":
			if not f.tactics.selected():
				f.notice("行動できる仲間を選択")
				return true
			if key=="aid" and not f.tactics.medics():
				f.pending=""
				f.notice("保健の心得がある仲間を選択")
				return true
			f.selected=""
			f.pending="" if f.pending==key else key
		"aid_all","aid_auto":
			f.tactics.aid(f.mask,0 if key=="aid_auto" else (1<<f.crew.size())-1)
		"stance0","stance1","stance2":
			f.jobs.set_policy(f.tactics.selected(),f.tactics.POLICIES[int(key.right(1))])
			f.pending=""
		"brace":
			f.pending=""
			f.tactics.command_guard(f.mask)
		"defense":
			f.pending=""
			f.tactics.automatic=not f.tactics.automatic
			if f.drill:f.drill.reset()
			else:f.notice("B　攻撃に合わせて自動で防御" if f.tactics.automatic else "A　防御ボタンか G で構える")
		_:return false
	return true

func _shield(p:Vector2,r:float,tint:Color):
	var points:=PackedVector2Array()
	for offset in [Vector2(0,-1),Vector2(.86,-.66),Vector2(.72,.39),Vector2(0,1),Vector2(-.72,.39),Vector2(-.86,-.66),Vector2(0,-1)]:
		points.append(p+offset*r)
	c.draw_colored_polygon(points,DARK)
	c.draw_polyline(points,tint,2. if r<12. else 3.)
	if r>12.:
		c.draw_line(p-Vector2(0,r*.58),p+Vector2(0,r*.54),tint,3.)
		c.draw_line(p-Vector2(r*.43,r*.19),p+Vector2(r*.43,-r*.19),tint,3.)

func _cross(p:Vector2,tint:Color,r:=7.):
	for axis in [Vector2.UP,Vector2.RIGHT]:c.draw_line(p-axis*r,p+axis*r,DARK,7.)
	for axis in [Vector2.UP,Vector2.RIGHT]:c.draw_line(p-axis*r,p+axis*r,tint,3.)

func _target(p:Vector2,r:float,tint:Color):
	for i in 4:
		var angle:=i*PI/2.
		c.draw_arc(p,r,angle-.44,angle+.44,8,DARK,5.)
		c.draw_arc(p,r,angle-.44,angle+.44,8,tint,2.5)
		var axis:=Vector2.from_angle(angle)
		c.draw_line(p+axis*(r-4.),p+axis*(r+4.),tint,2.)

func _tag(at:Vector2,value:String,tone:Color,width:=26):
	var r:=Rect2((at-Vector2(width*.5,12)).round(),Vector2(width,24))
	u.plate(r,DARK,tone)
	u.txt(r.position+Vector2(0,18),value,15,tone,width,HORIZONTAL_ALIGNMENT_CENTER)

func _markers(i:int,targets:Dictionary,patients:Dictionary):
	var r=f.jobs.state[i]
	if not f.mask & (1<<i) or r.hold or not f.tactics.available(i):return
	if r.job.get("type")=="fight":
		targets[r.job.k]=1
		var n:=2
		for row in r.job.get("priority",[]):
			if not targets.has(row.k):targets[row.k]=n
			n+=1
	elif r.reactive>=0:targets[r.reactive]=1
	if r.job.get("type")=="aid":
		for j in f.crew.size():
			if r.job.patients==0 or r.job.patients & (1<<j):
				patients[j]=j==r.aid_target or patients.get(j,false)

func _effects(i:int):
	var p:Vector2=f.screen(f.crew[i].pos)
	var r=f.jobs.state[i]
	var recent:float=f.clock-r.blocked
	if recent<.84 or f.tactics.guarding(i):
		var at:Vector2=p+Vector2(21,-24)*f.zoom
		var strength:float=clampf((r.guard_until-f.clock)/f.tactics.WINDOW,0.,1.)
		if recent<.84:
			at.x+=9.*sin(PI*recent/.84)
			if recent<.36:
				for n in 8:
					var ray:=Vector2.from_angle(n*PI/4.)
					c.draw_line(at+ray*(16.+40.*recent),at+ray*(26.+42.*recent),GOLD,3.)
			_tag(p+Vector2(0,-78.*f.zoom-recent*18.),"防御 −%.1f"%r.saved,GOLD,98)
		else:
			at.y+=8.*strength
			c.draw_arc(at,25,PI*.5,PI*.5+TAU*strength,40,BLUE,3.)
		_shield(at,17.+3.*strength,GOLD if recent<.84 else BLUE)
	var elapsed:float=f.clock-r.treated
	if elapsed<.84:
		_tag(p+Vector2(-22,-78.*f.zoom-elapsed*23.),"+%.1f"%r.gained,GREEN,56)
	if f.clock-r.aid_pulse<.45 and r.aid_last>=0:
		var begin:Vector2=p-Vector2(0,24)*f.zoom
		var end:Vector2=f.screen(f.crew[r.aid_last].pos-Vector2(0,23))
		var t:float=(f.clock-r.aid_pulse)/.45
		c.draw_line(begin,end,Color("90ebc581"),2.)
		_cross(begin.lerp(end,t)+Vector2.UP*sin(t*PI)*23.,GREEN,6.)

func field(ui):
	c=u.c
	var targets:={}
	var patients:={}
	for i in f.crew.size():_markers(i,targets,patients)
	var rect:=Rect2(f.cursor_from,f.mouse-f.cursor_from).abs()
	if f.drag and f.button==MOUSE_BUTTON_LEFT:
		var tone:=RED if f.pending=="attack" else GREEN
		u.plate(rect,Color(tone,.15),tone)
		if f.pending=="attack":
			for k in f.wild.awake:
				var m:Dictionary=f.wild.all[k]
				if f.jobs._valid_mob(k) and m.bond<=0 and not f.wild.protects(k,-1) and rect.has_point(f.screen(m.pos-Vector2(0,14))):targets[k]=0
		elif f.pending=="aid":
			for j in f.crew.size():
				if rect.has_point(f.screen(f.crew[j].pos-Vector2(0,16))):patients[j]=true
	elif f.drag and f.button==MOUSE_BUTTON_RIGHT and f.pending=="":
		c.draw_dashed_line(f.cursor_from,f.mouse,BLUE,2.,8.)
		for slot in f.tactics.line(f.world(f.cursor_from),f.world(f.mouse)):
			var valid:bool=slot.p!=f.tactics.NONE
			var p:Vector2=f.screen(slot.p if valid else slot.ideal)
			var tone:=BLUE if valid else RED
			c.draw_circle(p,18,DARK)
			c.draw_circle(p,18,tone,false,3.)
			u.txt(p+Vector2(-15,6),str(slot.i+1) if valid else "×",17,tone,30,HORIZONTAL_ALIGNMENT_CENTER)
			if valid:c.draw_dashed_line(f.screen(f.crew[slot.i].pos),p,Color("91dbfaab"),1.5,6.)
	for k in targets:
		if not f.jobs._valid_mob(k):continue
		var m:Dictionary=f.wild.all[k]
		if not f.visible_at(m.pos):continue
		var p:Vector2=f.screen(m.pos-Vector2(0,13))
		var tone:=GOLD if targets[k]>1 else RED
		_target(p,clampf(25.*m.size*f.zoom,23.,53.),tone)
		if targets.size()>1 and targets[k]>0:_tag(p+Vector2(29,-27)*f.zoom,str(targets[k]),tone)
	for j in patients:
		var foot:Vector2=f.screen(f.crew[j].pos)
		_cross(foot+Vector2(-21,-30)*f.zoom,GREEN if patients[j] else BLUE)
		if patients[j]:c.draw_arc(foot,22.*f.zoom,.2,PI-.2,18,GREEN,3.)
	for i in f.crew.size():_effects(i)

func _policy()->String:
	var label:=""
	for i in f.crew.size():
		if not f.mask & (1<<i):continue
		if label!="" and label!=f.tactics.policy(i):return "混在"
		label=f.tactics.policy(i)
	return label if label!="" else "方針"

func commands(ui):
	c=u.c
	var first:=[["all","全員選択"],["free","自由行動"],["follow","追従"],["stay","位置維持"],["area","範囲採取"],["deposit","舟へ入庫"]]
	for i in first.size():
		var key:String=first[i][0]
		var lit:bool=f.pending==key or (key=="all" and f.mask and f.mask==f.all_mask())
		var rect:=Rect2(640+i*105,616,99,43)
		u.btn(rect,("    " if i<5 else "")+first[i][1],key,lit,u.MINT,15)
		if i<5:u._icon(i,rect.position+Vector2(15,21),DARK if lit else u.MINT)
	var leave:String=u._escape_cmd()
	var hold:=false
	var remaining:=INF
	var on:=false
	for i in f.crew.size():
		if not f.mask & (1<<i):continue
		remaining=minf(remaining,f.jobs.state[i].guard_ready-f.clock)
		if u._paused(i):hold=true
		if f.tactics.guarding(i):on=true
	var auto:bool=f.tactics.automatic
	var second:=[["policy",_policy(),108,GOLD],["attack","攻撃",79,RED],["aid","回復",79,GREEN],
		["brace","防御" if remaining<=0 or remaining==INF else "%.1f秒"%remaining,90,BLUE],
		["defense","B 自動 ›" if auto else "A 手動 ›",88,BLUE],[leave,"退避" if leave=="retreat" else "再開",67,RED],
		["restart" if hold else "orders","再開" if hold else "Q 指示",77,GOLD]]
	var x:=640
	for row in second:
		var key:String=row[0]
		var lit:bool=f.pending==key or (key=="brace" and on)
		var r:=Rect2(x,665,row[2],43)
		var icon:bool=key in ["attack","aid","brace"]
		u.btn(r,("    " if icon else "")+row[1],key,lit,row[3],16)
		var point:=r.position+Vector2(16,21)
		var tone:Color=DARK if lit else row[3]
		match key:
			"policy":
				var p:=r.position+Vector2(92,22)
				var height:=3. if lit else -3.
				c.draw_colored_polygon([p+Vector2(-5,-height),p+Vector2(0,height),p+Vector2(5,-height)],tone)
			"attack":_target(point,7.,tone)
			"aid":_cross(point,tone,7.)
			"brace":_shield(point,8.,tone)
			"defense":c.draw_rect(Rect2(x+6,703,row[2]-12,2),GREEN if auto else BLUE)
		x+=row[2]+6
	if f.pending=="policy":
		for k in 3:
			var label:String=f.tactics.LABELS[f.tactics.POLICIES[k]]
			u.btn(Rect2(640+107*k,566,101,43),label,"stance%d"%k,label==_policy(),GOLD,17)
	elif f.pending=="aid":
		u.btn(Rect2(810,566,99,43),"全員","aid_all",false,GREEN,17)
		u.btn(Rect2(915,566,99,43),"自動","aid_auto",false,GREEN,17)

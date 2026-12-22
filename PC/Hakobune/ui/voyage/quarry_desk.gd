extends RefCounted
## 旧採石場だけ。所属・荷物・救助・帰還確認は既存の現地セッションで判断。
const B=preload("res://ui/voyage/brass.gd")
const Wild=preload("res://bridge/quarry_wildlife.gd")
const Bug=Wild.Burrower
const I=GameData.Item
var panel
var left:Button
var right:Button
var tabs:Array[Control]=[]
var mine:Button
var retreat:Button
var guarding:=false
var guard_keys:Dictionary={}
var work_text:Label
var warning:Label
var hand:Label
var names:Dictionary={}
var confirm_slot:Control
var seen_message:=""
var until_ms:=0

func _box(rect:Rect2,parent:Control=null)->Panel:
	var p:=Panel.new()
	p.mouse_filter=Control.MOUSE_FILTER_STOP
	p.add_theme_stylebox_override("panel",B.plate())
	B.put(parent if parent else panel,p,rect)
	return p

func _label(parent:Control,rect:Rect2,color:=B.IVORY,px:=17)->Label:
	var l=B.text("",px,color)
	l.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	B.put(parent,l,rect)
	return l

func _button(parent:Control,box:Rect2,title:String,key:String,cb:Callable,style:="sea")->Button:
	var b=B.button(title,key,cb,style,17)
	B.put(parent,b,box)
	return b

func _build_team()->void:
	var top:=_box(Rect2(352,10,547,116))
	var i:=0
	for id in panel.model.actors:
		var x:=11+i*177
		var button:=_button(top,Rect2(x,10,170,45),"","",panel._select.bind(id))
		panel.crew_buttons[id]=button
		var l:=_label(top,Rect2(x-1,57,172,50),B.IVORY,16)
		l.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		l.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		l.max_lines_visible=2
		panel.crew_lines[id]=l
		names[id]=panel.model.actors[id].name
		i+=1

func _bot()->void:
	var p:=_box(Rect2(12,59,328,129))
	var title:=_label(p,Rect2(10,10,157,44),B.GOLD,18)
	title.text="キャリーボット"
	panel.bot_duty=_button(p,Rect2(168,9,150,44),"運搬に回す","load",panel._toggle_bot_duty)
	panel.bot_duty.name="HaulBotDuty"
	panel.bot_duty.tooltip_text="地面の荷を探して舟まで何度も運びます。終了を選ぶと、運んでいる荷だけを届けます。"
	panel.bot_activity=_label(p,Rect2(12,55,304,44),B.IVORY,16)
	panel.bot_activity.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	panel.bot_activity.max_lines_visible=2
	panel.bot_receipts=_label(p,Rect2(12,96,304,26),B.MUTED,16)

func _haul(p:Control)->void:
	mine=_button(p,Rect2(12,2,171,44),"鉄を掘る","work",panel._mine_rock)
	panel.tool_label=_label(p,Rect2(197,2,449,44),B.IVORY,18)
	panel.recovery_button=_button(p,Rect2(12,55,208,44),"運搬役に頼む","load",panel._recover_ore,"gold")
	panel.couple_button=_button(p,Rect2(228,55,218,44),"荷台を連結","",panel._couple_trailer)
	panel.couple_button.name="CoupleTrailer"
	work_text=_label(p,Rect2(15,104,636,30),B.IVORY,17)

func _defence(p:Control)->void:
	hand=_label(p,Rect2(14,1,196,44),B.GOLD,17)
	hand.text="護衛する相手"
	var col:=0
	for id in panel.model.actors:
		var b:=_button(p,Rect2(207+col*151,1,144,44),names[id],"crew",panel._issue.bind("guard",id))
		b.name="Guard%d"%col
		guard_keys[id]=b
		col+=1
	col=0
	for id in panel.model.enemies:
		panel.attack_buttons[id]=_button(p,Rect2(12+col*324,53,316,44),"","",panel._issue.bind("attack",id),"danger")
		col+=1
	col=0
	if panel.model.enemies.has(Wild.ID):
		for item in Wild.ITEMS:
			panel.wild_buttons[item]=_button(p,Rect2(12+col*162,105,154,44),"%sを拾う"%ItemDB.name_of(item),"",panel._issue.bind("wild_pickup",str(item)))
			col+=1
	if panel.model.enemies.has(Bug.ID):
		for item in Bug.ITEMS:
			var label:="虫の肉を拾う" if item==I.MEAT else "甲殻を拾う"
			panel.bug_buttons[item]=_button(p,Rect2(12+col*162,105,154,44),label,"",panel._issue.bind("burrower_pickup",str(item)))
			col+=1

func setup(owner_panel)->void:
	panel=owner_panel
	_build_team()
	if not panel.session.haul_bot_status().is_empty():_bot()
	var stripe:=_box(Rect2(12,444,663,264))
	left=_button(stripe,Rect2(12,10,136,44),"荷運び","load",_switch.bind(false))
	left.name="OrderWork"
	right=_button(stripe,Rect2(155,10,165,44),"護衛・狩り","crew",_switch.bind(true))
	right.name="OrderGuard"
	retreat=_button(stripe,Rect2(327,10,176,44),"この人を戻す","back",panel._issue.bind("retreat",""),"plain")
	retreat.name="Retreat"
	panel.clock_button=_button(stripe,Rect2(510,10,141,44),"作業開始","go",panel._toggle_clock,"plain")
	for i in 2:
		var tab:=Control.new()
		tab.mouse_filter=Control.MOUSE_FILTER_IGNORE
		tabs.append(tab)
		B.put(stripe,tab,Rect2(0,61,663,150))
	_haul(tabs[0])
	_defence(tabs[1])
	if panel.session.has_burrower_route():
		panel.haul_route_button=_button(tabs[0],Rect2(454,55,197,44),"","",panel._toggle_haul_route)
		panel.haul_route_button.name="QuarryHaulRoute"
		panel.haul_route_button.tooltip_text="押すと道を変更。近道は虫の巣を通ります。砂が動いたら安全な道へ。"
	panel.feedback=_label(stripe,Rect2(14,211,637,47),B.MINT,16)
	panel.feedback.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	panel.feedback.max_lines_visible=2
	panel.feedback.text="下の列は運搬役への依頼です。足元の鉄鉱石は道具なしで運べます。"
	panel.cargo_line=_label(tabs[0],Rect2(14,130,635,24),B.MUTED,16)
	panel.wild_status=_label(stripe,Rect2(13,210,637,51),B.GOLD,16)
	panel.wild_status.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	panel.wild_status.max_lines_visible=2
	var flag:=_box(Rect2(353,131,544,60))
	flag.hide()
	warning=_label(flag,Rect2(11,4,522,52),B.GOLD,17)
	warning.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	_switch(false)


func _switch(hunt:bool)->void:
	guarding=hunt
	tabs[0].visible=not hunt
	tabs[1].visible=hunt
	B.dress(left,"load","plain" if hunt else "gold",17)
	B.dress(right,"crew","gold" if hunt else "plain",17)
	until_ms=0
	_update_messages()

func _update_messages()->void:
	var l:Label=panel.feedback
	if l.text!=seen_message:
		seen_message=l.text
		until_ms=Time.get_ticks_msec()+3100
		l.tooltip_text=seen_message
	l.visible=not guarding or Time.get_ticks_msec()<until_ms
	panel.wild_status.visible=not l.visible

func selected()->void:
	for id in names:
		var key:Button=panel.crew_buttons[id]
		var on:bool=id==panel.selected
		B.dress(key,"check" if on else "","on" if on else "plain",16)
		guard_keys[id].disabled=on or panel.session.phase!="local"
		guard_keys[id].tooltip_text="上で選んだ人が守ります。" if not on else "自分以外の人を選んでください。"
	var who:String=names[panel.selected]
	hand.text=who+"が守る相手"
	retreat.text=who+"を戻す"
	retreat.tooltip_text=who+"だけが舟に戻ります。この場所では作業に戻れません。"
	mine.tooltip_text=who+"に鉄鉱脈の採掘を頼みます。"

func offer_advice()->bool:
	return not guarding and panel.feedback.text==seen_message and Time.get_ticks_msec()>=until_ms

func sync(work:Dictionary,cargo:Dictionary)->void:
	var s=panel.session
	var active:bool=s.phase=="local"
	for id in names:
		var a:Dictionary=panel.model.actors[id]
		var nameplate:Button=panel.crew_buttons[id]
		var health:String=str(int(a.hp)) if is_equal_approx(a.hp,floorf(a.hp)) else "%.1f"%a.hp
		nameplate.text="%s  HP %s"%[names[id],health]
		nameplate.tooltip_text=panel.crew_lines[id].text
		panel.crew_lines[id].text=panel.describe_actor(a,panel.model)
		guard_keys[id].disabled=id==panel.selected or not active
	var count:int=panel.storage.count_of(I.IRON_ORE)
	work_text.text="鉄鉱石　地面 %d　運搬中 %d　舟に積んだ分 %d　倉庫 %d"%[work.ground,work.held,work.cargo,count]
	var capacity:int=panel.storage.current_weight()+s._depot_weight()
	var leg:String="運搬役 1回に最大%d個"%work.limit if work.target<=0 else "運搬役 %d / %d個"%[work.last_loaded,work.target]
	panel.cargo_line.text="積載 %d / %d　　%s　　%s"%[capacity,panel.storage.max_weight(),leg,"荷台を連結中" if work.towing else ("ウインチ装備" if work.equipped else "ウインチなし")]
	var actor:Dictionary=panel.model.actors[panel.selected]
	var locked:bool=not active or actor.get("down",false) or actor.get("retreat_latched",false)
	mine.disabled=locked
	retreat.disabled=locked
	var ore:int=s.actors[panel.selected].tools.get("mine",-1)
	var remaining:int=cargo.get("source_remaining",0)
	panel.tool_label.text="%s　%s　鉱脈の残り %d個"%[names[panel.selected],ItemDB.name_of(ore) if ore>=0 else "素手",remaining]
	if remaining<=0:
		mine.disabled=true
		mine.tooltip_text="この鉱脈は掘り終えました。"
	if locked:
		for group in [guard_keys,panel.wild_buttons,panel.bug_buttons,panel.attack_buttons]:
			for command in group.values():command.disabled=true
		mine.tooltip_text="帰還の準備中です。" if not active else "画面上で別の人を選んでください。"
	var danger:bool=false
	if s.has_burrower_route():
		var phase:String=s.outpost_enemies[Bug.ID].burrow_phase
		danger=phase in ["warning","chase"]
		warning.text="砂が動いた！ 今なら道を変更できます。" if phase=="warning" else "トゲムシ！ 護衛に任せるか、巣を離れよう。"
		panel.haul_route_button.text="近道を利用中" if s.burrower_shortcut else "安全な道を利用中"
		B.dress(panel.haul_route_button,"map","danger" if s.burrower_shortcut else "sea",17)
	warning.get_parent().visible=danger and active
	panel.clock_button.text=("作業停止" if panel.advancing else ("作業再開" if s.elapsed>0.0 else "作業開始")) if active else "帰還中"
	panel.clock_button.disabled=not active
	B.dress(panel.clock_button,"hold" if panel.advancing else "go","plain",17)
	var carry:Button=panel.recovery_button
	var order:Dictionary=s.winch_recovery.preview(s)
	carry.disabled=not order.ok
	if order.ok:
		carry.text="運搬役に%d個頼む"%order.amount
		carry.tooltip_text="手の空いた運搬役が地面の鉄鉱石を舟に運びます。"
	else:
		carry.tooltip_text=order.reason
		if not active:carry.text="帰還の準備中"
		elif work.active:carry.text="運搬中…"
		elif work.ground<=0:carry.text="足元に鉄なし"
		elif work.room<=0:carry.text="積載の空きなし"
		elif s.all_routes_closed:carry.text="道が閉鎖中"
		elif s.haul_bot_reserved("relay",I.IRON_ORE)>=work.ground:carry.text="ボットが回収中"
		else:carry.text="運搬役が必要"
	if danger:
		if not s.burrower_shortcut:panel.wild_status.text="安全な道で運びます。虫が離れるまで警戒しよう。"
		elif s.outpost_enemies[Bug.ID].burrow_phase=="warning":panel.wild_status.text="荷運びで道を変更できます。撃退は虫が飛び出してから。"
		else:panel.wild_status.text="「撃退」で戦うか、荷運びで安全な道に戻せます。"
	if panel.bot_duty!=null:
		B.dress(panel.bot_duty,"load","on" if s.haul_bot_status().enabled else "sea",16)
		panel.bot_activity.tooltip_text=panel.bot_activity.text
	_update_messages()

## Keep the original return buttons, including the press/release latch.
## A second tap on the same spot must never confirm a pending departure.
func arrange_exit(dock)->void:
	var p:PanelContainer=dock.get_node("FieldVehicleStatus")
	p.position=Vector2(909,10)
	p.add_theme_stylebox_override("panel",B.plate(B.BOARD,B.EDGE,9))
	var save:Button=p.get_node("Contents/Actions/Save")
	var time:Button=dock.vehicle_pause_button
	var go:Button=dock.vehicle_return_button
	var box:VBoxContainer=p.get_node("Contents")
	# Reserve the top row even when injured crew, new weather or a
	# closing route changes the number of lines below the actions.
	box.move_child(time.get_parent(),0)
	box.move_child(dock.trial_collect_button.get_parent(),1)
	box.move_child(dock.trial_reopen_button,2)
	box.move_child(dock.trial_return_label,3)
	save.text="保存・読込"
	time.text="全体停止"
	time.tooltip_text="ゲーム全体の時間を止めます。左下の作業停止とは別です。"
	B.dress(time,"","plain",16)
	B.dress(save,"save","plain",16)
	B.dress(go,"","gold",17)
	for btn in [time,save,go,dock.trial_collect_button,dock.trial_immediate_button,dock.trial_reopen_button]:
		btn.custom_minimum_size.y=44
		btn.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	B.dress(dock.trial_collect_button,"load","sea",17)
	B.dress(dock.trial_immediate_button,"back","plain",17)
	B.dress(dock.trial_reopen_button,"fix","sea",17)
	dock.trial_collect_button.tooltip_text="拾える荷を集めてから舟に戻ります。"
	dock.trial_immediate_button.tooltip_text="地面の荷は拾わずに戻ります。"
	dock.vehicle_status_label.add_theme_font_size_override("font_size",16)
	dock.crew_health_label.add_theme_font_size_override("font_size",16)
	dock.crew_health_label.add_theme_color_override("font_color",B.ALERT)
	B.dress(dock.route_guide_button,"","sea",17)
	dock.route_guide_button.position=Vector2(12,10)
	dock.route_guide_button.size=Vector2(180,42)
	var guide=dock.route_guide
	guide.install_recovery_chart()
	guide.position=Vector2(352,136)
	guide.size=Vector2(547,292)
	_restage_rescue(dock.rescue_panel)
	confirm_slot=B.text("旧採石場",17,B.GOLD)
	confirm_slot.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	confirm_slot.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	time.get_parent().add_child(confirm_slot)
	for action in [confirm_slot,go]:
		action.custom_minimum_size.x=124
		action.size_flags_horizontal=Control.SIZE_FILL
	B.dress(dock.rescue_toggle,"fix","plain",17)
	dock.rescue_toggle.position=Vector2(199,10)
	dock.rescue_toggle.size=Vector2(141,42)

func update_exit(dock)->void:
	confirm_slot.visible=not dock.vehicle_return_button.visible
	var health:Label=dock.crew_health_label
	var label:Label=dock.vehicle_status_label
	# Current HP is already above each character. Keep injury and rescue notices.
	health.text=health.text.get_slice("\n",1) if "\n" in health.text else ""
	health.visible=not health.text.is_empty()
	label.text=label.text.replace("\n天候：発生中なし","")
	if label.text.count("\n")==1 and not "!" in label.text:
		label.text=label.text.replace(" /100","").replace("\n燃料","　燃料").replace("/100","")
	dock.vehicle_pause_button.text="全体再開" if dock._owns_field_pause else "全体停止"
	var offer:bool=panel.session.phase in ["local","recall"]
	dock.trial_collect_button.visible=offer
	dock.trial_immediate_button.visible=offer
	var map_open:bool=dock.route_guide.visible or dock.rescue_panel.visible
	if map_open and warning.get_parent().visible:
		warning.get_parent().hide()
		panel.wild_status.text=warning.text
		panel.wild_status.show()
		panel.feedback.hide()

func _restage_rescue(p)->void:
	p.position=Vector2(352,136)
	p.custom_minimum_size=Vector2(547,0)
	p.add_theme_stylebox_override("panel",B.plate(B.BOARD,B.EDGE,12))
	var box:VBoxContainer=p.status_label.get_parent()
	var title:Label=box.get_child(0)
	title.add_theme_font_size_override("font_size",18)
	title.add_theme_color_override("font_color",B.GOLD)
	title.text="救助する仲間と、荷物を持っていない人を選ぼう"
	var people:=HBoxContainer.new()
	box.add_child(people)
	box.move_child(people,1)
	for choice in [p.target_option,p.carrier_option]:
		choice.reparent(people,false)
		choice.fit_to_longest_item=false
		choice.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		choice.custom_minimum_size=Vector2(242,41)
		choice.add_theme_font_size_override("font_size",16)
		choice.get_popup().add_theme_font_size_override("font_size",17)
	var status:Label=p.status_label
	status.add_theme_font_size_override("font_size",16)
	status.custom_minimum_size=Vector2(509,93)
	status.max_lines_visible=5
	for b in [p.assign_button,p.return_button,p.cancel_button,p.refresh_button,p.close_button]:
		B.dress(b,"","sea" if b==p.assign_button else "plain",16)
		b.custom_minimum_size.y=42
		b.size_flags_horizontal=Control.SIZE_EXPAND_FILL

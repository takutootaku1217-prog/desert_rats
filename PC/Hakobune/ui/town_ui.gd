class_name TownUI
extends CanvasLayer
const Sign := preload("res://ui/voyage/brass.gd")
const WINCH_GOAL := preload("res://bridge/quarry_winch_goal.gd")
var game
var _overlay: ColorRect
var _was_paused := false
var _backdrop: TownBackdrop
var _facilities: Control
var _panel: PanelContainer
var _body: VBoxContainer
var _title: Label
var _summary: Label
var _area_hint: Label
var _cook_returned_meat: Button
var _station_plan_button: Button
var _detail: Label
var _confirm: Button
var _quantity: SpinBox
var _batches: Array[Button] = []
var _quote := {}
var _selection := ""
var _action := ""
var _item := -1
var _waiting := false
var _previous_stance := ""
var _message := ""
var _travel_issue := ""
var _building_id := ""
var _market_mode := "buy"
var _market_items: Array = []
var _market_buttons: Array[Button] = []
var _market_tabs: Array[Button] = []
var _guide_toggle: Button
var _save_button: Button
var _street_buttons := {}
var _action_buttons := {}
var _footer: Label
var _room_back: Button
var _orders
var _market
var _service
var _winch := false
var quay
var _street_refresh:=0.0
var _screened: Array[CanvasItem] = []

func _street_choice(id:String) -> void:
 _message=""
 if not _winch:
  show_building_intro(id)
 elif id=="growth":
  open_prototype_growth()
 else:
  show_facility(id)

func _toggle_guide() -> void:
 game.set_meta("guide_on", not bool(game.get_meta("guide_on",true)))
 _refresh_summary()

func _street_guide() -> void:
 var active:=bool(game.get_meta("guide_on",true))
 var town=game.town
 var target:="depart"
 var hint:="「4つの採集地へ」で地図を開こう。着いたら好きな場所を選べます。"
 var mission:Button=_street_buttons.missions
 mission.text="交易所　依頼"
 _backdrop.ready_for_dropoff=false
 if town.supply=="accepted":
  var available:int=town.available(town.supply_item)
  var owed:int=town.supply_count
  var kind:=ItemDB.name_of(town.supply_item)
  mission.text="交易所　%s %d/%d"%[kind,mini(available,owed),owed]
  var more:int=game.quarry_town_loop.supply_gap(town.supply_item,owed)
  _backdrop.ready_for_dropoff=available>=owed
  if more>0:
   hint="翡翠の谷で%sをあと%d個集めよう。道具や仕事の分を残して%d個渡せます。"%[kind,more,owed]
  else:
   target="missions"
   hint="交易所に%sを%d個渡すと、%d Crもらえます。"%[kind,owed,town.supply_reward]
 elif town.winch_location()=="warehouse":
  target="market"
  hint="市場でウインチを装備しよう。旧採石場で荷台をつなげば、積める重さが%d増えます。"%VehicleLoadout.TOW_GAIN
 elif town.winch_location()=="unowned" and town.credits<TownDB.WINCH_PRICE and WINCH_GOAL.split_plan(town.available(GameData.Item.IRON_ORE),town.credits).short==0:
  target="market"
  hint=WINCH_GOAL.street_text("unowned",town.available(GameData.Item.IRON_ORE),town.credits)
 elif town.credits==0 and town.claimed.supply==0 and town.winch_location()!="equipped":
  target="missions"
  hint="まずは交易所で木材の依頼を受けよう。依頼なしでも出発できます。"
 elif town.credits>0 and game.base.fuel < 2.0*game.quarry_town_loop.route_cost("c_quarry").fuel:
  target="service"
  hint="このままだと帰りの燃料が心配です。「給油と修理」で値段を見よう。"
 elif game.get_meta("pick_goal",false) and not _pick_worn():
  hint="Fで「設備クラフト」へ。鉄製ピッケルを選ぶと作業台の強化も頼めます。"
 elif town.winch_location()=="equipped":
  hint=WINCH_GOAL.street_text("equipped",0,0,game.quarry_town_loop.winch_demonstrated,VehicleLoadout.towing(game.base.vehicle_loadout)) if VehicleLoadout.towing(game.base.vehicle_loadout) else "ウインチ装備済み。「4つの採集地へ」から旧採石場に寄ると、車輪付きの荷台をつなげます。"
 if target!="missions" and not game.quarry_town_loop.departure_fuel_reason("c_quarry").is_empty():
  target="service"
  hint="出発するには燃料が足りません。「給油と修理」を開こう。"
 if _panel.visible:
  hint={"missions":"一度に受けられる依頼はひとつ。素材を渡したら、お礼がもらえます。","market":"商品を選ぶと値段がわかります。決めるまでお金や荷物は減りません。","growth":"舟の中でできることを選ぼう。"}.get(_selection,"")
  if _selection=="service" and _service!=null:hint=_service.hint()
  if _selection=="market" and _message!="" and _quote.is_empty() and town.winch_location()=="equipped":
   hint="荷台をつないでいます。市場で切り離せます。" if VehicleLoadout.towing(game.base.vehicle_loadout) else "「4つの採集地へ」から旧採石場に寄ろう。荷台をつなぐと積載が%d増えます。"%VehicleLoadout.TOW_GAIN
 _area_hint.text=("次の一歩　" if not _panel.visible else "")+hint if active else "街では時間が止まります。"
 _guide_toggle.text="案内を休む" if active else "案内を再開"
 _footer.text="街では時間が止まります。　手動で保存してからゲームを終えよう。" if not _panel.visible else "「街へ戻る」か Esc で、決めていない注文をやめられます。"
 if _panel.visible and _message!="" and _quote.is_empty():
  _footer.text="「街へ戻る」で、ほかの場所を選べます。"
 if _panel.visible and _selection=="missions":
  _footer.text="「街へ戻る」か Esc で閉じます。受けた依頼は残ります。" if town.supply=="accepted" else "「街へ戻る」か Esc で閉じます。依頼を受けずに出発もできます。"
 if _panel.visible and _selection=="service":
  _footer.text="「街へ戻る」か Esc で閉じます。見積もりだけなら、何も減りません。"
 if quay!=null:quay.update(active,target,hint)

func _pick_worn() -> bool:
 for i in mini(2,game.workers.size()):
  if game.workers[i].tools.get("mine",-1)==GameData.Item.PICKAXE:return true
 return false

func _readable(b:Button,px:=18) -> void:
 b.custom_minimum_size.y=44
 b.add_theme_font_size_override("font_size",px)
 b.alignment=HORIZONTAL_ALIGNMENT_CENTER

func _ready() -> void:
 _winch=game.get_meta("quarry_winch_trial",false)
 layer=45;process_mode=Node.PROCESS_MODE_ALWAYS
 _overlay=ColorRect.new();_overlay.color=Color("252e2e");_overlay.set_anchors_preset(Control.PRESET_FULL_RECT);add_child(_overlay)
 _backdrop=TownBackdrop.new();_backdrop.game=game;_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT);_overlay.add_child(_backdrop)
 _title=UIKit.lbl("街画面",28,Color("ffdf9a"));_title.position=Vector2(30,6);_overlay.add_child(_title)
 _summary=UIKit.lbl("",18,Color.WHITE);_summary.position=Vector2(30,46);_overlay.add_child(_summary)
 var close_button:=UIKit.button("舟の中へ",close);close_button.position=Vector2(1090,20);close_button.custom_minimum_size=Vector2(160,44);_overlay.add_child(close_button)
 var save:=UIKit.button("保存 / 続きから",func():game.save_ui.open());save.position=Vector2(1050,671);save.custom_minimum_size=Vector2(210,44);_overlay.add_child(save)
 var hint:=UIKit.lbl("施設を選択   •   街の画面では時間停止   •   交易所で依頼を受け、市場で余りを売却",16,Color("ffedcc"));hint.position=Vector2(30,680);_overlay.add_child(hint)
 _area_hint=UIKit.lbl("[検証用] A開始街・ローカルマップ: 建物を選ぶ → 仮屋内会話 → 既存サービス",14,Color("ffedcc"));_area_hint.position=Vector2(30,86);_overlay.add_child(_area_hint)
 _footer=hint;_save_button=save
 if _winch:
  _readable(save);_readable(close_button)
  _title.add_theme_color_override("font_color",UIKit.GOLD)
  _area_hint.position=Vector2(30,75)
  _area_hint.add_theme_font_size_override("font_size",18)
  _area_hint.add_theme_color_override("font_color",UIKit.MINT)
  _guide_toggle=UIKit.button("",_toggle_guide)
  _guide_toggle.position=Vector2(880,671);_guide_toggle.custom_minimum_size=Vector2(150,44)
  _readable(_guide_toggle);_overlay.add_child(_guide_toggle)
 _facilities=Control.new();_facilities.set_anchors_preset(Control.PRESET_FULL_RECT);_facilities.mouse_filter=Control.MOUSE_FILTER_IGNORE;_overlay.add_child(_facilities)
 for row in [["交易所 / 調達依頼","missions",Vector2(125,430),Vector2(285,44)],["市場 / 売買","market",Vector2(865,470),Vector2(280,44)],["整備ヤード / 給油・修理","service",Vector2(360,620),Vector2(385,44)]]:
  var id:String=row[1]
  var b:=UIKit.button(row[0],func():_street_choice(id));b.position=row[2];b.custom_minimum_size=row[3]
  b.add_theme_stylebox_override("normal",UIKit.box(Color("213b3a",0.82),Color("e0bd7a"),2,10));b.add_theme_font_size_override("font_size",22);_facilities.add_child(b)
  if _winch:
   b.text={"missions":"交易所　依頼を受ける","market":"市場　買う・売る","service":"整備ヤード　給油・修理"}[id]
   _readable(b,20)
   _street_buttons[id]=b
 var growth:=UIKit.button("道具を作る・仲間を見る",func():_street_choice("growth"));growth.position=Vector2(820,620);growth.custom_minimum_size=Vector2(330,44)
 growth.add_theme_stylebox_override("normal",UIKit.box(Color("213b3a",0.82),Color("e0bd7a"),2,10));growth.add_theme_font_size_override("font_size",20);_facilities.add_child(growth)
 if _winch:
  _readable(growth,19)
  _street_buttons.growth=growth
 if game.quarry_town_loop != null:
  var depart_button:=UIKit.button("4つの採集地へ　→" if game.get_meta("quarry_winch_trial",false) else "採石場へ出発（C）", _depart_to_quarry)
  depart_button.position=Vector2(810, 18)
  depart_button.custom_minimum_size=Vector2(245, 44)
  depart_button.add_theme_font_size_override("font_size", 20)
  _facilities.add_child(depart_button)
  if _winch:
   _readable(depart_button,21)
   _street_buttons.depart=depart_button
   depart_button.tooltip_text="地図を開きます。到着後に谷・段丘・干潟・森床から選べます。"
 if game.get_meta("quarry_winch_trial",false):
  var goal_button:=UIKit.button("回収ウインチを見る", _open_winch_offer)
  goal_button.name="FirstWinchGoal"
  goal_button.position=Vector2(30,116)
  goal_button.custom_minimum_size=Vector2(280,43)
  _facilities.add_child(goal_button)
  _station_plan_button=UIKit.button("D 旧給油所の復旧", _open_trip_map.bind(NpcFuelFacility.SITE))
  _station_plan_button.name="StationPlan"
  _station_plan_button.position=Vector2(324,116)
  _station_plan_button.custom_minimum_size=Vector2(240,43)
  _facilities.add_child(_station_plan_button)
  var factory:=UIKit.button("B 廃工場のキャリーボット", _open_trip_map.bind("b_forest"))
  factory.name="FactoryPlan"
  factory.position=Vector2(578,116)
  factory.custom_minimum_size=Vector2(280,43)
  _facilities.add_child(factory)
  _cook_returned_meat=UIKit.button("持ち帰った生肉を調理",_open_cook_from_town)
  _cook_returned_meat.name="QuarryCookInTown"
  _cook_returned_meat.position=Vector2(30,169)
  _cook_returned_meat.custom_minimum_size=Vector2(370,43)
  _cook_returned_meat.hide()
  _facilities.add_child(_cook_returned_meat)
  for entry in [goal_button,_station_plan_button,factory,_cook_returned_meat]:
   _readable(entry,17)
 _panel=PanelContainer.new();_panel.position=Vector2(160,116);_panel.custom_minimum_size=Vector2(960,535)
 _panel.add_theme_stylebox_override("panel",UIKit.box(UIKit.INK,UIKit.GOLD,3,18));_overlay.add_child(_panel)
 _body=VBoxContainer.new();_body.add_theme_constant_override("separation",7 if _winch else 9);_panel.add_child(_body)
 _panel.hide();_overlay.hide()
 if _winch:
  _panel.add_theme_stylebox_override("panel",Sign.plate(Sign.BOARD,Sign.EDGE,18))
  quay=preload("res://ui/voyage/harbour.gd").new()
  quay.build(self,close_button)
  _overlay.visibility_changed.connect(_screen_road)

# The street is a fully opaque CanvasLayer. Cull the three whole groups
# behind it, never individual passengers, terrain pieces or creature flags.
# Keep paused simulation, saved visibility and other overlays independent.
func _screen_road() -> void:
 if _overlay.is_visible_in_tree() and is_instance_valid(game):
  for item in game.get_children():
   if item is WorldScroll or item==game.base or item==game.ground_sort:
    if item.visible:
     _screened.append(item)
     item.hide()
 else:
  for item in _screened:
   if is_instance_valid(item) and item.is_inside_tree():item.show()
  _screened.clear()

func is_open() -> bool:return _overlay!=null and _overlay.visible
func request_open() -> void:
 if _waiting:return
 if not game.town.location_ok():game.director.note(game.town.entry_reason());return
 if game.town.entry_reason()=="":open();return
 _previous_stance=game.operations.stance
 game.operations.set_stance("recall");_waiting=true
 game.director.note("街に入る準備　"+game.town.entry_reason())
func open() -> void:
 if game.town.entry_reason()!="":game.director.note(game.town.entry_reason());return
 if not is_open():
  game.close_other_panels(self);_was_paused=get_tree().paused;get_tree().paused=true
 _title.text="はじまりの街" if game.get_meta("quarry_winch_trial",false) else "街画面 / %s" % game.town.town_display_name()
 _area_hint.visible=game.town.first_town_prototype()
 if _winch:
  _save_button.text="続きから・保存" if SaveGame.exists(game.save_ui.path) else "保存・はじめから"
 _overlay.show();_backdrop.queue_redraw();show_street();_refresh_summary()
func close() -> void:
 if quay!=null:quay.leave()
 _waiting=false
 if _previous_stance!="":
  if game.operations.stance=="recall":game.operations.set_stance(_previous_stance)
  _previous_stance=""
 if not is_open():return
 stop_clock();_quote={};_overlay.hide();get_tree().paused=_was_paused
func stop_clock() -> void:
 _quote={}
 game.town.cancel_quote()
func show_street() -> void:
 if quay!=null:quay.hide_menu()
 _message=""
 _travel_issue=""
 stop_clock();_selection="";_building_id="";_panel.hide();_facilities.show();_backdrop.show()
 if quay!=null:_refresh_summary()
func building_id() -> String:
 return _building_id
func show_building_intro(id:String) -> void:
 if not game.town.location_ok():return
 var building:Dictionary=game.town.town_building(id)
 if building.is_empty():return
 stop_clock();_building_id=id;_selection="building:"+id;_facilities.hide();_backdrop.show();_clear_body();_panel.show()
 var header:=HBoxContainer.new();_body.add_child(header)
 var title:=UIKit.lbl("%s"%str(building.get("label",id)),25,UIKit.C_ACCENT);title.size_flags_horizontal=Control.SIZE_EXPAND_FILL;header.add_child(title)
 header.add_child(UIKit.button("街マップへ戻る",show_street))
 if game.get_meta("quarry_winch_trial",false):
  var dialogue:Dictionary={
   "missions":"木材か石を6個で24 Cr。道具用に木材1と石2は取っておいてくれ。",
   "market":"谷で採れた素材を買い取るよ。鉄製ピッケルを作るなら、精錬用の鉄鉱石も残しておきな。",
   "service":"燃料と修理はここで。Dの旧給油所も直せば、街まで戻らずに次の便を出せるよ。",
   "growth":"仲間の装備と休息を確認できるよ。作業台の強化は舟の「製作」から頼めるよ。"}
  _intro_text(str(building.get("speaker","案内人")).trim_suffix("（仮）")+"　"+dialogue[id],18,Color("ffe4a3"))
  _intro_text(_stage_hint(),16,UIKit.C_DIM)
  var visit:=UIKit.button("用件を選ぶ",enter_building)
  visit.custom_minimum_size=Vector2(310,46)
  _body.add_child(visit)
  _refresh_summary()
  return
 _intro_text("%s: %s"%[str(building.get("speaker","案内人（仮）")),str(building.get("dialogue",""))],18,Color("ffe4a3"))
 _intro_text(game.town.prototype_notice(),14,UIKit.C_DIM)
 if id=="missions":_intro_text(game.town.mission_unavailable_reason("delivery"),15,UIKit.C_DIM)
 if id=="service":_intro_text(game.town.unavailable_vehicle_notice(),15,UIKit.C_DIM)
 if id=="growth":_intro_text(game.town.unavailable_training_notice(),15,UIKit.C_DIM)
 var enter:=UIKit.button("用件を選ぶ",enter_building);enter.custom_minimum_size=Vector2(310,46);_body.add_child(enter)
 _refresh_summary()
func _intro_text(text:String,font_size:int,color:Color) -> void:
 var label:=UIKit.lbl(text,font_size,color)
 label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
 label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
 _body.add_child(label)
func enter_building() -> void:
 if _building_id=="":return
 var building:Dictionary=game.town.town_building(_building_id)
 var facility:=str(building.get("facility",""))
 _building_id=""
 if facility=="growth":open_prototype_growth()
 elif facility!="":show_facility(facility)
 else:show_street()
func open_prototype_growth() -> void:
 stop_clock();_selection="growth";_facilities.hide();_backdrop.show();_clear_body();_panel.show()
 var header:=HBoxContainer.new();_body.add_child(header)
 var title:=UIKit.lbl("道具を作る・仲間を見る",25,UIKit.C_ACCENT);title.size_flags_horizontal=Control.SIZE_EXPAND_FILL;header.add_child(title)
 header.add_child(UIKit.button("街へ戻る",show_street))
 _intro_text("道具や料理を作ったり、仲間の装備を選んだりできます。画面を閉じると仲間が働きます。",18,UIKit.C_TEXT)
 var actions:=HBoxContainer.new();actions.add_theme_constant_override("separation",8);_body.add_child(actions)
 var craft:=UIKit.button("道具や設備を作る",_open_craft_from_town);craft.custom_minimum_size=Vector2(270,44);actions.add_child(craft)
 var crew:=UIKit.button("仲間の休息・装備を開く",_open_crew_from_town);crew.custom_minimum_size=Vector2(310,44);actions.add_child(crew)
 _readable(craft);_readable(crew)
 _intro_text("疲れた仲間は「休息」で休ませよう。",18,UIKit.MINT)
 if _winch:
  _intro_text("硬い岩を掘りたい？　舟の作業台をLv.2に強化して鉄製ピッケルを作ろう。",18,UIKit.C_TEXT)
  var pick:=UIKit.button("◆ 目標を外す" if game.get_meta("pick_goal",false) else "鉄製ピッケルを目標にする",_pick_plan)
  _readable(pick);_body.add_child(pick)
 _refresh_summary()
func _pick_plan() -> void:
 game.set_meta("pick_goal",not bool(game.get_meta("pick_goal",false)))
 if game.get_meta("pick_goal",false):game.set_meta("guide_on",true)
 show_street()
 _refresh_summary()

func _open_cook_from_town() -> void:
 if not is_open() or game.storage.count_of(GameData.Item.MEAT)<=0:return
 close()
 game.craft_ui.open_entry("cook")

func _open_craft_from_town() -> void:
 close();game.craft_ui.open()
func _open_crew_from_town() -> void:
 close();game.detail.toggle()
func _depart_to_quarry() -> void:
 if not is_open() or not game.town.location_ok(): return
 if game.get_meta("quarry_winch_trial",false):
  _open_trip_map("c_quarry")
  return
 var result: Dictionary = game.quarry_town_loop.depart()
 if result.ok:
  _travel_issue = ""
  close()
 else:
  _travel_issue = str(result.reason)
  _refresh_summary()

func _open_trip_map(region: String) -> void:
 if not is_open() or not game.town.location_ok(): return
 game.map_ui.open()
 game.map_ui.select_region(region)

func _open_winch_offer() -> void:
 if not is_open() or not game.get_meta("quarry_winch_trial",false):return
 _market_mode="buy"
 _message=""
 show_facility("market")
 var item:=GameData.Item.RECOVERY_WINCH
 var location:String=game.town.winch_location()
 if location=="warehouse":preview("equip_winch",item)
 elif location=="unowned":preview("buy_winch",item)

func _stage_hint() -> String:
 if game.quarry_upgrades.levels.workbench == 0:
  return "作業台Lv.2＋鉄製ピッケル　木材3・鉄2　｜　D 給油所復旧　木材4・石2・12 Cr（給油代は別）" if not game.world.npc_service.restored() else "作業台Lv.2＋鉄製ピッケル　木材3・鉄2。鉄が足りなければ自動精錬。"
 if not game.world.npc_service.restored():
  return "D 給油所の復旧に木材4・石2・12 Cr。給油代も残せば、街を経由せず谷へ再出発できます。"
 return "D 給油所は営業中。CとDを直接往復できます。"

func quarry_winch_goal_text() -> String:
 if game.quarry_upgrades.levels.workbench > 0:
  return "鉄製ピッケル　木材2・鉄1　｜　"+_stage_hint()
 return _stage_hint()+"　｜　鉄鉱石は舟で精錬"

func quarry_reserve_text() -> String:
 var parts: Array[String] = []
 var held: Array[String] = []
 var needs: Array[String] = []
 for item in [GameData.Item.STONE, GameData.Item.WOOD]:
  var stock: Dictionary = game.quarry_town_loop.stock_for_recipe(item)
  parts.append("%s%d個" % [ItemDB.name_of(item), int(stock.goal)])
  held.append("%s%d" % [ItemDB.name_of(item), int(stock.held)])
  if stock.missing > 0: needs.append("%s%d個不足" % [ItemDB.name_of(item), int(stock.missing)])
 var status := "材料確保" if needs.is_empty() else "・".join(needs)
 return "予備の石のピッケル1本分　必要 %s　｜　取置 %s（%s）" % ["＋".join(parts), "・".join(held), status]

func _refresh_summary() -> void:
 if _station_plan_button!=null:
  _station_plan_button.text="D 旧給油所（営業中）" if game.world.npc_service.restored() else "D 旧給油所の復旧"
 if _cook_returned_meat!=null:
  var meat:int=game.storage.count_of(GameData.Item.MEAT)
  _cook_returned_meat.visible=meat>0
  _cook_returned_meat.text="持ち帰った生肉を調理（倉庫に%d個）"%meat
 if _winch:
  var fuel_text:=preload("res://ui/voyage/service_desk.gd").level_text(game.base.fuel)
  _summary.text="お金 %d Cr　 木材 %d　 石 %d　 鉄鉱石 %d　 鉄 %d　 食料 %d　 燃料 %s / 100" % [game.town.credits, game.storage.count_of(GameData.Item.WOOD),game.storage.count_of(GameData.Item.STONE),game.storage.count_of(GameData.Item.IRON_ORE),game.storage.count_of(GameData.Item.IRON),game.storage.count_of(GameData.Item.FOOD),fuel_text]
  _street_guide()
  return
 if game.quarry_town_loop != null:
  _summary.text="%d Cr　｜　石 %d　木材 %d　鉄鉱石 %d　生肉 %d　食料 %d　｜　タンク %.1f / 100" % [game.town.credits, game.storage.count_of(GameData.Item.STONE), game.storage.count_of(GameData.Item.WOOD), game.storage.count_of(GameData.Item.IRON_ORE), game.storage.count_of(GameData.Item.MEAT), game.storage.count_of(GameData.Item.FOOD), game.base.fuel]
  _area_hint.text=(quarry_winch_goal_text() if game.get_meta("quarry_winch_trial",false) else quarry_reserve_text()) if _travel_issue.is_empty() else _travel_issue
  return
 _summary.text="%d Cr    |    燃料 %.1f / 100    |    耐久：車体 %.0f ・ 走行 %.0f ・ 加工 %.0f"%[game.town.credits,game.base.fuel,game.base.parts[0],game.base.parts[1],game.base.parts[2]]
func _clear_body() -> void:
 for node in _body.get_children():_body.remove_child(node);node.queue_free()
 _orders=null
 _market=null
 _service=null
 _quote={};_action="";_item=-1
 _action_buttons.clear()
 # These Controls belong to the previous room and are queued for deletion.
 _market_buttons.clear();_market_items.clear();_market_tabs.clear();_batches.clear()
func show_facility(id:String) -> void:
 stop_clock();_building_id="";_selection=id;_facilities.hide();_backdrop.show();_clear_body();_panel.show()
 var header:=HBoxContainer.new();_body.add_child(header)
 var title:=UIKit.lbl({"service":"整備ヤード","market":"市場","missions":"交易所　みんなの依頼"}[id],25,UIKit.C_ACCENT);title.size_flags_horizontal=Control.SIZE_EXPAND_FILL;header.add_child(title)
 var back:=UIKit.button("街へ戻る",show_street)
 _room_back=back
 _readable(back)
 back.custom_minimum_size.x=148
 header.add_child(back)
 if not _winch and game.town.first_town_prototype():_body.add_child(UIKit.lbl(game.town.prototype_notice(),14,UIKit.C_DIM))
 if _winch and id=="market":
  _market=preload("res://ui/voyage/market_desk.gd").new()
  _body.add_child(_market)
  _market.build(self,header)
  _refresh_summary()
  return
 if _winch and id=="service":
  _service=preload("res://ui/voyage/service_desk.gd").new()
  _body.add_child(_service)
  _service.build(self,header)
  _refresh_summary()
  return
 if id=="service":
  var charge:=TownEconomy.fuel_service_quote(game.base,1)
  _body.add_child(UIKit.lbl("燃料　%.1f / 100　　%s　　手持ちの燃料 %d個・修理板 %d枚"%[game.base.fuel,"１回で ＋%.1f　%d Cr"%[charge.amount,charge.cost] if charge.reason.is_empty() else charge.reason,game.town.available(GameData.Item.FUEL),game.town.available(GameData.Item.REPAIR_KIT)],18))
  _row([["お金で給油","fuel_cash",-1],["燃料を1個使う","fuel_item",-1]])
  for part in GameData.Part.values():
   var label:String=["車体","走行装置","加工設備"][part]
   _row([[label+"　%.1f / 100　お金で修理"%game.base.parts[part],"repair_cash",part],[label+"　修理板を1枚使う","repair_item",part]])
 elif id=="market":
  _build_market_contents()
 elif _winch:
  _quantity=null
  _orders=preload("res://ui/voyage/orders_desk.gd").new()
  _body.add_child(_orders)
  _orders.build(self)
  _refresh_summary()
  return
 elif game.town.first_town_prototype():
  var info:="谷で木材か石を集め、倉庫に入れてから街で納品。受注も納品も下のボタンを選び、確定してください。"
  if game.get_meta("quarry_winch_trial",false):
   info="納品・売却できる数　木材 %d　石 %d　｜　道具用の木材1・石2と注文分を除く" % [game.town.available(GameData.Item.WOOD), game.town.available(GameData.Item.STONE)]
  _body.add_child(UIKit.lbl(info,16))
  _body.add_child(UIKit.lbl("供給依頼: %s / %d Cr    状態:"%[game.town.supply_text(),game.town.supply_reward]+({"idle":"受付中","accepted":"納品待ち"}.get(game.town.supply,"")),16))
  _row([["木材で受注","accept_supply",GameData.Item.WOOD],["石材で受注","accept_supply",GameData.Item.STONE],["納品・報酬","claim_supply",-1],["取消","cancel_supply",-1]])
  if not game.get_meta("quarry_winch_trial",false):_body.add_child(UIKit.lbl(game.town.mission_unavailable_reason("delivery"),15,UIKit.C_DIM))
 else:
  _body.add_child(UIKit.lbl("メインクエスト：ストーリー進行（内容は準備中）",16,UIKit.C_DIM))
  _body.add_child(UIKit.lbl("サブクエスト：繰り返し3種。期限・失敗罰金なし。自由探索は受注不要です。",16))
  _body.add_child(UIKit.lbl("調達納品：%s / %d Cr    状態："%[game.town.supply_text(),game.town.supply_reward]+({"idle":"未受注","accepted":"納品待ち"}.get(game.town.supply,"")),16))
  _row([["木材で受注","accept_supply",GameData.Item.WOOD],["石材で受注","accept_supply",GameData.Item.STONE],["納品・受領","claim_supply",-1],["取消","cancel_supply",-1]])
  _body.add_child(UIKit.lbl("預かり荷物の配達（重量%d） / %d Cr    状態："%[TownDB.DELIVERY_PARCEL_WEIGHT,TownDB.DELIVERY_REWARD]+game.town.delivery_status_text(),16))
  _row([["受注","accept_delivery",-1],["報酬受領","claim_delivery",-1],["取消","cancel_delivery",-1]])
  _body.add_child(UIKit.lbl("配達は交易村で停車して引渡し。通過だけでは完了しません。",14,UIKit.C_DIM))
  _body.add_child(UIKit.lbl("遺失物回収（重量%d） / %d Cr    状態："%[TownDB.RECOVERY_PARCEL_WEIGHT,TownDB.RECOVERY_REWARD]+game.town.recovery_status_text(),16))
  _row([["受注","accept_recovery",-1],["報酬受領","claim_recovery",-1],["取消","cancel_recovery",-1]])
  if game.town.legacy_help_credit>0:
   _body.add_child(UIKit.lbl("保存移行：旧荷札整理の未受領報酬 %d Cr"%game.town.legacy_help_credit,15,UIKit.C_DIM))
   _row([["旧報酬を受領","claim_legacy_help",-1]])
 var amount:=HBoxContainer.new();_body.add_child(amount)
 amount.visible=id!="missions"
 amount.add_child(UIKit.lbl("数量" if id=="market" else "数量（有料整備は%.0f単位）"%TownDB.SERVICE_UNIT,16))
 amount.add_theme_constant_override("separation",8)
 _quantity=SpinBox.new();_quantity.min_value=1;_quantity.max_value=99;_quantity.value=1;_quantity.custom_minimum_size=Vector2(120,34);amount.add_child(_quantity)
 if _winch:
  _quantity.custom_minimum_size=Vector2(124,40)
  for step in [-1,1]:
   var delta:int=step
   var stepper:=UIKit.button("−" if step<0 else "＋",func():
    if _quantity.editable:_quantity.value+=delta)
   stepper.name="More" if step>0 else "Less"
   stepper.custom_minimum_size=Vector2(50,44)
   _readable(stepper,20)
   Sign.dress(stepper,"","plain",20)
   amount.add_child(stepper)
  if id=="market":
   _quantity.get_line_edit().add_theme_font_size_override("font_size",20)
   for entry in [["1個に戻す",0],["＋5",5],["＋10",10],["売れる分を選ぶ",-1]]:
    if entry[1]==-1 and _market_mode!="sell":continue
    var preset:=Sign.button(entry[0],"",_choose_amount.bind(entry[1]),"plain")
    preset.custom_minimum_size.x=85
    preset.set_meta("batch",entry[1])
    preset.disabled=true
    preset.tooltip_text="先に商品を選ぼう。数量を選んだだけでは取引しません。"
    amount.add_child(preset)
    _batches.append(preset)
 _quantity.value_changed.connect(func(_v):if _action!="":preview(_action,_item))
 _detail=UIKit.lbl(_message if _message!="" else "操作を選ぶと数量・金額・変更後を確認できます。",16);_detail.custom_minimum_size=Vector2(900,78);_detail.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;_body.add_child(_detail)
 if _winch:
  _detail.custom_minimum_size=Vector2(900,80)
  _detail.add_theme_font_size_override("font_size",18)
  if _message.is_empty():_detail.text={"market":"商品を選んで、数量と値段を見よう。","service":"給油か修理を選ぶと、値段がわかります。"}[id]
  else:_detail.add_theme_color_override("font_color",UIKit.MINT)
 _confirm=UIKit.button(("購入する" if _market_mode=="buy" else "売却する") if id=="market" else "確認して実行",confirm);_confirm.disabled=true;_body.add_child(_confirm)
 if _winch:
  _confirm.text="上から選んでください"
  _confirm.visible=_message.is_empty()
  _readable(_confirm)
  Sign.dress(_confirm,"check","gold",19)
 _refresh_summary()
func market_mode() -> String:
 return _market_mode
func market_visible_items() -> Array:
 return _market_items.duplicate()
func select_market_tab(mode:String) -> void:
 if mode not in ["buy","sell"] or _selection!="market":return
 _market_mode=mode;_message=""
 show_facility("market")
func _build_market_contents() -> void:
 _market_items=[];_market_buttons=[];_market_tabs=[]
 var tabs:=HBoxContainer.new();tabs.add_theme_constant_override("separation",12);_body.add_child(tabs)
 for mode in ["buy","sell"]:
  var label:="買う" if mode=="buy" else "売る"
  var b:=UIKit.button(("◆ " if mode==_market_mode else "")+label,func():select_market_tab(mode))
  b.name="MarketBuyTab" if mode=="buy" else "MarketSellTab"
  b.icon=GameData.tex("res://assets/ui/market_%s.svg"%mode);b.expand_icon=true;b.add_theme_constant_override("icon_max_width",32)
  b.custom_minimum_size=Vector2(200,48);b.add_theme_font_size_override("font_size",22)
  UIKit.style(b,mode==_market_mode);tabs.add_child(b);_market_tabs.append(b)
  if _winch:
   var stamp:=b.icon
   Sign.dress(b,"","on" if mode==_market_mode else "plain",21)
   b.icon=stamp
 var advice:="買いたいものを選ぼう。値段は1個分です。"
 if _market_mode=="sell":
  advice="ほかの仕事に使う分は残します。余った数だけ売れます。"
  if game.quarry_town_loop != null and game.get_meta("quarry_winch_trial",false):
   var protected:PackedStringArray=[]
   for it in TownDB.TIDE_SURPLUS:
    if game.storage.count_of(it)>0:
     var kept:int=game.quarry_town_loop.stock_for_recipe(it).held
     if kept>0:protected.append("%s%d"%[ItemDB.name_of(it),kept])
   if not protected.is_empty():advice="澄晶刃・浮桟橋の分（%s）を確保。残りの未予約分を売れます。"% "・".join(protected)
 _body.add_child(UIKit.lbl(advice,16))
 if _market_mode=="sell" and game.quarry_town_loop != null:
  var surplus_button := UIKit.button("売れる石を全部選ぶ", _preview_surplus_stone)
  _readable(surplus_button)
  surplus_button.disabled = game.town.available(GameData.Item.STONE) <= 0
  if surplus_button.disabled:surplus_button.text="売れる石はありません"
  tabs.add_child(surplus_button)
 var grid:=GridContainer.new();grid.columns=3;grid.add_theme_constant_override("h_separation",8);grid.add_theme_constant_override("v_separation",8)
 # Keep price, quantity, and confirmation stationary even with every surplus.
 var items:=ScrollContainer.new();items.custom_minimum_size=Vector2(906,125)
 items.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
 _body.add_child(items);items.add_child(grid)
 var catalog:Dictionary=game.town.market_prices(_market_mode)
 if _market_mode=="buy" and game.get_meta("quarry_winch_trial",false):
  _add_recovery_winch(grid)
 for it in catalog:
  var available:int=game.town.available(it)
  if _market_mode=="sell" and available<=0:continue
  _market_items.append(it)
  var label:="%s  %d Cr"%[ItemDB.name_of(it),catalog[it]]
  if _market_mode=="sell":label+=("  売却可 %d" if game.quarry_town_loop != null else "  所持 %d")%available
  var b:=UIKit.button(label,_choose_product.bind(it))
  b.icon=GameData.item_tex(it);b.expand_icon=true;b.add_theme_constant_override("icon_max_width",40)
  b.custom_minimum_size=Vector2(286,54);b.size_flags_horizontal=Control.SIZE_EXPAND_FILL;b.add_theme_font_size_override("font_size",16)
  if _winch:
   Sign.dress(b,"","sea",17)
   b.icon=GameData.item_tex(it)
  grid.add_child(b);_market_buttons.append(b)
 if _market_items.is_empty():_body.add_child(UIKit.lbl("今は売却できる素材がありません。回収して倉庫へ運びましょう。",16,UIKit.C_DIM))
func _add_recovery_winch(grid:GridContainer) -> void:
 var item:=GameData.Item.RECOVERY_WINCH
 var location:String=game.town.winch_location()
 var action:="buy_winch"
 var title:="ウインチ　%d Cr＋鉄鉱石%d個"%[TownDB.WINCH_PRICE,TownDB.WINCH_ORE]
 match location:
  "warehouse":action="equip_winch";title="回収ウインチを装備（倉庫）"
  "equipped":
   if VehicleLoadout.towing(game.base.vehicle_loadout):action="release_trailer";title="荷台を切り離す（牽引中）"
   else:action="remove_winch";title="回収ウインチを外す（装備中）"
  "elsewhere":title="回収ウインチ所持済み（倉庫外）"
 var b:=UIKit.button(title,func():preview(action,item))
 b.name="RecoveryWinch";b.icon=GameData.item_tex(item);b.expand_icon=true;b.add_theme_constant_override("icon_max_width",40)
 b.custom_minimum_size=Vector2(286,54);b.add_theme_font_size_override("font_size",16);b.disabled=location=="elsewhere"
 grid.add_child(b);_market_items.append(item);_market_buttons.append(b)
 _body.add_child(UIKit.lbl("旧採石場で荷台をつなぐと、積める重さが%d増えます。ウインチの重さは%dです。"%[VehicleLoadout.TOW_GAIN,CargoDB.size_of(item)],16))

func _choose_product(item:int) -> void:
 # Bulk purchases apply to exactly the selected item. Preserve a quantity entered
 # before choosing the first one, but never silently reuse it for a different item.
 if _winch and _item!=-1 and _item!=item:
  _quantity.set_value_no_signal(1)
 preview(_market_mode,item)

func _sale_cap() -> int:
 if _action=="sell" and _item>=0:return mini(int(_quantity.max_value),game.town.available(_item))
 return int(_quantity.max_value)

func _choose_amount(change:int) -> void:
 if _selection!="market" or _item<0 or _action not in ["sell","buy"] or not _quantity.editable:return
 var cap:=_sale_cap()
 if cap<1:return
 var n:=1 if change==0 else (cap if change<0 else mini(cap,int(_quantity.value)+change))
 _quantity.set_value_no_signal(n)
 preview(_action,_item)

func _preview_surplus_stone() -> void:
 if _selection!="market" or _market_mode!="sell" or _quantity==null: return
 var amount: int = game.town.available(GameData.Item.STONE)
 if amount <= 0: return
 if _market!=null:_market.spinner.set_count(mini(amount, int(_quantity.max_value)))
 else:_quantity.set_value_no_signal(mini(amount, int(_quantity.max_value)))
 preview("sell", GameData.Item.STONE)

func _row(entries:Array) -> void:
 var row:=HBoxContainer.new();row.add_theme_constant_override("separation",8);_body.add_child(row)
 for entry in entries:
  var a:String=entry[1];var it:int=entry[2]
  var b:=UIKit.button(entry[0],func():preview(a,it));b.custom_minimum_size.y=34;b.add_theme_font_size_override("font_size",15);b.size_flags_horizontal=Control.SIZE_EXPAND_FILL;row.add_child(b)
  if _winch:
   _readable(b)
   _action_buttons[b]=[a,it]
   var advised:bool=a=="fuel_cash" and game.base.fuel<GameData.FUEL_CAP
   Sign.dress(b,"","gold" if advised and _message.is_empty() and game.get_meta("guide_on",true) else "sea")

func preview(action:String,item:int=-1) -> void:
 if _service!=null:
  if _selection=="service":_service.preview(action,item)
  return
 if _orders!=null:
  if _selection=="missions":_orders.preview(action,item)
  return
 if _selection=="market" and action in ["buy","sell"] and action!=_market_mode:
  select_market_tab(action)
 if _market!=null:
  _market.preview(action,item)
  return
 _action=action;_item=item
 _confirm.show()
 if _winch and is_instance_valid(_room_back):UIKit.prompt(_room_back,false)
 if _selection=="market":
  _quantity.editable=action not in ["buy_winch","equip_winch","remove_winch","release_trailer"]
  if not _quantity.editable:_quantity.set_value_no_signal(1)
 var n:=int(_quantity.value) if action in ["buy","sell","fuel_cash","repair_cash"] else 1
 _quote=game.town.quote(action,item,n)
 if _winch:
  if _selection=="service":_quantity.editable=action in ["fuel_cash","repair_cash"]
  for step in ["More","Less"]:_quantity.get_parent().get_node(step).disabled=not _quantity.editable
  for b in _action_buttons:
   if b.has_meta("enamel"):b.remove_meta("enamel")
   Sign.dress(b,"","on" if _action_buttons[b]==[action,item] else "sea")
  if _selection=="market":
   for index in _market_buttons.size():
    var b:=_market_buttons[index]
    var art:=b.icon
    Sign.dress(b,"","on" if _market_items[index]==item else "sea",17)
    b.icon=art
   for preset in _batches:
    var step:int=preset.get_meta("batch")
    preset.disabled=not _quantity.editable or (step==0 and n==1) or (step>0 and n>=_sale_cap()) or (step<0 and n==_sale_cap())
    preset.tooltip_text="この商品は1個ずつ選べます。" if not _quantity.editable else "数量を選びます。下のボタンで決めるまで、取引はしません。"
    if step<0:preset.text="売れる分　%d個"%_sale_cap() if _quantity.editable else "売れる分を選ぶ"
  _detail.add_theme_color_override("font_color",UIKit.C_TEXT if _quote.ok else UIKit.GOLD)
  _confirm.text={"fuel_cash":"この値段で給油","fuel_item":"燃料を使う","repair_cash":"この値段で修理","repair_item":"修理板を使う"}.get(action,"決める")
 if _selection=="market":
  _confirm.text={"equip_winch":"装備する","remove_winch":"外す","release_trailer":"切り離す"}.get(action,"購入する" if _market_mode=="buy" else "売却する")
 _detail.text=_quote.text if _quote.ok else _quote.reason;_confirm.disabled=not _quote.ok
 if _winch:
  if _quote.ok and action in ["sell","buy"]:
   var article:=ItemDB.name_of(item)
   var current:int=game.storage.count_of(item)
   var final_n:=current+(-n if action=="sell" else n)
   var cash:int=game.town.credits
   var verb:="売る" if action=="sell" else "買う"
   _confirm.text="%sを%d個%s　｜　%d Cr %s"%[article,n,verb,absi(int(_quote.cost)),"受け取る" if action=="sell" else "支払う"]
   _detail.text="%s　%d個 × %d Cr　　倉庫 %d → %d個　　お金 %d → %d Cr"%[article,n,absi(int(_quote.cost))/n,current,final_n,cash,cash-int(_quote.cost)]
  elif not _quote.ok and action=="sell" and n>game.town.available(item):
   _detail.text="今売れる%sは%d個です。数量を減らそう。"%[ItemDB.name_of(item),game.town.available(item)]
  elif not _quote.ok and _quote.cost>game.town.credits and action!="buy_winch":
   _detail.text="お金があと%d Cr必要です。交易所で依頼をこなすか、市場で余った素材を売れます。"%(_quote.cost-game.town.credits)
  if not _quote.ok:
   _confirm.text="数量や方法を変えてください"
 if _quote.ok and game.get_meta("quarry_winch_trial",false) and action=="sell" and item==GameData.Item.IRON_ORE and game.town.winch_location()=="unowned":
  _detail.text+="\n"+WINCH_GOAL.sale_text(game.town.available(item),game.town.credits,n,-int(_quote.cost))
 if game.quarry_town_loop != null and action=="sell" and item==GameData.Item.STONE:
  _detail.text+="\n"+quarry_reserve_text()
 if _quote.ok and action=="sell" and game.get_meta("quarry_winch_trial",false) and item in NpcFuelFacility.MATERIALS and not game.world.npc_service.restored():
  var remaining: int = game.warehouse_discard_available(item) - n
  var need: int = NpcFuelFacility.MATERIALS[item]
  _detail.text+="\nD給油所の復旧　売却後の%s %d / %d個%s" % [ItemDB.name_of(item),remaining,need,"（あと%d個）" % (need-remaining) if remaining<need else ""]
func confirm() -> void:
 if _market!=null and not _market.ready_to_pay():return
 if _orders!=null and (_selection!="missions" or _confirm.disabled or _quote.is_empty()):return
 if _service!=null and (_selection!="service" or not _service.ready_to_pay()):return
 var before_service:Dictionary=_service.reading() if _service!=null else {}
 _confirm.disabled=true
 var completed_action:=_action
 var total:=int(_quote.get("n",0))
 var old_money:int=game.town.credits
 var old_stock:int=game.storage.count_of(game.town.supply_item) if completed_action=="claim_supply" else 0
 var old_fuel:float=game.base.fuel
 var ok:bool=game.town.execute(_quote);_quote={}
 _message="完了しました。次の操作は改めて選択してください。" if ok else "状態が変わったため実行しませんでした。再確認してください。"
 if ok and _winch:
  match completed_action:
   "accept_supply":_message="依頼を受けました。"
   "claim_supply":_message="%sを渡しました。お礼 ＋%d Cr　　お金 %d → %d Cr"%[game.town.supply_text(),game.town.credits-old_money,old_money,game.town.credits]
   "cancel_supply":_message="依頼をやめました。素材は残っています。"
   "fuel_cash","fuel_item":_message="給油しました。燃料 %.1f → %.1f　　お金 %d → %d Cr"%[old_fuel,game.base.fuel,old_money,game.town.credits]
   "repair_cash","repair_item":_message="修理しました。　お金 %d → %d Cr"%[old_money,game.town.credits]
   "buy","sell":_message="%sを%d個%s。　お金 %d → %d Cr"%[ItemDB.name_of(_item),total,"買いました" if completed_action=="buy" else "売りました",old_money,game.town.credits]
 if ok and completed_action=="buy_winch":_message="回収ウインチ1台を倉庫に入れました。商品欄の「回収ウインチを装備」で車体に取り付けられます。"
 if ok and completed_action=="equip_winch":_message="車体に回収ウインチを装備しました。"
 if ok and completed_action=="remove_winch":_message="回収ウインチを倉庫に戻しました。"
 if ok and completed_action=="release_trailer":_message="荷台を切り離しました。貨物はそのままです。"
 show_facility(_selection)
 if _orders!=null:_orders.receipt(completed_action,ok,old_money,old_stock)
 if _service!=null:_service.receipt(ok,before_service)
 if _market!=null:_market.receipt(ok)
func _process(delta:float) -> void:
 if _waiting:
  if not game.town.location_ok():close()
  elif game.town.entry_reason()=="":_waiting=false;open()
 if not is_open():return
 _street_refresh-=delta
 if _street_refresh<=0:
  _street_refresh=.25
  _refresh_summary()
# Esc closes the shop in a single step even while the amount has focus.
# A save dialogue above the counter, however, owns its own input.
func _input(event:InputEvent) -> void:
 if event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_F,KEY_B] and is_open() and not game.save_ui.is_open():
  get_viewport().set_input_as_handled()
  close()
  if event.keycode==KEY_B:game.craft_ui.open_entry("build:workbench")
  else:game.craft_ui.open()
  return
 if not (event is InputEventKey and event.pressed and not event.echo and event.keycode==KEY_ESCAPE):return
 if (_market!=null or _service!=null) and is_open() and _panel.visible and not game.save_ui.is_open():
  get_viewport().set_input_as_handled()
  show_street()
func _unhandled_input(event:InputEvent) -> void:
 if event is InputEventKey and event.pressed and not event.echo and is_open():
  if event.keycode==KEY_ESCAPE:
   if _panel.visible:show_street()
   elif quay!=null and quay.paper.visible:quay.hide_menu()
   else:close()
  get_viewport().set_input_as_handled()

class_name WorldMapUI
extends CanvasLayer
const FactoryBot = preload("res://bridge/quarry_factory_bot.gd")
const Enamel = preload("res://ui/voyage/brass.gd")
const Atlas = preload("res://ui/voyage/chart.gd")
var _chart
const STATION_LABEL := "D " + NpcFuelFacility.NAME
const VALLEY_LABEL := "C 4つの採集地"
var game
var _overlay: ColorRect
var _info: Label
var _departure_error := ""
var _confirm: Button
var _cancel: Button
var _target := ""
var _was_paused := false
var _nodes := {}
var _entry: Button
var _roads := {}
var _road_outlines := {}
var _node_labels := {}
var _marker: Polygon2D
var _pilot_marker: Line2D
var _where: Label
var _route_options: Button
var _travel_hint: Label
var _stop_box: VBoxContainer
var _check_each: CheckBox
var _path_index := 0
var _paths: Array=[]
var _path: Array=[]
var _reserved: Array=[]
var _resume: Button
var _clear_route: Button
var _land_box: VBoxContainer
var _land_action := ""
var _npc_action := ""
var _land_site := ""
var _land_revision := 0 # Transient UI generation; never saved.
var _title: Label
var _terrain: AreaBackdrop
var _target_marker: Label
var _summary_scroll: ScrollContainer
var _land_scroll: ScrollContainer
var _route_study_toggle: Button
var _route_study_box: VBoxContainer
var _route_study_open := false
var _c_reopen: Button
var _back: Button
var _from_town:=false

func _leave_map() -> void:
 var town:bool=_from_town and game.town.entry_reason().is_empty()
 close()
 if town:game.town_ui.open()

func _caption_input(event:InputEvent,id:String) -> void:
 # A single click on the place name has the same purpose as its icon.
 # Starting a trip always requires a separate button.
 if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and event.pressed:
  get_viewport().set_input_as_handled()
  if not _nodes[id].disabled:select_region(id)

func _caption_focus(id:String,hover:bool) -> void:
 var tag:Label=_node_labels[id]
 tag.mouse_default_cursor_shape=Control.CURSOR_ARROW if _nodes[id].disabled else Control.CURSOR_POINTING_HAND
 var selected:=id==_target
 var face:=UIKit.box(Color("315657") if hover else UIKit.INK, UIKit.GOLD if hover else (UIKit.MINT if selected else Color("88ae9e")),2,3)
 if selected:face.border_width_left=6
 tag.add_theme_stylebox_override("normal",face)


# Only translate names when drawing the valley route. Old saves keep their
# original region keys and event history, shared by the other maps.
const FACTORY_LABEL:="B 森の廃工場"

static func valley_route_text(text:String) -> String:
 var result:=text.replace(WorldMapDB.name_of("c_quarry",WorldMapDB.FIRST_REGION_A),VALLEY_LABEL)
 result=result.replace(WorldMapDB.name_of(FactoryBot.SITE,WorldMapDB.FIRST_REGION_A),FACTORY_LABEL)
 return result.replace(WorldMapDB.name_of(NpcFuelFacility.SITE,WorldMapDB.FIRST_REGION_A),STATION_LABEL)

func _ready() -> void:
 var profile:String=game.world.map_profile
 var first_region:=WorldMapDB.is_first_region(profile)
 var winch:bool=game.get_meta("quarry_winch_trial",false)
 layer=35
 process_mode=Node.PROCESS_MODE_ALWAYS
 var buttons:=CanvasLayer.new(); buttons.layer=12; add_child(buttons)
 _entry=UIKit.button("A地域マップ（検証） / 行先 (M)" if WorldMapDB.is_first_region(profile) else "エリアマップ / 行先 (M)",open)
 if winch:_entry.text="遠征路 / 行先 (M)"
 _entry.position=Vector2(1000,602); _entry.custom_minimum_size=Vector2(272,34); buttons.add_child(_entry)
 _overlay=ColorRect.new(); _overlay.color=Color(0,0,0,0.8); _overlay.set_anchors_preset(Control.PRESET_FULL_RECT); add_child(_overlay)
 var panel:=PanelContainer.new(); panel.position=Vector2(35,35); panel.custom_minimum_size=Vector2(1210,635)
 panel.add_theme_stylebox_override("panel",UIKit.box(UIKit.INK,UIKit.C_ACCENT,4,20)); _overlay.add_child(panel)
 var root:=VBoxContainer.new(); root.add_theme_constant_override("separation",14); panel.add_child(root)
 _title=UIKit.lbl("第1地域 A〜D ＋ 次地域入口（試遊版）" if WorldMapDB.is_first_region(profile) else "エリアマップ  /  砂漠交易圏",24,UIKit.C_ACCENT);root.add_child(_title)
 root.add_child(UIKit.lbl("行き先を選んだら、右のボタンで出発。目的地で止まります。" if winch else "閲覧中は時間停止。目的地と経路を選択 → 横スクロールで移動。中間地点は基本通過、最終地点は必ず停車。",16))
 var cols:=HBoxContainer.new(); root.add_child(cols)
 var map:=Control.new(); map.custom_minimum_size=Vector2(690,440); cols.add_child(map)
 if winch:
  map.clip_contents=true
  cols.add_theme_constant_override("separation",18)
 _terrain=AreaBackdrop.new();_terrain.profile=profile;_terrain.show_shortcut=not winch;_terrain.region_state=game.world.region_state;_terrain.custom_minimum_size=Vector2(690,440);map.add_child(_terrain)
 if winch:
  _terrain.hide()
  _chart=Atlas.new()
  map.add_child(_chart)
  _chart.prepare(self)
  panel.add_theme_stylebox_override("panel",Enamel.plate(Enamel.BOARD,Enamel.EDGE,22))
  _title.add_theme_color_override("font_color",Enamel.GOLD)
 for id in WorldMapDB.roads(profile):
  if not WorldMapDB.map_road_visible(id,profile): continue
  var ends:Array=WorldMapDB.road_ends(id,profile)
  if first_region:
   var outline:=Line2D.new(); outline.width=9; outline.default_color=Color("294137")
   outline.add_point(WorldMapDB.region_data(ends[0],profile).pos+Vector2(40,20)); outline.add_point(WorldMapDB.region_data(ends[1],profile).pos+Vector2(40,20)); map.add_child(outline); _road_outlines[id]=outline
  var line:=Line2D.new(); line.width=5; line.default_color=Color("99724c")
  line.add_point(WorldMapDB.region_data(ends[0],profile).pos+Vector2(40,20)); line.add_point(WorldMapDB.region_data(ends[1],profile).pos+Vector2(40,20)); map.add_child(line); _roads[id]=line
 for id in WorldMapDB.regions(profile):
  if not WorldMapDB.public_region(id,profile): continue
  var region_id:String=id
  var b:Button
  if winch:
   b=Button.new()
   b.icon=Enamel.icon({"a_start":"harbor","b_forest":"fix","c_quarry":"map","d_yard":"fuel"}.get(id,"map"))
   b.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
   b.icon_alignment=HORIZONTAL_ALIGNMENT_CENTER
   b.add_theme_constant_override("icon_max_width",30)
  else:
   var point:=MapPointButton.new()
   point.kind=WorldMapDB.node_kind(id,profile)
   b=point
  b.pressed.connect(func():select_region(region_id))
  b.tooltip_text=WorldMapDB.name_of(id,profile)
  var style:=UIKit.box(Color("49594a"),Color("ead19a"),3,8)
  style.set_corner_radius_all(24);b.add_theme_stylebox_override("normal",style)
  b.add_theme_stylebox_override("hover",UIKit.box(Color("697c5a"),Color("fff4ca"),3,8))
  b.position=WorldMapDB.region_data(id,profile).pos+Vector2(16,-4); b.custom_minimum_size=Vector2(48,48); map.add_child(b); _nodes[id]=b
  var label:=UIKit.lbl(WorldMapDB.name_of(id,profile),16,Color("fff1c9"))
  var label_width:=168.0 if winch else 204.0
  if winch:
   label.add_theme_stylebox_override("normal",UIKit.box(Color("17282b",0.96),Color("afad89"),1,3))
   label.add_theme_constant_override("outline_size",1)
   label.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
  var label_x:=clampf(24.0-label_width*0.5,4.0-b.position.x,map.custom_minimum_size.x-4.0-b.position.x-label_width)
  label.position=Vector2(label_x,51);label.custom_minimum_size=Vector2(label_width,24);label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;label.mouse_filter=Control.MOUSE_FILTER_IGNORE;b.add_child(label);_node_labels[id]=label
  if winch:
   b.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
   label.mouse_filter=Control.MOUSE_FILTER_STOP
   label.custom_minimum_size.y=44
   for state in ["normal","disabled","hover","pressed","focus"]:
    var disk:=Enamel.plate(Color("142d38") if state in ["normal","disabled"] else Color("205659"), Color("ffe49a") if state!="disabled" else Color("b4a384"),1)
    disk.set_corner_radius_all(24)
    b.add_theme_stylebox_override(state,disk)
   b.add_theme_color_override("icon_disabled_color",Color.WHITE)
   b.mouse_entered.connect(_caption_focus.bind(id,true))
   b.mouse_exited.connect(_caption_focus.bind(id,false))
   label.add_theme_font_size_override("font_size",17)
   label.gui_input.connect(_caption_input.bind(id))
   label.mouse_entered.connect(_caption_focus.bind(id,true))
   label.mouse_exited.connect(_caption_focus.bind(id,false))
   _caption_focus(id,false)
 _marker=Polygon2D.new(); _marker.polygon=PackedVector2Array([Vector2(-13,-8),Vector2(6,-8),Vector2(6,-4),Vector2(13,-4),Vector2(13,5),Vector2(-13,5)]); _marker.color=Color("ffe36a"); map.add_child(_marker)
 _pilot_marker=Line2D.new();_pilot_marker.width=3;_pilot_marker.default_color=Color("ffe36a");_pilot_marker.add_point(Vector2(-29,-29));_pilot_marker.add_point(Vector2(29,-29));_pilot_marker.add_point(Vector2(29,29));_pilot_marker.add_point(Vector2(-29,29));_pilot_marker.add_point(Vector2(-29,-29));_pilot_marker.hide();map.add_child(_pilot_marker)
 _where=UIKit.lbl("現在地",16,Color("ffe36a")); map.add_child(_where)
 _target_marker=UIKit.lbl("行き先",16,Color("75dacb"));_target_marker.mouse_filter=Control.MOUSE_FILTER_IGNORE;map.add_child(_target_marker)
 if winch:
  _pilot_marker.clear_points()
  for i in 33:_pilot_marker.add_point(Vector2.from_angle(float(i)*TAU/32.0)*28)
  for tag in [_where,_target_marker]:
   tag.add_theme_stylebox_override("normal",Enamel.plate(Enamel.DARK,Enamel.GOLD if tag==_where else Enamel.MINT,3))
   tag.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
   tag.custom_minimum_size.x=82
   tag.mouse_filter=Control.MOUSE_FILTER_IGNORE
 var summary_parent:Container
 var controls_parent:Container
 var normal_detail:VBoxContainer
 if first_region:
  # A地域では、移動の要点と出発/取消/閉じるを固定し、件数が増える地点保管だけを
  # 独立してスクロールさせる。通常地図の既存クリック位置は変えない。
  var pilot_detail:=VBoxContainer.new();pilot_detail.custom_minimum_size=Vector2(450,440);pilot_detail.add_theme_constant_override("separation",7);cols.add_child(pilot_detail)
  _summary_scroll=ScrollContainer.new();_summary_scroll.custom_minimum_size=Vector2(450,176);_summary_scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED;pilot_detail.add_child(_summary_scroll)
  var summary:=VBoxContainer.new();summary.custom_minimum_size=Vector2(430,0);summary.add_theme_constant_override("separation",7);_summary_scroll.add_child(summary);summary_parent=summary
  var primary:=VBoxContainer.new();primary.add_theme_constant_override("separation",4);pilot_detail.add_child(primary);controls_parent=primary
  _land_scroll=ScrollContainer.new();_land_scroll.custom_minimum_size=Vector2(450,96);_land_scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL;_land_scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED;pilot_detail.add_child(_land_scroll)
  _land_box=VBoxContainer.new();_land_box.custom_minimum_size=Vector2(430,0);_land_box.add_theme_constant_override("separation",4);_land_scroll.add_child(_land_box)
 else:
  normal_detail=VBoxContainer.new();normal_detail.custom_minimum_size=Vector2(450,0);normal_detail.add_theme_constant_override("separation",7);cols.add_child(normal_detail);summary_parent=normal_detail;controls_parent=normal_detail
 _info=UIKit.lbl("",17); _info.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART; _info.custom_minimum_size=Vector2(440,120); summary_parent.add_child(_info)
 _route_options=UIKit.button("",_next_route);summary_parent.add_child(_route_options)
 if first_region:
  _route_study_toggle=UIKit.button("経路比較（試作）",_toggle_route_study);summary_parent.add_child(_route_study_toggle)
  _route_study_box=VBoxContainer.new();_route_study_box.name="RouteStudy";_route_study_box.add_theme_constant_override("separation",4);summary_parent.add_child(_route_study_box)
 _stop_box=VBoxContainer.new();summary_parent.add_child(_stop_box)
 if not first_region:
  _land_box=VBoxContainer.new();_land_box.add_theme_constant_override("separation",4);normal_detail.add_child(_land_box)
 _check_each=CheckBox.new();_check_each.text="各地点で停車して確認";summary_parent.add_child(_check_each)
 _check_each.toggled.connect(func(value):game.journey.confirm_each=value)
 _resume=UIKit.button("予約経路を再開して閉じる",_resume_departure)
 summary_parent.add_child(_resume)
 _clear_route=UIKit.button("経路を解除（道中なら次の地点で停車）",func():game.journey.cancel_route();_target="";_path=[];_refresh())
 summary_parent.add_child(_clear_route)
 if first_region:
  _travel_hint=UIKit.lbl("移動（地点を選択して出発）",14,UIKit.C_ACCENT)
  controls_parent.add_child(_travel_hint)
 if first_region:
  _c_reopen=UIKit.button("Cの入場選択を開く",_reopen_c_choice)
  _c_reopen.name="CReopenChoice"
  _c_reopen.tooltip_text="現在停車中のC入口へ戻ります。採掘・ボス等の選択画面を開くだけで、入場や予約経路の変更は行いません。"
  if winch:
   _c_reopen.text="4つの採集地を選ぶ"
   _c_reopen.tooltip_text="採集地の入口と舟の加工場を開きます。"
  controls_parent.add_child(_c_reopen)
 _confirm=UIKit.button("出発して閉じる",_go); controls_parent.add_child(_confirm)
 _cancel=UIKit.button("引き返す / 移動要求を取り消す",_return); controls_parent.add_child(_cancel)
 _back=UIKit.button("閉じる / 時間を進める",_leave_map)
 controls_parent.add_child(_back)
 if winch:
  for b in [_confirm,_cancel,_back,_c_reopen]:
   b.custom_minimum_size.y=44
   b.add_theme_font_size_override("font_size",18)
   b.alignment=HORIZONTAL_ALIGNMENT_CENTER
  Enamel.dress(_confirm,"go","gold",19)
  Enamel.dress(_back,"back","plain",18)
  Enamel.dress(_cancel,"outside","plain",18)
  Enamel.dress(_c_reopen,"map","sea",18)
  _info.add_theme_font_size_override("font_size",18)
  _info.custom_minimum_size.x=424
  _info.add_theme_constant_override("line_spacing",2)
  _travel_hint.add_theme_font_size_override("font_size",17)
  _cancel.text="道を引き返す"
  _cancel.tooltip_text="今の移動をやめて、来た道を戻ります。"
  root.add_child(UIKit.lbl("4つの採集地　　翡翠の谷　／　風鳴りの段丘　／　白潮の干潟　／　巨樹の森床",18,UIKit.MINT))
  root.add_child(UIKit.lbl("街から採集地へは森を通ります。給油所からはまっすぐ行けます。",16,UIKit.C_DIM))
 else:
  root.add_child(UIKit.lbl("凡例：家＝開始地点　樹＝森　つるはし＝採石場　貨物＝ヤード　車体＝現在地　青緑＝行先" if first_region else "凡例：家＝村・採取　樹＝枯れ木の帯　塔＝都市・街画面　つるはし＝鉱山入口（Gで鉱床へ）　車体＝現在地",15,UIKit.C_DIM))
  root.add_child(UIKit.lbl("茶＝通行可　赤茶＝未解放　黄緑＝整地済み　青緑＝選択経路　黄＝走行中。B–Dは倒木撤去、旧緑道は第1地域突破で解放。" if first_region else "各道路2400・標準60で約40秒。未実装の地域は今回の地図に含めません。地形は固定傾向、現地の生物・敵は表示しません。",14,UIKit.C_DIM))
 _overlay.hide()
func open() -> void:
 _departure_error=""
 if not is_open():_from_town=game.town_ui!=null and game.town_ui.is_open()
 if not is_open():
  game.close_other_panels(self); _was_paused=get_tree().paused; get_tree().paused=true
 _overlay.show(); _target="";_path=[];_paths=[];_reserved=[]; _refresh()
 if _summary_scroll!=null:_summary_scroll.scroll_vertical=0
 if _land_scroll!=null:_land_scroll.scroll_vertical=0
func close() -> void:
 _land_revision+=1
 _npc_action="";game.world.npc_service.cancel_quote()
 _land_action="";_land_site=""
 if not is_open(): return
 _overlay.hide(); _target=""; game.set_source_focus(-1); get_tree().paused=_was_paused
func is_open() -> bool: return _overlay!=null and _overlay.visible
func _reopen_c_choice() -> void:
 if not is_open() or game.mine_arrival_gate==null:return
 game.mine_arrival_gate.reopen_from_map()
func select_region(id: String) -> void:
 _departure_error=""
 if _summary_scroll!=null:_summary_scroll.scroll_vertical=0
 _target=id;_paths=WorldMapDB.paths(game.journey.anchor(),id,game.world.map_profile,game.world.region_state,game.world.region_completion);_path=[];_reserved=[]
 if game.get_meta("quarry_winch_trial",false):
  var route: Array = game.quarry_town_loop.route_to(id)
  _paths = [] if route.is_empty() else [route]
 _path_index=0
 if not _paths.is_empty():_path=_paths[0].duplicate()
 _refresh()
func _next_route() -> void:
 if _paths.size()<2:return
 _path_index=(_path_index+1)%_paths.size();_path=_paths[_path_index].duplicate();_reserved=[];_refresh()
func _refresh() -> void:
 var w=game.world
 if _c_reopen!=null:
  var selecting_trip:bool=game.get_meta("quarry_winch_trial",false) and not _target.is_empty()
  _c_reopen.visible=not selecting_trip and game.mine_arrival_gate!=null and game.mine_arrival_gate.can_reopen_from_map()
 var profile:String=w.map_profile
 var source_focus: int = game.source_focus_item
 var source_regions: Array = WorldMapDB.known_regions_for_item(profile, source_focus) if source_focus >= 0 else []
 if _terrain!=null:
  _terrain.region_state=w.region_state
  _terrain.queue_redraw()
 var on_road:bool=w.phase in ["travel","arriving","turning"]
 var selected_roads:Array=[]
 var at:String=game.journey.anchor()
 var shown:Array=_path if not _path.is_empty() else game.journey.remaining
 if _path.is_empty() and w.phase in ["departing","travel","arriving"]:at=w.origin
 for node in shown:
  selected_roads.append(WorldMapDB.road_between(at,node,profile));at=node
 for id in _roads:
  var blocked:bool=not WorldMapDB.public_road(id,profile,w.region_state,w.region_completion)
  var graded:bool=WorldMapDB.road_is_graded(id,profile,w.region_state)
  var road_color:=Color("ffe36a") if id==w.road and w.phase!="stopped" else (Color("75dacb") if id in selected_roads else (Color("d8f29c") if graded else (Color("9a5544") if blocked else Color("99724c"))))
  var road_width:=8 if (id==w.road and w.phase!="stopped") or id in selected_roads else (7 if graded and WorldMapDB.is_first_region(profile) else 5)
  _roads[id].default_color=road_color;_roads[id].width=road_width
  if _road_outlines.has(id):_road_outlines[id].width=road_width+4;_road_outlines[id].default_color=Color("294137")
 var pilot:=WorldMapDB.is_first_region(profile)
 _marker.visible=w.active and not pilot; _pilot_marker.visible=w.active and pilot; _where.visible=w.active
 if w.active:
  var pos:Vector2=WorldMapDB.region_data(w.region,profile).pos+Vector2(45,-18)
  if on_road:
   var ends:Array=WorldMapDB.road_ends(w.road,profile)
   pos=(WorldMapDB.region_data(ends[0],profile).pos+Vector2(45,24)).lerp(WorldMapDB.region_data(ends[1],profile).pos+Vector2(45,24),w.progress/w.road_length())
  if pilot:
   if not on_road:pos=WorldMapDB.region_data(w.region,profile).pos+Vector2(40,20)
   else:
    var pilot_ends:Array=WorldMapDB.road_ends(w.road,profile)
    pos=(WorldMapDB.region_data(pilot_ends[0],profile).pos+Vector2(40,20)).lerp(WorldMapDB.region_data(pilot_ends[1],profile).pos+Vector2(40,20),w.progress/w.road_length())
   _pilot_marker.position=pos;_where.position=pos+Vector2(-20,-43)
  else:
   _marker.position=pos;_where.position=pos+Vector2(12,-10)
  _where.text="現在地"
 _target_marker.visible=_target!=""
 if _target_marker.visible:
  _target_marker.position=WorldMapDB.region_data(_target,profile).pos+Vector2(44,-24)
 for id in _nodes:
  _nodes[id].disabled=not w.active or w.phase not in ["stopped","departing","travel","arriving"] or WorldMapDB.paths(game.journey.anchor(),id,profile,w.region_state,w.region_completion).is_empty() or game.quarry.state!="road"
  _nodes[id].modulate=Color("75dacb") if id==_target else (Color("ffb75d") if id in source_regions else (Color.WHITE if pilot else (Color("ffd86e") if id==w.region and w.phase=="stopped" else Color.WHITE)))
  var node_tip := WorldMapDB.name_of(id, profile)
  var locked:bool=not WorldMapDB.region_accessible(id,profile,w.region_state,w.region_completion)
  _node_labels[id].text=WorldMapDB.name_of(id,profile)+("\n[未解放：第1地域突破後]" if locked else "")
  if locked:node_tip+="\n未解放：ボス撃破・帰還確定＋B–D再接続が必要です。"
  if id in source_regions:
   node_tip += "\n" + ItemDB.name_of(source_focus) + " の採取候補"
  _nodes[id].tooltip_text=node_tip
 _info.text=w.status_text()
 if pilot:
  var goal:Dictionary=w.region_goal_snapshot()
  _info.text+="\n"+goal.title+"\n"+goal.text
 if _departure_error!="":_info.text+="\n"+_departure_error
 if source_focus >= 0:
  var source_names: Array = source_regions.map(func(region): return WorldMapDB.name_of(region, profile))
  _info.text += "\n採取先を確認中: %s / 既知: %s" % [ItemDB.name_of(source_focus), ", ".join(source_names) if not source_names.is_empty() else "なし"]
 if w.active and w.phase=="stopped" and _target=="": _info.text+="\n"+WorldMapDB.hints(profile).get(w.region,"")
 _route_options.visible=not _paths.is_empty()
 _route_options.text="経路 %d / %d　次の経路を表示"%[_path_index+1,_paths.size()]
 _route_options.disabled=_paths.size()<2
 _check_each.set_pressed_no_signal(game.journey.confirm_each)
 _resume.visible=_target=="" and w.phase=="stopped" and not game.journey.remaining.is_empty()
 _resume.disabled=game.journey.hold_reason()!=""
 _resume.tooltip_text=game.journey.hold_reason()
 _clear_route.visible=_target=="" and not game.journey.remaining.is_empty()
 for child in _stop_box.get_children():_stop_box.remove_child(child);child.queue_free()
 for i in maxi(0,_path.size()-1):
  var stop:String=_path[i]
  var check:=CheckBox.new();check.text=WorldMapDB.name_of(stop,profile)+"で停車";check.button_pressed=stop in _reserved;_stop_box.add_child(check)
  check.toggled.connect(func(value):
   if value and stop not in _reserved:_reserved.append(stop)
   elif not value:_reserved.erase(stop))
 _confirm.disabled=true
 _confirm.text="出発して閉じる" if w.phase=="stopped" else "この先の経路を更新して閉じる"
 if not w.active:
  _confirm.text="鉱床を大鉱山入口に対応付ける" if game.quarry.sheltered() else "同意して村を出発地点にする"
  _confirm.disabled=game.quarry.state not in ["road","parked","recall"] or w.phase=="legacy_recall"
  _info.text+="\n旧保存には地域情報がありません。村への対応付けは仲間と荷物の帰還後に行います。物資・距離・鉱床残量は保持し、初期物資を配り直しません。"
 elif _target!="":
  _info.text+="\n行先："+WorldMapDB.name_of(_target,profile)+"\n"+WorldMapDB.hints(profile).get(_target,"")
  if not WorldMapDB.region_accessible(_target,profile,w.region_state,w.region_completion):_info.text+="\n未解放：ボス撃破・帰還確定＋B–D再接続が必要です。"
  var distance:float=_path_distance(_path,game.journey.anchor(),profile,w.region_state)
  if w.phase in ["departing","travel","arriving"]:distance+=w.road_length()-w.progress if w.direction==1 else w.progress
  _info.text+="\n経由："+" → ".join(_path.map(func(node):return WorldMapDB.name_of(node,profile)))
  if WorldMapDB.is_first_region(profile):
   _info.text+="\n距離 %.0f / 標準走行 約%.0f秒"%[distance,distance/60.0]
   _info.text+="\n"+_fuel_estimate_text(distance)
   _info.text+="\n未来の天候、暖房・精錬・燃料漏れは別消費。帰還待ちや採取時間は別。"
  else:
   _info.text+="\n距離 %.0f / 標準走行 約%.0f秒 / 燃料 約%.1f"%[distance,distance/60.0,distance*GameData.FUEL_PER_PX]
   _info.text+="\n暖房・精錬・天候は別消費。帰還待ちや採取時間は別。"
  _confirm.disabled=_nodes[_target].disabled
 if _target=="" and not game.journey.remaining.is_empty():
  _info.text+="\n予定："+" → ".join(game.journey.remaining.map(func(node):return WorldMapDB.name_of(node,profile)))
  _info.text+="\n停車予約："+(", ".join(game.journey.stops.map(func(node):return WorldMapDB.name_of(node,profile))) if not game.journey.stops.is_empty() else "最終地点のみ")
 if w.active and w.region=="old_mine" and w.phase=="stopped":
  _info.text+="\n\n採取地点(G)から既存の鉱床へ。地域移動は鉱床から街道へ戻ってから選べます。"
 _cancel.disabled=w.phase=="stopped"
 if w.recalling(): _info.text+="\n"+w.ready_reason()
 _refresh_route_study()
 _refresh_land()
 if game.get_meta("quarry_winch_trial",false):
  _refresh_winch_route()
  if _chart:
   for line in _roads.values():line.hide()
   for edge in _road_outlines.values():edge.hide()
   _chart.refresh(selected_roads)
   if w.phase=="stopped":
    _where.position=_pilot_marker.position-Vector2(41,66)
   else:
    _pilot_marker.hide()
    _where.hide()
   if _target!="":
    _target_marker.position=WorldMapDB.region_data(_target,profile).pos+Vector2(-1,-45)
    _target_marker.visible=not (_target==w.region and w.phase=="stopped")

func _refresh_winch_route() -> void:
 var w = game.world
 var loop = game.quarry_town_loop
 var at_station:bool=w.region==NpcFuelFacility.SITE and w.phase=="stopped"
 var station_open:bool=at_station and (_target=="" or _target==NpcFuelFacility.SITE)
 var at_factory:bool=w.phase=="stopped" and w.region==FactoryBot.SITE and loop.destination.is_empty()
 var factory_open:bool=at_factory and _target in ["",FactoryBot.SITE]
 var site_open:=station_open or factory_open
 var restored:bool=w.npc_service.restored()
 var station_status:="営業中" if restored else "未復旧"
 _title.text="旅の地図　　どこへ行こう？" if w.phase=="stopped" else "旅の地図　　移動中"
 _back.text="街に戻る" if _from_town else "地図を閉じる"
 _travel_hint.text="左の地図で行き先を選ぼう" if _target=="" else "行き先を確認して出発"
 if _target==loop.QUARRY and game.town.supply=="accepted":
  var missing:int=loop.supply_gap(game.town.supply_item,game.town.supply_count)
  if missing>0:_travel_hint.text="依頼と道具の分　%sをあと%d個"%[ItemDB.name_of(game.town.supply_item),missing]
 if w.phase!="stopped":_travel_hint.text="地図を閉じると旅が続きます"
 for id in _nodes:
  _nodes[id].disabled = loop.route_to(id).is_empty()
  if id not in [loop.TOWN, loop.VIA, loop.QUARRY, NpcFuelFacility.SITE]:_nodes[id].hide()
  # Tint the selected icon without dimming its caption.
  _nodes[id].self_modulate=_nodes[id].modulate
  _nodes[id].modulate=Color.WHITE
 _node_labels[loop.QUARRY].text=VALLEY_LABEL
 _nodes[loop.QUARRY].tooltip_text=VALLEY_LABEL+"　好きな場所を選んで採集できます。"
 var station_label:Label=_node_labels[NpcFuelFacility.SITE]
 station_label.text=STATION_LABEL+"\n"+station_status
 station_label.add_theme_color_override("font_color",Color("96f3cf") if restored else Color("ffd59c"))
 var station:Button=_nodes[NpcFuelFacility.SITE]
 station.tooltip_text=STATION_LABEL+"　"+station_status
 if at_station:station.disabled=false
 _node_labels[FactoryBot.SITE].text=FACTORY_LABEL
 for point in _node_labels:
  _caption_focus(point,false)
 var factory:Button=_nodes[FactoryBot.SITE]
 factory.tooltip_text="廃工場のキャリーボット　"+("修理済み" if FactoryBot.joined(game) else "修理に機械部品1個")
 if at_factory:factory.disabled=false
 for road in _roads:
  if road not in ["ab", "bc", "cd", "da"]:
   _roads[road].hide()
   if _road_outlines.has(road):_road_outlines[road].hide()
 _route_options.hide()
 _route_study_toggle.hide()
 _route_study_box.hide()
 _stop_box.hide()
 _check_each.hide()
 _clear_route.hide()
 _land_scroll.visible=site_open
 if site_open:_land_scroll.scroll_vertical=0
 _land_box.add_theme_constant_override("separation",8)
 _travel_hint.visible=not site_open
 _summary_scroll.custom_minimum_size.y=260 if _target in [NpcFuelFacility.SITE,FactoryBot.SITE] and not site_open else (158 if site_open else 180)
 var selected: bool = not loop.route_to(_target).is_empty()
 _confirm.disabled = not selected
 _confirm.visible=not site_open and selected
 _cancel.visible=not site_open and not _cancel.disabled
 _confirm.text = "街へ帰る" if _target == loop.TOWN else "4つの採集地へ出発　→"
 if _target==NpcFuelFacility.SITE:_confirm.text="給油所へ出発"
 elif _target==FactoryBot.SITE:_confirm.text="廃工場へ出発"
 _info.text = valley_route_text(w.status_text())
 if selected:
  var cost: Dictionary = loop.route_cost(_target)
  var fuel_reason: String = loop.departure_fuel_reason(_target)
  _confirm.disabled = not fuel_reason.is_empty()
  if not fuel_reason.is_empty():
   _info.text += "\n" + fuel_reason
   _travel_hint.text="燃料を足してから出発しよう"
  else:
   var secs:float=cost.distance/GameData.FUEL_STANDARD_SPEED
   _info.text+="\n標準で約%d秒　 燃料の残り %.1f"%[ceili(secs),game.base.fuel]
   _info.text+="\n使う燃料　片道 約%.1f　 往復 約%.1f"%[cost.fuel,cost.fuel*2.0]
   if game.base.fuel<cost.fuel:_info.text+="\n燃料が切れたら、ゆっくり帰ります。"
   elif _target==loop.QUARRY:
    _info.text+="\n着いたら4つの場所から選べます。"
    if game.get_meta("guide_on",true):
     _info.text+="\n初めてなら、谷で木材・石・鉄鉱石。"
   elif _target==loop.TOWN:_info.text+="\n街で荷物を渡したり、給油できます。"
 elif w.phase == "stopped":
  if not site_open:_info.text += "\n採集地へ行くと、仲間に素材集めを頼めます。"
 else:
  _info.text += "\n到着するまで自動で進みます。"
 if _target==NpcFuelFacility.SITE or station_open:
  _info.text+="\n"+station_plan()
 elif _target==FactoryBot.SITE or factory_open:
  if FactoryBot.joined(game):
   _info.text+="\nB廃工場　修理済み。"
   _info.text+="Cの旧採石場の荷運びを担当中です。" if FactoryBot.enabled(game) else "Cの旧採石場で「運搬に回す」を選ぶと、採取済みの荷を運びます。"
  else:
   _info.text+="\n機械部品1個でボットが仲間になります。"
   _info.text+="\n街の市場で%d Cr　使える部品 %d個\n旧採石場で、まとめて荷物を運べます。"%[TownDB.MACHINE_PARTS_PRICE,game.warehouse_discard_available(FactoryBot.PART)]
 elif w.region!=NpcFuelFacility.SITE and w.road not in ["cd","da"]:
  var encounter=game.vehicle_hunt.road_encounter
  if encounter!=null and encounter.resolved():
   _info.text += "\nB–C　サソリへの対処済み。"
  else:
   _info.text += "\nサソリは戦わずに通り過ぎられます。"
 if not _departure_error.is_empty():
  _info.text=_departure_error+"\n"+_info.text
  _summary_scroll.scroll_vertical=0

func station_plan() -> String:
 if game.world.npc_service.restored():
  return "営業中　給油後は地図でCを選び、谷へ直行。\n給油量に応じて支払い（最大%.0fで%d Cr）\nタンク %.1f ／ 所持 %d Cr" % [TownDB.SERVICE_UNIT,TownDB.SERVICE_PRICE,game.base.fuel,game.town.credits]
 var stock:=PackedStringArray()
 var missing:=PackedStringArray()
 for item in NpcFuelFacility.MATERIALS:
  var item_name:=ItemDB.name_of(item)
  var required:int=NpcFuelFacility.MATERIALS[item]
  var available:int=game.warehouse_discard_available(item)
  stock.append("%s %d/%d" % [item_name,available,required])
  if available<required:missing.append("%s%d" % [item_name,required-available])
 var credits:int=game.town.credits
 stock.append("資金 %d/%d Cr" % [credits,NpcFuelFacility.CREDITS])
 if credits<NpcFuelFacility.CREDITS:missing.append("%d Cr" % [NpcFuelFacility.CREDITS-credits])
 var readiness:="給油所で渡せます" if missing.is_empty() else "不足　あと "+"・".join(missing)
 return "\n".join(["復旧後はDで給油してCへ直行できます。", "　".join(stock),readiness,"木と石は谷へ。余りは街の市場で売れます。"])

func _toggle_route_study() -> void:
 _route_study_open=not _route_study_open
 _refresh_route_study()
 if _route_study_open:
  call_deferred("_focus_route_study")
func _focus_route_study() -> void:
 if _summary_scroll!=null:
  _summary_scroll.scroll_vertical=1000000
func _refresh_route_study() -> void:
 if _route_study_box==null:return
 for child in _route_study_box.get_children():
  _route_study_box.remove_child(child);child.queue_free()
 if not game.world.first_region():
  _route_study_box.hide()
  return
 _route_study_box.visible=_route_study_open
 if _route_study_toggle!=null:
  _route_study_toggle.text="経路比較（試作）: 閉じる" if _route_study_open else "経路比較（試作）: 開く"
 if not _route_study_open:return
 _route_study_box.add_child(UIKit.lbl("経路比較（表示のみ）",14,UIKit.C_ACCENT))
 for raw_card in WorldMapDB.first_region_route_study(game.world.region_state):
  var card:Dictionary=Dictionary(raw_card)
  var status:String=str(card.get("state","available"))
  var title:String=str(card.get("title",card.get("id","route")))
  var effect:String=str(card.get("effect",""))
  var cost:Dictionary=Dictionary(card.get("cost",{}))
  var suffix:String="将来案・未実装" if bool(card.get("preview_only",false)) else ("完了" if status=="complete" else ("要整備" if status=="blocked" else "比較可"))
  var row:=UIKit.lbl("%s  [%s]\n%s%s"%[title,suffix,effect,("\n"+_cost_text(cost)) if not cost.is_empty() else ""],12,UIKit.C_DIM)
  row.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;row.custom_minimum_size=Vector2(420,0);_route_study_box.add_child(row)
func _path_distance(path:Array,start:String,profile:String,state:Dictionary) -> float:
 var distance:=0.0
 var at:=start
 for node in path:
  distance+=WorldMapDB.road_length(WorldMapDB.road_between(at,node,profile),profile,state)
  at=node
 return distance
func _fuel_estimate(distance:float) -> float:
 var event_mult:float=game.director.burn_mult() if game.director!=null else 1.0
 var vehicle_mult:float=game.base.vehicle_fuel_mult() if game.base!=null else 1.0
 return distance*GameData.FUEL_PER_PX*event_mult*vehicle_mult
func _fuel_estimate_text(distance:float) -> String:
 var estimate:float=_fuel_estimate(distance)
 var tank:float=game.base.fuel if game.base!=null else 0.0
 var event_mult:float=game.director.burn_mult() if game.director!=null else 1.0
 var vehicle_mult:float=game.base.vehicle_fuel_mult() if game.base!=null else 1.0
 var shortage:=maxf(0.0,estimate-tank)
 var warning: String="　不足 %.1f"%shortage if shortage>0.0001 else "　足ります"
 return "走行燃料見込 %.1f / タンク %.1f（現在倍率 x%.2f）%s"%[estimate,tank,event_mult*vehicle_mult,warning]
func _clear_land_box() -> void:
 for child in _land_box.get_children():
  _land_box.remove_child(child);child.queue_free()
func _item_name(item:int) -> String:
 return GameData.ITEM_NAMES.get(item,str(item))
func _cost_text(cost:Dictionary) -> String:
 if cost.is_empty():return "費用なし"
 var rows:Array=[]
 for item in cost:rows.append(_item_name(item)+"×"+str(cost[item]))
 return "費用："+" / ".join(rows)
func _cost_availability_text(cost:Dictionary) -> String:
 if cost.is_empty():return "車両在庫：費用なし"
 var rows:Array=[]
 for item in cost:
  var needed:int=int(cost[item])
  var available:int=game.warehouse_discard_available(item)
  var shortage:=maxi(0,needed-available)
  rows.append(_item_name(item)+" "+str(available)+"/"+str(needed)+("（不足"+str(shortage)+"）" if shortage>0 else ""))
 return "車両在庫（予約分を除く）："+" / ".join(rows)
func _offer_land_preview(action:String,label:String) -> void:
 var site:String=game.world.region
 var revision:=_land_revision
 _land_box.add_child(UIKit.button(label,func():
  if not _land_context_current(site,revision):
   _refresh();return
  _land_action=action;_land_site=site
  _refresh()
  call_deferred("_reveal_land_preview",site,action,_land_revision)))
func _reveal_land_preview(site:String,action:String,revision:int) -> void:
 if not _land_reveal_current(site,action,revision):return
 # The rebuilt VBox may have grown while the ScrollContainer still has its old
 # range. Sort the parent, then scroll on the following frame, even while paused.
 _land_scroll.queue_sort()
 await get_tree().process_frame
 if not _land_reveal_current(site,action,revision):return
 _land_scroll.scroll_vertical=1000000
func _land_reveal_current(site:String,action:String,revision:int) -> bool:
 return _land_scroll!=null and is_open() and _land_action==action and _land_site==site and _land_context_current(site,revision)
func _land_context_current(site:String,revision:int) -> bool:
 return revision==_land_revision and game.world.land_operation_reason(site).is_empty()
func _refresh_land() -> void:
 if _land_box==null:return
 _land_revision+=1
 _clear_land_box()
 var w=game.world
 if _land_site!="" and _land_site!=w.region:_land_action="";_land_site=""
 if _land_action!="" and _land_site=="":_land_site=w.region
 if not w.first_region():return
 if game.get_meta("quarry_winch_trial",false):
  if w.phase=="stopped" and w.region==FactoryBot.SITE and _target in ["",FactoryBot.SITE] and game.quarry_town_loop.destination.is_empty():
   _npc_action="";w.npc_service.cancel_quote()
   _refresh_factory(_land_revision)
   return
  if w.phase!="stopped" or w.region!=NpcFuelFacility.SITE or (_target!="" and _target!=NpcFuelFacility.SITE):
   _npc_action="";w.npc_service.cancel_quote()
   return
  var station_reason:String=w.land_operation_reason(NpcFuelFacility.SITE)
  if station_reason.is_empty():
   _pump_desk(NpcFuelFacility.SITE,_land_revision)
  else:
   _npc_action="";w.npc_service.cancel_quote()
   _land_box.add_child(UIKit.lbl(station_reason,14,UIKit.C_DIM))
  return
 if w.region!=NpcFuelFacility.SITE:_npc_action="";w.npc_service.cancel_quote()
 var header:=UIKit.lbl("土地利用・地点保管（検証）",15,UIKit.C_ACCENT);_land_box.add_child(header)
 var reason:String=w.land_operation_reason()
 if not reason.is_empty():
  _land_box.add_child(UIKit.lbl(reason,13,UIKit.C_DIM));return
 var site:String=w.region
 var revision:=_land_revision
 if w.region==NpcFuelFacility.SITE:_refresh_npc(site,revision)
 if w.region in ["b_forest","d_yard"]:
  if w.site_built(w.region):
   var title:String=WorldTrip.REGION_A_BUILD[w.region].name
   _land_box.add_child(UIKit.lbl(title+"　保管 "+str(w.site_store_total(w.region))+" / "+str(w.site_capacity(w.region))+"個（車両は重量制）",13,Color("dcebc9")))
   var fuel_amount:float=GameData.FUEL_ITEMS[GameData.Item.FUEL]
   var fuel_note:=UIKit.lbl("予備燃料の引出先は車両倉庫です。\nタンク%.0f以下で運搬担当が1個を運び、%.0f給油します。"%[GameData.FUEL_CAP-fuel_amount,fuel_amount],12,UIKit.C_DIM)
   fuel_note.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
   _land_box.add_child(fuel_note)
   for item in [GameData.Item.WOOD,GameData.Item.STONE,GameData.Item.FOOD,GameData.Item.FUEL]:
    var local:int=game.warehouse_discard_available(item)
    var remote:int=int(w.site_store(w.region).get(item,0))
    var deposit:=UIKit.button(_item_name(item)+"を1預ける（車両・未予約 "+str(local)+"）",func():
     if _land_context_current(site,revision):w.deposit_to_site(item,1)
     _refresh())
    deposit.disabled=local<=0 or w.site_store_total(w.region)>=w.site_capacity(w.region)
    _land_box.add_child(deposit)
    var withdraw:=UIKit.button(_item_name(item)+"を1引出す（地点 "+str(remote)+"）",func():
     if _land_context_current(site,revision):w.withdraw_from_site(item,1)
     _refresh())
    withdraw.disabled=remote<=0 or game.storage.free_for(item)<=0
    _land_box.add_child(withdraw)
   _offer_land_preview("remove","保管庫を撤去（空のときだけ）")
  else:
   _offer_land_preview("build",WorldTrip.REGION_A_BUILD[w.region].name+"の計画を確認")
 if w.region in ["b_forest","d_yard"] and not bool(w.region_state.roads.bd.cleared):
  _offer_land_preview("clear_shortcut","B–D倒木近道の処理を確認")
 if w.region in ["a_start","b_forest"] and not bool(w.region_state.roads.ab.graded):
  _offer_land_preview("grade_ab","A–B整地の計画を確認")
 if _land_action=="":return
 var preview:Dictionary=w.land_preview(_land_action)
 if preview.is_empty():
  _land_action="";return
 _land_box.add_child(UIKit.lbl("確認："+str(preview.gain),13,Color("ffe3a0")))
 _land_box.add_child(UIKit.lbl(_cost_text(preview.cost)+"\n"+_cost_availability_text(preview.cost)+"\n"+str(preview.kept),12,UIKit.C_DIM))
 var can_confirm:bool=bool(preview.available)
 for item in preview.cost:
  if game.warehouse_discard_available(item)<int(preview.cost[item]): can_confirm=false
 var action:=_land_action
 var confirm:=UIKit.button("この計画を実行",func():
  if _land_context_current(site,revision) and _land_action==action:_confirm_land()
  else:_refresh())
 confirm.disabled=not can_confirm;_land_box.add_child(confirm)
 _land_box.add_child(UIKit.button("計画を取消（状態は変えない）",func():
  if revision==_land_revision:_land_action="";_land_site=""
  _refresh()))
func _refresh_factory(revision:int) -> void:
 var row:=HBoxContainer.new()
 _land_box.add_child(row)
 var icon:=TextureRect.new()
 icon.custom_minimum_size=Vector2(72,64)
 icon.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
 icon.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
 icon.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
 icon.texture=GameData.tex(FactoryBot.SPRITE)
 row.add_child(icon)
 var repaired:=FactoryBot.joined(game)
 row.add_theme_constant_override("separation",12)
 var units:int=game.warehouse_discard_available(FactoryBot.PART)
 var heading:="キャリーボットが仲間になりました" if repaired else "キャリーボットを直そう"
 var follow:="次は左の地図で「4つの採集地」へ" if repaired else "使える機械部品　%d / 1"%units
 var body:=VBoxContainer.new()
 row.add_child(body)
 body.add_child(UIKit.lbl(heading,19,Enamel.MINT if repaired else Enamel.GOLD))
 body.add_child(UIKit.lbl(follow,18,Enamel.IVORY))
 if repaired:return
 var reason:=FactoryBot.repair_reason(game)
 var repair:=UIKit.button("機械部品1個で修理して仲間にする",func():
  if _land_context_current(FactoryBot.SITE,revision):
   var result:=FactoryBot.repair(game)
   _departure_error=result.reason
  _refresh())
 repair.name="RepairCarryBot"
 repair.disabled=not reason.is_empty()
 Enamel.dress(repair,"fix","gold",18)
 repair.custom_minimum_size.y=46
 _land_box.add_child(repair)
 if not reason.is_empty():
  var why:=UIKit.lbl("街の市場で「機械部品」を買おう（%d Cr）"%TownDB.MACHINE_PARTS_PRICE if units<1 else reason,17,Enamel.ALERT)
  why.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
  _land_box.add_child(why)

# A single, stable action column. Never push the reversible choice beneath
# the scroll edge, even when the purchase is unavailable or the tank is full.
func _pump_desk(site:String,revision:int) -> void:
 var service=game.world.npc_service
 var fuel:bool=service.restored()
 var action:="fuel_cash" if fuel else "restore"
 var color:=Enamel.MINT if fuel else Enamel.GOLD
 var header:="給油所　営業中" if fuel else "お店を直すと、ここで給油できます"
 var reviewing:=_npc_action==action
 if reviewing:header="給油の見積り" if fuel else "使う材料とお金　　給油代は別です"
 _land_box.add_child(UIKit.lbl(header,19,color))
 if not reviewing:
  var prompt:="給油の見積り" if fuel else "復旧支援を確認"
  var preview:=UIKit.button(prompt,func():
   if not _land_context_current(site,revision):return
   _npc_action=action
   _land_action=""
   _refresh())
  Enamel.dress(preview,"fuel" if fuel else "fix","gold",19)
  preview.custom_minimum_size.y=46
  _land_box.add_child(preview)
  _land_box.add_child(UIKit.lbl("見積りを見てから、やめても大丈夫です。",17,Enamel.MUTED))
  return
 var q:Dictionary=service.quote(action)
 var after:int=game.town.credits-int(q.cost)
 var detail:String=q.reason
 if q.ok:
  var price:="お金　%d → %d Cr　（−%d Cr）"%[game.town.credits,after,q.cost]
  if fuel:
   detail="燃料　%.1f → %.1f　（＋%.1f）\n"%[game.base.fuel,game.base.fuel+float(q.amount),q.amount]+price
  else:
   var parts:=PackedStringArray()
   for item in q.materials:
    var units:int=game.warehouse_discard_available(item)
    parts.append("%s　%d → %d"%[ItemDB.name_of(item),units,units-int(q.materials[item])])
   detail="　　 ".join(parts)+"\n"+price
 var details:=UIKit.lbl(detail,18,Enamel.IVORY if q.ok else Enamel.ALERT)
 details.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
 _land_box.add_child(details)
 var confirm:=UIKit.button("この金額で給油" if fuel else "復旧して営業開始",func():
  if not _land_context_current(site,revision) or _npc_action!=action:return
  _npc_action=""
  if not service.execute(q):_departure_error="在庫が変わりました。もう一度確認しよう。"
  else:_departure_error=""
  _refresh())
 confirm.disabled=not q.ok
 Enamel.dress(confirm,"check","gold",19)
 confirm.custom_minimum_size.y=46
 _land_box.add_child(confirm)
 var reject:=UIKit.button("やめる",func():
  if revision!=_land_revision:return
  _npc_action=""
  service.cancel_quote()
  _refresh())
 Enamel.dress(reject,"back","plain",18)
 reject.custom_minimum_size.y=46
 _land_box.add_child(reject)

func _refresh_npc(site:String,revision:int) -> void:
 var service=game.world.npc_service
 var status:="営業中・現金給油のみ" if service.restored() else "未復旧・休業中"
 _land_box.add_child(UIKit.lbl(NpcFuelFacility.NAME+"  "+status,14,UIKit.C_ACCENT))
 if not game.get_meta("quarry_winch_trial",false):
  var note:=UIKit.lbl("備蓄がなくてもCrでタンクへ補給。街へ戻らずCへ再出発できます。\n所有・運営はNPC。下の自設保管庫とは別です。\n種類・D配置・復旧費は開発者暫定の試作です。",12,UIKit.C_DIM)
  note.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;_land_box.add_child(note)
 var action:="fuel_cash" if service.restored() else "restore"
 var label:="給油の見積り（最大%.0f / %d Cr）"%[TownDB.SERVICE_UNIT,TownDB.SERVICE_PRICE] if service.restored() else "復旧支援を確認（木%d・石%d・%d Cr）"%[NpcFuelFacility.MATERIALS[GameData.Item.WOOD],NpcFuelFacility.MATERIALS[GameData.Item.STONE],NpcFuelFacility.CREDITS]
 _land_box.add_child(UIKit.button(label,func():
  if _land_context_current(site,revision):_npc_action=action;_land_action=""
  _refresh()))
 if _npc_action!=action:return
 var q:Dictionary=service.quote(action)
 var details:String=q.text
 if game.get_meta("quarry_winch_trial",false) and action=="restore":
  details="木材%d・石%d・%d Crでお店を直します。給油代は別です。"%[NpcFuelFacility.MATERIALS[GameData.Item.WOOD],NpcFuelFacility.MATERIALS[GameData.Item.STONE],NpcFuelFacility.CREDITS]
 var detail:=UIKit.lbl(details+("\n"+q.reason if not q.ok else ""),17,UIKit.C_TEXT)
 detail.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;_land_box.add_child(detail)
 var confirm:=UIKit.button("復旧して営業開始" if action=="restore" else "この金額で給油",func():
  if _land_context_current(site,revision) and _npc_action==action:
   service.execute(q);_npc_action=""
  _refresh())
 confirm.disabled=not q.ok;_land_box.add_child(confirm)
 _land_box.add_child(UIKit.button("やめる",func():
  if revision==_land_revision:_npc_action="";service.cancel_quote()
  _refresh()))
 if game.get_meta("quarry_winch_trial",false):
  await get_tree().process_frame
  if is_instance_valid(confirm) and _land_context_current(site,revision) and confirm.is_visible_in_tree():
   _land_scroll.ensure_control_visible(confirm)

func _confirm_land() -> void:
 var w=game.world
 if not w.land_operation_reason(_land_site).is_empty():_refresh();return
 var ok:=false
 match _land_action:
  "build":ok=w.build_current_site()
  "clear_shortcut":ok=w.clear_shortcut()
  "grade_ab":ok=w.grade_ab()
  "remove":ok=w.remove_current_site()
 if ok:_land_action="";_land_site=""
 _refresh()
func _go() -> void:
 _departure_error="";game.world.departure_error=""
 if game.get_meta("quarry_winch_trial",false):
  var result: Dictionary = game.quarry_town_loop.depart(_target)
  if result.ok: close()
  else:
   _departure_error = str(result.reason)
   _refresh()
  return
 var ok:bool=game.journey.plan(_path,_reserved) if game.world.active else game.world.request_legacy_region()
 if ok: close()
 else:
  _departure_error=game.world.departure_error
  _refresh()
func _resume_departure() -> void:
 _departure_error="";game.world.departure_error=""
 if game.journey.resume():close()
 else:
  _departure_error=game.world.departure_error
  _refresh()
func _return() -> void:
 if game.world.cancel_or_return(): close()
func _unhandled_input(event: InputEvent) -> void:
 if event is InputEventKey and event.pressed and not event.echo:
  if event.keycode==KEY_M:
   if is_open(): _leave_map()
   else: open()
   get_viewport().set_input_as_handled()
  elif is_open() and event.keycode==KEY_ESCAPE:
   _leave_map(); get_viewport().set_input_as_handled()

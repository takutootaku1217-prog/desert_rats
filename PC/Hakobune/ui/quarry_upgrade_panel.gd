extends PanelContainer
## Only the optional vehicle comparison remains specific to the quarry.
var game
var gate
var armor_panel
var refresh_left:=0.0

func _ready()->void:
	name="QuarryUpgradePanel"
	hide()
	if game.get_meta("quarry_armor_trial",false):
		armor_panel=load("res://ui/quarry_armor_workshop.gd").new()
		armor_panel.game=game
		armor_panel.workshop=self
		add_child(armor_panel)
		add_theme_stylebox_override("panel",preload("res://ui/voyage/brass.gd").plate(Color("102632"),Color("c5995b"),16))
		position=Vector2(20,16)

func refresh()->void:
	if armor_panel!=null and visible:armor_panel.refresh()

func _process(delta:float)->void:
	if not visible:return
	refresh_left-=delta
	if refresh_left<=0:
		refresh_left=0.25
		refresh()

func open_armor_goal()->void:
	if armor_panel==null:return
	show()
	armor_panel.show()
	refresh()
	reset_size()

func close_armor_goal()->void:
	hide()
	game.craft_ui.open_entry("armor_plate_kit")

func _open_recipe(id:String)->void:
	hide()
	game.craft_ui.open_entry(id)

func _unhandled_input(ev:InputEvent)->void:
	if is_visible_in_tree() and ev.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close_armor_goal()

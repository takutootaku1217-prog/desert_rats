class_name BuildUI
extends CanvasLayer
## Keep the existing navigation target, with a single modal owner for F and B.
var game
var _overlay: Control

func _ready()->void:
	# Navigation still checks this slot for legacy modal visibility.
	_overlay=Control.new()
	_overlay.hide()
	add_child(_overlay)

func open()->void:
	game.craft_ui.open_entry("build:workbench")

func close()->void:
	# The shared CraftUI owns dismissal and any packing ticket.
	pass

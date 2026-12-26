extends "res://scripts/workshop_levels.gd"
## Compatibility entry for the original mine scene.
func purchase(id: String) -> Dictionary:
	return request(id)

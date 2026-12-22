extends RefCounted
## The valley owns this display pass. No replacement crew, stats or save keys.
const CLOTH := preload("cloth.gdshader")
const SHELL := preload("shell.gdshader")
const GROUND := preload("ground.gdshader")
const PIGMENT := preload("pigment.gdshader")
const EAST := preload("../../valley/art/bug-east-reference.png")
const LIBRARY := {
    "jade": {
        "attack": preload("jade_attack.png"),
        "dodge": preload("jade_dodge.png"),
        "gather": preload("jade_gather.png"),
        "hurt": preload("jade_hurt.png"),
        "idle": preload("jade_idle.png"),
        "mine": preload("jade_mine.png"),
        "ready": preload("jade_ready.png"),
        "walk": preload("jade_walk.png"),
    },
    "sky": {
        "attack": preload("sky_attack.png"),
        "dodge": preload("sky_dodge.png"),
        "gather": preload("sky_gather.png"),
        "hurt": preload("sky_hurt.png"),
        "idle": preload("sky_idle.png"),
        "mine": preload("sky_mine.png"),
        "walk": preload("sky_walk.png"),
    },
}
var active := true
var inks := {}
var shade := _bind(GROUND)
var scarf := _bind(CLOTH)
var shell := _bind(SHELL)
var cast

static func _bind(shader: Shader) -> ShaderMaterial:
	var paint := ShaderMaterial.new()
	paint.shader = shader
	return paint

func install(party) -> void:
	cast = party
	shell.set_shader_parameter(&"chitin",EAST)
	for actor in [cast.hunter,cast.worker]:
		inks[actor] = _bind(PIGMENT)
		actor.animation_changed.connect(_switch.bind(actor))
		_switch(actor)
	apply(true)

func _switch(actor) -> void:
	var atlas: Dictionary = LIBRARY["jade" if actor == cast.hunter else "sky"]
	inks[actor].set_shader_parameter(&"detail",atlas[actor.action])

func apply(enable: bool) -> void:
	active = enable
	for actor in [cast.hunter,cast.worker]:
		# The pigment shader replaces the entire sprite. Keep its jade version
		# available for the historical A/B/C viewer only, even after toggling V.
		actor.material = inks[actor] if active and actor != cast.hunter else null
		actor.shade.material = shade if active else null
	cast.original.material = scarf if active else null
	cast.bug.material = shell if active else null
	cast.field.wildlife.sunlight = active
	cast.refresh()

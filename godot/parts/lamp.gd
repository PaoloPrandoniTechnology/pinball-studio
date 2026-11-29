class_name Lamp
extends Part
## Insert luminoso. Se ha `mission`, lampeggia a freccia quando quell'obiettivo è da tirare.

enum State { OFF, ON, BLINK }

var state := State.OFF
var mission := ""
var _material: StandardMaterial3D
var _time := 0.0


func _build() -> void:
	mission = data.get("mission", "")
	var radius: float = data.get("radius", 0.09)
	_material = Shapes.material(color, 0.0, 0.25, 0.1)
	if data.get("arrow", false):
		var solid: Array = Shapes.prism(
			PackedVector2Array([Vector2(0, -radius * 1.8), Vector2(radius * 1.2, radius), Vector2(-radius * 1.2, radius)]), 0.001, 0.008)
		add_child(Shapes.mesh_node(solid[1], _material))
	else:
		add_child(Shapes.cylinder(radius, 0.008, _material, Vector3(0, 0.003, 0)))
	_apply(0.0)


## Accesa fissa (anteprima dell'editor).
func show_lit() -> void:
	_apply(1.0)


func _process(delta: float) -> void:
	_time += delta
	var phase := 0.0
	match state:
		State.ON:
			phase = 1.0
		State.BLINK:
			phase = 1.0 if fmod(_time * 3.0 + position.z, 1.0) < 0.55 else 0.0
	_apply(phase)


func _apply(phase: float) -> void:
	_material.albedo_color = color.darkened(0.7).lerp(color, phase)
	_material.emission_energy_multiplier = 0.08 + phase * 3.0

class_name Rollover
extends Part
## Corsia: si accende quando la pallina ci passa sopra.

var group := ""
var lit := false
var _material: StandardMaterial3D


func _build() -> void:
	group = data.get("group", "")
	_material = Shapes.material(color.darkened(0.55), 0.0, 0.3, 0.15)
	var capsule := CapsuleMesh.new()
	capsule.radius = 0.07
	capsule.height = 0.34
	var insert := Shapes.mesh_node(capsule, _material, Vector3(0, 0.004, 0))
	insert.rotation.x = PI / 2.0
	insert.scale = Vector3(1, 1, 0.12)
	add_child(insert)
	var sensor := Shapes.area(Shapes.box_shape(Vector3(0.26, 0.3, 0.2)), Vector3(0, 0.15, 0))
	sensor.body_entered.connect(_on_ball)
	add_child(sensor)


func _on_ball(node: Node3D) -> void:
	var ball := node as Ball
	if ball == null or not fresh(ball, 0.4):
		return
	set_lit(true)
	struck.emit(self, "rollover", ball)


func set_lit(value: bool) -> void:
	lit = value
	_material.albedo_color = color if value else color.darkened(0.55)
	_material.emission_energy_multiplier = 2.6 if value else 0.15


func reset() -> void:
	set_lit(false)

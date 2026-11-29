class_name Flipper
extends AnimatableBody3D
## Flipper mosso dal codice; il motore ricava la velocità del punto di contatto dal movimento.

const REST_DEG := -30.0
const ACTIVE_DEG := 30.0
const RETURN_SPEED := 16.0

var side := -1  # -1 sinistro, 1 destro
var length := 0.8
var up_speed := 26.0  # rad/s
var pressed := false
## rotazione aggiuntiva decisa nell'editor
var rest_offset := 0.0
## angolo "logico" tra riposo e attivo, in radianti
var swing := deg_to_rad(REST_DEG)


func setup(p_side: int, p_length: float, color := Color(0.85, 0.05, 0.1)) -> void:
	side = p_side
	length = p_length
	sync_to_physics = false
	collision_layer = 1
	collision_mask = 0
	var material := PhysicsMaterial.new()
	material.bounce = 0.12
	material.friction = 0.5
	physics_material_override = material
	var solid: Array = Shapes.prism(Shapes.tapered(length, 0.12, 0.068), 0.01, 0.3)
	var collision := CollisionShape3D.new()
	collision.shape = solid[0]
	add_child(collision)
	var rubber: Array = Shapes.prism(Shapes.tapered(length, 0.12, 0.068), 0.07, 0.17)
	var band := Mats.rubber(color).duplicate() as StandardMaterial3D
	band.emission_enabled = true
	band.emission = color
	band.emission_energy_multiplier = 0.18
	add_child(Shapes.mesh_node(rubber[1], band))
	var core: Array = Shapes.prism(Shapes.tapered(length, 0.1, 0.052), 0.02, 0.175)
	add_child(Shapes.mesh_node(core[1], Mats.white_plastic()))
	var cap: Array = Shapes.prism(Shapes.tapered(length, 0.095, 0.048), 0.17, 0.23)
	add_child(Shapes.mesh_node(cap[1], Mats.white_plastic()))
	var stripe: Array = Shapes.prism(Shapes.tapered(length * 0.72, 0.035, 0.014), 0.228, 0.236)
	add_child(Shapes.mesh_node(stripe[1], Shapes.material(color, 0.3, 0.25, 0.4)))
	add_child(Shapes.cylinder(0.055, 0.26, Shapes.chrome(), Vector3(0, 0.13, 0)))
	add_child(Shapes.screw(Vector3(0, 0.265, 0), 0.042))
	_apply()


func _physics_process(delta: float) -> void:
	var goal := deg_to_rad(ACTIVE_DEG if pressed else REST_DEG)
	var next := move_toward(swing, goal, (up_speed if pressed else RETURN_SPEED) * delta)
	if next != swing:
		swing = next
		_apply()


func _apply() -> void:
	rotation.y = rest_offset + (swing if side < 0 else PI - swing)


func tip() -> Vector3:
	return transform * Vector3(length, 0.0, 0.0)

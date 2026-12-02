class_name Flipper
extends AnimatableBody3D
## Flipper mosso dal codice; il motore ricava la velocità del punto di contatto dal movimento.

## misure e tempi quando il tavolo non li indica: lunghezza dal perno alla punta, raggi della gomma (unità)
const LENGTH := 0.74
const BASE_RADIUS := 0.12
const TIP_RADIUS := 0.068
const STROKE_DEG := 60.0
const UP_SPEED := 24.0  # rad/s
const RETURN_SPEED := 16.0  # rad/s
const BOUNCE := 0.12
const FRICTION := 0.5
## posizione di riposo prima della rotazione dell'editor: 30° sotto l'orizzontale
const REST_DEG := -30.0

var side := -1  # -1 sinistro, 1 destro
var length := LENGTH
var base_radius := BASE_RADIUS
var tip_radius := TIP_RADIUS
var stroke := deg_to_rad(STROKE_DEG)
var up_speed := UP_SPEED
var return_speed := RETURN_SPEED
var bounce := BOUNCE
var friction := FRICTION
var pressed := false
## rotazione aggiuntiva decisa nell'editor
var rest_offset := 0.0
## angolo "logico" tra riposo e attivo, in radianti
var swing := deg_to_rad(REST_DEG)


## Il flipper descritto da un elemento del tavolo; `stretch` lo allunga (Allenamento).
func configure(e: Dictionary, stretch: float, color: Color) -> void:
	base_radius = PartFields.value(e, "base_radius")
	tip_radius = PartFields.value(e, "tip_radius")
	stroke = deg_to_rad(PartFields.value(e, "stroke"))
	up_speed = stroke / PartFields.value(e, "up_time")
	return_speed = stroke / PartFields.value(e, "down_time")
	bounce = PartFields.value(e, "bounce")
	friction = PartFields.value(e, "friction")
	rest_offset = deg_to_rad(e.get("angle", 0.0))
	position = Vector3(e.get("x", 0.0), 0.0, e.get("z", 0.0))
	setup(-1 if PartFields.value(e, "side") == "left" else 1, PartFields.value(e, "length") * stretch, color)


func setup(p_side: int, p_length: float, color := Color(0.85, 0.05, 0.1)) -> void:
	side = p_side
	length = p_length
	sync_to_physics = false
	collision_layer = 1
	collision_mask = 0
	var material := PhysicsMaterial.new()
	material.bounce = bounce
	material.friction = friction
	physics_material_override = material
	var solid: Array = Shapes.prism(Shapes.tapered(length, base_radius, tip_radius), 0.01, 0.3)
	var collision := CollisionShape3D.new()
	collision.shape = solid[0]
	add_child(collision)
	var rubber: Array = Shapes.prism(Shapes.tapered(length, base_radius, tip_radius), 0.07, 0.17)
	var band := Mats.rubber(color).duplicate() as StandardMaterial3D
	band.emission_enabled = true
	band.emission = color
	band.emission_energy_multiplier = 0.18
	add_child(Shapes.mesh_node(rubber[1], band))
	# corpo e coperchio di plastica restano dentro la gomma
	var core: Array = Shapes.prism(Shapes.tapered(length, base_radius - 0.02, tip_radius - 0.016), 0.02, 0.175)
	add_child(Shapes.mesh_node(core[1], Mats.white_plastic()))
	var cap: Array = Shapes.prism(Shapes.tapered(length, base_radius - 0.025, tip_radius - 0.02), 0.17, 0.23)
	add_child(Shapes.mesh_node(cap[1], Mats.white_plastic()))
	var stripe: Array = Shapes.prism(Shapes.tapered(length * 0.72, 0.035, 0.014), 0.228, 0.236)
	add_child(Shapes.mesh_node(stripe[1], Shapes.material(color, 0.3, 0.25, 0.4)))
	add_child(Shapes.cylinder(0.055, 0.26, Shapes.chrome(), Vector3(0, 0.13, 0)))
	add_child(Shapes.screw(Vector3(0, 0.265, 0), 0.042))
	# il flipper si muove tutto insieme: le sue parti si uniscono tra loro
	Shapes.merge_static(self)
	_apply()


func _physics_process(delta: float) -> void:
	var goal := deg_to_rad(REST_DEG) + (stroke if pressed else 0.0)
	var next := move_toward(swing, goal, (up_speed if pressed else return_speed) * delta)
	if next != swing:
		swing = next
		_apply()


func _apply() -> void:
	rotation.y = rest_offset + (swing if side < 0 else PI - swing)


func tip() -> Vector3:
	return transform * Vector3(length, 0.0, 0.0)

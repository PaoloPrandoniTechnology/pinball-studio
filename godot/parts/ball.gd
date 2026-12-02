class_name Ball
extends RigidBody3D

const RADIUS := 0.135
const MAX_SPEED := 28.0
const GRAVITY := 98.1  # unità/s² (1 unità = 10 cm)

var slope_deg := Modes.SLOPE_DEG
## secondi prima del lancio automatico (multiball, ball save); < 0 = lancio manuale
var auto_launch := -1.0
var launched := false
## trattenuta da un kicker
var held := false
var cooldown := 0.0
var still := 0.0
var anchor := Vector3.ZERO


func _init() -> void:
	mass = 0.8
	gravity_scale = 0.0
	continuous_cd = true
	can_sleep = false
	linear_damp = 0.04
	angular_damp = 0.1
	collision_layer = 2
	collision_mask = 1 | 2
	var material := PhysicsMaterial.new()
	material.bounce = 0.18
	material.friction = 0.25
	physics_material_override = material
	var shape := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = RADIUS
	shape.shape = sphere
	add_child(shape)
	var mesh := MeshInstance3D.new()
	var ball := SphereMesh.new()
	ball.radius = RADIUS
	ball.height = RADIUS * 2.0
	ball.radial_segments = 48
	ball.rings = 24
	mesh.mesh = ball
	var steel := StandardMaterial3D.new()
	steel.albedo_color = Color(0.97, 0.98, 1.0)
	steel.metallic = 1.0
	steel.roughness = 0.05
	# bordo luminoso per staccarla dal piano scuro
	steel.emission_enabled = true
	steel.emission = Color(0.55, 0.65, 0.8)
	steel.emission_energy_multiplier = 0.12
	mesh.material_override = steel
	add_child(mesh)
	# alone leggero: la pallina resta sempre individuabile
	var light := OmniLight3D.new()
	light.light_color = Color(0.75, 0.85, 1.0)
	light.light_energy = 0.7
	light.omni_range = 1.1
	light.position.y = 0.3
	light.top_level = false
	light.visible = Stage.deco_lights
	light.add_to_group("deco_light")
	add_child(light)


func _ready() -> void:
	var a := deg_to_rad(slope_deg)
	constant_force = Vector3(0.0, -cos(a), sin(a)) * GRAVITY * mass
	anchor = position


func _integrate_forces(state: PhysicsDirectBodyState3D) -> void:
	state.linear_velocity = state.linear_velocity.limit_length(MAX_SPEED)


## Velocità impressa già in rotolamento: senza rotazione l'attrito ne mangerebbe quasi un terzo.
func roll(velocity: Vector3) -> void:
	linear_velocity = velocity
	angular_velocity = Vector3.UP.cross(velocity) / RADIUS


## Teletrasporto sicuro di un corpo rigido (kicker, rimessa in gioco).
func place(at: Vector3, velocity := Vector3.ZERO) -> void:
	position = at
	roll(velocity)
	PhysicsServer3D.body_set_state(get_rid(), PhysicsServer3D.BODY_STATE_TRANSFORM, global_transform)
	PhysicsServer3D.body_set_state(get_rid(), PhysicsServer3D.BODY_STATE_LINEAR_VELOCITY, velocity)
	PhysicsServer3D.body_set_state(get_rid(), PhysicsServer3D.BODY_STATE_ANGULAR_VELOCITY, angular_velocity)

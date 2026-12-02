class_name Bumper
extends Part
## Pop bumper a fungo: calcia la pallina in direzione radiale.

const KICK := 8.5
const RADIUS := 0.3

var radius := RADIUS
var _cap: Node3D
var _light: OmniLight3D


func _build() -> void:
	radius = data.get("radius", RADIUS)
	var body := Shapes.static_body(Shapes.cylinder_shape(radius * 0.8, 0.5), 0.4)
	body.position.y = 0.25
	add_child(body)
	var sensor := Shapes.area(Shapes.cylinder_shape(radius * 0.8 + 0.025, 0.4), Vector3(0, 0.2, 0))
	sensor.body_entered.connect(_on_ball)
	add_child(sensor)
	add_child(fixed(Shapes.cylinder(radius, 0.03, Mats.white_plastic(), Vector3(0, 0.015, 0))))
	add_child(fixed(Shapes.ring(radius * 0.96, 0.022, Shapes.chrome(), Vector3(0, 0.035, 0))))
	add_child(fixed(Shapes.ring(radius * 0.68, 0.018, Shapes.chrome(), Vector3(0, 0.12, 0))))
	for i in 4:
		var a := i * TAU / 4.0 + PI / 4.0
		add_child(fixed(Shapes.cylinder(0.016, 0.32, Shapes.chrome(), Vector3(cos(a), 0, sin(a)) * radius * 0.72 + Vector3(0, 0.17, 0))))
	add_child(Shapes.cylinder(radius * 0.62, 0.3, Shapes.material(Color(0.95, 0.95, 1.0, 0.55), 0.0, 0.1, 0.2), Vector3(0, 0.17, 0)))
	_cap = Node3D.new()
	_cap.position.y = 0.36
	_cap.add_child(Shapes.cylinder(radius * 0.98, 0.05, Shapes.chrome()))
	_cap.add_child(Shapes.cylinder(radius * 0.9, 0.14, glowing(color, 0.7), Vector3(0, 0.08, 0), radius * 0.45))
	_cap.add_child(Shapes.cylinder(radius * 0.28, 0.03, glowing(Color.WHITE, 0.9), Vector3(0, 0.16, 0)))
	_cap.add_child(Shapes.ring(radius * 0.9, 0.016, Shapes.chrome(), Vector3(0, 0.02, 0)))
	var dome := SphereMesh.new()
	dome.radius = radius * 0.62
	dome.height = radius * 0.21
	dome.is_hemisphere = true
	_cap.add_child(Shapes.mesh_node(dome, Shapes.material(Color(color.lightened(0.5), 0.28), 0.0, 0.02), Vector3(0, 0.13, 0)))
	for i in 3:
		var a := i * TAU / 3.0
		_cap.add_child(Shapes.screw(Vector3(cos(a) * radius * 0.72, 0.115, sin(a) * radius * 0.72), 0.022))
	# il cappello si muove tutto insieme: le sue parti si uniscono tra loro
	Shapes.merge_static(_cap)
	add_child(_cap)
	_light = OmniLight3D.new()
	_light.light_color = color
	_light.light_energy = 0.5
	_light.omni_range = 1.4
	_light.position.y = 0.75
	_light.visible = Stage.deco_lights
	_light.add_to_group("deco_light")
	add_child(_light)


func _on_ball(node: Node3D) -> void:
	var ball := node as Ball
	if ball == null or not fresh(ball, 0.08):
		return
	var away := ball.global_position - global_position
	away.y = 0.0
	away = away.normalized()
	var v := ball.linear_velocity
	var along := v.dot(away)
	ball.roll(v + away * (maxf(data.get("force", KICK), -along * 0.8) - along))
	flash()
	struck.emit(self, "bumper", ball)


func _animate(level: float) -> void:
	_cap.scale = Vector3.ONE * (1.0 + level * 0.16)
	_light.light_energy = 0.5 + level * 3.0

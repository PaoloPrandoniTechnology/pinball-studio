class_name Sling
extends Part
## Sling-shot triangolare: il lato dal primo al terzo punto è l'elastico che calcia.

const KICK := 5.5

var _band: Node3D
var _normal := Vector3.ZERO
var _rest := Vector3.ZERO


func _build() -> void:
	position = Vector3.ZERO
	var points := PackedVector2Array()
	for p in data.points:
		points.append(Vector2(p[0], p[1]))
	# triangolo schiacciato (capita durante un trascinamento): niente geometria
	if absf((points[1] - points[0]).cross(points[2] - points[0])) < 0.004:
		return
	var solid: Array = Shapes.prism(points, 0.0, 0.3)
	add_child(Shapes.static_body(solid[0], 0.35))
	var plastic: Array = Shapes.prism(points, 0.27, 0.31)
	add_child(Shapes.mesh_node(plastic[1], glowing(Color(color, 0.75), 0.25)))
	for p in points:
		add_child(fixed(Shapes.cylinder(0.04, 0.33, Shapes.chrome(), Vector3(p.x, 0.165, p.y))))
		add_child(fixed(Shapes.ring(0.058, 0.024, Mats.rubber(Color(0.92, 0.9, 0.84)), Vector3(p.x, 0.16, p.y))))
		add_child(fixed(Shapes.screw(Vector3(p.x, 0.34, p.y))))
	var a := points[0]
	var b := points[2] if points[2].distance_to(points[0]) > 0.02 else points[0] + Vector2(0.02, 0.0)
	var centre := (points[0] + points[1] + points[2]) / 3.0
	var normal := (b - a).orthogonal().normalized()
	if normal.dot((a + b) / 2.0 - centre) < 0.0:
		normal = -normal
	_normal = Vector3(normal.x, 0.0, normal.y)
	var mid := (a + b) / 2.0
	_rest = Vector3(mid.x, 0.16, mid.y)
	_band = Shapes.box(Vector3(a.distance_to(b), 0.07, 0.045), Mats.rubber(Color(0.92, 0.9, 0.84)), _rest)
	_band.rotation.y = -(b - a).angle()
	add_child(_band)
	var sensor := Shapes.area(Shapes.box_shape(Vector3(a.distance_to(b) * 0.8, 0.3, 0.05)), _rest + _normal * 0.03)
	sensor.rotation.y = _band.rotation.y
	sensor.body_entered.connect(_on_ball)
	add_child(sensor)


func _on_ball(node: Node3D) -> void:
	var ball := node as Ball
	if ball == null or ball.linear_velocity.dot(_normal) > -0.9 or not fresh(ball, 0.15):
		return
	var v := ball.linear_velocity
	var along := v.dot(_normal)
	ball.roll(v + _normal * (data.get("force", KICK) - along))
	flash()
	struck.emit(self, "sling", ball)


func _animate(level: float) -> void:
	if _band == null:
		return
	_band.position = _rest + _normal * level * 0.07

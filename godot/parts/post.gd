class_name Post
extends Part
## Paletto: perno cromato con anello di gomma. Fermo, la pallina ci rimbalza contro.

const RADIUS := 0.08
const BOUNCE := 0.6
const HEIGHT := 0.34


func _init() -> void:
	still = true


func _build() -> void:
	var radius: float = data.get("radius", RADIUS)
	var body := Shapes.static_body(Shapes.cylinder_shape(radius, HEIGHT), data.get("bounce", BOUNCE), 0.6)
	body.position.y = HEIGHT / 2.0
	add_child(body)
	add_child(Shapes.cylinder(radius * 0.45, HEIGHT - 0.04, Shapes.chrome(), Vector3(0, (HEIGHT - 0.04) / 2.0, 0)))
	add_child(Shapes.ring(radius * 0.7, radius * 0.3, Mats.rubber(Color(0.06, 0.06, 0.07)), Vector3(0, 0.13, 0)))
	add_child(Shapes.cylinder(radius * 0.62, 0.03, Shapes.material(color, 0.15, 0.3, 0.5), Vector3(0, HEIGHT - 0.03, 0)))
	add_child(Shapes.screw(Vector3(0, HEIGHT - 0.005, 0)))

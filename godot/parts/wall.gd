class_name Wall
extends Part
## Guida metallica tra due punti (coordinate locali del tavolo).

const HEIGHT := 0.34

var metal: Material


func _build() -> void:
	var a := Vector2(data.x1, data.z1)
	var b := Vector2(data.x2, data.z2)
	var thick: float = data.get("thickness", 0.08)
	var mid := (a + b) / 2.0
	var length := maxf(0.02, a.distance_to(b))
	position = Vector3(mid.x, 0.0, mid.y)
	rotation.y = -(b - a).angle()
	var body := Shapes.static_body(Shapes.box_shape(Vector3(length, HEIGHT, thick)), data.get("bounce", 0.3))
	body.position.y = HEIGHT / 2.0
	add_child(body)
	var visible_height: float = data.get("height", HEIGHT * 0.8)
	add_child(Shapes.box(Vector3(length, visible_height, thick), metal if metal != null else Mats.chrome(), Vector3(0, visible_height / 2.0, 0)))
	for end in [-length / 2.0, length / 2.0]:
		var post := Shapes.static_body(Shapes.cylinder_shape(thick * 0.75, HEIGHT), 0.4)
		post.position = Vector3(end, HEIGHT / 2.0, 0)
		add_child(post)
		add_child(Shapes.cylinder(thick * 0.62, visible_height + 0.07, Shapes.chrome(), Vector3(end, (visible_height + 0.07) / 2.0, 0)))
		add_child(Shapes.ring(thick * 0.85, thick * 0.32, Mats.rubber(Color(0.07, 0.07, 0.08)), Vector3(end, 0.14, 0)))
		add_child(Shapes.cylinder(thick * 0.85, 0.035, glowing(color, 0.5), Vector3(end, visible_height + 0.06, 0)))
		add_child(Shapes.screw(Vector3(end, visible_height + 0.09, 0)))

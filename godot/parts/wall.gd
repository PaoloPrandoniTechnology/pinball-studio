class_name Wall
extends Part
## Guida tra due punti (coordinate locali del tavolo), di metallo, gomma, plastica o legno.

const HEIGHT := 0.34
## la parte che urta supera di poco quella visibile
const ABOVE := 0.068
## rimbalzo e attrito di ogni materiale
const MATERIALS := {
	"metal": {"bounce": 0.3, "friction": 0.2}, "rubber": {"bounce": 0.6, "friction": 0.8},
	"plastic": {"bounce": 0.35, "friction": 0.3}, "wood": {"bounce": 0.25, "friction": 0.4},
}

var metal: Material


func _init() -> void:
	still = true


func _build() -> void:
	var a := Vector2(data.x1, data.z1)
	var b := Vector2(data.x2, data.z2)
	var thick: float = data.get("thickness", 0.08)
	var mid := (a + b) / 2.0
	var length := maxf(0.02, a.distance_to(b))
	position = Vector3(mid.x, 0.0, mid.y)
	rotation.y = -(b - a).angle()
	var look: Dictionary = MATERIALS.get(data.get("material", "metal"), MATERIALS.metal)
	var visible_height: float = data.get("height", HEIGHT - ABOVE)
	var solid := visible_height + ABOVE
	var body := Shapes.static_body(Shapes.box_shape(Vector3(length, solid, thick)), data.get("bounce", look.bounce), look.friction)
	body.position.y = solid / 2.0
	add_child(body)
	match data.get("material", "metal"):
		"rubber":
			# fascia di gomma tesa tra i due paletti, all'altezza della pallina
			add_child(Shapes.box(Vector3(length, 0.07, thick), Mats.rubber(Color(0.06, 0.06, 0.07)), Vector3(0, 0.135, 0)))
		"plastic":
			add_child(Shapes.box(Vector3(length, visible_height, thick), Shapes.material(Color(color, 0.55), 0.0, 0.15), Vector3(0, visible_height / 2.0, 0)))
		"wood":
			add_child(Shapes.box(Vector3(length, visible_height, thick), Mats.wood(), Vector3(0, visible_height / 2.0, 0)))
		_:
			add_child(Shapes.box(Vector3(length, visible_height, thick), metal if metal != null else Mats.chrome(), Vector3(0, visible_height / 2.0, 0)))
	for end in [-length / 2.0, length / 2.0]:
		var post := Shapes.static_body(Shapes.cylinder_shape(thick * 0.75, solid), 0.4)
		post.position = Vector3(end, solid / 2.0, 0)
		add_child(post)
		add_child(Shapes.cylinder(thick * 0.62, visible_height + 0.07, Shapes.chrome(), Vector3(end, (visible_height + 0.07) / 2.0, 0)))
		add_child(Shapes.ring(thick * 0.85, thick * 0.32, Mats.rubber(Color(0.07, 0.07, 0.08)), Vector3(end, 0.14, 0)))
		add_child(Shapes.cylinder(thick * 0.85, 0.035, Shapes.material(color, 0.15, 0.3, 0.5), Vector3(end, visible_height + 0.06, 0)))
		add_child(Shapes.screw(Vector3(end, visible_height + 0.09, 0)))

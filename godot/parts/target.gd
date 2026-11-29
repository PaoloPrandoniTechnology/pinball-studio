class_name Target
extends Part
## Bersaglio fisso o a caduta; la faccia guarda verso +Z locale.

var drop := false
var group := ""
var down := false
var _body: StaticBody3D
var _face: Node3D


func _build() -> void:
	drop = data.get("drop", false)
	group = data.get("group", "")
	var width: float = data.get("width", 0.32)
	_body = Shapes.static_body(Shapes.box_shape(Vector3(width, 0.34, 0.1)), 0.4)
	_body.position.y = 0.17
	add_child(_body)
	_face = Node3D.new()
	_face.add_child(Shapes.box(Vector3(width, 0.28, 0.07), glowing(color, 0.5), Vector3(0, 0.15, 0)))
	_face.add_child(Shapes.cylinder(width * 0.22, 0.02, Shapes.material(Color(0.05, 0.05, 0.1)), Vector3(0, 0.15, 0.045)))
	(_face.get_child(1) as Node3D).rotation.x = PI / 2.0
	add_child(_face)
	var sensor := Shapes.area(Shapes.box_shape(Vector3(width, 0.3, 0.1 + 0.06)), Vector3(0, 0.16, 0))
	sensor.body_entered.connect(_on_ball)
	add_child(sensor)


func _on_ball(node: Node3D) -> void:
	var ball := node as Ball
	if ball == null or down or ball.linear_velocity.length() < 0.8 or not fresh(ball, 0.3):
		return
	flash()
	if drop:
		_set_down.call_deferred(true)
		down = true
	struck.emit(self, "target", ball)


func _set_down(value: bool) -> void:
	down = value
	(_body.get_child(0) as CollisionShape3D).disabled = value
	var tween := create_tween()
	tween.tween_property(_face, "position:y", -0.27 if value else 0.0, 0.12)


func reset() -> void:
	_set_down.call_deferred(false)

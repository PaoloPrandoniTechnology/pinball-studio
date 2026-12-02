class_name Spinner
extends Part
## Girandola su asse: la pallina la attraversa e ogni mezzo giro dà punti.

const WIDTH := 0.46
## frenata dell'asse: rallenta di DRAG·(1 + 0,15·velocità) rad/s ogni secondo
const DRAG := 6.0

var speed := 0.0  # rad/s
var _angle := 0.0
var _counted := 0
var _blade: Node3D


func _build() -> void:
	var width: float = data.get("width", WIDTH)
	for sx in [-1.0, 1.0]:
		add_child(fixed(Shapes.cylinder(0.03, 0.5, Shapes.chrome(), Vector3(sx * (width / 2.0 + 0.02), 0.25, 0))))
	_blade = Node3D.new()
	_blade.position.y = 0.42
	_blade.add_child(Shapes.box(Vector3(width, 0.24, 0.025), glowing(color, 0.6)))
	_blade.add_child(Shapes.box(Vector3(width * 0.6, 0.05, 0.03), Shapes.material(Color.WHITE, 0.0, 0.3, 0.8)))
	add_child(_blade)
	var sensor := Shapes.area(Shapes.box_shape(Vector3(width, 0.35, 0.08)), Vector3(0, 0.17, 0))
	sensor.body_entered.connect(_on_ball)
	add_child(sensor)


func _on_ball(node: Node3D) -> void:
	var ball := node as Ball
	if ball == null or not fresh(ball, 0.2):
		return
	speed = ball.linear_velocity.length() * 4.0
	flash()


func _tick(delta: float) -> void:
	if speed <= 0.0:
		return
	_angle += speed * delta
	speed = maxf(0.0, speed - delta * data.get("drag", DRAG) * (1.0 + 0.15 * speed))
	_blade.rotation.x = _angle
	var half := int(_angle / PI)
	if half > _counted:
		_counted = half
		struck.emit(self, "spinner", null)


func busy() -> bool:
	return speed > 0.0


func reset() -> void:
	speed = 0.0

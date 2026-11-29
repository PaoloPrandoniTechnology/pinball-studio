class_name Kicker
extends Part
## Buca che cattura la pallina, la trattiene e la espelle nella direzione `eject` (gradi, 0 = verso +X, 90 = verso il giocatore).

const HOLD := 1.1
const MAX_CAPTURE_SPEED := 11.0

var ball_held: Ball = null
var _timer := 0.0


func _build() -> void:
	add_child(Shapes.cylinder(0.27, 0.03, glowing(color, 0.8), Vector3(0, 0.012, 0)))
	add_child(Shapes.cylinder(0.2, 0.032, Shapes.material(Color(0.01, 0.01, 0.02)), Vector3(0, 0.015, 0)))
	var sensor := Shapes.area(Shapes.cylinder_shape(0.17, 0.3), Vector3(0, 0.15, 0))
	sensor.body_entered.connect(_on_ball)
	add_child(sensor)


func _on_ball(node: Node3D) -> void:
	var ball := node as Ball
	if ball == null or ball_held != null or ball.cooldown > 0.0 or ball.linear_velocity.length() > MAX_CAPTURE_SPEED:
		return
	ball_held = ball
	_timer = HOLD
	_capture.call_deferred(ball)
	flash()
	struck.emit(self, "kicker", ball)


func _capture(ball: Ball) -> void:
	if not is_instance_valid(ball):
		return
	ball.held = true
	ball.freeze = true
	ball.place(Vector3(global_position.x, Ball.RADIUS * 0.7, global_position.z))


func _tick(delta: float) -> void:
	if ball_held == null:
		return
	if not is_instance_valid(ball_held):
		ball_held = null
		return
	_timer -= delta
	if _timer > 0.0:
		return
	var ball := ball_held
	ball_held = null
	ball.freeze = false
	ball.held = false
	ball.cooldown = 0.8
	var a := deg_to_rad(data.get("eject", 90.0) + randf_range(-3.0, 3.0))
	var speed: float = data.get("power", 7.0)
	ball.place(Vector3(ball.position.x, Ball.RADIUS + 0.01, ball.position.z), Vector3(cos(a), 0.0, sin(a)) * speed)
	flash()
	struck.emit(self, "eject", ball)


func reset() -> void:
	ball_held = null

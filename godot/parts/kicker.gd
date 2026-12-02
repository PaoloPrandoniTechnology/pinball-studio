class_name Kicker
extends Part
## Buca che cattura la pallina, la trattiene e la espelle nella direzione `eject` (gradi, 0 = verso +X, 90 = verso il giocatore).
## Con `to` è l'ingresso di un passaggio sotterraneo: dopo `hold` la pallina sparisce sotto il piano e dopo `travel`
## secondi arriva alla destinazione (`send`, collegato da `TableBuilder.link_passages`).

const HOLD := 1.1
const POWER := 7.0
const TRAVEL := 1.0
const MAX_CAPTURE_SPEED := 11.0
## quota della pallina in viaggio: sotto il piano, dove nessuna la tocca
const UNDERGROUND := -0.6

var ball_held: Ball = null
## consegna la pallina alla destinazione del passaggio: func(ball: Ball, speed: float)
var send := Callable()
var _timer := 0.0
var _trips: Array = []  # [pallina, secondi al traguardo]
var _arrivals: Array = []  # palline giunte da un passaggio, in attesa che la buca si liberi


func _build() -> void:
	add_child(Shapes.cylinder(0.27, 0.03, glowing(color, 0.8), Vector3(0, 0.012, 0)))
	add_child(fixed(Shapes.cylinder(0.2, 0.032, Shapes.material(Color(0.01, 0.01, 0.02)), Vector3(0, 0.015, 0))))
	var sensor := Shapes.area(Shapes.cylinder_shape(0.17, 0.3), Vector3(0, 0.15, 0))
	sensor.body_entered.connect(_on_ball)
	add_child(sensor)


func _on_ball(node: Node3D) -> void:
	var ball := node as Ball
	if ball == null or ball_held != null or ball.cooldown > 0.0 or ball.linear_velocity.length() > MAX_CAPTURE_SPEED:
		return
	ball_held = ball
	_timer = data.get("hold", HOLD)
	wake()
	_capture.call_deferred(ball)
	flash()
	struck.emit(self, "kicker", ball)


func _capture(ball: Ball) -> void:
	if not is_instance_valid(ball):
		return
	ball.held = true
	ball.freeze = true
	ball.place(Vector3(global_position.x, Ball.RADIUS * 0.7, global_position.z))


## Pallina da un passaggio sotterraneo: appena la buca è libera la trattiene come una cattura.
func receive(ball: Ball, _speed: float) -> void:
	_arrivals.append(ball)
	wake()


func _tick(delta: float) -> void:
	for trip: Array in _trips.duplicate():
		trip[1] -= delta
		if trip[1] <= 0.0:
			_trips.erase(trip)
			if is_instance_valid(trip[0]):
				send.call(trip[0], float(data.get("power", POWER)))
	if ball_held != null and not is_instance_valid(ball_held):
		ball_held = null
	if ball_held == null and not _arrivals.is_empty():
		var next: Variant = _arrivals.pop_front()
		if is_instance_valid(next):
			ball_held = next
			_timer = data.get("hold", HOLD)
			ball_held.visible = true
			_capture(ball_held)
			flash()
	if ball_held == null:
		return
	_timer -= delta
	if _timer > 0.0:
		return
	var ball := ball_held
	ball_held = null
	if send.is_valid():
		# in viaggio: nascosta, ferma e trattenuta
		ball.visible = false
		ball.place(Vector3(global_position.x, UNDERGROUND, global_position.z))
		_trips.append([ball, float(data.get("travel", TRAVEL))])
		return
	ball.freeze = false
	ball.held = false
	ball.cooldown = 0.8
	var a := deg_to_rad(data.get("eject", 90.0) + randf_range(-3.0, 3.0))
	var speed: float = data.get("power", POWER)
	ball.place(Vector3(ball.position.x, Ball.RADIUS + 0.01, ball.position.z), Vector3(cos(a), 0.0, sin(a)) * speed)
	flash()
	struck.emit(self, "eject", ball)


func busy() -> bool:
	return ball_held != null or not _trips.is_empty() or not _arrivals.is_empty()


func reset() -> void:
	ball_held = null
	_trips.clear()
	_arrivals.clear()

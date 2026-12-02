class_name Gate
extends Part
## Cancelletto a senso unico in cima alla corsia di lancio: lascia salire, impedisce di rientrare.

var _body: StaticBody3D
var _a := Vector2.ZERO
var _dir := Vector2.ZERO
var balls: Array[Ball] = []
## palline per cui il cancelletto è aperto (id dell'istanza): l'eccezione si aggiunge e si toglie una volta sola
var _open := {}


func _build() -> void:
	_a = Vector2(data.x1, data.z1)
	var b := Vector2(data.x2, data.z2)
	_dir = b - _a if b.distance_to(_a) > 0.02 else Vector2(0.02, 0.0)
	var mid := (_a + b) / 2.0
	position = Vector3(mid.x, 0.0, mid.y)
	rotation.y = -_dir.angle()
	_body = Shapes.static_body(Shapes.box_shape(Vector3(_dir.length(), 0.34, 0.05)), 0.25)
	_body.position.y = 0.17
	add_child(_body)
	add_child(Shapes.box(Vector3(_dir.length(), 0.03, 0.02), glowing(color, 0.6), Vector3(0, 0.3, 0)))


## Sempre attivo: deve vedere da che parte arriva ogni pallina (uno o due per tavolo).
func busy() -> bool:
	return true


func _tick(_delta: float) -> void:
	for ball in balls:
		if not is_instance_valid(ball):
			continue
		var side := _dir.cross(Vector2(ball.position.x, ball.position.z) - _a)
		var id := ball.get_instance_id()
		# lato positivo = sotto il cancelletto (verso il giocatore): si passa
		if side > 0.0 and not _open.has(id):
			_open[id] = true
			_body.add_collision_exception_with(ball)
			ball.add_collision_exception_with(_body)
		elif side < -Ball.RADIUS * _dir.length() and _open.has(id):
			_open.erase(id)
			_body.remove_collision_exception_with(ball)
			ball.remove_collision_exception_with(_body)

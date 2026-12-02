class_name Kickback
extends Part
## Kickback in fondo alla corsia di fuga: la pallina che scende viene ributtata in gioco (`eject`, -90 = verso
## l'alto), poi serve `recharge` secondi prima che funzioni di nuovo. La spia resta accesa finché è carico.

const WIDTH := 0.3
const EJECT := -90.0
const POWER := 14.0
const RECHARGE := 2.0

var charged := true
var _timer := 0.0
var _lamp: StandardMaterial3D


func _build() -> void:
	var width: float = data.get("width", WIDTH)
	var sensor := Shapes.area(Shapes.box_shape(Vector3(width, 0.3, 0.2)), Vector3(0, 0.15, 0))
	sensor.body_entered.connect(_on_ball)
	add_child(sensor)
	# piattello del pistone e spia di carica
	add_child(fixed(Shapes.box(Vector3(width, 0.012, 0.16), Shapes.chrome(), Vector3(0, 0.006, 0))))
	add_child(fixed(Shapes.box(Vector3(width * 0.3, 0.08, 0.05), Mats.black_plastic(), Vector3(0, 0.04, 0.12))))
	_lamp = Shapes.material(color, 0.0, 0.3, 2.0)
	add_child(Shapes.cylinder(0.045, 0.008, _lamp, Vector3(0, 0.004, -0.17)))


func _on_ball(node: Node3D) -> void:
	var ball := node as Ball
	# solo la pallina che scende: quella rilanciata ripassa sul sensore salendo
	if ball == null or not charged or ball.held or ball.linear_velocity.z <= 0.0:
		return
	charged = false
	_timer = data.get("recharge", RECHARGE)
	_lamp.emission_energy_multiplier = 0.1
	wake()
	var a := deg_to_rad(data.get("eject", EJECT))
	ball.roll(Vector3(cos(a), 0.0, sin(a)) * float(data.get("power", POWER)))
	struck.emit(self, "kickback", ball)


func _tick(delta: float) -> void:
	if charged:
		return
	_timer -= delta
	if _timer <= 0.0:
		charged = true
		_lamp.emission_energy_multiplier = 2.0


func busy() -> bool:
	return not charged


func reset() -> void:
	charged = true
	_lamp.emission_energy_multiplier = 2.0

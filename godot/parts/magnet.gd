class_name Magnet
extends Part
## La «ragnatela»: quando è armata trattiene la pallina al centro e la rilancia verso l'alto.

const REACH := 0.42
const HOLD := 0.9
const RECHARGE := 9.0
## velocità media del rilancio (unità/s), con ±1,5 di caso
const POWER := 9.5

var armed := true
var _ball: Ball = null
var _timer := 0.0
var _web: StandardMaterial3D


func _build() -> void:
	_web = glowing(Color(0.9, 0.95, 1.0), 0.7)
	var reach: float = data.get("reach", REACH)
	for ring in [reach / 3.0, reach * 0.64, reach]:
		var torus := TorusMesh.new()
		torus.inner_radius = ring - 0.008
		torus.outer_radius = ring + 0.008
		var node := Shapes.mesh_node(torus, _web, Vector3(0, 0.006, 0))
		node.scale.y = 0.2
		add_child(node)
	for i in 8:
		var spoke := Shapes.box(Vector3(reach, 0.006, 0.012), _web, Vector3.ZERO)
		spoke.position = Vector3(cos(i * TAU / 8.0), 0.0, sin(i * TAU / 8.0)) * reach / 2.0 + Vector3(0, 0.006, 0)
		spoke.rotation.y = -i * TAU / 8.0
		add_child(spoke)
	var sensor := Shapes.area(Shapes.cylinder_shape(reach * 0.7, 0.3), Vector3(0, 0.15, 0))
	sensor.body_entered.connect(_on_ball)
	add_child(sensor)


func _on_ball(node: Node3D) -> void:
	var ball := node as Ball
	if ball == null or not armed or _ball != null or ball.held:
		return
	armed = false
	_ball = ball
	_timer = data.get("hold", HOLD)
	wake()
	flash()
	struck.emit(self, "magnet", ball)


func _tick(delta: float) -> void:
	_web.albedo_color.a = 1.0
	if _ball != null:
		if not is_instance_valid(_ball):
			_ball = null
			return
		_timer -= delta
		var to := global_position - _ball.global_position
		to.y = 0.0
		_ball.linear_velocity = _ball.linear_velocity.lerp(to * 9.0, minf(1.0, delta * 14.0))
		glow(0.6)
		if _timer <= 0.0:
			# rilancio verso la zona alta, con un po' di caso
			var power: float = data.get("power", POWER)
			_ball.roll(Vector3(randf_range(-2.5, 2.5), 0.0, -(power + randf_range(-1.5, 1.5))))
			_ball = null
			_timer = data.get("recharge", RECHARGE)
			flash()
	elif not armed:
		_timer -= delta
		if _timer <= 0.0:
			armed = true
			flash()


func busy() -> bool:
	return _ball != null or not armed


func reset() -> void:
	armed = true
	_ball = null

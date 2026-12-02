class_name Lift
extends Part
## Elevatore a coclea: la pallina entra dall'imbocco a filo del piano (orientato da `angle`, 0 = verso il giocatore), sale
## sull'asse a `rpm`/60 × `pitch` unità al secondo e in cima viene posata sulla rampa d'uscita, che parte dalla cima e
## segue `path` scendendo verso il piano. Più palline salgono distanziate di almeno un passo; le altre aspettano in fila.

const TOP := 0.7
const RPM := 60.0
const PITCH := 0.4
const RADIUS := 0.18
const RAMP_WIDTH := 0.4
## velocità con cui la pallina lascia la cima (unità/s)
const EXIT_SPEED := 2.0
## spazio minimo tra cima e vetro: la pallina ci deve passare
const UNDER_GLASS := 0.3

## faccia inferiore del vetro (`TableBuilder.GLASS` se il tavolo non la indica): la cima resta sotto
var glass := 1.1
var top := TOP
var ramp: Ramp = null
## falso se la rampa d'uscita non ha percorso: l'imbocco resta chiuso
var working := false
var _axis := Vector3.ZERO
var _mouth := Vector3.BACK
var _outer := RADIUS + 0.03
var _pitch := PITCH
var _turn := 1.0  # giri al secondo della vite
var _speed := 0.4
var _waiting: Array = []  # palline ferme davanti all'imbocco
var _riding: Array = []  # [pallina, quota raggiunta], dalla prima entrata
var _screw: Node3D


func _build() -> void:
	# i punti della rampa sono coordinate del tavolo: il nodo resta nell'origine
	position = Vector3.ZERO
	rotation = Vector3.ZERO
	_axis = Vector3(data.x, 0.0, data.z)
	top = maxf(UNDER_GLASS, minf(data.get("top", TOP), glass - UNDER_GLASS))
	_pitch = data.get("pitch", PITCH)
	_turn = data.get("rpm", RPM) / 60.0
	_speed = _turn * _pitch
	var radius: float = data.get("radius", RADIUS)
	var angle := deg_to_rad(data.get("angle", 0.0))
	_mouth = Basis(Vector3.UP, angle) * Vector3.BACK
	_outer = radius + 0.03
	# rampa d'uscita: parte dalla cima, mai sotto il piano
	var path := [[_axis.x, top, _axis.z]]
	for p: Array in data.path:
		path.append([p[0], maxf(0.0, p[1]), p[2]])
	ramp = Ramp.new()
	ramp.scoring = false
	ramp.setup({"id": "%s-rampa" % data.id, "type": "ramp", "path": path, "width": data.get("width", RAMP_WIDTH),
		"style": data.get("style", "wire"), "wall": data.get("wall", Ramp.WALL)}, color)
	add_child(fixed(ramp))
	working = ramp.curve.point_count >= 2
	# tubo trasparente pieno: si entra solo dall'imbocco
	var column := Shapes.static_body(Shapes.cylinder_shape(_outer, top - 0.02), 0.2, 0.3)
	column.position = _axis + Vector3(0, (top - 0.02) / 2.0, 0)
	add_child(column)
	add_child(Shapes.cylinder(_outer, top - 0.02, Shapes.material(Color(0.85, 0.9, 1.0, 0.18), 0.0, 0.1), column.position))
	add_child(fixed(Shapes.cylinder(_outer + 0.03, 0.03, Shapes.chrome(), _axis + Vector3(0, 0.015, 0))))
	add_child(fixed(Shapes.cylinder(0.03, top, Shapes.chrome(), _axis + Vector3(0, top / 2.0, 0))))
	_screw = _helix(radius, _pitch, top)
	_screw.position = _axis
	_screw.set_meta("keep", true)
	add_child(_screw)
	# imbocco: architrave colorato e sensore davanti al tubo
	var frame := Shapes.box(Vector3(0.36, 0.03, 0.04), glowing(color, 0.6), _axis + _mouth * (_outer + 0.02) + Vector3(0, 0.3, 0))
	frame.rotation.y = angle
	add_child(frame)
	if working:
		var sensor := Shapes.area(Shapes.box_shape(Vector3(0.34, 0.3, 0.16)), _axis + _mouth * (_outer + 0.08) + Vector3(0, 0.15, 0))
		sensor.rotation.y = angle
		sensor.body_entered.connect(_on_ball)
		add_child(sensor)


## Vite: elica di filo cromato attorno all'asse.
static func _helix(radius: float, pitch: float, height: float) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var turns := height / pitch
	var steps := maxi(8, int(turns * 24.0))
	var previous := Vector3(radius, 0.02, 0.0)
	for i in range(1, steps + 1):
		var t := float(i) / steps
		var a := t * turns * TAU
		var next := Vector3(cos(a) * radius, 0.02 + t * (height - 0.04), sin(a) * radius)
		Shapes.tube(st, previous, next, 0.016)
		previous = next
	return Shapes.mesh_node(st.commit(), Shapes.chrome())


func _on_ball(node: Node3D) -> void:
	var ball := node as Ball
	if ball != null and not ball.held:
		# durante la risposta del sensore non si può fermare un corpo
		receive.call_deferred(ball, 0.0)


## Prende la pallina, dall'imbocco o da un passaggio sotterraneo: aspetta in fila il suo turno sulla vite.
## Se la rampa d'uscita non ha percorso la rimanda fuori dall'imbocco.
func receive(ball: Ball, _speed: float) -> void:
	if not is_instance_valid(ball) or _waiting.has(ball) or _riding.any(func(r: Array) -> bool: return r[0] == ball):
		return
	ball.visible = true
	if not working:
		ball.freeze = false
		ball.held = false
		ball.cooldown = 0.5
		ball.place(_axis + _mouth * (_outer + Ball.RADIUS + 0.05) + Vector3(0, Ball.RADIUS, 0), _mouth * EXIT_SPEED)
		return
	ball.held = true
	ball.freeze = true
	_waiting.append(ball)
	_line_up()
	wake()


## Le palline in attesa stanno in fila davanti all'imbocco.
func _line_up() -> void:
	for i in _waiting.size():
		if is_instance_valid(_waiting[i]):
			var gap := _outer + Ball.RADIUS + 0.01 + i * (2.0 * Ball.RADIUS + 0.02)
			(_waiting[i] as Ball).place(_axis + _mouth * gap + Vector3(0, Ball.RADIUS, 0))


func _tick(delta: float) -> void:
	# la prossima sale quando l'ultima è già un passo più su
	if not _waiting.is_empty() and (_riding.is_empty() or _riding[-1][1] >= _pitch):
		var next: Variant = _waiting.pop_front()
		if is_instance_valid(next):
			_riding.append([next, 0.0])
		_line_up()
	var going := []
	for ride: Array in _riding:
		if not is_instance_valid(ride[0]):
			continue
		var ball: Ball = ride[0]
		ride[1] += _speed * delta
		if ride[1] >= top:
			_leave(ball)
		else:
			ball.place(_axis + Vector3(0, Ball.RADIUS + ride[1], 0))
			going.append(ride)
	_riding = going
	if not _riding.is_empty():
		_screw.rotation.y -= _turn * TAU * delta


## In cima: sulla rampa d'uscita, nella sua direzione.
func _leave(ball: Ball) -> void:
	ramp.receive(ball, EXIT_SPEED)
	flash()
	struck.emit(self, "lift", ball)


func busy() -> bool:
	return not _waiting.is_empty() or not _riding.is_empty()


func reset() -> void:
	_waiting.clear()
	_riding.clear()

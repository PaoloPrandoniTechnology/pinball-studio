class_name Ramp
extends Part
## Rampa fisica: superficie e sponde generate lungo un percorso 3D. Il colpo vale quando la pallina supera il punto più alto.
## Stile `plastic` (fondo trasparente colorato) o `wire` (quattro fili cromati, stessa forma fisica). Se parte in alto,
## all'inizio c'è una sponda di chiusura: la pallina posata lì (passaggio sotterraneo, elevatore) non cade all'indietro.

const WALL := 0.26
const WIDTH := 0.5
## sotto questa quota la pallina si incastrerebbe: il fianco della rampa scende fino al piano
const CLEARANCE := 0.36

var curve := Curve3D.new()
var width := 0.5
## falso per la rampa d'uscita dell'elevatore: niente evento «ramp»
var scoring := true


func _init() -> void:
	still = true


func _build() -> void:
	position = Vector3.ZERO
	rotation = Vector3.ZERO
	width = data.get("width", WIDTH)
	var wall: float = data.get("wall", WALL)
	var wire: bool = data.get("style", "plastic") == "wire"
	var raw: Array = data.path
	var points: Array[Vector3] = []
	var total := 0.0
	for p in raw:
		var next := Vector3(p[0], p[1], p[2])
		if points.is_empty() or points[-1].distance_to(next) > 0.01:
			if not points.is_empty():
				total += points[-1].distance_to(next)
			points.append(next)
	# un percorso quasi nullo (capita durante un trascinamento) non genera geometria
	if total < 0.1:
		return
	curve.bake_interval = 0.05
	for i in points.size():
		var tangent := (points[mini(i + 1, points.size() - 1)] - points[maxi(i - 1, 0)]) / 6.0
		curve.add_point(points[i], -tangent, tangent)
	# imbocco allargato: perdona i tiri imprecisi
	var mouth_width: float = data.get("mouth", width)
	var length := curve.get_baked_length()
	var steps := maxi(1, int(ceil(length / 0.12)))
	# nello stile di filo il fondo non si vede: restano solo i fianchi verso il piano, in lamiera
	var floor_st := SurfaceTool.new()
	var rail_st := SurfaceTool.new()
	floor_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	rail_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var floor_visual: SurfaceTool = null if wire else floor_st
	var skin := not wire
	var faces := PackedVector3Array()
	var previous: Array = []
	var previous_wires: Array = []
	var apex := 0.0
	var apex_at := 0.0
	for i in steps + 1:
		var d := length * i / steps
		var p := curve.sample_baked(d, true)
		var ahead := curve.sample_baked(minf(d + 0.06, length), true) - curve.sample_baked(maxf(d - 0.06, 0.0), true)
		var side := Vector3(-ahead.z, 0.0, ahead.x).normalized() * lerpf(mouth_width, width, smoothstep(0.0, 1.3, d)) / 2.0
		var up := Vector3(0, wall, 0)
		var now := [p - side, p + side, p - side + up, p + side + up]
		# due fili sotto la pallina, due all'altezza del suo centro
		var across := side.normalized() * 0.08
		var wires := [p - across + Vector3(0, 0.014, 0), p + across + Vector3(0, 0.014, 0), now[0] + up * 0.6, now[1] + up * 0.6]
		if p.y > apex + 0.005:
			apex = p.y
			apex_at = d
		if i == 0 and p.y >= CLEARANCE:
			_quad(floor_visual, faces, now[0], now[1], now[3], now[2])
			if wire:
				Shapes.tube(rail_st, wires[2], wires[3], 0.012)
		if not previous.is_empty():
			var low: bool = previous[0].y < CLEARANCE or now[0].y < CLEARANCE
			if low:
				skin = true
				for k in [0, 1]:
					_quad(floor_st, faces, previous[k], now[k], _grounded(now[k]), _grounded(previous[k]))
				# dove la rampa attraversa la quota libera, salendo o scendendo, una sponda fino al piano chiude il tunnel
				if now[0].y >= CLEARANCE:
					_quad(floor_st, faces, now[0], now[1], _grounded(now[1]), _grounded(now[0]))
				elif previous[0].y >= CLEARANCE:
					_quad(floor_st, faces, previous[0], previous[1], _grounded(previous[1]), _grounded(previous[0]))
			_quad(floor_visual, faces, previous[0], previous[1], now[1], now[0])
			_quad(null, faces, previous[0], now[0], now[2], previous[2])
			_quad(null, faces, previous[1], previous[3], now[3], now[1])
			if wire:
				for k in 4:
					Shapes.tube(rail_st, previous_wires[k], wires[k], 0.012)
			else:
				for k in [2, 3]:
					Shapes.tube(rail_st, previous[k] - up * 0.2, now[k] - up * 0.2, 0.028)
				for k in [0, 1]:
					Shapes.tube(rail_st, previous[k] + up * 0.04, now[k] + up * 0.04, 0.014)
		# traverse che fanno leggere la forma della rampa
		if i % 4 == 2 and Vector2(ahead.x, ahead.z).length() > 0.001:
			var bar := Shapes.box(Vector3(side.length() * 2.0, 0.012, 0.035), Shapes.chrome(), p + Vector3(0, 0.008, 0))
			bar.basis = Basis.looking_at(ahead.normalized())
			bar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(bar)
		previous = now
		previous_wires = wires
		if i % 12 == 6 and p.y > 0.3:
			add_child(Shapes.cylinder(0.018, p.y, Shapes.chrome(), Vector3(p.x - side.x, p.y / 2.0, p.z - side.z)))
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(faces)
	add_child(Shapes.static_body(shape, 0.05, 0.12))
	if skin:
		floor_st.generate_normals()
		add_child(Shapes.mesh_node(floor_st.commit(), Mats.brushed() if wire else Shapes.material(Color(color, 0.24), 0.3, 0.08, 0.25)))
	if wire:
		add_child(Shapes.mesh_node(rail_st.commit(), Shapes.chrome()))
	else:
		var rail_material := glowing(color.lightened(0.15), 0.9)
		rail_material.metallic = 0.8
		rail_material.cull_mode = BaseMaterial3D.CULL_DISABLED
		add_child(Shapes.mesh_node(rail_st.commit(), rail_material))
	if not scoring:
		return
	# il sensore sta sul punto più alto
	var top := curve.sample_baked(apex_at, true)
	var sensor := Shapes.area(Shapes.box_shape(Vector3(width, 0.3, width)), top + Vector3(0, 0.18, 0))
	sensor.body_entered.connect(_on_ball)
	add_child(sensor)


func _grounded(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)


func _quad(st: SurfaceTool, faces: PackedVector3Array, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	for v in [a, b, c, a, c, d]:
		faces.append(v)
		if st != null:
			st.add_vertex(v)


func _on_ball(node: Node3D) -> void:
	var ball := node as Ball
	if ball == null or not fresh(ball, 2.0):
		return
	flash()
	struck.emit(self, "ramp", ball)


## Punto e direzione d'ingresso (per test e guide luminose).
func mouth() -> Array:
	var a := curve.sample_baked(0.0, true)
	var b := curve.sample_baked(0.3, true)
	var dir := b - a
	dir.y = 0.0
	return [a, dir.normalized()]


## Pallina da un passaggio sotterraneo o dalla cima dell'elevatore: riparte appena dopo l'inizio, oltre la sponda di
## chiusura, nella direzione della rampa e a `speed` unità al secondo. Serve un percorso (almeno due punti).
## Non è un tiro: il sensore della cima la ignora per due secondi.
func receive(ball: Ball, speed: float) -> void:
	fresh(ball, 2.0)
	ball.visible = true
	ball.freeze = false
	ball.held = false
	ball.cooldown = 0.5
	ball.place(curve.sample_baked(Ball.RADIUS + 0.04, true) + Vector3(0, Ball.RADIUS + 0.01, 0), mouth()[1] * speed)

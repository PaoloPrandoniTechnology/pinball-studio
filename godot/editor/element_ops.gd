class_name ElementOps
extends RefCounted
## Operazioni geometriche sugli elementi di un tavolo, senza interfaccia.
## Nel piano le coordinate sono Vector2(x, z); un angolo positivo ruota come il nodo 3D (rotazione Y).

const NAMES := {
	"flipper": "Flipper", "bumper": "Bumper", "sling": "Sling-shot", "target": "Bersaglio", "rollover": "Corsia",
	"ramp": "Rampa", "kicker": "Buca", "spinner": "Girandola", "magnet": "Magnete", "wall": "Guida",
	"gate": "Cancelletto", "lamp": "Luce", "label": "Scritta", "emblem": "Emblema", "plunger": "Lanciatore",
	"post": "Paletto", "kickback": "Kickback", "lift": "Elevatore a coclea",
}
## campo che «ridimensiona» ciascun tipo, con il valore predefinito
const SIZE_FIELD := {
	"flipper": ["length", Flipper.LENGTH], "bumper": ["radius", Bumper.RADIUS], "target": ["width", Target.WIDTH],
	"spinner": ["width", Spinner.WIDTH], "lamp": ["radius", Lamp.RADIUS], "post": ["radius", Post.RADIUS],
	"kickback": ["width", Kickback.WIDTH], "label": ["size", 0.16], "emblem": ["size", 1.0],
}
const ROTATABLE := ["flipper", "target", "rollover", "spinner", "lamp", "label", "emblem", "kicker", "kickback", "lift"]
const LIMIT := 30.0


static func create(type: String, at: Vector2, id: String) -> Dictionary:
	var e := {"id": id, "type": type}
	var x := snappedf(at.x, 0.001)
	var z := snappedf(at.y, 0.001)
	match type:
		"wall":
			e.merge({"x1": x - 0.4, "z1": z, "x2": x + 0.4, "z2": z})
		"gate":
			e.merge({"x1": x - 0.28, "z1": z + 0.22, "x2": x + 0.28, "z2": z - 0.22})
		"sling":
			e.points = [[x - 0.25, z - 0.5], [x - 0.25, z + 0.25], [x + 0.22, z + 0.55]]
			e.color = "accent"
		"ramp":
			e.merge({"width": 0.5, "mouth": 0.8, "color": "secondary"})
			e.path = [[x, 0.0, z + 1.4], [x, 0.2, z + 0.6], [x + 0.05, 0.5, z - 0.4], [x + 0.35, 0.55, z - 0.9],
				[x + 0.7, 0.5, z - 0.4], [x + 0.7, 0.42, z + 0.7], [x + 0.55, 0.37, z + 1.6]]
		_:
			e.merge({"x": x, "z": z})
	match type:
		"flipper":
			e.side = "left" if at.x < 0.0 else "right"
		"bumper":
			e.merge({"radius": 0.31, "color": "primary"})
		"target":
			e.merge({"angle": 0.0, "width": 0.32, "drop": true, "group": "a", "color": "accent"})
		"rollover":
			e.merge({"group": "alto", "color": "accent"})
		"kicker":
			e.merge({"eject": 90.0, "power": 7.0})
		"spinner":
			e.merge({"angle": 0.0, "width": 0.5})
		"lamp":
			e.merge({"radius": 0.1, "style": "insert", "color": "primary", "mission": ""})
		"label":
			e.merge({"angle": 0.0, "size": 0.16, "text": "SCRITTA", "color": "accent"})
		"emblem":
			e.merge({"size": 1.0, "shape": "stella", "color": "ink"})
		"post":
			e.merge({"radius": Post.RADIUS, "color": "accent"})
		"kickback":
			e.merge({"angle": 0.0, "eject": Kickback.EJECT, "power": Kickback.POWER, "color": "accent"})
		"lift":
			# rampa d'uscita che scende verso il giocatore, a lato dell'imbocco
			e.merge({"angle": 0.0, "top": Lift.TOP, "color": "secondary"})
			e.path = [[x + 0.5, 0.55, z + 0.6], [x + 0.6, 0.3, z + 1.4], [x + 0.6, 0.0, z + 2.2]]
	return e


## Punti di controllo trascinabili; vuoto per gli elementi con una sola posizione.
static func points(e: Dictionary) -> Array[Vector2]:
	var out: Array[Vector2] = []
	match e.type:
		"wall", "gate":
			out.append(Vector2(e.x1, e.z1))
			out.append(Vector2(e.x2, e.z2))
		"sling":
			for p in e.points:
				out.append(Vector2(p[0], p[1]))
		"ramp":
			for p in e.path:
				out.append(Vector2(p[0], p[2]))
		"lift":
			# l'asse della vite, poi i punti della rampa d'uscita
			out.append(Vector2(e.x, e.z))
			for p in e.path:
				out.append(Vector2(p[0], p[2]))
	return out


## Quota del punto `index` di `points(e)`: rampe e rampa d'uscita dell'elevatore stanno sopra il piano.
static func height(e: Dictionary, index: int) -> float:
	match e.type:
		"ramp":
			return e.path[index][1]
		"lift":
			return e.get("top", Lift.TOP) if index == 0 else e.path[index - 1][1]
	return 0.0


static func set_point(e: Dictionary, index: int, at: Vector2) -> void:
	var x := clampf(snappedf(at.x, 0.001), -LIMIT, LIMIT)
	var z := clampf(snappedf(at.y, 0.001), -LIMIT, LIMIT)
	match e.type:
		"wall", "gate":
			e["x%d" % (index + 1)] = x
			e["z%d" % (index + 1)] = z
		"sling":
			e.points[index] = [x, z]
		"ramp":
			e.path[index] = [x, e.path[index][1], z]
		"lift":
			if index == 0:
				e.x = x
				e.z = z
			else:
				e.path[index - 1] = [x, e.path[index - 1][1], z]


static func anchor(e: Dictionary) -> Vector2:
	# l'elevatore ruota e si sposta attorno alla sua vite
	if e.type == "lift":
		return Vector2(e.x, e.z)
	var list := points(e)
	if list.is_empty():
		return Vector2(e.x, e.z)
	var sum := Vector2.ZERO
	for p in list:
		sum += p
	return sum / list.size()


static func _map(e: Dictionary, transform: Callable) -> void:
	var list := points(e)
	if list.is_empty():
		var to: Vector2 = transform.call(Vector2(e.x, e.z))
		e.x = clampf(snappedf(to.x, 0.001), -LIMIT, LIMIT)
		e.z = clampf(snappedf(to.y, 0.001), -LIMIT, LIMIT)
	for i in list.size():
		set_point(e, i, transform.call(list[i]))


static func translate(e: Dictionary, delta: Vector2) -> void:
	_map(e, func(p: Vector2) -> Vector2: return p + delta)


static func rotate_about(e: Dictionary, centre: Vector2, degrees: float) -> void:
	_map(e, func(p: Vector2) -> Vector2: return centre + (p - centre).rotated(deg_to_rad(-degrees)))
	if ROTATABLE.has(e.type):
		if e.type == "kicker":
			e.eject = wrapf(e.get("eject", 90.0) - degrees, -180.0, 180.0)
		else:
			e.angle = wrapf(e.get("angle", 0.0) + degrees, -180.0, 180.0)


## Cambia le dimensioni del singolo elemento (non la sua posizione nel gruppo).
static func scale(e: Dictionary, factor: float) -> void:
	if SIZE_FIELD.has(e.type):
		var field: String = SIZE_FIELD[e.type][0]
		var range_: Array = TableData.RANGES[field]
		# il flipper: le misure dell'editor (il formato accetta anche quelle dei tavoli convertiti)
		var low: float = 0.4 if e.type == "flipper" else range_[0]
		var high: float = 1.6 if e.type == "flipper" else range_[1]
		e[field] = snappedf(clampf(e.get(field, SIZE_FIELD[e.type][1]) * factor, low, high), 0.001)
	elif not points(e).is_empty():
		var centre := anchor(e)
		# non si rimpicciolisce sotto una misura in cui il pezzo sparirebbe
		var extent := 0.0
		for p in points(e):
			extent = maxf(extent, p.distance_to(centre))
		factor = maxf(factor, 0.15 / maxf(0.001, extent)) if factor < 1.0 else factor
		_map(e, func(p: Vector2) -> Vector2: return centre + (p - centre) * factor)


## Riflette rispetto alla retta verticale x = axis.
static func mirror(e: Dictionary, axis: float) -> void:
	_map(e, func(p: Vector2) -> Vector2: return Vector2(2.0 * axis - p.x, p.y))
	if e.has("angle"):
		e.angle = -e.angle
	match e.type:
		"flipper":
			e.side = "right" if e.get("side", "left") == "left" else "left"
		"kicker":
			e.eject = wrapf(180.0 - e.get("eject", 90.0), -180.0, 180.0)
		"gate":
			# il verso di passaggio dipende dall'ordine degli estremi
			var first := Vector2(e.x1, e.z1)
			set_point(e, 0, Vector2(e.x2, e.z2))
			set_point(e, 1, first)


## Distanza di un punto dall'elemento (0 se ci cade sopra): serve a selezionare con il mouse.
static func distance(e: Dictionary, at: Vector2) -> float:
	var list := points(e)
	if list.is_empty():
		var reach := 0.2
		match e.type:
			"flipper":
				var angle: float = deg_to_rad(-float(e.get("angle", 0.0)))
				var rest: float = deg_to_rad(30.0 if e.get("side", "left") == "left" else 150.0)
				var pivot := Vector2(e.x, e.z)
				var tip: Vector2 = pivot + Vector2.from_angle(rest + angle) * float(e.get("length", Flipper.LENGTH))
				return maxf(0.0, at.distance_to(Geometry2D.get_closest_point_to_segment(at, pivot, tip)) - 0.14)
			"label":
				reach = 0.3
			"emblem":
				reach = 0.5 * e.get("size", 1.0)
			_:
				if SIZE_FIELD.has(e.type):
					var size: float = e.get(SIZE_FIELD[e.type][0], SIZE_FIELD[e.type][1])
					reach = size / 2.0 if e.type in ["target", "spinner"] else maxf(0.12, size)
				elif e.type in ["kicker", "magnet"]:
					reach = 0.3
		return maxf(0.0, at.distance_to(Vector2(e.x, e.z)) - reach)
	if e.type == "sling" and Geometry2D.is_point_in_polygon(at, PackedVector2Array(list)):
		return 0.0
	var best := INF
	var closed: bool = e.type == "sling"
	for i in list.size() - (0 if closed else 1):
		best = minf(best, at.distance_to(Geometry2D.get_closest_point_to_segment(at, list[i], list[(i + 1) % list.size()])))
	var half: float = e.get("width", 0.5) / 2.0 if e.type in ["ramp", "lift"] else 0.08
	return maxf(0.0, best - half)

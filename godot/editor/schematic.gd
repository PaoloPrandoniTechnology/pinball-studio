class_name Schematic
extends RefCounted
## Il tavolo come disegno tecnico, visto dall'alto in unità del tavolo (1 = 10 cm): sigle dei pezzi e loro forme sui
## livelli CONTORNO, FORI, PEZZI, TESTI. Le forme sono `{layer, poly, closed}`, `{layer, circle, r}` o
## `{layer, text, at, size}`; i fori che il simulatore non misura hanno un diametro tipico e `check` (da verificare).
## Lo usano la vista 2D dell'editor e le esportazioni.

const LAYERS := ["CONTORNO", "FORI", "PEZZI", "TESTI"]
const PREFIX := {
	"flipper": "FL", "plunger": "LN", "wall": "GU", "gate": "CA", "bumper": "BU", "sling": "SL", "target": "BE",
	"rollover": "PS", "kicker": "BC", "spinner": "GI", "magnet": "MA", "lamp": "LU", "ramp": "RA", "label": "SC",
	"emblem": "EM", "lift": "EL", "post": "PA", "kickback": "KB",
}
## fori tipici (raggi): perno del flipper, viti di guide e paletti, portalampada, staffe
const PIVOT_HOLE := 0.065
const SCREW_HOLE := 0.02
const POST_HOLE := 0.03
const SOCKET_HOLE := 0.035
const TAG_SIZE := 0.09


static func outline(table: Dictionary) -> PackedVector2Array:
	return TableInfo.polygon(table)


## Sigla del pezzo: prefisso del tipo e numero nell'ordine del tavolo (FL1, BU2…).
static func tag(table: Dictionary, e: Dictionary) -> String:
	var n := 0
	for other: Dictionary in table.elements:
		if other.type == e.type:
			n += 1
		if other.id == e.id:
			break
	return "%s%d" % [PREFIX.get(e.type, "XX"), n]


static func shapes(table: Dictionary, e: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var at := Vector2(e.get("x", 0.0), e.get("z", 0.0))
	var turn := deg_to_rad(float(e.get("angle", 0.0)))
	# punto locale (x, z) del pezzo nel piano del tavolo, come la rotazione Y del nodo 3D
	var place := func(p: Vector2) -> Vector2: return at + p.rotated(-turn)
	match e.type:
		"flipper":
			var left: bool = e.get("side", "left") == "left"
			var direction := deg_to_rad(30.0 if left else 150.0) - turn
			var bat := Shapes.tapered(PartFields.value(e, "length"), PartFields.value(e, "base_radius"), PartFields.value(e, "tip_radius"))
			var poly := PackedVector2Array()
			for p in bat:
				poly.append(at + p.rotated(direction))
			out.append({"layer": "PEZZI", "poly": poly, "closed": true})
			out.append(_hole(at, PIVOT_HOLE, true))
		"plunger":
			out.append({"layer": "PEZZI", "circle": at, "r": Ball.RADIUS})
			out.append(_line(at, at + Vector2(0, 0.6), "PEZZI"))
		"wall":
			var a := Vector2(e.x1, e.z1)
			var b := Vector2(e.x2, e.z2)
			out.append({"layer": "PEZZI", "poly": _band(a, b, float(e.get("thickness", 0.08))), "closed": true})
			out.append(_hole(a, SCREW_HOLE, true))
			out.append(_hole(b, SCREW_HOLE, true))
		"gate":
			var a := Vector2(e.x1, e.z1)
			var b := Vector2(e.x2, e.z2)
			out.append(_line(a, b, "PEZZI"))
			out.append(_hole(a, SCREW_HOLE, true))
			out.append(_hole(b, SCREW_HOLE, true))
		"sling":
			var poly := PackedVector2Array()
			for p: Array in e.points:
				poly.append(Vector2(p[0], p[1]))
				out.append(_hole(Vector2(p[0], p[1]), POST_HOLE, true))
			out.append({"layer": "PEZZI", "poly": poly, "closed": true})
		"bumper":
			out.append({"layer": "PEZZI", "circle": at, "r": float(PartFields.value(e, "radius"))})
			out.append(_hole(at, 0.12, true))
		"post":
			out.append({"layer": "PEZZI", "circle": at, "r": float(PartFields.value(e, "radius"))})
			out.append(_hole(at, POST_HOLE, true))
		"target":
			var half := float(PartFields.value(e, "width")) / 2.0
			out.append({"layer": "PEZZI", "poly": _rect(place, half, 0.05), "closed": true})
			if e.get("drop", false):
				out.append({"layer": "FORI", "poly": _rect(place, half + 0.01, 0.06), "closed": true, "check": true})
		"rollover":
			out.append({"layer": "FORI", "poly": _rect(place, 0.07, 0.17), "closed": true, "check": true})
		"kicker":
			out.append({"layer": "PEZZI", "circle": at, "r": 0.27})
			out.append(_hole(at, 0.2, false))
		"spinner":
			var half := float(PartFields.value(e, "width")) / 2.0
			out.append(_line(place.call(Vector2(-half, 0)), place.call(Vector2(half, 0)), "PEZZI"))
			out.append(_hole(place.call(Vector2(-half - 0.04, 0)), SCREW_HOLE, true))
			out.append(_hole(place.call(Vector2(half + 0.04, 0)), SCREW_HOLE, true))
		"magnet":
			out.append({"layer": "PEZZI", "circle": at, "r": 0.12})
			out.append({"layer": "PEZZI", "circle": at, "r": float(PartFields.value(e, "reach"))})
		"lamp":
			var r := float(PartFields.value(e, "radius"))
			match PartFields.value(e, "style"):
				"arrow":
					var poly := PackedVector2Array()
					for p: Vector2 in [Vector2(0, -r * 1.8), Vector2(r * 1.2, r), Vector2(-r * 1.2, r)]:
						poly.append(place.call(p))
					out.append({"layer": "FORI", "poly": poly, "closed": true})
				"bulb", "flasher":
					out.append({"layer": "PEZZI", "circle": at, "r": r})
					out.append(_hole(at, SOCKET_HOLE, true))
				_:
					out.append(_hole(at, r, false))
		"kickback":
			var half := float(PartFields.value(e, "width")) / 2.0
			out.append({"layer": "PEZZI", "poly": _rect(place, half, 0.08), "closed": true})
			out.append({"layer": "FORI", "poly": _rect(place, half * 0.6, 0.04), "closed": true, "check": true})
		"ramp":
			out.append_array(_ramp(e.path, float(e.get("width", Ramp.WIDTH))))
		"lift":
			var radius := float(PartFields.value(e, "radius")) + 0.03
			out.append({"layer": "PEZZI", "circle": at, "r": radius})
			var mouth := Vector2(0, 1).rotated(-turn)
			out.append(_line(at + mouth * radius + mouth.orthogonal() * 0.17, at + mouth * radius - mouth.orthogonal() * 0.17, "PEZZI"))
			out.append_array(_ramp([[e.x, 0.0, e.z]] + e.path, float(PartFields.value(e, "width"))))
		"label":
			out.append({"layer": "TESTI", "text": str(e.get("text", "")), "at": at, "size": float(e.get("size", 0.16))})
		"emblem":
			out.append({"layer": "TESTI", "circle": at, "r": 0.5 * float(e.get("size", 1.0))})
	out.append({"layer": "TESTI", "text": tag(table, e), "at": ElementOps.anchor(e) + Vector2(0.0, -0.06), "size": TAG_SIZE})
	return out


static func _hole(at: Vector2, r: float, typical: bool) -> Dictionary:
	return {"layer": "FORI", "circle": at, "r": r, "check": typical}


static func _line(a: Vector2, b: Vector2, layer: String) -> Dictionary:
	return {"layer": layer, "poly": PackedVector2Array([a, b]), "closed": false}


## Rettangolo centrato nell'origine del pezzo, semilarghezze `hx` (lungo x) e `hz` (lungo z).
static func _rect(place: Callable, hx: float, hz: float) -> PackedVector2Array:
	var poly := PackedVector2Array()
	for p: Vector2 in [Vector2(-hx, -hz), Vector2(hx, -hz), Vector2(hx, hz), Vector2(-hx, hz)]:
		poly.append(place.call(p))
	return poly


## Striscia da a a b larga `thick`.
static func _band(a: Vector2, b: Vector2, thick: float) -> PackedVector2Array:
	var side := (b - a).normalized().orthogonal() * thick / 2.0 if a.distance_to(b) > 0.0001 else Vector2(0, thick / 2.0)
	return PackedVector2Array([a + side, b + side, b - side, a - side])


## Bordi di una rampa vista dall'alto: le due sponde e le due estremità.
static func _ramp(path: Array, width: float) -> Array[Dictionary]:
	var points: Array[Vector2] = []
	for p: Array in path:
		var next := Vector2(p[0], p[2])
		if points.is_empty() or points[-1].distance_to(next) > 0.01:
			points.append(next)
	if points.size() < 2:
		return []
	var left := PackedVector2Array()
	var right := PackedVector2Array()
	for i in points.size():
		var ahead := points[mini(i + 1, points.size() - 1)] - points[maxi(i - 1, 0)]
		var side := ahead.normalized().orthogonal() * width / 2.0
		left.append(points[i] + side)
		right.append(points[i] - side)
	return [{"layer": "PEZZI", "poly": left, "closed": false}, {"layer": "PEZZI", "poly": right, "closed": false},
		_line(left[0], right[0], "PEZZI"), _line(left[-1], right[-1], "PEZZI")]

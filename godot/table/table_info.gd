class_name TableInfo
extends RefCounted
## Grandezze ricavate dalla geometria del tavolo: nessun valore fisso nel gioco.

const CURVE_STEPS := 10


## Contorno finale. Un punto [x, z, 1] è «curvo»: l'angolo diventa un arco tra le metà dei due lati.
static func polygon(table: Dictionary) -> PackedVector2Array:
	var source: Array = table.outline
	var out := PackedVector2Array()
	var n := source.size()
	for i in n:
		var p := Vector2(source[i][0], source[i][1])
		if source[i].size() > 2 and source[i][2]:
			var a := (Vector2(source[(i - 1 + n) % n][0], source[(i - 1 + n) % n][1]) + p) / 2.0
			var b := (Vector2(source[(i + 1) % n][0], source[(i + 1) % n][1]) + p) / 2.0
			for k in CURVE_STEPS + 1:
				var t := float(k) / CURVE_STEPS
				_append(out, a.lerp(p, t).lerp(p.lerp(b, t), t))
		else:
			_append(out, p)
	if out.size() > 1 and out[0].distance_to(out[-1]) < 0.001:
		out.remove_at(out.size() - 1)
	return out


static func _append(out: PackedVector2Array, p: Vector2) -> void:
	if out.is_empty() or out[-1].distance_to(p) >= 0.001:
		out.append(p)


static func bounds(points: PackedVector2Array) -> Rect2:
	var rect := Rect2(points[0] if not points.is_empty() else Vector2.ZERO, Vector2.ZERO)
	for p in points:
		rect = rect.expand(p)
	return rect


static func rect(table: Dictionary) -> Rect2:
	return bounds(polygon(table))


static func of_type(table: Dictionary, type: String) -> Array:
	return table.elements.filter(func(e: Dictionary) -> bool: return e.type == type)


static func plunger(table: Dictionary) -> Vector2:
	for e in of_type(table, "plunger"):
		return Vector2(e.x, e.z)
	return Vector2(rect(table).end.x - 0.27, rect(table).end.y - 0.6)


## Oltre questa linea (sotto i flipper) la pallina è persa.
static func drain_z(table: Dictionary) -> float:
	if table.get("drain") is float or table.get("drain") is int:
		return float(table.drain)
	var lowest := -INF
	for e in of_type(table, "flipper"):
		lowest = maxf(lowest, e.z)
	return lowest + 0.85 if lowest > -INF else rect(table).end.y - 0.35


## A destra di questa coordinata (e sotto l'uscita) la pallina è nella corsia di lancio.
static func lane_x(table: Dictionary) -> float:
	return plunger(table).x - 0.3


static func lane_exit_z(table: Dictionary) -> float:
	var at := plunger(table)
	for g in of_type(table, "gate"):
		if at.x >= minf(g.x1, g.x2) - 0.2 and at.x <= maxf(g.x1, g.x2) + 0.2:
			return maxf(g.z1, g.z2)
	return at.y - 5.0


## Punto libero dove rimettere una pallina irrimediabilmente incastrata.
static func rescue(table: Dictionary) -> Vector2:
	var flippers := of_type(table, "flipper")
	var x := 0.0
	for f in flippers:
		x += float(f.x) / flippers.size()
	return Vector2(x if not flippers.is_empty() else rect(table).get_center().x, rect(table).get_center().y)

class_name Validator
extends RefCounted
## Controlli sul tavolo: gli errori impediscono di provarlo, gli avvisi no.

const MAX_SLOPE := 0.75


static func check(table: Dictionary) -> Dictionary:
	var errors: Array[String] = []
	var warnings: Array[String] = []
	var format := TableData.check(table)
	if not format.ok:
		return {"errors": format.errors, "warnings": warnings}
	var outline := TableInfo.polygon(table)
	if outline.size() < 3 or _crosses(outline) or Geometry2D.triangulate_polygon(outline).is_empty():
		errors.append("Il contorno del tavolo si incrocia o è troppo piccolo.")
		return {"errors": errors, "warnings": warnings}
	var sides := {}
	var outside := 0
	for e: Dictionary in table.elements:
		if e.type == "flipper":
			sides[e.get("side", "left")] = true
		if not Geometry2D.is_point_in_polygon(ElementOps.anchor(e), outline):
			if e.type in ["flipper", "plunger"]:
				errors.append("%s fuori dal tavolo." % ElementOps.NAMES[e.type])
			else:
				outside += 1
		if e.type == "ramp":
			for i in e.path.size() - 1:
				var run := Vector2(e.path[i][0], e.path[i][2]).distance_to(Vector2(e.path[i + 1][0], e.path[i + 1][2]))
				var rise: float = e.path[i + 1][1] - e.path[i][1]
				if rise > run * MAX_SLOPE + 0.001:
					warnings.append("%s: salita troppo ripida dopo il punto %d." % [e.id, i + 1])
					break
			if e.get("width", 0.5) < 0.34:
				warnings.append("%s: troppo stretta per la pallina." % e.id)
			if e.path[0][1] > 0.08:
				warnings.append("%s: l'imbocco non tocca il piano." % e.id)
	if outside > 0:
		warnings.append("%d pezzi sono fuori dal tavolo." % outside)
	for side in ["left", "right"]:
		if not sides.has(side):
			warnings.append("Manca il flipper %s." % ("sinistro" if side == "left" else "destro"))
	var missions: Array = table.get("missions", [])
	var finale: Dictionary = table.get("finale", {})
	for m: Dictionary in missions:
		if not _can_happen(table, m.event):
			warnings.append("Missione «%s»: sul tavolo manca ciò che serve." % m.get("name", m.id))
	if not missions.is_empty() and not finale.is_empty() and not _can_happen(table, finale.event):
		warnings.append("Il finale non è raggiungibile: manca il pezzo da colpire.")
	return {"errors": errors, "warnings": warnings}


static func _can_happen(table: Dictionary, event: String) -> bool:
	match event:
		"bank":
			return table.elements.any(func(e: Dictionary) -> bool: return e.type == "target" and e.get("drop", false))
		"lanes":
			var groups := {}
			for e: Dictionary in TableInfo.of_type(table, "rollover"):
				groups[e.get("group", "")] = groups.get(e.get("group", ""), 0) + 1
			return groups.values().any(func(n: int) -> bool: return n > 1)
		_:
			return not TableInfo.of_type(table, event).is_empty()


static func _crosses(outline: PackedVector2Array) -> bool:
	var n := outline.size()
	for i in n:
		for j in range(i + 2, n):
			if i == 0 and j == n - 1:
				continue
			if Geometry2D.segment_intersects_segment(outline[i], outline[(i + 1) % n], outline[j], outline[(j + 1) % n]) != null:
				return true
	return false

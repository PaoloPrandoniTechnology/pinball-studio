class_name Validator
extends RefCounted
## Controlli sul tavolo: gli errori impediscono di provarlo, gli avvisi no. Ogni controllo è anche in `items`
## ({text, level «error» o «warn», step del passo guidato, id del pezzo o ""}).

const MAX_SLOPE := 0.75


static func check(table: Dictionary) -> Dictionary:
	var errors: Array[String] = []
	var warnings: Array[String] = []
	var report := {"errors": errors, "warnings": warnings, "items": []}
	var format := TableData.check(table)
	if not format.ok:
		for text: String in format.errors:
			_add(report, "error", text, 1)
		return report
	var outline := TableInfo.polygon(table)
	if outline.size() < 3 or _crosses(outline) or Geometry2D.triangulate_polygon(outline).is_empty():
		_add(report, "error", "Il contorno del tavolo si incrocia o è troppo piccolo.", 1)
		return report
	var sides := {}
	var outside := 0
	var by_id := {}
	var fed := {}  # pezzi a cui un passaggio sotterraneo porta la pallina
	for e: Dictionary in table.elements:
		by_id[e.id] = e
		if e.type == "kicker" and str(e.get("to", "")) != "":
			fed[e.to] = true
	for e: Dictionary in table.elements:
		if e.type == "flipper":
			sides[e.get("side", "left")] = true
		if not Geometry2D.is_point_in_polygon(ElementOps.anchor(e), outline):
			if e.type in ["flipper", "plunger"]:
				_add(report, "error", "%s fuori dal tavolo." % ElementOps.NAMES[e.type], 2, e.id)
			else:
				outside += 1
		if e.type == "ramp":
			for i in e.path.size() - 1:
				var run := Vector2(e.path[i][0], e.path[i][2]).distance_to(Vector2(e.path[i + 1][0], e.path[i + 1][2]))
				var rise: float = e.path[i + 1][1] - e.path[i][1]
				if rise > run * MAX_SLOPE + 0.001:
					_add(report, "warn", "%s: salita troppo ripida dopo il punto %d." % [e.id, i + 1], 3, e.id)
					break
			if e.get("width", 0.5) < 0.34:
				_add(report, "warn", "%s: troppo stretta per la pallina." % e.id, 3, e.id)
			if e.path[0][1] > 0.08 and not fed.has(e.id):
				_add(report, "warn", "%s: l'imbocco è in alto e nessuna buca ci porta la pallina." % e.id, 3, e.id)
		if e.type in ["ramp", "lift"] and e.path.any(func(p: Array) -> bool: return p[1] < 0.0):
			_add(report, "warn", "%s: un punto della rampa è sotto il piano." % e.id, 3, e.id)
		if e.type == "lift":
			_check_lift(e, table.get("glass", TableBuilder.GLASS), report)
		if e.type == "kicker" and str(e.get("to", "")) != "":
			_check_passage(e, by_id, report)
	if outside > 0:
		_add(report, "warn", "%d pezzi sono fuori dal tavolo." % outside, 3)
	for side in ["left", "right"]:
		if not sides.has(side):
			_add(report, "warn", "Manca il flipper %s." % ("sinistro" if side == "left" else "destro"), 2)
	var missions: Array = table.get("missions", [])
	var finale: Dictionary = table.get("finale", {})
	for m: Dictionary in missions:
		if not _can_happen(table, m.event):
			_add(report, "warn", "Missione «%s»: sul tavolo manca ciò che serve." % m.get("name", m.id), 5)
	if not missions.is_empty() and not finale.is_empty() and not _can_happen(table, finale.event):
		_add(report, "warn", "Il finale non è raggiungibile: manca il pezzo da colpire.", 5)
	return report


static func _add(report: Dictionary, level: String, text: String, step: int, id := "") -> void:
	report["errors" if level == "error" else "warnings"].append(text)
	report.items.append({"text": text, "level": level, "step": step, "id": id})


## Cima sotto il vetro e rampa d'uscita con un percorso (come la costruisce `Ramp`: tratti oltre 1 cm, almeno 10 cm).
static func _check_lift(e: Dictionary, glass: float, report: Dictionary) -> void:
	var top: float = e.get("top", Lift.TOP)
	if top + Lift.UNDER_GLASS > glass:
		_add(report, "warn", "%s: tra la cima e il vetro servono almeno %s; la cima si abbassa." % [e.id, Units.text(Lift.UNDER_GLASS, "mm")], 3, e.id)
		top = maxf(Lift.UNDER_GLASS, glass - Lift.UNDER_GLASS)
	var last := Vector3(e.x, top, e.z)
	var length := 0.0
	for p: Array in e.path:
		var next := Vector3(p[0], maxf(0.0, p[1]), p[2])
		if last.distance_to(next) > 0.01:
			length += last.distance_to(next)
			last = next
	if length < 0.1:
		_add(report, "warn", "%s: la rampa d'uscita è troppo corta: l'imbocco resta chiuso." % e.id, 3, e.id)


static func _check_passage(e: Dictionary, by_id: Dictionary, report: Dictionary) -> void:
	var to := str(e.to)
	if to == e.id:
		_add(report, "error", "%s: il passaggio sotterraneo porta alla buca stessa." % e.id, 3, e.id)
	elif not by_id.has(to):
		_add(report, "error", "%s: il passaggio sotterraneo porta a «%s», che non c'è." % [e.id, to], 3, e.id)
	elif not by_id[to].type in ["kicker", "lift", "ramp", "plunger"]:
		_add(report, "error", "%s: il passaggio sotterraneo porta a un pezzo che non riceve la pallina." % e.id, 3, e.id)
	elif _loops(e, by_id):
		_add(report, "warn", "%s: i passaggi riportano la pallina qui; la buca la espelle senza farla viaggiare." % e.id, 3, e.id)


## Vero se, seguendo i passaggi da `e`, si torna a `e`.
static func _loops(e: Dictionary, by_id: Dictionary) -> bool:
	var next := e
	for i in by_id.size():
		next = by_id.get(str(next.get("to", "")), {})
		if next.is_empty() or next.type != "kicker":
			return false
		if next.id == e.id:
			return true
	return false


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

class_name EditorModel
extends RefCounted
## Il tavolo in modifica: selezione, operazioni e annulla/ripeti. Nessuna interfaccia.

## dopo ogni modifica confermata (anche annulla e ripeti)
signal changed

const MAX_STEPS := 200

var table: Dictionary = {}
var selection: Array[String] = []
var _past: Array[String] = []
var _future: Array[String] = []
var _present := ""
var _origin := {}  # copie degli elementi all'inizio di un trascinamento
var _pool := {}  # immagini: nella cronologia entra solo la loro chiave


func open(p_table: Dictionary) -> void:
	table = p_table.duplicate(true)
	selection = []
	_past = []
	_future = []
	_pool = {}
	_present = _snapshot()


func can_undo() -> bool:
	return not _past.is_empty()


func can_redo() -> bool:
	return not _future.is_empty()


## Registra un passo di annulla; false se non è cambiato nulla.
func commit() -> bool:
	_origin = {}
	var next := _snapshot()
	if next == _present:
		return false
	_past.append(_present)
	if _past.size() > MAX_STEPS:
		_past.pop_front()
	_present = next
	_future = []
	changed.emit()
	return true


func _snapshot() -> String:
	var copy := table.duplicate()
	if copy.has("images"):
		var keys := {}
		for slot: String in copy.images:
			var data: String = copy.images[slot]
			var key := "%d:%d" % [data.hash(), data.length()]
			_pool[key] = data
			keys[slot] = key
		copy.images = keys
	return JSON.stringify(copy)


func undo() -> void:
	if _past.is_empty():
		return
	_future.append(_present)
	_restore(_past.pop_back())


func redo() -> void:
	if _future.is_empty():
		return
	_past.append(_present)
	_restore(_future.pop_back())


func _restore(state: String) -> void:
	_present = state
	table = JSON.parse_string(state)
	if table.has("images"):
		for slot: String in table.images:
			table.images[slot] = _pool[table.images[slot]]
	_origin = {}
	selection.assign(selection.filter(func(id: String) -> bool: return not element(id).is_empty()))
	changed.emit()


func element(id: String) -> Dictionary:
	for e: Dictionary in table.elements:
		if e.id == id:
			return e
	return {}


func selected() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for id in selection:
		var e := element(id)
		if not e.is_empty():
			out.append(e)
	return out


func free_id(type: String) -> String:
	var n := 1
	while not element("%s-%d" % [type, n]).is_empty():
		n += 1
	return "%s-%d" % [type, n]


## Elemento più vicino al punto, entro la tolleranza; i disegni sul piano vengono per ultimi.
func pick(at: Vector2, tolerance := 0.1) -> String:
	var best := ""
	var best_score := INF
	for e: Dictionary in table.elements:
		var d := ElementOps.distance(e, at)
		if d > tolerance:
			continue
		var layer := 2 if e.type in ["emblem", "label", "lamp"] else (1 if e.type in ["ramp", "lift"] else 0)
		var score := layer * 10.0 + d + at.distance_to(ElementOps.anchor(e)) * 0.001
		if score < best_score:
			best_score = score
			best = e.id
	return best


func add(type: String, at: Vector2) -> String:
	# il lanciatore è unico: aggiungerlo significa spostarlo
	if type == "plunger" and not TableInfo.of_type(table, "plunger").is_empty():
		var only: Dictionary = TableInfo.of_type(table, "plunger")[0]
		only.x = snappedf(at.x, 0.001)
		only.z = snappedf(at.y, 0.001)
		selection.assign([only.id])
		commit()
		return only.id
	if table.elements.size() >= TableData.MAX_ELEMENTS:
		return ""
	var id := free_id(type)
	table.elements.append(ElementOps.create(type, at, id))
	selection.assign([id])
	commit()
	return id


func delete_selected() -> void:
	table.elements = table.elements.filter(func(e: Dictionary) -> bool: return e.type == "plunger" or not selection.has(e.id))
	selection.assign(selection.filter(func(id: String) -> bool: return not element(id).is_empty()))
	commit()


func _copy_selected(transform: Callable) -> void:
	var copies: Array[String] = []
	for source in selected():
		if source.type == "plunger" or table.elements.size() >= TableData.MAX_ELEMENTS:
			continue
		var copy := source.duplicate(true)
		copy.id = free_id(copy.type)
		transform.call(copy)
		table.elements.append(copy)
		copies.append(copy.id)
	if not copies.is_empty():
		selection = copies
	commit()


func duplicate_selected() -> void:
	_copy_selected(func(e: Dictionary) -> void: ElementOps.translate(e, Vector2(0.3, 0.3)))


## Crea la copia speculare dall'altra parte del tavolo.
func mirror_selected() -> void:
	var axis := TableInfo.rescue(table).x
	_copy_selected(func(e: Dictionary) -> void: ElementOps.mirror(e, axis))


func centre_of_selection() -> Vector2:
	var list := selected()
	var sum := Vector2.ZERO
	for e in list:
		sum += ElementOps.anchor(e)
	return sum / maxi(1, list.size())


## Le trasformazioni di un trascinamento partono sempre dalle copie iniziali, senza accumulare errori.
func begin_drag() -> void:
	_origin = {}
	for e in selected():
		_origin[e.id] = e.duplicate(true)


func _from_origin(apply: Callable) -> void:
	if _origin.is_empty():
		begin_drag()
	for id: String in _origin:
		var e := element(id)
		if e.is_empty():
			continue
		var fresh: Dictionary = _origin[id].duplicate(true)
		apply.call(fresh)
		e.clear()
		e.merge(fresh)


func drag_move(delta: Vector2) -> void:
	_from_origin(func(e: Dictionary) -> void: ElementOps.translate(e, delta))


func drag_rotate(centre: Vector2, degrees: float) -> void:
	_from_origin(func(e: Dictionary) -> void: ElementOps.rotate_about(e, centre, degrees))


func drag_scale(factor: float) -> void:
	_from_origin(func(e: Dictionary) -> void: ElementOps.scale(e, factor))


func move_selected(delta: Vector2) -> void:
	for e in selected():
		ElementOps.translate(e, delta)
	commit()


func rotate_selected(degrees: float) -> void:
	var centre := centre_of_selection()
	for e in selected():
		ElementOps.rotate_about(e, centre, degrees)
	commit()


func scale_selected(factor: float) -> void:
	for e in selected():
		ElementOps.scale(e, factor)
	commit()


## Allinea i punti di riferimento dei pezzi scelti: left, right, top, bottom (top = verso la cima del tavolo),
## hcenter (stessa x, a metà), vcenter (stessa z, a metà).
func align_selected(how: String) -> void:
	var list := selected()
	if list.size() < 2:
		return
	var low := Vector2(INF, INF)
	var high := -low
	for e in list:
		low = low.min(ElementOps.anchor(e))
		high = high.max(ElementOps.anchor(e))
	for e in list:
		var at := ElementOps.anchor(e)
		var goal := at
		match how:
			"left": goal.x = low.x
			"right": goal.x = high.x
			"top": goal.y = low.y
			"bottom": goal.y = high.y
			"hcenter": goal.x = (low.x + high.x) / 2.0
			"vcenter": goal.y = (low.y + high.y) / 2.0
		ElementOps.translate(e, goal - at)
	commit()


## Spazi uguali tra i punti di riferimento lungo `axis` («x» o «z»); il primo e l'ultimo restano dove sono.
func distribute_selected(axis: String) -> void:
	var list := selected()
	if list.size() < 3:
		return
	var k := 0 if axis == "x" else 1
	list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return ElementOps.anchor(a)[k] < ElementOps.anchor(b)[k])
	var first: float = ElementOps.anchor(list[0])[k]
	var gap: float = (ElementOps.anchor(list[-1])[k] - first) / (list.size() - 1)
	for i in range(1, list.size() - 1):
		var delta := Vector2.ZERO
		delta[k] = first + gap * i - ElementOps.anchor(list[i])[k]
		ElementOps.translate(list[i], delta)
	commit()


func set_value(id: String, key: String, value: Variant) -> void:
	var e := element(id)
	if not e.is_empty():
		e[key] = value
		commit()


# --- forma del tavolo ---

func _symmetric_twin(index: int) -> int:
	var axis := TableInfo.rect(table).get_center().x
	var p: Array = table.outline[index]
	var wanted := Vector2(2.0 * axis - p[0], p[1])
	for i in table.outline.size():
		if i != index and Vector2(table.outline[i][0], table.outline[i][1]).distance_to(wanted) < 0.15:
			return i
	return -1


## Sposta un punto del contorno; con `twin` si muove in modo speculare anche il punto indicato.
func move_vertex(index: int, at: Vector2, twin := -1) -> void:
	if index < 0 or index >= table.outline.size():
		return
	var axis := TableInfo.rect(table).get_center().x
	var x := clampf(snappedf(at.x, 0.001), -ElementOps.LIMIT, ElementOps.LIMIT)
	var z := clampf(snappedf(at.y, 0.001), -ElementOps.LIMIT, ElementOps.LIMIT)
	table.outline[index][0] = x
	table.outline[index][1] = z
	if twin >= 0 and twin < table.outline.size():
		table.outline[twin][0] = snappedf(2.0 * axis - x, 0.001)
		table.outline[twin][1] = z


func twin_vertex(index: int) -> int:
	return _symmetric_twin(index)


## Inserisce un punto dopo `index` e ne restituisce la posizione.
func insert_vertex(index: int, at: Vector2) -> int:
	if table.outline.size() >= 200:
		return -1
	table.outline.insert(index + 1, [snappedf(at.x, 0.001), snappedf(at.y, 0.001)])
	return index + 1


func remove_vertex(index: int) -> void:
	if table.outline.size() > 3 and index >= 0 and index < table.outline.size():
		table.outline.remove_at(index)
		commit()


func toggle_curve(index: int) -> void:
	if index < 0 or index >= table.outline.size():
		return
	var p: Array = table.outline[index]
	if p.size() > 2 and p[2]:
		p.resize(2)
	else:
		p.resize(2)
		p.append(1)
	commit()


## Nuove larghezza e lunghezza: le posizioni si adattano, le dimensioni dei pezzi restano.
func resize_table(width: float, length: float) -> void:
	var rect := TableInfo.rect(table)
	if rect.size.x < 0.1 or rect.size.y < 0.1:
		return
	var factor := Vector2(clampf(width, 4.0, 12.0) / rect.size.x, clampf(length, 7.0, 20.0) / rect.size.y)
	var pivot := Vector2(rect.get_center().x, rect.end.y)
	var stretch := func(p: Vector2) -> Vector2: return pivot + (p - pivot) * factor
	for p: Array in table.outline:
		var to: Vector2 = stretch.call(Vector2(p[0], p[1]))
		p[0] = snappedf(to.x, 0.001)
		p[1] = snappedf(to.y, 0.001)
	for e: Dictionary in table.elements:
		# i flipper tengono la loro distanza reciproca e dal fondo: altrimenti il gioco cambia
		if e.type == "flipper":
			continue
		var centre := ElementOps.anchor(e)
		ElementOps.translate(e, stretch.call(centre) - centre)
	for m: Dictionary in table.get("art", {}).get("motifs", []):
		var at: Vector2 = stretch.call(Vector2(m.x, m.z))
		m.x = snappedf(at.x, 0.001)
		m.z = snappedf(at.y, 0.001)
	commit()


# --- rampe ---

func add_ramp_point(id: String) -> void:
	var e := element(id)
	if e.is_empty() or not e.type in ["ramp", "lift"] or e.path.size() >= 30:
		return
	var last: Array = e.path[-1]
	# il primo punto della rampa d'uscita segue la cima della vite
	var before: Array = e.path[-2] if e.path.size() > 1 else [e.x, e.get("top", Lift.TOP), e.z]
	var step := Vector2(last[0] - before[0], last[2] - before[2]).normalized() * 0.5
	e.path.append([snappedf(last[0] + step.x, 0.001), last[1], snappedf(last[2] + step.y, 0.001)])
	commit()


func remove_ramp_point(id: String, index := -1) -> void:
	var e := element(id)
	if e.is_empty() or not e.type in ["ramp", "lift"] or e.path.size() <= (2 if e.type == "ramp" else 1):
		return
	e.path.remove_at(index if index >= 0 and index < e.path.size() else e.path.size() - 1)
	commit()


func set_ramp_height(id: String, index: int, height: float) -> void:
	var e := element(id)
	if e.is_empty() or not e.type in ["ramp", "lift"] or index < 0 or index >= e.path.size():
		return
	e.path[index][1] = snappedf(clampf(height, 0.0, 0.85), 0.001)
	commit()


# --- aspetto e regole ---

## Imposta un valore annidato (per esempio ["theme", "colors", "primary"]); null lo rimuove.
func set_path(path: Array, value: Variant) -> void:
	var node: Variant = table
	for i in path.size() - 1:
		if node is Dictionary and not node.has(path[i]):
			node[path[i]] = {}
		node = node[path[i]]
	if value == null:
		if node is Dictionary:
			node.erase(path[-1])
	else:
		node[path[-1]] = value
	commit()


func add_motif(type: String) -> void:
	if not table.has("art"):
		table.art = {}
	if not table.art.has("motifs"):
		table.art.motifs = []
	if table.art.motifs.size() >= TableData.MAX_MOTIFS:
		return
	var at := TableInfo.rescue(table)
	table.art.motifs.append({"type": type, "x": snappedf(at.x, 0.1), "z": snappedf(at.y, 0.1), "radius": 1.5,
		"count": 16, "gap": 0.35, "color": "accent"})
	commit()


func remove_motif(index: int) -> void:
	if index >= 0 and index < table.get("art", {}).get("motifs", []).size():
		table.art.motifs.remove_at(index)
		commit()


func add_mission() -> void:
	if not table.has("missions"):
		table.missions = []
	if table.missions.size() >= TableData.MAX_MISSIONS:
		return
	var n := 1
	while table.missions.any(func(m: Dictionary) -> bool: return m.id == "m%d" % n):
		n += 1
	table.missions.append({"id": "m%d" % n, "name": "Missione %d" % n, "hint": "Tira nelle rampe", "event": "ramp", "easy": 2, "classic": 3})
	commit()


## Le luci che indicavano la missione tornano decorative.
func remove_mission(index: int) -> void:
	if index < 0 or index >= table.get("missions", []).size():
		return
	var id: String = table.missions[index].id
	table.missions.remove_at(index)
	for e: Dictionary in table.elements:
		if e.get("mission", "") == id:
			e.mission = ""
	commit()


func set_finale(enabled: bool) -> void:
	table.finale = {"name": "Finale", "hint": "Manda la pallina nella buca!", "event": "kicker", "balls": 3} if enabled else {}
	commit()

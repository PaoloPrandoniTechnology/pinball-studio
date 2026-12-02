class_name EditorOverlay
extends Control
## Mouse sul tavolo: selezione, trascinamento, maniglie, forma e misura. Disegna le guide sopra la vista (disegno 2D
## o anteprima 3D).

## la selezione o il punto scelto sono cambiati
signal picked
signal message(text: String)

const GRID := 0.1
const REACH := 13.0  # pixel

var model: EditorModel
## `PlanView` (disegno 2D) o `EditorView` (anteprima 3D): stessa interfaccia
var view
var tab := "pezzi"  # "forma", "aspetto", "gioco"
var snap := true
var symmetry := true
var placing := ""
## strumento misura: il trascinamento misura invece di selezionare
var measuring := false
var vertex := -1
var ramp_point := -1
var _drag := {}
var _mouse := Vector2.ZERO
var _measure: Array[Vector2] = []


## La griglia è quella che si vede nel disegno: 1, 5, 10… mm secondo lo zoom.
func _snapped(p: Vector2) -> Vector2:
	if not snap:
		return p
	return p.snappedf(view.grid_step() if view.has_method("grid_step") else GRID)


## Lunghezza dell'ultima misura, in unità del tavolo.
func measured() -> float:
	return _measure[0].distance_to(_measure[1]) if _measure.size() == 2 else 0.0


func _midpoint(i: int) -> Vector2:
	var outline: Array = model.table.outline
	var a: Array = outline[i]
	var b: Array = outline[(i + 1) % outline.size()]
	return Vector2(a[0] + b[0], a[1] + b[1]) / 2.0


## Maniglie del pezzo selezionato (una sola selezione).
func _handles() -> Array:
	var out := []
	var list := model.selected()
	if list.size() != 1:
		return out
	var e := list[0]
	var points := ElementOps.points(e)
	for i in points.size():
		var height := ElementOps.height(e, i)
		out.append({"kind": "point", "index": i, "at": view.screen_of(points[i], height)})
	# rotazione e dimensione stanno fuori dall'ingombro, mai sopra i punti
	var box := Rect2(view.screen_of(ElementOps.anchor(e)), Vector2.ZERO)
	for handle: Dictionary in out:
		box = box.expand(handle.at)
	if ElementOps.ROTATABLE.has(e.type) or points.size() > 0:
		out.append({"kind": "rotate", "at": Vector2(box.get_center().x, box.position.y - 40)})
	if ElementOps.SIZE_FIELD.has(e.type) or points.size() > 0:
		out.append({"kind": "size", "at": Vector2(box.end.x + 40, box.get_center().y)})
	return out


func _gui_input(event: InputEvent) -> void:
	if model == null:
		return
	if event is InputEventMouseButton:
		_button(event)
	elif event is InputEventMouseMotion:
		_mouse = event.position
		_motion(event)
		queue_redraw()


func _button(event: InputEventMouseButton) -> void:
	if event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		if event.pressed:
			view.zoom_by(0.88 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.14, event.position)
	elif event.button_index == MOUSE_BUTTON_MIDDLE:
		_drag = {"kind": "pan", "last": event.position} if event.pressed else {}
	elif event.button_index == MOUSE_BUTTON_RIGHT:
		if event.pressed and placing != "":
			placing = ""
			picked.emit()
		else:
			_drag = {"kind": "pan" if view.top else "orbit", "last": event.position} if event.pressed else {}
	elif event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_press(event.position, event.shift_pressed)
		else:
			_release()
	queue_redraw()


func _press(at: Vector2, shift: bool) -> void:
	grab_focus()
	var ground: Vector2 = view.ground_at(at)
	if measuring:
		_measure.assign([_snapped(ground), _snapped(ground)])
		_drag = {"kind": "measure"}
		return
	if tab == "forma":
		_press_shape(at, ground)
		return
	if tab == "aspetto":
		for i in _motifs().size():
			if view.screen_of(Vector2(_motifs()[i].x, _motifs()[i].z)).distance_to(at) <= REACH:
				_drag = {"kind": "motif", "index": i}
				return
		# poi come nei pezzi: qui si posano e si spostano scritte ed emblemi
	if tab == "gioco":
		return
	if placing != "":
		var id := model.add(placing, _snapped(ground))
		if id == "":
			message.emit("Limite di %d pezzi raggiunto." % TableData.MAX_ELEMENTS)
		if not shift:
			placing = ""
		picked.emit()
		return
	for handle: Dictionary in _handles():
		if handle.at.distance_to(at) <= REACH:
			var centre := model.centre_of_selection()
			model.begin_drag()
			_drag = {"kind": handle.kind, "index": handle.get("index", -1), "start": ground, "screen": at, "centre": centre}
			if handle.kind == "point" and model.selected()[0].type in ["ramp", "lift"]:
				# indice nel percorso: per l'elevatore il punto 0 è la vite
				ramp_point = handle.index - (1 if model.selected()[0].type == "lift" else 0)
				picked.emit()
			return
	var hit := model.pick(ground, 0.12)
	if hit == "":
		if not shift:
			model.selection.clear()
		_drag = {"kind": "box", "screen": at}
	else:
		if shift:
			if model.selection.has(hit):
				model.selection.erase(hit)
			else:
				model.selection.append(hit)
		elif not model.selection.has(hit):
			model.selection.assign([hit])
		model.begin_drag()
		_drag = {"kind": "move", "start": ground, "screen": at, "moved": false}
	ramp_point = -1
	picked.emit()


func _press_shape(at: Vector2, ground: Vector2) -> void:
	var outline: Array = model.table.outline
	for i in outline.size():
		if view.screen_of(Vector2(outline[i][0], outline[i][1])).distance_to(at) <= REACH:
			vertex = i
			_drag = {"kind": "vertex", "twin": model.twin_vertex(i) if symmetry else -1}
			picked.emit()
			return
	for i in outline.size():
		if view.screen_of(_midpoint(i)).distance_to(at) <= REACH:
			vertex = model.insert_vertex(i, ground)
			_drag = {"kind": "vertex", "twin": -1}
			picked.emit()
			return
	vertex = -1
	picked.emit()


func _motion(event: InputEventMouseMotion) -> void:
	if _drag.is_empty():
		return
	var ground: Vector2 = view.ground_at(event.position)
	match _drag.kind:
		"measure":
			_measure[1] = _snapped(ground)
		"pan":
			view.pan(_drag.last, event.position)
			_drag.last = event.position
		"orbit":
			view.orbit(event.position - _drag.last)
			_drag.last = event.position
		"vertex":
			model.move_vertex(vertex, _snapped(ground), _drag.twin)
		"motif":
			var at := _snapped(ground)
			_motifs()[_drag.index].x = at.x
			_motifs()[_drag.index].z = at.y
		"move":
			# un clic non deve spostare nulla
			if not _drag.moved and event.position.distance_to(_drag.screen) < 5.0:
				return
			_drag.moved = true
			model.drag_move(_snapped(ground - _drag.start))
			view.refresh(model.table, model.selection)
		"point":
			var list := model.selected()
			if not list.is_empty():
				ElementOps.set_point(list[0], _drag.index, _snapped(ground))
				view.refresh(model.table, model.selection)
		"rotate":
			var pivot: Vector2 = view.screen_of(_drag.centre)
			var turned: float = rad_to_deg(angle_difference((_drag.screen - pivot).angle(), (event.position - pivot).angle()))
			model.drag_rotate(_drag.centre, -snappedf(turned, 15.0 if snap else 1.0))
			view.refresh(model.table, model.selection)
		"size":
			var pivot: Vector2 = view.screen_of(_drag.centre)
			var factor: float = event.position.distance_to(pivot) / maxf(10.0, _drag.screen.distance_to(pivot))
			model.drag_scale(clampf(factor, 0.1, 8.0))
			view.refresh(model.table, model.selection)


func _release() -> void:
	if _drag.is_empty() or _drag.kind in ["pan", "orbit"]:
		return
	if _drag.kind == "measure":
		_drag = {}
		return
	if _drag.kind == "box":
		var box := Rect2(_drag.screen, Vector2.ZERO).expand(_mouse)
		if box.size.length() > 8.0:
			for e: Dictionary in model.table.elements:
				if box.has_point(view.screen_of(ElementOps.anchor(e))) and not model.selection.has(e.id):
					model.selection.append(e.id)
			picked.emit()
	_drag = {}
	model.commit()


func _motifs() -> Array:
	return model.table.get("art", {}).get("motifs", [])


func cancel() -> void:
	_drag = {}
	placing = ""
	measuring = false
	_measure.clear()


func _process(_delta: float) -> void:
	if visible:
		queue_redraw()


func _line(points: Array, color: Color, width := 2.0, closed := false) -> void:
	if points.size() < 2:
		return
	var screen := PackedVector2Array()
	for p: Vector2 in points:
		screen.append(view.screen_of(p))
	if closed:
		screen.append(screen[0])
	draw_polyline(screen, color, width, true)


## Maniglia: disco chiaro bordato d'inchiostro, con una sigla.
func _dot(at: Vector2, color: Color, text := "", radius := 8.0) -> void:
	draw_circle(at, radius + 1.5, Style.INK)
	draw_circle(at, radius, color)
	if text != "":
		var font := get_theme_default_font()
		var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
		draw_string(font, at + Vector2(-width / 2.0, 4.5), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Style.INK)


## Scritta leggibile sia sul foglio chiaro sia sull'anteprima 3D.
func _label(at: Vector2, text: String, color := Color.WHITE) -> void:
	var font := get_theme_default_font()
	draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, 4, Style.INK)
	draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, color)


func _draw() -> void:
	if model == null or view == null:
		return
	var rect := TableInfo.rect(model.table)
	# linea oltre la quale la pallina è persa
	var drain := TableInfo.drain_z(model.table)
	_line([Vector2(rect.position.x, drain), Vector2(TableInfo.lane_x(model.table), drain)], Color(Style.ERROR, 0.6), 1.5)
	match tab:
		"forma":
			_draw_shape()
		"pezzi":
			_draw_parts()
		"aspetto":
			for i in _motifs().size():
				var m: Dictionary = _motifs()[i]
				var centre: Vector2 = view.screen_of(Vector2(m.x, m.z))
				var edge: Vector2 = view.screen_of(Vector2(m.x + m.radius, m.z))
				var color := TableTheme.of(model.table).color(m.get("color", "accent"))
				draw_arc(centre, centre.distance_to(edge), 0.0, TAU, 64, Color(color, 0.7), 1.5, true)
				_dot(centre, color, str(i + 1), 10.0)
			_draw_parts()
	if _drag.get("kind") == "box":
		var box := Rect2(_drag.screen, Vector2.ZERO).expand(_mouse)
		draw_rect(box, Color(Style.ACCENT, 0.12))
		draw_rect(box, Style.ACCENT, false, 1.0)
	_draw_measure()


## Misura: segmento con le tacche, lunghezza e scarti lungo x e z in mm.
func _draw_measure() -> void:
	if measuring and _measure.is_empty():
		_label(_mouse + Vector2(16, -8), "Misura: trascina tra due punti")
	if _measure.size() != 2:
		return
	var a: Vector2 = view.screen_of(_measure[0])
	var b: Vector2 = view.screen_of(_measure[1])
	draw_line(a, b, Style.WARN, 2.0, true)
	var across := (b - a).orthogonal().normalized() * 6.0 if a.distance_to(b) > 0.5 else Vector2(0, 6)
	for end: Vector2 in [a, b]:
		draw_line(end - across, end + across, Style.WARN, 2.0)
	var delta := _measure[1] - _measure[0]
	_label((a + b) / 2.0 + Vector2(10, -10), "%s   (x %s · z %s)" % [Units.text(measured(), "mm"), Units.text(delta.x, "mm"),
		Units.text(delta.y, "mm")], Style.WARN)


func _draw_shape() -> void:
	_line(Array(TableInfo.polygon(model.table)), Style.ACCENT, 2.5, true)
	var control := []
	for p: Array in model.table.outline:
		control.append(Vector2(p[0], p[1]))
	_line(control, Color(Style.MUTED, 0.7), 1.0, true)
	for i in control.size():
		_dot(view.screen_of(_midpoint(i)), Style.MUTED, "+", 6.0)
	for i in control.size():
		var curved: bool = model.table.outline[i].size() > 2 and model.table.outline[i][2]
		var color := Style.WARN if i == vertex else (Style.ACCENT.lightened(0.4) if curved else Color.WHITE)
		_dot(view.screen_of(control[i]), color, "◠" if curved else "")


func _draw_parts() -> void:
	var hover := model.pick(view.ground_at(_mouse), 0.12) if _drag.is_empty() and placing == "" and not measuring else ""
	for e: Dictionary in model.table.elements:
		var chosen := model.selection.has(e.id)
		if not chosen and e.id != hover:
			continue
		var color := Style.ACCENT if chosen else Color(Style.ACCENT, 0.5)
		var points := ElementOps.points(e)
		if points.is_empty():
			var at: Vector2 = view.screen_of(ElementOps.anchor(e))
			var radius := at.distance_to(view.screen_of(ElementOps.anchor(e) + Vector2(0.32, 0)))
			draw_arc(at, radius, 0.0, TAU, 40, color, 1.5, true)
		elif e.type in ["ramp", "lift"]:
			var screen := PackedVector2Array()
			for i in points.size():
				screen.append(view.screen_of(points[i], ElementOps.height(e, i)))
			draw_polyline(screen, color, 1.5, true)
		else:
			_line(Array(points), color, 2.0, e.type == "sling")
	for handle: Dictionary in _handles():
		match handle.kind:
			"rotate":
				_dot(handle.at, Color.WHITE, "↻", 9.0)
			"size":
				_dot(handle.at, Color.WHITE, "⤢", 9.0)
			_:
				var e := model.selected()[0]
				var label := ""
				var path_index: int = handle.index - (1 if e.type == "lift" else 0)
				if e.type == "ramp":
					label = "IN" if handle.index == 0 else ("FINE" if handle.index == e.path.size() - 1 else str(handle.index + 1))
				elif e.type == "lift":
					label = "VITE" if handle.index == 0 else ("FINE" if path_index == e.path.size() - 1 else str(path_index + 1))
				var on_path: bool = e.type in ["ramp", "lift"]
				var color := Style.WARN if on_path and path_index == ramp_point else Color.WHITE
				_dot(handle.at, color, label, 11.0 if on_path else 7.0)
	if hover != "" and not model.selection.has(hover):
		var e := model.element(hover)
		_label(_mouse + Vector2(16, -8), "%s  %s" % [Schematic.tag(model.table, e), ElementOps.NAMES[e.type]])
	if placing != "":
		draw_arc(_mouse, 14.0, 0.0, TAU, 32, Style.ACCENT, 2.0, true)
		_label(_mouse + Vector2(18, 4), "Posa: " + ElementOps.NAMES[placing], Style.ACCENT.lightened(0.3))

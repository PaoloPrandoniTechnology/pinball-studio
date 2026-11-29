class_name EditorOverlay
extends Control
## Mouse sul tavolo: selezione, trascinamento, maniglie e forma. Disegna le guide sopra la vista 3D.

## la selezione o il punto scelto sono cambiati
signal picked
signal message(text: String)

const GRID := 0.1
const REACH := 13.0  # pixel

var model: EditorModel
var view: EditorView
var tab := "pezzi"  # "forma", "aspetto", "gioco"
var snap := true
var symmetry := true
var placing := ""
var vertex := -1
var ramp_point := -1
var _drag := {}
var _mouse := Vector2.ZERO


func _snapped(p: Vector2) -> Vector2:
	return p.snappedf(GRID) if snap else p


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
		var height: float = e.path[i][1] if e.type == "ramp" else 0.0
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
	var ground := view.ground_at(at)
	if tab == "forma":
		_press_shape(at, ground)
		return
	if tab == "aspetto":
		for i in _motifs().size():
			if view.screen_of(Vector2(_motifs()[i].x, _motifs()[i].z)).distance_to(at) <= REACH:
				_drag = {"kind": "motif", "index": i}
				return
		return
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
			if handle.kind == "point" and model.selected()[0].type == "ramp":
				ramp_point = handle.index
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
	var ground := view.ground_at(event.position)
	match _drag.kind:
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
			var pivot := view.screen_of(_drag.centre)
			var turned: float = rad_to_deg(angle_difference((_drag.screen - pivot).angle(), (event.position - pivot).angle()))
			model.drag_rotate(_drag.centre, -snappedf(turned, 15.0 if snap else 1.0))
			view.refresh(model.table, model.selection)
		"size":
			var pivot := view.screen_of(_drag.centre)
			var factor: float = event.position.distance_to(pivot) / maxf(10.0, _drag.screen.distance_to(pivot))
			model.drag_scale(clampf(factor, 0.1, 8.0))
			view.refresh(model.table, model.selection)


func _release() -> void:
	if _drag.is_empty() or _drag.kind in ["pan", "orbit"]:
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


func _dot(at: Vector2, color: Color, text := "", radius := 8.0) -> void:
	draw_circle(at, radius + 2.0, Color(0, 0, 0, 0.7))
	draw_circle(at, radius, color)
	if text != "":
		var font := get_theme_default_font()
		var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
		draw_string(font, at + Vector2(-width / 2.0, 4.5), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color.BLACK)


func _draw() -> void:
	if model == null or view == null:
		return
	var rect := TableInfo.rect(model.table)
	if snap and view.top:
		var x := snappedf(rect.position.x, 0.5)
		while x <= rect.end.x:
			_line([Vector2(x, rect.position.y), Vector2(x, rect.end.y)], Color(1, 1, 1, 0.09), 1.0)
			x += 0.5
		var z := snappedf(rect.position.y, 0.5)
		while z <= rect.end.y:
			_line([Vector2(rect.position.x, z), Vector2(rect.end.x, z)], Color(1, 1, 1, 0.09), 1.0)
			z += 0.5
	# linea oltre la quale la pallina è persa
	var drain := TableInfo.drain_z(model.table)
	_line([Vector2(rect.position.x, drain), Vector2(TableInfo.lane_x(model.table), drain)], Color(1.0, 0.35, 0.35, 0.55), 1.5)
	match tab:
		"forma":
			_draw_shape()
		"pezzi":
			_draw_parts()
		"aspetto":
			for i in _motifs().size():
				var m: Dictionary = _motifs()[i]
				var centre := view.screen_of(Vector2(m.x, m.z))
				var edge := view.screen_of(Vector2(m.x + m.radius, m.z))
				var color := TableTheme.of(model.table).color(m.get("color", "accent"))
				draw_arc(centre, centre.distance_to(edge), 0.0, TAU, 64, Color(color, 0.7), 1.5, true)
				_dot(centre, color, str(i + 1), 10.0)
	if _drag.get("kind") == "box":
		var box := Rect2(_drag.screen, Vector2.ZERO).expand(_mouse)
		draw_rect(box, Color(0.4, 0.7, 1.0, 0.15))
		draw_rect(box, Color(0.4, 0.7, 1.0, 0.9), false, 1.5)


func _draw_shape() -> void:
	_line(Array(TableInfo.polygon(model.table)), Color(0.35, 0.9, 1.0), 3.0, true)
	var control := []
	for p: Array in model.table.outline:
		control.append(Vector2(p[0], p[1]))
	_line(control, Color(1, 1, 1, 0.35), 1.0, true)
	for i in control.size():
		_dot(view.screen_of(_midpoint(i)), Color(0.55, 0.65, 0.75, 0.8), "+", 6.0)
	for i in control.size():
		var curved: bool = model.table.outline[i].size() > 2 and model.table.outline[i][2]
		var color := Color(1.0, 0.8, 0.2) if i == vertex else (Color(0.5, 1.0, 0.65) if curved else Color.WHITE)
		_dot(view.screen_of(control[i]), color, "◠" if curved else "")


func _draw_parts() -> void:
	var hover := model.pick(view.ground_at(_mouse), 0.12) if _drag.is_empty() and placing == "" else ""
	for e: Dictionary in model.table.elements:
		var chosen := model.selection.has(e.id)
		if not chosen and e.id != hover:
			continue
		var color := Color(1.0, 0.85, 0.25) if chosen else Color(1, 1, 1, 0.55)
		var points := ElementOps.points(e)
		if points.is_empty():
			var at := view.screen_of(ElementOps.anchor(e))
			var radius := at.distance_to(view.screen_of(ElementOps.anchor(e) + Vector2(0.32, 0)))
			draw_arc(at, radius, 0.0, TAU, 40, color, 2.0, true)
		elif e.type == "ramp":
			var screen := PackedVector2Array()
			for i in points.size():
				screen.append(view.screen_of(points[i], e.path[i][1]))
			draw_polyline(screen, color, 2.0, true)
		else:
			_line(Array(points), color, 2.5, e.type == "sling")
	for handle: Dictionary in _handles():
		match handle.kind:
			"rotate":
				_dot(handle.at, Color(0.5, 1.0, 0.65), "↻", 9.0)
			"size":
				_dot(handle.at, Color(1.0, 0.8, 0.2), "⤢", 9.0)
			_:
				var e := model.selected()[0]
				var label := ""
				if e.type == "ramp":
					label = "IN" if handle.index == 0 else ("FINE" if handle.index == e.path.size() - 1 else str(handle.index + 1))
				var color := Color(1.0, 0.6, 0.2) if e.type == "ramp" and handle.index == ramp_point else Color.WHITE
				_dot(handle.at, color, label, 11.0 if e.type == "ramp" else 7.0)
	var font := get_theme_default_font()
	if hover != "" and not model.selection.has(hover):
		draw_string_outline(font, _mouse + Vector2(16, -8), ElementOps.NAMES[model.element(hover).type], HORIZONTAL_ALIGNMENT_LEFT, -1, 15, 5, Color.BLACK)
		draw_string(font, _mouse + Vector2(16, -8), ElementOps.NAMES[model.element(hover).type], HORIZONTAL_ALIGNMENT_LEFT, -1, 15)
	if placing != "":
		draw_arc(_mouse, 14.0, 0.0, TAU, 32, Color(0.5, 1.0, 0.65), 2.0, true)
		draw_string_outline(font, _mouse + Vector2(18, 4), "Posa: " + ElementOps.NAMES[placing], HORIZONTAL_ALIGNMENT_LEFT, -1, 15, 5, Color.BLACK)
		draw_string(font, _mouse + Vector2(18, 4), "Posa: " + ElementOps.NAMES[placing], HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(0.5, 1.0, 0.65))

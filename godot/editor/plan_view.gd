class_name PlanView
extends Control
## Il disegno tecnico del tavolo visto dall'alto, in millimetri: foglio, griglia, righelli, contorno, pezzi con la sigla,
## quote del pezzo scelto e barra di stato con le coordinate del cursore. Ha l'interfaccia di `EditorView` che usa
## `EditorOverlay`: le coordinate dello schermo sono quelle globali della finestra.

const RULER := 22.0  # pixel
const STATUS := 24.0
const MAX_LINES := 400
## passi della griglia in unità del tavolo: 1, 5, 10, 50 e 100 mm
const STEPS := [0.01, 0.05, 0.1, 0.5, 1.0]
const MIN_STEP_PX := 6.0
const MIN_SCALE := 15.0  # pixel per unità
const MAX_SCALE := 6000.0

var top := true
var model: EditorModel
var centre := Vector2.ZERO
var pixels := 80.0  # pixel per unità del tavolo
var _shapes := {}  # id elemento → forme di `Schematic`
var _outline := PackedVector2Array()


func _ready() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func rebuild(table: Dictionary) -> void:
	_shapes = {}
	for e: Dictionary in table.elements:
		_shapes[e.id] = Schematic.shapes(table, e)
	_outline = Schematic.outline(table)
	queue_redraw()


func refresh(table: Dictionary, _ids: Array) -> void:
	rebuild(table)


func frame(table: Dictionary) -> void:
	var rect := TableInfo.rect(table)
	centre = rect.get_center()
	var room := _area().size * 0.92
	pixels = clampf(minf(room.x / maxf(0.1, rect.size.x), room.y / maxf(0.1, rect.size.y)), MIN_SCALE, MAX_SCALE)
	queue_redraw()


## Il foglio senza righelli e barra di stato.
func _area() -> Rect2:
	var room := size if size.x > 1.0 else Vector2(1280, 900)
	return Rect2(Vector2(RULER, RULER), room - Vector2(RULER, RULER + STATUS))


func _local(at: Vector2) -> Vector2:
	return _area().get_center() + (at - centre) * pixels


func screen_of(at: Vector2, _height := 0.0) -> Vector2:
	return global_position + _local(at)


func ground_at(screen: Vector2) -> Vector2:
	return centre + (screen - global_position - _area().get_center()) / pixels


func zoom_by(factor: float, screen: Vector2) -> void:
	var before := ground_at(screen)
	pixels = clampf(pixels / factor, MIN_SCALE, MAX_SCALE)
	centre += before - ground_at(screen)
	queue_redraw()


func pan(from: Vector2, to: Vector2) -> void:
	centre += ground_at(from) - ground_at(to)
	queue_redraw()


func orbit(_delta: Vector2) -> void:
	pass


## Passo della griglia visibile: il più fine con al massimo `MAX_LINES` linee, ben distanziate.
func grid_step() -> float:
	var seen := _area().size / pixels
	for step: float in STEPS:
		if step * pixels >= MIN_STEP_PX and seen.x / step + seen.y / step <= MAX_LINES:
			return step
	return STEPS[-1]


## Linee della griglia nel foglio (coppie di estremi, coordinate locali): {step, minor, major}.
## Le principali cadono ogni dieci passi.
func grid() -> Dictionary:
	var area := _area()
	var step := grid_step()
	var low := ground_at(global_position + area.position)
	var high := ground_at(global_position + area.end)
	var minor := PackedVector2Array()
	var major := PackedVector2Array()
	for axis in 2:
		var k := int(ceil(low[axis] / step))
		while k * step <= high[axis] and minor.size() + major.size() < MAX_LINES * 2:
			var value := k * step
			var a := _local(Vector2(value, low.y) if axis == 0 else Vector2(low.x, value))
			var b := _local(Vector2(value, high.y) if axis == 0 else Vector2(high.x, value))
			var list := major if k % 10 == 0 else minor
			list.append(a)
			list.append(b)
			k += 1
	return {"step": step, "minor": minor, "major": major}


func _process(_delta: float) -> void:
	if visible:
		queue_redraw()


func _draw() -> void:
	var area := _area()
	draw_rect(Rect2(Vector2.ZERO, size), Style.PAPER)
	var lines := grid()
	if not lines.minor.is_empty():
		draw_multiline(lines.minor, Color(Style.INK, 0.07), 1.0)
	if not lines.major.is_empty():
		draw_multiline(lines.major, Color(Style.INK, 0.16), 1.0)
	if model != null:
		_draw_table()
	_draw_rulers(area, lines.step)
	_draw_status(area, lines.step)


func _draw_table() -> void:
	if _outline.size() >= 3:
		var screen := PackedVector2Array()
		for p in _outline:
			screen.append(_local(p))
		screen.append(screen[0])
		draw_polyline(screen, Style.INK, 2.0, true)
	var font := get_theme_default_font()
	for id: String in _shapes:
		var chosen := model.selection.has(id)
		var ink := Style.ACCENT if chosen else Style.INK
		for s: Dictionary in _shapes[id]:
			if s.has("poly"):
				var screen := PackedVector2Array()
				for p in s.poly:
					screen.append(_local(p))
				if s.closed and screen.size() > 2:
					screen.append(screen[0])
				if s.layer == "FORI" and s.get("check", false):
					for i in screen.size() - 1:
						draw_dashed_line(screen[i], screen[i + 1], ink, 1.0, 4.0)
				else:
					draw_polyline(screen, ink, 2.0 if chosen else 1.2, true)
			elif s.has("circle"):
				var c := _local(s.circle)
				var r: float = s.r * pixels
				if s.layer == "FORI":
					var arm := minf(r + 4.0, r * 1.6)
					draw_line(c - Vector2(arm, 0), c + Vector2(arm, 0), Color(ink, 0.5), 1.0)
					draw_line(c - Vector2(0, arm), c + Vector2(0, arm), Color(ink, 0.5), 1.0)
				if s.get("check", false):
					for k in 16:
						draw_arc(c, r, k * TAU / 16.0, (k + 0.5) * TAU / 16.0, 4, ink, 1.0, true)
				else:
					draw_arc(c, r, 0.0, TAU, maxi(16, int(r)), ink, 2.0 if chosen else 1.2, true)
			elif s.has("text"):
				# sigle e scritte restano leggibili finché il disegno non è troppo piccolo
				var px := maxi(int(s.size * pixels), 10 if pixels >= 40.0 else 0)
				if px >= 8 and str(s.text) != "":
					var width := font.get_string_size(s.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
					draw_string(font, _local(s.at) + Vector2(-width / 2.0, px * 0.35), s.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px,
						ink if s.layer != "TESTI" or chosen else Color(Style.INK, 0.75))
	if model.selection.size() == 1 and _shapes.has(model.selection[0]):
		_draw_quotes(_shapes[model.selection[0]])


## Quote d'ingombro del pezzo scelto: larghezza sotto, profondità a sinistra, in mm (le maniglie stanno sopra e a
## destra).
func _draw_quotes(list: Array) -> void:
	var box := Rect2()
	var first := true
	for s: Dictionary in list:
		var points: Array[Vector2] = []
		if s.has("poly"):
			points.assign(Array(s.poly))
		elif s.has("circle") and s.layer != "TESTI":
			points.assign([s.circle - Vector2(s.r, s.r), s.circle + Vector2(s.r, s.r)])
		for p in points:
			box = Rect2(p, Vector2.ZERO) if first else box.expand(p)
			first = false
	if first:
		return
	var a := _local(box.position)
	var b := _local(box.end)
	var font := get_theme_default_font()
	var ink := Style.ACCENT
	var below := b.y + 12.0
	draw_line(Vector2(a.x, below), Vector2(b.x, below), ink, 1.0)
	for x: float in [a.x, b.x]:
		draw_line(Vector2(x, b.y + 2.0), Vector2(x, below + 5.0), ink, 1.0)
	draw_string(font, Vector2(a.x + 4.0, below + 14.0), Units.text(box.size.x, "mm"), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, ink)
	var beside := a.x - 12.0
	draw_line(Vector2(beside, a.y), Vector2(beside, b.y), ink, 1.0)
	for y: float in [a.y, b.y]:
		draw_line(Vector2(beside - 5.0, y), Vector2(a.x - 2.0, y), ink, 1.0)
	var deep := Units.text(box.size.y, "mm")
	var w := font.get_string_size(deep, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
	draw_string(font, Vector2(beside - 4.0 - w, (a.y + b.y) / 2.0 + 4.0), deep, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, ink)


func _draw_rulers(area: Rect2, step: float) -> void:
	var font := get_theme_default_font()
	draw_rect(Rect2(0, 0, size.x, RULER), Style.PANEL)
	draw_rect(Rect2(0, 0, RULER, size.y - STATUS), Style.PANEL)
	var low := ground_at(global_position + area.position)
	var high := ground_at(global_position + area.end)
	# numeri ogni dieci passi, tacche a ogni passo
	for axis in 2:
		var k := int(ceil(low[axis] / step))
		var count := 0
		while k * step <= high[axis] and count < MAX_LINES:
			var at := _local(Vector2(k * step, 0.0) if axis == 0 else Vector2(0.0, k * step))
			var long := k % 10 == 0
			var tick := 9.0 if long else (5.0 if k % 5 == 0 else 3.0)
			if axis == 0:
				draw_line(Vector2(at.x, RULER - tick), Vector2(at.x, RULER), Style.MUTED, 1.0)
				if long:
					draw_string(font, Vector2(at.x + 2.0, 11.0), Units.format(k * step * 100.0, 0), HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Style.TEXT)
			else:
				draw_line(Vector2(RULER - tick, at.y), Vector2(RULER, at.y), Style.MUTED, 1.0)
				if long:
					draw_string(font, Vector2(1.0, at.y - 2.0), Units.format(k * step * 100.0, 0), HORIZONTAL_ALIGNMENT_LEFT, RULER - 2.0, 9, Style.TEXT)
			k += 1
			count += 1
	draw_rect(Rect2(0, 0, RULER, RULER), Style.PANEL)
	draw_line(Vector2(0, RULER), Vector2(size.x, RULER), Style.LINE, 1.0)
	draw_line(Vector2(RULER, 0), Vector2(RULER, size.y - STATUS), Style.LINE, 1.0)
	var mouse := get_global_mouse_position() - global_position
	if area.has_point(mouse):
		draw_line(Vector2(mouse.x, 0), Vector2(mouse.x, RULER), Style.ACCENT, 1.0)
		draw_line(Vector2(0, mouse.y), Vector2(RULER, mouse.y), Style.ACCENT, 1.0)


func _draw_status(area: Rect2, step: float) -> void:
	var font := get_theme_default_font()
	var bar := Rect2(0, size.y - STATUS, size.x, STATUS)
	draw_rect(bar, Style.PANEL)
	draw_line(bar.position, Vector2(bar.end.x, bar.position.y), Style.LINE, 1.0)
	var mouse := get_global_mouse_position()
	var text := "Griglia %s" % Units.text(step, "mm")
	if area.has_point(mouse - global_position):
		var at := ground_at(mouse)
		text = "X %s    Z %s    ·    %s" % [Units.text(at.x, "mm"), Units.text(at.y, "mm"), text]
	draw_string(font, Vector2(8.0, size.y - 7.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Style.TEXT)

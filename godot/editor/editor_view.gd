class_name EditorView
extends Node3D
## Anteprima 3D del tavolo in modifica e conversioni tra schermo e piano di gioco.

var camera := Camera3D.new()
var top := true
var centre := Vector2.ZERO
var zoom := 12.5
var yaw := 0.0
var pitch := 0.95
var _preview: Node3D = null
var _scenery: Node3D = null
var _nodes := {}  # id elemento → nodo
var _mode := Modes.get_mode("classica")
var _glass := TableBuilder.GLASS
## ricostruzioni complete dell'anteprima (l'editor le fa solo quando la si guarda)
var builds := 0


func _ready() -> void:
	add_child(camera)
	camera.current = true
	_place_camera()


func rebuild(table: Dictionary) -> void:
	builds += 1
	if _preview != null:
		remove_child(_preview)
		_preview.queue_free()
	if _scenery != null:
		remove_child(_scenery)
		_scenery.queue_free()
	_nodes = {}
	# l'editor mostra le misure vere: quelle della Simulazione
	_mode = Modes.for_table(table, "classica")
	_preview = Node3D.new()
	# il tavolo resta immobile: niente fisica né logica mentre si modifica
	_preview.process_mode = Node.PROCESS_MODE_DISABLED
	add_child(_preview)
	_glass = table.get("glass", TableBuilder.GLASS)
	var theme := TableTheme.of(table)
	var outline := TableInfo.polygon(table)
	if outline.size() >= 3:
		TableBuilder.surface(_preview, outline, theme, table.get("art", {}), table.get("images", {}))
		_scenery = Scenery.build(theme, TableInfo.bounds(outline), table.get("images", {}))
		_scenery.visible = not top
		add_child(_scenery)
	for e: Dictionary in table.elements:
		_add(e, theme)


## Ricostruisce solo i pezzi indicati (durante un trascinamento).
func refresh(table: Dictionary, ids: Array) -> void:
	var theme := TableTheme.of(table)
	for e: Dictionary in table.elements:
		if not ids.has(e.id):
			continue
		if _nodes.has(e.id):
			_preview.remove_child(_nodes[e.id])
			_nodes[e.id].queue_free()
		_add(e, theme)


func _add(e: Dictionary, theme: TableTheme) -> void:
	var node := TableBuilder.make_element(e, _mode, theme, _glass)
	if node == null:
		# segnaposto del lanciatore
		node = Node3D.new()
		node.position = Vector3(e.x, 0.0, e.z)
		node.add_child(Shapes.cylinder(0.14, 0.12, theme.glow_material("accent"), Vector3(0, 0.06, 0)))
		node.add_child(Shapes.cylinder(0.04, 0.5, Mats.chrome(), Vector3(0, 0.25, 0)))
	_preview.add_child(node)
	_nodes[e.id] = node
	if node is Lamp:
		(node as Lamp).show_lit()


func set_top(value: bool) -> void:
	top = value
	if _scenery != null:
		_scenery.visible = not top
	_place_camera()


func frame(table: Dictionary) -> void:
	var rect := TableInfo.rect(table)
	centre = rect.get_center()
	var size := get_viewport().get_visible_rect().size if is_inside_tree() else Vector2(1280, 900)
	# lascia spazio ai pannelli laterali e alle barre
	var free := Vector2(maxf(200.0, size.x - 560.0), maxf(200.0, size.y - 110.0))
	zoom = clampf(maxf(rect.size.y * size.y / free.y, rect.size.x * size.y / free.x) * 1.08, 4.0, 40.0)
	yaw = 0.0
	pitch = 0.95
	_place_camera()


func _place_camera() -> void:
	var target := Vector3(centre.x, 0.0, centre.y)
	if top:
		camera.projection = Camera3D.PROJECTION_ORTHOGONAL
		camera.size = zoom
		camera.position = target + Vector3(0, 20, 0)
		camera.rotation = Vector3(-PI / 2.0, 0, 0)
	else:
		camera.projection = Camera3D.PROJECTION_PERSPECTIVE
		camera.fov = 39.0
		var away := Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch))
		camera.position = target + away * zoom * 1.4
		camera.look_at_from_position(camera.position, target)


## Punto del piano di gioco (x, z) sotto il cursore.
func ground_at(screen: Vector2) -> Vector2:
	var from := camera.project_ray_origin(screen)
	var dir := camera.project_ray_normal(screen)
	if absf(dir.y) < 0.001:
		return centre
	var at := from + dir * (-from.y / dir.y)
	return Vector2(at.x, at.z)


func screen_of(at: Vector2, height := 0.0) -> Vector2:
	return camera.unproject_position(Vector3(at.x, height, at.y))


func zoom_by(factor: float, screen: Vector2) -> void:
	var before := ground_at(screen)
	zoom = clampf(zoom * factor, 1.5, 60.0)
	_place_camera()
	if top:
		centre += before - ground_at(screen)
		_place_camera()


func pan(from: Vector2, to: Vector2) -> void:
	centre += ground_at(from) - ground_at(to)
	_place_camera()


func orbit(delta: Vector2) -> void:
	yaw -= delta.x * 0.008
	pitch = clampf(pitch + delta.y * 0.006, 0.2, 1.5)
	_place_camera()

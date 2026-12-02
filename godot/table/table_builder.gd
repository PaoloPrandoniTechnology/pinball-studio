class_name TableBuilder
extends RefCounted
## Trasforma i dati di un tavolo in nodi 3D.

const PARTS := {
	"wall": preload("res://parts/wall.gd"),
	"post": preload("res://parts/post.gd"),
	"kickback": preload("res://parts/kickback.gd"),
	"gate": preload("res://parts/gate.gd"),
	"bumper": preload("res://parts/bumper.gd"),
	"sling": preload("res://parts/sling.gd"),
	"target": preload("res://parts/target.gd"),
	"rollover": preload("res://parts/rollover.gd"),
	"kicker": preload("res://parts/kicker.gd"),
	"spinner": preload("res://parts/spinner.gd"),
	"magnet": preload("res://parts/magnet.gd"),
	"lamp": preload("res://parts/lamp.gd"),
	"ramp": preload("res://parts/ramp.gd"),
	"lift": preload("res://parts/lift.gd"),
	"label": preload("res://parts/label.gd"),
	"emblem": preload("res://parts/emblem.gd"),
}
const OUTLINE_THICKNESS := 0.14
## faccia inferiore del vetro, se il tavolo non la indica
const GLASS := 1.1


## Restituisce {root, parts, flippers, plunger}.
static func build(table: Dictionary, mode: Dictionary, theme: TableTheme, merge := true) -> Dictionary:
	var root := Node3D.new()
	var parts: Array[Part] = []
	var flippers: Array[Flipper] = []
	var plunger := Vector3.ZERO
	var glass: float = table.get("glass", GLASS)
	surface(root, TableInfo.polygon(table), theme, table.get("art", {}), table.get("images", {}), glass)
	var by_id := {}
	for e in table.elements:
		if e.get("only", "") != "" and not (e.only == "facile" and mode.outlane_posts):
			continue
		var node := make_element(e, mode, theme, glass)
		by_id[e.id] = node
		if node == null:
			plunger = Vector3(e.x, Ball.RADIUS, e.z)
			continue
		root.add_child(node)
		if node is Flipper:
			flippers.append(node)
		else:
			parts.append(node)
	link_passages(by_id, plunger)
	if merge:
		Shapes.merge_static(root)
	return {"root": root, "parts": parts, "flippers": flippers, "plunger": plunger}


## Il nodo di un singolo elemento; null per il lanciatore, che non ha un nodo di gioco. `glass` serve all'elevatore.
static func make_element(e: Dictionary, mode: Dictionary, theme: TableTheme, glass := GLASS) -> Node3D:
	if e.type == "plunger":
		return null
	if e.type == "flipper":
		var flipper := Flipper.new()
		flipper.configure(e, mode.flipper_scale, theme.color(e.get("color", "primary")))
		return flipper
	var part: Part = PARTS[e.type].new()
	var key: String = e.get("color", "rail" if e.type == "wall" else "accent")
	if part is Wall:
		(part as Wall).metal = Mats.rail(theme.material_style("rails"), Mats.chrome())
	if part is Lift:
		(part as Lift).glass = glass
	part.setup(e, theme.color(key))
	return part


## Collega le buche con `to` alla destinazione del passaggio sotterraneo: un'altra buca, un elevatore, l'inizio di una
## rampa o il lanciatore (`spawn`; in `nodes_by_id` ha valore null). Destinazione mancante, uguale a sé, che non riceve
## la pallina o che rimanda a questa buca: nessun collegamento, la buca espelle come sempre.
static func link_passages(nodes_by_id: Dictionary, spawn: Vector3) -> void:
	for node: Variant in nodes_by_id.values():
		var kicker := node as Kicker
		if kicker == null or _loops(kicker, nodes_by_id):
			continue
		var to := str(kicker.data.get("to", ""))
		if to == "" or not nodes_by_id.has(to):
			continue
		var target: Variant = nodes_by_id[to]
		if target == null:
			kicker.send = func(ball: Ball, _speed: float) -> void:
				ball.visible = true
				ball.freeze = false
				ball.held = false
				ball.place(spawn)
		elif target is Kicker or target is Lift or (target is Ramp and (target as Ramp).curve.point_count >= 2):
			kicker.send = target.receive


## Vero se, seguendo i passaggi da `start`, si torna a `start` (anche quando la buca porta a se stessa).
static func _loops(start: Kicker, nodes_by_id: Dictionary) -> bool:
	var next: Variant = start
	for i in nodes_by_id.size():
		next = nodes_by_id.get(str((next as Kicker).data.get("to", "")))
		if next == start:
			return true
		if not next is Kicker:
			return false
	return false

static func surface(root: Node3D, outline: PackedVector2Array, theme: TableTheme, art: Dictionary, images := {}, glass_at := GLASS) -> void:
	var rect := TableInfo.bounds(outline)
	var centre := rect.get_center()
	var floor_body := Shapes.static_body(Shapes.box_shape(Vector3(rect.size.x + 1.0, 0.5, rect.size.y + 1.0)), 0.12, 0.3)
	floor_body.position = Vector3(centre.x, -0.25, centre.y)
	root.add_child(floor_body)
	# il vetro del cabinet: invisibile, impedisce alla pallina di volare via
	var glass := Shapes.static_body(Shapes.box_shape(Vector3(rect.size.x + 1.0, 0.2, rect.size.y + 1.0)), 0.05, 0.0)
	glass.position = Vector3(centre.x, glass_at + 0.1, centre.y)
	root.add_child(glass)

	var triangles := Geometry2D.triangulate_polygon(outline)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in range(0, triangles.size(), 3):
		var a := outline[triangles[k]]
		var b := outline[triangles[k + 1]]
		var c := outline[triangles[k + 2]]
		if (b - a).cross(c - a) < 0.0:
			var t := b
			b = c
			c = t
		for p in [a, b, c]:
			st.set_normal(Vector3.UP)
			st.set_uv((p - rect.position) / rect.size)
			st.add_vertex(Vector3(p.x, 0.0, p.y))
	if not triangles.is_empty():
		root.add_child(Shapes.mesh_node(st.commit(), theme.playfield_material(rect, art, images)))

	var wood := Mats.cabinet(theme.material_style("cabinet"), theme.color("primary"))
	var metal := Mats.rail(theme.material_style("rails"), Mats.brushed())
	var rail := Shapes.material(theme.color("primary"), 0.4, 0.3, 0.8)
	for i in outline.size():
		var a := outline[i]
		var b := outline[(i + 1) % outline.size()]
		var mid := (a + b) / 2.0
		var length := a.distance_to(b)
		if length < 0.001:
			continue
		var turn := -(b - a).angle()
		var body := Shapes.static_body(Shapes.box_shape(Vector3(length + 0.05, 1.2, OUTLINE_THICKNESS)), 0.3)
		body.position = Vector3(mid.x, 0.6, mid.y)
		body.rotation.y = turn
		root.add_child(body)
		var side := Shapes.box(Vector3(length + 0.1, 0.5, OUTLINE_THICKNESS), wood, Vector3(mid.x, 0.2, mid.y))
		side.rotation.y = turn
		root.add_child(side)
		var trim := Shapes.box(Vector3(length + 0.1, 0.05, OUTLINE_THICKNESS * 0.8), metal, Vector3(mid.x, 0.47, mid.y))
		trim.rotation.y = turn
		root.add_child(trim)
		var strip := Shapes.box(Vector3(length, 0.025, 0.02), rail, Vector3(mid.x, 0.08, mid.y))
		strip.rotation.y = turn
		strip.position += Vector3(0, 0, OUTLINE_THICKNESS * 0.55).rotated(Vector3.UP, turn)
		root.add_child(strip)
		if length > 0.6 or i % 3 == 0:
			root.add_child(Shapes.screw(Vector3(a.x, 0.505, a.y), 0.028))
	_cabinet(root, outline, wood, metal)


## Corpo del mobile, gambe, barra frontale e piastra inferiore (solo estetica).
static func _cabinet(root: Node3D, outline: PackedVector2Array, wood: Material, metal: Material) -> void:
	var rect := TableInfo.bounds(outline)
	# i fianchi dritti partono dal punto più alto che tocca il bordo
	var top := rect.end.y - 1.0
	for p in outline:
		if absf(p.x - rect.position.x) < 0.06 or absf(p.x - rect.end.x) < 0.06:
			top = minf(top, p.y)
	var end := rect.end.y
	var centre := rect.get_center().x
	for x: float in [rect.position.x - 0.16, rect.end.x + 0.16]:
		root.add_child(Shapes.box(Vector3(0.18, 1.5, end - top + 0.2), wood, Vector3(x, -0.4, (top + end) / 2.0)))
		root.add_child(Shapes.box(Vector3(0.22, 0.06, end - top + 0.3), metal, Vector3(x, 0.38, (top + end) / 2.0)))
		for z: float in [top, end - 0.2]:
			root.add_child(Shapes.cylinder(0.13, 9.8, Mats.chrome(), Vector3(x, -6.0, z), 0.16))
	var width := rect.size.x + 0.5
	root.add_child(Shapes.box(Vector3(width, 1.5, 0.2), wood, Vector3(centre, -0.4, end + 0.18)))
	root.add_child(Shapes.box(Vector3(width + 0.06, 0.12, 0.34), metal, Vector3(centre, 0.44, end + 0.2)))
	root.add_child(Shapes.box(Vector3(rect.size.x, 0.12, 0.3), Mats.black_plastic(), Vector3(centre, 0.07, end - 0.18)))
	for k in 6:
		root.add_child(Shapes.screw(Vector3(rect.position.x + 0.35 + k * (rect.size.x - 0.7) / 5.0, 0.142, end - 0.18)))
	# gettoniera sul frontale
	root.add_child(Shapes.box(Vector3(1.1, 0.7, 0.06), Mats.black_plastic(), Vector3(centre, -0.5, end + 0.3)))
	for dx: float in [-0.2, 0.2]:
		root.add_child(Shapes.box(Vector3(0.06, 0.28, 0.03), Mats.chrome(), Vector3(centre + dx, -0.5, end + 0.34)))

class_name Emblem
extends Part
## Emblema stampato sul piano: ragno, stella o cerchio.

const SHAPES := ["ragno", "stella", "cerchio", "corona", "disco", "teschio", "orologio", "gemma", "fulmine", "onda", "luna"]


func _init() -> void:
	still = true


func _build() -> void:
	var node := make(str(data.get("shape", "ragno")), color, 0.0)
	node.position.y = 0.004
	var s: float = data.get("size", 1.0)
	node.scale = Vector3(s, 0.08, s)
	add_child(node)


## Emblema piatto sul piano XZ, largo circa 1 unità.
static func make(shape: String, tint: Color, glow: float) -> Node3D:
	if shape == "ragno":
		return Scenery.spider(tint, glow)
	var root := Node3D.new()
	var mat := Shapes.material(tint, 0.3, 0.3, glow)
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var poly := func(points: Array) -> void: _polygon(root, mat, points)
	var disc := func(x: float, z: float, r: float) -> void: root.add_child(Shapes.cylinder(r, 0.1, mat, Vector3(x, 0, z)))
	match shape:
		"corona":
			poly.call([[-0.6, 0.3], [-0.68, -0.4], [-0.32, -0.08], [0.0, -0.6], [0.32, -0.08], [0.68, -0.4], [0.6, 0.3]])
			poly.call([[-0.6, 0.38], [0.6, 0.38], [0.6, 0.55], [-0.6, 0.55]])
			for x: float in [-0.68, 0.0, 0.68]:
				disc.call(x, -0.4 if x != 0.0 else -0.62, 0.09)
			return root
		"disco":
			root.add_child(Shapes.ring(0.58, 0.05, mat))
			disc.call(0.0, 0.0, 0.3)
			for i in 8:
				disc.call(cos(i * TAU / 8.0) * 0.45, sin(i * TAU / 8.0) * 0.45, 0.06)
			return root
		"teschio":
			# cranio ad anello, orbite, denti
			root.add_child(Shapes.ring(0.44, 0.08, mat, Vector3(0, 0, -0.12)))
			for x: float in [-0.17, 0.17]:
				disc.call(x, -0.1, 0.12)
			poly.call([[-0.07, 0.17], [0.0, 0.03], [0.07, 0.17]])
			for i in 4:
				var x := -0.27 + i * 0.18
				poly.call([[x - 0.06, 0.34], [x + 0.06, 0.34], [x + 0.06, 0.62], [x - 0.06, 0.62]])
			return root
		"orologio":
			root.add_child(Shapes.ring(0.62, 0.06, mat))
			for i in 12:
				disc.call(cos(i * TAU / 12.0) * 0.46, sin(i * TAU / 12.0) * 0.46, 0.035)
			poly.call([[-0.04, 0.04], [-0.03, -0.42], [0.03, -0.42], [0.04, 0.04]])
			poly.call([[0.0, -0.05], [0.3, 0.14], [0.26, 0.2], [-0.04, 0.04]])
			return root
		"gemma":
			poly.call([[-0.65, -0.15], [-0.35, -0.5], [0.35, -0.5], [0.65, -0.15]])
			poly.call([[-0.65, -0.07], [-0.22, -0.07], [-0.03, 0.62]])
			poly.call([[-0.13, -0.07], [0.13, -0.07], [0.0, 0.52]])
			poly.call([[0.22, -0.07], [0.65, -0.07], [0.03, 0.62]])
			return root
		"fulmine":
			poly.call([[0.15, -0.7], [-0.38, 0.1], [-0.02, 0.1], [-0.18, 0.7], [0.4, -0.14], [0.03, -0.14], [0.34, -0.7]])
			return root
		"onda":
			for row in 3:
				var points := []
				for i in 17:
					points.append([-0.7 + i * 0.0875, -0.4 + row * 0.38 + sin(i * PI / 4.0) * 0.11])
				for i in range(16, -1, -1):
					points.append([-0.7 + i * 0.0875, -0.24 + row * 0.38 + sin(i * PI / 4.0) * 0.11])
				poly.call(points)
			return root
		"luna":
			var points := []
			for i in 17:
				var a := PI * 0.5 + PI * i / 16.0
				points.append([cos(a) * 0.65 + 0.15, sin(a) * 0.65])
			for i in range(15, 0, -1):
				var a := PI * 0.5 + PI * i / 16.0
				points.append([cos(a) * 0.28 + 0.15, sin(a) * 0.65])
			poly.call(points)
			return root
	if shape == "cerchio":
		root.add_child(Shapes.ring(0.55, 0.07, mat))
		root.add_child(Shapes.cylinder(0.28, 0.1, mat))
		return root
	var star := []
	for i in 10:
		var r := 0.7 if i % 2 == 0 else 0.3
		star.append([sin(i * TAU / 10.0) * r, -cos(i * TAU / 10.0) * r])
	poly.call(star)
	return root


static func _polygon(root: Node3D, mat: Material, points: Array) -> void:
	var outline := PackedVector2Array()
	for p: Array in points:
		outline.append(Vector2(p[0], p[1]))
	var triangles := Geometry2D.triangulate_polygon(outline)
	if triangles.is_empty():
		return
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in triangles:
		st.set_normal(Vector3.UP)
		st.add_vertex(Vector3(outline[k].x, 0.05, outline[k].y))
	root.add_child(Shapes.mesh_node(st.commit(), mat))

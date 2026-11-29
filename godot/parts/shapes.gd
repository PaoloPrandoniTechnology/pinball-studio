class_name Shapes
extends RefCounted
## Geometrie e materiali condivisi dai componenti.


static func material(color: Color, metallic := 0.0, roughness := 0.4, glow := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.metallic = metallic
	m.roughness = roughness
	if color.a < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	# plastiche lucide: vernice trasparente e micro-ruvidità reale
	if metallic < 0.5 and roughness <= 0.4:
		m.clearcoat_enabled = true
		m.clearcoat = 0.7
		m.clearcoat_roughness = 0.06
		m.normal_texture = Mats.pbr("Plastic006").normal_texture
		m.normal_enabled = true
		m.normal_scale = 0.25
		m.uv1_triplanar = true
		m.uv1_scale = Vector3.ONE * 1.5
	if glow > 0.0:
		m.emission_enabled = true
		m.emission = Color(color.r, color.g, color.b)
		m.emission_energy_multiplier = glow
	return m


static func chrome() -> StandardMaterial3D:
	return Mats.chrome()


## Anello (gomme dei paletti, ghiere).
static func ring(radius: float, thickness: float, mat: Material, at := Vector3.ZERO) -> MeshInstance3D:
	var mesh := TorusMesh.new()
	mesh.inner_radius = radius - thickness
	mesh.outer_radius = radius + thickness
	mesh.rings = 32
	mesh.ring_segments = 12
	return _no_shadow(mesh_node(mesh, mat, at))


## Testa di vite esagonale con intaglio.
static func screw(at: Vector3, radius := 0.032) -> Node3D:
	var root := Node3D.new()
	root.position = at
	root.rotation.y = at.x * 7.0 + at.z * 3.0
	var head := cylinder(radius, 0.022, chrome())
	(head.mesh as CylinderMesh).radial_segments = 6
	root.add_child(_no_shadow(head))
	root.add_child(_no_shadow(box(Vector3(radius * 1.3, 0.006, radius * 0.3), Mats.black_plastic(), Vector3(0, 0.012, 0))))
	return root


## Dettagli minuscoli: la loro ombra non si nota ma costa.
static func _no_shadow(node: MeshInstance3D) -> MeshInstance3D:
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node


static func mesh_node(mesh: Mesh, mat: Material, at := Vector3.ZERO) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = mat
	node.position = at
	return node


static func box(size: Vector3, mat: Material, at := Vector3.ZERO) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	return mesh_node(mesh, mat, at)


static func cylinder(radius: float, height: float, mat: Material, at := Vector3.ZERO, top := -1.0) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.bottom_radius = radius
	mesh.top_radius = radius if top < 0.0 else top
	mesh.height = height
	mesh.radial_segments = 40
	return mesh_node(mesh, mat, at)


static func static_body(shape: Shape3D, bounce := 0.3, friction := 0.2) -> StaticBody3D:
	var body := StaticBody3D.new()
	var material_ := PhysicsMaterial.new()
	material_.bounce = bounce
	material_.friction = friction
	body.physics_material_override = material_
	var node := CollisionShape3D.new()
	node.shape = shape
	body.add_child(node)
	return body


## Sensore che vede solo le palline (layer 2).
static func area(shape: Shape3D, at := Vector3.ZERO) -> Area3D:
	var sensor := Area3D.new()
	sensor.collision_layer = 0
	sensor.collision_mask = 2
	sensor.position = at
	var node := CollisionShape3D.new()
	node.shape = shape
	sensor.add_child(node)
	return sensor


static func box_shape(size: Vector3) -> BoxShape3D:
	var s := BoxShape3D.new()
	s.size = size
	return s


static func cylinder_shape(radius: float, height: float) -> CylinderShape3D:
	var s := CylinderShape3D.new()
	s.radius = radius
	s.height = height
	return s


## Prisma verticale da un contorno convesso nel piano XZ: restituisce forma di collisione e mesh.
static func prism(outline: PackedVector2Array, y0: float, y1: float) -> Array:
	var points := PackedVector3Array()
	for p in outline:
		points.append(Vector3(p.x, y0, p.y))
		points.append(Vector3(p.x, y1, p.y))
	var shape := ConvexPolygonShape3D.new()
	shape.points = points
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	var n := outline.size()
	var area_sum := 0.0
	for i in n:
		area_sum += outline[i].cross(outline[(i + 1) % n])
	var order := outline.duplicate()
	if area_sum < 0.0:
		order.reverse()
	for i in n:
		var a := order[i]
		var b := order[(i + 1) % n]
		var quad := [Vector3(a.x, y0, a.y), Vector3(b.x, y0, b.y), Vector3(b.x, y1, b.y), Vector3(a.x, y1, a.y)]
		for k in [0, 1, 2, 0, 2, 3]:
			st.add_vertex(quad[k])
	for i in range(1, n - 1):
		for p in [order[0], order[i], order[i + 1]]:
			st.add_vertex(Vector3(p.x, y1, p.y))
	st.generate_normals()
	return [shape, st.commit()]


## Contorno di una capsula affusolata nel piano XZ, da (0,0) a (length,0).
static func tapered(length: float, r0: float, r1: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in 9:
		var a := PI / 2.0 + PI * i / 8.0
		points.append(Vector2(cos(a), sin(a)) * r0)
	for i in 9:
		var a := -PI / 2.0 + PI * i / 8.0
		points.append(Vector2(length, 0.0) + Vector2(cos(a), sin(a)) * r1)
	return points

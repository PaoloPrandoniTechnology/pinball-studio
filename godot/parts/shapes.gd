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


## Tratto di tubo esagonale da a a b (corrimani, fili delle rampe, vite dell'elevatore).
static func tube(st: SurfaceTool, a: Vector3, b: Vector3, radius: float) -> void:
	if a.distance_to(b) < 0.001:
		return
	var dir := (b - a).normalized()
	var right := dir.cross(Vector3.UP)
	right = right.normalized() if right.length() > 0.001 else Vector3.RIGHT
	var over := right.cross(dir)
	for i in 6:
		var n0 := right * cos(i * TAU / 6.0) + over * sin(i * TAU / 6.0)
		var n1 := right * cos((i + 1) * TAU / 6.0) + over * sin((i + 1) * TAU / 6.0)
		for v in [[a, n0], [b, n0], [b, n1], [a, n0], [b, n1], [a, n1]]:
			st.set_normal(v[1])
			st.add_vertex(v[0] + v[1] * radius)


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


## Unisce le mesh ferme sotto `root` in una per aspetto: poche decine di disegni al posto di centinaia.
## Restano a parte flipper, pezzi che si muovono o si illuminano (`Part.still` falso), nodi con meta `keep`,
## materiali che lampeggiano (meta `base`) e trasparenti. Restituisce quante mesh sono state tolte.
static func merge_static(root: Node3D) -> int:
	var groups := {}
	_gather(root, Transform3D.IDENTITY, groups)
	var removed := 0
	for key: Array in groups:
		var list: Array = groups[key]
		if list.size() < 2:
			continue
		var st := SurfaceTool.new()
		for item: Array in list:
			st.append_from((item[0] as MeshInstance3D).mesh, 0, item[1])
		var first: MeshInstance3D = list[0][0]
		var merged := mesh_node(st.commit(), first.material_override)
		merged.cast_shadow = first.cast_shadow
		root.add_child(merged)
		for item: Array in list:
			var node: MeshInstance3D = item[0]
			if node.get_child_count() > 0:
				node.mesh = null
			else:
				node.get_parent().remove_child(node)
				node.queue_free()
			removed += 1
	return removed


const _SAME_FORMAT := Mesh.ARRAY_FORMAT_NORMAL | Mesh.ARRAY_FORMAT_TANGENT | Mesh.ARRAY_FORMAT_TEX_UV \
	| Mesh.ARRAY_FORMAT_COLOR | Mesh.ARRAY_FORMAT_INDEX


## Dentro un pezzo che si muove (`only_fixed`) si uniscono solo i nodi segnati con `Part.fixed()`.
static func _gather(node: Node, xf: Transform3D, groups: Dictionary, only_fixed := false) -> void:
	for child in node.get_children():
		var item := child as Node3D
		if item == null or not item.visible or item is Flipper or item.has_meta("keep"):
			continue
		var partial := (only_fixed and not item.has_meta("fixed")) or (item is Part and not (item as Part).still)
		var here := xf * item.transform
		var mesh := item as MeshInstance3D
		# con una scala non uniforme SurfaceTool deformerebbe le normali (il ragno diventerebbe grigio)
		var scale := here.basis.get_scale().abs()
		var uniform := is_equal_approx(scale.x, scale.y) and is_equal_approx(scale.y, scale.z)
		if mesh != null and not partial and uniform and _mergeable(mesh):
			var key := _look(mesh.material_override as BaseMaterial3D) + [mesh.cast_shadow, _format(mesh.mesh)]
			if not groups.has(key):
				groups[key] = []
			groups[key].append([mesh, here])
		_gather(item, here, groups, partial)


static func _mergeable(node: MeshInstance3D) -> bool:
	var m := node.material_override as BaseMaterial3D
	return node.mesh != null and m != null and not m.has_meta("base") and m.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED \
		and _format(node.mesh) >= 0


## Attributi dei vertici (solo mesh a triangoli di una superficie, altrimenti -1): si uniscono solo mesh uguali.
static func _format(mesh: Mesh) -> int:
	if mesh is PrimitiveMesh:
		return Mesh.ARRAY_FORMAT_NORMAL | Mesh.ARRAY_FORMAT_TANGENT | Mesh.ARRAY_FORMAT_TEX_UV | Mesh.ARRAY_FORMAT_INDEX
	var arrays := mesh as ArrayMesh
	if arrays == null or arrays.get_surface_count() != 1 or arrays.surface_get_primitive_type(0) != Mesh.PRIMITIVE_TRIANGLES:
		return -1
	return arrays.surface_get_format(0) & _SAME_FORMAT


## Le proprietà che i materiali del programma usano: due materiali con gli stessi valori si disegnano insieme.
static func _look(m: BaseMaterial3D) -> Array:
	return [m.albedo_color, m.albedo_texture, m.metallic, m.metallic_texture, m.roughness, m.roughness_texture,
		m.normal_enabled, m.normal_texture, m.normal_scale, m.emission_enabled, m.emission, m.emission_energy_multiplier,
		m.emission_texture, m.emission_operator, m.clearcoat_enabled, m.clearcoat, m.clearcoat_roughness, m.uv1_triplanar,
		m.uv1_world_triplanar, m.uv1_scale, m.uv1_offset, m.shading_mode, m.cull_mode, m.texture_filter, m.rim_enabled,
		m.ao_enabled, m.heightmap_enabled, m.refraction_enabled, m.billboard_mode, m.vertex_color_use_as_albedo,
		m.specular_mode, m.diffuse_mode, m.no_depth_test, m.metallic_specular, m.get_class()]

class_name Scenery
extends RefCounted
## Tutto ciò che circonda il tavolo: tabellone, emblema, città notturna e scritte sul piano.


static func font() -> SystemFont:
	var f := SystemFont.new()
	f.font_names = PackedStringArray(["Bahnschrift", "Impact", "Arial Black", "sans-serif"])
	f.font_weight = 800
	f.generate_mipmaps = true
	return f


static func label(text: String, size: float, color: Color, glow := 1.0) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font = font()
	l.font_size = 96
	l.outline_size = 22
	l.pixel_size = size / 96.0
	l.modulate = Color(color.r * glow, color.g * glow, color.b * glow, color.a)
	l.outline_modulate = Color(0.01, 0.01, 0.04, color.a)
	l.alpha_scissor_threshold = 0.1
	return l


## Emblema del ragno, piatto sul piano XZ, grande circa 1 unità.
static func spider(color: Color, glow := 0.6) -> Node3D:
	var root := Node3D.new()
	var mat := Shapes.material(color, 0.3, 0.3, glow)
	for part in [[Vector3(0, 0, 0.1), 0.15, 1.7], [Vector3(0, 0, -0.17), 0.1, 1.1]]:
		var ball := SphereMesh.new()
		ball.radius = part[1]
		ball.height = part[1] * 2.0
		var node := Shapes.mesh_node(ball, mat, part[0])
		node.scale = Vector3(1.0, 0.25, part[2])
		root.add_child(node)
	var legs := [
		[Vector2(0.07, -0.15), Vector2(0.34, -0.34), Vector2(0.26, -0.68)],
		[Vector2(0.1, -0.06), Vector2(0.5, -0.17), Vector2(0.58, -0.45)],
		[Vector2(0.1, 0.05), Vector2(0.52, 0.17), Vector2(0.55, 0.5)],
		[Vector2(0.08, 0.14), Vector2(0.35, 0.36), Vector2(0.23, 0.72)],
	]
	for side in [-1.0, 1.0]:
		for leg in legs:
			for i in 2:
				var a: Vector2 = leg[i] * Vector2(side, 1)
				var b: Vector2 = leg[i + 1] * Vector2(side, 1)
				var mesh := CylinderMesh.new()
				mesh.bottom_radius = 0.042 - i * 0.012
				mesh.top_radius = 0.03 - i * 0.022
				mesh.height = a.distance_to(b)
				var node := Shapes.mesh_node(mesh, mat, Vector3((a.x + b.x) / 2.0, 0, (a.y + b.y) / 2.0))
				node.basis = Basis(Quaternion(Vector3.UP, Vector3(b.x - a.x, 0, b.y - a.y).normalized()))
				node.scale.y = 1.05
				root.add_child(node)
	return root


const BACKGROUNDS := [["citta", "Città notturna"], ["sala", "Sala giochi"], ["spazio", "Spazio"], ["bosco", "Bosco"], ["acqua", "Acqua"],
	["nero", "Studio buio"]]


static func build(theme: TableTheme, rect: Rect2, images := {}) -> Node3D:
	var root := Node3D.new()
	match str(theme.data.get("background", "citta")):
		"sala":
			_room(root, theme, rect)
		"spazio":
			_space(root, theme, rect)
		"bosco":
			_forest(root, theme, rect)
		"acqua":
			_water(root, theme, rect)
		"nero":
			root.add_child(Shapes.box(Vector3(120, 0.1, 120), Shapes.material(Color(0.012, 0.014, 0.02), 0.2, 0.55), Vector3(0, -11.1, 0)))
		_:
			_city(root, theme, rect)
	_backbox(root, theme, rect, images)
	Shapes.merge_static(root)
	return root


## Stelle, pianeta con anello e asteroidi.
static func _space(root: Node3D, theme: TableTheme, rect: Rect2) -> void:
	# fondale pieno: senza, trasparirebbe il suolo della foto del cielo
	var void_material := StandardMaterial3D.new()
	void_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	void_material.albedo_color = Color(0.006, 0.007, 0.018)
	void_material.disable_fog = true
	root.add_child(Shapes.box(Vector3(220, 0.1, 220), void_material, Vector3(0, -24.0, 0)))
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var star := SphereMesh.new()
	star.radius = 0.05
	star.height = 0.1
	star.radial_segments = 6
	star.rings = 3
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = star
	many.instance_count = 700
	for i in many.instance_count:
		var at := Vector3(rng.randf_range(-40.0, 40.0), rng.randf_range(-22.0, -9.0), rng.randf_range(-45.0, 20.0))
		many.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * rng.randf_range(0.4, 1.8)), at))
	var stars := MultiMeshInstance3D.new()
	stars.multimesh = many
	stars.material_override = Shapes.material(Color(0.85, 0.9, 1.0), 0.0, 1.0, 2.5)
	root.add_child(stars)
	var planet := SphereMesh.new()
	planet.radius = 5.0
	planet.height = 10.0
	var where := Vector3(rect.get_center().x - 13.0, -9.0, rect.position.y - 14.0)
	root.add_child(Shapes.mesh_node(planet, Mats.pbr("Rubber004", theme.color("primary"), 0.18, 0.0, 0.8, true, 0.0, true), where))
	var band := Shapes.ring(7.4, 0.5, Shapes.material(Color(theme.color("accent"), 0.55), 0.3, 0.4, 0.5), where)
	band.scale.y = 0.08
	band.rotation = Vector3(0.35, 0.0, 0.3)
	root.add_child(band)
	for i in 26:
		var rock := Shapes.box(Vector3.ONE * rng.randf_range(0.4, 1.6), Mats.asphalt(),
			Vector3((-1.0 if i % 2 == 0 else 1.0) * rng.randf_range(7.0, 18.0), rng.randf_range(-10.0, -4.0), rng.randf_range(-18.0, 8.0)))
		rock.rotation = Vector3(rng.randf() * TAU, rng.randf() * TAU, 0.0)
		root.add_child(rock)


## Prato scuro, conifere e lucciole.
static func _forest(root: Node3D, theme: TableTheme, rect: Rect2) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 29
	root.add_child(Shapes.box(Vector3(90, 0.1, 90), Mats.pbr("Asphalt033", Color(0.12, 0.28, 0.14), 0.2, 0.0, 0.9, true, 0.0, true), Vector3(0, -11.1, 0)))
	var clear := rect.grow_individual(4.2, 6.0, 4.2, 60.0)
	var leaves := Shapes.material(theme.color("secondary").darkened(0.55), 0.0, 0.85)
	for i in 130:
		var x := rng.randf_range(-24.0, 24.0)
		var z := rng.randf_range(-30.0, 8.0)
		if clear.has_point(Vector2(x, z)):
			continue
		var h := rng.randf_range(2.5, 6.5)
		for level in 3:
			var cone := Shapes.cylinder(h * (0.27 - level * 0.06), h * 0.4, leaves, Vector3(x, -10.4 + h * (0.2 + level * 0.25), z), 0.0)
			cone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(cone)
	for i in 12:
		var fly := OmniLight3D.new()
		fly.position = Vector3((-1.0 if i % 2 == 0 else 1.0) * rng.randf_range(5.0, 12.0), rng.randf_range(-8.0, -5.0), rng.randf_range(-14.0, 6.0))
		fly.light_color = theme.color("accent")
		fly.light_energy = 2.5
		fly.omni_range = 4.0
		root.add_child(fly)


## Superficie d'acqua increspata con scogli.
static func _water(root: Node3D, theme: TableTheme, rect: Rect2) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 47
	var sea := Mats.pbr("Plastic006", theme.color("secondary").darkened(0.55), 0.09, 0.5, 0.15, false, 1.0, true).duplicate() as StandardMaterial3D
	sea.normal_scale = 1.8
	root.add_child(Shapes.box(Vector3(90, 0.1, 90), sea, Vector3(0, -9.0, 0)))
	var clear := rect.grow_individual(4.5, 6.5, 4.5, 60.0)
	for i in 60:
		var x := rng.randf_range(-22.0, 22.0)
		var z := rng.randf_range(-28.0, 8.0)
		if clear.has_point(Vector2(x, z)):
			continue
		var r := rng.randf_range(0.5, 2.2)
		var rock := Shapes.cylinder(r, r * 1.3, Mats.asphalt(), Vector3(x, -9.0, z), r * 0.35)
		(rock.mesh as CylinderMesh).radial_segments = 7
		root.add_child(rock)
	for i in 8:
		var lamp := OmniLight3D.new()
		lamp.position = Vector3((-1.0 if i % 2 == 0 else 1.0) * rng.randf_range(6.0, 13.0), -6.5, 4.0 - i * 3.0)
		lamp.light_color = theme.color("accent" if i % 3 else "primary")
		lamp.light_energy = 3.0
		lamp.omni_range = 8.0
		root.add_child(lamp)


## Pavimento in legno, pareti scure, insegne al neon e altri cabinati.
static func _room(root: Node3D, theme: TableTheme, rect: Rect2) -> void:
	var centre := rect.get_center()
	root.add_child(Shapes.box(Vector3(80, 0.1, 80), Mats.pbr("Wood097", Color(0.32, 0.22, 0.2), 0.12, 0.0, 0.5, true, 0.6, true), Vector3(0, -11.1, 0)))
	var wall := Shapes.material(theme.color("sky").lightened(0.06), 0.1, 0.8)
	root.add_child(Shapes.box(Vector3(60, 30, 0.5), wall, Vector3(centre.x, 3.0, rect.position.y - 13.0)))
	for side: float in [-1.0, 1.0]:
		root.add_child(Shapes.box(Vector3(0.5, 30, 60), wall, Vector3(centre.x + side * 19.0, 3.0, centre.y)))
	var keys := ["primary", "secondary", "accent"]
	for i in 9:
		var neon := Shapes.material(theme.color(keys[i % 3]), 0.0, 0.4, 2.2)
		root.add_child(Shapes.box(Vector3(2.6, 0.16, 0.16), neon, Vector3(centre.x - 13.0 + i * 3.2, -1.0 + (i % 3) * 1.8, rect.position.y - 12.6)))
	for i in 8:
		var x := centre.x + (-1.0 if i % 2 == 0 else 1.0) * (9.5 + (i % 3))
		var z := rect.end.y - 4.0 - (i / 2) * 4.5
		root.add_child(Shapes.box(Vector3(2.4, 8.0, 2.0), Mats.black_plastic(), Vector3(x, -7.0, z)))
		var screen := Shapes.material(theme.color(keys[(i + 1) % 3]).darkened(0.35), 0.0, 0.3, 0.55)
		root.add_child(Shapes.box(Vector3(1.6, 1.0, 0.1), screen, Vector3(x, -4.2, z + 1.02)))
		root.add_child(Shapes.box(Vector3(2.0, 0.12, 0.12), Mats.chrome(), Vector3(x, -3.0, z + 1.0)))
		var glow := OmniLight3D.new()
		glow.position = Vector3(x, -4.5, z + 2.2)
		glow.light_color = theme.color(keys[(i + 1) % 3])
		glow.light_energy = 1.0
		glow.omni_range = 6.0
		root.add_child(glow)

static func _city(root: Node3D, theme: TableTheme, rect: Rect2) -> void:
	var clear := rect.grow_individual(4.8, 7.6, 4.8, 60.0)
	var rng := RandomNumberGenerator.new()
	rng.seed = 62
	var mats: Array[Material] = [
		Mats.facade(Color(0.28, 0.32, 0.5), theme.color("window"), 1.1),
		Mats.facade(Color(0.4, 0.3, 0.4), Color(0.75, 0.85, 1.0), 0.8),
		Mats.facade(Color(0.2, 0.25, 0.4), theme.color("window"), 1.6),
	]
	for i in 120:
		var x := rng.randf_range(-26.0, 26.0)
		var z := rng.randf_range(-34.0, 6.0)
		if clear.has_point(Vector2(x, z)):
			continue
		var w := rng.randf_range(1.0, 2.6)
		var h := rng.randf_range(1.5, 8.0) * (1.0 if z < -16.0 else 0.4)
		var building := Shapes.box(Vector3(w, h, w), mats[i % 3], Vector3(x, -11.0 + h / 2.0, z))
		building.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(building)
	# luna
	var moon := SphereMesh.new()
	moon.radius = 1.6
	moon.height = 3.2
	var moon_mat := Shapes.material(Color(0.8, 0.85, 1.0), 0.0, 1.0, 1.3)
	root.add_child(Shapes.mesh_node(moon, moon_mat, Vector3(11.0, 1.5, -30.0)))
	var ground := Shapes.box(Vector3(120, 0.1, 120), Mats.asphalt(), Vector3(0, -11.1, 0))
	# lampioni che accendono l'asfalto bagnato
	for i in 10:
		var lamp := OmniLight3D.new()
		lamp.position = Vector3((-1.0 if i % 2 == 0 else 1.0) * rng.randf_range(6.0, 12.0), -8.5, 6.0 - i * 2.8)
		lamp.light_color = theme.color("window") if i % 3 else theme.color("secondary")
		lamp.light_energy = 3.0
		lamp.omni_range = 7.0
		root.add_child(lamp)
	root.add_child(ground)


static func _backbox(root: Node3D, theme: TableTheme, rect: Rect2, images: Dictionary) -> void:
	var box := Node3D.new()
	box.position = Vector3(rect.get_center().x, -0.45, rect.position.y - 0.7)
	box.scale = Vector3.ONE * 0.86 * rect.size.x / 5.4
	box.rotation.x = deg_to_rad(-22.0)
	root.add_child(box)
	box.add_child(Shapes.box(Vector3(6.1, 2.5, 0.4), Mats.cabinet(theme.material_style("cabinet"), theme.color("primary")), Vector3(0, 1.25, -0.1)))
	for y: float in [0.1, 2.42]:
		box.add_child(Shapes.box(Vector3(5.96, 0.07, 0.06), Mats.brushed(), Vector3(0, y, 0.13)))
	for x: float in [-2.94, 2.94]:
		box.add_child(Shapes.box(Vector3(0.07, 2.38, 0.06), Mats.brushed(), Vector3(x, 1.26, 0.13)))
	box.add_child(Shapes.box(Vector3(5.8, 2.2, 0.05), Shapes.material(theme.color("floor_b").darkened(0.45), 0.2, 0.3, 0.4), Vector3(0, 1.25, 0.12)))
	var picture: Texture2D = ImageCodec.texture(images.backbox) if images.has("backbox") else null
	if picture != null:
		# l'immagine dell'utente sostituisce disegno, emblema e scritte
		var quad := QuadMesh.new()
		var ratio := float(picture.get_width()) / picture.get_height()
		quad.size = Vector2(minf(5.76, 2.18 * ratio), minf(2.18, 5.76 / ratio))
		var glass := StandardMaterial3D.new()
		glass.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		glass.albedo_texture = picture
		glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		box.add_child(Shapes.mesh_node(quad, glass, Vector3(0, 1.25, 0.16)))
		return
	var web := Shapes.material(Color(0.8, 0.88, 1.0), 0.0, 0.5, 0.35)
	var webs: Array = [-1.0, 1.0] if str(theme.data.get("emblem", "ragno")) == "ragno" else []
	if webs.is_empty():
		# raggiera dietro l'emblema
		var ray := Shapes.material(theme.color("accent"), 0.0, 0.5, 0.45)
		for i in 13:
			var a := PI * i / 12.0
			var beam := Shapes.box(Vector3(1.5, 0.025, 0.005), ray, Vector3(cos(a) * 1.7, 1.15 + sin(a) * 0.55, 0.153))
			beam.rotation.z = atan2(sin(a) * 0.55, cos(a) * 1.7)
			box.add_child(beam)
	for corner: float in webs:
		var centre := Vector3(corner * 2.9, 2.35, 0.155)
		for i in 6:
			var a := (PI / 2.0) * i / 5.0
			var dir := Vector3(-corner * cos(a), -sin(a), 0)
			var spoke := Shapes.box(Vector3(1.7, 0.012, 0.005), web, centre + dir * 0.85)
			spoke.rotation.z = atan2(dir.y, dir.x)
			box.add_child(spoke)
			if i < 5:
				for r in [0.45, 0.9, 1.4]:
					var b := (PI / 2.0) * (i + 1) / 5.0
					var p: Vector3 = centre + dir * r
					var q: Vector3 = centre + Vector3(-corner * cos(b), -sin(b), 0) * r
					var strand := Shapes.box(Vector3(p.distance_to(q), 0.01, 0.005), web, (p + q) / 2.0)
					strand.rotation.z = atan2(q.y - p.y, q.x - p.x)
					box.add_child(strand)
	var title := label(theme.title(), minf(0.78, 9.0 / maxi(1, theme.title().length())), Color.WHITE, 1.15)
	title.position = Vector3(0, 1.1, 0.18)
	box.add_child(title)
	var subtitle := label(theme.subtitle().to_upper(), minf(0.3, 9.0 / maxi(1, theme.subtitle().length())), theme.color("accent"), 1.4)
	subtitle.position = Vector3(0, 0.66, 0.2)
	box.add_child(subtitle)
	var emblem := Emblem.make(str(theme.data.get("emblem", "ragno")), theme.color("primary"), 1.6)
	emblem.rotation.x = PI / 2.0
	emblem.scale = Vector3.ONE * 0.75
	emblem.position = Vector3(0, 1.95, 0.2)
	box.add_child(emblem)
	var halo := Shapes.cylinder(0.62, 0.02, Shapes.material(Color(0.9, 0.94, 1.0), 0.0, 0.4, 0.55), Vector3(0, 1.95, 0.15))
	halo.rotation.x = PI / 2.0
	box.add_child(halo)

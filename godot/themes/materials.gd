class_name Mats
extends RefCounted
## Materiali fotografici (texture CC0 in assets/), proiettati in triplanare: le mesh generate dal codice non hanno UV.

static var _cache := {}


static func _map(id: String, kind: String) -> Texture2D:
	var path := "res://assets/%s/%s.jpg" % [id, kind]
	return load(path) as Texture2D if ResourceLoader.exists(path) else null


## scale = ripetizioni per unità. Se `photo_color` è falso la foto dà solo rilievo e ruvidità, il colore è `tint`.
static func pbr(id: String, tint := Color.WHITE, scale := 1.0, metallic := 0.0, roughness := 1.0,
		photo_color := true, clearcoat := 0.0, world := false) -> StandardMaterial3D:
	var key := [id, tint, scale, metallic, roughness, photo_color, clearcoat, world]
	if _cache.has(key):
		return _cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = tint
	if photo_color:
		m.albedo_texture = _map(id, "color")
	m.metallic = metallic
	m.roughness = roughness
	m.roughness_texture = _map(id, "roughness")
	m.normal_texture = _map(id, "normalgl")
	m.normal_enabled = m.normal_texture != null
	m.normal_scale = 0.6
	if clearcoat > 0.0:
		m.clearcoat_enabled = true
		m.clearcoat = clearcoat
		m.clearcoat_roughness = 0.08
	m.uv1_triplanar = true
	m.uv1_world_triplanar = world
	m.uv1_scale = Vector3.ONE * scale
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	_cache[key] = m
	return m


const CABINETS := [["legno", "Legno"], ["metallo", "Metallo spazzolato"], ["nero", "Plastica nera"], ["vernice", "Verniciato"]]
const RAILS := [["cromo", "Cromo"], ["spazzolato", "Spazzolato"], ["oro", "Oro"], ["nero", "Nero lucido"]]


static func cabinet(style: String, paint: Color) -> StandardMaterial3D:
	match style:
		"metallo":
			return brushed()
		"nero":
			return black_plastic()
		"vernice":
			return pbr("Plastic010", paint.darkened(0.25), 1.2, 0.1, 0.5, false, 1.0)
	return wood()


## Metallo di guide e profili.
static func rail(style: String, fallback: StandardMaterial3D) -> StandardMaterial3D:
	match style:
		"cromo":
			return chrome()
		"spazzolato":
			return brushed()
		"oro":
			return pbr("Metal049A", Color(1.0, 0.76, 0.36), 1.6, 1.0, 0.5, false)
		"nero":
			return black_plastic()
	return fallback


static func chrome() -> StandardMaterial3D:
	return pbr("Metal049A", Color(0.96, 0.97, 1.0), 1.6, 1.0, 0.45, false)


static func brushed() -> StandardMaterial3D:
	return pbr("Metal009", Color(0.72, 0.74, 0.8), 0.7, 1.0, 1.0)


static func wood() -> StandardMaterial3D:
	return pbr("Wood097", Color(0.5, 0.3, 0.26), 0.55, 0.0, 0.9, true, 0.5)


static func black_plastic() -> StandardMaterial3D:
	return pbr("Plastic006", Color(0.55, 0.55, 0.6), 1.2, 0.0, 0.6, true, 0.7)


static func white_plastic() -> StandardMaterial3D:
	return pbr("Plastic010", Color(0.97, 0.97, 1.0), 1.4, 0.0, 0.7, false, 0.8)


static func rubber(tint: Color) -> StandardMaterial3D:
	return pbr("Rubber004", tint, 2.2, 0.0, 1.0, false)


static func asphalt() -> StandardMaterial3D:
	# asfalto bagnato: riflette le luci della città
	return pbr("Asphalt033", Color(0.35, 0.37, 0.45), 0.16, 0.0, 0.35, true, 0.0, true)


static func facade(tint: Color, light: Color, energy: float) -> StandardMaterial3D:
	var key := ["facade", tint, light, energy]
	if _cache.has(key):
		return _cache[key]
	var m := pbr("Facade009", tint, 0.28, 0.3, 0.7, true, 0.0, true).duplicate() as StandardMaterial3D
	m.metallic_texture = _map("Facade009", "metalness")
	m.emission_enabled = true
	m.emission_texture = _map("Facade009", "emission")
	m.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
	m.emission = light
	m.emission_energy_multiplier = energy
	_cache[key] = m
	return m

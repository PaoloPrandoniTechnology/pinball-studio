class_name Stage
extends Node3D
## Luci, atmosfera, camera ed effetti visivi.

const PLAYER_EYE := Vector3(0.0, 13.2, 9.5)
const PLAYER_LOOK := Vector3(0.0, 0.0, 0.35)
const LEVELS := ["alta", "media", "bassa", "minima"]
## luci vere concesse alle lampadine, per livello; oltre restano solo luminose
const LIGHTS := {"alta": 8, "media": 4, "bassa": 0, "minima": 0}

## luci decorative (bumper, pallina, riempimento): spente in Bassa e Minima
static var deco_lights := true
static var lamp_lights := 8

var camera := Camera3D.new()
var camera_mode := "giocatore"  # oppure "segui"
var menu_view := true
var quality := "alta"
var _environment := Environment.new()
var _sun := DirectionalLight3D.new()
var _fill: Array[OmniLight3D] = []
var _probe := ReflectionProbe.new()
var _shake := 0.0
var _party := 0.0
var _time := 0.0
var _look := PLAYER_LOOK
var _theme: TableTheme
var _world_look := PLAYER_LOOK
var _centre := Vector3.ZERO
var _span := 1.0
var _spot := SpotLight3D.new()
var _popups := {}
var _attributes := CameraAttributesPractical.new()
var _dot := SphereMesh.new()
var _dot_material := Shapes.material(Color(0.55, 0.8, 1.0, 0.22), 0.0, 1.0, 2.0)
var _trails: Array[Trail] = []  # una per pallina, per posizione nell'elenco
var _trail_clock := 0.0


## Scia di una pallina: punti creati una volta e riusati a giro.
class Trail:
	const DOTS := 12
	const LIFE := 0.14
	var dots: Array[MeshInstance3D] = []
	var life := PackedFloat32Array()
	var size := PackedFloat32Array()
	var next := 0

	func _init(parent: Node3D, mesh: Mesh, material: Material) -> void:
		life.resize(DOTS)
		size.resize(DOTS)
		for i in DOTS:
			var dot := Shapes.mesh_node(mesh, material)
			dot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			dot.visible = false
			parent.add_child(dot)
			dots.append(dot)

	func age(delta: float) -> void:
		for i in DOTS:
			if life[i] <= 0.0:
				continue
			life[i] -= delta
			dots[i].visible = life[i] > 0.0
			dots[i].scale = Vector3.ONE * lerpf(0.05, size[i], maxf(0.0, life[i]) / LIFE)

	func drop(at: Vector3, scale: float) -> void:
		life[next] = LIFE
		size[next] = scale
		dots[next].position = at
		dots[next].scale = Vector3.ONE * scale
		dots[next].visible = true
		next = (next + 1) % DOTS


func setup() -> void:
	_theme = TableTheme.new()
	_dot.radius = Ball.RADIUS * 0.85
	_dot.height = Ball.RADIUS * 1.7
	_dot.radial_segments = 12
	_dot.rings = 6
	var sky_material := ShaderMaterial.new()
	sky_material.shader = load("res://themes/sky.gdshader")
	sky_material.set_shader_parameter("city", load("res://assets/hdri/shanghai_bund_2k.hdr"))
	sky_material.set_shader_parameter("studio", load("res://assets/hdri/studio_small_09_1k.hdr"))
	var sky := Sky.new()
	sky.sky_material = sky_material
	_environment.background_mode = Environment.BG_SKY
	_environment.sky = sky
	_environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_environment.ambient_light_color = Color(0.42, 0.48, 0.75)
	_environment.ambient_light_energy = 0.55
	_environment.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	_environment.tonemap_mode = Environment.TONE_MAPPER_ACES
	_environment.tonemap_white = 6.0
	_environment.glow_enabled = true
	_environment.glow_intensity = 0.7
	_environment.glow_bloom = 0.05
	_environment.glow_hdr_threshold = 1.0
	_environment.fog_enabled = true
	_environment.fog_light_color = _theme.color("horizon")
	_environment.fog_density = 0.006
	_environment.fog_sky_affect = 0.0
	var world := WorldEnvironment.new()
	world.environment = _environment
	add_child(world)
	_sun.rotation = Vector3(deg_to_rad(-58.0), deg_to_rad(32.0), 0.0)
	_sun.light_color = Color(0.93, 0.95, 1.0)
	_sun.light_energy = 0.85
	_sun.directional_shadow_max_distance = 40.0
	add_child(_sun)
	for spec in [[Vector3(-3.4, 2.4, -3.0), "primary"], [Vector3(3.4, 2.4, -1.0), "secondary"],
			[Vector3(-3.4, 2.2, 3.2), "secondary"], [Vector3(3.4, 2.2, 3.8), "primary"]]:
		var lamp := OmniLight3D.new()
		lamp.position = spec[0]
		lamp.light_color = _theme.color(spec[1])
		lamp.light_energy = 1.5
		lamp.omni_range = 5.5
		lamp.add_to_group("deco_light")
		add_child(lamp)
		_fill.append(lamp)
	_probe.size = Vector3(9, 5, 15)
	_probe.position = Vector3(0, 2.2, -0.5)
	_probe.update_mode = ReflectionProbe.UPDATE_ONCE
	_probe.box_projection = true
	add_child(_probe)
	camera.fov = 39.0
	_attributes.dof_blur_far_distance = 22.0
	_attributes.dof_blur_far_transition = 12.0
	_attributes.dof_blur_amount = 0.07
	camera.attributes = _attributes
	_spot.position = Vector3(1.5, 9.0, 5.0)
	_spot.light_color = Color(1.0, 0.93, 0.82)
	_spot.light_energy = 2.8
	_spot.spot_range = 18.0
	_spot.spot_angle = 34.0
	_spot.shadow_enabled = true
	add_child(_spot)
	_spot.look_at(Vector3(0, 0, 0.5))
	camera.position = PLAYER_EYE
	add_child(camera)
	camera.look_at(PLAYER_LOOK)
	camera.current = true


func apply_theme(theme: TableTheme) -> void:
	_theme = theme
	_environment.fog_light_color = theme.color("horizon")
	for i in _fill.size():
		_fill[i].light_color = theme.color(["primary", "secondary", "secondary", "primary"][i])


## Adatta camera, luci e riflessi alle dimensioni del tavolo.
func frame(rect: Rect2) -> void:
	_centre = Vector3(rect.get_center().x, 0.0, rect.get_center().y)
	_span = maxf(rect.size.y / 10.8, rect.size.x / 5.4)
	var half := rect.size.x / 2.0 + 0.7
	for i in _fill.size():
		var side := -1.0 if i % 2 == 0 else 1.0
		_fill[i].position = _centre + Vector3(side * half, 2.3, rect.size.y * (-0.28 + i * 0.22))
	_probe.size = Vector3(rect.size.x + 3.6, 5.0, rect.size.y + 4.2)
	_probe.position = _centre + Vector3(0, 2.2, -0.5)
	_spot.look_at_from_position(_centre + Vector3(1.5, 9.0, 5.0), _centre + Vector3(0, 0, 0.5))


## Dall'alto il cielo risulterebbe stirato: si usa un fondo pieno (i riflessi restano).
func plain_background(value: bool) -> void:
	_environment.background_mode = Environment.BG_COLOR if value else Environment.BG_SKY
	_environment.background_color = Color(0.035, 0.045, 0.085)
	# il faretto lascerebbe un riflesso che copre i pezzi
	_spot.visible = not value


## Vero quando gira il motore OpenGL (scelto con Minima o perché manca Vulkan).
static func minimal() -> bool:
	return RenderingServer.get_current_rendering_method() == "gl_compatibility"


func set_quality(value: String) -> void:
	if minimal():
		value = "minima"
	quality = value
	var high := value == "alta"
	var low := value == "bassa" or value == "minima"
	deco_lights = not low
	lamp_lights = LIGHTS.get(value, 0)
	if is_inside_tree():
		for light: Node3D in get_tree().get_nodes_in_group("deco_light"):
			light.visible = deco_lights
		var lamps := get_tree().get_nodes_in_group("lamp_light")
		for i in lamps.size():
			(lamps[i] as Node3D).visible = i < lamp_lights
	_spot.shadow_enabled = not low
	_environment.ssao_enabled = not low
	_environment.ssao_radius = 0.4
	_environment.ssao_intensity = 2.0
	_environment.ssr_enabled = high
	_environment.ssil_enabled = high
	_attributes.dof_blur_far_enabled = high
	_sun.shadow_enabled = not low
	_probe.visible = not low
	var view := get_viewport()
	view.msaa_3d = Viewport.MSAA_4X if high else (Viewport.MSAA_DISABLED if low else Viewport.MSAA_2X)
	view.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if low and not minimal() else Viewport.SCREEN_SPACE_AA_DISABLED
	# a 1,0 FSR farebbe solo nitidezza: si usa solo quando riduce davvero la risoluzione
	view.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if low and not minimal() else Viewport.SCALING_3D_MODE_BILINEAR
	view.scaling_3d_scale = 0.75 if low else 1.0


func react(name: String, at: Vector3) -> void:
	match name:
		"bumper", "sling":
			_burst(at, Color(1.0, 0.9, 0.6), 14, 2.2)
		"target", "rollover", "kicker", "eject", "magnet":
			_burst(at, _theme.color("accent"), 22, 2.6)
		"ramp", "bank", "lanes":
			_burst(at, Color(0.8, 0.9, 1.0), 50, 3.5)
			_party = maxf(_party, 1.0)
		"mission_done", "wizard", "multiball":
			_burst(_centre + Vector3(0, 0.6, -1.0), _theme.color("primary"), 140, 5.0)
			_party = 3.5
		"nudge":
			_shake = 1.0
		"tilt":
			_shake = 1.5


## Scritta che sale e sparisce sopra il punto colpito: testo semplice, chiaro su bordo scuro.
func popup(text: String, at: Vector3) -> void:
	# la stessa scritta già a schermo non si sovrappone a se stessa
	if is_instance_valid(_popups.get(text)):
		return
	var l := Label3D.new()
	l.text = text
	l.font_size = 64
	l.outline_size = 10
	l.pixel_size = 0.3 / 64.0
	l.modulate = Style.TEXT
	l.outline_modulate = Color(Style.BG, 0.9)
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.position = Vector3(clampf(at.x, _centre.x - 1.6, _centre.x + 1.3), at.y + 0.5, at.z)
	add_child(l)
	_popups[text] = l
	var tween := l.create_tween().set_ignore_time_scale()
	tween.tween_property(l, "position:y", l.position.y + 0.8, 1.1)
	tween.parallel().tween_property(l, "modulate:a", 0.0, 0.5).set_delay(0.6)
	tween.parallel().tween_property(l, "outline_modulate:a", 0.0, 0.5).set_delay(0.6)
	tween.tween_callback(l.queue_free)


func _burst(at: Vector3, color: Color, amount: int, speed: float) -> void:
	var p := CPUParticles3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = 0.018
	mesh.height = 0.036
	mesh.radial_segments = 6
	mesh.rings = 3
	mesh.material = Shapes.material(color, 0.0, 1.0, 4.0)
	p.mesh = mesh
	p.amount = amount
	p.one_shot = true
	p.explosiveness = 0.95
	p.lifetime = 0.6
	p.direction = Vector3.UP
	p.spread = 75.0
	p.initial_velocity_min = speed * 0.4
	p.initial_velocity_max = speed
	p.gravity = Vector3(0, -6.0, 0)
	p.position = at
	p.finished.connect(p.queue_free)
	add_child(p)
	p.emitting = true


## Scia luminosa: rende la pallina sempre facile da seguire. Un punto ogni sessantesimo di secondo.
func _trail(balls: Array, delta: float, drop: bool) -> void:
	for trail in _trails:
		trail.age(delta)
	_trail_clock += delta
	if not drop or _trail_clock < 1.0 / 60.0:
		return
	_trail_clock = 0.0
	for i in balls.size():
		var ball := balls[i] as Ball
		var speed := ball.linear_velocity.length()
		if speed < 2.0:
			continue
		if i >= _trails.size():
			_trails.append(Trail.new(self, _dot, _dot_material))
		_trails[i].drop(ball.global_position, clampf(speed / 14.0, 0.35, 0.85))


func update(delta: float, balls: Array) -> void:
	_time += delta
	_trail(balls, delta, not menu_view and not get_tree().paused)
	_party = maxf(0.0, _party - delta)
	_shake = maxf(0.0, _shake - delta * 4.0)
	for i in _fill.size():
		_fill[i].light_energy = 1.5 + (2.5 * maxf(0.0, sin(_time * 14.0 + i * PI / 2.0)) if _party > 0.0 else 0.2 * sin(_time * 1.3 + i))
	var eye := _centre + PLAYER_EYE * _span
	var look := _centre + PLAYER_LOOK * _span
	if menu_view:
		eye = _centre + Vector3(sin(_time * 0.15) * 7.0, 8.5, 11.5) * _span
		look = _centre + Vector3(0, 0.3, -1.0)
	elif camera_mode == "segui" and not balls.is_empty():
		# segue la pallina più vicina ai flipper, quella a rischio
		var z := -INF
		for ball: Node3D in balls:
			z = maxf(z, ball.position.z - _centre.z)
		# ingrandisce senza mai far uscire i flipper dall'inquadratura
		look = _centre + Vector3(0, 0, (1.3 + clampf(z / (4.5 * _span), 0.0, 1.0) * 0.7) * _span)
		eye = look + Vector3(0, 10.3, 7.4) * _span
	# finestre strette: arretra per non tagliare il tavolo
	var size := get_viewport().get_visible_rect().size
	var narrow := maxf(1.0, 0.85 / maxf(0.2, size.x / size.y))
	eye = look + (eye - look) * narrow
	var k := 1.0 - exp(-delta * 4.0)
	camera.position = camera.position.lerp(eye, k)
	_look = _look.lerp(look, k)
	camera.look_at(_look)
	camera.h_offset = randf_range(-0.06, 0.06) * _shake
	camera.v_offset = randf_range(-0.06, 0.06) * _shake

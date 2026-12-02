class_name Lamp
extends Part
## Luce del tavolo: inserto nel piano (rotondo o a freccia), lampadina a vista su portalampada o cupola flasher.
## Con `mission` lampeggia quando quell'obiettivo è da tirare, altrimenti segue `state`; `flash` la fa lampeggiare
## forte a ogni evento scelto. Lampadina e flasher illuminano davvero il tavolo (gruppo `lamp_light`, entro il
## numero di luci che la qualità grafica permette).

enum State { OFF, ON, BLINK }

const RADIUS := 0.09
const STATES := {"on": State.ON, "blink": State.BLINK, "off": State.OFF}
## eventi che possono far lampeggiare una luce (gli stessi di `TableData.CHOICES`), con il nome per l'editor
const FLASH_EVENTS := [["", "Nessuno"], ["bumper", "Colpo a un bumper"], ["sling", "Colpo a una sling"],
	["target", "Bersaglio colpito"], ["rollover", "Passaggio in corsia"], ["kicker", "Pallina in buca"],
	["spinner", "Giro della girandola"], ["magnet", "Magnete"], ["ramp", "Rampa completata"], ["lift", "Elevatore"],
	["kickback", "Kickback"], ["multiball", "Multiball"], ["bank", "Banco abbattuto"], ["lanes", "Corsie completate"],
	["mission_done", "Missione completata"]]
## durata del lampo dopo un evento (secondi)
const BURST := 0.3
## energia della luce vera a piena accensione
const LIGHT_ENERGY := {"bulb": 0.5, "flasher": 1.4}

## il materiale cambia solo quando cambia lo stato; si elabora a ogni fotogramma solo lampeggiando
var state := State.OFF:
	set(value):
		if value == state:
			return
		state = value
		_phase = -1.0
		_show()
		set_process(state == State.BLINK or burst_left > 0.0)
var mission := ""
## stato scelto nell'editor, usato quando la luce non indica una missione
var standing := State.ON
var style := "insert"
## secondi di lampo che restano
var burst_left := 0.0
var _material: StandardMaterial3D
var _light: OmniLight3D = null
var _time := 0.0
var _phase := -1.0


func _build() -> void:
	mission = data.get("mission", "")
	style = data.get("style", "insert")
	standing = STATES.get(data.get("state", "on"), State.ON)
	var radius: float = data.get("radius", RADIUS)
	_material = Shapes.material(color, 0.0, 0.25, 0.1)
	match style:
		"arrow":
			var solid: Array = Shapes.prism(
				PackedVector2Array([Vector2(0, -radius * 1.8), Vector2(radius * 1.2, radius), Vector2(-radius * 1.2, radius)]), 0.001, 0.008)
			add_child(Shapes.mesh_node(solid[1], _material))
		"bulb":
			# portalampada nero, vetro tondo sopra
			add_child(fixed(Shapes.cylinder(radius * 0.55, 0.05, Mats.black_plastic(), Vector3(0, 0.025, 0))))
			var glass := SphereMesh.new()
			glass.radius = radius * 0.6
			glass.height = radius * 1.5
			add_child(Shapes.mesh_node(glass, _material, Vector3(0, 0.05 + radius * 0.75, 0)))
			_add_light(radius * 5.0, 0.05 + radius * 0.75)
		"flasher":
			# base cromata e cupola trasparente colorata
			add_child(fixed(Shapes.cylinder(radius * 1.05, 0.03, Shapes.chrome(), Vector3(0, 0.015, 0))))
			var dome := SphereMesh.new()
			dome.radius = radius
			dome.height = radius
			dome.is_hemisphere = true
			_material.albedo_color.a = 0.8
			_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			add_child(Shapes.mesh_node(dome, _material, Vector3(0, 0.03, 0)))
			_add_light(radius * 8.0, 0.03 + radius * 0.5)
		_:
			add_child(Shapes.cylinder(radius, 0.008, _material, Vector3(0, 0.003, 0)))
	_show()


func _add_light(reach: float, height: float) -> void:
	_light = OmniLight3D.new()
	_light.light_color = color
	_light.omni_range = reach
	_light.shadow_enabled = false
	_light.position.y = height
	_light.light_energy = 0.0
	_light.add_to_group("lamp_light")
	add_child(_light)


func _ready() -> void:
	super()
	set_process(state == State.BLINK)
	# luci vere solo per le prime lampadine: il numero dipende dalla qualità grafica
	if _light != null:
		_light.visible = get_tree().get_nodes_in_group("lamp_light").find(_light) < Stage.lamp_lights


## Accesa fissa (anteprima dell'editor).
func show_lit() -> void:
	_apply(1.0)


## Lampo forte, all'evento scelto con `flash`.
func burst() -> void:
	burst_left = BURST
	set_process(true)


func _process(delta: float) -> void:
	_time += delta
	if burst_left > 0.0:
		burst_left = maxf(0.0, burst_left - delta)
		_phase = -1.0
	_show()
	if burst_left == 0.0 and state != State.BLINK:
		set_process(false)


func _show() -> void:
	if _material == null:
		return
	var phase := 0.0
	match state:
		State.ON:
			phase = 1.0
		State.BLINK:
			phase = 1.0 if fmod(_time * 3.0 + position.z, 1.0) < 0.55 else 0.0
	if burst_left > 0.0:
		phase = 1.0 + 2.0 * burst_left / BURST
	if phase != _phase:
		_phase = phase
		_apply(phase)


func _apply(phase: float) -> void:
	var alpha := _material.albedo_color.a
	_material.albedo_color = color.darkened(0.7).lerp(color, minf(phase, 1.0))
	_material.albedo_color.a = alpha
	_material.emission_energy_multiplier = 0.08 + phase * 3.0
	if _light != null:
		_light.light_energy = LIGHT_ENERGY.get(style, 0.5) * phase

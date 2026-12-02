class_name Part
extends Node3D
## Base dei componenti del tavolo.

signal struck(part: Part, kind: String, ball: Ball)

var data: Dictionary
## pezzo che non si muove né si illumina: le sue mesh si uniscono alle altre (`Shapes.merge_static`)
var still := false
var color := Color.WHITE
var glow_level := 0.0
var _glow_materials: Array[StandardMaterial3D] = []
var _recent := {}  # id pallina → tempo residuo, contro i doppi colpi


## Fermo finché una pallina non lo tocca: 480 chiamate al secondo per pezzo costano anche a vuoto.
func _ready() -> void:
	set_physics_process(busy())
	set_process(glow_level > 0.0)


func setup(p_data: Dictionary, p_color: Color) -> void:
	data = p_data
	color = p_color
	position = Vector3(data.get("x", 0.0), 0.0, data.get("z", 0.0))
	rotation.y = deg_to_rad(data.get("angle", 0.0))
	_build()


func _build() -> void:
	pass


func reset() -> void:
	pass


## Decorazione ferma di un pezzo che si muove: si può unire alle altre mesh del tavolo.
func fixed(node: Node3D) -> Node3D:
	node.set_meta("fixed", true)
	return node


## Materiale luminoso che lampeggia quando il componente viene colpito.
func glowing(c: Color, base := 0.35) -> StandardMaterial3D:
	var m := Shapes.material(c, 0.15, 0.3, base)
	m.set_meta("base", base)
	_glow_materials.append(m)
	return m


func flash() -> void:
	glow(1.0)


func glow(level: float) -> void:
	glow_level = level
	set_process(true)


## Riattiva `_tick` fino a quando `busy()` torna falso.
func wake() -> void:
	set_physics_process(true)


func busy() -> bool:
	return false


func fresh(ball: Ball, gap := 0.12) -> bool:
	var key := ball.get_instance_id()
	if _recent.has(key):
		return false
	_recent[key] = gap
	wake()
	return true


func _physics_process(delta: float) -> void:
	for key in _recent.keys():
		_recent[key] -= delta
		if _recent[key] <= 0.0:
			_recent.erase(key)
	_tick(delta)
	if _recent.is_empty() and not busy():
		set_physics_process(false)


func _tick(_delta: float) -> void:
	pass


func _process(delta: float) -> void:
	if glow_level > 0.0:
		glow_level = maxf(0.0, glow_level - delta * 4.0)
		for m in _glow_materials:
			m.emission_energy_multiplier = float(m.get_meta("base")) + glow_level * 5.0
		_animate(glow_level)
	else:
		set_process(false)


func _animate(_level: float) -> void:
	pass

class_name NumberField
extends LineEdit
## Campo numerico in italiano: virgola decimale e unità accanto al numero. Si scrive il valore e si conferma con
## Invio o uscendo dal campo; frecce su/giù (o la rotella, a campo attivo) cambiano di un passo.

signal changed(shown: float)

var value := 0.0
var low := 0.0
var high := 1.0
var step := 1.0
var decimals := 1
var unit := ""


## Valori già nelle unità mostrate.
func _init(p_value: float, p_low: float, p_high: float, p_step: float, p_unit := "") -> void:
	low = p_low
	high = p_high
	step = p_step
	unit = p_unit
	decimals = Units.DECIMALS.get(unit, 0 if step >= 1.0 else (1 if step >= 0.1 else 2))
	value = clampf(p_value, low, high)
	alignment = HORIZONTAL_ALIGNMENT_RIGHT
	select_all_on_focus = true
	text = Units.format(value, decimals, unit)
	text_submitted.connect(func(_t: String) -> void: _read())
	focus_exited.connect(_read)


func _gui_input(event: InputEvent) -> void:
	var direction := 0
	if event.is_action_pressed("ui_up", true):
		direction = 1
	elif event.is_action_pressed("ui_down", true):
		direction = -1
	elif event is InputEventMouseButton and event.pressed and has_focus():
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			direction = 1
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			direction = -1
	if direction != 0:
		put(value + direction * step)
		accept_event()


## Imposta il valore (unità mostrate) come se l'avesse scritto l'utente.
func put(shown: float) -> void:
	var next := clampf(snappedf(shown, pow(10.0, -decimals)), low, high)
	text = Units.format(next, decimals, unit)
	if not is_equal_approx(next, value):
		value = next
		changed.emit(next)


func _read() -> void:
	var typed := Units.parse(text, unit)
	if is_nan(typed):
		text = Units.format(value, decimals, unit)
	else:
		put(typed)

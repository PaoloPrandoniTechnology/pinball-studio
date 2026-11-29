class_name EditorProperties
extends VBoxContainer
## Pannello delle proprietà: campi generati in base a ciò che è selezionato.

## l'utente vuole scegliere un'immagine per "playfield" o "backbox"
signal image_wanted(slot: String)

const COLORS := [["primary", "Principale"], ["secondary", "Secondario"], ["accent", "Accento"], ["rail", "Metallo"],
	["ink", "Scuro"], ["custom", "Personalizzato"]]

## punti predefiniti dei pezzi che ne danno
const SCORES := {"bumper": 150, "sling": 20, "target": 500, "rollover": 500, "kicker": 2000, "spinner": 100, "magnet": 750, "ramp": 2500}

var model: EditorModel
var overlay: EditorOverlay


func rebuild() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	if model == null:
		return
	match overlay.tab:
		"forma":
			_shape()
			return
		"aspetto":
			PanelLook.build(self)
			return
		"gioco":
			PanelRules.build(self)
			return
	var list := model.selected()
	if list.is_empty():
		_title("Tavolo")
		_text("Nome", str(model.table.name), func(v: String) -> void: _table_value("name", v if v.strip_edges() != "" else model.table.name))
		_note("Clicca un pezzo per modificarlo, o trascina un riquadro per sceglierne diversi.")
	elif list.size() > 1:
		_title("%d pezzi selezionati" % list.size())
		_button("Duplica", model.duplicate_selected)
		_button("Copia speculare", model.mirror_selected)
		_button("Elimina", model.delete_selected)
	else:
		_element(list[0])


func _element(e: Dictionary) -> void:
	var id: String = e.id
	_title(ElementOps.NAMES[e.type])
	var set_value := func(key: String, value: Variant) -> void: model.set_value(id, key, value)
	if e.has("x"):
		_number("X", e.x, -30.0, 30.0, 0.05, set_value.bind("x"), true)
		_number("Z (verso il giocatore)", e.z, -30.0, 30.0, 0.05, set_value.bind("z"), true)
	match e.type:
		"flipper":
			_options("Lato", e.get("side", "left"), [["left", "Sinistro"], ["right", "Destro"]], set_value.bind("side"))
			_number("Lunghezza (x)", e.get("size", 1.0), 0.5, 1.8, 0.05, set_value.bind("size"))
		"bumper":
			_number("Raggio", e.get("radius", 0.31), 0.12, 0.8, 0.01, set_value.bind("radius"))
			_number("Forza del calcio", e.get("force", Bumper.KICK), 2.0, 20.0, 0.5, set_value.bind("force"))
		"target":
			_check("A caduta", e.get("drop", false), set_value.bind("drop"))
			_text("Gruppo (banco)", e.get("group", ""), set_value.bind("group"))
			_number("Larghezza", e.get("width", 0.32), 0.12, 1.2, 0.02, set_value.bind("width"))
		"rollover":
			_text("Gruppo corsie", e.get("group", ""), set_value.bind("group"))
		"kicker":
			_number("Direzione lancio (°)", e.get("eject", 90.0), -180.0, 180.0, 5.0, set_value.bind("eject"))
			_number("Forza lancio", e.get("power", 7.0), 2.0, 16.0, 0.5, set_value.bind("power"))
			_note("0° = verso destra, 90° = verso il giocatore, -90° = verso l'alto.")
		"spinner":
			_number("Larghezza", e.get("width", 0.5), 0.25, 1.2, 0.02, set_value.bind("width"))
		"lamp":
			_number("Raggio", e.get("radius", 0.09), 0.04, 0.4, 0.01, set_value.bind("radius"))
			_check("A freccia", e.get("arrow", false), set_value.bind("arrow"))
			var options := [["", "Decorativa"]]
			for m: Dictionary in model.table.get("missions", []):
				options.append([m.id, "Missione: %s" % m.get("name", m.id)])
			options.append(["finale", "Finale"])
			_options("Indica", e.get("mission", ""), options, set_value.bind("mission"))
		"wall":
			_number("Spessore", e.get("thickness", 0.08), 0.03, 0.4, 0.01, set_value.bind("thickness"))
			_number("Rimbalzo", e.get("bounce", 0.3), 0.0, 1.0, 0.05, set_value.bind("bounce"))
			_options("Presente", e.get("only", ""), [["", "Sempre"], ["facile", "Solo in Facile"]], set_value.bind("only"))
		"label":
			_text("Testo", e.get("text", ""), set_value.bind("text"))
			_number("Altezza lettere", e.get("size", 0.16), 0.06, 1.0, 0.01, set_value.bind("size"))
		"emblem":
			var shapes := []
			for shape: String in Emblem.SHAPES:
				shapes.append([shape, shape.capitalize()])
			_options("Disegno", e.get("shape", "ragno"), shapes, set_value.bind("shape"))
			_number("Dimensione", e.get("size", 1.0), 0.2, 4.0, 0.05, set_value.bind("size"))
		"gate":
			_note("Lascia passare la pallina dal basso e la ferma dall'alto: va in cima alla corsia di lancio.")
		"sling":
			_number("Forza del calcio", e.get("force", Sling.KICK), 2.0, 20.0, 0.5, set_value.bind("force"))
			_note("Il lato dal primo al terzo punto è l'elastico che calcia.")
		"ramp":
			_ramp(e)
		"plunger":
			_note("Dove la pallina aspetta il lancio. Ce n'è uno solo.")
	if SCORES.has(e.type):
		_number("Punti", e.get("score", SCORES[e.type]), 0.0, 1000000.0, 10.0, set_value.bind("score"))
	if ElementOps.ROTATABLE.has(e.type) and e.type != "kicker":
		_number("Rotazione (°)", e.get("angle", 0.0), -180.0, 180.0, 1.0, set_value.bind("angle"))
	if not e.type in ["gate", "plunger", "magnet", "spinner"] or e.type == "spinner":
		_color(e.get("color", "rail" if e.type == "wall" else "accent"), set_value.bind("color"))
	if e.type != "plunger":
		_button("Duplica  (Ctrl+D)", model.duplicate_selected)
		_button("Copia speculare  (M)", model.mirror_selected)
		_button("Elimina  (Canc)", model.delete_selected)


func _ramp(e: Dictionary) -> void:
	var id: String = e.id
	_number("Larghezza", e.get("width", 0.5), 0.3, 1.2, 0.02, func(v: float) -> void: model.set_value(id, "width", v))
	_number("Imbocco", e.get("mouth", e.get("width", 0.5)), 0.3, 1.8, 0.02, func(v: float) -> void: model.set_value(id, "mouth", v))
	_note("Quota dei punti (0 = piano). Sopra 0,36 la pallina ci passa sotto.")
	for i in e.path.size():
		var name := "▶ Punto %d" % (i + 1) if i == overlay.ramp_point else "Punto %d" % (i + 1)
		_number(name, e.path[i][1], 0.0, 0.85, 0.02, func(v: float) -> void: model.set_ramp_height(id, i, v))
	_button("Allunga di un punto", func() -> void: model.add_ramp_point(id))
	_button("Togli il punto scelto (o l'ultimo)", func() -> void: model.remove_ramp_point(id, overlay.ramp_point))


func _shape() -> void:
	_title("Forma del tavolo")
	var rect := TableInfo.rect(model.table)
	_number("Larghezza", rect.size.x, 4.0, 12.0, 0.1, func(v: float) -> void: model.resize_table(v, rect.size.y))
	_number("Lunghezza", rect.size.y, 7.0, 20.0, 0.1, func(v: float) -> void: model.resize_table(rect.size.x, v))
	_check("Modifica simmetrica", overlay.symmetry, func(v: bool) -> void: overlay.symmetry = v)
	var i := overlay.vertex
	if i >= 0 and i < model.table.outline.size():
		_title("Punto %d" % (i + 1))
		var curved: bool = model.table.outline[i].size() > 2 and model.table.outline[i][2]
		_button("Rendi spigolo" if curved else "Rendi curvo  (C)", func() -> void: model.toggle_curve(i))
		_button("Elimina punto  (Canc)", func() -> void:
			overlay.vertex = -1
			model.remove_vertex(i))
	_note("Trascina i punti bianchi. Clicca un «+» per aggiungerne uno. I punti verdi sono curvi.")
	_note("Dopo aver cambiato forma controlla che corsia di lancio, guide e pezzi siano ancora al posto giusto.")


func _table_value(key: String, value: Variant) -> void:
	model.table[key] = value
	model.commit()


# --- mattoni dell'interfaccia ---

func _title(text: String) -> void:
	var l := Hud.text(20, Color(1.0, 0.8, 0.3))
	l.text = text
	add_child(l)


func _note(text: String) -> void:
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", 13)
	l.modulate = Color(0.75, 0.82, 1.0)
	add_child(l)


func _row(name: String, control: Control) -> void:
	var row := HBoxContainer.new()
	var l := Label.new()
	l.text = name
	l.size_flags_horizontal = SIZE_EXPAND_FILL
	l.clip_text = true
	row.add_child(l)
	control.custom_minimum_size.x = 158
	row.add_child(control)
	add_child(row)


func _number(name: String, value: float, low: float, high: float, step: float, apply: Callable, free_step := false) -> void:
	var box := SpinBox.new()
	box.min_value = low
	box.max_value = high
	box.step = 0.001 if free_step else step
	box.custom_arrow_step = step
	box.value = value
	box.value_changed.connect(func(v: float) -> void: apply.call(v))
	_row(name, box)


func _text(name: String, value: String, apply: Callable, length := 60) -> void:
	var line := LineEdit.new()
	line.text = value
	line.max_length = length
	# conferma con Invio o uscendo dal campo
	var done := func() -> void:
		if line.text != value:
			value = line.text
			apply.call(line.text)
	line.text_submitted.connect(func(_t: String) -> void: done.call())
	line.focus_exited.connect(done)
	_row(name, line)


func _check(name: String, value: bool, apply: Callable) -> void:
	var box := CheckBox.new()
	box.button_pressed = value
	box.toggled.connect(func(v: bool) -> void: apply.call(v))
	_row(name, box)


func _options(name: String, value: String, options: Array, apply: Callable) -> void:
	var menu := OptionButton.new()
	for i in options.size():
		menu.add_item(options[i][1], i)
		if options[i][0] == value:
			menu.select(i)
	menu.item_selected.connect(func(i: int) -> void: apply.call(options[i][0]))
	menu.fit_to_longest_item = false
	menu.clip_text = true
	_row(name, menu)


func _color(value: String, apply: Callable) -> void:
	var custom := value.begins_with("#")
	_options("Colore", "custom" if custom else value, COLORS, func(key: String) -> void:
		apply.call("#" + TableTheme.of(model.table).color(value).to_html(false) if key == "custom" else key))
	if custom:
		var picker := ColorPickerButton.new()
		picker.color = Color.from_string(value, Color.WHITE)
		picker.edit_alpha = false
		picker.popup_closed.connect(func() -> void: apply.call("#" + picker.color.to_html(false)))
		_row("Tinta", picker)


## Campione di colore: la modifica vale alla chiusura del selettore.
func _swatch(name: String, value: Color, apply: Callable) -> void:
	var picker := ColorPickerButton.new()
	picker.color = value
	picker.edit_alpha = false
	picker.custom_minimum_size.y = 28
	picker.popup_closed.connect(func() -> void:
		if not picker.color.is_equal_approx(value):
			apply.call(picker.color))
	_row(name, picker)


func _button(text: String, action: Callable) -> void:
	var b := Button.new()
	b.text = text
	b.clip_text = true
	b.pressed.connect(func() -> void: action.call())
	add_child(b)

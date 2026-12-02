class_name EditorProperties
extends VBoxContainer
## Pannello delle proprietà: campi generati in base a ciò che è selezionato, a gruppi pieghevoli.

## l'utente vuole scegliere un'immagine per "playfield" o "backbox"
signal image_wanted(slot: String)

const COLORS := [["primary", "Principale"], ["secondary", "Secondario"], ["accent", "Accento"], ["rail", "Metallo"],
	["ink", "Scuro"], ["custom", "Personalizzato"]]

var model: EditorModel
var overlay: EditorOverlay
## dove finiscono i campi: il pannello o l'ultimo gruppo aperto con `_group`
var _into: Control
## gruppi aperti o chiusi dall'utente: la scelta resta tra una ricostruzione e l'altra
var _folded := {}


func _init() -> void:
	_into = self


func rebuild() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	_into = self
	if model == null:
		return
	match overlay.tab:
		"forma":
			_shape()
			return
		"aspetto":
			# con un pezzo scelto (scritte, emblemi…) si modificano i suoi campi
			if model.selection.is_empty():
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
		_note("Allinea e distribuisci dal menu Modifica.")
	else:
		_element(list[0])


func _element(e: Dictionary) -> void:
	var id: String = e.id
	_title("%s  %s" % [ElementOps.NAMES[e.type], Schematic.tag(model.table, e)])
	# `bind(chiave)` passa la chiave dopo il valore che il controllo invia
	var set_value := func(value: Variant, key: String) -> void: model.set_value(id, key, value)
	var fields := PartFields.of(e.type)
	for group: String in PartFields.GROUPS:
		var mine := fields.filter(func(f: Dictionary) -> bool: return f.group == group)
		if mine.is_empty():
			continue
		_group(group)
		for f: Dictionary in mine:
			var current: Variant = PartFields.value(e, f.key)
			if f.get("rest", false):
				_rest_angle(e, f)
			elif f.get("missions", false):
				var options := [["", "Decorativa"]]
				for m: Dictionary in model.table.get("missions", []):
					options.append([m.id, "Missione: %s" % m.get("name", m.id)])
				options.append(["finale", "Finale"])
				_options(f.name, str(current), options, set_value.bind(f.key))
			elif f.get("targets", false):
				_options(f.name, str(current), _passage_targets(e), set_value.bind(f.key))
			elif f.has("options"):
				_options(f.name, str(current), f.options, set_value.bind(f.key))
			elif f.get("bool", false):
				_check(f.name, bool(current), set_value.bind(f.key))
			elif f.get("text", false):
				_text(f.name, str(current), set_value.bind(f.key))
			elif f.get("color", false):
				_color(str(current), set_value.bind(f.key))
			else:
				_number(f.name, float(current), f.min, f.max, f.step, set_value.bind(f.key), f.unit)
	_into = self
	match e.type:
		"kicker", "kickback":
			_note("Direzione: 0° = verso destra, 90° = verso il giocatore, -90° = verso l'alto.")
		"gate":
			_note("Lascia passare la pallina dal basso e la ferma dall'alto: va in cima alla corsia di lancio.")
		"sling":
			_note("Il lato dal primo al terzo punto è l'elastico che calcia.")
		"ramp", "lift":
			_group("Percorso")
			_ramp_points(e)
			_into = self
		"plunger":
			_note("Dove la pallina aspetta il lancio. Ce n'è uno solo.")
	if e.type != "plunger":
		_button("Duplica  (Ctrl+D)", model.duplicate_selected)
		_button("Copia speculare  (M)", model.mirror_selected)
		_button("Elimina  (Canc)", model.delete_selected)


## Dove può portare un passaggio sotterraneo: altre buche, elevatori, rampe e il lanciatore.
func _passage_targets(e: Dictionary) -> Array:
	var out := [["", "Nessuno: la buca espelle"]]
	for other: Dictionary in model.table.elements:
		if other.id != e.id and other.type in ["kicker", "lift", "ramp", "plunger"]:
			out.append([other.id, "%s «%s»" % [ElementOps.NAMES[other.type], other.id]])
	return out


## L'angolo a riposo come lo misura chi monta il flipper: gradi sotto l'orizzontale, per entrambi i lati.
func _rest_angle(e: Dictionary, f: Dictionary) -> void:
	var left: bool = PartFields.value(e, "side") == "left"
	var level := -Flipper.REST_DEG
	var angle: float = PartFields.value(e, "angle")
	# i limiti della rotazione sono simmetrici: valgono per i due lati
	_number(f.name, level - angle if left else angle + level, level + f.min, level + f.max, f.step,
		func(v: float) -> void: model.set_value(e.id, "angle", level - v if left else v - level), "°")


func _ramp_points(e: Dictionary) -> void:
	var id: String = e.id
	_note("Quota dei punti (0 = piano). Sopra %s la pallina ci passa sotto." % Units.text(Ramp.CLEARANCE, "mm"))
	if e.type == "lift":
		_note("La rampa d'uscita parte dalla cima della vite e scende verso il piano.")
	for i in e.path.size():
		var name := "▶ Punto %d" % (i + 1) if i == overlay.ramp_point else "Punto %d" % (i + 1)
		_number(name, e.path[i][1], 0.0, 0.85, 0.02, func(v: float) -> void: model.set_ramp_height(id, i, v), "mm")
	_button("Allunga di un punto", func() -> void: model.add_ramp_point(id))
	_button("Togli il punto scelto (o l'ultimo)", func() -> void: model.remove_ramp_point(id, overlay.ramp_point))


func _shape() -> void:
	_title("Forma del tavolo")
	var rect := TableInfo.rect(model.table)
	_number("Larghezza", rect.size.x, 4.0, 12.0, 0.1, func(v: float) -> void: model.resize_table(v, rect.size.y), "mm")
	_number("Lunghezza", rect.size.y, 7.0, 20.0, 0.1, func(v: float) -> void: model.resize_table(rect.size.x, v), "mm")
	_number("Altezza del vetro", model.table.get("glass", TableBuilder.GLASS), 0.6, 3.0, 0.01,
		func(v: float) -> void: model.set_path(["glass"], v), "mm")
	_number("Linea di scarico (Z)", TableInfo.drain_z(model.table), rect.position.y, rect.end.y, 0.01,
		func(v: float) -> void: model.set_path(["drain"], v), "mm")
	if model.table.has("drain"):
		_button("Scarico automatico (sotto i flipper)", func() -> void: model.set_path(["drain"], null))
	var slope: float = Modes.for_table(model.table, "classica").gravity_slope
	_number("Inclinazione in Simulazione", slope, Modes.LIMITS.gravity_slope[0], Modes.LIMITS.gravity_slope[1], 0.1,
		func(v: float) -> void: model.set_path(["rules", "classica", "gravity_slope"], v), "°")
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
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 17)
	_into.add_child(l)


## Gruppo pieghevole: i campi che seguono finiscono lì. «Avanzate» parte chiuso; poi resta come l'ha lasciato l'utente.
func _group(name: String) -> void:
	var box := FoldableContainer.new()
	box.title = name
	box.folded = _folded.get(name, name == "Avanzate")
	box.folding_changed.connect(func(folded: bool) -> void: _folded[name] = folded)
	add_child(box)
	_into = VBoxContainer.new()
	box.add_child(_into)


func _note(text: String) -> void:
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", 13)
	l.add_theme_color_override("font_color", Style.MUTED)
	_into.add_child(l)


func _row(name: String, control: Control) -> void:
	var row := HBoxContainer.new()
	var l := Label.new()
	l.text = name
	l.size_flags_horizontal = SIZE_EXPAND_FILL
	l.clip_text = true
	row.add_child(l)
	control.custom_minimum_size.x = 132
	row.add_child(control)
	_into.add_child(row)


## Campo numerico: valori in unità del tavolo, mostrati in `unit` con la virgola.
func _number(name: String, value: float, low: float, high: float, step: float, apply: Callable, unit := "") -> void:
	var field := NumberField.new(Units.show(value, unit), Units.show(low, unit), Units.show(high, unit), Units.show(step, unit), unit)
	field.changed.connect(func(shown: float) -> void: apply.call(Units.store(shown, unit)))
	_row(name, field)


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
	_into.add_child(b)

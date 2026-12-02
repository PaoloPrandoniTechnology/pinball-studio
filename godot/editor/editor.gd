class_name TableEditor
extends Node
## L'editor: collega modello, libreria, disegno 2D, anteprima 3D e pannelli, con sette passi guidati. Salva da solo a
## ogni modifica.

signal exit_requested
signal play_requested(table: Dictionary)

var model := EditorModel.new()
## anteprima 3D (tasto V); si modifica sul disegno tecnico `plan`
var view := EditorView.new()
var plan := PlanView.new()
var overlay := EditorOverlay.new()
var library: TableLibrary
var stage: Stage
var active := true
## vero dopo il primo salvataggio: prima, un tavolo incluso aperto è solo una copia in memoria
var saved := false
## passo guidato in corso (da 1, vedi `EditorSteps`)
var step := 3

var _layer := CanvasLayer.new()
var _properties := EditorProperties.new()
var _status: Label
var _palette: VBoxContainer
var _steps: Array[Button] = []
var _guide: Label
var _step_checks: VBoxContainer
var _grid: CheckButton
var _undo: Button
var _redo: Button
var _view_button: Button
var _measure_button: Button
var _play: Button
var _backdrop := ColorRect.new()
## l'anteprima 3D è indietro rispetto al tavolo: si ricostruisce quando la si guarda
var _dirty_3d := true
var _help: Label
var _dialog: FileDialog = null
var _library_panel: Control = null
var _refresh_queued := false


func setup(p_library: TableLibrary, table: Dictionary, p_stage: Stage) -> void:
	library = p_library
	stage = p_stage
	view.top = false
	add_child(view)
	add_child(_layer)
	_build_interface()
	model.changed.connect(_on_changed)
	overlay.picked.connect(_queue_refresh)
	overlay.message.connect(_say)
	open(table)
	_show_view()


## Apre un tavolo; quelli inclusi nel gioco si aprono come copia.
func open(table: Dictionary) -> void:
	var builtin := library.is_builtin(table.id)
	model.open(library.copy_of(table) if builtin else table)
	saved = not builtin and FileAccess.file_exists(library.path_of(model.table.id))
	overlay.cancel()
	overlay.vertex = -1
	overlay.ramp_point = -1
	_rebuild()
	view.frame(model.table)
	plan.frame(model.table)
	_queue_refresh()
	_say("Tavolo incluso: le modifiche vanno in una copia." if builtin else "Aperto «%s»." % model.table.name)


## Il disegno si aggiorna sempre; l'anteprima 3D solo se la si sta guardando.
func _rebuild() -> void:
	plan.rebuild(model.table)
	_dirty_3d = true
	if active and overlay.view == view:
		view.rebuild(model.table)
		_dirty_3d = false
	var theme := TableTheme.of(model.table)
	stage.apply_theme(theme)
	stage.frame(TableInfo.rect(model.table))


func _on_changed() -> void:
	saved = library.save(model.table) or saved
	_say("Salvato." if library.warning == "" else library.warning, library.warning != "")
	_rebuild()
	_queue_refresh()


## I pannelli si ricostruiscono a fine fotogramma: mai mentre un loro comando è in esecuzione.
func _queue_refresh() -> void:
	if not _refresh_queued:
		_refresh_queued = true
		_refresh.call_deferred()


func _refresh() -> void:
	_refresh_queued = false
	if not is_inside_tree():
		return
	_properties.rebuild()
	_undo.disabled = not model.can_undo()
	_redo.disabled = not model.can_redo()
	_view_button.text = "Vista: disegno 2D" if overlay.view == plan else "Vista: 3D"
	_measure_button.button_pressed = overlay.measuring
	_grid.set_pressed_no_signal(overlay.snap)
	_help.visible = overlay.tab in ["pezzi", "aspetto"]
	var report := Validator.check(model.table)
	_play.disabled = not report.errors.is_empty()
	for i in _steps.size():
		var state := EditorSteps.status(report.items, i + 1)
		_steps[i].text = "%s   %d  %s" % [EditorSteps.MARK[state], i + 1, EditorSteps.STEPS[i].name]
		_steps[i].button_pressed = step == i + 1
		_steps[i].add_theme_color_override("font_color", {"ok": Style.TEXT, "warn": Style.WARN, "error": Style.ERROR}[state])
	_fill_step(report)


## Colonna del passo scelto: testo guida, pezzi da posare e controlli che lo riguardano.
func _fill_step(report: Dictionary) -> void:
	var info: Dictionary = EditorSteps.STEPS[step - 1]
	var guide: String = info.guide
	if step == 4:
		var real: int = model.table.elements.filter(func(e: Dictionary) -> bool: return e.type == "lamp" and e.get("style", "") in ["bulb", "flasher"]).size()
		guide += "\nLuci vere (lampadine e flasher): %d. Se ne accendono al massimo %d in Alta e %d in Media; in Bassa e Minima restano solo luminose." % [real, Stage.LIGHTS.alta, Stage.LIGHTS.media]
	_guide.text = guide
	for box: Control in [_palette, _step_checks]:
		for child in box.get_children():
			box.remove_child(child)
			child.queue_free()
	for type: String in info.types:
		_button(_palette, "+  " + ElementOps.NAMES[type], func() -> void:
			overlay.placing = type
			_say("Clicca sul tavolo per posare: %s (Maiusc per posarne diversi, tasto destro annulla)." % ElementOps.NAMES[type]))
	if step == EditorSteps.STEPS.size():
		_button(_palette, "▶  Prova il tavolo  (P)", play)
		_button(_palette, "Esporta il flipper…", ask_export)
		_button(_palette, "Disegno e distinta (SVG, DXF, CSV)…", ask_drawings)
	# la colonna ha una larghezza fissa: i testi lunghi si tagliano invece di allargarla
	for b: Button in _palette.get_children():
		b.clip_text = true
	var shown: Array = report.items.filter(func(item: Dictionary) -> bool: return item.step == step or step == EditorSteps.STEPS.size())
	if shown.is_empty():
		var ok := Label.new()
		ok.text = "Nessun problema in questo passo."
		ok.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		ok.add_theme_color_override("font_color", Style.MUTED)
		_step_checks.add_child(ok)
	for item: Dictionary in shown.slice(0, 12):
		var line := Button.new()
		var color := Style.ERROR if item.level == "error" else Style.WARN
		line.text = ("✖ " if item.level == "error" else "! ") + item.text
		line.flat = true
		line.alignment = HORIZONTAL_ALIGNMENT_LEFT
		line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		line.focus_mode = Control.FOCUS_NONE
		line.add_theme_color_override("font_color", color)
		line.add_theme_color_override("font_disabled_color", color)
		line.disabled = item.id == ""
		line.tooltip_text = "Clicca per selezionare il pezzo." if item.id != "" else ""
		line.pressed.connect(show_element.bind(item.id))
		_step_checks.add_child(line)


func _say(text: String, error := false) -> void:
	_status.text = text
	_status.modulate = Style.ERROR if error else Color.WHITE


func play() -> void:
	overlay.cancel()
	model.commit()
	var report := Validator.check(model.table)
	if not report.errors.is_empty():
		_say("Non si può provare: " + report.errors[0], true)
		return
	play_requested.emit(model.table.duplicate(true))


## Nasconde l'editor mentre si prova il tavolo, e lo ripristina.
func set_active(value: bool) -> void:
	active = value
	_layer.visible = value
	overlay.visible = value
	if not value:
		stage.plain_background(false)
		_show_view()
		return
	view.camera.current = true
	_rebuild()
	_show_view()
	_queue_refresh()
	_say("Tornato in modifica.")


func close() -> void:
	overlay.cancel()
	model.commit()
	stage.plain_background(false)
	exit_requested.emit()


func choose_tab(tab: String) -> void:
	overlay.cancel()
	overlay.tab = tab
	# il passo resta se usa questa scheda, altrimenti si va al primo che la usa
	if EditorSteps.STEPS[step - 1].tab != tab:
		for i in EditorSteps.STEPS.size():
			if EditorSteps.STEPS[i].tab == tab:
				step = i + 1
				break
	if tab in ["forma", "gioco"]:
		model.selection.clear()
	_queue_refresh()


func choose_step(n: int) -> void:
	step = n
	choose_tab(EditorSteps.STEPS[n - 1].tab)


## Seleziona il pezzo indicato da un controllo e lo porta al centro del disegno.
func show_element(id: String) -> void:
	var e := model.element(id)
	if e.is_empty():
		return
	if not overlay.tab in ["pezzi", "aspetto"]:
		choose_step(EditorSteps.step_of(e.type))
	model.selection.assign([id])
	plan.centre = ElementOps.anchor(e)
	overlay.picked.emit()


## Passa dal disegno 2D all'anteprima 3D e viceversa.
func toggle_view() -> void:
	overlay.view = view if overlay.view == plan else plan
	_show_view()
	_queue_refresh()


func _show_view() -> void:
	var flat: bool = overlay.view == plan
	if active and not flat and _dirty_3d:
		view.rebuild(model.table)
		_dirty_3d = false
	plan.visible = flat
	_backdrop.visible = flat
	view.visible = active and not flat
	# nel disegno 2D il 3D non si disegna affatto
	get_viewport().disable_3d = active and flat


func _exit_tree() -> void:
	get_viewport().disable_3d = false


func toggle_grid() -> void:
	overlay.snap = not overlay.snap
	_say("Griglia attiva." if overlay.snap else "Griglia disattivata.")
	_queue_refresh()


func _align(how: String) -> void:
	if model.selection.size() < 2:
		_say("Per allineare seleziona almeno due pezzi (Maiusc+clic o riquadro).", true)
	model.align_selected(how)


func _distribute(axis: String) -> void:
	if model.selection.size() < 3:
		_say("Per distribuire seleziona almeno tre pezzi (Maiusc+clic o riquadro).", true)
	model.distribute_selected(axis)


## File → Nuovo: un tavolo vuoto già giocabile, dal primo passo.
func new_table() -> void:
	var table := library.blank()
	library.save(table)
	hide_library()
	open(table)
	choose_step(1)


func toggle_measure() -> void:
	var on := not overlay.measuring
	overlay.cancel()
	overlay.measuring = on
	_say("Misura: trascina tra due punti; Esc per finire." if on else "Misura chiusa.")
	_queue_refresh()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		model.commit()


func _unhandled_key_input(event: InputEvent) -> void:
	if not active or not event.is_pressed() or _library_panel != null:
		return
	var key := event as InputEventKey
	var fine := key.shift_pressed
	if key.ctrl_pressed or key.meta_pressed:
		match key.keycode:
			KEY_Z:
				if fine:
					model.redo()
				else:
					model.undo()
			KEY_Y:
				model.redo()
			KEY_D:
				model.duplicate_selected()
			KEY_S:
				_say("Salvato." if library.save(model.table) else library.warning, library.warning != "")
				saved = saved or library.warning == ""
			_:
				return
	else:
		var nudge := 0.01 if fine else 0.05
		match key.keycode:
			KEY_DELETE, KEY_BACKSPACE:
				if overlay.tab == "forma" and overlay.vertex >= 0:
					var gone := overlay.vertex
					overlay.vertex = -1
					model.remove_vertex(gone)
				else:
					model.delete_selected()
			KEY_LEFT:
				model.move_selected(Vector2(-nudge, 0))
			KEY_RIGHT:
				model.move_selected(Vector2(nudge, 0))
			KEY_UP:
				model.move_selected(Vector2(0, -nudge))
			KEY_DOWN:
				model.move_selected(Vector2(0, nudge))
			KEY_Q:
				model.rotate_selected(1.0 if fine else 15.0)
			KEY_E:
				model.rotate_selected(-1.0 if fine else -15.0)
			KEY_PLUS, KEY_KP_ADD, KEY_EQUAL:
				model.scale_selected(1.1)
			KEY_MINUS, KEY_KP_SUBTRACT:
				model.scale_selected(1.0 / 1.1)
			KEY_M:
				model.mirror_selected()
			KEY_C:
				model.toggle_curve(overlay.vertex)
			KEY_G:
				toggle_grid()
			KEY_V:
				toggle_view()
			KEY_R:
				toggle_measure()
			KEY_F:
				overlay.view.frame(model.table)
			KEY_P, KEY_F5:
				play()
			KEY_ESCAPE:
				overlay.cancel()
				model.selection.clear()
				_queue_refresh()
			_:
				return
	get_viewport().set_input_as_handled()


# --- interfaccia ---

func _button(parent: Control, text: String, action: Callable, tip := "") -> Button:
	var b := Button.new()
	b.text = text
	b.tooltip_text = tip
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(func() -> void: action.call())
	parent.add_child(b)
	return b


func _panel(root: Control, preset: Control.LayoutPreset) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", Style.panel())
	root.add_child(panel)
	panel.set_anchors_preset(preset)
	return panel


func _build_interface() -> void:
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = Style.theme()
	_layer.add_child(root)
	# fondo pieno attorno al disegno 2D
	_backdrop.color = Style.BG
	_backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_backdrop)
	_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	plan.model = model
	root.add_child(plan)
	plan.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	plan.offset_left = 238
	plan.offset_top = 66
	plan.offset_right = -344
	plan.offset_bottom = -8
	overlay.model = model
	overlay.view = plan
	overlay.focus_mode = Control.FOCUS_CLICK
	root.add_child(overlay)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var top := _panel(root, Control.PRESET_TOP_WIDE)
	top.offset_left = 0
	top.offset_right = 0
	top.offset_top = 0
	top.offset_bottom = 58
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 8)
	top.add_child(bar)
	_button(bar, "◀ Menu", close)
	var menus := MenuBar.new()
	menus.prefer_global_menu = false
	menus.focus_mode = Control.FOCUS_NONE
	bar.add_child(menus)
	_menu(menus, "File", [["Nuovo flipper", new_table], ["Libreria…", show_library], ["Importa un file…", ask_import],
		["Esporta il flipper…", ask_export], ["Esporta disegno e distinta (SVG, DXF, CSV)…", ask_drawings], [],
		["Torna al menu", close]])
	_menu(menus, "Modifica", [["Annulla  (Ctrl+Z)", model.undo], ["Ripeti  (Ctrl+Y)", model.redo], [],
		["Duplica  (Ctrl+D)", model.duplicate_selected], ["Copia speculare  (M)", model.mirror_selected],
		["Elimina  (Canc)", model.delete_selected], [],
		["Allinea a sinistra", _align.bind("left")], ["Allinea a destra", _align.bind("right")],
		["Allinea in alto", _align.bind("top")], ["Allinea in basso", _align.bind("bottom")],
		["Allinea al centro in X", _align.bind("hcenter")], ["Allinea al centro in Z", _align.bind("vcenter")], [],
		["Distribuisci in orizzontale", _distribute.bind("x")], ["Distribuisci in verticale", _distribute.bind("z")]])
	_menu(menus, "Vista", [["Disegno 2D o anteprima 3D  (V)", toggle_view],
		["Adatta alla finestra  (F)", func() -> void: overlay.view.frame(model.table)], ["Griglia sì o no  (G)", toggle_grid]])
	_menu(menus, "Strumenti", [["Misura  (R)", toggle_measure],
		["Controlla il tavolo", choose_step.bind(EditorSteps.STEPS.size())]])
	_undo = _button(bar, "↶ Annulla", model.undo, "Ctrl+Z")
	_redo = _button(bar, "↷ Ripeti", model.redo, "Ctrl+Y")
	_view_button = _button(bar, "", toggle_view, "V: disegno tecnico 2D o anteprima 3D")
	_measure_button = _button(bar, "Misura", toggle_measure, "R: distanza tra due punti, in mm")
	_measure_button.toggle_mode = true
	_grid = CheckButton.new()
	_grid.text = "Griglia"
	_grid.button_pressed = true
	_grid.focus_mode = Control.FOCUS_NONE
	_grid.toggled.connect(func(v: bool) -> void: overlay.snap = v)
	bar.add_child(_grid)
	_status = Label.new()
	_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	bar.add_child(_status)
	_play = _button(bar, "▶  Prova", play, "P o F5; Esc torna qui")

	var left := _panel(root, Control.PRESET_LEFT_WIDE)
	left.offset_left = 8
	left.offset_top = 66
	left.offset_right = 230
	left.offset_bottom = -8
	var column := VBoxContainer.new()
	left.add_child(column)
	for i in EditorSteps.STEPS.size():
		var b := _button(column, "", choose_step.bind(i + 1))
		b.toggle_mode = true
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.clip_text = true
		_steps.append(b)
	column.add_child(HSeparator.new())
	_guide = Label.new()
	_guide.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_guide.add_theme_font_size_override("font_size", 13)
	_guide.add_theme_color_override("font_color", Style.MUTED)
	column.add_child(_guide)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(scroll)
	var inner := VBoxContainer.new()
	inner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(inner)
	_palette = VBoxContainer.new()
	inner.add_child(_palette)
	inner.add_child(HSeparator.new())
	_step_checks = VBoxContainer.new()
	inner.add_child(_step_checks)
	var help := Label.new()
	help.text = "Rotella: zoom · tasto destro: sposta\nQ / E ruota · + / − dimensione\nFrecce spostano · M specchia\nCtrl+D duplica · Canc elimina\nMaiusc+clic: più pezzi\nR misura · V anteprima 3D"
	help.add_theme_font_size_override("font_size", 12)
	help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	help.add_theme_color_override("font_color", Style.MUTED)
	column.add_child(help)
	_help = help

	var right := _panel(root, Control.PRESET_RIGHT_WIDE)
	right.offset_left = -336
	right.offset_right = -8
	right.offset_top = 66
	right.offset_bottom = -8
	var side := VBoxContainer.new()
	right.add_child(side)
	var props := ScrollContainer.new()
	props.size_flags_vertical = Control.SIZE_EXPAND_FILL
	props.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	side.add_child(props)
	_properties.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_properties.custom_minimum_size.x = 296
	_properties.model = model
	_properties.overlay = overlay
	_properties.image_wanted.connect(choose_image)
	props.add_child(_properties)


## Menu della barra in alto: voci [testo, azione]; [] è un separatore.
func _menu(menus: MenuBar, title: String, entries: Array) -> void:
	var popup := PopupMenu.new()
	popup.name = title
	for entry: Array in entries:
		if entry.is_empty():
			popup.add_separator()
		else:
			popup.add_item(entry[0])
	popup.index_pressed.connect(func(i: int) -> void: entries[i][1].call())
	menus.add_child(popup)


func ask_import() -> void:
	_ask_file(FileDialog.FILE_MODE_OPEN_FILE, "Importa un flipper", ["*.flipper, *.json ; Flipper"], "", import_table)


func ask_export() -> void:
	model.commit()
	var file_name := "%s.%s" % [str(model.table.name).validate_filename(), TableLibrary.EXTENSION]
	_ask_file(FileDialog.FILE_MODE_SAVE_FILE, "Esporta il flipper", ["*.flipper ; Flipper"], file_name, func(path: String) -> void:
		var done := library.export_to(model.table, path)
		_say("Esportato in %s" % path if done else library.warning, not done))


## Disegno 1:1 (SVG e DXF) e distinta dei pezzi (CSV) nella cartella scelta.
func ask_drawings() -> void:
	_ask_file(FileDialog.FILE_MODE_OPEN_DIR, "Cartella per disegno e distinta", [], "", func(folder: String) -> void:
		var written := PlanExport.write(model.table, folder)
		if written.size() < 3:
			_say("Non riesco a scrivere i file in %s." % folder, true)
			return
		var names := Array(written).map(func(path: String) -> String: return path.get_file())
		_say("Salvati in %s: %s. Misure in mm dall'angolo in basso a sinistra." % [folder, ", ".join(names)]))


func show_library() -> void:
	overlay.cancel()
	model.commit()
	hide_library()
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.65)
	shade.theme = Style.theme()
	_layer.add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_library_panel = shade
	var center := CenterContainer.new()
	shade.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", Style.panel())
	panel.custom_minimum_size = Vector2(640, 0)
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	panel.add_child(box)
	var title := Label.new()
	title.add_theme_font_size_override("font_size", 22)
	title.text = "I tuoi flipper"
	box.add_child(title)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size.y = 420
	box.add_child(scroll)
	var rows := VBoxContainer.new()
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(rows)
	for entry: Dictionary in library.list():
		_library_row(rows, entry)
	var actions := HBoxContainer.new()
	box.add_child(actions)
	_button(actions, "+  Nuovo flipper", new_table)
	_button(actions, "Importa un file…", ask_import)
	_button(actions, "Chiudi", hide_library)


func _library_row(rows: VBoxContainer, entry: Dictionary) -> void:
	var row := HBoxContainer.new()
	rows.add_child(row)
	var name := Label.new()
	name.text = entry.name + ("   (incluso)" if entry.builtin else "") + ("   ● aperto" if entry.id == model.table.id else "")
	name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name.clip_text = true
	row.add_child(name)
	if not entry.ok:
		name.modulate = Style.ERROR
		return
	var load_entry := func() -> Dictionary: return TableData.load_file(entry.path).table
	_button(row, "Apri", func() -> void:
		var table: Dictionary = load_entry.call()
		hide_library()
		open(table))
	_button(row, "Duplica", func() -> void:
		var copy := library.copy_of(load_entry.call())
		library.save(copy)
		hide_library()
		open(copy))
	_button(row, "Esporta…", func() -> void:
		var file_name := "%s.%s" % [str(entry.name).validate_filename(), TableLibrary.EXTENSION]
		_ask_file(FileDialog.FILE_MODE_SAVE_FILE, "Esporta il flipper", ["*.flipper ; Flipper"], file_name, func(path: String) -> void:
			var done := library.export_to(load_entry.call(), path)
			hide_library()
			_say("Esportato in %s" % path if done else library.warning, not done)))
	if entry.builtin:
		return
	var remove := _button(row, "Elimina", func() -> void: pass)
	remove.pressed.connect(func() -> void:
		if remove.text != "Confermi?":
			remove.text = "Confermi?"
			return
		library.remove(entry.id)
		var was_open: bool = entry.id == model.table.id
		hide_library()
		if was_open:
			open(library.load_table("ragno"))
		_say("«%s» spostato nel cestino della libreria." % entry.name)
		show_library())


func hide_library() -> void:
	if _library_panel != null:
		_layer.remove_child(_library_panel)
		_library_panel.queue_free()
		_library_panel = null


# --- file dal computer ---

func _ask_file(mode: FileDialog.FileMode, title: String, filters: PackedStringArray, file_name: String, done: Callable) -> void:
	if _dialog != null:
		_dialog.queue_free()
	_dialog = FileDialog.new()
	_dialog.title = title
	_dialog.access = FileDialog.ACCESS_FILESYSTEM
	_dialog.file_mode = mode
	# la finestra di Windows, che l'utente conosce
	_dialog.use_native_dialog = true
	_dialog.filters = filters
	_dialog.current_dir = OS.get_system_dir(OS.SYSTEM_DIR_DOCUMENTS)
	_dialog.current_file = file_name
	_dialog.file_selected.connect(done)
	_dialog.dir_selected.connect(done)
	add_child(_dialog)
	_dialog.popup_centered(Vector2i(800, 560))


func choose_image(slot: String) -> void:
	_ask_file(FileDialog.FILE_MODE_OPEN_FILE, "Scegli un'immagine", ["*.png, *.jpg, *.jpeg ; Immagini"], "", set_image.bind(slot))


func set_image(path: String, slot: String) -> void:
	var result := ImageCodec.import_file(path)
	if not result.ok:
		_say(result.error, true)
		return
	model.set_path(["images", slot], result.data)


func import_table(path: String) -> void:
	var result := library.import_from(path)
	hide_library()
	if not result.ok:
		_say("Importazione fallita: %s" % result.errors[0], true)
		return
	open(result.table)
	_say("Importato «%s»." % result.table.name)

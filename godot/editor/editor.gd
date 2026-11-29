class_name TableEditor
extends Node
## L'editor: collega modello, libreria, vista 3D e pannelli. Salva da solo a ogni modifica.

signal exit_requested
signal play_requested(table: Dictionary)

var model := EditorModel.new()
var view := EditorView.new()
var overlay := EditorOverlay.new()
var library: TableLibrary
var stage: Stage
var active := true
## vero dopo il primo salvataggio: prima, un tavolo incluso aperto è solo una copia in memoria
var saved := false

var _layer := CanvasLayer.new()
var _properties := EditorProperties.new()
var _status: Label
var _checks: Label
var _palette: Control
var _undo: Button
var _redo: Button
var _view_button: Button
var _play: Button
var _tabs := {}
var _help: Label
var _dialog: FileDialog = null
var _library_panel: Control = null
var _refresh_queued := false


func setup(p_library: TableLibrary, table: Dictionary, p_stage: Stage) -> void:
	library = p_library
	stage = p_stage
	add_child(view)
	add_child(_layer)
	_build_interface()
	model.changed.connect(_on_changed)
	overlay.picked.connect(_queue_refresh)
	overlay.message.connect(_say)
	open(table)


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
	_queue_refresh()
	_say("Questo è un tavolo incluso: le modifiche finiscono in una copia." if builtin else "Aperto «%s»." % model.table.name)


func _rebuild() -> void:
	view.rebuild(model.table)
	stage.plain_background(view.top)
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
	_view_button.text = "Vista: dall'alto" if view.top else "Vista: 3D"
	_palette.visible = overlay.tab == "pezzi"
	_help.visible = overlay.tab == "pezzi"
	for tab: String in _tabs:
		_tabs[tab].button_pressed = overlay.tab == tab
	var report := Validator.check(model.table)
	_play.disabled = not report.errors.is_empty()
	var lines := PackedStringArray()
	for text: String in report.errors:
		lines.append("✖ " + text)
	for text: String in report.warnings.slice(0, 6):
		lines.append("! " + text)
	_checks.text = "\n".join(lines) if not lines.is_empty() else "Nessun problema rilevato."
	_checks.modulate = Color(1.0, 0.5, 0.5) if not report.errors.is_empty() else (Color(1.0, 0.85, 0.4) if not lines.is_empty() else Color(0.5, 1.0, 0.65))


func _say(text: String, error := false) -> void:
	_status.text = text
	_status.modulate = Color(1.0, 0.5, 0.5) if error else Color.WHITE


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
	view.visible = value
	overlay.visible = value
	if not value:
		stage.plain_background(false)
	if value:
		view.camera.current = true
		_rebuild()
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
	if tab != "pezzi":
		model.selection.clear()
	_queue_refresh()


func toggle_view() -> void:
	view.set_top(not view.top)
	stage.plain_background(view.top)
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
		var step := 0.01 if fine else 0.05
		match key.keycode:
			KEY_DELETE, KEY_BACKSPACE:
				if overlay.tab == "forma" and overlay.vertex >= 0:
					var gone := overlay.vertex
					overlay.vertex = -1
					model.remove_vertex(gone)
				else:
					model.delete_selected()
			KEY_LEFT:
				model.move_selected(Vector2(-step, 0))
			KEY_RIGHT:
				model.move_selected(Vector2(step, 0))
			KEY_UP:
				model.move_selected(Vector2(0, -step))
			KEY_DOWN:
				model.move_selected(Vector2(0, step))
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
				overlay.snap = not overlay.snap
				_say("Griglia attiva." if overlay.snap else "Griglia disattivata.")
			KEY_V:
				toggle_view()
			KEY_F:
				view.frame(model.table)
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

static func _ui_theme() -> Theme:
	var theme := Theme.new()
	theme.default_font_size = 15
	for state: String in ["normal", "hover", "pressed", "disabled", "focus"]:
		var box := StyleBoxFlat.new()
		box.bg_color = {"normal": Color(0.09, 0.13, 0.28), "hover": Color(0.15, 0.22, 0.45), "pressed": Color(0.1, 0.45, 0.62),
			"disabled": Color(0.07, 0.08, 0.14), "focus": Color(0, 0, 0, 0)}[state]
		box.border_color = Color(1.0, 0.75, 0.25) if state == "focus" else Color(0.22, 0.3, 0.55)
		box.set_border_width_all(2 if state == "focus" else 1)
		box.set_corner_radius_all(6)
		box.set_content_margin_all(6)
		for type: String in ["Button", "OptionButton"]:
			theme.set_stylebox(state, type, box)
	return theme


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
	var style := Hud.panel_style(Color(0.2, 0.35, 0.75))
	style.set_content_margin_all(10)
	panel.add_theme_stylebox_override("panel", style)
	root.add_child(panel)
	panel.set_anchors_preset(preset)
	return panel


func _build_interface() -> void:
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = _ui_theme()
	_layer.add_child(root)
	overlay.model = model
	overlay.view = view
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
	_button(bar, "Libreria…", show_library, "I tuoi tavoli: nuovo, apri, duplica, elimina")
	_undo = _button(bar, "↶ Annulla", model.undo, "Ctrl+Z")
	_redo = _button(bar, "↷ Ripeti", model.redo, "Ctrl+Y")
	_view_button = _button(bar, "", toggle_view, "V")
	_button(bar, "Inquadra", func() -> void: view.frame(model.table), "F")
	var grid := CheckButton.new()
	grid.text = "Griglia"
	grid.button_pressed = true
	grid.focus_mode = Control.FOCUS_NONE
	grid.toggled.connect(func(v: bool) -> void: overlay.snap = v)
	bar.add_child(grid)
	_status = Label.new()
	_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status.clip_text = true
	bar.add_child(_status)
	_play = _button(bar, "  ▶  PROVA  ", play, "P o F5; Esc torna qui")

	var left := _panel(root, Control.PRESET_LEFT_WIDE)
	left.offset_left = 8
	left.offset_top = 66
	left.offset_right = 230
	left.offset_bottom = -8
	var column := VBoxContainer.new()
	left.add_child(column)
	var tabs := GridContainer.new()
	tabs.columns = 2
	column.add_child(tabs)
	for spec: Array in [["pezzi", "Pezzi"], ["forma", "Forma"], ["aspetto", "Aspetto"], ["gioco", "Gioco"]]:
		var b := _button(tabs, spec[1], choose_tab.bind(spec[0]))
		b.toggle_mode = true
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_tabs[spec[0]] = b
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(scroll)
	var palette := VBoxContainer.new()
	palette.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_palette = palette
	scroll.add_child(palette)
	for type: String in ElementOps.NAMES:
		_button(palette, "+  " + ElementOps.NAMES[type], func() -> void:
			overlay.placing = type
			_say("Clicca sul tavolo per posare: %s (Maiusc per posarne diversi, tasto destro annulla)." % ElementOps.NAMES[type]))
	var help := Label.new()
	help.text = "Rotella: zoom\nTasto destro: sposta (3D: ruota)\nQ / E ruota · + / − dimensione\nFrecce spostano · M specchia\nCtrl+D duplica · Canc elimina"
	help.add_theme_font_size_override("font_size", 12)
	help.modulate = Color(0.7, 0.78, 1.0)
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
	side.add_child(HSeparator.new())
	_checks = Label.new()
	_checks.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_checks.add_theme_font_size_override("font_size", 13)
	side.add_child(_checks)


func show_library() -> void:
	overlay.cancel()
	model.commit()
	hide_library()
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.65)
	shade.theme = _ui_theme()
	_layer.add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_library_panel = shade
	var center := CenterContainer.new()
	shade.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", Hud.panel_style(Color(0.2, 0.35, 0.75)))
	panel.custom_minimum_size = Vector2(640, 0)
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	panel.add_child(box)
	var title := Hud.text(30, Color(1.0, 0.8, 0.3))
	title.text = "I TUOI FLIPPER"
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
	_button(actions, "+  Nuovo flipper", func() -> void:
		var table := library.blank()
		library.save(table)
		hide_library()
		open(table))
	_button(actions, "Importa un file…", func() -> void:
		_ask_file(false, "Importa un flipper", ["*.flipper, *.json ; Flipper"], "", import_table))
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
		name.modulate = Color(1.0, 0.5, 0.5)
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
		_ask_file(true, "Esporta il flipper", ["*.flipper ; Flipper"], file_name, func(path: String) -> void:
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

func _ask_file(saving: bool, title: String, filters: PackedStringArray, file_name: String, done: Callable) -> void:
	if _dialog != null:
		_dialog.queue_free()
	_dialog = FileDialog.new()
	_dialog.title = title
	_dialog.access = FileDialog.ACCESS_FILESYSTEM
	_dialog.file_mode = FileDialog.FILE_MODE_SAVE_FILE if saving else FileDialog.FILE_MODE_OPEN_FILE
	# la finestra di Windows, che l'utente conosce
	_dialog.use_native_dialog = true
	_dialog.filters = filters
	_dialog.current_dir = OS.get_system_dir(OS.SYSTEM_DIR_DOCUMENTS)
	_dialog.current_file = file_name
	_dialog.file_selected.connect(done)
	add_child(_dialog)
	_dialog.popup_centered(Vector2i(800, 560))


func choose_image(slot: String) -> void:
	_ask_file(false, "Scegli un'immagine", ["*.png, *.jpg, *.jpeg ; Immagini"], "", set_image.bind(slot))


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

class_name Menu
extends Control
## Menu principale, pausa e fine partita; impostazioni salvate in user://.

signal play_pressed
signal resume_pressed
signal home_pressed
signal settings_changed
signal edit_pressed
signal table_pressed
signal table_chosen(id: String)

const SETTINGS_PATH := "user://settings.cfg"
const QUALITIES := ["alta", "media", "bassa"]
const CAMERAS := ["giocatore", "segui"]

var settings := {"mode": "facile", "quality": "alta", "volume": 0.7, "camera": "giocatore", "bests": {}, "table": "ragno"}
var path := SETTINGS_PATH
var table_name := ""
## vero mentre si prova un tavolo dall'editor
var testing := false
var theme_data: TableTheme
var _title: Label
var _message: Label
var _box: VBoxContainer
var _panel: PanelContainer
var _first: Button


func load_settings() -> void:
	var file := ConfigFile.new()
	if file.load(path) != OK:
		return
	for key in settings:
		var value: Variant = file.get_value("settings", key, settings[key])
		if typeof(value) == typeof(settings[key]):
			settings[key] = value
	if not Modes.ALL.has(settings.mode):
		settings.mode = "facile"
	if not QUALITIES.has(settings.quality):
		settings.quality = "alta"
	if not CAMERAS.has(settings.camera):
		settings.camera = "giocatore"
	settings.volume = clampf(settings.volume, 0.0, 1.0)


func save_settings() -> void:
	var file := ConfigFile.new()
	for key in settings:
		file.set_value("settings", key, settings[key])
	if file.save(path) != OK:
		push_warning("Impostazioni non salvate.")


## Cambia colori e titolo quando si cambia tavolo.
func retheme(p_theme: TableTheme) -> void:
	theme_data = p_theme
	_panel.add_theme_stylebox_override("panel", Hud.panel_style(theme_data.color("primary")))


func setup(p_theme: TableTheme) -> void:
	theme_data = p_theme
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(center)
	_panel = PanelContainer.new()
	_panel.add_theme_stylebox_override("panel", Hud.panel_style(theme_data.color("primary")))
	_panel.custom_minimum_size.x = 480
	center.add_child(_panel)
	_box = VBoxContainer.new()
	_box.add_theme_constant_override("separation", 10)
	_panel.add_child(_box)


func _clear(title: String, message := "") -> void:
	for child in _box.get_children():
		_box.remove_child(child)
		child.queue_free()
	_first = null
	_title = Hud.text(50, theme_data.color("accent"))
	_title.text = title
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_box.add_child(_title)
	_message = Hud.text(18)
	_message.text = message
	_message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_message.visible = message != ""
	_box.add_child(_message)
	show()


func _button(label: String, action: Callable, strong := false) -> Button:
	var b := Button.new()
	b.text = label
	b.add_theme_font_override("font", Scenery.font())
	b.add_theme_font_size_override("font_size", 30 if strong else 21)
	var normal := Hud.panel_style(theme_data.color("primary" if strong else "secondary"))
	normal.set_content_margin_all(8)
	normal.bg_color = theme_data.color("primary").darkened(0.35) if strong else Color(0.05, 0.08, 0.2)
	var hover := normal.duplicate() as StyleBoxFlat
	hover.border_color = theme_data.color("accent")
	hover.bg_color = normal.bg_color.lightened(0.12)
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("pressed", hover)
	b.add_theme_stylebox_override("hover", hover)
	var focus := hover.duplicate() as StyleBoxFlat
	focus.draw_center = false
	focus.set_border_width_all(4)
	b.add_theme_stylebox_override("focus", focus)
	b.pressed.connect(action)
	_box.add_child(b)
	if _first == null:
		_first = b
		_grab_focus.call_deferred(b)
	return b


## Il pulsante può essere già stato sostituito quando arriva la chiamata differita.
func _grab_focus(b: Variant) -> void:
	if is_instance_valid(b) and b.is_inside_tree():
		b.grab_focus()


## Pulsante che scorre tra le opzioni a ogni pressione.
func _cycle(key: String, caption: String, options: Array, names: Array) -> void:
	var b := _button("", func() -> void: pass)
	var refresh := func() -> void: b.text = "%s:  %s" % [caption, names[maxi(0, options.find(settings[key]))]]
	b.pressed.connect(func() -> void:
		settings[key] = options[(options.find(settings[key]) + 1) % options.size()]
		refresh.call()
		save_settings()
		settings_changed.emit())
	refresh.call()


func _options() -> void:
	_cycle("quality", "Grafica", QUALITIES, ["Alta", "Media", "Bassa"])
	_cycle("camera", "Visuale", CAMERAS, ["Dal giocatore", "Segue la pallina"])
	_cycle("volume", "Volume", [0.0, 0.35, 0.7, 1.0], ["Muto", "Basso", "Medio", "Alto"])


func best_of(id: String) -> int:
	var value: Variant = settings.bests.get(id, 0)
	return int(value) if value is int or value is float else 0


func show_main(problem := "") -> void:
	var best := best_of(settings.table)
	_clear(theme_data.title(), problem if problem != "" else ("Record: %s" % Hud.thousands(best) if best > 0 else theme_data.subtitle()))
	_button("▶  GIOCA", func() -> void: play_pressed.emit(), true)
	_button("Tavolo:  %s" % table_name.left(28), func() -> void: table_pressed.emit())
	_button("✎  Crea o modifica flipper", func() -> void: edit_pressed.emit())
	_cycle("mode", "Difficoltà", ["facile", "classica"], ["Facile (consigliata)", "Classica"])
	_options()
	_button("Come si gioca", show_help)
	_button("Esci", func() -> void: get_tree().quit())


## Tutti i tavoli, su due colonne.
func show_tables(entries: Array) -> void:
	_clear("SCEGLI IL FLIPPER")
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(760, 430)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(grid)
	_box.add_child(scroll)
	for entry: Dictionary in entries:
		var best := best_of(entry.id)
		var label := "%s\n%s" % [str(entry.name).left(34), "Record %s" % Hud.thousands(best) if best > 0 else ("Incluso" if entry.builtin else "Creato da te")]
		var b := _button(label, func() -> void: table_chosen.emit(entry.id), entry.id == settings.table)
		b.add_theme_font_size_override("font_size", 18)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.reparent(grid)
		if entry.id == settings.table:
			_grab_focus.call_deferred(b)
	_button("Indietro", func() -> void: show_main())


func show_help() -> void:
	_clear("COME SI GIOCA", "\n".join([
		"Flipper sinistro:  ←  o  Z     (tasto sinistro del mouse, LB)",
		"Flipper destro:  →  o  -     (tasto destro del mouse, RB)",
		"Lancio: tieni premuto Spazio o ↓ e rilascia (tasto centrale, A)",
		"Colpetto al tavolo: X o ↑ (Y). Se esageri va in TILT.",
		"Cambia visuale: C     Pausa: Esc     Ricomincia: R",
		"",
		"Obiettivo: segui le luci che lampeggiano e il suggerimento in basso.",
		"1. Completa le missioni elencate in alto a destra.",
		"2. Poi colpisci il finale: parte il multiball!",
		"Ogni flipper ha le sue missioni.",
	]))
	_button("Indietro", func() -> void: show_main(), true)


func show_pause() -> void:
	_clear("PAUSA")
	_button("▶  RIPRENDI", func() -> void: resume_pressed.emit(), true)
	_options()
	_button("Ricomincia", func() -> void: play_pressed.emit())
	_button("Torna all'editor" if testing else "Menu principale", func() -> void: home_pressed.emit())


func show_game_over(score: int) -> void:
	var record: bool = not testing and score > best_of(settings.table)
	if record:
		settings.bests[settings.table] = score
		save_settings()
	_clear("FINE PARTITA", "%s punti%s" % [Hud.thousands(score), "\nNUOVO RECORD!" if record else ""])
	_button("▶  RIGIOCA", func() -> void: play_pressed.emit(), true)
	_button("Torna all'editor" if testing else "Menu principale", func() -> void: home_pressed.emit())

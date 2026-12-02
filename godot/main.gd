extends Node
## Collega menu, partita, scena, interfaccia, comandi e audio.

const KEYS := {
	"flip_left": [KEY_LEFT, KEY_Z],
	"flip_right": [KEY_RIGHT, KEY_SLASH, KEY_M],
	"plunger": [KEY_SPACE, KEY_DOWN],
	"nudge": [KEY_X, KEY_UP],
	"camera": [KEY_C],
	"pause_game": [KEY_ESCAPE, KEY_P],
	"restart": [KEY_R],
}
const PAD := {
	"flip_left": [JOY_BUTTON_LEFT_SHOULDER], "flip_right": [JOY_BUTTON_RIGHT_SHOULDER], "plunger": [JOY_BUTTON_A],
	"nudge": [JOY_BUTTON_Y], "camera": [JOY_BUTTON_BACK], "pause_game": [JOY_BUTTON_START],
}
const MOUSE := {"flip_left": MOUSE_BUTTON_LEFT, "flip_right": MOUSE_BUTTON_RIGHT, "plunger": MOUSE_BUTTON_MIDDLE}
## eventi che meritano la scritta grande
const BANNERS := ["mission_done", "wizard", "multiball", "save", "drain", "tilt", "warning", "new_ball", "lanes"]
const BANNER_TEXT := {
	"save": "BALL SAVE!", "drain": "PALLINA PERSA", "tilt": "TILT", "warning": "ATTENZIONE!",
	"multiball": "MULTIBALL!", "new_ball": "PALLINA %d", "lanes": "BONUS x%d",
}

var theme: TableTheme
var table: Dictionary
var stage := Stage.new()
var synth := Synth.new()
var hud := Hud.new()
var _layer := CanvasLayer.new()
var menu := Menu.new()
var game: Game = null
var library := TableLibrary.new()
var editor: TableEditor = null
var _args := {}


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	for arg in OS.get_cmdline_user_args():
		var pair := arg.trim_prefix("--").split("=")
		_args[pair[0]] = pair[1] if pair.size() > 1 else "1"
	_setup_input()
	# le schermate di verifica usano impostazioni e libreria a parte, mai i dati veri
	if _args.has("screenshot"):
		menu.path = "user://prova_impostazioni.cfg"
		library = TableLibrary.new("user://prova_schermate")
	else:
		# la versione 1 tiene i suoi dati nella cartella predefinita di Godot
		TableLibrary.copy_from_v1(OS.get_data_dir().path_join("Godot/app_userdata/Pinball Studio"))
	menu.load_settings()
	table = library.load_table(menu.settings.table)
	theme = TableTheme.of(table)
	add_child(stage)
	stage.setup()
	add_child(synth)
	add_child(_layer)
	hud.setup(theme)
	hud.hide()
	_layer.add_child(hud)
	menu.setup(theme)
	# il menu sta sopra l'editor
	var menu_layer := CanvasLayer.new()
	menu_layer.layer = 2
	add_child(menu_layer)
	menu_layer.add_child(menu)
	if _args.has("table"):
		var chosen := TableData.load_file(_args.table)
		if chosen.ok:
			table = chosen.table
		else:
			push_error("Tavolo non valido: %s" % chosen.errors[0])
	if _args.has("quality"):
		menu.settings.quality = _args.quality
	# senza Vulkan (o con Minima scelta) gira il motore OpenGL: il menu lo deve dire
	if Stage.minimal():
		menu.settings.quality = "minima"
	if _args.has("camera"):
		menu.settings.camera = _args.camera
	if _args.has("data"):
		menu.settings.data = true
	menu.play_pressed.connect(start_game)
	menu.resume_pressed.connect(resume)
	menu.home_pressed.connect(home)
	menu.settings_changed.connect(_apply_settings)
	menu.edit_pressed.connect(open_editor)
	menu.table_pressed.connect(show_tables)
	menu.table_chosen.connect(choose_table)
	_apply_settings()
	home()
	if _args.has("screenshot"):
		_capture()


func _setup_input() -> void:
	if InputMap.has_action("flip_left"):
		return
	for action in KEYS:
		InputMap.add_action(action)
		for key in KEYS[action]:
			var e := InputEventKey.new()
			e.physical_keycode = key
			InputMap.action_add_event(action, e)
		for button in PAD.get(action, []):
			var e := InputEventJoypadButton.new()
			e.button_index = button
			e.device = -1
			InputMap.action_add_event(action, e)
		if MOUSE.has(action):
			var e := InputEventMouseButton.new()
			e.button_index = MOUSE[action]
			InputMap.action_add_event(action, e)
	for spec in [["flip_left", JOY_AXIS_TRIGGER_LEFT], ["flip_right", JOY_AXIS_TRIGGER_RIGHT]]:
		var e := InputEventJoypadMotion.new()
		e.axis = spec[1]
		e.axis_value = 1.0
		e.device = -1
		InputMap.action_add_event(spec[0], e)


func _apply_settings() -> void:
	synth.volume = menu.settings.volume
	stage.set_quality(menu.settings.quality)
	stage.camera_mode = menu.settings.camera
	hud.show_data(menu.settings.data)
	synth.play("click")


func _clear_table() -> void:
	if game != null:
		remove_child(game)
		game.queue_free()
		game = null
	for node in get_tree().get_nodes_in_group("scenery"):
		node.get_parent().remove_child(node)
		node.queue_free()


func _new_table() -> void:
	_clear_table()
	stage.camera.current = true
	game = Game.new()
	game.process_mode = PROCESS_MODE_PAUSABLE
	add_child(game)
	game.event.connect(_on_event)
	game.start(table, menu.settings.mode)
	theme = game.theme
	var rect := TableInfo.rect(table)
	stage.apply_theme(theme)
	stage.frame(rect)
	# l'interfaccia di gioco si ricrea con i colori del tavolo, sotto al menu
	hud.queue_free()
	hud = Hud.new()
	hud.setup(theme)
	hud.show_data(menu.settings.data)
	hud.hide()
	_layer.add_child(hud)
	_layer.move_child(hud, 0)
	menu.retheme(theme)
	var scenery := Scenery.build(theme, rect, table.get("images", {}))
	scenery.add_to_group("scenery")
	add_child(scenery)


func start_game() -> void:
	var problems: Array = Validator.check(table).errors
	if not problems.is_empty():
		menu.show_main("Questo tavolo non si può giocare:\n%s\nAprilo con «Crea o modifica»." % problems[0])
		return
	get_tree().paused = false
	_new_table()
	stage.menu_view = false
	menu.hide()
	hud.show()
	hud.update(game)


## Menu principale, con il tavolo fermo sullo sfondo; durante una prova si torna all'editor.
func home() -> void:
	get_tree().paused = false
	if menu.testing:
		back_to_editor()
		return
	_new_table()
	get_tree().paused = true
	stage.menu_view = true
	hud.hide()
	synth.spring(0.0)
	menu.table_name = table.name
	menu.show_main()


func show_tables() -> void:
	menu.show_tables(library.list().filter(func(e: Dictionary) -> bool: return e.ok))


func choose_table(id: String) -> void:
	table = library.load_table(id)
	menu.settings.table = table.id
	menu.save_settings()
	home()


func open_editor() -> void:
	get_tree().paused = false
	_clear_table()
	menu.hide()
	hud.hide()
	stage.menu_view = false
	editor = TableEditor.new()
	editor.process_mode = PROCESS_MODE_ALWAYS
	add_child(editor)
	editor.exit_requested.connect(close_editor)
	editor.play_requested.connect(try_table)
	editor.setup(library, table, stage)


func try_table(edited: Dictionary) -> void:
	table = edited
	editor.set_active(false)
	menu.testing = true
	start_game()


func back_to_editor() -> void:
	get_tree().paused = false
	menu.testing = false
	_clear_table()
	menu.hide()
	hud.hide()
	synth.spring(0.0)
	stage.menu_view = false
	editor.set_active(true)


func close_editor() -> void:
	# un tavolo incluso aperto e non modificato non lascia copie
	if editor.saved:
		table = editor.model.table.duplicate(true)
	else:
		table = library.load_table(menu.settings.table)
	menu.settings.table = table.id
	menu.save_settings()
	remove_child(editor)
	editor.queue_free()
	editor = null
	home()


func pause() -> void:
	if game == null or menu.visible:
		return
	game.set_input(false, false, false)
	game.charge = 0.0
	synth.spring(0.0)
	get_tree().paused = true
	menu.show_pause()


func resume() -> void:
	menu.hide()
	get_tree().paused = false


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and not _args.has("screenshot"):
		for action in KEYS:
			Input.action_release(action)
		pause()


func _unhandled_input(event: InputEvent) -> void:
	if game == null:
		return
	if event.is_action_pressed("pause_game"):
		# durante una prova Esc torna subito alla modifica
		if menu.testing and not menu.visible:
			back_to_editor()
		elif not menu.visible:
			pause()
		elif not stage.menu_view and not game.rules.over:
			resume()
	elif menu.visible:
		return
	elif event.is_action_pressed("nudge"):
		game.nudge()
	elif event.is_action_pressed("restart"):
		start_game()
	elif event.is_action_pressed("camera"):
		menu.settings.camera = "segui" if menu.settings.camera == "giocatore" else "giocatore"
		stage.camera_mode = menu.settings.camera
		menu.save_settings()


func _process(delta: float) -> void:
	if game == null:
		return
	var real := delta / maxf(0.01, Engine.time_scale)
	if not menu.visible and not _args.has("screenshot"):
		game.set_input(Input.is_action_pressed("flip_left"), Input.is_action_pressed("flip_right"), Input.is_action_pressed("plunger"))
	if not get_tree().paused:
		synth.spring(game.charge)
		hud.update(game)
		var speed := 0.0
		for ball in game.balls:
			speed = maxf(speed, ball.linear_velocity.length())
		hud.ball_speed(speed)
	stage.update(real, game.balls)


func _on_event(name: String, value: int, at: Vector3) -> void:
	var pitch := 1.0
	if name == "combo":
		pitch = pow(2.0, (value - 2) / 6.0)
	elif name == "flipper" or name == "spinner":
		pitch = randf_range(0.94, 1.06)
	synth.play(name, pitch)
	stage.react(name, at)
	hud.last_event(name)
	if BANNERS.has(name):
		var message: String = BANNER_TEXT.get(name, theme.text(name))
		if message.contains("%d"):
			message = message % value
		hud.banner(message, Style.ERROR if name in ["drain", "tilt"] else Style.TEXT)
	elif name in ["ramp", "bank", "magnet"]:
		stage.popup(theme.text(name), at)
	elif name == "combo":
		var safe := TableInfo.rescue(table)
		stage.popup("Combo x%d" % value, Vector3(safe.x, 0.4, safe.y + 1.8))
	if name == "game_over":
		game.set_input(false, false, false)
		menu.show_game_over(value)


## Modalità di verifica: gioca da sola e salva una o più schermate.
## --screenshot=cartella  --shots=secondi,secondi  --menu  --mode=facile
func _capture() -> void:
	var folder: String = _args.screenshot
	DirAccess.make_dir_recursive_absolute(folder)
	if _args.has("menu"):
		# attesa iniziale: i primi fotogrammi sono vuoti mentre si compilano gli shader
		await get_tree().create_timer(5.0, true, false, true).timeout
		_save(folder.path_join("menu.png"))
		show_tables()
		await get_tree().create_timer(0.8, true, false, true).timeout
		_save(folder.path_join("scelta.png"))
		menu.show_help()
		await get_tree().create_timer(0.5, true, false, true).timeout
		_save(folder.path_join("aiuto.png"))
		menu.show_main()
	if _args.has("mode"):
		menu.settings.mode = _args.mode
	if _args.has("editor"):
		await _capture_editor(folder)
		return
	start_game()
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	var times: PackedStringArray = str(_args.get("shots", "1,6,12")).split(",")
	var start := Time.get_ticks_msec()
	var hold := [0, 0]
	var frames := 0
	var since := Time.get_ticks_msec()
	for t in times:
		while Time.get_ticks_msec() - start < float(t) * 1000.0:
			await get_tree().process_frame
			frames += 1
			var now := Time.get_ticks_msec()
			var plunger := game.waiting_ball() != null and game.charge < 0.7
			for side in 2:
				var flipper := game.flippers[side]
				for ball in game.balls:
					var local := flipper.transform.affine_inverse() * ball.position
					if now > hold[side] + 200 and local.x > 0.15 and local.x < flipper.length + 0.05 and absf(local.z) < 0.34:
						hold[side] = now + 160
			game.set_input(hold[0] > now, hold[1] > now, plunger)
		_save(folder.path_join("play_%s.png" % t))
		print("t=%s fps=%d disegni=%d gpu=%.1fms" % [t, Engine.get_frames_per_second(),
			Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
			RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid())])
	if _args.has("extra"):
		pause()
		await get_tree().create_timer(0.8, true, false, true).timeout
		_save(folder.path_join("pausa.png"))
		menu.show_game_over(game.rules.score)
		await get_tree().create_timer(0.5, true, false, true).timeout
		_save(folder.path_join("fine.png"))
	print("fps medi: %.0f  punti: %d  palline: %d" % [frames * 1000.0 / (Time.get_ticks_msec() - since), game.rules.score, game.balls.size()])
	get_tree().quit()


func _save(file: String) -> void:
	get_viewport().get_texture().get_image().save_png(file)


## Schermate dell'editor, in una libreria di prova: --editor=pezzi,rampa,forma,controlli,gioco,aspetto,vista,libreria,nuovo,esempio
func _capture_editor(folder: String) -> void:
	open_editor()
	# i primi fotogrammi possono essere vuoti mentre si compilano gli shader
	await get_tree().create_timer(2.0, true, false, true).timeout
	for step: String in str(_args.editor).split(","):
		match step:
			"rampa":
				editor.model.selection.assign([TableInfo.of_type(editor.model.table, "ramp")[0].id])
				editor.overlay.picked.emit()
			"forma":
				editor.choose_tab("forma")
				editor.overlay.vertex = 3
			"aspetto", "gioco":
				editor.choose_tab(step)
			"controlli":
				editor.choose_step(EditorSteps.STEPS.size())
			"vista":
				editor.choose_tab("pezzi")
				editor.toggle_view()
			"libreria":
				editor.show_library()
			"nuovo":
				editor.hide_library()
				editor.open(library.blank())
			"esempio":
				editor.hide_library()
				_build_example()
		await get_tree().create_timer(1.5, true, false, true).timeout
		_save(folder.path_join("editor_%s.png" % step))
	get_tree().quit()


## Un flipper costruito con le stesse operazioni dell'editor, per mostrare che si parte da zero.
func _build_example() -> void:
	editor.open(library.blank())
	var model := editor.model
	model.set_path(["name"], "Il mio primo flipper")
	model.move_vertex(2, Vector2(-2.7, -4.6))
	model.move_vertex(3, Vector2(2.7, -4.6))
	var top := model.insert_vertex(2, Vector2(0.0, -5.9))
	model.commit()
	for at: Vector2 in [Vector2(-1.3, -3.2), Vector2(0.75, -3.2), Vector2(-0.27, -2.2)]:
		model.add("bumper", at)
	var ramp := model.add("ramp", Vector2(1.1, -0.75))
	var path: Array = library.load_table("ragno").elements.filter(func(e: Dictionary) -> bool: return e.type == "ramp")[1].path
	model.set_value(ramp, "path", path.duplicate(true))
	for i in 3:
		var target := model.add("target", Vector2(-1.5 + i * 0.36, -0.5))
		model.set_value(target, "color", "secondary")
	model.add("kicker", Vector2(-0.27, -4.2))
	model.add("magnet", Vector2(-0.27, 0.9))
	model.add("spinner", Vector2(-2.2, -3.0))
	var emblem := model.add("emblem", Vector2(-0.27, 2.9))
	model.set_value(emblem, "shape", "fulmine")
	model.set_value(emblem, "color", "accent")
	var text := model.add("label", Vector2(-0.27, 4.75))
	model.set_value(text, "text", "IL MIO FLIPPER")
	for spec: Array in [["primary", "#ff5a1f"], ["secondary", "#19c3a6"], ["accent", "#ffe45c"], ["floor_a", "#0b2a3a"], ["floor_b", "#3a1030"]]:
		model.set_path(["theme", "colors", spec[0]], spec[1])
	model.set_path(["theme", "background"], "spazio")
	model.set_path(["theme", "materials", "cabinet"], "nero")
	model.set_path(["theme", "materials", "rails"], "oro")
	if top >= 0:
		model.toggle_curve(top)
	model.selection.clear()
	editor.overlay.picked.emit()

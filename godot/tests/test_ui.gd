extends Case
## Audio, impostazioni, menu e comandi.

const BAD_PATH := "user://settings_test.cfg"


func test_every_event_has_sound() -> void:
	var source := FileAccess.get_file_as_string("res://game/game.gd") + FileAccess.get_file_as_string("res://core/rules.gd")
	var pattern := RegEx.create_from_string("(?:_emit\\(|event\\.emit\\()\"([a-z_]+)\"")
	var names := pattern.search_all(source).map(func(m: RegExMatch) -> String: return m.get_string(1))
	# emessi dai componenti e inoltrati dalla partita
	names.append_array(["bumper", "sling", "target", "rollover", "kicker", "eject", "spinner", "magnet", "ramp"])
	check(names.size() > 20, "eventi non trovati")
	for name in names:
		check(Synth.SOUNDS.has(name), "manca il suono '%s'" % name)
	for name in Synth.SOUNDS:
		check(Synth.render(Synth.SOUNDS[name]).data.size() > 100, "suono vuoto: %s" % name)


func test_bad_settings_fall_back() -> void:
	var file := FileAccess.open(BAD_PATH, FileAccess.WRITE)
	file.store_string("[settings]\nmode=\"impossibile\"\nquality=7\nvolume=99.0\ncamera=\"drone\"\n")
	file.close()
	var menu := Menu.new()
	menu.path = BAD_PATH
	menu.load_settings()
	check(menu.settings.mode == "classica" and menu.settings.quality == "alta", str(menu.settings))
	check(menu.settings.volume == 1.0 and menu.settings.camera == "giocatore", str(menu.settings))
	menu.free()
	DirAccess.remove_absolute(BAD_PATH)


func test_flow_and_focus_loss() -> void:
	var main: Node = load("res://main.tscn").instantiate()
	# prima di entrare in scena: i test non leggono né scrivono i dati veri
	DirAccess.remove_absolute(BAD_PATH)
	main.menu.path = BAD_PATH
	main.library = TableLibrary.new("user://test_vuota")
	tree.root.add_child(main)
	await tree.process_frame
	check(main.menu.visible and tree.paused, "il menu iniziale deve fermare il gioco")
	main.start_game()
	await tree.process_frame
	check(not main.menu.visible and not tree.paused, "la partita non parte")
	Input.action_press("flip_left")
	await wait(0.2)
	check(main.game.flippers[0].pressed, "il comando non muove il flipper")
	main.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	check(tree.paused and main.menu.visible, "perso il focus il gioco deve andare in pausa")
	check(not Input.is_action_pressed("flip_left"), "comando rimasto premuto")
	main.resume()
	await wait(0.2)
	check(not main.game.flippers[0].pressed, "flipper rimasto alzato")
	main.pause()
	main.home()
	main.start_game()
	await wait(0.3)
	check(main.game.waiting_ball() != null, "nuova partita senza pallina pronta")
	tree.paused = false
	DirAccess.remove_absolute(BAD_PATH)


## Con «Dati in partita» la schermata di gioco mostra la velocità della pallina e l'ultimo evento.
func test_hud_data() -> void:
	var main: Node = load("res://main.tscn").instantiate()
	DirAccess.remove_absolute(BAD_PATH)
	main.menu.path = BAD_PATH
	main.library = TableLibrary.new("user://test_vuota")
	tree.root.add_child(main)
	await tree.process_frame
	main.menu.settings.data = true
	main.start_game()
	await wait(0.2)
	var bumper: Node3D = main.game.parts.filter(func(p: Part) -> bool: return p is Bumper)[0]
	var ball: Ball = main.game.balls[0]
	ball.launched = true
	ball.place(bumper.position + Vector3(0.7, Ball.RADIUS, 0.0), Vector3(-4.0, 0.0, 0.0))
	await wait(0.5)
	var data: Label = main.hud._data
	check(data.visible and data.text.contains("bumper") and data.text.contains("m/s"), "dati: «%s»" % data.text)
	main.queue_free()
	await tree.process_frame
	tree.paused = false
	DirAccess.remove_absolute(BAD_PATH)

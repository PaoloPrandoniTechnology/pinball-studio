extends Case
## Formato 4: conversione dei tavoli v2 e v3, campi nuovi controllati, Simulazione uguale alla Classica di prima.


func _table(version: int, elements: Array, rules := {}) -> Dictionary:
	return {"version": version, "id": "prova", "name": "Prova", "outline": [[-3, -5], [3, -5], [3, 5], [-3, 5]],
		"theme": {}, "art": {"motifs": []}, "missions": [], "finale": {}, "rules": rules,
		"elements": [{"id": "p", "type": "plunger", "x": 2.6, "z": 4.5}, {"id": "f", "type": "flipper", "x": 0, "z": 4}] + elements}


func test_v3_upgrade() -> void:
	var old := _table(3, [{"id": "l", "type": "lamp", "x": 0, "z": 0, "arrow": true}, {"id": "m", "type": "lamp", "x": 1, "z": 0, "arrow": false}],
		{"classica": {"flipper_length": 0.8}})
	old.elements[1].size = 1.2
	var result := TableData.check(old)
	check(result.ok, "conversione fallita: %s" % [result.errors])
	if not result.ok:
		return
	var t: Dictionary = result.table
	check(TableData.VERSION == 4 and t.version == 4, "versione %s" % t.version)
	var flipper: Dictionary = t.elements[1]
	check(is_equal_approx(flipper.length, 0.96) and not flipper.has("size"), "flipper convertito male: %s" % flipper)
	check(is_equal_approx(t.rules.facile.flipper_scale, 0.82 / 0.8) and not t.rules.has("classica"), "regole: %s" % t.rules)
	check(t.elements[2].get("style") == "arrow" and not t.elements[2].has("arrow"), "freccia: %s" % t.elements[2])
	check(not t.elements[3].has("style") and not t.elements[3].has("arrow"), "luce tonda: %s" % t.elements[3])
	var plain: Dictionary = TableData.check(_table(3, [])).table
	check(is_equal_approx(plain.elements[1].length, 0.74) and plain.rules.is_empty(), "senza regole: %s" % plain)
	var oldest := TableData.check(_table(2, []))
	check(oldest.ok and oldest.table.version == 4, "il formato 2 non arriva al 4: %s" % [oldest.errors])


func test_new_fields_checked() -> void:
	var lift := {"id": "e", "type": "lift", "x": 0, "z": 0, "path": [[0, 0.5, 1.0], [0, 0.2, 2.0]]}
	check(TableData.check(_table(4, [lift])).ok, "un elevatore corretto viene rifiutato")
	var bad := [
		[{"id": "x", "type": "flipper", "x": 0, "z": 3, "stroke": 200}, "corsa del flipper fuori misura"],
		[{"id": "x", "type": "lamp", "x": 0, "z": 0, "style": "neon"}, "stile di luce inesistente"],
		[{"id": "x", "type": "wall", "x1": 0, "z1": 0, "x2": 1, "z2": 0, "material": "oro"}, "materiale inesistente"],
		[{"id": "x", "type": "lift", "x": 0, "z": 0}, "elevatore senza rampa"],
		[{"id": "x", "type": "kicker", "x": 0, "z": 0, "hold": -1}, "trattenuta negativa"],
	]
	for case: Array in bad:
		check(not TableData.check(_table(4, [case[0]])).ok, "accettato: %s" % case[1])
	var glass := _table(4, [])
	glass.glass = 0.1
	check(not TableData.check(glass).ok, "accettato: vetro appoggiato sul piano")


## La Simulazione deve giocare come la Classica di prima: stessa lunghezza dei flipper (e l'Allenamento come il Facile).
func test_simulation_is_old_classic() -> void:
	var tables: Array[Dictionary] = []
	var old: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tests/data/ragno_v3.json"))
	tables.append(TableData.check(old).table)
	for file in DirAccess.get_files_at("res://table/tables"):
		tables.append(TableData.load_file("res://table/tables/" + file).table)
	for table in tables:
		check(table.version == 4, "%s: versione %s" % [table.id, table.version])
		for spec in [["classica", 0.74], ["facile", 0.82]]:
			var built := TableBuilder.build(table, Modes.for_table(table, spec[0]), TableTheme.of(table), false)
			# i flipper si costruiscono nell'ordine degli elementi
			var elements: Array = table.elements.filter(func(e: Dictionary) -> bool: return e.type == "flipper")
			check(elements.size() == built.flippers.size(), "%s: flipper costruiti %d su %d" % [table.id, built.flippers.size(), elements.size()])
			for i in mini(elements.size(), built.flippers.size()):
				var flipper: Flipper = built.flippers[i]
				# un flipper con la sua lunghezza (quello alto di Zio Livio) la tiene, e in Allenamento si allunga come gli altri
				var expected: float = spec[1] * float(elements[i].length) / Flipper.LENGTH if elements[i].has("length") else spec[1]
				check(is_equal_approx(flipper.length, expected), "%s in %s: flipper lungo %.4f invece di %.4f" % [table.id, spec[0], flipper.length, expected])
			built.root.free()


func _stage() -> Node3D:
	var stage := Node3D.new()
	tree.root.add_child(stage)
	var ground := Shapes.static_body(Shapes.box_shape(Vector3(20, 0.5, 30)), 0.12, 0.3)
	ground.position.y = -0.25
	stage.add_child(ground)
	return stage


func _ball(stage: Node3D, at: Vector3, velocity := Vector3.ZERO) -> Ball:
	var ball := Ball.new()
	ball.position = at
	stage.add_child(ball)
	ball.linear_velocity = velocity
	return ball


## Tick di fisica perché il flipper passi da riposo a tutto alzato.
func _ticks_to_close(e: Dictionary) -> int:
	var stage := _stage()
	var flipper := Flipper.new()
	flipper.configure(e, 1.0, Color.RED)
	stage.add_child(flipper)
	await wait(0.05)
	flipper.pressed = true
	var ticks := 0
	var goal := deg_to_rad(Flipper.REST_DEG + float(e.get("stroke", Flipper.STROKE_DEG)))
	while ticks < 2000 and not is_equal_approx(flipper.swing, goal):
		await tree.physics_frame
		ticks += 1
	stage.free()
	return ticks


## Velocità con cui torna indietro una pallina tirata a 3 unità/s contro una guida del materiale dato.
## Il piano scende verso +Z: la pallina parte da monte, e il rimbalzo si misura appena dopo l'urto.
func _rebound(material: String) -> float:
	var stage := _stage()
	var wall := Wall.new()
	wall.setup({"id": "w", "type": "wall", "x1": -1.0, "z1": 0.0, "x2": 1.0, "z2": 0.0, "material": material}, Color.WHITE)
	stage.add_child(wall)
	var ball := _ball(stage, Vector3(0.0, Ball.RADIUS, -1.0))
	ball.roll(Vector3(0.0, 0.0, 3.0))
	var back := 0.0
	for i in 288:
		await tree.physics_frame
		back = maxf(back, -ball.linear_velocity.z)
	stage.free()
	return back


func _clear(dir: String) -> void:
	for sub in ["tavoli", ""]:
		var path := dir.path_join(sub)
		if DirAccess.dir_exists_absolute(path):
			for file in DirAccess.get_files_at(path):
				DirAccess.remove_absolute(path.path_join(file))
	DirAccess.remove_absolute(dir.path_join("tavoli"))
	DirAccess.remove_absolute(dir)


func test_physics_fields_work() -> void:
	var flipper := {"id": "f", "type": "flipper", "x": 0.0, "z": 0.0}
	var normal := await _ticks_to_close(flipper)
	var slow := await _ticks_to_close(flipper.merged({"up_time": 2.0 * deg_to_rad(Flipper.STROKE_DEG) / Flipper.UP_SPEED}))
	check(normal > 10 and absi(slow - 2 * normal) <= 2, "chiusura: %d tick, con tempo doppio %d" % [normal, slow])

	var table: Dictionary = TableData.load_file("res://table/tables/ragno.json").table
	for e: Dictionary in table.elements:
		if e.type == "plunger":
			e.launch_min = 20.0
			e.launch_max = 20.0
	var game := Game.new()
	tree.root.add_child(game)
	game.start(table, "classica")
	await wait(0.3)
	var ball := game.waiting_ball()
	game.set_input(false, false, true)
	await wait(0.2)
	game.set_input(false, false, false)
	# il segnale arriva prima dei nodi: al secondo il lancio è già avvenuto
	await tree.physics_frame
	await tree.physics_frame
	var launched := ball.linear_velocity.length() if ball != null else 0.0
	check(absf(launched - 20.0) < 0.5, "lancio a %.2f invece di 20" % launched)
	game.free()

	var stage := _stage()
	var kicker := Kicker.new()
	kicker.setup({"id": "k", "type": "kicker", "x": 0.0, "z": 0.0, "hold": 0.3}, Color.WHITE)
	stage.add_child(kicker)
	var caught := _ball(stage, Vector3(0.0, Ball.RADIUS, -0.6))
	caught.roll(Vector3(0.0, 0.0, 2.0))
	var ticks := 0
	while kicker.ball_held == null and ticks < 480:
		await tree.physics_frame
		ticks += 1
	check(kicker.ball_held == caught, "la buca non ha preso la pallina")
	var held := 0
	while kicker.ball_held != null and held < 2000:
		await tree.physics_frame
		held += 1
	var seconds := held * Engine.time_scale / Engine.physics_ticks_per_second
	check(absf(seconds - 0.3) < 0.05 and not caught.freeze, "trattenuta di %.2f s invece di 0,3" % seconds)
	stage.free()

	var rubber := await _rebound("rubber")
	var metal := await _rebound("metal")
	check(rubber > metal + 0.3, "la gomma rimbalza a %.2f, il metallo a %.2f" % [rubber, metal])


func test_units() -> void:
	check(is_equal_approx(Units.show(0.135, "mm"), 13.5), "mm")
	check(Units.text(0.1234, "mm") == "12,3 mm", Units.text(0.1234, "mm"))
	check(is_equal_approx(Units.store(43.6, "ms"), 0.0436), "ms")
	check(is_equal_approx(Units.show(13.2, "m/s"), 1.32), "m/s")
	check(Units.text(60.0, "°") == "60,0°", Units.text(60.0, "°"))
	check(is_equal_approx(Units.parse("74,5 mm", "mm"), 74.5) and is_nan(Units.parse("tanto", "mm")), "lettura dei numeri")


func test_part_fields_defaults() -> void:
	var flipper := {"id": "f", "type": "flipper", "x": 0.0, "z": 0.0}
	check(is_equal_approx(PartFields.value(flipper, "length"), Flipper.LENGTH), "lunghezza predefinita")
	check(is_equal_approx(PartFields.value(flipper, "up_time"), deg_to_rad(60.0) / 24.0), "salita predefinita")
	check(is_equal_approx(PartFields.value(flipper.merged({"stroke": 30.0}), "down_time"), deg_to_rad(30.0) / 16.0), "ritorno con corsa 30")
	check(is_equal_approx(PartFields.value({"type": "wall", "material": "rubber"}, "bounce"), 0.6), "rimbalzo della gomma")
	for type: String in TableData.TYPES:
		var coords: Array = TableData.TYPES[type][0]
		for f: Dictionary in PartFields.of(type):
			if not f.has("unit") or f.key in coords:
				continue
			var limits: Array = TableData.RANGES.get(f.key, [INF, -INF])
			check(f.min >= limits[0] and f.max <= limits[1], "%s.%s: limiti dell'editor fuori dal formato %s" % [type, f.key, limits])


func test_v1_library_copied_not_touched() -> void:
	var v1 := "user://prova_v1"
	var v2 := "user://prova_v2"
	_clear(v1)
	_clear(v2)
	DirAccess.make_dir_recursive_absolute(v1.path_join("tavoli"))
	var table_file := FileAccess.open(v1.path_join("tavoli/mio.json"), FileAccess.WRITE)
	table_file.store_string(FileAccess.get_file_as_string("res://tests/data/ragno_v3.json").replace("\"id\": \"ragno\"", "\"id\": \"mio\""))
	table_file.close()
	var settings_file := FileAccess.open(v1.path_join("settings.cfg"), FileAccess.WRITE)
	settings_file.store_string("[settings]\nmode=\"facile\"\nvolume=0.5\n")
	settings_file.close()
	var files := [v1.path_join("tavoli/mio.json"), v1.path_join("settings.cfg")]
	var before := files.map(func(f: String) -> String: return FileAccess.get_md5(f))
	check(TableLibrary.copy_from_v1(v1, v2) == 2, "file copiati dalla versione 1")
	check(TableLibrary.copy_from_v1(v1, v2) == 0, "la copia si ripete a ogni avvio")
	check(files.map(func(f: String) -> String: return FileAccess.get_md5(f)) == before, "file della versione 1 modificati")
	var settings := ConfigFile.new()
	settings.load(v2.path_join("settings.cfg"))
	check(settings.get_value("settings", "volume", 1.0) == 0.5 and not settings.has_section_key("settings", "mode"),
		"impostazioni copiate male (la modalità riparte da Simulazione)")
	var copied: Array = TableLibrary.new(v2.path_join("tavoli")).list().filter(func(t: Dictionary) -> bool: return not t.builtin)
	check(copied.size() == 1 and copied[0].id == "mio" and copied[0].ok, "il tavolo copiato non si apre: %s" % [copied])
	_clear(v1)
	_clear(v2)

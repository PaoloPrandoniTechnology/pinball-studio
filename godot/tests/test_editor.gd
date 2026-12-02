extends Case
## Modello dell'editor, operazioni sui pezzi, libreria e controlli.

const FOLDER := "user://test_tavoli"


func _library() -> TableLibrary:
	if DirAccess.dir_exists_absolute(FOLDER):
		for dir: String in [FOLDER.path_join("cestino"), FOLDER]:
			if DirAccess.dir_exists_absolute(dir):
				for file in DirAccess.get_files_at(dir):
					DirAccess.remove_absolute(dir.path_join(file))
				DirAccess.remove_absolute(dir)
	return TableLibrary.new(FOLDER)


func test_blank_table_is_clean() -> void:
	var report := Validator.check(_library().blank())
	check(report.errors.is_empty() and report.warnings.is_empty(), str(report))


func test_every_part_survives_transforms() -> void:
	var model := EditorModel.new()
	model.open(_library().blank())
	var start: int = model.table.elements.size()
	for type: String in ElementOps.NAMES:
		var id := model.add(type, Vector2(-0.3, 0.0))
		check(id != "", "non aggiunto: " + type)
		model.rotate_selected(500.0)
		model.scale_selected(100.0)
		model.scale_selected(0.0001)
		model.move_selected(Vector2(999, -999))
		model.move_selected(Vector2(-999, 999))
		model.duplicate_selected()
		model.mirror_selected()
	var result := TableData.check(model.table)
	check(result.ok, str(result.errors))
	check(model.table.elements.size() > start + 30, "copie mancanti")
	check(TableInfo.of_type(model.table, "plunger").size() == 1, "il lanciatore deve restare unico")


func test_all_parts_build_in_3d() -> void:
	var model := EditorModel.new()
	model.open(_library().blank())
	for type: String in ElementOps.NAMES:
		model.add(type, Vector2(0, 0))
		model.scale_selected(0.0001)
	# geometrie degeneri durante un trascinamento
	var ramp := model.add("ramp", Vector2(0, 0))
	for i in model.element(ramp).path.size():
		model.element(ramp).path[i] = [0.0, 0.0, 0.0]
	var wall := model.add("wall", Vector2(0, 0))
	model.element(wall).x2 = model.element(wall).x1
	for i in model.table.outline.size():
		model.table.outline[i] = [0.0, 0.0]
	var built := TableBuilder.build(model.table, Modes.get_mode("facile"), TableTheme.of(model.table))
	tree.root.add_child(built.root)
	await wait(0.1)
	check(not Validator.check(model.table).errors.is_empty(), "contorno degenere accettato")


func test_undo_redo_and_selection() -> void:
	var model := EditorModel.new()
	model.open(_library().blank())
	var before := JSON.stringify(model.table)
	model.add("bumper", Vector2(0, -2))
	model.begin_drag()
	model.drag_move(Vector2(0.5, 0.0))
	model.drag_move(Vector2(1.0, 0.0))
	model.commit()
	check(is_equal_approx(model.selected()[0].x, 1.0), "il trascinamento accumula errori")
	model.delete_selected()
	model.undo()
	model.selection.assign(["bumper-1"])
	model.undo()
	model.undo()
	check(model.selection.is_empty() and JSON.stringify(JSON.parse_string(before)) == JSON.stringify(model.table), "annulla incompleto")
	check(not model.can_undo(), "passi in eccesso")
	for i in 3:
		model.redo()
	check(model.element("bumper-1").is_empty(), "ripeti incompleto")


func test_outline_editing() -> void:
	var model := EditorModel.new()
	model.open(_library().blank())
	var twin := model.twin_vertex(1)
	check(twin == 4, "punto speculare non trovato: %d" % twin)
	model.move_vertex(1, Vector2(-3.0, -2.7), twin)
	model.commit()
	check(is_equal_approx(model.table.outline[4][0], 3.0), "simmetria errata")
	var added := model.insert_vertex(0, Vector2(-2.9, 1.0))
	model.commit()
	model.toggle_curve(added)
	model.remove_vertex(added)
	model.resize_table(7.0, 14.0)
	var rect := TableInfo.rect(model.table)
	check(is_equal_approx(rect.end.y, 5.4) and rect.size.y > 12.0, "ridimensionamento: %s" % rect)
	check(TableData.check(model.table).ok, "tavolo non valido dopo la forma")
	var crossed := model.table.duplicate(true)
	crossed.outline = [[-2, -2], [2, 2], [2, -2], [-2, 2]]
	check(not Validator.check(crossed).errors.is_empty(), "contorno incrociato accettato")


func test_ramp_editing() -> void:
	var model := EditorModel.new()
	model.open(_library().blank())
	var id := model.add("ramp", Vector2(0, 0))
	var n: int = model.element(id).path.size()
	model.add_ramp_point(id)
	model.set_ramp_height(id, 1, 9.0)
	model.remove_ramp_point(id)
	check(model.element(id).path.size() == n and model.element(id).path[1][1] == 0.85, "rampa: %s" % [model.element(id).path])
	check(Validator.check(model.table).warnings.any(func(w: String) -> bool: return w.contains("ripida")), "pendenza non segnalata")


func test_library_save_load_trash_and_corruption() -> void:
	var library := _library()
	var table := library.blank()
	check(library.save(table), library.warning)
	table.name = "Secondo"
	check(library.save(table), library.warning)
	check(library.load_table(table.id).name == "Secondo", "ricarica errata")
	check(TableData.load_file(library.path_of(table.id) + ".bak").table.name == "Nuovo flipper", "copia di riserva errata")
	var broken := FileAccess.open(FOLDER.path_join("rotto.json"), FileAccess.WRITE)
	broken.store_string("{ rotto")
	broken.close()
	var entries := library.list()
	check(entries.any(func(e: Dictionary) -> bool: return not e.ok), "file corrotto non elencato")
	check(entries.any(func(e: Dictionary) -> bool: return e.builtin and e.id == "ragno"), "tavolo incluso assente")
	check(library.is_builtin("ragno") and library.load_table("ragno").name.begins_with("Il Ragno"), "incluso non caricato")
	var copy := library.copy_of(library.load_table("ragno"))
	check(copy.id != "ragno" and not library.is_builtin(copy.id), "copia non indipendente")
	check(library.remove(table.id) and not FileAccess.file_exists(library.path_of(table.id)), "eliminazione")
	check(DirAccess.get_files_at(FOLDER.path_join("cestino")).size() == 1, "cestino vuoto")
	check(FileAccess.get_file_as_string(FOLDER.path_join("rotto.json")) == "{ rotto", "file corrotto modificato")


func test_new_table_is_playable() -> void:
	var game := Game.new()
	tree.root.add_child(game)
	game.start(_library().blank(), "facile")
	var seen := {}
	game.event.connect(func(name: String, _v: int, _a: Vector3) -> void: seen[name] = true)
	await wait(0.3)
	game.set_input(false, false, true)
	await wait(0.8)
	game.set_input(false, false, false)
	await wait(2.0)
	check(seen.has("launch") and game.balls.size() >= 1, str(seen))
	check(game.hint().length() > 3 and game.missions.current().is_empty(), "tavolo senza missioni")


func test_editor_flow_edit_play_return() -> void:
	var main: Node = load("res://main.tscn").instantiate()
	# prima di entrare in scena: i test non leggono né scrivono i dati veri
	DirAccess.remove_absolute("user://settings_test.cfg")
	main.menu.path = "user://settings_test.cfg"
	main.library = _library()
	tree.root.add_child(main)
	await tree.process_frame
	main.open_editor()
	var editor: TableEditor = main.editor
	await tree.process_frame
	check(editor.model.table.id != "ragno" and not editor.saved, "un incluso va aperto come copia non salvata")
	# il messaggio in alto, se non ci sta, finisce con «…»: mai tagliato all'inizio
	check(editor._status.text_overrun_behavior == TextServer.OVERRUN_TRIM_ELLIPSIS and not editor._status.clip_text,
		"messaggio in alto tagliato ai due lati")
	editor.model.add("bumper", Vector2(0.0, 1.8))
	check(editor.saved and FileAccess.file_exists(main.library.path_of(editor.model.table.id)), "non salvato")
	var id: String = editor.model.table.id
	for tab: String in ["forma", "pezzi"]:
		editor.choose_tab(tab)
		await tree.process_frame
		await tree.process_frame
	for e: Dictionary in editor.model.table.elements:
		editor.model.selection.assign([e.id])
		editor.overlay.picked.emit()
		await tree.process_frame
	editor.toggle_view()
	editor.show_library()
	await tree.process_frame
	editor.hide_library()
	editor.play()
	await wait(0.4)
	check(main.game != null and main.menu.testing and not editor.active, "la prova non parte")
	check(main.game.parts.size() > 20, "tavolo di prova incompleto")
	main.back_to_editor()
	await wait(0.1)
	check(main.game == null and editor.active and editor.model.table.id == id and editor.model.can_undo(), "ritorno in modifica")
	editor.close()
	await tree.process_frame
	check(main.editor == null and main.table.id == id and main.menu.visible, "uscita dall'editor")
	main.open_editor()
	await tree.process_frame
	check(main.editor.model.table.id == id, "si riapre il tavolo salvato")
	main.editor.close()
	tree.paused = false
	DirAccess.remove_absolute("user://settings_test.cfg")


func test_untouched_builtin_leaves_no_copy() -> void:
	var main: Node = load("res://main.tscn").instantiate()
	# prima di entrare in scena: i test non leggono né scrivono i dati veri
	DirAccess.remove_absolute("user://settings_test.cfg")
	main.menu.path = "user://settings_test.cfg"
	main.library = _library()
	tree.root.add_child(main)
	await tree.process_frame
	main.open_editor()
	await tree.process_frame
	main.editor.close()
	await tree.process_frame
	var own: Array = main.library.list().filter(func(e: Dictionary) -> bool: return not e.builtin)
	check(main.table.id == "ragno" and own.is_empty(), "creata una copia inutile")
	tree.paused = false
	DirAccess.remove_absolute("user://settings_test.cfg")


func _mouse(at: Vector2, pressed: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
	event.pressed = pressed
	event.position = at
	event.global_position = at
	tree.root.push_input(event, true)


func _drag(from: Vector2, to: Vector2) -> void:
	_mouse(from, true)
	for i in range(1, 5):
		var event := InputEventMouseMotion.new()
		event.position = from.lerp(to, i / 4.0)
		event.global_position = event.position
		event.button_mask = MOUSE_BUTTON_MASK_LEFT
		tree.root.push_input(event, true)
		await tree.process_frame
	_mouse(to, false)
	await tree.process_frame


## Eventi veri del mouse, instradati dall'interfaccia: posa, selezione, trascinamento e forma.
func test_mouse_places_drags_and_reshapes() -> void:
	tree.root.size = Vector2i(1400, 900)
	var stage := Stage.new()
	tree.root.add_child(stage)
	stage.setup()
	var editor := TableEditor.new()
	tree.root.add_child(editor)
	var library := _library()
	editor.setup(library, library.blank(), stage)
	await tree.process_frame
	await tree.process_frame
	# la vista con cui si modifica: il disegno 2D
	var view = editor.overlay.view
	var model := editor.model
	editor.overlay.placing = "bumper"
	var spot: Vector2 = view.screen_of(Vector2(0.0, 0.0))
	_mouse(spot, true)
	_mouse(spot, false)
	await tree.process_frame
	var placed := TableInfo.of_type(model.table, "bumper")
	check(placed.size() == 1 and absf(placed[0].x) < 0.11 and absf(placed[0].z) < 0.11, "posa fallita: %s" % [placed])
	if placed.is_empty():
		return
	model.selection.clear()
	await _drag(view.screen_of(Vector2(placed[0].x, placed[0].z)), view.screen_of(Vector2(1.0, -1.0)))
	var moved: Dictionary = TableInfo.of_type(model.table, "bumper")[0]
	check(absf(moved.x - 1.0) < 0.15 and absf(moved.z + 1.0) < 0.15, "trascinamento fallito: %s" % [moved])
	model.undo()
	check(absf(TableInfo.of_type(model.table, "bumper")[0].x) < 0.11, "un trascinamento deve essere un solo passo")
	# riquadro di selezione sulla parte bassa
	model.selection.clear()
	await _drag(view.screen_of(Vector2(-2.4, 1.8)), view.screen_of(Vector2(1.9, 4.6)))
	check(model.selection.size() >= 6, "riquadro: %d pezzi" % model.selection.size())
	editor.choose_tab("forma")
	await tree.process_frame
	var corner := Vector2(model.table.outline[0][0], model.table.outline[0][1])
	await _drag(view.screen_of(corner), view.screen_of(corner + Vector2(-0.5, 0.0)))
	check(model.table.outline[0][0] < corner.x - 0.3, "punto non trascinato: %s" % [model.table.outline[0]])
	check(model.table.outline[5][0] > 3.0, "simmetria non applicata: %s" % [model.table.outline[5]])
	# lo strumento misura non posa né sposta pezzi
	editor.choose_tab("pezzi")
	await tree.process_frame
	var count: int = model.table.elements.size()
	editor.overlay.measuring = true
	await _drag(view.screen_of(Vector2(0.0, 0.0)), view.screen_of(Vector2(0.3, 0.4)))
	check(absf(editor.overlay.measured() - 0.5) < 0.02 and model.table.elements.size() == count, "misura: %s" % editor.overlay.measured())
	editor.queue_free()


func test_align_distribute() -> void:
	var model := EditorModel.new()
	model.open(_library().blank())
	var ids: Array[String] = []
	for at: Vector2 in [Vector2(-1.0, -2.0), Vector2(0.1, -1.1), Vector2(1.7, -2.6)]:
		ids.append(model.add("bumper", at))
	model.selection.assign(ids)
	model.distribute_selected("x")
	var xs: Array = ids.map(func(id: String) -> float: return model.element(id).x)
	check(absf((xs[1] - xs[0]) - (xs[2] - xs[1])) < 1e-6 and absf(xs[0] + 1.0) < 1e-6 and absf(xs[2] - 1.7) < 1e-6, "distribuiti: %s" % [xs])
	model.align_selected("left")
	xs = ids.map(func(id: String) -> float: return model.element(id).x)
	var zs: Array = ids.map(func(id: String) -> float: return model.element(id).z)
	check(xs.all(func(x: float) -> bool: return absf(x + 1.0) < 1e-6), "allineati a sinistra: %s" % [xs])
	check(absf(zs[0] + 2.0) < 1e-6 and absf(zs[1] + 1.1) < 1e-6, "l'allineamento a sinistra non sposta in z: %s" % [zs])
	model.undo()
	check(absf(model.element(ids[1]).x - 0.35) < 1e-6, "allineare è un solo passo: %s" % model.element(ids[1]).x)


## Dalla libreria un tavolo vuoto, un elevatore con la sua rampa d'uscita, la prova e il ritorno.
func test_new_table_with_lift() -> void:
	var main: Node = load("res://main.tscn").instantiate()
	DirAccess.remove_absolute("user://settings_test.cfg")
	main.menu.path = "user://settings_test.cfg"
	main.library = _library()
	tree.root.add_child(main)
	await tree.process_frame
	main.open_editor()
	var editor: TableEditor = main.editor
	await tree.process_frame
	editor.show_library()
	editor.new_table()
	await tree.process_frame
	var id: String = editor.model.table.id
	var lift := editor.model.add("lift", Vector2(-1.4, -2.6))
	var report := Validator.check(editor.model.table)
	check(lift != "" and report.errors.is_empty(), "controlli: %s" % [report.errors])
	editor.play()
	await wait(0.4)
	check(main.game != null and main.game.parts.any(func(p: Part) -> bool: return p is Lift), "nella partita manca l'elevatore")
	main.back_to_editor()
	await wait(0.1)
	var saved := TableData.load_file(main.library.path_of(id))
	check(editor.active and editor.model.table.id == id and saved.ok and TableInfo.of_type(saved.table, "lift").size() == 1,
		"tavolo non salvato con l'elevatore")
	editor.close()
	await tree.process_frame
	tree.paused = false
	DirAccess.remove_absolute("user://settings_test.cfg")

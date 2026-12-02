extends Case
## Disegno tecnico dell'editor: vista 2D (proiezione, zoom, griglia), sigle e forme dei pezzi.


func _ragno() -> Dictionary:
	return TableData.load_file("res://table/tables/ragno.json").table


func test_plan_projection() -> void:
	tree.root.size = Vector2i(1400, 900)
	var plan := PlanView.new()
	tree.root.add_child(plan)
	plan.position = Vector2(238, 66)
	plan.size = Vector2(818, 826)
	plan.frame(_ragno())
	for p: Vector2 in [Vector2(300, 200), Vector2(700, 640), Vector2(1000, 100)]:
		var back := plan.screen_of(plan.ground_at(p))
		check(back.distance_to(p) < 0.01, "andata e ritorno: %s → %s" % [p, back])
	var cursor := Vector2(500, 400)
	var under := plan.ground_at(cursor)
	plan.zoom_by(0.5, cursor)
	check(plan.ground_at(cursor).distance_to(under) < 0.0001, "lo zoom sposta il punto sotto il cursore")
	# zoom minimo e massimo
	for factor: float in [1000.0, 0.0001]:
		plan.zoom_by(factor, cursor)
		var lines := plan.grid()
		var count: int = (lines.minor.size() + lines.major.size()) / 2
		check(count > 0 and count <= 400, "griglia con %d linee (passo %s)" % [count, lines.step])
	plan.queue_free()


func test_tags_and_shapes() -> void:
	var table := _ragno()
	var flippers := TableInfo.of_type(table, "flipper")
	var bumpers := TableInfo.of_type(table, "bumper")
	check(Schematic.tag(table, flippers[0]) == "FL1", "primo flipper: " + Schematic.tag(table, flippers[0]))
	check(Schematic.tag(table, bumpers[1]) == "BU2", "secondo bumper: " + Schematic.tag(table, bumpers[1]))
	check(Schematic.outline(table) == TableInfo.polygon(table), "contorno diverso da TableInfo.polygon")
	# anche i tipi che il Ragno non usa
	var blank := TableLibrary.new("user://test_piano").blank()
	for type: String in ElementOps.NAMES:
		blank.elements.append(ElementOps.create(type, Vector2(0.2, 0.4), "nuovo-" + type))
	for source: Dictionary in [table, blank]:
		for e: Dictionary in source.elements:
			var list := Schematic.shapes(source, e)
			# oltre alla sigla, almeno una forma del pezzo
			check(list.size() >= 2, "%s (%s): %d forme" % [e.id, e.type, list.size()])
			for s: Dictionary in list:
				check(s.layer in Schematic.LAYERS and (s.has("poly") or s.has("circle") or s.has("text")), "%s: forma %s" % [e.id, s])


## Nel disegno 2D il 3D è spento e l'anteprima non si ricostruisce; si ricostruisce una volta quando la si guarda.
func test_3d_only_when_seen() -> void:
	tree.root.size = Vector2i(1400, 900)
	var stage := Stage.new()
	tree.root.add_child(stage)
	stage.setup()
	var editor := TableEditor.new()
	tree.root.add_child(editor)
	var library := TableLibrary.new("user://test_piano")
	editor.setup(library, library.blank(), stage)
	await tree.process_frame
	check(tree.root.disable_3d, "nel disegno 2D il 3D deve essere spento")
	for i in 10:
		editor.model.add("bumper", Vector2(-1.5 + i * 0.3, -2.0))
	await tree.process_frame
	check(editor.view.builds == 0, "anteprima 3D ricostruita %d volte nel 2D" % editor.view.builds)
	editor.toggle_view()
	await tree.process_frame
	check(editor.view.builds == 1 and not tree.root.disable_3d, "V: %d ricostruzioni, 3D spento %s" % [editor.view.builds, tree.root.disable_3d])
	editor.toggle_view()
	check(tree.root.disable_3d, "tornando al 2D il 3D si spegne")
	editor.queue_free()
	await tree.process_frame
	check(not tree.root.disable_3d, "chiuso l'editor il 3D torna acceso")
	for dir: String in ["user://test_piano/cestino", "user://test_piano"]:
		if DirAccess.dir_exists_absolute(dir):
			for file in DirAccess.get_files_at(dir):
				DirAccess.remove_absolute(dir.path_join(file))
			DirAccess.remove_absolute(dir)


## Stato dei passi guidati dai controlli: l'ultimo passo li riassume tutti.
func test_steps_status() -> void:
	var table := TableLibrary.new("user://test_piano").blank()
	var report := Validator.check(table)
	for step in range(1, EditorSteps.STEPS.size() + 1):
		check(EditorSteps.status(report.items, step) == "ok", "tavolo nuovo, passo %d: %s" % [step, EditorSteps.status(report.items, step)])
	table.elements = table.elements.filter(func(e: Dictionary) -> bool: return not (e.type == "flipper" and e.side == "right"))
	table.elements.append({"id": "buca", "type": "kicker", "x": 0.0, "z": -2.0, "to": "sparita"})
	report = Validator.check(table)
	check(EditorSteps.status(report.items, 2) == "warn", "manca un flipper: passo 2 %s" % EditorSteps.status(report.items, 2))
	check(EditorSteps.status(report.items, 3) == "error", "passaggio rotto: passo 3 %s" % EditorSteps.status(report.items, 3))
	check(EditorSteps.status(report.items, 1) == "ok" and EditorSteps.status(report.items, 7) == "error", "riassunto: %s" % [report.items])
	var item: Dictionary = report.items.filter(func(i: Dictionary) -> bool: return i.level == "error")[0]
	check(item.id == "buca" and item.text.begins_with("buca:"), "l'errore indica il pezzo: %s" % [item])

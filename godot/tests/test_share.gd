extends Case
## Aspetto, immagini, missioni, regole, esportazione e importazione.

const FOLDER := "user://test_condivisione"


func _clean() -> TableLibrary:
	for dir: String in [FOLDER.path_join("cestino"), FOLDER]:
		if DirAccess.dir_exists_absolute(dir):
			for file in DirAccess.get_files_at(dir):
				DirAccess.remove_absolute(dir.path_join(file))
			DirAccess.remove_absolute(dir)
	DirAccess.make_dir_recursive_absolute(FOLDER)
	return TableLibrary.new(FOLDER)


func _picture(width: int, height: int, name: String) -> String:
	var image := Image.create(width, height, false, Image.FORMAT_RGB8)
	image.fill(Color(0.2, 0.7, 0.3))
	var path := FOLDER.path_join(name)
	if name.ends_with(".png"):
		image.save_png(path)
	else:
		image.save_jpg(path)
	return path


func test_image_import_resizes_and_rejects_garbage() -> void:
	_clean()
	for name: String in ["grande.png", "grande.jpg"]:
		var result := ImageCodec.import_file(_picture(3000, 1200, name))
		check(result.ok, result.error)
		var texture := ImageCodec.texture(result.data)
		check(texture != null and texture.get_width() == 2048, "non ridotta: %s" % name)
	var junk := FileAccess.open(FOLDER.path_join("falso.png"), FileAccess.WRITE)
	junk.store_string("non sono un'immagine")
	junk.close()
	check(not ImageCodec.import_file(FOLDER.path_join("falso.png")).ok, "accettato un file falso")
	check(not ImageCodec.import_file(FOLDER.path_join("manca.png")).ok, "accettato un file mancante")
	# intestazione PNG che dichiara dimensioni enormi: rifiutata prima di decodificare
	var bomb := PackedByteArray([137, 80, 78, 71, 13, 10, 26, 10, 0, 0, 0, 13, 73, 72, 68, 82, 0, 1, 0, 0, 0, 1, 0, 0, 8, 2, 0, 0, 0])
	check(ImageCodec.dimensions(bomb) == Vector2i(65536, 65536), "dimensioni lette male")
	check(ImageCodec.texture(Marshalls.raw_to_base64(bomb)) == null, "immagine enorme accettata")
	check(ImageCodec.texture("%%%%") == null and ImageCodec.texture("AAAA") == null, "testo non valido accettato")


func test_look_and_rules_reach_the_game() -> void:
	var library := _clean()
	var model := EditorModel.new()
	model.open(library.blank())
	model.set_path(["theme", "title"], "PROVA")
	model.set_path(["theme", "background"], "sala")
	model.set_path(["theme", "materials", "cabinet"], "vernice")
	model.set_path(["theme", "materials", "rails"], "oro")
	model.set_path(["theme", "colors", "primary"], "#00ff00")
	model.set_path(["theme", "texts", "ramp"], "SU!")
	model.set_path(["images", "playfield"], ImageCodec.import_file(_picture(64, 128, "p.png")).data)
	model.set_path(["images", "backbox"], ImageCodec.import_file(_picture(128, 64, "b.jpg")).data)
	model.add_motif("web")
	model.add_mission()
	model.add_mission()
	model.set_path(["missions", 0, "event"], "bumper")
	model.set_path(["missions", 0, "easy"], 2)
	model.set_finale(true)
	model.set_path(["finale", "balls"], 5)
	model.set_path(["rules", "facile", "balls"], 7.0)
	model.set_path(["rules", "facile", "speed"], 0.9)
	var bumper := model.add("bumper", Vector2(0, -2))
	model.set_value(bumper, "score", 5000)
	var lamp := model.add("lamp", Vector2(0, 0))
	model.set_value(lamp, "mission", "m2")
	model.remove_mission(1)
	check(model.element(lamp).mission == "", "luce ancora collegata a una missione eliminata")
	var result := TableData.check(model.table)
	check(result.ok, str(result.errors))
	var game := Game.new()
	tree.root.add_child(game)
	game.start(model.table, "facile")
	check(game.rules.balls_per_game == 7 and is_equal_approx(Engine.time_scale, 0.9), "regole non applicate")
	check(game.missions.items.size() == 1 and game.missions.items[0].total == 2, "missione non applicata")
	check(game.theme.text("ramp") == "SU!" and game.theme.color("primary") == Color("#00ff00"), "tema non applicato")
	var part: Part = game.parts.filter(func(p: Part) -> bool: return p is Bumper)[0]
	game._on_struck(part, "bumper", null)
	check(game.rules.score == 5000, "punti del pezzo ignorati: %d" % game.rules.score)
	game._on_struck(part, "bumper", null)
	check(game.missions.ready_for_wizard(), "missione non completata")
	var kicker := Kicker.new()
	kicker.setup({"x": 0.0, "z": 0.0}, Color.WHITE)
	game.add_child(kicker)
	game._on_struck(kicker, "kicker", null)
	check(game.queued == 4, "multiball da 5 palline: %d in coda" % game.queued)
	var scenery := Scenery.build(game.theme, TableInfo.rect(model.table), model.table.images)
	tree.root.add_child(scenery)
	for background: String in ["citta", "nero"]:
		model.set_path(["theme", "background"], background)
		tree.root.add_child(Scenery.build(TableTheme.of(model.table), TableInfo.rect(model.table)))
	await wait(0.1)


func test_undo_keeps_images_without_copying_them() -> void:
	var library := _clean()
	var model := EditorModel.new()
	model.open(library.blank())
	var data: String = ImageCodec.import_file(_picture(64, 64, "a.png")).data
	model.set_path(["images", "playfield"], data)
	for i in 20:
		model.add("bumper", Vector2(0, -3 + i * 0.1))
	check(model._past.all(func(s: String) -> bool: return not s.contains(data.left(60))), "immagine copiata nella cronologia")
	for i in 20:
		model.undo()
	check(model.table.images.playfield == data, "immagine persa con annulla")
	model.undo()
	check(not model.table.get("images", {}).has("playfield"), "annulla dell'immagine")
	model.redo()
	check(model.table.images.playfield == data, "ripeti dell'immagine")


func test_export_import_round_trip() -> void:
	var library := _clean()
	var table := library.load_table("ragno")
	table.images = {"playfield": ImageCodec.import_file(_picture(64, 128, "p.png")).data}
	var path := FOLDER.path_join("condiviso")
	check(library.export_to(table, path), library.warning)
	check(FileAccess.file_exists(path + ".flipper"), "estensione mancante")
	var result := library.import_from(path + ".flipper")
	check(result.ok, str(result.errors))
	if not result.ok:
		return
	check(result.table.id != table.id and result.table.name == table.name, "id o nome errati")
	check(result.table.images.playfield == table.images.playfield and result.table.elements.size() == table.elements.size(), "contenuto diverso")
	check(library.import_from(path + ".flipper").table.id != result.table.id, "due importazioni si sovrascrivono")
	var count := library.list().size()
	for text: String in ["{ rotto", "[]", JSON.stringify(table.merged({"images": {"playfield": "AAAA"}}, true)),
			JSON.stringify(table.merged({"images": {"altro": table.images.playfield}}, true)),
			JSON.stringify(table.merged({"rules": {"facile": {"balls": 99}}}, true)),
			JSON.stringify(table.merged({"finale": {"event": "kicker", "balls": 40}}, true))]:
		var file := FileAccess.open(FOLDER.path_join("cattivo.txt"), FileAccess.WRITE)
		file.store_string(text)
		file.close()
		check(not library.import_from(FOLDER.path_join("cattivo.txt")).ok, "accettato: %s" % text.left(80))
	var huge := FileAccess.open(FOLDER.path_join("enorme.bin"), FileAccess.WRITE)
	huge.store_buffer(PackedByteArray([32]).duplicate())
	huge.seek(TableLibrary.MAX_SHARED + 10)
	huge.store_8(32)
	huge.close()
	check(not library.import_from(FOLDER.path_join("enorme.bin")).ok, "file enorme accettato")
	check(library.list().size() == count, "un import fallito ha creato tavoli")


func test_editor_tabs_and_image() -> void:
	var library := _clean()
	var stage := Stage.new()
	tree.root.add_child(stage)
	stage.setup()
	var editor := TableEditor.new()
	tree.root.add_child(editor)
	editor.setup(library, library.load_table("ragno"), stage)
	await tree.process_frame
	for tab: String in ["aspetto", "gioco", "forma", "pezzi"]:
		editor.choose_tab(tab)
		await tree.process_frame
		await tree.process_frame
	editor.choose_tab("aspetto")
	editor.set_image(_picture(100, 200, "scelta.png"), "playfield")
	editor.set_image(FOLDER.path_join("manca.png"), "backbox")
	await tree.process_frame
	await tree.process_frame
	check(editor.model.table.images.has("playfield") and not editor.model.table.images.has("backbox"), "immagini errate")
	check(editor.saved and TableData.load_file(library.path_of(editor.model.table.id)).ok, "tavolo con immagine non salvato")
	editor.show_library()
	await tree.process_frame
	editor.import_table(FOLDER.path_join("manca.flipper"))
	check(editor.model.table.name.begins_with("Il Ragno"), "un import fallito ha cambiato tavolo")
	editor.queue_free()

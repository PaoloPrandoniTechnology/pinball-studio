extends Case
## Il pannello delle proprietà usato come l'utente: per ogni pezzo, ogni campo cambiato dal suo controllo arriva al tavolo.

const FOLDER := "user://test_tavoli_proprieta"


func _editor() -> Node:
	var main: Node = load("res://main.tscn").instantiate()
	DirAccess.remove_absolute("user://settings_test.cfg")
	main.menu.path = "user://settings_test.cfg"
	var library := TableLibrary.new(FOLDER)
	main.library = library
	tree.root.add_child(main)
	await tree.process_frame
	main.open_editor()
	await tree.process_frame
	main.editor.model.open(library.blank())
	main.editor.choose_tab("pezzi")
	await tree.process_frame
	return main


func _close(main: Node) -> void:
	main.editor.close()
	await tree.process_frame
	tree.paused = false
	main.queue_free()
	DirAccess.remove_absolute("user://settings_test.cfg")


## Il controllo della riga con quell'etichetta, dentro il pannello (anche nei gruppi chiusi).
func _control(panel: Node, name: String) -> Control:
	for label: Node in panel.find_children("*", "Label", true, false):
		if label.text == name and label.get_parent() is HBoxContainer:
			var row: Node = label.get_parent()
			return row.get_child(row.get_child_count() - 1)
	return null


func _select(editor: TableEditor, id: String) -> void:
	editor.model.selection.assign([id])
	editor.overlay.picked.emit()
	await tree.process_frame


func test_every_field_reaches_the_table() -> void:
	var main: Node = await _editor()
	var editor: TableEditor = main.editor
	for type: String in ElementOps.NAMES:
		var id := ""
		if type == "plunger":
			id = TableInfo.of_type(editor.model.table, "plunger")[0].id
		else:
			id = editor.model.add(type, Vector2(0.0, 0.4))
		check(id != "", "non aggiunto: " + type)
		if type == "lamp":
			check(editor.model.element(id).get("style") == "insert", "una luce nuova deve nascere rotonda")
		for f: Dictionary in PartFields.of(type):
			await _select(editor, id)
			var control := _control(editor._properties, f.name)
			check(control != null, "%s: manca il campo «%s»" % [type, f.name])
			if control == null:
				continue
			var e := editor.model.element(id)
			var expected: Variant = null
			if control is OptionButton:
				var menu := control as OptionButton
				if menu.item_count < 2:
					continue
				var pick := (menu.selected + 1) % menu.item_count
				# il valore dell'opzione: quello che il campo dichiara, o il primo diverso dall'attuale
				var options: Array = f.get("options", [])
				if f.get("color", false):
					options = EditorProperties.COLORS
					pick = 1 if menu.selected != 1 else 2
				elif options.is_empty():
					continue
				expected = options[pick][0]
				menu.select(pick)
				menu.item_selected.emit(pick)
			elif control is CheckBox:
				expected = not bool(PartFields.value(e, f.key))
				(control as CheckBox).button_pressed = expected
			elif control is NumberField:
				var field := control as NumberField
				var shown := lerpf(field.low, field.high, 0.37)
				field.put(shown)
				if f.get("rest", false):
					expected = "changed"
				else:
					expected = Units.store(field.value, f.unit)
			elif control is LineEdit:
				expected = "PROVA"
				(control as LineEdit).text = expected
				(control as LineEdit).text_submitted.emit(expected)
			await tree.process_frame
			e = editor.model.element(id)
			if expected is String and expected == "changed":
				check(e.has(f.key), "%s: «%s» non cambia" % [type, f.name])
			elif expected is float:
				check(is_equal_approx(float(e.get(f.key, NAN)), expected), "%s: «%s» = %s invece di %s" % [type, f.name, e.get(f.key), expected])
			elif expected != null:
				check(e.get(f.key) == expected, "%s: «%s» = %s invece di %s" % [type, f.name, e.get(f.key), expected])
			check(not e.has(str(expected)), "%s: «%s» scritto come chiave «%s»" % [type, f.name, expected])
	check(TableData.check(editor.model.table).ok, str(TableData.check(editor.model.table).errors))
	await _close(main)


## I campi del pannello che modificano qualcosa (non i gruppi pieghevoli).
func _inputs(panel: Node) -> Array[Control]:
	var out: Array[Control] = []
	for node: Node in panel.find_children("*", "Control", true, false):
		if (node is OptionButton or node is CheckBox or node is LineEdit or node is ColorPickerButton) and not _in_popup(node):
			out.append(node)
	return out


## Cambia il controllo come farebbe l'utente; falso se non c'è un altro valore da scegliere.
func _drive(control: Control) -> bool:
	if control is OptionButton:
		var menu := control as OptionButton
		if menu.item_count < 2:
			return false
		var pick := (menu.selected + 1) % menu.item_count
		menu.select(pick)
		menu.item_selected.emit(pick)
	elif control is CheckBox:
		(control as CheckBox).button_pressed = not (control as CheckBox).button_pressed
	elif control is NumberField:
		var field := control as NumberField
		var before := field.value
		field.put(lerpf(field.low, field.high, 0.37))
		if is_equal_approx(field.value, before):
			field.put(lerpf(field.low, field.high, 0.63))
	elif control is LineEdit:
		(control as LineEdit).text = "Prova %d" % randi_range(10, 99)
		(control as LineEdit).text_submitted.emit((control as LineEdit).text)
	elif control is ColorPickerButton:
		(control as ColorPickerButton).color = Color(randf(), 0.3, 0.6)
		(control as ColorPickerButton).popup_closed.emit()
	return true


func _label_of(control: Control) -> String:
	var row := control.get_parent()
	if row is HBoxContainer and row.get_child(0) is Label:
		return row.get_child(0).text
	return "%s in %s" % [control.get_class(), str(control.get_path()).get_slice("EditorProperties", 1)]


## Ogni campo del pannello, cambiato, deve cambiare il tavolo; ogni pulsante deve funzionare senza errori.
func _every_control(editor: TableEditor, where: String, skip: Array = []) -> void:
	var panel := editor._properties
	panel.rebuild()
	await tree.process_frame
	var count := _inputs(panel).size()
	for k in count:
		var list := _inputs(panel)
		if k >= list.size():
			break
		var control := list[k]
		var name := _label_of(control)
		if name in skip:
			continue
		var before := JSON.stringify(editor.model.table)
		if not _drive(control):
			continue
		await tree.process_frame
		check(JSON.stringify(editor.model.table) != before, "%s: «%s» non cambia il tavolo" % [where, name])


## Preme una volta il primo pulsante del pannello che inizia con `prefix`.
func _press(editor: TableEditor, prefix: String) -> void:
	for b: Node in editor._properties.find_children("*", "Button", true, false):
		if not (b is OptionButton or b is CheckBox or b is ColorPickerButton) and b.text.begins_with(prefix):
			b.pressed.emit()
			await tree.process_frame
			return
	check(false, "manca il pulsante «%s…»" % prefix)


func test_every_panel_control_works() -> void:
	var main: Node = await _editor()
	var editor: TableEditor = main.editor
	var model := editor.model
	# passo 1, Piano: misure, vetro, scarico, inclinazione e un punto del contorno
	editor.choose_step(1)
	editor.overlay.vertex = 2
	await _every_control(editor, "Piano", ["Modifica simmetrica"])
	await _press(editor, "Rendi")
	await _press(editor, "Scarico automatico")
	await _press(editor, "Elimina punto")
	# senza selezione: il nome del tavolo
	editor.choose_step(3)
	model.selection.clear()
	await _every_control(editor, "Tavolo")
	# rampa ed elevatore: quote dei punti e pulsanti del percorso
	for type: String in ["ramp", "lift"]:
		var id := model.add(type, Vector2(0.0, 0.0))
		await _select(editor, id)
		editor.overlay.ramp_point = 1
		await _every_control(editor, type)
		var points: int = model.element(id).path.size()
		await _press(editor, "Allunga")
		check(model.element(id).path.size() == points + 1, "%s: «Allunga di un punto» non aggiunge" % type)
		await _press(editor, "Togli")
		check(model.element(id).path.size() == points, "%s: «Togli il punto» non toglie" % type)
	# pulsanti di un pezzo
	var post := model.add("post", Vector2(1.0, 1.0))
	await _select(editor, post)
	var before: int = model.table.elements.size()
	await _press(editor, "Duplica")
	check(model.table.elements.size() == before + 1, "«Duplica» non copia")
	await _press(editor, "Copia speculare")
	check(model.table.elements.size() == before + 2, "«Copia speculare» non copia")
	await _press(editor, "Elimina")
	check(model.table.elements.size() == before + 1, "«Elimina» non toglie")
	# passo 5, Regole: missioni, finale, difficoltà
	editor.choose_step(5)
	model.selection.clear()
	editor._properties.rebuild()
	await _press(editor, "+ Nuova missione")
	check(model.table.get("missions", []).size() > 0, "«Nuova missione» non aggiunge")
	if model.table.get("finale", {}).is_empty():
		model.set_finale(true)
	await _every_control(editor, "Regole", ["Attivo"])
	await _press(editor, "Valori originali")
	check(not model.table.get("rules", {}).has("facile"), "«Valori originali» non ripristina")
	# passo 6, Aspetto: testi, colori, materiali, disegni sul piano
	editor.choose_step(6)
	model.selection.clear()
	editor._properties.rebuild()
	for motif: String in ["Ragnatela", "Raggiera", "Anello"]:
		await _press(editor, "+ " + motif)
	check(model.table.get("art", {}).get("motifs", []).size() >= 3, "i disegni sul piano non si aggiungono")
	await _every_control(editor, "Aspetto")
	var motifs: int = model.table.art.motifs.size()
	await _press(editor, "Elimina disegno")
	check(model.table.art.motifs.size() < motifs, "«Elimina disegno» non toglie")
	check(TableData.check(model.table).ok, str(TableData.check(model.table).errors))
	await _close(main)


func _in_popup(node: Node) -> bool:
	while node != null:
		if node is PopupMenu:
			return true
		node = node.get_parent()
	return false


## Ogni voce dei menu Modifica, Vista e Strumenti e ogni passo a sinistra si usano senza errori, con tre pezzi scelti.
func test_menus_and_steps() -> void:
	var main: Node = await _editor()
	var editor: TableEditor = main.editor
	var model := editor.model
	var ids := [model.add("post", Vector2(-1.0, 0.0)), model.add("post", Vector2(0.3, 0.5)), model.add("bumper", Vector2(1.0, 1.5))]
	var popups := editor.find_children("*", "PopupMenu", true, false).filter(func(p: Node) -> bool: return p.get_parent() is MenuBar)
	check(popups.size() == 4, "menu: %d invece di 4" % popups.size())
	for popup: PopupMenu in popups:
		if popup.name == "File":
			continue
		for i in popup.item_count:
			if popup.is_item_separator(i):
				continue
			# tre pezzi nuovi, sparsi, per ogni voce: allineati o tolti dalla voce prima non cambierebbero
			model.selection.assign(ids.filter(func(id: String) -> bool: return not model.element(id).is_empty()))
			model.delete_selected()
			ids = [model.add("post", Vector2(-1.0, 0.0)), model.add("post", Vector2(0.3, 0.5)), model.add("bumper", Vector2(1.0, 1.5))]
			model.selection.assign(ids)
			var before := JSON.stringify(model.table)
			popup.index_pressed.emit(i)
			await tree.process_frame
			var text := popup.get_item_text(i)
			if text.begins_with("Duplica") or text.begins_with("Copia") or text.begins_with("Elimina") or text.begins_with("Allinea") or text.begins_with("Distribuisci"):
				check(JSON.stringify(model.table) != before, "menu «%s» non cambia il tavolo" % text)
	for step in range(1, EditorSteps.STEPS.size() + 1):
		editor._steps[step - 1].pressed.emit()
		await tree.process_frame
		check(editor.step == step, "il passo %d non si apre" % step)
	await _close(main)

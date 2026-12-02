extends Case
## Esportazione costruttiva: disegno SVG e DXF in scala 1:1 (mm) e distinta dei pezzi in CSV.

const FOLDER := "user://test_export"


## Il tavolo nuovo (540 × 1080 mm, due angoli curvi) con un bumper in (-1,0; -2,3).
func _table() -> Dictionary:
	var table := TableLibrary.new(FOLDER).blank()
	table.elements.append({"id": "bumper-prova", "type": "bumper", "x": -1.0, "z": -2.3})
	return table


func test_svg_one_to_one() -> void:
	var table := _table()
	var svg := PlanExport.svg(table)
	check(svg.contains('width="540mm" height="1080mm" viewBox="0 0 540 1080"'), "foglio: " + svg.get_slice("\n", 1))
	for layer: String in Schematic.LAYERS:
		check(svg.contains('<g id="%s"' % layer), "manca il livello " + layer)
	# origine nell'angolo in alto a sinistra del tavolo, y verso il giocatore
	var rect := TableInfo.rect(table)
	var found := _svg_circles(svg).filter(func(c: Vector3) -> bool: return absf(c.z - 30.0) <= 0.05)
	check(found.size() == 1, "un cerchio da 30 mm (il bumper): %s" % [found])
	if found.size() == 1:
		var c: Vector3 = found[0]
		check(absf(c.x - (-1.0 - rect.position.x) * 100.0) <= 0.05 and absf(c.y - (-2.3 - rect.position.y) * 100.0) <= 0.05,
			"centro del bumper %s" % [c])


func test_dxf_units_layers() -> void:
	var table := _table()
	var pairs := _pairs(PlanExport.dxf(table))
	check(not pairs.is_empty(), "DXF illeggibile")
	if pairs.is_empty():
		return
	check(_header(pairs, "$INSUNITS") == "4", "unità: " + _header(pairs, "$INSUNITS"))
	check(_header(pairs, "$ACADVER") == "AC1021", "versione: " + _header(pairs, "$ACADVER"))
	# sezioni in ordine, fine del file, maniglie uniche e sotto $HANDSEED
	var sections: Array[String] = []
	for i in pairs.size() - 1:
		if pairs[i] == [0, "SECTION"]:
			sections.append(pairs[i + 1][1])
	check(sections == ["HEADER", "CLASSES", "TABLES", "BLOCKS", "ENTITIES", "OBJECTS"], "sezioni: %s" % [sections])
	check(pairs[-1] == [0, "EOF"], "il file non finisce con EOF")
	# maniglie degli oggetti: dopo l'intestazione, che con $HANDSEED dà la prossima libera
	var handles := {}
	for p: Array in pairs.slice(pairs.find([0, "ENDSEC"])):
		if p[0] in [5, 105]:
			check(not handles.has(p[1]), "maniglia ripetuta " + p[1])
			handles[p[1]] = true
	var seed := _header(pairs, "$HANDSEED").hex_to_int()
	check(handles.keys().all(func(h: String) -> bool: return h.hex_to_int() < seed), "$HANDSEED sotto una maniglia usata")
	var layers := _records(pairs, "LAYER")
	var types := _records(pairs, "LTYPE")
	for layer: String in Schematic.LAYERS:
		check(layers.has(layer), "manca il livello " + layer)
	var entities := _entities(pairs)
	for e: Dictionary in entities:
		check(layers.has(e[8][0]) and types.has(e.get(6, ["Continuous"])[0]), "entità %s su livello o tratto sconosciuto" % e[0])
	# il bumper sul livello PEZZI, centro in mm dall'angolo in basso a sinistra (y verso l'alto)
	var rect := TableInfo.rect(table)
	var found := entities.filter(func(e: Dictionary) -> bool:
		return e[0] == "CIRCLE" and e[8][0] == "PEZZI" and absf(float(e[40][0]) - 30.0) <= 0.05)
	check(found.size() == 1, "un cerchio da 30 mm su PEZZI: %d" % found.size())
	if found.size() == 1:
		var x := float(found[0][10][0])
		var y := float(found[0][20][0])
		check(absf(x - (-1.0 - rect.position.x) * 100.0) <= 0.05 and absf(y - (rect.end.y - -2.3) * 100.0) <= 0.05,
			"centro del bumper (%s, %s)" % [x, y])


func test_csv_parts() -> void:
	var table := _table()
	var lines := PlanExport.csv(table).strip_edges().split("\n")
	check(lines.size() == table.elements.size() + 1, "%d righe per %d pezzi" % [lines.size(), table.elements.size()])
	check(lines[0] == "Sigla;Tipo;X mm;Y mm;Angolo °;Misure principali;Note", "intestazione: " + lines[0])
	for line in lines:
		check(line.split(";").size() == 7, "colonne: " + line)
	var flipper := Array(lines).filter(func(l: String) -> bool: return l.begins_with("FL1;"))
	check(flipper.size() == 1 and flipper[0].contains("Lunghezza 74,0 mm"), "flipper: %s" % [flipper])
	check(flipper.size() == 1 and flipper[0].contains("da verificare"), "il foro del perno è tipico: %s" % [flipper])
	# X e Y in mm dall'angolo in basso a sinistra, come nel DXF
	var bumper := Array(lines).filter(func(l: String) -> bool: return l.begins_with("BU1;"))
	check(bumper.size() == 1 and bumper[0].begins_with("BU1;Bumper;170,0;770,0;"), "bumper: %s" % [bumper])


## Review Focus 4: testi con caratteri speciali e contorno con punti curvi.
func test_export_escapes_and_curves() -> void:
	var table := _table()
	table.name = 'Prova & <tavolo> "è"'
	table.elements.append({"id": "scritta-prova", "type": "label", "x": 0.0, "z": 0.0, "text": '& < > " è'})
	check(table.outline.any(func(p: Array) -> bool: return p.size() > 2 and p[2]), "il contorno di prova deve avere punti curvi")
	var svg := PlanExport.svg(table)
	check(svg.contains('>&amp; &lt; &gt; &quot; è</text>'), "testo della scritta nell'SVG")
	check(svg.contains("<title>Prova &amp; &lt;tavolo&gt; &quot;è&quot;</title>"), "titolo nell'SVG")
	check(_xml_ok(svg), "SVG non valido")
	# il contorno è quello del gioco, punto per punto
	var rect := TableInfo.rect(table)
	var outline := TableInfo.polygon(table)
	var polygon := RegEx.create_from_string('<polygon points="([^"]*)"').search(svg.get_slice('<g id="CONTORNO"', 1))
	var svg_points := polygon.get_string(1).split(" ") if polygon != null else PackedStringArray()
	check(svg_points.size() == outline.size(), "contorno SVG: %d punti, nel gioco %d" % [svg_points.size(), outline.size()])
	var contour := _entities(_pairs(PlanExport.dxf(table))).filter(func(e: Dictionary) -> bool:
		return e[0] == "LWPOLYLINE" and e[8][0] == "CONTORNO")
	check(contour.size() == 1 and contour[0][70][0] == "1" and contour[0][10].size() == outline.size(), "contorno DXF: %s" % [contour])
	if svg_points.size() == outline.size() and contour.size() == 1 and contour[0][10].size() == outline.size():
		for i in outline.size():
			var p := (outline[i] - rect.position) * 100.0
			var s := Vector2(float(svg_points[i].get_slice(",", 0)), float(svg_points[i].get_slice(",", 1)))
			var d := Vector2(float(contour[0][10][i]), (rect.size.y * 100.0) - float(contour[0][20][i]))
			check(s.distance_to(p) <= 0.01 and d.distance_to(p) <= 0.01, "punto %d: gioco %s, SVG %s, DXF %s" % [i, p, s, d])
	# i tre file: DXF in UTF-8 con il testo intatto, CSV con la firma UTF-8 per Excel
	DirAccess.make_dir_recursive_absolute(FOLDER)
	var written := PlanExport.write(table, FOLDER)
	check(written.size() == 3 and Array(written).all(func(p: String) -> bool: return FileAccess.file_exists(p)), "file: %s" % [written])
	for path: String in written:
		var bytes := FileAccess.get_file_as_bytes(path)
		match path.get_extension():
			"dxf":
				check(bytes.get_string_from_utf8().contains('\n& < > " è\n'), "DXF: testo della scritta")
			"csv":
				check(bytes.slice(0, 3) == PackedByteArray([0xEF, 0xBB, 0xBF]), "CSV senza firma UTF-8")
			"svg":
				check(bytes.get_string_from_utf8() == svg, "SVG scritto diverso")
	for file in DirAccess.get_files_at(FOLDER):
		DirAccess.remove_absolute(FOLDER.path_join(file))
	DirAccess.remove_absolute(FOLDER)


## L'esportazione si raggiunge dal menu File e dall'ultimo passo.
func test_export_from_editor() -> void:
	tree.root.size = Vector2i(1400, 900)
	var stage := Stage.new()
	tree.root.add_child(stage)
	stage.setup()
	var editor := TableEditor.new()
	tree.root.add_child(editor)
	var library := TableLibrary.new(FOLDER)
	editor.setup(library, library.blank(), stage)
	editor.choose_step(EditorSteps.STEPS.size())
	await tree.process_frame
	var palette: Array = editor._palette.get_children().map(func(b: Button) -> String: return b.text)
	check(palette.any(func(t: String) -> bool: return t.contains("SVG")), "passo 7: %s" % [palette])
	var menus := editor.find_children("File", "PopupMenu", true, false)
	var items: Array[String] = []
	if menus.size() == 1:
		var file: PopupMenu = menus[0]
		for i in file.item_count:
			items.append(file.get_item_text(i))
	check(items.any(func(t: String) -> bool: return t.contains("SVG")), "menu File: %s" % [items])
	editor.queue_free()
	stage.queue_free()
	await tree.process_frame
	for dir: String in [FOLDER.path_join("cestino"), FOLDER]:
		if DirAccess.dir_exists_absolute(dir):
			for file in DirAccess.get_files_at(dir):
				DirAccess.remove_absolute(dir.path_join(file))
			DirAccess.remove_absolute(dir)


# --- lettura dei file esportati ---

## Cerchi dell'SVG come (cx, cy, r).
func _svg_circles(svg: String) -> Array[Vector3]:
	var out: Array[Vector3] = []
	for m in RegEx.create_from_string('<circle cx="([-0-9.]+)" cy="([-0-9.]+)" r="([-0-9.]+)"').search_all(svg):
		out.append(Vector3(float(m.get_string(1)), float(m.get_string(2)), float(m.get_string(3))))
	return out


func _xml_ok(text: String) -> bool:
	var bare := text
	for entity: String in ["&amp;", "&lt;", "&gt;", "&quot;", "&apos;"]:
		bare = bare.replace(entity, "")
	if bare.contains("&"):
		return false
	var parser := XMLParser.new()
	if parser.open_buffer(text.to_utf8_buffer()) != OK:
		return false
	var depth := 0
	while true:
		var err := parser.read()
		if err == ERR_FILE_EOF:
			return depth == 0
		if err != OK:
			return false
		if parser.get_node_type() == XMLParser.NODE_ELEMENT and not parser.is_empty():
			depth += 1
		elif parser.get_node_type() == XMLParser.NODE_ELEMENT_END:
			depth -= 1
	return false


## Coppie [codice, valore] del DXF; vuoto se le righe non sono coppie con un codice intero.
func _pairs(dxf: String) -> Array[Array]:
	var lines := dxf.replace("\r", "").trim_suffix("\n").split("\n")
	var out: Array[Array] = []
	if lines.size() % 2 != 0:
		return out
	for i in range(0, lines.size(), 2):
		if not lines[i].strip_edges().is_valid_int():
			out.clear()
			return out
		out.append([lines[i].strip_edges().to_int(), lines[i + 1]])
	return out


func _header(pairs: Array[Array], name: String) -> String:
	for i in pairs.size() - 1:
		if pairs[i] == [9, name]:
			return str(pairs[i + 1][1])
	return ""


## Nomi dei record di una tabella (LAYER, LTYPE…).
func _records(pairs: Array[Array], kind: String) -> Array[String]:
	var out: Array[String] = []
	for i in pairs.size():
		if pairs[i] == [0, kind]:
			for k in range(i + 1, pairs.size()):
				if pairs[k][0] == 0:
					break
				if pairs[k][0] == 2:
					out.append(pairs[k][1])
					break
	return out


## Entità della sezione ENTITIES come {0: tipo, codice: [valori]}.
func _entities(pairs: Array[Array]) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var inside := false
	for i in pairs.size():
		var p: Array = pairs[i]
		if p == [2, "ENTITIES"] and i > 0 and pairs[i - 1] == [0, "SECTION"]:
			inside = true
		elif inside and p == [0, "ENDSEC"]:
			break
		elif inside and p[0] == 0:
			out.append({0: p[1]})
		elif inside and not out.is_empty():
			if not out[-1].has(p[0]):
				out[-1][p[0]] = []
			out[-1][p[0]].append(p[1])
	return out

class_name PlanExport
extends RefCounted
## Il disegno tecnico del tavolo (`Schematic`) in file per chi lo costruisce: SVG e DXF in scala 1:1 con le misure in
## mm, distinta dei pezzi in CSV per Excel («;» e virgola decimale). SVG: origine nell'angolo in alto a sinistra del
## tavolo, y verso il giocatore. DXF e distinta: origine nell'angolo in basso a sinistra (lato del giocatore), y in su.

const MM := 100.0
## colore dei livelli: SVG e numero di colore DXF
const COLORS := {"CONTORNO": ["#000000", 7], "FORI": ["#ff0000", 1], "PEZZI": ["#0000ff", 5], "TESTI": ["#808080", 8]}
## campi riportati nelle note della distinta
const NOTE_KEYS := ["material", "style", "shape", "drop", "text"]
const CSV_HEADER := "Sigla;Tipo;X mm;Y mm;Angolo °;Misure principali;Note"
## record dello spazio modello, proprietario delle entità del DXF
const MODEL := "1C"


static func svg(table: Dictionary) -> String:
	var rect := TableInfo.rect(table)
	var at := func(p: Vector2) -> Vector2: return (p - rect.position) * MM
	var w := _n(rect.size.x * MM)
	var h := _n(rect.size.y * MM)
	var out := PackedStringArray([
		'<?xml version="1.0" encoding="UTF-8"?>',
		('<svg xmlns="http://www.w3.org/2000/svg" xmlns:inkscape="http://www.inkscape.org/namespaces/inkscape" ' +
			'width="%smm" height="%smm" viewBox="0 0 %s %s">') % [w, h, w, h],
		"<title>%s</title>" % _xml(table.get("name", "")),
	])
	var drawing := _drawing(table)
	for layer: String in Schematic.LAYERS:
		var color: String = COLORS[layer][0]
		out.append('<g id="%s" inkscape:groupmode="layer" inkscape:label="%s" fill="none" stroke="%s" stroke-width="0.2">'
			% [layer, layer, color])
		for s: Dictionary in drawing:
			if s.layer != layer:
				continue
			# fori con un diametro tipico, da verificare sui pezzi veri: tratteggiati
			var dash := ' stroke-dasharray="2 1"' if s.get("check", false) else ""
			if s.has("circle"):
				var c: Vector2 = at.call(s.circle)
				out.append('<circle cx="%s" cy="%s" r="%s"%s/>' % [_n(c.x), _n(c.y), _n(s.r * MM), dash])
			elif s.has("poly"):
				var points := PackedStringArray()
				for p: Vector2 in s.poly:
					var q: Vector2 = at.call(p)
					points.append("%s,%s" % [_n(q.x), _n(q.y)])
				out.append('<%s points="%s"%s/>' % ["polygon" if s.closed else "polyline", " ".join(points), dash])
			elif _clean(s.text) != "":
				var t: Vector2 = at.call(s.at)
				out.append(('<text x="%s" y="%s" dy="0.35em" font-size="%s" font-family="sans-serif" text-anchor="middle" ' +
					'fill="%s" stroke="none">%s</text>') % [_n(t.x), _n(t.y), _n(s.size * MM), color, _xml(s.text)])
		out.append("</g>")
	out.append("</svg>")
	return "\n".join(out) + "\n"


## DXF 2007 (testi in UTF-8) con la struttura completa che AutoCAD richiede: tabelle, blocchi e dizionario radice.
static func dxf(table: Dictionary) -> String:
	var rect := TableInfo.rect(table)
	var w := rect.size.x * MM
	var h := rect.size.y * MM
	var at := func(p: Vector2) -> Vector2: return Vector2(p.x - rect.position.x, rect.end.y - p.y) * MM
	var entities := []
	var handle := 0x100
	for s: Dictionary in _drawing(table):
		var head := [5, "%X" % handle, 330, MODEL, 100, "AcDbEntity", 8, s.layer]
		if s.get("check", false):
			head += [6, "DASHED"]
		if s.has("circle"):
			var c: Vector2 = at.call(s.circle)
			entities += [0, "CIRCLE"] + head + [100, "AcDbCircle", 10, c.x, 20, c.y, 30, 0.0, 40, s.r * MM]
		elif s.has("poly"):
			var list := [0, "LWPOLYLINE"] + head + [100, "AcDbPolyline", 90, s.poly.size(), 70, 1 if s.closed else 0]
			for p: Vector2 in s.poly:
				var q: Vector2 = at.call(p)
				list += [10, q.x, 20, q.y]
			entities += list
		elif _clean(s.text) != "":
			var text := _clean(s.text)
			var t: Vector2 = at.call(s.at)
			var size: float = s.size * MM
			# centrato sul punto 11; il punto 10 (inizio stimato) serve a chi ignora l'allineamento
			var start := t - Vector2(0.3 * size * text.length(), 0.35 * size)
			entities += [0, "TEXT"] + head + [100, "AcDbText", 10, start.x, 20, start.y, 30, 0.0, 40, size, 1, text,
				72, 1, 11, t.x, 21, t.y, 31, 0.0, 100, "AcDbText", 73, 2]
		else:
			continue
		handle += 1
	var out := PackedStringArray()
	_put(out, [0, "SECTION", 2, "HEADER", 9, "$ACADVER", 1, "AC1021", 9, "$DWGCODEPAGE", 3, "ANSI_1252",
		9, "$INSBASE", 10, 0.0, 20, 0.0, 30, 0.0, 9, "$EXTMIN", 10, 0.0, 20, 0.0, 30, 0.0, 9, "$EXTMAX", 10, w, 20, h, 30, 0.0,
		9, "$LIMMIN", 10, 0.0, 20, 0.0, 9, "$LIMMAX", 10, w, 20, h, 9, "$INSUNITS", 70, 4, 9, "$MEASUREMENT", 70, 1,
		9, "$HANDSEED", 5, "%X" % handle, 0, "ENDSEC", 0, "SECTION", 2, "CLASSES", 0, "ENDSEC", 0, "SECTION", 2, "TABLES"])
	# vista iniziale: tutto il tavolo
	_symbols(out, "VPORT", "8", [["22", "AcDbViewportTableRecord", [2, "*Active", 70, 0, 10, 0.0, 20, 0.0, 11, 1.0, 21, 1.0,
		12, w / 2.0, 22, h / 2.0, 13, 0.0, 23, 0.0, 14, 10.0, 24, 10.0, 15, 10.0, 25, 10.0, 16, 0.0, 26, 0.0, 36, 1.0,
		17, 0.0, 27, 0.0, 37, 0.0, 40, maxf(h, w / 1.5) * 1.05, 41, 1.5, 42, 50.0, 43, 0.0, 44, 0.0, 50, 0.0, 51, 0.0,
		71, 0, 72, 100, 73, 1, 74, 3, 75, 0, 76, 0, 77, 0, 78, 0]]])
	var solid := [72, 65, 73, 0, 40, 0.0]
	_symbols(out, "LTYPE", "5", [["15", "AcDbLinetypeTableRecord", [2, "ByBlock", 70, 0, 3, ""] + solid],
		["16", "AcDbLinetypeTableRecord", [2, "ByLayer", 70, 0, 3, ""] + solid],
		["17", "AcDbLinetypeTableRecord", [2, "Continuous", 70, 0, 3, "Solid line"] + solid],
		["18", "AcDbLinetypeTableRecord", [2, "DASHED", 70, 0, 3, "Dashed __ __ __", 72, 65, 73, 2, 40, 3.0,
			49, 2.0, 74, 0, 49, -1.0, 74, 0]]])
	var layers := [["10", "AcDbLayerTableRecord", [2, "0", 70, 0, 62, 7, 6, "Continuous"]]]
	for i in Schematic.LAYERS.size():
		var name: String = Schematic.LAYERS[i]
		layers.append(["%X" % (0x11 + i), "AcDbLayerTableRecord", [2, name, 70, 0, 62, COLORS[name][1], 6, "Continuous"]])
	_symbols(out, "LAYER", "2", layers)
	_symbols(out, "STYLE", "3", [["19", "AcDbTextStyleTableRecord", [2, "Standard", 70, 0, 40, 0.0, 41, 1.0, 50, 0.0, 71, 0,
		42, 2.5, 3, "txt", 4, ""]]])
	_symbols(out, "VIEW", "6", [])
	_symbols(out, "UCS", "7", [])
	_symbols(out, "APPID", "9", [["1A", "AcDbRegAppTableRecord", [2, "ACAD", 70, 0]]])
	_symbols(out, "DIMSTYLE", "A", [["1B", "AcDbDimStyleTableRecord", [2, "Standard", 70, 0]]])
	_symbols(out, "BLOCK_RECORD", "1", [[MODEL, "AcDbBlockTableRecord", [2, "*Model_Space"]],
		["1D", "AcDbBlockTableRecord", [2, "*Paper_Space"]]])
	_put(out, [0, "ENDSEC", 0, "SECTION", 2, "BLOCKS"])
	for b: Array in [["1E", "1F", MODEL, "*Model_Space", []], ["20", "21", "1D", "*Paper_Space", [67, 1]]]:
		_put(out, [0, "BLOCK", 5, b[0], 330, b[2], 100, "AcDbEntity"] + b[4] + [8, "0", 100, "AcDbBlockBegin", 2, b[3],
			70, 0, 10, 0.0, 20, 0.0, 30, 0.0, 3, b[3], 1, ""])
		_put(out, [0, "ENDBLK", 5, b[1], 330, b[2], 100, "AcDbEntity"] + b[4] + [8, "0", 100, "AcDbBlockEnd"])
	_put(out, [0, "ENDSEC", 0, "SECTION", 2, "ENTITIES"] + entities + [0, "ENDSEC", 0, "SECTION", 2, "OBJECTS",
		0, "DICTIONARY", 5, "C", 330, "0", 100, "AcDbDictionary", 281, 1, 3, "ACAD_GROUP", 350, "D",
		0, "DICTIONARY", 5, "D", 330, "C", 100, "AcDbDictionary", 281, 1, 0, "ENDSEC", 0, "EOF"])
	return "\n".join(out) + "\n"


## Una riga per pezzo: sigla, tipo, posizione e angolo, misure principali, note (materiale, stile, fori da verificare).
static func csv(table: Dictionary) -> String:
	var rect := TableInfo.rect(table)
	var rows := PackedStringArray([CSV_HEADER])
	for e: Dictionary in table.elements:
		var at := ElementOps.anchor(e)
		var fields := PartFields.of(e.type)
		var angle := ""
		var sizes := PackedStringArray()
		var notes := PackedStringArray()
		if e.has("x1"):
			var a := Vector2(e.x1, e.z1)
			var b := Vector2(e.x2, e.z2)
			angle = Units.format(rad_to_deg(atan2(a.y - b.y, b.x - a.x)), 1)
			sizes.append("Lunghezza " + Units.text(a.distance_to(b), "mm"))
		elif fields.any(func(f: Dictionary) -> bool: return f.key == "angle"):
			angle = Units.format(float(PartFields.value(e, "angle")), 1)
		if e.has("path"):
			sizes.append("Percorso " + Units.text(_length(e.path), "mm"))
		for f: Dictionary in fields:
			var value: Variant = PartFields.value(e, f.key)
			if f.group == "Misure":
				sizes.append("%s %s" % [f.name, Units.text(float(value), f.unit)])
			elif not f.key in NOTE_KEYS:
				continue
			elif f.has("options"):
				for option: Array in f.options:
					if option[0] == value:
						notes.append("%s: %s" % [f.name, option[1]])
			elif f.get("bool", false):
				if value:
					notes.append(f.name)
			else:
				notes.append("%s: «%s»" % [f.name, _clean(value)])
		if Schematic.shapes(table, e).any(func(s: Dictionary) -> bool: return s.get("check", false)):
			notes.append("fori tipici da verificare")
		rows.append(";".join([Schematic.tag(table, e), ElementOps.NAMES.get(e.type, e.type),
			Units.format((at.x - rect.position.x) * MM, 1), Units.format((rect.end.y - at.y) * MM, 1), angle,
			_cell(" · ".join(sizes)), _cell(", ".join(notes))]))
	return "\n".join(rows) + "\n"


## Scrive disegno SVG, DXF e distinta nella cartella; restituisce i file scritti.
static func write(table: Dictionary, folder: String) -> PackedStringArray:
	var base := str(table.get("name", "")).validate_filename().strip_edges()
	if base == "":
		base = "flipper"
	# la firma UTF-8 fa leggere a Excel accenti e «°»
	var files := {base + ".svg": svg(table), base + ".dxf": dxf(table), base + " distinta.csv": "﻿" + csv(table)}
	var written := PackedStringArray()
	for name: String in files:
		var path := folder.path_join(name)
		var file := FileAccess.open(path, FileAccess.WRITE)
		if file != null and file.store_string(files[name]):
			written.append(path)
	return written


## Contorno e forme di tutti i pezzi, nell'ordine del tavolo.
static func _drawing(table: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = [{"layer": "CONTORNO", "poly": Schematic.outline(table), "closed": true}]
	for e: Dictionary in table.elements:
		out.append_array(Schematic.shapes(table, e))
	return out


## Una tabella dei simboli del DXF: `records` sono [maniglia, sottoclasse, coppie del record].
static func _symbols(out: PackedStringArray, name: String, handle: String, records: Array) -> void:
	_put(out, [0, "TABLE", 2, name, 5, handle, 330, "0", 100, "AcDbSymbolTable", 70, records.size()])
	if name == "DIMSTYLE":
		_put(out, [100, "AcDbDimStyleTable", 71, records.size()])
		for r: Array in records:
			_put(out, [340, r[0]])
	for r: Array in records:
		# i record DIMSTYLE hanno la maniglia nel codice 105
		_put(out, [0, name, 105 if name == "DIMSTYLE" else 5, r[0], 330, handle, 100, "AcDbSymbolTableRecord", 100, r[1]] + r[2])
	_put(out, [0, "ENDTAB"])


## Coppie codice/valore del DXF; i decimali sempre con il punto e tre cifre.
static func _put(out: PackedStringArray, pairs: Array) -> void:
	for i in range(0, pairs.size(), 2):
		out.append("%3d" % pairs[i])
		var value: Variant = pairs[i + 1]
		out.append("%.3f" % value if value is float else str(value))


static func _length(path: Array) -> float:
	var total := 0.0
	for i in range(1, path.size()):
		total += Vector3(path[i][0], path[i][1], path[i][2]).distance_to(Vector3(path[i - 1][0], path[i - 1][1], path[i - 1][2]))
	return total


## Numero per l'SVG: centesimi di mm, senza zeri inutili.
static func _n(value: float) -> String:
	var text := ("%.2f" % value).rstrip("0").trim_suffix(".")
	return "0" if text == "-0" else text


## Testo su una riga: i caratteri di controllo (a capo compreso) diventano spazi.
static func _clean(text: Variant) -> String:
	var out := str(text)
	for code in range(1, 32):
		out = out.replace(char(code), " ")
	return out


static func _xml(text: Variant) -> String:
	return _clean(text).xml_escape(true)


## Cella CSV: tra virgolette se contiene «;» o virgolette.
static func _cell(text: String) -> String:
	if text.contains(";") or text.contains("\""):
		return "\"%s\"" % text.replace("\"", "\"\"")
	return text

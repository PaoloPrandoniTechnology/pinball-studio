class_name TableData
extends RefCounted
## Formato tavolo versione 4: lettura e validazione di dati non fidati; i file 2 e 3 si convertono.

const VERSION := 4
const MAX_ELEMENTS := 400
const MAX_MISSIONS := 4
const MAX_MOTIFS := 12
## per tipo: numeri obbligatori, poi eventuale lista di punti [nome, componenti, minimo]
const TYPES := {
	"flipper": [["x", "z"], []],
	"plunger": [["x", "z"], []],
	"wall": [["x1", "z1", "x2", "z2"], []],
	"gate": [["x1", "z1", "x2", "z2"], []],
	"bumper": [["x", "z"], []],
	"sling": [[], ["points", 2, 3]],
	"target": [["x", "z"], []],
	"rollover": [["x", "z"], []],
	"kicker": [["x", "z"], []],
	"spinner": [["x", "z"], []],
	"magnet": [["x", "z"], []],
	"lamp": [["x", "z"], []],
	"ramp": [[], ["path", 3, 2]],
	"label": [["x", "z"], []],
	"emblem": [["x", "z"], []],
	"lift": [["x", "z"], ["path", 3, 1]],
	"post": [["x", "z"], []],
	"kickback": [["x", "z"], []],
}
## campi numerici facoltativi e loro intervallo
const RANGES := {
	"angle": [-360.0, 360.0], "radius": [0.04, 1.2], "width": [0.1, 2.0], "mouth": [0.2, 2.0], "eject": [-360.0, 360.0],
	"power": [1.0, 20.0], "score": [0.0, 1000000.0], "force": [1.0, 20.0], "thickness": [0.02, 0.5], "bounce": [0.0, 1.0], "height": [0.02, 0.6], "size": [0.05, 4.0],
	# flipper (la lunghezza accetta tutto ciò che il formato 3 permetteva: size × lunghezza della modalità)
	"length": [0.02, 4.5], "stroke": [20.0, 90.0], "up_time": [0.01, 0.3], "down_time": [0.01, 0.5],
	"base_radius": [0.06, 0.25], "tip_radius": [0.03, 0.15], "friction": [0.0, 1.5],
	# lanciatore (unità al secondo), buca, magnete, kickback, girandola, bersaglio
	"launch_min": [2.0, 50.0], "launch_max": [2.0, 50.0], "hold": [0.0, 10.0], "travel": [0.0, 10.0],
	"reach": [0.15, 1.0], "recharge": [0.0, 60.0], "drag": [0.5, 30.0], "reset": [0.2, 30.0],
	# rampe ed elevatore
	"wall": [0.1, 0.6], "top": [0.4, 2.8], "rpm": [10.0, 600.0], "pitch": [0.3, 1.0],
}
## valori ammessi dei campi a scelta, per tipo
const CHOICES := {
	"lamp": {"style": ["insert", "arrow", "bulb", "flasher"], "state": ["on", "blink", "off"],
		"flash": ["", "bumper", "sling", "target", "rollover", "kicker", "spinner", "magnet", "ramp", "lift", "kickback",
			"multiball", "bank", "lanes", "mission_done"]},
	"ramp": {"style": ["plastic", "wire"]},
	"lift": {"style": ["plastic", "wire"]},
	"wall": {"material": ["metal", "rubber", "plastic", "wood"]},
}
## lunghezze dei flipper nel formato 3 (size × questo valore), per convertire senza cambiare il gioco
const LEGACY_FLIPPER := {"facile": 0.82, "classica": 0.74}
const TEXT_FIELDS := ["text", "group", "side", "mission", "color", "only", "shape", "style", "state", "flash", "material", "to"]


static func parse(text: String) -> Dictionary:
	var json := JSON.new()
	if json.parse(text) != OK:
		return _fail(["JSON non valido alla riga %d: %s" % [json.get_error_line(), json.get_error_message()]])
	return check(json.data)


## Valida un tavolo già letto; i file versione 2 vengono convertiti.
static func check(data: Variant) -> Dictionary:
	if not data is Dictionary:
		return _fail(["Il file non contiene un tavolo."])
	if data.get("version") == 2 or data.get("version") == 2.0:
		data = _upgrade(data)
	if data.get("version") == 3 or data.get("version") == 3.0:
		data = _v3_to_v4(data)
	if data.get("version") != VERSION and data.get("version") != float(VERSION):
		return _fail(["Versione non supportata (attesa: %d)." % VERSION])
	var errors: Array[String] = []
	for key in ["id", "name"]:
		if not _text(data.get(key), 1, 80):
			errors.append("%s: testo richiesto (massimo 80 caratteri)." % key)
	if _text(data.get("id"), 1, 80) and data.id != str(data.id).validate_filename():
		errors.append("id: contiene caratteri non ammessi.")
	_points(data.get("outline"), 2, 3, 3, "outline", errors)
	_check_theme(data.get("theme", {}), errors)
	_check_art(data.get("art", {}), errors)
	_check_missions(data, errors)
	_check_images(data.get("images", {}), errors)
	_check_rules(data.get("rules", {}), errors)
	if data.has("glass") and not _within(data.glass, 0.6, 3.0):
		errors.append("glass: altezza del vetro tra 0,6 e 3 richiesta.")
	if data.has("drain") and not _number(data.drain):
		errors.append("drain: numero richiesto.")
	var elements: Variant = data.get("elements")
	if not elements is Array:
		errors.append("elements: lista richiesta.")
		return _fail(errors)
	if elements.size() > MAX_ELEMENTS:
		return _fail(["Troppi elementi (massimo %d)." % MAX_ELEMENTS])
	var ids := {}
	var counts := {}
	for i in elements.size():
		var e: Variant = elements[i]
		var at := "elements[%d]" % i
		if not e is Dictionary or not e.get("type") is String or not TYPES.has(e.type):
			errors.append("%s: tipo sconosciuto." % at)
			continue
		var id: Variant = e.get("id")
		if not _text(id, 1, 80) or ids.has(id):
			errors.append("%s: id mancante o duplicato." % at)
		else:
			ids[id] = true
		counts[e.type] = counts.get(e.type, 0) + 1
		for key in TYPES[e.type][0]:
			if not _number(e.get(key)):
				errors.append("%s.%s: numero richiesto." % [at, key])
		var list: Array = TYPES[e.type][1]
		if not list.is_empty():
			_points(e.get(list[0]), list[1], list[1], list[2], "%s.%s" % [at, list[0]], errors)
		for key: String in RANGES:
			if e.has(key) and not ((e[key] is float or e[key] is int) and e[key] >= RANGES[key][0] and e[key] <= RANGES[key][1]):
				errors.append("%s.%s: numero tra %s e %s richiesto." % [at, key, RANGES[key][0], RANGES[key][1]])
		for key: String in TEXT_FIELDS:
			if e.has(key) and not _text(e[key], 0, 60):
				errors.append("%s.%s: testo richiesto." % [at, key])
		var choices: Dictionary = CHOICES.get(e.type, {})
		for key: String in choices:
			if e.has(key) and not choices[key].has(e[key]):
				errors.append("%s.%s: valore non ammesso." % [at, key])
		for key: String in ["drop", "arrow"]:
			if e.has(key) and not e[key] is bool:
				errors.append("%s.%s: vero o falso richiesto." % [at, key])
	if counts.get("flipper", 0) < 1:
		errors.append("Il tavolo non ha flipper.")
	if counts.get("plunger", 0) != 1:
		errors.append("Serve esattamente un lanciatore.")
	if not errors.is_empty():
		return _fail(errors.slice(0, 8))
	return {"ok": true, "table": data, "errors": errors}


static func load_file(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return _fail(["File non trovato: %s" % path])
	return parse(FileAccess.get_file_as_string(path))


static func _upgrade(old: Dictionary) -> Dictionary:
	var table := old.duplicate(true)
	table.version = 3
	table.theme = {"title": str(old.get("name", "FLIPPER"))}
	table.art = {"motifs": []}
	table.missions = []
	table.finale = {}
	return table


## v3 → v4: il flipper ha una lunghezza propria (quella della Classica di prima) e l'Allenamento la allunga
## di un fattore; la luce a freccia diventa uno stile. Dati sbagliati restano tali: li segnala il controllo.
static func _v3_to_v4(old: Dictionary) -> Dictionary:
	var table := old.duplicate(true)
	table.version = 4
	var rules: Variant = table.get("rules", {})
	var lengths := {}
	for id: String in LEGACY_FLIPPER:
		var custom: Variant = rules.get(id) if rules is Dictionary else null
		var value: Variant = custom.get("flipper_length") if custom is Dictionary else null
		# il gioco limitava già il valore a [0,55; 1,1]
		lengths[id] = clampf(float(value), 0.55, 1.1) if _number(value) else float(LEGACY_FLIPPER[id])
		if custom is Dictionary:
			custom.erase("flipper_length")
			if custom.is_empty():
				rules.erase(id)
	if rules is Dictionary and (lengths.facile != LEGACY_FLIPPER.facile or lengths.classica != LEGACY_FLIPPER.classica):
		if not rules.get("facile") is Dictionary:
			rules.facile = {}
		rules.facile.flipper_scale = lengths.facile / lengths.classica
	if table.get("elements") is Array:
		for e: Variant in table.elements:
			if not e is Dictionary:
				continue
			if e.get("type") == "flipper":
				var size: Variant = e.get("size", 1.0)
				e.length = (float(size) if _number(size) else 1.0) * lengths.classica
				e.erase("size")
			elif e.get("type") == "lamp" and e.has("arrow"):
				if e.arrow is bool and e.arrow:
					e.style = "arrow"
				e.erase("arrow")
	return table


static func _check_theme(theme: Variant, errors: Array[String]) -> void:
	if not theme is Dictionary:
		errors.append("theme: oggetto richiesto.")
		return
	for key in ["title", "subtitle", "emblem", "background"]:
		if theme.has(key) and not _text(theme[key], 0, 60):
			errors.append("theme.%s: testo troppo lungo o non valido." % key)
	for key in ["colors", "texts", "materials"]:
		var group: Variant = theme.get(key, {})
		if not group is Dictionary or not group.values().all(func(v: Variant) -> bool: return _text(v, 0, 120)):
			errors.append("theme.%s: testi richiesti." % key)


static func _check_art(art: Variant, errors: Array[String]) -> void:
	if not art is Dictionary or not art.get("motifs", []) is Array or art.get("motifs", []).size() > MAX_MOTIFS:
		errors.append("art: elenco di al massimo %d motivi richiesto." % MAX_MOTIFS)
		return
	for m: Variant in art.get("motifs", []):
		if not m is Dictionary or not ["web", "rays", "ring"].has(m.get("type")) \
				or not ["x", "z", "radius"].all(func(k: String) -> bool: return _number(m.get(k))) \
				or not ["count", "gap"].all(func(k: String) -> bool: return not m.has(k) or (_number(m[k]) and m[k] > 0.0)) \
				or (m.has("color") and not _text(m.color, 0, 20)):
			errors.append("art: motivo non valido.")
			return


static func _check_missions(data: Dictionary, errors: Array[String]) -> void:
	var missions: Variant = data.get("missions", [])
	if not missions is Array or missions.size() > MAX_MISSIONS:
		errors.append("missions: al massimo %d." % MAX_MISSIONS)
		return
	var ids := {}
	for m: Variant in missions:
		if not m is Dictionary or not _text(m.get("id"), 1, 40) or ids.has(m.get("id")) or m.get("id") == "finale" \
				or not Missions.EVENTS.has(m.get("event")) \
				or not ["easy", "classic"].all(func(k: String) -> bool: return not m.has(k) or (_number(m[k]) and m[k] >= 1 and m[k] <= 50)) \
				or not ["name", "hint"].all(func(k: String) -> bool: return not m.has(k) or _text(m[k], 0, 120)):
			errors.append("missions: missione non valida.")
			return
		ids[m.id] = true
	var finale: Variant = data.get("finale", {})
	if not finale is Dictionary or (not finale.is_empty() and not Missions.EVENTS.has(finale.get("event"))) \
			or (finale is Dictionary and ["name", "hint"].any(func(k: String) -> bool: return finale.has(k) and not _text(finale[k], 0, 120))) \
			or (finale is Dictionary and finale.has("balls") and not _within(finale.balls, 2, 6)):
		errors.append("finale: non valido.")


static func _check_images(images: Variant, errors: Array[String]) -> void:
	if not images is Dictionary:
		errors.append("images: oggetto richiesto.")
		return
	for key: Variant in images:
		if not ImageCodec.SLOTS.has(key) or not images[key] is String or ImageCodec.texture(images[key]) == null:
			errors.append("images: immagine «%s» non valida." % str(key).left(30))


static func _check_rules(rules: Variant, errors: Array[String]) -> void:
	if not rules is Dictionary:
		errors.append("rules: oggetto richiesto.")
		return
	for mode: Variant in rules:
		var values: Variant = rules[mode]
		if not Modes.ALL.has(mode) or not values is Dictionary \
				or not values.keys().all(func(k: Variant) -> bool: return Modes.LIMITS.has(k) and _within(values[k], Modes.LIMITS[k][0], Modes.LIMITS[k][1])):
			errors.append("rules: valori non validi.")
			return


static func _within(v: Variant, low: float, high: float) -> bool:
	return (v is float or v is int) and v >= low and v <= high


static func _fail(errors: Array) -> Dictionary:
	var typed: Array[String] = []
	typed.assign(errors)
	return {"ok": false, "table": {}, "errors": typed}


static func _number(v: Variant) -> bool:
	return (v is float or v is int) and is_finite(v) and absf(v) <= 1000.0


static func _text(v: Variant, minimum: int, maximum: int) -> bool:
	return v is String and v.length() >= minimum and v.length() <= maximum


static func _points(v: Variant, size: int, max_size: int, minimum: int, at: String, errors: Array[String]) -> void:
	if not v is Array or v.size() < minimum or v.size() > 200:
		errors.append("%s: da %d a 200 punti." % [at, minimum])
		return
	for p: Variant in v:
		if not p is Array or p.size() < size or p.size() > max_size or not p.all(_number):
			errors.append("%s: punto non valido." % at)
			return

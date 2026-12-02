class_name TableLibrary
extends RefCounted
## I tavoli salvati. Quelli inclusi nel gioco sono di sola lettura: modificandoli se ne crea una copia.

const BUILTIN := "res://table/tables"
const EXTENSION := "flipper"
const MAX_SHARED := 12_000_000

var folder := "user://tavoli"
var warning := ""


func _init(p_folder := "user://tavoli") -> void:
	folder = p_folder


## Al primo avvio della versione 2 copia tavoli e impostazioni della 1 (`v1`), che resta intatta. La modalità
## non si copia: la 2 parte in Simulazione. Restituisce i file copiati; 0 se la 2 ha già dati suoi o la 1 non c'è.
static func copy_from_v1(v1: String, to := "user://") -> int:
	var tables := to.path_join("tavoli")
	var settings := to.path_join("settings.cfg")
	if FileAccess.file_exists(settings) or (DirAccess.dir_exists_absolute(tables) and not DirAccess.get_files_at(tables).is_empty()):
		return 0
	var copied := 0
	var old_tables := v1.path_join("tavoli")
	if DirAccess.dir_exists_absolute(old_tables):
		DirAccess.make_dir_recursive_absolute(tables)
		for file in DirAccess.get_files_at(old_tables):
			if DirAccess.copy_absolute(old_tables.path_join(file), tables.path_join(file)) == OK:
				copied += 1
	var old_settings := ConfigFile.new()
	if old_settings.load(v1.path_join("settings.cfg")) == OK:
		if old_settings.has_section_key("settings", "mode"):
			old_settings.erase_section_key("settings", "mode")
		if old_settings.save(settings) == OK:
			copied += 1
	return copied


## Voci {id, name, path, builtin, ok}; un file illeggibile resta in elenco e non viene toccato.
func list() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for builtin in [true, false]:
		var dir: String = BUILTIN if builtin else folder
		if not DirAccess.dir_exists_absolute(dir):
			continue
		var files := Array(DirAccess.get_files_at(dir))
		files.sort()
		for file: String in files:
			if not file.ends_with(".json"):
				continue
			var path := dir.path_join(file)
			var result := TableData.load_file(path)
			out.append({
				"id": result.table.id if result.ok else file.get_basename(),
				"name": result.table.name if result.ok else "%s (illeggibile)" % file,
				"path": path, "builtin": builtin, "ok": result.ok,
			})
	return out


## Il tavolo con quell'id, oppure il primo disponibile.
func load_table(id: String) -> Dictionary:
	var entries := list().filter(func(e: Dictionary) -> bool: return e.ok)
	for entry: Dictionary in entries:
		if entry.id == id:
			return TableData.load_file(entry.path).table
	return TableData.load_file(entries[0].path).table if not entries.is_empty() else blank()


func is_builtin(id: String) -> bool:
	return list().any(func(e: Dictionary) -> bool: return e.builtin and e.id == id)


func path_of(id: String) -> String:
	return folder.path_join(id.validate_filename() + ".json")


## Scrittura sicura: file temporaneo, copia di riserva del precedente, poi rinomina.
func save(table: Dictionary) -> bool:
	warning = ""
	DirAccess.make_dir_recursive_absolute(folder)
	var path := path_of(table.id)
	var temporary := path + ".tmp"
	var file := FileAccess.open(temporary, FileAccess.WRITE)
	if file == null:
		warning = "Salvataggio non riuscito: %s" % error_string(FileAccess.get_open_error())
		return false
	var stored := file.store_string(JSON.stringify(table, " "))
	file.close()
	if not stored:
		warning = "Salvataggio non riuscito: disco pieno o protetto."
		return false
	# la riserva si aggiorna solo con un file ancora leggibile
	if FileAccess.file_exists(path) and TableData.load_file(path).ok:
		DirAccess.copy_absolute(path, path + ".bak")
	var error := DirAccess.rename_absolute(temporary, path)
	if error != OK:
		warning = "Salvataggio non riuscito: %s" % error_string(error)
	return error == OK


func new_id() -> String:
	return "t%d-%04d" % [Time.get_unix_time_from_system(), randi() % 10000]


## Copia indipendente (non ancora salvata).
func copy_of(table: Dictionary, name := "") -> Dictionary:
	var copy := table.duplicate(true)
	copy.id = new_id()
	copy.name = (name if name != "" else "%s (copia)" % table.name).left(80)
	return copy


## Sposta il tavolo nel cestino della libreria: si può recuperare a mano.
func remove(id: String) -> bool:
	var path := path_of(id)
	if not FileAccess.file_exists(path):
		return false
	var trash := folder.path_join("cestino")
	DirAccess.make_dir_recursive_absolute(trash)
	return DirAccess.rename_absolute(path, trash.path_join("%s-%d.json" % [id.validate_filename(), Time.get_ticks_usec()])) == OK


## Scrive il tavolo, immagini comprese, in un unico file da condividere.
func export_to(table: Dictionary, path: String) -> bool:
	warning = ""
	if path.get_extension().to_lower() != EXTENSION:
		path += "." + EXTENSION
	var text := JSON.stringify(table)
	if text.to_utf8_buffer().size() > MAX_SHARED:
		warning = "Il tavolo supera 12 MB: usa immagini più leggere."
		return false
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null or not file.store_string(text):
		warning = "Impossibile scrivere il file."
		return false
	return true


## Legge un file ricevuto; il tavolo importato ha sempre un id nuovo, per non sovrascrivere nulla.
## Restituisce {ok, table, errors}.
func import_from(path: String) -> Dictionary:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {"ok": false, "table": {}, "errors": ["Impossibile aprire il file."]}
	if file.get_length() > MAX_SHARED:
		return {"ok": false, "table": {}, "errors": ["File troppo grande (massimo 12 MB)."]}
	var result := TableData.parse(file.get_buffer(file.get_length()).get_string_from_utf8())
	if not result.ok:
		return result
	result.table.id = new_id()
	if not save(result.table):
		return {"ok": false, "table": {}, "errors": [warning]}
	return result


## Un tavolo nuovo, già giocabile: contorno, corsia di lancio, flipper e parte bassa.
func blank() -> Dictionary:
	var elements: Array = []
	var add := func(type: String, fields: Dictionary) -> void:
		fields.merge({"id": "%s-%d" % [type, elements.size() + 1], "type": type})
		elements.append(fields)
	add.call("plunger", {"x": 2.43, "z": 4.8})
	add.call("wall", {"x1": 2.16, "z1": -2.4, "x2": 2.16, "z2": 5.4})
	add.call("wall", {"x1": 2.16, "z1": 4.97, "x2": 2.7, "z2": 4.97})
	add.call("gate", {"x1": 2.16, "z1": -2.4, "x2": 2.7, "z2": -2.85})
	add.call("wall", {"x1": -2.7, "z1": -1.95, "x2": -2.28, "z2": -1.5})
	add.call("flipper", {"x": -1.225, "z": 4.2, "side": "left"})
	add.call("flipper", {"x": 0.675, "z": 4.2, "side": "right"})
	for mirrored in [false, true]:
		var m := func(x: float) -> float: return -0.55 - x if mirrored else x
		add.call("wall", {"x1": m.call(-2.15), "z1": 2.7, "x2": m.call(-2.15), "z2": 3.65})
		add.call("wall", {"x1": m.call(-2.15), "z1": 3.65, "x2": m.call(-1.3), "z2": 4.17})
		add.call("sling", {"points": [[m.call(-1.72), 2.55], [m.call(-1.72), 3.25], [m.call(-1.25), 3.58]], "color": "accent"})
		add.call("wall", {"x1": m.call(-2.7), "z1": 2.3, "x2": m.call(-2.17), "z2": 2.68, "only": "facile"})
	return {
		"version": TableData.VERSION, "id": new_id(), "name": "Nuovo flipper",
		"outline": [[-2.7, 5.4], [-2.7, -2.7], [-2.7, -5.4, 1], [2.7, -5.4, 1], [2.7, -2.7], [2.7, 5.4]],
		"theme": {"title": "IL MIO FLIPPER", "subtitle": "", "emblem": "stella"},
		"art": {"motifs": [{"type": "rays", "x": -0.27, "z": 1.0, "radius": 3.0, "count": 20, "color": "secondary"}]},
		"missions": [], "finale": {}, "elements": elements,
	}

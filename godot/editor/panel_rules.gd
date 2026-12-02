class_name PanelRules
extends RefCounted
## Scheda «Gioco»: missioni, finale e difficoltà.

const EVENT_NAMES := [["ramp", "Rampa completata"], ["bank", "Banco abbattuto"], ["bumper", "Colpo a un bumper"],
	["spinner", "Giro di girandola"], ["lanes", "Corsie tutte accese"], ["magnet", "Presa del magnete"], ["kicker", "Pallina in buca"],
	["lift", "Giro sull'elevatore"], ["kickback", "Kickback"]]
const RULE_NAMES := [["balls", "Palline", 1.0], ["save_seconds", "Ball save (s)", 1.0], ["speed", "Velocità", 0.02],
	["flipper_scale", "Allungamento flipper (×)", 0.01], ["gravity_slope", "Inclinazione (°)", 0.1]]


static func build(p: EditorProperties) -> void:
	var model := p.model
	var missions: Array = model.table.get("missions", [])
	p._group("Missioni")
	p._note("Completale tutte per abilitare il finale. Collega le luci alla missione dalla scheda Pezzi, campo «Indica».")
	for i in missions.size():
		var m: Dictionary = missions[i]
		var set_value := func(value: Variant, key: String) -> void: model.set_path(["missions", i, key], value)
		p._title("Missione %d" % (i + 1))
		p._text("Nome", m.get("name", ""), set_value.bind("name"))
		p._text("Suggerimento", m.get("hint", ""), set_value.bind("hint"), 120)
		p._options("Conta", m.event, EVENT_NAMES, set_value.bind("event"))
		p._number("Volte in Allenamento", m.get("easy", 1), 1.0, 50.0, 1.0, set_value.bind("easy"))
		p._number("Volte in Simulazione", m.get("classic", 1), 1.0, 50.0, 1.0, set_value.bind("classic"))
		p._button("Elimina missione", func() -> void: model.remove_mission(i))
	if missions.size() < TableData.MAX_MISSIONS:
		p._button("+ Nuova missione", model.add_mission)

	var finale: Dictionary = model.table.get("finale", {})
	p._group("Finale con multiball")
	p._check("Attivo", not finale.is_empty(), model.set_finale)
	if not finale.is_empty():
		var set_value := func(value: Variant, key: String) -> void: model.set_path(["finale", key], value)
		p._text("Nome", finale.get("name", ""), set_value.bind("name"))
		p._text("Suggerimento", finale.get("hint", ""), set_value.bind("hint"), 120)
		p._options("Si avvia con", finale.event, EVENT_NAMES, set_value.bind("event"))
		p._number("Palline", finale.get("balls", 3), 2.0, 6.0, 1.0, set_value.bind("balls"))

	for id: String in Modes.ALL:
		p._group("Difficoltà %s" % Modes.ALL[id].label)
		var mode := Modes.for_table(model.table, id)
		for spec: Array in RULE_NAMES:
			var key: String = spec[0]
			p._number(spec[1], mode[key], Modes.LIMITS[key][0], Modes.LIMITS[key][1], spec[2],
				func(v: float) -> void: model.set_path(["rules", id, key], v))
		if model.table.get("rules", {}).has(id):
			p._button("Valori originali", func() -> void: model.set_path(["rules", id], null))

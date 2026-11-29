class_name Modes
extends RefCounted
## Parametri delle difficoltà. `speed` rallenta l'intera simulazione senza alterare le traiettorie.

const SLOPE_DEG := 6.5

const ALL := {
	"facile": {
		"label": "Facile", "speed": 0.78, "gravity_slope": SLOPE_DEG, "flipper_length": 0.82,
		"balls": 5, "save_seconds": 25.0, "outlane_posts": true, "hints": true,
	},
	"classica": {
		"label": "Classica", "speed": 1.0, "gravity_slope": SLOPE_DEG, "flipper_length": 0.74,
		"balls": 3, "save_seconds": 8.0, "outlane_posts": false, "hints": false,
	},
}


## valori che un tavolo può cambiare, con i limiti
const LIMITS := {
	"balls": [1, 10], "save_seconds": [0, 90], "speed": [0.5, 1.3], "flipper_length": [0.55, 1.1], "gravity_slope": [3.0, 10.0],
}


## La difficoltà come la definisce il tavolo.
static func for_table(table: Dictionary, id: String) -> Dictionary:
	var mode := get_mode(id).duplicate()
	var custom: Dictionary = table.get("rules", {}).get(id, {})
	for key: String in LIMITS:
		if custom.has(key):
			var value := clampf(float(custom[key]), LIMITS[key][0], LIMITS[key][1])
			mode[key] = int(value) if key == "balls" else value
	return mode


static func get_mode(id: String) -> Dictionary:
	return ALL.get(id, ALL["facile"])

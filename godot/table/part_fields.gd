class_name PartFields
extends RefCounted
## I campi modificabili di ogni pezzo: nome, gruppo, limiti dell'editor e valore predefinito (le costanti dei pezzi).
## Un campo è {key, name, group, default} più uno tra: `unit`/`min`/`max`/`step` (numero, in unità del tavolo),
## `options` [[valore, nome], ...], `bool`, `text`, `color`; `rest` (angolo a riposo del flipper) e `missions`
## (missione indicata da una luce) li disegna l'editor a modo suo. I coefficienti fisici (rimbalzo, attrito, frenata)
## stanno in «Avanzate», che l'editor mostra chiuso.

const GROUPS := ["Posizione", "Misure", "Meccanica", "Aspetto", "Punteggio", "Avanzate"]
## punti predefiniti dei pezzi che ne danno
const SCORES := {"bumper": 150, "sling": 20, "target": 500, "rollover": 500, "kicker": 2000, "spinner": 100, "magnet": 750,
	"ramp": 2500, "kickback": 100, "lift": 1000}
const _COORDS := {"x": "X", "z": "Z (verso il giocatore)", "x1": "X inizio", "z1": "Z inizio", "x2": "X fine", "z2": "Z fine"}
const _NO_COLOR := ["gate", "plunger", "magnet"]


static func of(type: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for key: String in TableData.TYPES.get(type, [[], []])[0]:
		out.append(_number(key, _COORDS[key], "Posizione", "mm", -30.0, 30.0, 0.05, 0.0))
	if type in ["target", "rollover", "spinner", "lamp", "label", "emblem", "kickback"]:
		out.append(_number("angle", "Rotazione", "Posizione", "°", -180.0, 180.0, 1.0, 0.0))
	match type:
		"flipper":
			out.append({"key": "side", "name": "Lato", "group": "Posizione", "default": "left",
				"options": [["left", "Sinistro"], ["right", "Destro"]]})
			var rest := _number("angle", "Angolo a riposo (° sotto l'orizzontale)", "Posizione", "°", -40.0, 40.0, 0.5, 0.0)
			rest.rest = true
			out.append(rest)
			out.append(_number("length", "Lunghezza", "Misure", "mm", 0.4, 1.6, 0.005, Flipper.LENGTH))
			out.append(_number("base_radius", "Raggio al perno", "Misure", "mm", 0.06, 0.25, 0.005, Flipper.BASE_RADIUS))
			out.append(_number("tip_radius", "Raggio in punta", "Misure", "mm", 0.03, 0.15, 0.005, Flipper.TIP_RADIUS))
			out.append(_number("stroke", "Corsa", "Meccanica", "°", 20.0, 90.0, 1.0, Flipper.STROKE_DEG))
			out.append(_number("up_time", "Tempo di salita", "Meccanica", "ms", 0.01, 0.3, 0.001, null))
			out.append(_number("down_time", "Tempo di ritorno", "Meccanica", "ms", 0.01, 0.5, 0.001, null))
			out.append(_number("bounce", "Rimbalzo della gomma", "Avanzate", "", 0.0, 1.0, 0.01, Flipper.BOUNCE))
			out.append(_number("friction", "Attrito della gomma", "Avanzate", "", 0.0, 1.5, 0.05, Flipper.FRICTION))
		"plunger":
			out.append(_number("launch_min", "Lancio a carica minima", "Meccanica", "m/s", 2.0, 50.0, 0.1, Game.LAUNCH_MIN))
			out.append(_number("launch_max", "Lancio a carica piena", "Meccanica", "m/s", 2.0, 50.0, 0.1, Game.LAUNCH_MAX))
		"wall":
			out.append(_number("thickness", "Spessore", "Misure", "mm", 0.03, 0.4, 0.005, 0.08))
			out.append(_number("height", "Altezza", "Misure", "mm", 0.05, 0.6, 0.005, Wall.HEIGHT - Wall.ABOVE))
			out.append({"key": "material", "name": "Materiale", "group": "Meccanica", "default": "metal",
				"options": [["metal", "Metallo"], ["rubber", "Gomma"], ["plastic", "Plastica"], ["wood", "Legno"]]})
			out.append(_number("bounce", "Rimbalzo", "Avanzate", "", 0.0, 1.0, 0.01, null))
			out.append({"key": "only", "name": "Presente", "group": "Avanzate", "default": "",
				"options": [["", "Sempre"], ["facile", "Solo in Allenamento"]]})
		"bumper":
			out.append(_number("radius", "Raggio", "Misure", "mm", 0.12, 0.8, 0.005, Bumper.RADIUS))
			out.append(_number("force", "Forza del calcio", "Meccanica", "m/s", 2.0, 20.0, 0.5, Bumper.KICK))
		"sling":
			out.append(_number("force", "Forza del calcio", "Meccanica", "m/s", 2.0, 20.0, 0.5, Sling.KICK))
		"target":
			out.append(_number("width", "Larghezza", "Misure", "mm", 0.12, 1.2, 0.005, Target.WIDTH))
			out.append(_number("height", "Altezza", "Misure", "mm", 0.1, 0.6, 0.005, Target.HEIGHT))
			out.append({"key": "drop", "name": "A caduta", "group": "Meccanica", "default": false, "bool": true})
			out.append({"key": "group", "name": "Gruppo (banco)", "group": "Meccanica", "default": "", "text": true})
			out.append(_number("reset", "Rialzo del banco dopo", "Meccanica", "s", 0.2, 30.0, 0.1, Target.RESET))
		"rollover":
			out.append({"key": "group", "name": "Gruppo corsie", "group": "Meccanica", "default": "", "text": true})
		"kicker":
			out.append(_number("eject", "Direzione di lancio", "Meccanica", "°", -180.0, 180.0, 5.0, 90.0))
			out.append(_number("power", "Velocità di lancio", "Meccanica", "m/s", 2.0, 16.0, 0.5, Kicker.POWER))
			out.append(_number("hold", "Trattenuta", "Meccanica", "s", 0.0, 10.0, 0.05, Kicker.HOLD))
			out.append({"key": "to", "name": "Passaggio sotterraneo verso", "group": "Meccanica", "default": "", "targets": true})
			out.append(_number("travel", "Durata del passaggio", "Meccanica", "s", 0.0, 10.0, 0.05, Kicker.TRAVEL))
		"spinner":
			out.append(_number("width", "Larghezza", "Misure", "mm", 0.25, 1.2, 0.005, Spinner.WIDTH))
			out.append(_number("drag", "Frenata", "Avanzate", "", 0.5, 30.0, 0.5, Spinner.DRAG))
		"magnet":
			out.append(_number("reach", "Raggio d'azione", "Misure", "mm", 0.15, 1.0, 0.005, Magnet.REACH))
			out.append(_number("hold", "Trattenuta", "Meccanica", "s", 0.0, 10.0, 0.05, Magnet.HOLD))
			out.append(_number("recharge", "Ricarica", "Meccanica", "s", 0.0, 60.0, 0.5, Magnet.RECHARGE))
			out.append(_number("power", "Velocità di rilancio", "Meccanica", "m/s", 1.0, 20.0, 0.5, Magnet.POWER))
		"lamp":
			out.append(_number("radius", "Raggio", "Misure", "mm", 0.04, 0.4, 0.005, Lamp.RADIUS))
			out.append({"key": "style", "name": "Stile", "group": "Aspetto", "default": "insert",
				"options": [["insert", "Inserto rotondo"], ["arrow", "Freccia"], ["bulb", "Lampadina a vista"], ["flasher", "Cupola flasher"]]})
			out.append({"key": "mission", "name": "Indica", "group": "Aspetto", "default": "", "missions": true})
			out.append({"key": "state", "name": "Senza missione", "group": "Aspetto", "default": "on",
				"options": [["on", "Accesa"], ["blink", "Lampeggiante"], ["off", "Spenta"]]})
			out.append({"key": "flash", "name": "Lampeggia forte a", "group": "Aspetto", "default": "", "options": Lamp.FLASH_EVENTS})
		"post":
			out.append(_number("radius", "Raggio", "Misure", "mm", 0.04, 0.3, 0.005, Post.RADIUS))
			out.append(_number("bounce", "Rimbalzo della gomma", "Avanzate", "", 0.0, 1.0, 0.01, Post.BOUNCE))
		"kickback":
			out.append(_number("width", "Larghezza", "Misure", "mm", 0.15, 0.8, 0.005, Kickback.WIDTH))
			out.append(_number("eject", "Direzione di lancio", "Meccanica", "°", -180.0, 180.0, 5.0, Kickback.EJECT))
			out.append(_number("power", "Velocità di lancio", "Meccanica", "m/s", 2.0, 20.0, 0.5, Kickback.POWER))
			out.append(_number("recharge", "Ricarica", "Meccanica", "s", 0.0, 60.0, 0.5, Kickback.RECHARGE))
		"ramp":
			out.append(_number("width", "Larghezza", "Misure", "mm", 0.3, 1.2, 0.01, Ramp.WIDTH))
			out.append(_number("mouth", "Imbocco", "Misure", "mm", 0.3, 1.8, 0.01, null))
			out.append(_number("wall", "Altezza delle sponde", "Misure", "mm", 0.1, 0.6, 0.005, Ramp.WALL))
			out.append({"key": "style", "name": "Stile", "group": "Aspetto", "default": "plastic",
				"options": [["plastic", "Plastica"], ["wire", "Filo metallico"]]})
		"lift":
			out.append(_number("angle", "Direzione dell'imbocco", "Posizione", "°", -180.0, 180.0, 1.0, 0.0))
			out.append(_number("top", "Altezza della cima", "Misure", "mm", 0.4, 2.8, 0.005, Lift.TOP))
			out.append(_number("radius", "Raggio della vite", "Misure", "mm", 0.16, 0.4, 0.005, Lift.RADIUS))
			out.append(_number("width", "Larghezza della rampa", "Misure", "mm", 0.34, 1.0, 0.01, Lift.RAMP_WIDTH))
			out.append(_number("wall", "Altezza delle sponde", "Misure", "mm", 0.1, 0.6, 0.005, Ramp.WALL))
			out.append(_number("rpm", "Giri al minuto", "Meccanica", "giri/min", 10.0, 600.0, 1.0, Lift.RPM))
			out.append(_number("pitch", "Passo della vite", "Meccanica", "mm", 0.3, 1.0, 0.005, Lift.PITCH))
			out.append({"key": "style", "name": "Rampa d'uscita", "group": "Aspetto", "default": "wire",
				"options": [["wire", "Filo metallico"], ["plastic", "Plastica"]]})
		"label":
			out.append({"key": "text", "name": "Testo", "group": "Aspetto", "default": "SCRITTA", "text": true})
			out.append(_number("size", "Altezza lettere", "Misure", "mm", 0.06, 1.0, 0.005, 0.16))
		"emblem":
			var shapes := []
			for shape: String in Emblem.SHAPES:
				shapes.append([shape, shape.capitalize()])
			out.append({"key": "shape", "name": "Disegno", "group": "Aspetto", "default": "ragno", "options": shapes})
			out.append(_number("size", "Dimensione", "Misure", "×", 0.2, 4.0, 0.05, 1.0))
	if TableData.TYPES.has(type) and not type in _NO_COLOR:
		var color := "primary" if type == "flipper" else ("rail" if type == "wall" else "accent")
		out.append({"key": "color", "name": "Colore", "group": "Aspetto", "default": color, "color": true})
	if SCORES.has(type):
		out.append(_number("score", "Punti", "Punteggio", "", 0.0, 1000000.0, 10.0, SCORES[type]))
	return out


## Il valore del campo nell'elemento, o quello che il pezzo usa quando manca.
static func value(e: Dictionary, key: String) -> Variant:
	if e.has(key):
		return e[key]
	match key:
		"up_time":
			return deg_to_rad(value(e, "stroke")) / Flipper.UP_SPEED
		"down_time":
			return deg_to_rad(value(e, "stroke")) / Flipper.RETURN_SPEED
		"mouth":
			return value(e, "width")
		"bounce":
			if e.get("type") == "wall":
				return Wall.MATERIALS.get(value(e, "material"), Wall.MATERIALS.metal).bounce
	for f: Dictionary in of(str(e.get("type", ""))):
		if f.key == key:
			return f.default
	return null


static func _number(key: String, name: String, group: String, unit: String, low: float, high: float, step: float,
		default: Variant) -> Dictionary:
	return {"key": key, "name": name, "group": group, "unit": unit, "min": low, "max": high, "step": step, "default": default}

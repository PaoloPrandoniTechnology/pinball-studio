class_name EditorSteps
extends RefCounted
## I sette passi guidati dell'editor: scheda, pezzi della tavolozza e testo guida di ciascuno; lo stato viene dai
## controlli (`Validator.check().items`, ognuno con il suo passo).

const STEPS := [
	{"name": "Piano", "tab": "forma", "types": [],
		"guide": "Misure del tavolo, vetro, linea di scarico e inclinazione. Trascina i punti del contorno; un «+» ne aggiunge uno."},
	{"name": "Flipper e lancio", "tab": "pezzi", "types": ["flipper", "plunger", "gate", "sling", "kickback", "post", "wall"],
		"guide": "Flipper, lanciatore con il cancelletto in cima alla corsia, sling-shot, kickback e guide della parte bassa."},
	{"name": "Componenti", "tab": "pezzi", "types": ["bumper", "target", "rollover", "kicker", "spinner", "magnet", "ramp", "lift",
		"wall", "post"],
		"guide": "Bumper, bersagli, corsie, buche e passaggi sotterranei, rampe ed elevatore. Clicca un pezzo per le sue misure."},
	{"name": "Luci", "tab": "pezzi", "types": ["lamp"],
		"guide": "Inserti nel piano, frecce, lampadine a vista e cupole flasher. Con «Indica» una luce segue una missione."},
	{"name": "Regole", "tab": "gioco", "types": [],
		"guide": "Missioni, finale con multiball e difficoltà di Allenamento e Simulazione."},
	{"name": "Aspetto", "tab": "aspetto", "types": ["label", "emblem"],
		"guide": "Titolo, colori, materiali, immagini, disegni sul piano, scritte ed emblemi."},
	{"name": "Prova ed esporta", "tab": "pezzi", "types": [],
		"guide": "Qui sotto tutti i controlli. Prova il tavolo con P; dal menu File lo esporti."},
]
const MARK := {"ok": "✓", "warn": "!", "error": "✖"}


## «ok», «warn» o «error» per il passo (da 1); l'ultimo passo riassume tutti i controlli.
static func status(items: Array, step: int) -> String:
	var level := "ok"
	for item: Dictionary in items:
		if item.step == step or step == STEPS.size():
			if item.level == "error":
				return "error"
			level = "warn"
	return level


## Il primo passo che offre questo tipo di pezzo (3, Componenti, se nessuno).
static func step_of(type: String) -> int:
	for i in STEPS.size():
		if STEPS[i].types.has(type):
			return i + 1
	return 3

class_name Missions
extends RefCounted
## Obiettivi definiti dal tavolo: completarli tutti abilita il finale.

signal progressed(id: String, done: int, total: int)
signal completed(id: String)
signal wizard_started()

## eventi di gioco che una missione può contare
const EVENTS := ["ramp", "bank", "bumper", "spinner", "lanes", "magnet", "kicker", "lift", "kickback"]

var items: Array = []  # dizionari {id, name, hint, event, total}
var finale := {}
var done := {}


func setup(table: Dictionary, mode_id: String) -> void:
	items = []
	done = {}
	var key := "easy" if mode_id == "facile" else "classic"
	for m: Dictionary in table.get("missions", []):
		items.append({"id": str(m.id), "name": str(m.get("name", m.id)), "hint": str(m.get("hint", "")),
			"event": str(m.event), "total": maxi(1, int(m.get(key, 1)))})
		done[str(m.id)] = 0
	finale = table.get("finale", {})


func ready_for_wizard() -> bool:
	return not items.is_empty() and not finale.is_empty() \
		and items.all(func(m: Dictionary) -> bool: return done[m.id] >= m.total)


func report(event: String) -> void:
	if ready_for_wizard():
		if event == finale.event:
			for id in done:
				done[id] = 0
			wizard_started.emit()
		return
	for m: Dictionary in items:
		if m.event != event or done[m.id] >= m.total:
			continue
		done[m.id] += 1
		progressed.emit(m.id, done[m.id], m.total)
		if done[m.id] == m.total:
			completed.emit(m.id)


## Quali obiettivi vanno indicati dalle luci ("finale" compreso).
func wanted(id: String) -> bool:
	if id == "finale":
		return ready_for_wizard()
	for m: Dictionary in items:
		if m.id == id:
			return done[id] < m.total
	return false


## Prima missione ancora aperta, o il finale; vuoto se non ci sono missioni.
func current() -> Dictionary:
	if ready_for_wizard():
		return finale
	for m: Dictionary in items:
		if done[m.id] < m.total:
			return m
	return {}

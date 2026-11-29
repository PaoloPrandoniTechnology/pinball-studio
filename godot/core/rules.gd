class_name Rules
extends RefCounted
## Punteggio, combo a tempo, ball save, multiball e tilt. Nessuna grafica né fisica.

signal event(name: String, value: int)

const MAX_MULTIPLIER := 6
const MULTIBALL_SAVE := 15.0
const COMBO_SECONDS := 4.5
const TILT_LIMIT := 3.0

var balls_per_game := 3
var save_seconds := 8.0
var score := 0
var ball := 1
var chain := 0
var combo_time := 0.0
var save_time := 0.0
var multiball := false
var lane_bonus := 1
var tilt_meter := 0.0
var tilted := false
var over := false
var _save_granted := false

var multiplier: int:
	get:
		return mini(MAX_MULTIPLIER, 1 + maxi(0, chain - 1) / 2)


func setup(mode: Dictionary) -> void:
	balls_per_game = mode.balls
	save_seconds = mode.save_seconds


func tick(dt: float) -> void:
	save_time = maxf(0.0, save_time - dt)
	tilt_meter = maxf(0.0, tilt_meter - dt * 0.4)
	if combo_time > 0.0:
		combo_time -= dt
		if combo_time <= 0.0:
			chain = 0
			combo_time = 0.0


## Colpo valido per la combo.
func hit(points: int) -> void:
	if tilted or over:
		return
	var before := multiplier
	chain = chain + 1 if combo_time > 0.0 else 1
	combo_time = COMBO_SECONDS
	score += points * multiplier * lane_bonus
	if multiplier > before:
		score += 500 * multiplier
		event.emit("combo", multiplier)


## Punti semplici, senza far avanzare la combo.
func add(points: int) -> void:
	if not tilted and not over:
		score += points * lane_bonus


## Protezione di inizio pallina: una sola volta.
func start_save() -> void:
	if _save_granted or tilted:
		return
	_save_granted = true
	save_time = maxf(save_time, save_seconds)


## Avvia il multiball; false se non è possibile.
func start_multiball(balls := 3) -> bool:
	if tilted or over or multiball:
		return false
	multiball = true
	save_time = maxf(save_time, MULTIBALL_SAVE)
	event.emit("multiball", balls)
	return true


func nudge() -> void:
	if tilted:
		return
	tilt_meter += 1.0
	if tilt_meter > TILT_LIMIT:
		tilted = true
		save_time = 0.0
		chain = 0
		combo_time = 0.0
		event.emit("tilt", 0)
	elif tilt_meter > TILT_LIMIT - 1.0:
		event.emit("warning", 0)


## Palline rimaste tra gioco e coda.
func balls_left(count: int) -> void:
	if multiball and count <= 1:
		multiball = false
		event.emit("multiball_end", count)


## Persa l'ultima pallina.
func next_ball() -> void:
	chain = 0
	combo_time = 0.0
	save_time = 0.0
	tilt_meter = 0.0
	tilted = false
	multiball = false
	lane_bonus = 1
	_save_granted = false
	if ball >= balls_per_game:
		over = true
		event.emit("game_over", score)
	else:
		ball += 1

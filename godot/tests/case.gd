class_name Case
extends RefCounted
## Base dei test: ogni metodo test_* (anche asincrono) viene eseguito dal runner.

var tree: SceneTree
var failures: Array[String] = []


func check(cond: bool, msg: String) -> void:
	if not cond:
		failures.append(msg)


## Fa avanzare la simulazione di `seconds` secondi di gioco.
func wait(seconds: float) -> void:
	var left := seconds
	while left > 0.0:
		await tree.physics_frame
		left -= 1.0 / Engine.physics_ticks_per_second

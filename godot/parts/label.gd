class_name TableLabel
extends Part
## Scritta stampata sul piano.


func _init() -> void:
	still = true


func _build() -> void:
	var l := Scenery.label(str(data.get("text", "SCRITTA")), data.get("size", 0.16), color.lightened(0.35))
	l.position.y = 0.012
	l.rotation.x = -PI / 2.0
	add_child(l)

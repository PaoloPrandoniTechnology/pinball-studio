extends Case
## Prestazioni: pezzi fermi che non eseguono codice, scia senza nodi nuovi.


func _game(mode := "classica") -> Game:
	var result := TableData.load_file("res://table/tables/ragno.json")
	check(result.ok, "tavolo non valido: %s" % [result.errors])
	var game := Game.new()
	tree.root.add_child(game)
	game.start(result.table, mode)
	return game


func test_idle_parts_sleep() -> void:
	var game := _game()
	await wait(1.0)
	check(game.waiting_ball() != null, "la pallina non aspetta sul lanciatore")
	for part in game.parts:
		if part is Gate:
			continue
		check(not part.is_physics_processing(), "%s esegue codice da fermo" % part.data.get("id", part.name))
		var blinking := part is Lamp and (part as Lamp).state == Lamp.State.BLINK
		check(blinking or not part.is_processing(), "%s si aggiorna a ogni fotogramma da fermo" % part.data.get("id", part.name))
	game.free()


func test_trail_reuses_nodes() -> void:
	var stage := Stage.new()
	tree.root.add_child(stage)
	stage.setup()
	stage.menu_view = false
	var game := _game()
	var ball := game.balls[0]
	ball.launched = true
	ball.place(Vector3(0.0, Ball.RADIUS, 1.5), Vector3(4.0, 0.0, -9.0))
	var counts: Array[int] = []
	for i in 90:
		stage.update(1.0 / 60.0, game.balls)
		await tree.process_frame
		if i >= 10:
			counts.append(stage.get_child_count())
	check(counts.max() - counts.min() <= 2, "la scia crea e distrugge nodi: da %d a %d figli" % [counts.min(), counts.max()])
	game.free()
	stage.free()


## Riquadro complessivo delle mesh visibili sotto `node`, nello spazio di `node`.
func _bounds(node: Node, xf := Transform3D.IDENTITY) -> Array:
	var out := [AABB(), 0]
	for child in node.get_children():
		if not child is Node3D or not (child as Node3D).visible:
			continue
		var here: Transform3D = xf * (child as Node3D).transform
		if child is MeshInstance3D and (child as MeshInstance3D).mesh != null:
			var box: AABB = here * (child as MeshInstance3D).mesh.get_aabb()
			out[0] = box if out[1] == 0 else (out[0] as AABB).merge(box)
			out[1] += 1
		var inner: Array = _bounds(child, here)
		if inner[1] > 0:
			out[0] = inner[0] if out[1] == 0 else (out[0] as AABB).merge(inner[0])
			out[1] += inner[1]
	return out


func test_merge_static() -> void:
	var table: Dictionary = TableData.load_file("res://table/tables/ragno.json").table
	var theme := TableTheme.of(table)
	var mode := Modes.get_mode("classica")
	var raw := TableBuilder.build(table, mode, theme, false)
	var merged := TableBuilder.build(table, mode, theme)
	var before: Array = _bounds(raw.root)
	var after: Array = _bounds(merged.root)
	check(after[1] * 3 < before[1], "mesh da disegnare: %d prima, %d dopo l'unione" % [before[1], after[1]])
	check((before[0] as AABB).position.distance_to((after[0] as AABB).position) < 0.01
		and (before[0] as AABB).size.distance_to((after[0] as AABB).size) < 0.01, "l'ingombro è cambiato: %s → %s" % [before[0], after[0]])
	for flipper: Flipper in merged.flippers:
		check(_bounds(flipper)[1] >= 4, "il flipper ha perso le sue mesh")
	for part: Part in merged.parts:
		if part is Bumper:
			check(_bounds(part)[1] >= 4, "il bumper ha perso le sue mesh")
	raw.root.free()
	merged.root.free()


func test_engine_choice_round_trip() -> void:
	Menu.set_engine(true)
	check(FileAccess.get_file_as_string(Menu.ENGINE_FILE).contains("renderer/rendering_method=\"gl_compatibility\""), "override Minima non scritto")
	Menu.set_engine(false)
	check(not FileAccess.file_exists(Menu.ENGINE_FILE), "override Minima non tolto")
	check(ProjectSettings.get_setting("rendering/rendering_device/fallback_to_opengl3", false), "senza Vulkan il programma non ripiega su OpenGL")
	check(ProjectSettings.get_setting("application/config/project_settings_override", "") == Menu.ENGINE_FILE, "il progetto non legge l'override")

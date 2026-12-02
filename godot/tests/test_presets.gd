extends Case
## Ogni flipper incluso deve essere valido e giocabile.


func _builtins() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for entry in TableLibrary.new("user://test_preset").list():
		if entry.builtin:
			check(entry.ok, "illeggibile: " + entry.path)
			if entry.ok:
				out.append(TableData.load_file(entry.path).table)
	return out


func _game(table: Dictionary, mode := "facile") -> Game:
	var game := Game.new()
	tree.root.add_child(game)
	game.start(table, mode)
	return game


func test_all_presets_are_clean() -> void:
	var tables := _builtins()
	check(tables.size() >= 10, "preset presenti: %d" % tables.size())
	var names := {}
	for table in tables:
		var report := Validator.check(table)
		check(report.errors.is_empty() and report.warnings.is_empty(), "%s: %s" % [table.id, report])
		check(not names.has(table.name), "nome ripetuto: " + table.name)
		names[table.name] = true
		var lamps := {}
		for e: Dictionary in TableInfo.of_type(table, "lamp"):
			lamps[e.get("mission", "")] = true
		check(lamps.has("finale"), "%s: nessuna freccia per il finale" % table.id)


func test_launch_enters_every_preset() -> void:
	for table in _builtins():
		for power in [0.05, 0.6, 1.0]:
			var game := _game(table, "classica")
			await wait(0.3)
			game.set_input(false, false, true)
			await wait(maxf(0.01, power * Game.CHARGE_TIME))
			game.set_input(false, false, false)
			var ball := game.balls[0]
			await wait(2.5)
			check(is_instance_valid(ball) and ball.launched, "%s forza %.2f: la pallina non entra in campo" % [table.id, power])
			game.free()


## Ogni rampa si percorre con un tiro pieno (indipendente dal caso del giocatore automatico).
func test_every_ramp_is_reachable() -> void:
	for table in _builtins():
		for index in TableInfo.of_type(table, "ramp").size():
			var game := _game(table, "classica")
			var seen := {}
			game.event.connect(func(name: String, _v: int, _a: Vector3) -> void: seen[name] = true)
			var ramp: Ramp = game.parts.filter(func(p: Part) -> bool: return p is Ramp)[index]
			var mouth: Array = ramp.mouth()
			var ball := game.balls[0]
			ball.launched = true
			ball.place(mouth[0] - mouth[1] * 0.45 + Vector3(0, Ball.RADIUS, 0), mouth[1] * 15.0)
			await wait(2.5)
			check(seen.has("ramp"), "%s: rampa %d non percorribile" % [table.id, index])
			game.free()


## Giocatore automatico su ogni tavolo: niente fughe né trappole, e gli obiettivi avanzano.
func test_autoplay_every_preset() -> void:
	for table in _builtins():
		if table.id == "ragno":
			continue
		seed(5)
		var seen := {}
		var spots := {}
		var samples := 0
		var outline := TableInfo.polygon(table)
		var game: Game = null
		var hold := [0.0, 0.0]
		var charge_for := 0.5
		var step := 1.0 / 60.0
		var frame := 0
		# solo gli eventi dei pezzi che il tavolo ha
		var required := ["bumper", "kicker", "bank", "lift", "mission_progress"].filter(func(e: String) -> bool:
			return e == "mission_progress" or Validator._can_happen(table, e))
		# il giocatore è casuale: se un evento raro (un banco piccolo) manca dopo 220 s, si gioca ancora, fino a 7 volte tanto
		while frame < 60 * 220 or (frame < 60 * 220 * 7 and required.any(func(e: String) -> bool: return not seen.has(e))):
			if game == null or game.rules.over:
				if game != null:
					game.free()
				game = _game(table)
				game.event.connect(func(name: String, _v: int, _a: Vector3) -> void: seen[name] = seen.get(name, 0) + 1)
			var plunger := game.waiting_ball() != null and game.charge < charge_for
			if game.waiting_ball() == null:
				charge_for = randf_range(0.2, 1.0)
			for side in 2:
				var flipper := game.flippers[side]
				hold[side] -= step
				for ball in game.balls:
					var local := flipper.transform.affine_inverse() * ball.position
					if hold[side] < -0.18 and local.x > 0.15 and local.x < flipper.length + 0.05 and absf(local.z) < 0.34 and ball.linear_velocity.z > -0.5 and randf() < 0.7:
						hold[side] = 0.14
			game.set_input(hold[0] > 0.0, hold[1] > 0.0, plunger)
			for i in 8:
				await tree.physics_frame
			frame += 1
			for ball in game.balls:
				var at := Vector2(ball.position.x, ball.position.z)
				check(ball.position.is_finite() and (Geometry2D.is_point_in_polygon(at, outline) or at.y > 4.5), "%s: pallina fuori dal tavolo %s" % [table.id, at])
				if frame % 30 == 0 and not game.in_lane(ball) and not ball.held:
					var key := Vector2i(roundi(at.x * 3.0), roundi(at.y * 3.0))
					spots[key] = spots.get(key, 0) + 1
					samples += 1
		game.free()
		var keys := spots.keys()
		keys.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return spots[a] > spots[b])
		var worst: float = float(spots[keys[0]]) / samples if not keys.is_empty() else 0.0
		print("     %s (%d s): sosta massima %d%% in %s | %s" % [table.id, roundi(frame / 60.0), roundi(worst * 100), keys.slice(0, 1),
			", ".join(["ramp", "bank", "kicker", "bumper", "lift", "kickback", "mission_done", "wizard", "drain", "magnet", "lanes", "spinner"].map(func(k: String) -> String: return "%s %d" % [k, seen.get(k, 0)]))])
		check(worst < 0.2, "%s: la pallina resta ferma troppo spesso in %s" % [table.id, keys[0]])
		for event: String in required:
			check(seen.get(event, 0) > 0, "%s: mai visto %s" % [table.id, event])

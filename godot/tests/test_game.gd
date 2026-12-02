extends Case
## Partita sul tavolo del Ragno: lancio, rampe, ball save, anti-blocco e partite automatiche.


func _game(mode := "classica") -> Game:
	var result := TableData.load_file("res://table/tables/ragno.json")
	check(result.ok, "tavolo non valido: %s" % [result.errors])
	var game := Game.new()
	tree.root.add_child(game)
	game.start(result.table, mode)
	return game


func _record(game: Game, seen: Dictionary) -> void:
	game.event.connect(func(name: String, _v: int, _at: Vector3) -> void: seen[name] = seen.get(name, 0) + 1)


func test_launch_reaches_playfield() -> void:
	for power in [0.05, 0.5, 1.0]:
		var game := _game()
		var seen := {}
		_record(game, seen)
		await wait(0.3)
		check(game.waiting_ball() != null, "pallina non pronta sul plunger")
		game.set_input(false, false, true)
		await wait(maxf(0.01, power * Game.CHARGE_TIME))
		game.set_input(false, false, false)
		var ball := game.balls[0]
		await wait(2.2)
		check(is_instance_valid(ball) and ball.launched, "forza %.2f: la pallina non entra in campo (%s)" % [power, ball.position if is_instance_valid(ball) else "persa"])
		check(game.rules.save_time > 0.0, "ball save non attivo")
		game.free()


## Il cancelletto in cima alla corsia non fa rientrare la pallina, anche dopo una lunga attesa sul lanciatore.
func test_gate_blocks_return() -> void:
	var game := _game()
	await wait(1.0)
	var gate: Gate = game.parts.filter(func(p: Part) -> bool: return p is Gate)[0]
	var ball := game.balls[0]
	ball.launched = true
	# sopra il cancelletto, mentre scende verso la corsia
	var above := Vector2(gate.data.x2, gate.data.z2).lerp(Vector2(gate.data.x1, gate.data.z1), 0.4) + Vector2(0.0, -0.6)
	ball.place(Vector3(above.x, Ball.RADIUS, above.y), Vector3(0.0, 0.0, 3.0))
	await wait(1.0)
	check(not game.in_lane(ball), "la pallina è rientrata nella corsia: %s" % ball.position)
	check(ball.get_collision_exceptions().size() <= 1, "eccezioni accumulate: %d" % ball.get_collision_exceptions().size())
	game.free()


func test_ramps() -> void:
	for part_index in 2:
		var scores := {}
		for speed in [4.0, 11.0, 13.0, 15.0, 17.0, 19.0]:
			var game := _game()
			var seen := {}
			_record(game, seen)
			var ramp: Ramp = game.parts.filter(func(p: Part) -> bool: return p is Ramp)[part_index]
			var mouth: Array = ramp.mouth()
			var ball := game.balls[0]
			ball.launched = true
			ball.place(mouth[0] - mouth[1] * 0.45 + Vector3(0, Ball.RADIUS, 0), mouth[1] * speed)
			await wait(2.5)
			scores[speed] = seen.get("ramp", 0)
			game.free()
		print("     rampa ", part_index, " completata per velocità: ", scores)
		check(scores[4.0] == 0, "un tiro debole non deve completare la rampa")
		check(scores[13.0] + scores[15.0] + scores[17.0] >= 2, "la rampa %d è troppo difficile" % part_index)


func test_save_relaunches() -> void:
	var game := _game()
	var seen := {}
	_record(game, seen)
	game.rules.save_time = 5.0
	game.balls[0].place(Vector3(-0.27, Ball.RADIUS, 5.2), Vector3(0, 0, 3))
	await wait(2.0)
	check(seen.get("save", 0) == 1, "ball save non scattato")
	check(game.rules.ball == 1 and game.balls.size() == 1, "conteggio palline errato")


func test_invalid_ball_is_drained() -> void:
	var game := _game()
	var seen := {}
	_record(game, seen)
	await wait(0.1)
	game.balls[0].place(Vector3(0, -3, 0))
	await wait(0.2)
	check(seen.get("drain", 0) == 1 and game.rules.ball == 2 and game.balls.size() == 1, "caduta fuori dal tavolo non gestita")


func test_stuck_ball_is_freed() -> void:
	var game := _game()
	var wall := Wall.new()
	wall.setup({"x1": -0.8, "z1": 2.0, "x2": 0.3, "z2": 2.0}, Color.WHITE)
	game.add_child(wall)
	var ball := game.balls[0]
	ball.place(Vector3(-0.27, Ball.RADIUS, 1.82))
	ball.launched = true
	var start := ball.position
	var moved := 0.0
	for i in 12:
		await wait(0.5)
		# se è già arrivata al drain, si è liberata
		moved = maxf(moved, ball.position.distance_to(start) if is_instance_valid(ball) else 10.0)
	check(moved > 0.8, "pallina rimasta incastrata (spostamento %.2f)" % moved)


func test_multiball_ends_cleanly() -> void:
	var game := _game()
	var seen := {}
	_record(game, seen)
	await wait(0.3)
	for i in 3:
		game.missions.report("ramp")
	for i in 2:
		game.missions.report("bank")
	game.missions.report("kicker")
	await wait(3.5)
	check(seen.get("multiball", 0) == 1 and game.balls.size() + game.queued == 3, "multiball non avviato: %d" % (game.balls.size() + game.queued))
	game.rules.save_time = 0.0
	for i in 600:
		if not game.rules.multiball:
			break
		game.rules.save_time = 0.0
		await wait(0.1)
	check(seen.get("multiball_end", 0) == 1, "il multiball non termina: %s coda %d" % [game.balls.map(func(b: Ball) -> Vector3: return b.position), game.queued])


## Giocatore automatico: lancia e batte il flipper quando la pallina è a tiro.
func test_autoplay() -> void:
	for mode in ["facile", "classica"]:
		seed(7)
		var seen := {}
		var seconds := 0.0
		var balls_played := 0
		var spots := {}
		for n in 3:
			var game := _game(mode)
			_record(game, seen)
			var charge_for := 0.3
			var hold := [0.0, 0.0]
			var step := 1.0 / 60.0
			var time := 0.0
			while time < 150.0 and not game.rules.over:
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
				# un frame di test = 1/60 s di gioco
				for i in 8:
					await tree.physics_frame
				time += step
				for ball in game.balls:
					check(ball.position.is_finite() and ball.position.y < 1.2 and absf(ball.position.x) < 2.75 and ball.position.z > -5.5, "pallina fuori dal tavolo: %s" % ball.position)
					if int(time * 60) % 30 == 0:
						var key := Vector2i(roundi(ball.position.x * 3), roundi(ball.position.z * 3))
						spots[key] = spots.get(key, 0) + 1
			seconds += time
			balls_played += game.rules.ball
			game.free()
		var keys := spots.keys()
		keys.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return spots[a] > spots[b])
		print("     ", mode, ": ", roundi(seconds), " s, palline ", balls_played, " eventi ", seen)
		print("     soste frequenti (x,z)*3: ", keys.slice(0, 8).map(func(k: Vector2i) -> String: return "%s=%d" % [k, spots[k]]))
		for type in ["launch", "bumper", "drain", "target"]:
			check(seen.get(type, 0) > 0, "%s: mai visto %s" % [mode, type])

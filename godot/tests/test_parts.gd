extends Case
## Pezzi nuovi: kickback, paletto, lampadine e flasher.


func _stage() -> Node3D:
	var stage := Node3D.new()
	tree.root.add_child(stage)
	var ground := Shapes.static_body(Shapes.box_shape(Vector3(20, 0.5, 30)), 0.12, 0.3)
	ground.position.y = -0.25
	stage.add_child(ground)
	return stage


## Pallina già in rotolamento; il piano scende verso +Z come quello vero.
func _ball(stage: Node3D, at: Vector3, velocity: Vector3) -> Ball:
	var ball := Ball.new()
	ball.position = at
	stage.add_child(ball)
	ball.roll(velocity)
	return ball


## La componente Z più negativa (verso l'alto del tavolo) raggiunta nei prossimi `seconds`.
func _fastest_up(ball: Ball, seconds: float) -> float:
	var fastest := 0.0
	for i in int(seconds * Engine.physics_ticks_per_second):
		await tree.physics_frame
		fastest = minf(fastest, ball.linear_velocity.z)
	return fastest


func _ragno_with(elements: Array) -> Dictionary:
	var table: Dictionary = TableData.load_file("res://table/tables/ragno.json").table
	table.elements.append_array(elements)
	var result := TableData.check(table)
	check(result.ok, "tavolo di prova non valido: %s" % [result.errors])
	return result.table


func test_kickback_relaunches() -> void:
	var stage := _stage()
	var kickback := Kickback.new()
	kickback.setup({"id": "k", "type": "kickback", "x": 0.0, "z": 0.0}, Color.WHITE)
	stage.add_child(kickback)
	var events: Array[String] = []
	kickback.struck.connect(func(_p: Part, kind: String, _b: Ball) -> void: events.append(kind))
	var first := _ball(stage, Vector3(0.0, Ball.RADIUS, -0.5), Vector3(0.0, 0.0, 3.0))
	var up := await _fastest_up(first, 0.3)
	check(up < -5.0 and events == ["kickback"], "pallina non rilanciata: %.2f, eventi %s" % [up, events])
	var second := _ball(stage, Vector3(0.0, Ball.RADIUS, -0.5), Vector3(0.0, 0.0, 3.0))
	var again := await _fastest_up(second, 0.3)
	check(again > -1.0 and events.size() == 1, "rilanciata anche durante la ricarica: %.2f, eventi %s" % [again, events])
	stage.free()


func test_post_bounces() -> void:
	var stage := _stage()
	var post := Post.new()
	post.setup({"id": "p", "type": "post", "x": 0.0, "z": 0.0}, Color.WHITE)
	stage.add_child(post)
	var ball := _ball(stage, Vector3(0.0, Ball.RADIUS, -0.8), Vector3(0.0, 0.0, 20.0))
	var back := await _fastest_up(ball, 0.2)
	check(back < -6.0, "la pallina non torna indietro dal paletto: %.2f" % back)
	stage.free()


func _lit() -> int:
	return tree.get_nodes_in_group("lamp_light").filter(func(l: Node3D) -> bool: return l.visible).size()


func test_light_budget() -> void:
	var stage := Stage.new()
	tree.root.add_child(stage)
	stage.setup()
	stage.set_quality("alta")
	var bulbs := []
	for i in 10:
		bulbs.append({"id": "b%d" % i, "type": "lamp", "x": -1.0 + i * 0.2, "z": 2.0, "style": "bulb"})
	var table := _ragno_with(bulbs)
	var built := TableBuilder.build(table, Modes.get_mode("classica"), TableTheme.of(table))
	stage.add_child(built.root)
	await tree.process_frame
	check(tree.get_nodes_in_group("lamp_light").size() == 10 and _lit() == 8, "in Alta %d luci accese su %d" % [_lit(), tree.get_nodes_in_group("lamp_light").size()])
	stage.set_quality("bassa")
	check(_lit() == 0, "in Bassa %d luci accese" % _lit())
	stage.set_quality("alta")
	stage.free()


func test_lamp_styles_build() -> void:
	check(Lamp.FLASH_EVENTS.map(func(pair: Array) -> String: return pair[0]) == TableData.CHOICES.lamp.flash,
		"eventi delle luci diversi da quelli del formato")
	var lamps := []
	for style: String in TableData.CHOICES.lamp.style:
		lamps.append({"id": "l_" + style, "type": "lamp", "x": 0.0, "z": 1.0, "style": style, "flash": "bumper"})
	var table := _ragno_with(lamps)
	var game := Game.new()
	tree.root.add_child(game)
	game.start(table, "classica")
	await tree.process_frame
	var mine: Array = game.parts.filter(func(p: Part) -> bool: return p is Lamp and str(p.data.id).begins_with("l_"))
	check(mine.size() == 4, "stili costruiti: %d su 4" % mine.size())
	check(mine.all(func(l: Lamp) -> bool: return l.burst_left == 0.0), "lampo prima del colpo")
	var bumper: Part = game.parts.filter(func(p: Part) -> bool: return p is Bumper)[0]
	bumper.struck.emit(bumper, "bumper", null)
	check(mine.all(func(l: Lamp) -> bool: return l.burst_left > 0.0), "un colpo di bumper non fa lampeggiare le luci")
	game.free()


func _ticks(seconds: float) -> int:
	return int(seconds * Engine.physics_ticks_per_second / Engine.time_scale)


## Aspetta (in tempo simulato) che `done` diventi vero.
func _until(done: Callable, seconds: float) -> bool:
	for i in _ticks(seconds):
		if done.call():
			return true
		await tree.physics_frame
	return done.call()


func _meshes(node: Node) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	for child in node.get_children():
		if child is MeshInstance3D:
			out.append(child)
		out.append_array(_meshes(child))
	return out


## Elevatore nell'origine con l'imbocco verso l'alto del tavolo: la pallina che scende ci entra.
func _lift(stage: Node3D) -> Lift:
	var lift := Lift.new()
	lift.setup({"id": "l", "type": "lift", "x": 0.0, "z": 0.0, "angle": 180.0,
		"path": [[0.8, 0.55, 0.6], [1.0, 0.3, 1.4], [1.0, 0.0, 2.2]]}, Color.WHITE)
	stage.add_child(lift)
	return lift


func test_lift_carries_ball_to_ramp() -> void:
	var stage := _stage()
	var lift := _lift(stage)
	var events: Array[String] = []
	lift.struck.connect(func(_p: Part, kind: String, _b: Ball) -> void: events.append(kind))
	var ball := _ball(stage, Vector3(0.0, Ball.RADIUS, -1.5), Vector3(0.0, 0.0, 2.0))
	var highest := 0.0
	var landed := false
	for i in _ticks(10.0):
		await tree.physics_frame
		highest = maxf(highest, ball.position.y - Ball.RADIUS)
		var to_end := Vector2(ball.position.x - 1.0, ball.position.z - 2.2).length()
		if events == ["lift"] and ball.position.y < Ball.RADIUS + 0.03 and to_end < 0.8:
			landed = true
			break
	check(events == ["lift"], "eventi dell'elevatore: %s" % [events])
	check(highest >= lift.top - 0.01, "quota massima %.2f, cima %.2f" % [highest, lift.top])
	check(landed, "la pallina non arriva in fondo alla rampa d'uscita: %s" % ball.position)
	stage.free()


func test_lift_spacing() -> void:
	var stage := _stage()
	_lift(stage)
	var first := _ball(stage, Vector3(0.0, Ball.RADIUS, -1.5), Vector3(0.0, 0.0, 2.0))
	var second := _ball(stage, Vector3(0.0, Ball.RADIUS, -2.3), Vector3(0.0, 0.0, 2.0))
	var closest := INF
	for i in _ticks(5.0):
		await tree.physics_frame
		var rising := [first, second].filter(func(b: Ball) -> bool:
			return Vector2(b.position.x, b.position.z).length() < 0.05 and b.position.y > Ball.RADIUS + 0.02)
		if rising.size() == 2:
			closest = minf(closest, absf(first.position.y - second.position.y))
	check(closest < INF, "le due palline non salgono insieme")
	check(closest >= Lift.PITCH - 0.01, "palline troppo vicine sulla vite: %.3f" % closest)
	stage.free()


func test_high_ramp_closed() -> void:
	var stage := _stage()
	var ramp := Ramp.new()
	ramp.setup({"id": "r", "type": "ramp", "path": [[0.0, 0.7, 0.0], [0.0, 0.5, 1.0], [0.0, 0.25, 2.0], [0.0, 0.0, 3.0]]}, Color.WHITE)
	stage.add_child(ramp)
	var start: Vector3 = ramp.curve.sample_baked(0.25, true)
	var ball := _ball(stage, start + Vector3(0, Ball.RADIUS + 0.01, 0), Vector3(0.0, 0.0, -6.0))
	var lowest := INF
	for i in _ticks(0.25):
		await tree.physics_frame
		lowest = minf(lowest, ball.position.y)
	check(lowest > 0.45, "la pallina cade dall'inizio della rampa: quota minima %.2f" % lowest)
	stage.free()


## Rampa che scende fino al piano (come l'uscita di un elevatore): la pallina che rotola sotto il tratto alto non entra
## nel tunnel sotto il tratto basso, dove resterebbe incastrata.
func test_descending_ramp_closed_underneath() -> void:
	var stage := _stage()
	var ramp := Ramp.new()
	ramp.setup({"id": "r", "type": "ramp", "path": [[0.0, 0.8, -2.0], [0.0, 0.55, -1.0], [0.0, 0.3, 0.0], [0.0, 0.0, 1.0]]}, Color.WHITE)
	stage.add_child(ramp)
	# oltre questo punto il fondo della rampa è sotto la quota libera
	var free_end := -2.0
	for i in 400:
		var p: Vector3 = ramp.curve.sample_baked(ramp.curve.get_baked_length() * i / 399.0, true)
		if p.y >= Ramp.CLEARANCE:
			free_end = p.z
	var ball := _ball(stage, Vector3(0.0, Ball.RADIUS, -1.8), Vector3(0.0, 0.0, 4.0))
	var farthest := -INF
	for i in _ticks(1.5):
		await tree.physics_frame
		farthest = maxf(farthest, ball.position.z)
	check(farthest < free_end, "la pallina entra sotto il tratto basso della rampa: z %.2f oltre %.2f" % [farthest, free_end])
	stage.free()


func test_wire_ramp() -> void:
	var stage := _stage()
	var path := [[0.0, 0.0, 2.0], [0.0, 0.3, 0.6], [0.0, 0.55, -0.6], [0.0, 0.5, -1.4]]
	var see_through := {}
	var wire: Ramp = null
	for style: String in ["plastic", "wire"]:
		var ramp := Ramp.new()
		ramp.setup({"id": style, "type": "ramp", "path": path, "style": style}, Color.WHITE)
		see_through[style] = _meshes(ramp).filter(func(m: MeshInstance3D) -> bool:
			return (m.material_override as BaseMaterial3D).transparency != BaseMaterial3D.TRANSPARENCY_DISABLED).size()
		if style == "wire":
			wire = ramp
			stage.add_child(ramp)
		else:
			ramp.free()
	check(see_through.plastic > 0 and see_through.wire == 0, "fondo della rampa di filo ancora disegnato: %s" % see_through)
	var events: Array[String] = []
	wire.struck.connect(func(_p: Part, kind: String, _b: Ball) -> void: events.append(kind))
	_ball(stage, Vector3(0.0, Ball.RADIUS, 2.4), Vector3(0.0, 0.0, -16.0))
	check(await _until(func() -> bool: return events == ["ramp"], 1.5), "tiro sulla rampa di filo senza evento: %s" % [events])
	stage.free()


func _part(game: Game, id: String) -> Part:
	for part in game.parts:
		if part.data.id == id:
			return part
	return null


## Posa la pallina dentro una buca: la buca la cattura al passo successivo.
func _drop_in(game: Game, ball: Ball, id: String) -> void:
	var hole := _part(game, id)
	ball.cooldown = 0.0
	ball.place(Vector3(hole.position.x, Ball.RADIUS, hole.position.z))


func _game_with(elements: Array) -> Game:
	var table := TableLibrary.new().blank()
	table.elements.append_array(elements)
	var result := TableData.check(table)
	check(result.ok, "tavolo di prova non valido: %s" % [result.errors])
	var game := Game.new()
	tree.root.add_child(game)
	game.start(result.table, "classica")
	return game


## Registro dei colpi: [id del pezzo, evento, posizione della pallina].
func _log(game: Game) -> Array:
	var log := []
	for part in game.parts:
		part.struck.connect(func(p: Part, kind: String, b: Ball) -> void:
			log.append([p.data.id, kind, b.position if b != null else Vector3.ZERO]))
	return log


func _ejected_from(log: Array, id: String) -> Array:
	return log.filter(func(l: Array) -> bool: return l[0] == id and l[1] == "eject")


func test_passages() -> void:
	var game := _game_with([
		{"id": "A", "type": "kicker", "x": -1.5, "z": -1.0, "to": "B", "hold": 0.2, "travel": 0.3},
		{"id": "B", "type": "kicker", "x": 0.5, "z": -1.0, "hold": 0.2},
		{"id": "C", "type": "kicker", "x": -1.5, "z": -2.5, "to": "plunger-1", "hold": 0.2, "travel": 0.3},
		{"id": "D", "type": "kicker", "x": 0.0, "z": -2.5, "to": "r", "hold": 0.2, "travel": 0.3, "power": 3.0},
		{"id": "r", "type": "ramp", "path": [[1.0, 0.7, -3.8], [1.4, 0.45, -3.0], [1.5, 0.2, -2.0], [1.5, 0.0, -1.2]]},
		{"id": "E", "type": "kicker", "x": -0.5, "z": -4.0, "to": "l", "hold": 0.2, "travel": 0.3},
		{"id": "l", "type": "lift", "x": -1.5, "z": -4.0, "path": [[-1.8, 0.5, -3.3], [-2.0, 0.2, -2.6], [-2.0, 0.0, -1.9]]},
	])
	var log := _log(game)
	var ball: Ball = game.balls[0]
	# buca → buca: la seconda la trattiene e la espelle, la prima no
	_drop_in(game, ball, "A")
	check(await _until(func() -> bool: return not _ejected_from(log, "B").is_empty(), 3.0), "A→B: nessuna espulsione da B (%s)" % [log])
	var from_b := _ejected_from(log, "B")
	check(_ejected_from(log, "A").is_empty() and not from_b.is_empty()
		and Vector2(from_b[0][2].x - 0.5, from_b[0][2].z + 1.0).length() < 0.1, "A→B: %s" % [log])
	# buca → lanciatore
	_drop_in(game, ball, "C")
	check(await _until(func() -> bool: return game.waiting_ball() == ball, 3.0), "C→lanciatore: la pallina non aspetta il lancio (%s)" % ball.position)
	# buca → rampa: riparte dall'inizio e scende fino in fondo
	_drop_in(game, ball, "D")
	check(await _until(func() -> bool:
		return ball.position.y < Ball.RADIUS + 0.03 and Vector2(ball.position.x - 1.5, ball.position.z + 1.2).length() < 0.8, 5.0),
		"D→rampa: la pallina non arriva in fondo (%s)" % ball.position)
	check(not log.any(func(l: Array) -> bool: return l[0] == "r" and l[1] == "ramp"), "la pallina posata dal passaggio conta come tiro in rampa")
	# buca → elevatore
	_drop_in(game, ball, "E")
	check(await _until(func() -> bool: return log.any(func(l: Array) -> bool: return l[0] == "l" and l[1] == "lift"), 6.0),
		"E→elevatore: nessun giro (%s)" % [log])
	game.free()


func test_broken_passages() -> void:
	var elements := [
		{"id": "S", "type": "kicker", "x": -1.5, "z": -1.0, "to": "S", "hold": 0.2, "travel": 0.3},
		{"id": "M", "type": "kicker", "x": 0.5, "z": -1.0, "to": "sparita", "hold": 0.2, "travel": 0.3},
		{"id": "P", "type": "kicker", "x": -1.5, "z": -2.5, "to": "Q", "hold": 0.2, "travel": 0.3},
		{"id": "Q", "type": "kicker", "x": 0.5, "z": -2.5, "to": "P", "hold": 0.2, "travel": 0.3},
	]
	var table := TableLibrary.new().blank()
	table.elements.append_array(elements.duplicate(true))
	var report := Validator.check(table)
	var about := func(list: Array, id: String) -> bool: return list.any(func(t: String) -> bool: return t.begins_with(id + ":"))
	check(about.call(report.errors, "S") and about.call(report.errors, "M"), "passaggi rotti non segnalati: %s" % [report.errors])
	check(about.call(report.warnings, "P"), "passaggio circolare non segnalato: %s" % [report.warnings])
	var game := _game_with(elements)
	var log := _log(game)
	var ball: Ball = game.balls[0]
	for id: String in ["S", "M", "P"]:
		_drop_in(game, ball, id)
		check(await _until(func() -> bool: return not _ejected_from(log, id).is_empty(), 2.0), "%s: la pallina non esce (%s)" % [id, log])
		var out := _ejected_from(log, id)
		var hole := _part(game, id).position
		check(not out.is_empty() and Vector2(out[0][2].x - hole.x, out[0][2].z - hole.z).length() < 0.1, "%s: uscita altrove %s" % [id, log])
	check(_ejected_from(log, "Q").is_empty(), "la pallina gira tra P e Q: %s" % [log])
	game.free()


func test_degenerate_lift() -> void:
	var elements := [
		{"id": "corta", "type": "lift", "x": -1.5, "z": -1.0, "angle": 180.0, "path": [[-1.5, 0.7, -1.0]]},
		{"id": "sotto", "type": "lift", "x": 0.5, "z": -1.0, "angle": 180.0, "path": [[0.8, 0.3, -0.2], [0.8, -0.4, 0.6]]},
		{"id": "alta", "type": "lift", "x": -1.0, "z": -3.5, "angle": 180.0, "top": 2.0, "path": [[-0.7, 0.5, -2.8], [-0.7, 0.0, -2.0]]},
		{"id": "K", "type": "kicker", "x": 1.5, "z": -3.0, "to": "corta", "hold": 0.2, "travel": 0.3},
	]
	var table := TableLibrary.new().blank()
	table.elements.append_array(elements.duplicate(true))
	var report := Validator.check(table)
	for id: String in ["corta", "sotto", "alta"]:
		check(report.warnings.any(func(t: String) -> bool: return t.begins_with(id + ":")), "nessun avviso per %s: %s" % [id, report.warnings])
	var game := _game_with(elements)
	var log := _log(game)
	var ball: Ball = game.balls[0]
	var lifted := func(id: String) -> bool: return log.any(func(l: Array) -> bool: return l[0] == id and l[1] == "lift")
	var in_play := func() -> bool: return ball.visible and not ball.held and ball.position.y > Ball.RADIUS - 0.05
	# senza rampa d'uscita l'imbocco non prende la pallina, che resta in gioco
	ball.place(Vector3(-1.5, Ball.RADIUS, -2.0), Vector3(0.0, 0.0, 2.0))
	await _until(func() -> bool: return false, 0.5)
	check(not lifted.call("corta") and in_play.call(), "elevatore senza rampa: %s, %s" % [ball.position, log])
	# e la pallina che ci arriva da un passaggio esce dall'imbocco
	_drop_in(game, ball, "K")
	check(await _until(func() -> bool: return in_play.call() and ball.position.distance_to(Vector3(-1.5, Ball.RADIUS, -1.0)) < 0.8, 2.0),
		"passaggio verso l'elevatore senza rampa: %s" % ball.position)
	# punti sotto il piano: la rampa si ferma al piano e la pallina ci arriva
	ball.place(Vector3(0.5, Ball.RADIUS, -2.0), Vector3(0.0, 0.0, 2.0))
	check(await _until(func() -> bool:
		return lifted.call("sotto") and in_play.call() and Vector2(ball.position.x - 0.8, ball.position.z - 0.6).length() < 0.8, 6.0),
		"elevatore con punti sotto il piano: %s, %s" % [ball.position, log])
	# cima sopra il vetro: si abbassa e la pallina non lo tocca
	var alta: Lift = _part(game, "alta")
	check(alta.top <= TableBuilder.GLASS - 0.3 + 0.001, "cima oltre il vetro: %.2f" % alta.top)
	ball.place(Vector3(-1.0, Ball.RADIUS, -4.5), Vector3(0.0, 0.0, 2.0))
	var highest := 0.0
	for i in _ticks(4.0):
		await tree.physics_frame
		highest = maxf(highest, ball.position.y + Ball.RADIUS)
		if lifted.call("alta") and ball.position.y < Ball.RADIUS + 0.03:
			break
	check(lifted.call("alta") and highest <= TableBuilder.GLASS, "elevatore alto: giro %s, sommità %.2f" % [lifted.call("alta"), highest])
	game.free()

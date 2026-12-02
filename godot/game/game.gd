class_name Game
extends Node3D
## Una partita: palline, comandi, punteggio e missioni sul tavolo costruito.

signal event(name: String, value: int, at: Vector3)

## velocità del lancio a carica nulla e piena (unità/s), se il lanciatore non le indica
const LAUNCH_MIN := 13.2
const LAUNCH_MAX := 17.7
const CHARGE_TIME := 1.1
const STUCK_SECONDS := 3.5

var table: Dictionary
var mode: Dictionary
var rules := Rules.new()
var missions := Missions.new()
var balls: Array[Ball] = []
var parts: Array[Part] = []
var flippers: Array[Flipper] = []
var queued := 0
var charge := 0.0

var input_left := false
var input_right := false
var input_plunger := false
var _nudge := false
var _nudge_wait := 0.0
var _spawn := Vector3.ZERO
var _queue_wait := 0.0
var theme: TableTheme
var _drain_z := 0.0
var _lane_x := 0.0
var _exit_z := 0.0
var _limit := Rect2()
var _timers: Array = []  # [secondi, Callable]
var _launch_speed := Vector2(LAUNCH_MIN, LAUNCH_MAX)
var _flashing := {}  # evento → luci che lampeggiano forte
var _lamps_dirty := true  # le luci si ricalcolano solo dopo un evento


func start(p_table: Dictionary, mode_id: String) -> void:
	table = p_table
	theme = TableTheme.of(table)
	_drain_z = TableInfo.drain_z(table)
	_lane_x = TableInfo.lane_x(table)
	_exit_z = TableInfo.lane_exit_z(table)
	_limit = TableInfo.rect(table).grow(1.5)
	for e: Dictionary in table.elements:
		if e.type == "plunger":
			_launch_speed = Vector2(PartFields.value(e, "launch_min"), PartFields.value(e, "launch_max"))
	mode = Modes.for_table(table, mode_id)
	Engine.time_scale = mode.speed
	rules.setup(mode)
	missions.setup(table, mode_id)
	rules.event.connect(func(n: String, v: int) -> void: _emit(n, v))
	missions.progressed.connect(func(_id: String, done: int, _total: int) -> void: _emit("mission_progress", done))
	missions.completed.connect(_on_mission_completed)
	missions.wizard_started.connect(_on_wizard)
	var built := TableBuilder.build(table, mode, theme)
	add_child(built.root)
	parts = built.parts
	flippers = built.flippers
	_spawn = built.plunger
	_flashing = {}
	for part in parts:
		part.struck.connect(_on_struck)
		if part is Lamp and str(part.data.get("flash", "")) != "":
			_flashing.get_or_add(part.data.flash, []).append(part)
	_add_ball(_spawn)
	_update_lamps()


func set_input(left: bool, right: bool, plunger: bool) -> void:
	input_left = left
	input_right = right
	input_plunger = plunger


func nudge() -> void:
	_nudge = true


func in_lane(ball: Ball) -> bool:
	return ball.position.x > _lane_x and ball.position.z > _exit_z


func waiting_ball() -> Ball:
	for ball in balls:
		if in_lane(ball) and ball.auto_launch < 0.0 and ball.position.z > _spawn.z - 0.5 and ball.linear_velocity.length() < 1.0:
			return ball
	return null


## Suggerimento per chi sta imparando.
func hint() -> String:
	if rules.over:
		return theme.text("fine")
	if rules.tilted:
		return theme.text("tilt")
	if waiting_ball() != null:
		return theme.text("lancio")
	if rules.multiball:
		return theme.text("multiball")
	var goal := missions.current()
	var message: String = goal.get("hint", "")
	return message if message != "" else theme.text("libero")

func _add_ball(at: Vector3, velocity := Vector3.ZERO) -> Ball:
	var ball := Ball.new()
	ball.slope_deg = mode.gravity_slope
	ball.position = at
	add_child(ball)
	ball.linear_velocity = velocity
	balls.append(ball)
	for part in parts:
		if part is Gate:
			(part as Gate).balls.append(ball)
	return ball


func _remove_ball(ball: Ball) -> void:
	balls.erase(ball)
	for part in parts:
		if part is Gate:
			(part as Gate).balls.erase(ball)
	ball.queue_free()


func _emit(name: String, value := 0, at := Vector3(0, 0.3, 1.0)) -> void:
	_lamps_dirty = true
	for lamp: Lamp in _flashing.get(name, []):
		lamp.burst()
	event.emit(name, value, at)


func _physics_process(delta: float) -> void:
	if table.is_empty():
		return
	if rules.over:
		for flipper in flippers:
			flipper.pressed = false
		return
	rules.tick(delta)
	_controls(delta)
	_run_timers(delta)
	_feed_queue(delta)
	for ball in balls.duplicate():
		_watch_ball(ball, delta)
		if rules.over:
			return
	if _lamps_dirty:
		_lamps_dirty = false
		_update_lamps()


func _controls(delta: float) -> void:
	for flipper in flippers:
		var up := not rules.tilted and (input_left if flipper.side < 0 else input_right)
		if up and not flipper.pressed:
			_emit("flipper", 0, flipper.position)
		flipper.pressed = up
	var ball := waiting_ball()
	if input_plunger:
		charge = minf(1.0, charge + delta / CHARGE_TIME)
	elif charge > 0.0:
		if ball != null:
			_launch(ball, charge)
		charge = 0.0
	_nudge_wait = maxf(0.0, _nudge_wait - delta)
	if _nudge and _nudge_wait == 0.0 and not rules.tilted:
		_nudge_wait = 0.25
		for b in balls:
			if not b.held and not in_lane(b):
				b.linear_velocity += Vector3(randf_range(-1.2, 1.2), 0.0, -1.1)
		_emit("nudge")
		rules.nudge()
	_nudge = false


func _launch(ball: Ball, power: float) -> void:
	ball.auto_launch = -1.0
	ball.roll(Vector3(0.0, 0.0, -lerpf(_launch_speed.x, _launch_speed.y, power) * randf_range(0.99, 1.01)))
	_emit("launch", int(power * 100.0), ball.position)


func _later(seconds: float, action: Callable) -> void:
	_timers.append([seconds, action])


func _run_timers(delta: float) -> void:
	for timer in _timers.duplicate():
		timer[0] -= delta
		if timer[0] <= 0.0:
			_timers.erase(timer)
			timer[1].call()


func _feed_queue(delta: float) -> void:
	_queue_wait = maxf(0.0, _queue_wait - delta)
	if queued > 0 and _queue_wait == 0.0 and not balls.any(in_lane):
		_add_ball(_spawn).auto_launch = 0.45
		queued -= 1
		_queue_wait = 0.9


func _watch_ball(ball: Ball, delta: float) -> void:
	ball.cooldown = maxf(0.0, ball.cooldown - delta)
	# in multiball una pallina tornata in corsia riparte da sola, altrimenti blocca la coda
	if rules.multiball and ball.auto_launch < 0.0 and waiting_ball() == ball:
		ball.auto_launch = 1.2
	if ball.auto_launch >= 0.0:
		ball.auto_launch -= delta
		if ball.auto_launch < 0.0:
			_launch(ball, 0.85)
	var p := ball.position
	if not p.is_finite() or p.y < -1.0 or not _limit.has_point(Vector2(p.x, p.z)) or (p.z > _drain_z and not in_lane(ball)):
		_drain(ball)
		return
	if not ball.launched and not in_lane(ball) and (p.z < _exit_z or p.x < _lane_x):
		ball.launched = true
		if balls.size() == 1 and not rules.multiball:
			rules.start_save()
	_check_stuck(ball, delta)


## Una pallina incastrata non deve mai bloccare la partita.
func _check_stuck(ball: Ball, delta: float) -> void:
	var cradled := flippers.any(func(f: Flipper) -> bool: return f.pressed and ball.position.distance_to(f.position) < f.length + 0.4)
	if ball.held or cradled or waiting_ball() == ball or ball.position.distance_to(ball.anchor) > 0.2:
		if ball.position.distance_to(ball.anchor) > 0.2:
			ball.set_meta("kicks", 0)
		ball.anchor = ball.position
		ball.still = 0.0
		return
	ball.still += delta
	if ball.still < STUCK_SECONDS:
		return
	ball.still = 0.0
	var kicks: int = ball.get_meta("kicks", 0) + 1
	ball.set_meta("kicks", kicks)
	if kicks >= 3:
		# ultima risorsa: rimessa al centro del campo
		var safe := TableInfo.rescue(table)
		ball.place(Vector3(safe.x, Ball.RADIUS + 0.02, safe.y), Vector3(randf_range(-1.0, 1.0), 0.0, -3.0))
	else:
		ball.roll(Vector3(randf_range(-4.0, 4.0), 0.0, -6.0))


func _drain(ball: Ball) -> void:
	_remove_ball(ball)
	if rules.save_time > 0.0 and not rules.tilted:
		queued += 1
		_emit("save")
		return
	_emit("drain")
	var left := balls.size() + queued
	rules.balls_left(left)
	if left > 0:
		return
	_timers.clear()
	for part in parts:
		part.reset()
	rules.next_ball()
	if not rules.over:
		_add_ball(_spawn)
		_emit("new_ball", rules.ball)


func _on_struck(part: Part, kind: String, _ball: Ball) -> void:
	if rules.tilted:
		return
	var at := part.global_position + Vector3(0, 0.3, 0)
	# il tavolo può decidere i punti di ogni singolo pezzo
	var points := func(standard: int) -> int: return int(part.data.get("score", standard))
	match kind:
		"bumper":
			rules.hit(points.call(150))
			missions.report("bumper")
		"sling":
			rules.add(points.call(20))
		"target":
			rules.hit(points.call(500))
			if (part as Target).drop:
				_check_bank(part as Target)
		"rollover":
			rules.add(points.call(500))
			_check_lanes(part as Rollover)
		"kicker":
			rules.hit(points.call(2000))
			missions.report("kicker")
		"spinner":
			rules.add(points.call(100))
			missions.report("spinner")
		"magnet":
			rules.add(points.call(750))
			missions.report("magnet")
		"kickback":
			rules.add(points.call(100))
			missions.report("kickback")
		"lift":
			# il nodo dell'elevatore sta nell'origine: la scritta va sulla cima
			at = Vector3(part.data.x, (part as Lift).top + 0.4, part.data.z)
			rules.hit(points.call(1000))
			missions.report("lift")
		"ramp":
			var path := (part as Ramp).curve
			at = path.sample_baked(path.get_baked_length() * 0.45) + Vector3(0, 0.4, 0)
			rules.hit(points.call(2500))
			missions.report("ramp")
	_emit(kind, 0, at)


func _check_bank(hit: Target) -> void:
	var bank: Array = parts.filter(func(p: Part) -> bool: return p is Target and p.drop and p.group == hit.group)
	if not bank.all(func(t: Target) -> bool: return t.down or t == hit):
		return
	rules.add(2500)
	_emit("bank", 0, hit.global_position)
	missions.report("bank")
	_later(bank.reduce(func(most: float, t: Target) -> float: return maxf(most, t.reset_after), 0.0), _raise.bind(bank))


## Rialza il banco quando nessuna pallina è sopra i bersagli.
func _raise(bank: Array) -> void:
	for target: Target in bank:
		for ball in balls:
			if ball.position.distance_to(target.position + Vector3(0, ball.position.y, 0)) < 0.45:
				_later(0.5, _raise.bind(bank))
				return
	for target: Target in bank:
		target.reset()


func _check_lanes(hit: Rollover) -> void:
	var group: Array = parts.filter(func(p: Part) -> bool: return p is Rollover and p.group == hit.group)
	if group.size() < 2 or not group.all(func(r: Rollover) -> bool: return r.lit):
		return
	rules.lane_bonus = mini(5, rules.lane_bonus + 1)
	rules.add(2500)
	_emit("lanes", rules.lane_bonus, hit.global_position)
	missions.report("lanes")
	for rollover: Rollover in group:
		rollover.set_lit(false)


func _on_mission_completed(_id: String) -> void:
	rules.add(10000)
	_emit("mission_done")


func _on_wizard() -> void:
	rules.add(25000)
	_emit("wizard")
	var total := int(missions.finale.get("balls", 3))
	if rules.start_multiball(total):
		queued += total - 1


func _update_lamps() -> void:
	for part in parts:
		var lamp := part as Lamp
		if lamp == null:
			continue
		if rules.multiball:
			lamp.state = Lamp.State.BLINK
		elif lamp.mission == "":
			lamp.state = lamp.standing
		elif missions.wanted(lamp.mission):
			lamp.state = Lamp.State.BLINK
		else:
			lamp.state = Lamp.State.OFF if lamp.mission == "citta" else Lamp.State.ON


func _exit_tree() -> void:
	Engine.time_scale = 1.0

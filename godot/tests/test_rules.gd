extends Case


func _rules(mode := "classica") -> Rules:
	var rules := Rules.new()
	rules.setup(Modes.get_mode(mode))
	return rules


func test_combo_grows_and_expires() -> void:
	var rules := _rules()
	for i in 5:
		rules.hit(100)
	check(rules.multiplier == 3, "moltiplicatore %d" % rules.multiplier)
	rules.tick(10.0)
	check(rules.multiplier == 1, "la combo non scade")


func test_save_once_per_ball() -> void:
	var rules := _rules()
	rules.start_save()
	rules.tick(100.0)
	rules.start_save()
	check(rules.save_time == 0.0, "ball save riarmato")
	rules.next_ball()
	rules.start_save()
	check(rules.save_time > 0.0, "ball save assente sulla pallina successiva")


func test_tilt_and_game_over() -> void:
	var rules := _rules()
	for i in 4:
		rules.nudge()
	check(rules.tilted, "niente tilt dopo 4 nudge")
	rules.hit(100)
	check(rules.score == 0, "punti durante il tilt")
	for i in 3:
		rules.next_ball()
	check(rules.over, "partita non terminata")


func test_multiball_ends_with_one_ball() -> void:
	var rules := _rules()
	check(rules.start_multiball() and not rules.start_multiball(), "avvio multiball errato")
	rules.balls_left(2)
	check(rules.multiball, "terminato troppo presto")
	rules.balls_left(1)
	check(not rules.multiball, "non terminato")


func test_mission_order() -> void:
	var missions := Missions.new()
	missions.setup(TableData.load_file("res://table/tables/ragno.json").table, "classica")
	var wizard := [0]
	missions.wizard_started.connect(func() -> void: wizard[0] += 1)
	missions.report("kicker")
	check(wizard[0] == 0, "finale avviato troppo presto")
	for i in 3:
		missions.report("ramp")
	for i in 2:
		missions.report("bank")
	check(missions.wanted("finale"), "finale non indicato")
	missions.report("kicker")
	check(wizard[0] == 1 and missions.wanted("ragnatela") and not missions.wanted("finale"), "azzeramento errato")


func test_table_format() -> void:
	var good := TableData.load_file("res://table/tables/ragno.json")
	check(good.ok, str(good.errors))
	var table: Dictionary = good.table
	var bad: Array[String] = ["{ no", "[]", "{}", JSON.stringify(table.merged({"version": 1}, true)), JSON.stringify(table.merged({"id": "../x"}, true)), JSON.stringify(table.merged({"missions": [{"id": "a", "event": "boh"}]}, true)), JSON.stringify(table.merged({"theme": 4}, true)),
		JSON.stringify(table.merged({"outline": [[0, 0], [1, 1]]}, true)),
		JSON.stringify(table.merged({"elements": [{"type": "drago", "id": "a"}]}, true)),
		JSON.stringify(table.merged({"elements": [{"type": "bumper", "id": "a", "x": "uno", "z": 0}]}, true))]
	for text in bad:
		var result := TableData.parse(text)
		check(not result.ok and not result.errors.is_empty(), "accettato: %s" % text.left(60))


func test_missing_theme_falls_back() -> void:
	var theme := TableTheme.of({})
	check(theme.text("lancio").length() > 5 and theme.title() == "FLIPPER", "tema mancante non gestito")


func test_ragno_geometry() -> void:
	var table: Dictionary = TableData.load_file("res://table/tables/ragno.json").table
	check(is_equal_approx(TableInfo.drain_z(table), 5.05), "scarico %f" % TableInfo.drain_z(table))
	check(is_equal_approx(TableInfo.lane_exit_z(table), -2.4), "uscita corsia %f" % TableInfo.lane_exit_z(table))
	check(is_equal_approx(TableInfo.lane_x(table), 2.13), "corsia %f" % TableInfo.lane_x(table))


func test_old_version_and_no_missions() -> void:
	var table: Dictionary = TableData.load_file("res://table/tables/ragno.json").table.duplicate(true)
	for key in ["theme", "art", "missions", "finale"]:
		table.erase(key)
	table.version = 2
	var result := TableData.check(table)
	check(result.ok and result.table.version == TableData.VERSION, "conversione: %s" % [result.errors])
	var missions := Missions.new()
	missions.setup(result.table, "facile")
	missions.report("ramp")
	check(not missions.ready_for_wizard() and missions.current().is_empty(), "tavolo senza missioni")


func test_curved_outline() -> void:
	var square := {"outline": [[0, 0], [4, 0, 1], [4, 4], [0, 4]]}
	var points := TableInfo.polygon(square)
	check(points.size() > 10 and not points.has(Vector2(4, 0)), "angolo non arrotondato")

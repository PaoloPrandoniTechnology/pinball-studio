extends Case
## Misure sul motore fisico: attraversamenti, potenza dei flipper, appoggio.


func _stage() -> Node3D:
	var stage := Node3D.new()
	tree.root.add_child(stage)
	var ground := Shapes.static_body(Shapes.box_shape(Vector3(20, 0.5, 30)), 0.12, 0.3)
	ground.position.y = -0.25
	stage.add_child(ground)
	var glass := Shapes.static_body(Shapes.box_shape(Vector3(20, 0.2, 30)), 0.0, 0.0)
	glass.position.y = 1.2
	stage.add_child(glass)
	return stage


func _ball(stage: Node3D, at: Vector3, velocity := Vector3.ZERO) -> Ball:
	var ball := Ball.new()
	ball.position = at
	stage.add_child(ball)
	ball.linear_velocity = velocity
	return ball


func _flipper(stage: Node3D, length := 0.8) -> Flipper:
	var flipper := Flipper.new()
	flipper.setup(-1, length)
	flipper.up_speed = 24.0
	stage.add_child(flipper)
	return flipper


func test_fast_ball_does_not_cross_wall() -> void:
	var stage := _stage()
	var wall := Wall.new()
	wall.setup({"x1": -3.0, "z1": 0.0, "x2": 3.0, "z2": 0.0, "thickness": 0.05}, Color.WHITE)
	stage.add_child(wall)
	for x in [-2.0, -0.7, 0.4, 1.8]:
		var ball := _ball(stage, Vector3(x, Ball.RADIUS, 3.0), Vector3(0, 0, -Ball.MAX_SPEED))
		var furthest := 3.0
		for i in 240:
			await tree.physics_frame
			furthest = minf(furthest, ball.position.z)
		check(furthest > 0.0, "attraversata la parete: z minimo %.3f" % furthest)
		ball.free()


func test_flipper_never_tunnels() -> void:
	var stage := _stage()
	var flipper := _flipper(stage)
	for i in 20:
		var along := 0.15 + 0.62 * i / 19.0
		var ball := _ball(stage, Vector3(along * 0.87, Ball.RADIUS, -0.9), Vector3(0, 0, 9.0 + i % 5 * 3.0))
		var crossed := false
		for t in 480:
			flipper.pressed = (t + i * 7) % 90 < 45
			await tree.physics_frame
			var local := flipper.transform.affine_inverse() * ball.position
			# attraversata: sotto la linea mediana mentre è dentro la lunghezza del flipper
			if local.x > 0.05 and local.x < flipper.length - 0.05 and local.z > 0.02 and local.z < 0.5:
				crossed = true
		check(not crossed, "flipper attraversato, posizione %d" % i)
		ball.free()
		flipper.pressed = false
		await wait(0.2)


func test_flipper_shot_reaches_upper_half() -> void:
	var stage := _stage()
	var best := 0.0
	var speeds: Array[float] = []
	for start in [0.35, 0.45, 0.55, 0.65]:
		var flipper := _flipper(stage)
		var dir := Vector3(cos(deg_to_rad(30.0)), 0, sin(deg_to_rad(30.0)))
		var ball := _ball(stage, dir * start + Vector3(0.115 * 0.5, Ball.RADIUS, -0.115 * 0.9 - 0.12))
		await wait(0.12)
		flipper.pressed = true
		var top := ball.position.z
		var fastest := 0.0
		for i in 1440:
			await tree.physics_frame
			top = minf(top, ball.position.z)
			fastest = maxf(fastest, ball.linear_velocity.length())
		speeds.append(snappedf(fastest, 0.1))
		best = maxf(best, -top)
		ball.free()
		flipper.free()
	print("     velocità dei tiri: ", speeds, "  distanza massima risalita: ", snappedf(best, 0.1))
	check(best > 5.0, "il tiro migliore risale solo %.2f unità" % best)


func test_cradle_holds() -> void:
	var stage := _stage()
	var flipper := _flipper(stage)
	var guide := Wall.new()
	guide.setup({"x1": -0.9, "z1": -0.58, "x2": -0.04, "z2": -0.09}, Color.WHITE)
	stage.add_child(guide)
	flipper.pressed = true
	await wait(0.2)
	var ball := _ball(stage, Vector3(0.4, Ball.RADIUS, -0.75))
	await wait(3.0)
	check(ball.position.z < 0.2 and ball.position.x < flipper.length, "pallina sfuggita: %s" % ball.position)
	check(ball.linear_velocity.length() < 0.6, "pallina non ferma: %.2f" % ball.linear_velocity.length())

extends SceneTree
## godot --headless --fixed-fps 60 --path godot -s tests/run_tests.gd [-- nome_file]


## Un errore di script durante un test lo fa fallire.
class ErrorCounter extends Logger:
	var errors: Array[String] = []

	func _log_error(_function: String, file: String, line: int, code: String, rationale: String, _notify: bool, type: int, _backtraces: Array[ScriptBacktrace]) -> void:
		if type != ERROR_TYPE_WARNING:
			errors.append("%s:%d %s %s" % [file, line, code, rationale])


var _counter := ErrorCounter.new()


func _initialize() -> void:
	OS.add_logger(_counter)
	_run.call_deferred()


func _run() -> void:
	var only := OS.get_cmdline_user_args()
	var failed := 0
	var total := 0
	for file in DirAccess.get_files_at("res://tests"):
		if not file.begins_with("test_") or not file.ends_with(".gd"):
			continue
		if only.size() > 0 and not file.contains(only[0]):
			continue
		var script: GDScript = load("res://tests/" + file)
		if script == null or not script.can_instantiate():
			print("FAIL ", file, " (non compila)")
			failed += 1
			continue
		for method in script.get_script_method_list():
			var name: String = method.name
			if not name.begins_with("test_"):
				continue
			var case: Case = script.new()
			case.tree = self
			total += 1
			_counter.errors.clear()
			await case.call(name)
			if not _counter.errors.is_empty():
				case.failures.append_array(_counter.errors.slice(0, 2))
			for node in root.get_children():
				node.queue_free()
			await process_frame
			Engine.time_scale = 1.0
			if case.failures.is_empty():
				print("ok   ", file, " ", name)
			else:
				failed += 1
				print("FAIL ", file, " ", name, ": ", "; ".join(case.failures.slice(0, 5)))
	print("%d test, %d falliti" % [total, failed])
	quit(1 if failed > 0 or total == 0 else 0)

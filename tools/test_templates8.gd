extends SceneTree
## Run in a disposable project copy with application/config/name = NodeForgeTest8_<unique id>.
## godot --headless --audio-driver Dummy --path <copy> --script res://tools/test_templates8.gd

const Templates = preload("res://addons/nodeforge/core/graph_templates.gd")
const Compiler = preload("res://addons/nodeforge/core/compiler.gd")
const Validator = preload("res://addons/nodeforge/core/graph_validator.gd")
const SAVE_PATH := "user://savegame.cfg"

var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func _check(condition: bool, message: String) -> bool:
	print(("PASS " if condition else "FAIL ") + message)
	if not condition:
		failures += 1
	return condition

func _run() -> void:
	# Production code writes to the default save path. Only use an empty test application's data directory.
	var app_name := str(ProjectSettings.get_setting("application/config/name", ""))
	if not app_name.begins_with("NodeForgeTest8_") or OS.get_user_data_dir().get_file() != app_name:
		push_error("Run this script in a project copy named NodeForgeTest8_<unique id>.")
		quit(2)
		return
	if FileAccess.file_exists(SAVE_PATH) or DirAccess.dir_exists_absolute(SAVE_PATH):
		push_error("The test save path already exists. Choose a fresh test application name.")
		quit(2)
		return

	var door_script := _compile("door_flipflop_tween", "Node3D")
	var button_script := _compile("pause_save_hud", "Button")
	if door_script != null:
		_test_door(door_script)
	if button_script != null:
		_test_score(button_script)
	print("TEMPLATE_FAILURES=%d" % failures)
	quit(0 if failures == 0 else 1)

func _compile(template_id: String, base: String) -> GDScript:
	var graph := Templates.create_from_template(template_id, template_id, base)
	var issues := Validator.validate(graph)
	_check(issues.is_empty(), "%s validates (%s)" % [template_id, issues])
	var gd := GDScript.new()
	for language in ["gdscript", "csharp", "cpp"]:
		var compiled := Compiler.compile_graph(graph, language)
		_check(compiled.ok, "%s emits %s" % [template_id, language])
		var code := str(compiled.code)
		if template_id == "pause_save_hud":
			var roll: String = {"gdscript": "randi_range(", "csharp": "GD.RandRange(", "cpp": "UtilityFunctions::randi_range("}[language]
			_check(code.count(roll) == 1, "%s emits exactly one random roll" % language)
		if language == "gdscript":
			gd.source_code = code
	if not _check(gd.reload() == OK, "%s parses in Godot" % template_id):
		return null
	return gd

func _door(parent: Node3D, script: GDScript, where: Vector3, radius: float, offset: Vector3) -> Node3D:
	var door := Node3D.new()
	door.position = where
	door.set_script(script)
	door.set("interaction_radius", radius)
	door.set("opening_offset", offset)
	parent.add_child(door)
	return door

func _press(keycode: Key = KEY_E, echo := false) -> void:
	var event := InputEventKey.new()
	event.keycode = keycode
	event.pressed = true
	event.echo = echo
	root.push_input(event)

func _advance(seconds: float) -> void:
	for tween in get_processed_tweens():
		if tween.is_valid():
			tween.custom_step(seconds)

func _test_door(script: GDScript) -> void:
	if InputMap.has_action("interact"):
		InputMap.erase_action("interact")
	var parent := Node3D.new()
	parent.position = Vector3(12, 4, -20)
	parent.rotation.y = 0.6
	root.add_child(parent)
	var origin := Vector3(5, 2, 1)
	var offset := Vector3(0, 7, -1)
	var a := _door(parent, script, origin, 3.0, offset)
	var b_start := origin + Vector3(2, 0, 0)
	var b := _door(parent, script, b_start, 1.0, Vector3(1, 0, 0))
	var player := Node3D.new()
	player.position = origin
	parent.add_child(player)
	_press()
	_advance(1.0)
	_check(a.position.is_equal_approx(origin) and b.position.is_equal_approx(b_start), "an ungrouped actor cannot interact")

	player.add_to_group("player")
	player.position += Vector3(20, 0, 0)
	_press()
	_advance(1.0)
	_check(a.position.is_equal_approx(origin) and b.position.is_equal_approx(b_start), "out-of-range input leaves both doors closed")

	player.position = origin + Vector3(1.5, 0, 0)
	_press()
	_advance(1.0)
	_check(a.position.is_equal_approx(origin) and b.position.is_equal_approx(b_start + Vector3.RIGHT), "only the nearest eligible door opens at its own offset")
	_press()
	_advance(1.0)
	_check(b.position.is_equal_approx(b_start), "second press closes to the initial local position")

	# Two doors at exactly the same distance. The first door in scene order wins.
	parent.rotation.y = 0.0
	player.position = origin + Vector3.RIGHT
	_press()
	_advance(1.0)
	_check(a.position.is_equal_approx(origin + offset) and b.position.is_equal_approx(b_start), "equal-distance input toggles exactly one door")
	parent.position += Vector3(8, 0, -3)
	parent.rotation.y = 0.4
	player.position = origin
	_press()
	_advance(0.25)
	_check(not a.position.is_equal_approx(origin + offset) and not a.position.is_equal_approx(origin), "closing starts from the open door under a moving parent")
	_press()
	_advance(0.13)
	_press()
	_advance(2.0)
	_check(a.position.is_equal_approx(origin) and b.position.is_equal_approx(b_start), "rapid reversals finish at the intended endpoint")
	_press(KEY_E, true)
	_advance(1.0)
	_check(a.position.is_equal_approx(origin), "keyboard echo does not toggle the door")

	player.position = origin + Vector3(1.3, 0, 1)
	_press()
	_advance(1.0)
	_check(b.position.is_equal_approx(b_start) and a.position.is_equal_approx(origin + offset), "a closer door outside its own radius yields to an eligible door")
	var mapped_key := InputEventKey.new()
	mapped_key.keycode = KEY_F
	InputMap.add_action("interact")
	InputMap.action_add_event("interact", mapped_key)
	player.position = b_start
	_press(KEY_E)
	_advance(1.0)
	_check(b.position.is_equal_approx(b_start), "mapped interact action takes precedence over E")
	_press(KEY_F)
	_advance(1.0)
	_check(b.position.is_equal_approx(b_start + Vector3.RIGHT), "remapped interact key opens the closest door")
	InputMap.erase_action("interact")
	parent.free()

func _test_score(script: GDScript) -> void:
	var parent := Control.new()
	root.add_child(parent)
	var label := Label.new()
	label.name = "ScoreLabel"
	parent.add_child(label)
	var button := Button.new()
	button.set_script(script)
	parent.add_child(button)

	button.pressed.emit()
	var cfg := ConfigFile.new()
	_check(cfg.load(SAVE_PATH) == OK, "first click creates the save file")
	cfg.set_value("unrelated", "preserved", 42)
	_check(cfg.save(SAVE_PATH) == OK, "test save fixture is writable")
	var matches := true
	for index in 12:
		button.pressed.emit()
		cfg = ConfigFile.new()
		if cfg.load(SAVE_PATH) != OK:
			matches = false
			break
		var score := int(cfg.get_value("player", "high_score", -1))
		matches = matches and score >= 100 and score <= 999 and label.text == "Saved Score: %d" % score
	_check(matches, "12 consecutive clicks display exactly the score persisted on disk")
	_check(cfg.get_value("unrelated", "preserved", 0) == 42, "saving a new score preserves other keys")
	# Replace our test file with a directory so writing to the default filename must fail.
	if _check(DirAccess.remove_absolute(SAVE_PATH) == OK and DirAccess.make_dir_absolute(SAVE_PATH) == OK, "unwritable save fixture created"):
		button.pressed.emit()
		_check(label.text == "Score could not be saved.", "failed writes display an error in the HUD")
		_check(DirAccess.remove_absolute(SAVE_PATH) == OK, "test save directory cleaned")
	button.free()
	parent.free()

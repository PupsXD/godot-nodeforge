extends SceneTree
## godot --headless --audio-driver Dummy --path <isolated-project> --script res://tools/test_abilities8.gd

const Abilities = preload("res://addons/nodeforge/designer/abilities.gd")
const Graph = preload("res://addons/nodeforge/core/graph_model.gd")
const Compiler = preload("res://addons/nodeforge/core/compiler.gd")
const Validator = preload("res://addons/nodeforge/core/graph_validator.gd")

class Target extends StaticBody3D:
	var damage_received := 0.0
	func take_damage(amount: float) -> void:
		damage_received += amount

var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	for action in ["move_left", "move_right", "move_forward", "move_back", "sprint", "fire"]:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
	if InputMap.has_action("dash"):
		InputMap.erase_action("dash")
	await _dash_alone()
	await _combined()
	print("ABILITY_FAILURES=%d" % failures)
	quit(0 if failures == 0 else 1)

func _check(condition: bool, message: String) -> bool:
	print(("PASS " if condition else "FAIL ") + message)
	if not condition:
		failures += 1
	return condition

func _script_for(ids: Array, with_movement := false) -> GDScript:
	var graph := Graph.new()
	graph.base_class = "CharacterBody3D"
	for id in ids:
		Abilities.add(graph, id)
	if with_movement:
		var stamina: Dictionary
		for node in graph.nodes:
			if node.type == "designer/stamina":
				stamina = node
		var movement := graph.add_node("move/wasd_character", Vector2(700, 600), {"face_move_dir": false}, {"speed": 1.0, "sprint_speed": 5.0, "gravity": 0.0})
		graph.add_connection(stamina.id, "out", movement.id, "in", true)
		var tick := graph.get_input_connection(stamina.id, "delta")
		graph.add_connection(tick.from_node, "delta", movement.id, "delta")
	var issues := Validator.validate(graph)
	_check(issues.is_empty(), "ability graph validates %s: %s" % [ids, issues])
	var compiled := Compiler.compile_graph(graph, "gdscript")
	if not _check(compiled.ok, "ability graph emits GDScript %s" % [ids]):
		return null
	var script := GDScript.new()
	script.source_code = compiled.code
	if not _check(script.reload() == OK, "ability graph parses %s" % [ids]):
		return null
	return script

func _shape(body: CollisionObject3D, size: Vector3) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	var collider := CollisionShape3D.new()
	collider.shape = shape
	body.add_child(collider)

func _actor(script: GDScript) -> CharacterBody3D:
	var body := CharacterBody3D.new()
	_shape(body, Vector3.ONE)
	body.set_script(script)
	body.set("dash_distance", 8.0)
	return body

func _dash() -> void:
	var key := InputEventKey.new()
	key.pressed = true
	key.keycode = KEY_Q
	root.push_input(key)

func _shoot() -> void:
	var event := InputEventAction.new()
	event.action = "fire"
	event.pressed = true
	root.push_input(event)

func _dash_alone() -> void:
	var script := _script_for(["dash"])
	if script == null:
		return
	var world := Node3D.new()
	root.add_child(world)
	var actor := _actor(script)
	world.add_child(actor)
	await physics_frame
	Input.action_press("move_right")
	_dash()
	_check(actor.global_position.is_equal_approx(Vector3.RIGHT * 8.0), "Q dashes in the requested direction without stamina")
	_dash()
	_check(actor.global_position.is_equal_approx(Vector3.RIGHT * 8.0), "cooldown blocks an immediate second dash")
	Input.action_release("move_right")
	world.free()

func _combined() -> void:
	var script := _script_for(["stamina", "dash", "shooting"], true)
	if script == null:
		return
	var world := Node3D.new()
	root.add_child(world)
	var camera := Camera3D.new()
	camera.position = Vector3(0, 0, 4)
	world.add_child(camera)
	camera.make_current()
	var actor := _actor(script)
	actor.set("stamina_max", 40.0)
	actor.set("stamina_regen", 10.0)
	actor.set("shot_damage", 14.0)
	actor.set("shot_cooldown", 10.0)
	world.add_child(actor)
	actor.set_physics_process(false)

	var wall := StaticBody3D.new()
	wall.position.z = -2.0
	_shape(wall, Vector3(6, 4, 0.1))
	world.add_child(wall)
	var target := Target.new()
	target.position.z = -8.0
	_shape(target, Vector3(2, 2, 1))
	world.add_child(target)
	await physics_frame
	await physics_frame
	_check(is_equal_approx(actor.get("_nf_stamina"), 40.0), "exported maximum fills stamina on spawn")
	_dash()
	_check(actor.position.z < -0.5 and actor.position.z > -1.6, "dash sweeps the body and stops at a thin wall")
	_check(is_equal_approx(actor.get("_nf_stamina"), 20.0), "successful dash charges its cost once")
	_dash()
	_check(is_equal_approx(actor.get("_nf_stamina"), 20.0), "cooldown does not consume stamina")
	_shoot()
	_check(is_zero_approx(target.damage_received), "solid cover blocks shots")
	wall.free()
	actor.position = Vector3.ZERO
	actor.set("shot_cooldown", 0.0)
	await physics_frame
	await physics_frame
	_shoot()
	_check(is_equal_approx(target.damage_received, 14.0), "camera shot passes its owner and damages the hit body")
	actor.set("shot_cooldown", 10.0)
	_shoot()
	_check(is_equal_approx(target.damage_received, 14.0), "shot cooldown suppresses the next hit")

	Input.action_press("sprint")
	actor._physics_process(0.5)
	_check(is_equal_approx(actor.get("_nf_stamina"), 25.0), "holding sprint while idle regenerates stamina")
	Input.action_press("move_right")
	actor._physics_process(0.5)
	_check(is_equal_approx(actor.get("_nf_stamina"), 16.0) and is_equal_approx(actor.velocity.x, 5.0), "moving sprint drains by elapsed time and uses sprint speed")
	actor._physics_process(2.0)
	_check(is_zero_approx(actor.get("_nf_stamina")) and is_equal_approx(actor.velocity.x, 1.0), "exhaustion immediately switches movement to walk")
	Input.action_release("sprint")
	Input.action_release("move_right")
	actor._physics_process(10.0)
	_check(is_equal_approx(actor.get("_nf_stamina"), 40.0) and actor.get("_nf_can_sprint"), "rest restores sprint and clamps to the maximum")
	actor.free()
	var tired := _actor(script)
	tired.set("stamina_max", 10.0)
	world.add_child(tired)
	tired.set_physics_process(false)
	_dash()
	_check(tired.global_position.is_zero_approx() and is_equal_approx(tired.get("_nf_stamina"), 10.0), "insufficient stamina blocks a fresh dash without charging")
	world.free()

extends SceneTree
## Focused graph diagnostics and scene preflight regressions. Run in an isolated project.

const Model = preload("res://addons/nodeforge/core/graph_model.gd")
const Templates = preload("res://addons/nodeforge/core/graph_templates.gd")
const Validator = preload("res://addons/nodeforge/core/graph_validator.gd")

var checked := 0
var failures := 0

func expect(value: bool, label: String) -> void:
	checked += 1
	if not value:
		failures += 1
		printerr("FAIL ", label)

func has_issue(issues: Array, word: String, severity := "") -> bool:
	return issues.any(func(i): return word in i.message and (severity == "" or i.severity == severity))

func _initialize() -> void:
	for template in Templates.list_templates():
		var graph = Templates.create_from_template(template.id, template.default_name, template.base_class)
		var issues := Validator.validate(graph)
		expect(issues.is_empty(), "%s → %s" % [template.id, issues])
	var graph := Model.create_default()
	var duplicate: Dictionary = graph.add_node("event/process", Vector2.ZERO)
	expect(has_issue(Validator.validate(graph), "_process", "error"), "duplicate lifecycle")
	graph.remove_node(duplicate.id)
	var torn := {"from_node": 999, "from_port": "out", "to_node": 1, "to_port": "in"}
	graph.connections.append(torn)
	var problem: Dictionary = Validator.validate(graph)[0]
	expect(problem.fix_kind == "remove_broken_link" and Validator.apply_fix(graph, problem), "repair torn link")
	expect(Validator.validate(graph).is_empty(), "repair leaves empty entries usable")
	graph.connections.append({"to_port": "in"})
	expect(has_issue(Validator.validate(graph), "конец", "error"), "partial serialized link")
	graph.connections.clear()
	graph.add_node("event/on_key_pressed", Vector2.ZERO)
	graph.add_node("event/on_key_pressed", Vector2.ZERO)
	expect(Validator.validate(graph).is_empty(), "key event handlers may be repeated")
	var fn_call: Dictionary = graph.add_node("fn/call_pure", Vector2.ZERO, {"func_name": "absent"})
	expect(has_issue(Validator.validate(graph), "absent"), "missing function")
	graph.remove_node(fn_call.id)
	var subgraph: Dictionary = graph.add_node("fn/subgraph", Vector2.ZERO, {"graph_path": "res://absent.nfg.json"})
	expect(has_issue(Validator.validate(graph), "absent.nfg.json", "error"), "missing subgraph")
	subgraph.props.graph_path = "res://graphs/smart_camera.nfg.json"
	expect(has_issue(Validator.validate(graph), "Define Function", "error"), "subgraph without entry")
	_test_trap()
	_test_paths_and_dynamic_targets()
	print("VALIDATION_8 checks=", checked, " failures=", failures)
	quit(1 if failures else 0)

func _test_trap() -> void:
	var graph := Templates.create_from_template("trigger_damage_zone", "Trap", "Area3D")
	var world := Node3D.new()
	world.name = "World"
	var area := Area3D.new()
	area.name = "Trap"
	world.add_child(area)
	area.monitoring = false
	var issues := Validator.validate_scene(graph, area, world)
	expect(issues.any(func(i): return i.fix_kind == "assign_player" and i.fix_data.group == "player"), "missing player is actionable")
	expect(has_issue(issues, "Monitoring"), "monitoring disabled")
	expect(has_issue(issues, "активной формы"), "missing trigger collider")
	area.monitoring = true
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	area.add_child(shape)
	var player := CharacterBody3D.new()
	player.name = "Hero"
	world.add_child(player)
	player.owner = world
	player.add_to_group("player", true)
	var body_shape := CollisionShape3D.new()
	body_shape.shape = CapsuleShape3D.new()
	body_shape.disabled = true
	player.add_child(body_shape)
	player.collision_layer = 4
	issues = Validator.validate_scene(graph, area, world)
	expect(not issues.any(func(i): return i.fix_kind == "assign_player"), "persistent group in detached edited scene")
	expect(has_issue(issues, "take_damage", "warning"), "named receiver is missing damage method")
	expect(has_issue(issues, "Collision Layer"), "asymmetric collision masks")
	expect(has_issue(issues, "цели «Hero» нет активной"), "disabled body shape")
	var script := GDScript.new()
	script.source_code = "extends CharacterBody3D\nfunc take_damage(_amount): pass\n"
	expect(script.reload() == OK, "receiver script parses")
	player.set_script(script)
	body_shape.disabled = false
	area.collision_mask = 4
	issues = Validator.validate_scene(graph, area, world)
	expect(issues.is_empty(), "configured trap → %s" % [issues])
	var packed := PackedScene.new()
	expect(packed.pack(world) == OK, "packed scene with persistent group")
	var instance := packed.instantiate()
	var saved_player := instance.get_node("Hero")
	expect(saved_player.is_in_group("player"), "membership survives packing")
	instance.free()
	expect(has_issue(Validator.validate_scene(graph, player, world), "Area3D", "error"), "wrong host class")
	world.free()

func _test_paths_and_dynamic_targets() -> void:
	var world := Node3D.new()
	var door_graph := Templates.create_from_template("interactive_door", "Door", "Node3D")
	var door: Dictionary = door_graph.add_node("game/register_sliding_door", Vector2.ZERO, {"target_group": "player"})
	expect(Validator.validate_scene(door_graph, world, world).any(func(i): return i.fix_kind == "assign_player"), "door needs a player")
	door_graph.base_class = "Node"
	expect(Validator.validate(door_graph).any(func(i): return i.node_id == door.id and i.fix_kind == "set_base_class"), "door requires a 3D host")
	var graph := Model.create_default()
	var source: Dictionary = graph.add_node("scene/get_node", Vector2.ZERO, {"path": "Absent"})
	var call_node: Dictionary = graph.add_node("scene/call_node_method", Vector2.ZERO, {"method": "test_hit"})
	graph.add_connection(source.id, "value", call_node.id, "target")
	expect(has_issue(Validator.validate_scene(graph, world, world), "Absent", "warning"), "unresolved NodePath")
	source.props.path = "."
	expect(has_issue(Validator.validate_scene(graph, world, world), "test_hit", "warning"), "method missing on resolved NodePath")
	var file_node: Dictionary = graph.add_node("res/load", Vector2.ZERO, {}, {"path": "res://absent.tres"})
	expect(has_issue(Validator.validate_scene(graph, world, world), "absent.tres"), "broken resource path")
	var dynamic_path: Dictionary = graph.add_node("str/concat", Vector2.ZERO)
	graph.add_connection(dynamic_path.id, "value", file_node.id, "path")
	expect(not has_issue(Validator.validate_scene(graph, world, world), "absent.tres"), "wired resource uses runtime path")
	var dynamic := Templates.create_from_template("explosive_barrel", "Barrel", "Node3D")
	var issues := Validator.validate_scene(dynamic, world, world)
	expect(has_issue(issues, "take_damage", "tip") and not has_issue(issues, "take_damage", "warning"), "overlap receiver exists only at runtime")
	world.free()

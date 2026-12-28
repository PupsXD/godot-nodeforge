@tool
extends RefCounted

const T = preload("res://addons/nodeforge/core/graph_types.gd")

# Uses the same input actions and keyboard fallback as Move: WASD.
const MOVEMENT_INPUT := """var move_input := Vector2.ZERO
if InputMap.has_action("move_left") and InputMap.has_action("move_right") and InputMap.has_action("move_forward") and InputMap.has_action("move_back"):
	move_input = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
else:
	move_input.x = float(Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT)) - float(Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT))
	move_input.y = float(Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN)) - float(Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP))"""

static func add(graph: RefCounted, id: String) -> void:
	match id:
		"dash":
			var pressed: Dictionary = graph.add_node("event/on_key_pressed", Vector2(30, 40), {"action": "dash"})
			var dash: Dictionary = graph.add_node("designer/dash", Vector2(340, 40), {}, {"cooldown": 0.65, "cost": 20.0})
			graph.add_connection(pressed.id, "out", dash.id, "in", true)
			_option(graph, dash, "distance", "dash_distance", 4.0, Vector2(30, 210))
		"stamina":
			var tick: Dictionary = graph.add_node("event/physics_process", Vector2(30, 40))
			var stamina: Dictionary = graph.add_node("designer/stamina", Vector2(340, 40), {}, {"drain": 18.0})
			graph.add_connection(tick.id, "out", stamina.id, "in", true)
			graph.add_connection(tick.id, "delta", stamina.id, "delta")
			_option(graph, stamina, "maximum", "stamina_max", 100.0, Vector2(30, 210))
			_option(graph, stamina, "regen", "stamina_regen", 12.0, Vector2(30, 365))
		"shooting":
			var pressed: Dictionary = graph.add_node("event/on_key_pressed", Vector2(30, 40), {"action": "fire"})
			var cooldown: Dictionary = graph.add_node("flow/cooldown", Vector2(340, 40))
			var ray: Dictionary = graph.add_node("phys/raycast_camera", Vector2(650, 40), {"exclude_self": true}, {"distance": 75.0})
			var hit: Dictionary = graph.add_node("scene/call_node_method", Vector2(960, 40), {"method": "take_damage"})
			graph.add_connection(pressed.id, "out", cooldown.id, "in", true)
			graph.add_connection(cooldown.id, "out", ray.id, "in", true)
			graph.add_connection(ray.id, "hit", hit.id, "in", true)
			graph.add_connection(ray.id, "hit_node", hit.id, "target")
			_option(graph, cooldown, "seconds", "shot_cooldown", 0.25, Vector2(30, 210))
			_option(graph, hit, "arg", "shot_damage", 20.0, Vector2(650, 290))

static func _option(graph: RefCounted, target: Dictionary, pin: String, name: String, value: float, pos: Vector2) -> void:
	graph.add_variable(name, T.FLOAT, value, true)
	var getter: Dictionary = graph.add_node("var/get", pos, {"var_name": name})
	graph.add_connection(getter.id, "value", target.id, pin)

static func emit(emitter: RefCounted, node: Dictionary, indent: String, out: Array[String]) -> void:
	match str(node.type):
		"designer/dash":
			_emit_dash(emitter, node, indent, out)
		"designer/stamina":
			_emit_stamina(emitter, node, indent, out)

static func _emit_dash(emitter: RefCounted, node: Dictionary, indent: String, out: Array[String]) -> void:
	var has_stamina := false
	for other in emitter._graph.nodes:
		if other.type == "designer/stamina":
			has_stamina = true
			break
	var next_dash := "_nf_next_dash_%d" % int(node.id)
	emitter._add_field(next_dash, "var %s: int = 0" % next_dash)
	var condition := "Time.get_ticks_msec() >= %s" % next_dash
	var remember_position := ""
	var spend := ""
	if has_stamina:
		emitter._add_field("_nf_stamina", "var _nf_stamina: float = -1.0")
		var cost: String = emitter._next_tmp("dash_cost")
		out.append("%svar %s := maxf(0.0, float(%s))" % [indent, cost, emitter._eval_input(node, "cost", T.FLOAT)])
		condition += " and _nf_stamina >= %s" % cost
		remember_position = "\n\tvar start := global_position"
		spend = "\n\tif global_position.distance_squared_to(start) > 0.000001:\n\t\t_nf_stamina -= " + cost
	var code := """if %s:
%s
	var camera := get_viewport().get_camera_3d()
	var forward := -camera.global_basis.z if camera else -global_basis.z
	forward.y = 0.0
	forward = forward.normalized() if forward.length_squared() > 0.0001 else Vector3.FORWARD
	var direction := Vector3(velocity.x, 0.0, velocity.z)
	if not move_input.is_zero_approx():
		direction = Vector3(-forward.z, 0.0, forward.x) * move_input.x - forward * move_input.y
	elif direction.is_zero_approx():
		direction = forward%s
	move_and_collide(direction.normalized() * maxf(0.0, float(%s)))
	%s = Time.get_ticks_msec() + ceili(maxf(0.0, float(%s)) * 1000.0)%s""" % [condition, MOVEMENT_INPUT.indent("\t"), remember_position, emitter._eval_input(node, "distance", T.FLOAT), next_dash, emitter._eval_input(node, "cooldown", T.FLOAT), spend]
	out.append(code.indent(indent))

static func _emit_stamina(emitter: RefCounted, node: Dictionary, indent: String, out: Array[String]) -> void:
	var maximum: String = emitter._eval_input(node, "maximum", T.FLOAT)
	var initial := "-1.0"
	var link: Dictionary = emitter._graph.get_input_connection(node.id, "maximum")
	if link.is_empty() or emitter._graph.find_node(link.from_node).get("type", "") == "var/get":
		initial = "maxf(0.0, float(%s))" % maximum
	emitter._add_field("_nf_stamina", "@onready var _nf_stamina: float = " + initial, true)
	emitter._add_field("_nf_can_sprint", "var _nf_can_sprint := true")
	var code := """if is_inside_tree():
%s
	var capacity := maxf(0.0, float(%s))
	var elapsed := maxf(0.0, float(%s))
	var held := Input.is_action_pressed("sprint") if InputMap.has_action("sprint") else Input.is_key_pressed(KEY_SHIFT)
	_nf_stamina = capacity if _nf_stamina < 0.0 else minf(_nf_stamina, capacity)
	if _nf_stamina <= 0.0:
		_nf_can_sprint = false
	if _nf_can_sprint and held and not move_input.is_zero_approx():
		_nf_stamina = maxf(0.0, _nf_stamina - maxf(0.0, float(%s)) * elapsed)
		_nf_can_sprint = _nf_stamina > 0.0
	else:
		_nf_stamina = minf(capacity, _nf_stamina + maxf(0.0, float(%s)) * elapsed)
		if capacity > 0.0 and _nf_stamina >= capacity * 0.25:
			_nf_can_sprint = true""" % [MOVEMENT_INPUT.indent("\t"), maximum, emitter._eval_input(node, "delta", T.FLOAT), emitter._eval_input(node, "drain", T.FLOAT), emitter._eval_input(node, "regen", T.FLOAT)]
	out.append(code.indent(indent))

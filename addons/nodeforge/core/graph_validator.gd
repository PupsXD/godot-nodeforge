@tool
extends RefCounted
## Live graph validation and optional repairs.
## Catches beginner mistakes BEFORE pressing Play (wrong base class, unconnected blocks,
## missing variable names, unwired Delta Time) and provides 1-click Auto-Fix suggestions!

const T = preload("res://addons/nodeforge/core/graph_types.gd")
const Registry = preload("res://addons/nodeforge/core/node_registry.gd")

const SceneChecks = preload("res://addons/nodeforge/core/scene_validator.gd")

const LIFECYCLE := {
	"event/ready": "_ready", "event/process": "_process",
	"event/physics_process": "_physics_process", "event/on_tree_exiting": "_exit_tree",
}

static func _issue(severity: String, id: int, message: String, fix: String = "", data: Dictionary = {}) -> Dictionary:
	return {"severity": severity, "node_id": id, "message": message, "fix_kind": fix, "fix_data": data}

static func validate_scene(graph: RefCounted, host: Node, scene_root: Node) -> Array:
	return SceneChecks.validate(graph, host, scene_root)

static func _entry_name(node: Dictionary) -> String:
	var kind := str(node.get("type", ""))
	if kind in ["fn/define", "event/function"]:
		var fallback := "calc_damage" if kind == "fn/define" else "custom_fn"
		return T.sanitize_ident(str(node.get("props", {}).get("func_name", fallback)), fallback)
	return str(LIFECYCLE.get(kind, ""))

static func _pin_type(pins: Array, port: String) -> String:
	for pin in pins:
		if pin.name == port:
			return str(pin.type)
	return ""

## Returns Array of Dictionaries:
## { "severity": "error"|"warning"|"tip", "node_id": int, "message": String, "fix_kind": String, "fix_data": Dictionary }
static func validate(graph: RefCounted) -> Array:
	var issues: Array = []
	if graph == null:
		return issues

	var base_cls: String = str(graph.base_class)
	var has_event := false
	var incoming_exec := {}
	var incoming_data := {}
	var outgoing_exec := {}
	var entries := {}
	var defs := {}
	for node in graph.nodes:
		if not node is Dictionary or not node.has("id"):
			return [_issue("error", -1, "Повреждена запись блока. Восстановите граф из сохранённой копии.")]
		var id := int(node.id)
		if defs.has(id):
			return [_issue("error", id, "Два блока имеют один номер #%d. Восстановите граф из сохранённой копии." % id)]
		defs[id] = Registry.get_def(str(node.get("type", "")), base_cls)
		var entry := _entry_name(node)
		if not entry.is_empty():
			if entries.has(entry):
				issues.append(_issue("error", id, "Блоки #%d и #%d объявляют %s дважды. Перенесите действия в одну цепочку (Sequence) и удалите лишнее событие или переименуйте пользовательскую функцию." % [entries[entry], id, entry]))
			else:
				entries[entry] = id

	for c in graph.connections:
		if not c is Dictionary or not c.has_all(["from_node", "from_port", "to_node", "to_port"]):
			issues.append(_issue("error", -1, "У связи отсутствует конец. Удалите повреждённую связь и соедините блоки заново.", "remove_broken_link", {"link": c}))
			continue
		var src := int(c.from_node)
		var dst := int(c.to_node)
		var op := str(c.from_port)
		var ip := str(c.to_port)
		var source_type := _pin_type(defs.get(src, {}).get("outputs", []), op)
		var target_type := _pin_type(defs.get(dst, {}).get("inputs", []), ip)
		if src == dst or source_type.is_empty() or target_type.is_empty() or not T.are_types_compatible(source_type, target_type):
			issues.append(_issue("error", dst if defs.has(dst) else src, "Связь #%d.%s → #%d.%s повреждена. Проверьте блоки и соедините совместимые порты." % [src, op, dst, ip], "remove_broken_link", {"link": c.duplicate()}))
			continue
		if source_type == T.EXEC:
			var origin := "%d:%s" % [src, op]
			if outgoing_exec.has(origin):
				issues.append(_issue("error", src, "Из одного выхода идут две команды. Соедините их через Sequence."))
			outgoing_exec[origin] = true
			incoming_exec[dst] = true
		else:
			var target := "%d:%s" % [dst, ip]
			if incoming_data.has(target):
				issues.append(_issue("error", dst, "Порт %s получает два значения. Оставьте одну входящую связь." % ip))
			incoming_data[target] = true

	for n in graph.nodes:
		var nid := int(n.get("id", 0))
		var ntype := str(n.get("type", ""))
		var def: Dictionary = defs[nid]
		var title := str(def.get("title", ntype))

		if def.is_empty():
			issues.append(_issue("error", nid, "Тип блока «%s» неизвестен. Выберите доступный блок из палитры." % ntype))
		if str(def.get("kind", "")) == "event":
			has_event = true

		# 1. Check required base class compatibility
		if ntype == "designer/visitor" and base_cls not in ["Area2D","Area3D"]:
			issues.append(_issue("error",nid,"Для взаимодействия выберите Area2D или Area3D."))
		var req_cls := _required_base_class(ntype)
		if not req_cls.is_empty() and not _is_class_compatible(base_cls, req_cls):
			issues.append({
				"severity": "error",
				"node_id": nid,
				"message": "'%s' requires Node Type '%s' (currently '%s')." % [title, req_cls, base_cls],
				"fix_kind": "set_base_class",
				"fix_data": {"base_class": req_cls},
			})

		# 2. Check exec nodes that have nothing wired into their ▶ input
		if str(def.get("kind", "")) in ["exec", "dynamic_call"]:
			var has_exec_in := false
			for ip in def.get("inputs", []):
				if str(ip.type) == T.EXEC:
					has_exec_in = true
					break
			if has_exec_in and not incoming_exec.has(nid):
				issues.append({
					"severity": "warning",
					"node_id": nid,
					"message": "'%s' is not connected to any Event (▶) — it won't run until wired." % title,
					"fix_kind": "",
					"fix_data": {},
				})

		# 3. Check missing variable selection on Get/Set Variable
		if ntype == "var/get" or ntype == "var/set":
			var vname := str(n.get("props", {}).get("var_name", ""))
			if vname.is_empty() or graph.find_variable(vname).is_empty():
				issues.append({
					"severity": "error",
					"node_id": nid,
					"message": "'%s' has no valid variable selected." % title,
					"fix_kind": "",
					"fix_data": {},
				})

		# 3b. Check SubGraph external path & local function calls
		if ntype == "fn/subgraph":
			var problem := SceneChecks.subgraph_problem(n.get("props", {}), str(graph.source_path))
			if not problem.is_empty():
				issues.append(_issue("error", nid, problem))
		elif ntype in ["fn/call", "fn/call_pure"]:
			var fnm := T.sanitize_ident(str(n.get("props", {}).get("func_name", "calc_damage")), "calc_damage")
			if not entries.has(fnm) and not (ClassDB.class_exists(base_cls) and ClassDB.class_has_method(base_cls, fnm)):
				issues.append(_issue("warning", nid, "В графе нет функции «%s». Выберите существующую функцию или добавьте Define Function с этим именем." % fnm))
		elif ntype in ["scene/call_node_method", "scene/is_in_group"] and not incoming_data.has("%d:target" % nid):
			issues.append(_issue("warning", nid, "Блоку «%s» нужен объект. Соедините вход Target с объектом из события или блока Get Child / Node." % title))

		# 4. Check Delta Time left unwired on connected frame/physics Smart Blocks
		if incoming_exec.has(nid):
			for ip in def.get("inputs", []):
				if str(ip.name) == "delta":
					if not incoming_data.has("%d:delta" % nid):
						var evt_id := _find_upstream_delta_event(graph, nid, 0)
						issues.append({
							"severity": "tip",
							"node_id": nid,
							"message": "'%s' uses fixed 0.016s — wire 'Delta Time' for smooth framerate-independent motion." % title,
							"fix_kind": "wire_delta" if evt_id > 0 else "",
							"fix_data": {"from_event_id": evt_id, "to_node_id": nid},
						})
					break

	issues.append_array(SceneChecks.resource_defaults(graph))

	var is_res_graph := (base_cls == "Resource" or (ClassDB.class_exists(base_cls) and ClassDB.is_parent_class(base_cls, "Resource")))
	if not has_event and not graph.nodes.is_empty() and not is_res_graph:
		issues.append({
			"severity": "warning",
			"node_id": -1,
			"message": "Graph has no Event block (e.g. 'When Game Starts' or 'Every Frame') — nothing will trigger.",
			"fix_kind": "add_process_event",
			"fix_data": {},
		})

	return issues

static func apply_fix(graph: RefCounted, issue: Dictionary) -> bool:
	if graph == null:
		return false
	var kind := str(issue.get("fix_kind", ""))
	var data: Dictionary = issue.get("fix_data", {})
	match kind:
		"remove_broken_link":
			var index: int = graph.connections.find(data.get("link"))
			if index >= 0:
				graph.connections.remove_at(index)
				return true
		"set_base_class":
			var target_cls := str(data.get("base_class", ""))
			if not target_cls.is_empty():
				graph.base_class = target_cls
				return true
		"wire_delta":
			var from_id := int(data.get("from_event_id", -1))
			var to_id := int(data.get("to_node_id", -1))
			if from_id > 0 and to_id > 0:
				graph.add_connection(from_id, "delta", to_id, "delta", false)
				return true
		"add_process_event":
			graph.add_node("event/process", Vector2(60, 80))
			return true
	return false

static func _required_base_class(ntype: String) -> String:
	match ntype:
		"designer/pause": return "Control"
		"designer/dash", "designer/stamina", "move/wasd_character", "ai/nav_chase", "ai/nav_patrol", "body3d/get_velocity", "body3d/set_velocity", "body3d/is_on_floor", "body3d/move_and_slide":
			return "CharacterBody3D"
		"move/topdown_2d_wasd", "move/platformer_2d", "body2d/get_velocity", "body2d/set_velocity", "body2d/is_on_floor", "body2d/move_and_slide":
			return "CharacterBody2D"
		"cam/camera2d_follow":
			return "Camera2D"
		"cam/third_person_orbit", "cam/smooth_follow", "cam/first_person_look", "cam/make_current", "cam/fov_kick":
			return "Camera3D"
		"rigid3d/apply_impulse", "rigid3d/apply_force":
			return "RigidBody3D"
		"light3d/set_color", "light3d/set_energy":
			return "Light3D"
		"node2d/get_position", "node2d/set_position", "node2d/rotate", "node2d/look_at_mouse", "phys2d/raycast":
			return "Node2D"
		"game/register_sliding_door", "game/toggle_nearest_door", "cam/look_at_target", "move/float_bob", "game/pickup_when_near", "node3d/get_position", "node3d/set_position", "node3d/get_global_position", "node3d/get_rotation_y", "node3d/set_rotation_y", "node3d/rotate_y", "node3d/rotate_x", "node3d/translate":
			return "Node3D"
	return ""

static func _is_class_compatible(actual_cls: String, required_cls: String) -> bool:
	if actual_cls == required_cls:
		return true
	if not ClassDB.class_exists(actual_cls):
		return true # Custom user class_name parent
	if ClassDB.class_exists(required_cls):
		return ClassDB.is_parent_class(actual_cls, required_cls)
	return false

static func _find_upstream_delta_event(graph: RefCounted, node_id: int, _depth: int = 0) -> int:
	# A Delta wire is safe only when every incoming execution path originates at the same event.
	var upstream := {}
	for c in graph.connections:
		if not c is Dictionary or not c.has_all(["from_node", "to_node", "from_port"]):
			continue
		var source: Dictionary = graph.find_node(int(c.from_node))
		if source.is_empty():
			continue
		var def := Registry.get_def(str(source.get("type", "")), str(graph.base_class))
		if _pin_type(def.get("outputs", []), str(c.from_port)) != T.EXEC:
			continue
		var to := int(c.to_node)
		if not upstream.has(to):
			upstream[to] = []
		upstream[to].append(int(c.from_node))
	var pending: Array[int] = [node_id]
	var seen := {}
	var event_id := -1
	while not pending.is_empty():
		var id: int = pending.pop_back()
		if seen.has(id):
			continue
		seen[id] = true
		var entry: Dictionary = graph.find_node(id)
		if entry.get("type") in ["event/process", "event/physics_process"]:
			if event_id != -1 and event_id != id:
				return -1
			event_id = id
		elif not upstream.has(id):
			return -1
		else:
			pending.append_array(upstream[id])
	return event_id

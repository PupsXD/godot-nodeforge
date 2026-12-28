@tool
extends RefCounted
## Live Graph Validator & Auto-Fixer for NodeForge v2.1.
## Catches beginner mistakes BEFORE pressing Play (wrong base class, unconnected blocks,
## missing variable names, unwired Delta Time) and provides 1-click Auto-Fix suggestions!

const T = preload("res://addons/nodeforge/core/graph_types.gd")
const Registry = preload("res://addons/nodeforge/core/node_registry.gd")

## Returns Array of Dictionaries:
## { "severity": "error"|"warning"|"tip", "node_id": int, "message": String, "fix_kind": String, "fix_data": Dictionary }
static func validate(graph: RefCounted) -> Array:
	var issues: Array = []
	if graph == null:
		return issues

	var base_cls: String = str(graph.base_class)
	var has_event := false
	var incoming_exec: Dictionary = {} # node_id -> true
	for c in graph.connections:
		var fn: Dictionary = graph.find_node(int(c.from_node))
		if fn.is_empty():
			continue
		var fdef := Registry.get_def(str(fn.get("type", "")), base_cls)
		for op in fdef.get("outputs", []):
			if str(op.name) == str(c.from_port) and str(op.type) == T.EXEC:
				incoming_exec[int(c.to_node)] = true
				break

	for n in graph.nodes:
		var nid := int(n.get("id", 0))
		var ntype := str(n.get("type", ""))
		var def := Registry.get_def(ntype, base_cls)
		var title := str(def.get("title", ntype))

		if ntype.begins_with("event/") or ntype == "fn/define":
			has_event = true

		# 1. Check required base class compatibility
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
			var sgp := str(n.get("props", {}).get("graph_path", "")).strip_edges()
			if sgp.is_empty() or not FileAccess.file_exists(sgp):
				issues.append({
					"severity": "warning",
					"node_id": nid,
					"message": "'SubGraph' points to missing file '%s'." % sgp,
					"fix_kind": "",
					"fix_data": {},
				})
		elif ntype == "fn/call" or ntype == "fn/call_pure":
			var fnm := str(n.get("props", {}).get("func_name", "")).strip_edges()
			var found_fn := false
			for on in graph.nodes:
				var ot := str(on.get("type", ""))
				if (ot == "fn/define" or ot == "event/function") and str(on.get("props", {}).get("func_name", "")).strip_edges() == fnm:
					found_fn = true
					break
			if not fnm.is_empty() and not found_fn:
				issues.append({
					"severity": "warning",
					"node_id": nid,
					"message": "'%s' references undefined function '%s' — add a 'Define Function' block." % [title, fnm],
					"fix_kind": "",
					"fix_data": {},
				})

		# 4. Check Delta Time left unwired on connected frame/physics Smart Blocks
		if incoming_exec.has(nid):
			for ip in def.get("inputs", []):
				if str(ip.name) == "delta":
					if graph.get_input_connection(nid, "delta").is_empty():
						var evt_id := _find_upstream_delta_event(graph, nid, 0)
						issues.append({
							"severity": "tip",
							"node_id": nid,
							"message": "'%s' uses fixed 0.016s — wire 'Delta Time' for smooth framerate-independent motion." % title,
							"fix_kind": "wire_delta" if evt_id > 0 else "",
							"fix_data": {"from_event_id": evt_id, "to_node_id": nid},
						})
					break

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
		"move/wasd_character", "ai/nav_chase", "ai/nav_patrol", "body3d/get_velocity", "body3d/set_velocity", "body3d/is_on_floor", "body3d/move_and_slide":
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
		"cam/look_at_target", "move/float_bob", "game/pickup_when_near", "node3d/get_position", "node3d/set_position", "node3d/get_global_position", "node3d/get_rotation_y", "node3d/set_rotation_y", "node3d/rotate_y", "node3d/rotate_x", "node3d/translate":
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

static func _find_upstream_delta_event(graph: RefCounted, node_id: int, depth: int) -> int:
	if depth > 24:
		return -1
	for c in graph.connections:
		if int(c.to_node) == node_id:
			var fn: Dictionary = graph.find_node(int(c.from_node))
			if fn.is_empty():
				continue
			var ft := str(fn.get("type", ""))
			if ft == "event/process" or ft == "event/physics_process":
				return int(fn.id)
			var up := _find_upstream_delta_event(graph, int(fn.id), depth + 1)
			if up > 0:
				return up
	return -1

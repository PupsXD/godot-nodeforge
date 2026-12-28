@tool
extends RefCounted
## Versioned data model & JSON serializer for NodeForge visual graphs (*.nfg.json).
## Independent of Godot internal binary formats -> never breaks across Godot upgrades.

const FORMAT_VERSION := 3
const SafeFiles = preload("res://addons/nodeforge/core/safe_files.gd")
const Types = preload("res://addons/nodeforge/core/graph_types.gd")

var format_version: int = FORMAT_VERSION
var graph_name: String = "NewGraph"
var class_name_str: String = "" # Optional global class_name / [GlobalClass]
var base_class: String = "Node3D"
var target_language: String = "gdscript" # gdscript | csharp | cpp
var output_path: String = "res://scripts/new_graph.gd"
var source_path: String = ""
var designer: Dictionary = {}
var next_id: int = 1
var debug_trace: bool = false # Live Visual Debugger trace emission (guarded by OS.is_debug_build())

## Array of { "id": int, "name": String, "type": String, "default": Variant, "exported": bool, "subtype": String }
var variables: Array = []

## Array of { "id": int, "name": String, "a_type": String, "b_type": String, "c_type": String, "return_type": String }
var functions: Array = []

## Array of int node IDs with active debugger breakpoints
var breakpoints: Array = []

## Array of { "id": int, "type": String, "pos": [float, float], "props": Dictionary, "inputs": Dictionary }
var nodes: Array = []

## Array of { "from_node": int, "from_port": String, "to_node": int, "to_port": String }
var connections: Array = []

## Array of { "id": int, "title": String, "pos": [float, float], "size": [float, float], "color": [r, g, b, a] }
var groups: Array = []

static func create_default(name_str: String = "NewGraph", p_base_class: String = "Node3D", p_source_path: String = "") -> RefCounted:
	var script_ref = load("res://addons/nodeforge/core/graph_model.gd")
	var g = script_ref.new()
	g.graph_name = Types.to_pascal_case(name_str)
	g.base_class = p_base_class
	g.target_language = "gdscript"
	g.source_path = p_source_path
	var snake := Types.sanitize_ident(name_str.to_snake_case(), "new_graph")
	g.output_path = "res://scripts/%s.gd" % snake
	g.add_node("event/ready", Vector2(80, 100))
	g.add_node("event/process", Vector2(80, 280))
	return g

func alloc_id() -> int:
	var id := next_id
	next_id += 1
	return id

func add_variable(var_name: String, var_type: String, default_val: Variant = null, exported: bool = true, subtype: String = "") -> Dictionary:
	var clean_name := Types.sanitize_ident(var_name, "var_%d" % next_id)
	var v := {
		"id": alloc_id(),
		"name": clean_name,
		"type": var_type,
		"default": default_val if default_val != null else Types.default_value(var_type),
		"exported": exported,
		"subtype": subtype,
	}
	variables.append(v)
	return v

func find_variable(var_name: String) -> Dictionary:
	for v in variables:
		if str(v.get("name", "")) == var_name:
			return v
	return {}

func remove_variable(var_name: String) -> void:
	for i in range(variables.size() - 1, -1, -1):
		if str(variables[i].get("name", "")) == var_name:
			variables.remove_at(i)

func rename_variable(old_name: String, new_name: String) -> Dictionary:
	var clean := Types.sanitize_ident(new_name, "")
	if clean.is_empty() or clean == old_name:
		return {"ok": false, "error": "Invalid or unchanged variable name"}
	if not find_variable(clean).is_empty():
		return {"ok": false, "error": "Variable '%s' already exists" % clean}
	var target: Dictionary = find_variable(old_name)
	if target.is_empty():
		return {"ok": false, "error": "Variable '%s' not found" % old_name}
	target["name"] = clean
	var updated := 0
	for n in nodes:
		var pr: Dictionary = n.get("props", {})
		if pr.has("var_name") and str(pr.get("var_name", "")) == old_name:
			pr["var_name"] = clean
			updated += 1
	return {"ok": true, "old_name": old_name, "new_name": clean, "updated_nodes": updated}

func add_function(fn_name: String, return_type: String = Types.FLOAT, a_type: String = Types.FLOAT, b_type: String = Types.FLOAT, c_type: String = Types.VARIANT) -> Dictionary:
	var clean_name := Types.sanitize_ident(fn_name, "fn_%d" % next_id)
	var existing: Dictionary = find_function(clean_name)
	if not existing.is_empty():
		return existing
	var f := {
		"id": alloc_id(),
		"name": clean_name,
		"return_type": return_type,
		"a_type": a_type,
		"b_type": b_type,
		"c_type": c_type,
	}
	functions.append(f)
	return f

func find_function(fn_name: String) -> Dictionary:
	for f in functions:
		if str(f.get("name", "")) == fn_name:
			return f
	return {}

func remove_function(fn_name: String) -> void:
	for i in range(functions.size() - 1, -1, -1):
		if str(functions[i].get("name", "")) == fn_name:
			functions.remove_at(i)

func rename_function(old_name: String, new_name: String) -> Dictionary:
	var clean := Types.sanitize_ident(new_name, "")
	if clean.is_empty() or clean == old_name:
		return {"ok": false, "error": "Invalid or unchanged function name"}
	if not find_function(clean).is_empty():
		return {"ok": false, "error": "Function '%s' already exists" % clean}
	var target: Dictionary = find_function(old_name)
	if not target.is_empty():
		target["name"] = clean
	var updated := 0
	for n in nodes:
		var pr: Dictionary = n.get("props", {})
		if pr.has("func_name") and str(pr.get("func_name", "")) == old_name:
			pr["func_name"] = clean
			updated += 1
	if target.is_empty() and updated == 0:
		return {"ok": false, "error": "Function '%s' not found" % old_name}
	return {"ok": true, "old_name": old_name, "new_name": clean, "updated_nodes": updated}

func toggle_breakpoint(node_id: int) -> bool:
	var idx := breakpoints.find(node_id)
	if idx >= 0:
		breakpoints.remove_at(idx)
		return false
	breakpoints.append(node_id)
	return true

func has_breakpoint(node_id: int) -> bool:
	return breakpoints.has(node_id)

func serialize_subset(node_ids: Array) -> Dictionary:
	var id_set := {}
	for x in node_ids:
		id_set[int(x)] = true
	var sub_nodes: Array = []
	var min_x := 1e9; var min_y := 1e9
	for n in nodes:
		if id_set.has(int(n.id)):
			sub_nodes.append(n.duplicate(true))
			var p = n.get("pos", [0.0, 0.0])
			min_x = minf(min_x, float(p[0]))
			min_y = minf(min_y, float(p[1]))
	if sub_nodes.is_empty():
		return {}
	for sn in sub_nodes:
		var p = sn.get("pos", [0.0, 0.0])
		sn["pos"] = [float(p[0]) - min_x, float(p[1]) - min_y]
	var sub_conns: Array = []
	for c in connections:
		if id_set.has(int(c.from_node)) and id_set.has(int(c.to_node)):
			sub_conns.append(c.duplicate(true))
	return {"nf_clip": 1, "nodes": sub_nodes, "connections": sub_conns}

func paste_subset(clip: Dictionary, anchor_pos: Vector2) -> Array[int]:
	var created_ids: Array[int] = []
	if int(clip.get("nf_clip", 0)) != 1:
		return created_ids
	var id_map: Dictionary = {}
	for sn in clip.get("nodes", []):
		if not (sn is Dictionary): continue
		var old_id := int(sn.get("id", 0))
		var p = sn.get("pos", [0.0, 0.0])
		var pos := anchor_pos + Vector2(float(p[0]), float(p[1]))
		var nd: Dictionary = add_node(str(sn.get("type", "")), pos, sn.get("props", {}), sn.get("inputs", {}))
		id_map[old_id] = int(nd.id)
		created_ids.append(int(nd.id))
	for sc in clip.get("connections", []):
		if not (sc is Dictionary): continue
		var fn := int(id_map.get(int(sc.get("from_node", 0)), 0))
		var tn := int(id_map.get(int(sc.get("to_node", 0)), 0))
		if fn > 0 and tn > 0:
			add_connection(fn, str(sc.get("from_port", "out")), tn, str(sc.get("to_port", "in")), false)
	return created_ids

static func _estimate_node_height(n: Dictionary) -> float:
	var nt := str(n.get("type", ""))
	match nt:
		"ai/state_machine": return 540.0
		"ai/can_see_target": return 380.0
		"ai/move_to_point": return 340.0
		"ai/strafe_keep_dist": return 340.0
		"ai/wander": return 310.0
		"ai/find_nearest": return 260.0
		"ai/turn_toward": return 260.0
		"ai/weighted_random": return 260.0
		"ai/set_state": return 225.0
		"fn/define": return 330.0
		"fn/subgraph": return 250.0
	var props_sz := (n.get("props", {}) as Dictionary).size() if n.get("props") is Dictionary else 0
	var inputs_sz := (n.get("inputs", {}) as Dictionary).size() if n.get("inputs") is Dictionary else 0
	return maxf(145.0, 96.0 + float(props_sz) * 34.0 + float(inputs_sz) * 24.0)

func auto_layout(col_gap: float = 340.0, row_gap: float = 48.0) -> void:
	if nodes.is_empty():
		return
	var node_by_id: Dictionary = {}
	var adj: Dictionary = {}
	var undir: Dictionary = {}
	for n in nodes:
		var nid := int(n.id)
		node_by_id[nid] = n
		adj[nid] = []
		undir[nid] = []
	for c in connections:
		var u := int(c.from_node)
		var v := int(c.to_node)
		if adj.has(u) and adj.has(v) and u != v:
			if not (adj[u] as Array).has(v):
				(adj[u] as Array).append(v)
			if not (undir[u] as Array).has(v):
				(undir[u] as Array).append(v)
			if not (undir[v] as Array).has(u):
				(undir[v] as Array).append(u)

	# Capture which nodes belonged to each Comment Group before moving anything
	var grp_members: Dictionary = {}
	for grp in groups:
		var gp = grp.get("pos", [0.0, 0.0])
		var gs = grp.get("size", [400.0, 200.0])
		var rect := Rect2(float(gp[0]) - 24.0, float(gp[1]) - 24.0, float(gs[0]) + 48.0, float(gs[1]) + 48.0)
		var mems: Array[int] = []
		for n in nodes:
			var np = n.get("pos", [0.0, 0.0])
			if rect.has_point(Vector2(float(np[0]) + 40.0, float(np[1]) + 30.0)):
				mems.append(int(n.id))
		grp_members[int(grp.id)] = mems

	# Split into connected components (swimlanes) so independent events/functions never collide
	var visited := {}
	var comps: Array = []
	for n in nodes:
		var start_id := int(n.id)
		if visited.has(start_id):
			continue
		var comp_ids: Array[int] = []
		var bfs: Array[int] = [start_id]
		visited[start_id] = true
		var bi := 0
		var min_y := 1e9
		while bi < bfs.size():
			var cur := bfs[bi]; bi += 1
			comp_ids.append(cur)
			min_y = minf(min_y, float(node_by_id[cur].get("pos", [0, 0])[1]))
			for nb in undir[cur]:
				if not visited.has(nb):
					visited[nb] = true
					bfs.append(int(nb))
		comps.append({"ids": comp_ids, "min_y": min_y})
	comps.sort_custom(func(a, b): return float(a.min_y) < float(b.min_y))

	var lane_top := 80.0
	var gap_y := maxf(36.0, minf(row_gap, 80.0))
	for comp in comps:
		var cids: Array[int] = comp.ids
		var in_deg: Dictionary = {}
		for cid in cids:
			in_deg[cid] = 0
		for cid in cids:
			for v in adj[cid]:
				if in_deg.has(v):
					in_deg[v] = int(in_deg[v]) + 1

		# Kahn longest-path layering (cycle-safe!)
		var layer: Dictionary = {}
		var queue: Array[int] = []
		for cid in cids:
			if int(in_deg[cid]) == 0:
				layer[cid] = 0
				queue.append(cid)
		var qi := 0
		while qi < queue.size():
			var u := queue[qi]; qi += 1
			for v in adj[u]:
				if not in_deg.has(v):
					continue
				layer[v] = maxi(int(layer.get(v, 0)), int(layer.get(u, 0)) + 1)
				in_deg[v] = int(in_deg[v]) - 1
				if int(in_deg[v]) == 0:
					queue.append(int(v))
		for cid in cids:
			if not layer.has(cid):
				layer[cid] = 0

		var cols: Dictionary = {}
		var max_col := 0
		for cid in cids:
			var col := int(layer[cid])
			max_col = maxi(max_col, col)
			if not cols.has(col):
				cols[col] = []
			(cols[col] as Array).append(node_by_id[cid])

		var lane_bottom := lane_top + 160.0
		for col in range(max_col + 1):
			if not cols.has(col):
				continue
			var arr: Array = cols[col]
			arr.sort_custom(func(a, b): return float(a.get("pos", [0, 0])[1]) < float(b.get("pos", [0, 0])[1]))
			var cur_y := lane_top
			for nd in arr:
				nd["pos"] = [snappedf(60.0 + float(col) * col_gap, 1.0), snappedf(cur_y, 1.0)]
				var est_h := _estimate_node_height(nd)
				cur_y += est_h + gap_y
				lane_bottom = maxf(lane_bottom, cur_y - gap_y)
		lane_top = lane_bottom + 115.0

	# Refit Comment Group frames tightly around their moved member nodes!
	for grp in groups:
		var mems: Array = grp_members.get(int(grp.id), [])
		if mems.is_empty():
			continue
		var bx0 := 1e9; var by0 := 1e9; var bx1 := -1e9; var by1 := -1e9
		for mid in mems:
			if not node_by_id.has(mid):
				continue
			var nd: Dictionary = node_by_id[mid]
			var np = nd.get("pos", [0.0, 0.0])
			var nx := float(np[0]); var ny := float(np[1])
			bx0 = minf(bx0, nx)
			by0 = minf(by0, ny)
			bx1 = maxf(bx1, nx + 275.0)
			by1 = maxf(by1, ny + _estimate_node_height(nd))
		if bx0 < 1e8:
			grp["pos"] = [snappedf(bx0 - 28.0, 1.0), snappedf(by0 - 52.0, 1.0)]
			grp["size"] = [snappedf((bx1 - bx0) + 64.0, 1.0), snappedf((by1 - by0) + 84.0, 1.0)]

func add_node(node_type: String, pos: Vector2, props: Dictionary = {}, inputs: Dictionary = {}) -> Dictionary:
	var n := {
		"id": alloc_id(),
		"type": node_type,
		"pos": [snappedf(pos.x, 1.0), snappedf(pos.y, 1.0)],
		"props": props.duplicate(true),
		"inputs": inputs.duplicate(true),
	}
	nodes.append(n)
	return n

func find_node(node_id: int) -> Dictionary:
	for n in nodes:
		if int(n.get("id", -1)) == node_id:
			return n
	return {}

func remove_node(node_id: int) -> void:
	for i in range(nodes.size() - 1, -1, -1):
		if int(nodes[i].get("id", -1)) == node_id:
			nodes.remove_at(i)
	for i in range(connections.size() - 1, -1, -1):
		var c: Dictionary = connections[i]
		if int(c.get("from_node", -1)) == node_id or int(c.get("to_node", -1)) == node_id:
			connections.remove_at(i)
	var bidx := breakpoints.find(node_id)
	if bidx >= 0:
		breakpoints.remove_at(bidx)

func add_group(title: String, pos: Vector2, sz: Vector2 = Vector2(560, 280), col: Color = Color(0.18, 0.34, 0.56, 0.45)) -> Dictionary:
	var grp := {
		"id": alloc_id(),
		"title": title,
		"pos": [snappedf(pos.x, 1.0), snappedf(pos.y, 1.0)],
		"size": [snappedf(sz.x, 1.0), snappedf(sz.y, 1.0)],
		"color": [col.r, col.g, col.b, col.a],
	}
	groups.append(grp)
	return grp

func find_group(group_id: int) -> Dictionary:
	for grp in groups:
		if int(grp.get("id", -1)) == group_id:
			return grp
	return {}

func remove_group(group_id: int) -> void:
	for i in range(groups.size() - 1, -1, -1):
		if int(groups[i].get("id", -1)) == group_id:
			groups.remove_at(i)

func add_connection(from_node: int, from_port: String, to_node: int, to_port: String, is_exec: bool = false) -> void:
	if from_node == to_node:
		return
	for c in connections:
		if int(c.from_node) == from_node and str(c.from_port) == from_port and int(c.to_node) == to_node and str(c.to_port) == to_port:
			return
	if is_exec:
		for i in range(connections.size() - 1, -1, -1):
			var c: Dictionary = connections[i]
			if int(c.from_node) == from_node and str(c.from_port) == from_port:
				connections.remove_at(i)
	else:
		for i in range(connections.size() - 1, -1, -1):
			var c: Dictionary = connections[i]
			if int(c.to_node) == to_node and str(c.to_port) == to_port:
				connections.remove_at(i)
	connections.append({
		"from_node": from_node,
		"from_port": from_port,
		"to_node": to_node,
		"to_port": to_port,
	})

func remove_connection(from_node: int, from_port: String, to_node: int, to_port: String) -> void:
	for i in range(connections.size() - 1, -1, -1):
		var c: Dictionary = connections[i]
		if int(c.from_node) == from_node and str(c.from_port) == from_port and int(c.to_node) == to_node and str(c.to_port) == to_port:
			connections.remove_at(i)

func get_input_connection(node_id: int, port_name: String) -> Dictionary:
	for c in connections:
		if int(c.to_node) == node_id and str(c.to_port) == port_name:
			return c
	return {}

func get_exec_target(node_id: int, port_name: String) -> Dictionary:
	for c in connections:
		if int(c.from_node) == node_id and str(c.from_port) == port_name:
			return c
	return {}

func sync_output_extension() -> void:
	var ext := ".gd"
	match target_language:
		"csharp": ext = ".cs"
		"cpp": ext = ".cpp"
	var base := output_path.get_basename()
	if base.is_empty():
		base = "res://scripts/" + Types.sanitize_ident(graph_name.to_snake_case(), "graph_script")
	output_path = base + ext

func to_dict() -> Dictionary:
	return {
		"format_version": format_version,
		"graph_name": graph_name,
		"class_name": class_name_str,
		"base_class": base_class,
		"target_language": target_language,
		"output_path": output_path,
		"next_id": next_id,
		"debug_trace": debug_trace,
		"designer": designer,
		"variables": variables,
		"functions": functions,
		"breakpoints": breakpoints,
		"nodes": nodes,
		"connections": connections,
		"groups": groups,
	}.duplicate(true)

func apply_dict(data: Dictionary) -> void:
	if not data_error(data).is_empty():
		return
	var copy := data.duplicate(true)
	format_version = FORMAT_VERSION
	graph_name = str(copy.get("graph_name", graph_name))
	class_name_str = str(copy.get("class_name", ""))
	base_class = str(copy.get("base_class", base_class))
	target_language = str(copy.get("target_language", target_language))
	output_path = str(copy.get("output_path", output_path))
	next_id = int(copy.get("next_id", 1))
	debug_trace = bool(copy.get("debug_trace", false))
	designer = copy.get("designer", {})
	variables = copy.get("variables", [])
	functions = copy.get("functions", [])
	breakpoints = []
	for bp in copy.get("breakpoints", []):
		breakpoints.append(int(bp))
	nodes = copy.get("nodes", [])
	connections = copy.get("connections", [])
	groups = copy.get("groups", [])
	for collection in [variables, functions, nodes, groups]:
		for item in collection:
			item.id = int(item.id)
			next_id = maxi(next_id, item.id + 1)
	for edge in connections:
		edge.from_node = int(edge.from_node)
		edge.to_node = int(edge.to_node)

static func _is_id(value: Variant) -> bool:
	return (value is int or value is float) and value >= 1 and value < 9007199254740991 and int(value) == value

static func _is_vector(value: Variant, count: int) -> bool:
	if not value is Array or value.size() != count:
		return false
	for component in value:
		if not (component is int or component is float) or not is_finite(component):
			return false
	return true

## v1 had no functions/breakpoints; v2 had no Designer document. Both migrate in memory.
static func data_error(data: Dictionary) -> String:
	var version: Variant = data.get("format_version", 1)
	if not _is_id(version) or version > FORMAT_VERSION:
		return "Unsupported logic graph version %s" % str(version)
	if not data.get("nodes") is Array:
		return "Expected a logic graph with a nodes array"
	for key in ["graph_name", "class_name", "base_class", "target_language", "output_path"]:
		if data.has(key) and not data[key] is String:
			return "Invalid graph field: " + key
	if data.has("target_language") and data.target_language not in ["gdscript", "csharp", "cpp"]:
		return "Unsupported graph target"
	if not data.get("designer", {}) is Dictionary or not data.get("debug_trace", false) is bool:
		return "Invalid Designer or debugger document"
	var parts: Variant = data.get("designer", {}).get("parts", [])
	if not parts is Array:
		return "Expected Designer parts array"
	for part in parts:
		if not part is Dictionary or not part.get("nodes") is Array or not part.get("key") is String or not part.get("title") is String or not _is_id(part.get("frame")):
			return "Invalid Designer part"
		if not part.get("variables",[]) is Array or not part.get("form",{}) is Dictionary:
			return "Invalid Designer configuration"
		var form: Dictionary = part.get("form",{})
		for side in ["yes","no"]:
			if not form.get(side,[]) is Array:
				return "Invalid rule actions"
			for action in form.get(side,[]):
				if not action is Dictionary or not action.get("kind") is String:
					return "Invalid rule action"
		for node_id in part.nodes + part.get("variables",[]):
			if not _is_id(node_id):
				return "Invalid Designer block"
	if not _is_id(data.get("next_id", 1)):
		return "Invalid next_id"
	var ids := {}
	var node_ids := {}
	for key in ["nodes", "variables", "functions", "groups"]:
		if not data.get(key, []) is Array:
			return "Expected an array: " + key
		for item in data.get(key, []):
			if not item is Dictionary or not _is_id(item.get("id")):
				return "Invalid record in " + key
			var id := int(item.id)
			if ids.has(id):
				return "Duplicate record id %d" % id
			ids[id] = true
			if key == "nodes":
				if not item.get("type") is String or item.type.is_empty():
					return "Missing node type for #%d" % id
				if not item.get("props", {}) is Dictionary or not item.get("inputs", {}) is Dictionary:
					return "Invalid properties or inputs for node #%d" % id
				node_ids[id] = true
			if key in ["nodes", "groups"] and not _is_vector(item.get("pos"), 2):
				return "Invalid position for #%d" % id
			if key == "groups":
				if not _is_vector(item.get("size", [560, 280]), 2) or not _is_vector(item.get("color", [0.18, 0.34, 0.56, 0.45]), 4):
					return "Invalid size or color for group #%d" % id
			if key in ["variables", "functions"] and not item.get("name") is String:
				return "Missing name for #%d" % id
	if not data.get("connections", []) is Array or not data.get("breakpoints", []) is Array:
		return "Invalid connections or breakpoints array"
	for edge in data.get("connections", []):
		if not edge is Dictionary:
			return "Invalid connection"
		for key in ["from_node", "to_node"]:
			if not _is_id(edge.get(key)) or not node_ids.has(int(edge[key])):
				return "Invalid connection endpoint: " + key
		if not edge.get("from_port") is String or not edge.get("to_port") is String:
			return "Invalid connection ports"
	for bp in data.get("breakpoints", []):
		if not _is_id(bp):
			return "Invalid breakpoint"
	return ""

static func _existing_graph_error(text: String) -> String:
	var json := JSON.new()
	if json.parse(text) != OK or not json.data is Dictionary:
		return "Existing file is not a readable logic graph"
	return data_error(json.data)

func file_entry(path: String) -> Dictionary:
	return {"path": path, "text": JSON.stringify(to_dict(), "\t"), "guard": _existing_graph_error}

func save_to_file(path: String = "") -> Error:
	var target := path if not path.is_empty() else source_path
	if not data_error(to_dict()).is_empty():
		return ERR_INVALID_DATA
	var err: Error = SafeFiles.write_many([file_entry(target)]).error
	if err == OK:
		source_path = target
	return err

static func load_from_file(path: String) -> RefCounted:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return null
	var json := JSON.new()
	var parse_error := json.parse(file.get_as_text())
	file.close()
	if parse_error != OK or not json.data is Dictionary or not data_error(json.data).is_empty():
		return null
	var script_ref = load("res://addons/nodeforge/core/graph_model.gd")
	var g = script_ref.new()
	g.source_path = path
	g.graph_name = Types.to_pascal_case(path.get_file().get_basename().get_basename())
	g.output_path = "res://scripts/graph_script.gd"
	g.apply_dict(json.data)
	return g

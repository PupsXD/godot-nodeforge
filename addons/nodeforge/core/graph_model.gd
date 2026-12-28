@tool
extends RefCounted
## Versioned data model & JSON serializer for NodeForge visual graphs (*.nfg.json).
## Independent of Godot internal binary formats -> never breaks across Godot upgrades.

const FORMAT_VERSION := 2
const Types = preload("res://addons/nodeforge/core/graph_types.gd")

var format_version: int = FORMAT_VERSION
var graph_name: String = "NewGraph"
var class_name_str: String = "" # Optional global class_name / [GlobalClass]
var base_class: String = "Node3D"
var target_language: String = "gdscript" # gdscript | csharp | cpp
var output_path: String = "res://scripts/new_graph.gd"
var source_path: String = ""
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
		"variables": variables,
		"functions": functions,
		"breakpoints": breakpoints,
		"nodes": nodes,
		"connections": connections,
		"groups": groups,
	}

func apply_dict(data: Dictionary) -> void:
	var copy: Dictionary = data.duplicate(true)
	format_version = int(copy.get("format_version", FORMAT_VERSION))
	graph_name = str(copy.get("graph_name", graph_name))
	class_name_str = str(copy.get("class_name", ""))
	base_class = str(copy.get("base_class", base_class))
	target_language = str(copy.get("target_language", target_language))
	output_path = str(copy.get("output_path", output_path))
	next_id = int(copy.get("next_id", next_id))
	debug_trace = bool(copy.get("debug_trace", false))
	variables = copy.get("variables", [])
	functions = copy.get("functions", [])
	breakpoints = copy.get("breakpoints", [])
	nodes = copy.get("nodes", [])
	connections = copy.get("connections", [])
	groups = copy.get("groups", [])

func save_to_file(path: String = "") -> Error:
	var target := path if not path.is_empty() else source_path
	if target.is_empty():
		return ERR_INVALID_PARAMETER
	source_path = target
	var dir_path := target.get_base_dir()
	if not dir_path.is_empty():
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir_path))
	var f := FileAccess.open(target, FileAccess.WRITE)
	if not f:
		return FileAccess.get_open_error()
	f.store_string(JSON.stringify(to_dict(), "\t"))
	f.close()
	return OK

static func load_from_file(path: String) -> RefCounted:
	var f := FileAccess.open(path, FileAccess.READ)
	if not f:
		return null
	var text := f.get_as_text()
	f.close()
	var parsed = JSON.parse_string(text)
	if not (parsed is Dictionary):
		return null
	var script_ref = load("res://addons/nodeforge/core/graph_model.gd")
	var g = script_ref.new()
	g.source_path = path
	g.format_version = int(parsed.get("format_version", FORMAT_VERSION))
	g.graph_name = str(parsed.get("graph_name", Types.to_pascal_case(path.get_file().get_basename().get_basename())))
	g.class_name_str = str(parsed.get("class_name", ""))
	g.base_class = str(parsed.get("base_class", "Node3D"))
	g.target_language = str(parsed.get("target_language", "gdscript"))
	g.output_path = str(parsed.get("output_path", "res://scripts/graph_script.gd"))
	g.next_id = int(parsed.get("next_id", 1))
	g.debug_trace = bool(parsed.get("debug_trace", false))
	g.variables = parsed.get("variables", [])
	g.functions = parsed.get("functions", [])
	g.breakpoints = []
	for bp in parsed.get("breakpoints", []):
		g.breakpoints.append(int(bp))
	g.nodes = parsed.get("nodes", [])
	g.connections = parsed.get("connections", [])
	g.groups = parsed.get("groups", [])
	var max_id := 0
	for v in g.variables:
		max_id = maxi(max_id, int(v.get("id", 0)))
	for fn in g.functions:
		max_id = maxi(max_id, int(fn.get("id", 0)))
	for n in g.nodes:
		max_id = maxi(max_id, int(n.get("id", 0)))
	for grp in g.groups:
		max_id = maxi(max_id, int(grp.get("id", 0)))
	g.next_id = maxi(g.next_id, max_id + 1)
	return g

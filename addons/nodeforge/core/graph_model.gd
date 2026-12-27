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

## Array of { "id": int, "name": String, "type": String, "default": Variant, "exported": bool }
var variables: Array = []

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
		"variables": variables,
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
	variables = copy.get("variables", [])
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
	g.variables = parsed.get("variables", [])
	g.nodes = parsed.get("nodes", [])
	g.connections = parsed.get("connections", [])
	g.groups = parsed.get("groups", [])
	var max_id := 0
	for v in g.variables:
		max_id = maxi(max_id, int(v.get("id", 0)))
	for n in g.nodes:
		max_id = maxi(max_id, int(n.get("id", 0)))
	for grp in g.groups:
		max_id = maxi(max_id, int(grp.get("id", 0)))
	g.next_id = maxi(g.next_id, max_id + 1)
	return g

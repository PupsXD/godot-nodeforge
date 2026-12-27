@tool
extends RefCounted
## Versioned JSON data model for NodeForge Shader Studio (*.nfs.json).
## Completely decoupled from Godot's internal VisualShader binary format -> update-proof!

const FORMAT_VERSION := 1
const ST = preload("res://addons/nodeforge/shader/shader_types.gd")

var format_version: int = FORMAT_VERSION
var shader_name: String = "NewShader"
var shader_type: String = "spatial" # spatial | canvas_item | post_fx | sky | particles
var render_mode: String = "opaque" # opaque | transparent | additive | unshaded | transparent_unshaded
var cull_mode: String = "back" # back | disabled
var output_path: String = "res://shaders/new_shader.gdshader"
var source_path: String = ""
var next_id: int = 1

## Array of { "id": int, "name": String, "type": String, "default": Variant }
var uniforms: Array = []

## Array of { "id": int, "type": String, "pos": [x, y], "props": Dictionary, "inputs": Dictionary }
var nodes: Array = []

## Array of { "from_node": int, "from_port": String, "to_node": int, "to_port": String }
var connections: Array = []

## Array of { "id": int, "title": String, "pos": [x, y], "size": [w, h], "color": [r,g,b,a] }
var groups: Array = []

static func create_blank(name_str: String = "NewShader", p_source_path: String = "") -> RefCounted:
	var m = load("res://addons/nodeforge/shader/shader_model.gd").new()
	var snake := ST.sanitize_ident(name_str, "new_shader")
	m.shader_name = name_str
	m.source_path = p_source_path if not p_source_path.is_empty() else "res://shaders/%s.nfs.json" % snake
	m.output_path = "res://shaders/%s.gdshader" % snake
	var col_n: Dictionary = m.add_node("val/color", Vector2(100, 120), {"color": [0.22, 0.72, 1.0, 1.0]})
	var out_n: Dictionary = m.add_node("out/spatial", Vector2(460, 100), {}, {"roughness": 0.25, "metallic": 0.35})
	m.add_connection(int(col_n.id), "color", int(out_n.id), "albedo")
	return m

func alloc_id() -> int:
	var id := next_id
	next_id += 1
	return id

func add_uniform(uname: String, utype: String, default_val: Variant = null) -> Dictionary:
	var clean := ST.sanitize_ident(uname, "param_%d" % next_id)
	var u := {
		"id": alloc_id(),
		"name": clean,
		"type": utype,
		"default": default_val if default_val != null else ST.default_value(utype),
	}
	uniforms.append(u)
	return u

func find_uniform(uname: String) -> Dictionary:
	for u in uniforms:
		if str(u.get("name", "")) == uname:
			return u
	return {}

func remove_uniform(uname: String) -> void:
	for i in range(uniforms.size() - 1, -1, -1):
		if str(uniforms[i].get("name", "")) == uname:
			uniforms.remove_at(i)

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

func find_output_node() -> Dictionary:
	for n in nodes:
		var nt := str(n.get("type", ""))
		if nt in ["out/spatial", "out/canvas_item", "out/post_fx", "out/sky", "out/particles"]:
			return n
	return {}

func remove_node(node_id: int) -> void:
	for i in range(nodes.size() - 1, -1, -1):
		if int(nodes[i].get("id", -1)) == node_id:
			# Protect master output node from accidental deletion
			var nt := str(nodes[i].get("type", ""))
			if nt in ["out/spatial", "out/canvas_item", "out/post_fx", "out/sky", "out/particles"]:
				return
			nodes.remove_at(i)
	for i in range(connections.size() - 1, -1, -1):
		var c: Dictionary = connections[i]
		if int(c.get("from_node", -1)) == node_id or int(c.get("to_node", -1)) == node_id:
			connections.remove_at(i)

func add_group(title: String, pos: Vector2, sz: Vector2 = Vector2(520, 260), col: Color = Color(0.26, 0.24, 0.56, 0.42)) -> Dictionary:
	var grp := {
		"id": alloc_id(),
		"title": title,
		"pos": [snappedf(pos.x, 1.0), snappedf(pos.y, 1.0)],
		"size": [snappedf(sz.x, 1.0), snappedf(sz.y, 1.0)],
		"color": [col.r, col.g, col.b, col.a],
	}
	groups.append(grp)
	return grp

func remove_group(group_id: int) -> void:
	for i in range(groups.size() - 1, -1, -1):
		if int(groups[i].get("id", -1)) == group_id:
			groups.remove_at(i)

func add_connection(from_node: int, from_port: String, to_node: int, to_port: String) -> void:
	if from_node == to_node:
		return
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

func to_dict() -> Dictionary:
	return {
		"format_version": format_version,
		"shader_name": shader_name,
		"shader_type": shader_type,
		"render_mode": render_mode,
		"cull_mode": cull_mode,
		"output_path": output_path,
		"next_id": next_id,
		"uniforms": uniforms,
		"nodes": nodes,
		"connections": connections,
		"groups": groups,
	}

func apply_dict(data: Dictionary) -> void:
	var cp: Dictionary = data.duplicate(true)
	format_version = int(cp.get("format_version", FORMAT_VERSION))
	shader_name = str(cp.get("shader_name", shader_name))
	shader_type = str(cp.get("shader_type", "spatial"))
	render_mode = str(cp.get("render_mode", "opaque"))
	cull_mode = str(cp.get("cull_mode", "back"))
	output_path = str(cp.get("output_path", output_path))
	next_id = int(cp.get("next_id", next_id))
	uniforms = cp.get("uniforms", [])
	nodes = cp.get("nodes", [])
	connections = cp.get("connections", [])
	groups = cp.get("groups", [])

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
	var parsed = JSON.parse_string(f.get_as_text())
	f.close()
	if not (parsed is Dictionary):
		return null
	var m = load("res://addons/nodeforge/shader/shader_model.gd").new()
	m.source_path = path
	m.apply_dict(parsed)
	var max_id := 0
	for u in m.uniforms: max_id = maxi(max_id, int(u.get("id", 0)))
	for n in m.nodes: max_id = maxi(max_id, int(n.get("id", 0)))
	for grp in m.groups: max_id = maxi(max_id, int(grp.get("id", 0)))
	m.next_id = maxi(m.next_id, max_id + 1)
	return m

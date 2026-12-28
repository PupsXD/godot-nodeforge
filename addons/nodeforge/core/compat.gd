@tool
extends RefCounted
## Version-resilient compatibility adapter for Godot 4.x (4.2 through 4.8+ and future 4.x/5.x).
## Isolates subtle EditorInterface / GraphEdit API differences behind safe capability checks.

static func get_editor_base_control(plugin: EditorPlugin) -> Control:
	if Engine.is_editor_hint() and Engine.has_singleton("EditorInterface"):
		var ei := Engine.get_singleton("EditorInterface")
		if ei and ei.has_method("get_base_control"):
			return ei.call("get_base_control")
	if plugin and plugin.has_method("get_editor_interface"):
		var ei = plugin.call("get_editor_interface")
		if ei and ei.has_method("get_base_control"):
			return ei.call("get_base_control")
	return null

static func get_editor_main_screen(plugin: EditorPlugin) -> Control:
	if Engine.is_editor_hint() and Engine.has_singleton("EditorInterface"):
		var ei := Engine.get_singleton("EditorInterface")
		if ei and ei.has_method("get_editor_main_screen"):
			return ei.call("get_editor_main_screen")
	if plugin and plugin.has_method("get_editor_interface"):
		var ei = plugin.call("get_editor_interface")
		if ei and ei.has_method("get_editor_main_screen"):
			return ei.call("get_editor_main_screen")
	return null

static func get_editor_theme(plugin: EditorPlugin) -> Theme:
	if Engine.is_editor_hint() and Engine.has_singleton("EditorInterface"):
		var ei := Engine.get_singleton("EditorInterface")
		if ei and ei.has_method("get_editor_theme"):
			return ei.call("get_editor_theme")
	var base := get_editor_base_control(plugin)
	if base:
		return base.get_theme()
	return null

static func get_resource_filesystem(plugin: EditorPlugin) -> Object:
	if Engine.is_editor_hint() and Engine.has_singleton("EditorInterface"):
		var ei := Engine.get_singleton("EditorInterface")
		if ei and ei.has_method("get_resource_filesystem"):
			return ei.call("get_resource_filesystem")
	if plugin and plugin.has_method("get_editor_interface"):
		var ei = plugin.call("get_editor_interface")
		if ei and ei.has_method("get_resource_filesystem"):
			return ei.call("get_resource_filesystem")
	return null

static func edit_resource(plugin: EditorPlugin, res: Resource) -> void:
	if not res:
		return
	if Engine.is_editor_hint() and Engine.has_singleton("EditorInterface"):
		var ei := Engine.get_singleton("EditorInterface")
		if ei and ei.has_method("edit_resource"):
			ei.call("edit_resource", res)
			return
	if plugin and plugin.has_method("get_editor_interface"):
		var ei = plugin.call("get_editor_interface")
		if ei and ei.has_method("edit_resource"):
			ei.call("edit_resource", res)

static func get_editor_icon(plugin: EditorPlugin, icon_name: StringName, fallback: StringName = &"Node") -> Texture2D:
	var theme := get_editor_theme(plugin)
	if theme:
		if theme.has_icon(icon_name, &"EditorIcons"):
			return theme.get_icon(icon_name, &"EditorIcons")
		if theme.has_icon(fallback, &"EditorIcons"):
			return theme.get_icon(fallback, &"EditorIcons")
	return null

static func get_graph_connections(graph_edit: GraphEdit) -> Array:
	if not graph_edit:
		return []
	if graph_edit.has_method("get_connection_list"):
		return graph_edit.call("get_connection_list")
	var conns = graph_edit.get("connections")
	if conns is Array:
		return conns
	return []

static func get_engine_version_string() -> String:
	var info := Engine.get_version_info()
	return "%d.%d.%d-%s" % [
		int(info.get("major", 4)),
		int(info.get("minor", 0)),
		int(info.get("patch", 0)),
		str(info.get("status", "stable"))
	]

static func scan_filesystem(plugin: EditorPlugin) -> void:
	var fs := get_resource_filesystem(plugin)
	if fs and fs.has_method("scan"):
		fs.call("scan")

static func get_editor_selection(plugin: EditorPlugin) -> Object:
	var ei: Object = null
	if Engine.is_editor_hint() and Engine.has_singleton("EditorInterface"):
		ei = Engine.get_singleton("EditorInterface")
	elif plugin and plugin.has_method("get_editor_interface"):
		ei = plugin.call("get_editor_interface")
	if ei and ei.has_method("get_selection"):
		return ei.call("get_selection")
	return null

static func get_selected_nodes(plugin: EditorPlugin) -> Array:
	var sel := get_editor_selection(plugin)
	if sel and sel.has_method("get_selected_nodes"):
		return sel.call("get_selected_nodes")
	return []

static func extract_nodeforge_source(file_path: String) -> String:
	if file_path.is_empty() or not FileAccess.file_exists(file_path):
		return ""
	var f := FileAccess.open(file_path, FileAccess.READ)
	if not f:
		return ""
	var found := ""
	for _i in 10:
		if f.eof_reached():
			break
		var ln := f.get_line()
		for tag in ["@nodeforge_source:", "@nodeforge_shader:"]:
			var idx := ln.find(tag)
			if idx >= 0:
				found = ln.substr(idx + tag.length()).strip_edges()
				break
		if not found.is_empty():
			break
	f.close()
	return found

static func resolve_nodeforge_from_scene_node(node: Node) -> Dictionary:
	## Inspects a SceneTree node for an attached NodeForge Logic Script or ShaderMaterial.
	## Returns {"kind": "logic"|"shader", "path": "res://..."} or {}.
	if node == null or not is_instance_valid(node):
		return {}
	var scr = node.get_script()
	if scr is Resource:
		var sp := str((scr as Resource).resource_path)
		var src := extract_nodeforge_source(sp)
		if src.ends_with(".nfg.json") and FileAccess.file_exists(src):
			return {"kind": "logic", "path": src}
	var mats: Array = []
	if node is GeometryInstance3D:
		var gi := node as GeometryInstance3D
		if gi.material_override is ShaderMaterial:
			mats.append(gi.material_override)
		if node is MeshInstance3D:
			var mi := node as MeshInstance3D
			if mi.mesh:
				for si in mini(mi.mesh.get_surface_count(), 4):
					var sm := mi.get_active_material(si)
					if sm is ShaderMaterial:
						mats.append(sm)
	elif node is CanvasItem:
		var ci := node as CanvasItem
		if ci.material is ShaderMaterial:
			mats.append(ci.material)
	elif node is WorldEnvironment:
		var we := node as WorldEnvironment
		if we.environment and we.environment.sky and we.environment.sky.sky_material is ShaderMaterial:
			mats.append(we.environment.sky.sky_material)
	elif node is GPUParticles3D:
		var gp := node as GPUParticles3D
		if gp.process_material is ShaderMaterial:
			mats.append(gp.process_material)
	for m in mats:
		var smat := m as ShaderMaterial
		if smat and smat.shader:
			var sh_p := str(smat.shader.resource_path)
			var src := extract_nodeforge_source(sh_p)
			if src.ends_with(".nfs.json") and FileAccess.file_exists(src):
				return {"kind": "shader", "path": src}
	return {}

static func inspect_object(plugin: EditorPlugin, obj: Object) -> void:
	if obj == null:
		return
	if Engine.is_editor_hint() and Engine.has_singleton("EditorInterface"):
		var ei := Engine.get_singleton("EditorInterface")
		if ei and ei.has_method("inspect_object"):
			ei.call("inspect_object", obj)
			return
	if plugin and plugin.has_method("get_editor_interface"):
		var ei = plugin.call("get_editor_interface")
		if ei and ei.has_method("inspect_object"):
			ei.call("inspect_object", obj)

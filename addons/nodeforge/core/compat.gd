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

static func get_selected_nodes(plugin: EditorPlugin) -> Array:
	var ei: Object = null
	if Engine.is_editor_hint() and Engine.has_singleton("EditorInterface"):
		ei = Engine.get_singleton("EditorInterface")
	elif plugin and plugin.has_method("get_editor_interface"):
		ei = plugin.call("get_editor_interface")
	if ei and ei.has_method("get_selection"):
		var sel = ei.call("get_selection")
		if sel and sel.has_method("get_selected_nodes"):
			return sel.call("get_selected_nodes")
	return []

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

@tool
extends EditorPlugin
## NodeForge Studio v7.0 EditorPlugin — Unified Visual Logic + Shader Studio + Particle VFX + Live Debugger.
## Uses only stable public Godot 4 EditorPlugin + EditorDebuggerPlugin + GraphEdit + ClassDB APIs
## so it stays compatible across Godot 4.8 -> 4.9 -> 4.10+ updates.

const Compat = preload("res://addons/nodeforge/core/compat.gd")
const StudioShell = preload("res://addons/nodeforge/editor/studio_shell.gd")
const LiveDebugger = preload("res://addons/nodeforge/editor/live_debugger_plugin.gd")

var _studio_panel: Control = null
var _debugger_plugin: EditorDebuggerPlugin = null
var _editor_selection: Object = null

func _enter_tree() -> void:
	_studio_panel = StudioShell.new()
	_studio_panel.plugin = self
	var main_screen := Compat.get_editor_main_screen(self)
	if main_screen:
		main_screen.add_child(_studio_panel)
	_make_visible(false)

	_debugger_plugin = LiveDebugger.new()
	_debugger_plugin.node_hit.connect(_on_debugger_node_hit)
	add_debugger_plugin(_debugger_plugin)
	_studio_panel.designer.bind_debugger(_debugger_plugin)

	_editor_selection = Compat.get_editor_selection(self)
	if _editor_selection and _editor_selection.has_signal("selection_changed"):
		if not _editor_selection.is_connected("selection_changed", _on_editor_selection_changed):
			_editor_selection.connect("selection_changed", _on_editor_selection_changed)

func _exit_tree() -> void:
	if _editor_selection and is_instance_valid(_editor_selection) and _editor_selection.has_signal("selection_changed"):
		if _editor_selection.is_connected("selection_changed", _on_editor_selection_changed):
			_editor_selection.disconnect("selection_changed", _on_editor_selection_changed)
	_editor_selection = null
	if _debugger_plugin != null:
		remove_debugger_plugin(_debugger_plugin)
		_debugger_plugin = null
	if is_instance_valid(_studio_panel):
		_studio_panel.logic_editor.flush_drafts()
		var container := _studio_panel.get_parent()
		if container:
			container.remove_child(_studio_panel)
		_studio_panel.free()
		_studio_panel = null
		# Godot 4.8 wraps legacy main screens in a per-plugin EditorDock.
		# Only release our empty wrapper after the editor has detached it.
		if is_instance_valid(container) and container.is_class("EditorDock") \
				and not container.is_inside_tree() and container.get_parent() == null \
				and container.get_child_count() == 0 and container.get("title") == _get_plugin_name():
			container.queue_free()

func _on_editor_selection_changed() -> void:
	# Only auto-follow Scene Tree clicks while the NodeForge main screen is actively open
	# so we never hijack focus away from 3D / 2D / native Script Editor.
	if not is_instance_valid(_studio_panel) or not _studio_panel.visible:
		return
	var sel := Compat.get_selected_nodes(self)
	if _studio_panel.designer.visible:
		_studio_panel.designer.follow_selection()
		return
	if sel.size() == 1 and sel[0] is Node and _studio_panel.has_method("on_scene_node_selected"):
		_studio_panel.call("on_scene_node_selected", sel[0] as Node)

func _on_debugger_node_hit(graph_path: String, node_id: int, is_bp: bool, vars_snapshot: Dictionary) -> void:
	if is_instance_valid(_studio_panel) and _studio_panel.has_method("on_live_debug_hit"):
		_studio_panel.call("on_live_debug_hit", graph_path, node_id, is_bp, vars_snapshot)

func _has_main_screen() -> bool:
	return true

func _make_visible(visible: bool) -> void:
	if is_instance_valid(_studio_panel):
		_studio_panel.visible = visible
		if visible and _studio_panel.has_method("on_shown"):
			_studio_panel.call("on_shown")

func _get_plugin_name() -> String:
	return "NodeForge"

func _get_plugin_icon() -> Texture2D:
	return Compat.get_editor_icon(self, &"VisualShader", &"GraphEdit")

func _save_external_data() -> void:
	if is_instance_valid(_studio_panel):
		if _studio_panel.has_method("save_all_dirty_docs"):
			_studio_panel.call("save_all_dirty_docs")
		elif _studio_panel.has_method("save_and_compile_current"):
			_studio_panel.call("save_and_compile_current")

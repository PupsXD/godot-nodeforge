@tool
extends EditorPlugin
## NodeForge v3.0 EditorPlugin — Unified Visual Logic + Visual Shader Studio.
## Uses only stable public Godot 4 EditorPlugin + GraphEdit + ClassDB APIs
## so it stays compatible across Godot 4.8 -> 4.9 -> 4.10+ updates.

const Compat = preload("res://addons/nodeforge/core/compat.gd")
const StudioShell = preload("res://addons/nodeforge/editor/studio_shell.gd")

var _studio_panel: Control = null

func _enter_tree() -> void:
	_studio_panel = StudioShell.new()
	_studio_panel.plugin = self
	var main_screen := Compat.get_editor_main_screen(self)
	if main_screen:
		main_screen.add_child(_studio_panel)
	_make_visible(false)

func _exit_tree() -> void:
	if is_instance_valid(_studio_panel):
		if _studio_panel.get_parent():
			_studio_panel.get_parent().remove_child(_studio_panel)
		_studio_panel.free()
		_studio_panel = null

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
	if is_instance_valid(_studio_panel) and _studio_panel.has_method("save_and_compile_current"):
		_studio_panel.call("save_and_compile_current")

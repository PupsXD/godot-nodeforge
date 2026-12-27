extends Control
## Standalone launcher that opens StudioShell directly on the Shader Studio tab (tab 1)
## for clean 1:1 visual inspection of live 3D Material Preview + Shader Nodes.

const StudioShell = preload("res://addons/nodeforge/editor/studio_shell.gd")

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var shell := StudioShell.new()
	add_child(shell)
	shell.switch_tab(1)

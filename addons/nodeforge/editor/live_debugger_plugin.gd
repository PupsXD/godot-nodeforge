@tool
extends EditorDebuggerPlugin
## Native Godot 4 EditorDebuggerPlugin for NodeForge Studio v7.0 Live Visual Debugging.
## Listens for "nodeforge:hit" messages sent by EngineDebugger.send_message() in debug builds
## and forwards node execution pulses, breakpoints & live variable snapshots to MainEditor!

signal node_hit(graph_path: String, node_id: int, is_breakpoint: bool, vars_snapshot: Dictionary)

func _has_capture(capture: String) -> bool:
	return capture == "nodeforge"

func _capture(message: String, data: Array, _session_id: int) -> bool:
	if message == "nodeforge:hit" and data.size() >= 3:
		var gpath := str(data[0])
		var nid := int(data[1])
		var is_bp := bool(data[2])
		var vdict: Dictionary = data[3] if (data.size() >= 4 and data[3] is Dictionary) else {}
		node_hit.emit(gpath, nid, is_bp, vdict)
		return true
	return false

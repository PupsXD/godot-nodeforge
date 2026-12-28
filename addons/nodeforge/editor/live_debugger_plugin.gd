@tool
extends EditorDebuggerPlugin
## Native Godot 4 EditorDebuggerPlugin for NodeForge Studio v7.0 Live Visual Debugging.
## Listens for "nodeforge:hit" messages sent by EngineDebugger.send_message() in debug builds
## and forwards node execution pulses, breakpoints & live variable snapshots to MainEditor!

signal node_hit(graph_path: String, node_id: int, is_breakpoint: bool, vars_snapshot: Dictionary)

signal observed(graph: String, block: int, path: String, text: String)
signal instances_changed
var instances := {}

func _setup_session(session_id: int) -> void:
	get_session(session_id).stopped.connect(func():
		for key in instances.keys():
			if instances[key].session == session_id:
				instances.erase(key)
		instances_changed.emit()
	)

func preview(key: String, values: Dictionary) -> bool:
	if not instances.has(key):
		return false
	var record: Dictionary = instances[key]
	var session := get_session(record.session)
	if not session or not session.is_active():
		return false
	session.send_message(record.capture + ":apply", [values])
	return true

func _has_capture(capture: String) -> bool:
	return capture == "nodeforge"

func _capture(message: String, data: Array, _session_id: int) -> bool:
	if message == "nodeforge:instance" and data.size() == 4:
		var key := "%s/%s" % [_session_id, data[1]]
		if bool(data[3]):
			instances[key] = {"session":_session_id, "graph":str(data[0]), "path":str(data[2]), "capture":str(data[1])}
		else:
			instances.erase(key)
		instances_changed.emit()
		return true
	if message == "nodeforge:why" and data.size() == 4:
		observed.emit(str(data[0]), int(data[1]), str(data[2]), str(data[3]))
		return true
	if message == "nodeforge:hit" and data.size() >= 3:
		var gpath := str(data[0])
		var nid := int(data[1])
		var is_bp := bool(data[2])
		var vdict: Dictionary = data[3] if (data.size() >= 4 and data[3] is Dictionary) else {}
		node_hit.emit(gpath, nid, is_bp, vdict)
		return true
	return false

@tool
extends RefCounted
## Editor-time GDScript expansion. Only generated methods ship with the game.
const T = preload("res://addons/nodeforge/core/graph_types.gd")

static func instrument(emitter: RefCounted, bodies: Array[String]) -> void:
	var graph = emitter._graph
	if graph.designer.is_empty():
		return
	var numeric := {}
	for v in graph.variables:
		if v.get("exported", false) and v.type in ["float", "int"]:
			numeric[T.sanitize_ident(v.name)] = v.type
	emitter._ready_hooks.append("\tif OS.is_debug_build() and EngineDebugger.is_active(): _nf_watch()")
	bodies.append("""const _NF_ORIGIN := %s
const _NF_TUNABLE := %s

func _nf_watch() -> void:
	var capture := "nf8_" + str(get_instance_id())
	EngineDebugger.register_message_capture(capture, _nf_preview)
	EngineDebugger.send_message("nodeforge:instance", [_NF_ORIGIN, capture, str(get_path()), true])
	tree_exiting.connect(func():
		if EngineDebugger.is_active():
			EngineDebugger.unregister_message_capture(capture)
			EngineDebugger.send_message("nodeforge:instance", [_NF_ORIGIN, capture, str(get_path()), false])
	, CONNECT_ONE_SHOT)

func _nf_preview(command: String, data: Array) -> bool:
	if not OS.is_debug_build() or command != "apply" or data.size() != 1 or not data[0] is Dictionary:
		return false
	var changes: Dictionary = data[0]
	for key in changes:
		var value: Variant = changes[key]
		if not _NF_TUNABLE.has(key) or not (value is float or value is int) or not is_finite(float(value)):
			return false
	for key in changes:
		if _NF_TUNABLE[key] == "int":
			set(key, int(changes[key]))
		else:
			set(key, float(changes[key]))
	_nf_reason(-1, "Применено в Play · " + str(changes))
	return true

func _nf_reason(block: int, text: String) -> void:
	if EngineDebugger.is_active():
		EngineDebugger.send_message("nodeforge:why", [_NF_ORIGIN, block, str(get_path()), text])""" % [JSON.stringify(str(graph.source_path)), JSON.stringify(numeric)])

static func reason(emitter: RefCounted, node_id: int, indent: String, out: Array[String], expression: String) -> void:
	if not emitter._graph.designer.is_empty():
		out.append("%sif OS.is_debug_build() and EngineDebugger.is_active(): _nf_reason(%d, %s)" % [indent, node_id, expression])

## Removing a scene from body_entered would mutate the physics server while it flushes queries.
static func transition(emitter: RefCounted, indent: String, out: Array[String], path: String) -> void:
	if not emitter._graph.designer.is_empty():
		out.append(indent + "get_tree().paused = false")
		out.append(indent + "Input.mouse_mode = Input.MOUSE_MODE_VISIBLE")
	if path.is_empty():
		out.append(indent + "get_tree().reload_current_scene.call_deferred()")
	else:
		out.append(indent + "get_tree().change_scene_to_file.call_deferred(" + JSON.stringify(path) + ")")

static func emit(emitter: RefCounted, n: Dictionary, indent: String, out: Array[String]) -> void:
	var p: Dictionary = n.props
	var target: String = emitter._next_tmp("who")
	match n.type:
		"designer/visitor":
			out.append(indent + "var %s: Node = null" % target)
			out.append(indent + "for candidate in get_overlapping_bodies():")
			out.append(indent + "\tif candidate.is_in_group(%s):" % JSON.stringify(str(p.get("group","player"))))
			out.append(indent + "\t\t%s = candidate" % target)
			out.append(indent + "\t\tbreak")
			out.append(indent + "if not is_instance_valid(%s): return" % target)
			out.append(indent + "get_viewport().set_input_as_handled()")
			emitter._exec_outputs["%d.body" % n.id] = target
			reason(emitter,n.id,indent,out,'"Взаимодействие · " + str(%s.name)' % target)
			return
		"designer/pause":
			emitter._ready_hooks.append("\tprocess_mode = Node.PROCESS_MODE_ALWAYS\n\thide()")
			out.append(indent + "get_tree().paused = not get_tree().paused")
			out.append(indent + "visible = get_tree().paused")
			out.append(indent + "if visible: set_meta(\"_nf_mouse\", Input.mouse_mode)")
			out.append(indent + "Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if visible else int(get_meta(\"_nf_mouse\", Input.MOUSE_MODE_VISIBLE))")
			return
		"designer/quit":
			# AudioServer releases stopped playbacks on a subsequent mix. Keep the
			# final frame up briefly when a stream was active, even in a paused menu.
			var draining: String = emitter._next_tmp("draining")
			out.append(indent + 'if not get_tree().has_meta("_nf_quitting"):')
			out.append(indent + "\tvar %s := false" % draining)
			out.append(indent + '\tfor _nf_audio_type in ["AudioStreamPlayer", "AudioStreamPlayer2D", "AudioStreamPlayer3D"]:')
			out.append(indent + '\t\tfor _nf_voice in get_tree().root.find_children("*", _nf_audio_type, true, false):')
			out.append(indent + '\t\t\tif _nf_voice.get("playing"):')
			out.append(indent + '\t\t\t\t_nf_voice.set("stream_paused", false)')
			out.append(indent + '\t\t\t\t_nf_voice.call("stop")')
			out.append(indent + "\t\t\t\t%s = true" % draining)
			out.append(indent + "\tif %s:" % draining)
			out.append(indent + '\t\tget_tree().set_meta("_nf_quitting", true)')
			out.append(indent + "\t\tget_tree().create_timer(0.15, true, false, true).timeout.connect(get_tree().quit)")
			out.append(indent + "\telse:")
			out.append(indent + "\t\tget_tree().quit()")
			return
		"designer/toggle":
			out.append(indent + "var %s := get_node_or_null(%s)" % [target, JSON.stringify(str(p.get("visible_path","")))])
			var expr: String = {"show":"true","hide":"false"}.get(p.get("mode","toggle"),'not %s.get("visible")' % target)
			out.append(indent + 'if %s != null and "visible" in %s: %s.set("visible", %s)' % [target,target,target,expr])
			return
	var arg := "self"
	if not emitter._graph.get_input_connection(n.id, "target").is_empty():
		arg = emitter._eval_input(n, "target", T.NODE)
	if n.type == "designer/open" or n.type == "designer/play":
		var path := str(p.get("door_path" if n.type == "designer/open" else "audio_path", ""))
		arg = "get_node_or_null(%s)" % JSON.stringify(path)
	out.append("%svar %s: Node = %s" % [indent, target, arg])
	var test := "is_instance_valid(%s)" % target
	match n.type:
		"designer/open": test = "%s is Node3D" % target
		"designer/play": test = "%s is AudioStreamPlayer or %s is AudioStreamPlayer2D or %s is AudioStreamPlayer3D" % [target, target, target]
	out.append("%sif %s:" % [indent, test])
	var step := indent + "\t"
	var message := ""
	match n.type:
		"designer/quantity":
			var label: String = emitter._next_tmp("label")
			out.append(step + "var %s := get_node_or_null(%s) as Label" % [label, JSON.stringify(str(p.get("label_path","")))])
			out.append(step + 'if %s: %s.text = str(int(%s.get_meta("_nf_items", {}).get(%s, 0)))' % [label,label,target,JSON.stringify(str(p.get("item","key")))])
			message = '"Обновлено количество предметов"'
		"designer/inventory", "designer/item":
			var bag: String = emitter._next_tmp("bag")
			var item := str(p.get("item", "" if n.type == "designer/inventory" else "red_key")).strip_edges()
			var key := JSON.stringify(item)
			out.append('%svar %s: Dictionary = %s.get_meta("_nf_items", {})' % [step, bag, target])
			if item != "":
				out.append("%s%s[%s] = maxi(0, int(%s.get(%s, 0)) + %d)" % [step, bag, key, bag, key, int(p.get("count",1))])
			out.append('%s%s.set_meta("_nf_items", %s)' % [step, target, bag])
			message = '"Инвентарь · " + str(%s)' % bag
		"designer/open":
			var door: String = emitter._next_tmp("door")
			out.append("%svar %s := %s as Node3D" % [step, door, target])
			out.append('%sif not %s.has_meta("_nf_origin"): %s.set_meta("_nf_origin", %s.position)' % [step,door,door,door])
			out.append('%svar %s_dest: Vector3 = %s.get_meta("_nf_origin")' % [step,door,door])
			out.append('%s%s.create_tween().tween_property(%s, "position", %s_dest + Vector3.UP * float(%s), 0.45)' % [step,door,door,door,emitter._eval_input(n,"height",T.FLOAT)])
			message = '"Открытие двери · " + str(%s.name)' % target
		"designer/play":
			out.append('%s%s.call("play")' % [step,target])
			message = '"Звук · " + str(%s.name)' % target
	reason(emitter, n.id, step, out, message)
	if not emitter._graph.designer.is_empty():
		out.append(indent + "else:")
		reason(emitter, n.id, step, out, '"Пропуск · проверьте объект в сцене"')

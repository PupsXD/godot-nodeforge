@tool
extends GraphNode
## Visual GraphNode widget for NodeForge v2.0:
## - Color-coded category headers + optional Smart Block badge
## - 1-line beginner-friendly tooltip & subtle description subtitle
## - Typed ports + inline editors for Float, Int, Bool, String, Vector2, AND Vector3!

const T = preload("res://addons/nodeforge/core/graph_types.gd")
const Registry = preload("res://addons/nodeforge/core/node_registry.gd")

signal data_changed()

var node_id: int = 0
var node_data: Dictionary = {}
var node_def: Dictionary = {}
var graph_model: RefCounted = null

var input_port_names: Array[String] = []
var output_port_names: Array[String] = []
var input_port_types: Array[String] = []
var output_port_types: Array[String] = []
var _out_labels: Dictionary = {}
var _panel_style: StyleBoxFlat = null
var _title_style: StyleBoxFlat = null
var _base_border_color: Color = Color(0.26, 0.30, 0.38, 0.9)
var _base_border_width: int = 1
var _base_accent: Color = Color(0.24, 0.30, 0.42)
var _live_glow: float = 0.0
var _live_is_bp: bool = false

func setup(p_node_data: Dictionary, p_graph_model: RefCounted) -> void:
	node_data = p_node_data
	node_id = int(p_node_data.get("id", 0))
	graph_model = p_graph_model
	name = "NFNode_%d" % node_id
	var ntype := str(p_node_data.get("type", ""))
	node_def = Registry.get_def(ntype, str(p_graph_model.base_class))
	var pos_arr = p_node_data.get("pos", [0.0, 0.0])
	if pos_arr is Array and pos_arr.size() >= 2:
		position_offset = Vector2(float(pos_arr[0]), float(pos_arr[1]))
	resizable = false
	_apply_header_style()
	rebuild()

func _apply_header_style() -> void:
	var accent: Color = node_def.get("color", Color(0.24, 0.30, 0.42))
	var badge := str(node_def.get("badge", ""))
	var is_smart := (badge == "SMART BLOCK" or badge == "SUBGRAPH")
	var has_bp: bool = graph_model != null and graph_model.has_method("has_breakpoint") and bool(graph_model.call("has_breakpoint", node_id))
	_base_accent = accent

	_title_style = StyleBoxFlat.new()
	_title_style.bg_color = Color(0.68, 0.14, 0.20) if has_bp else accent.darkened(0.08)
	_title_style.corner_radius_top_left = 8
	_title_style.corner_radius_top_right = 8
	_title_style.content_margin_left = 12
	_title_style.content_margin_right = 12
	_title_style.content_margin_top = 7
	_title_style.content_margin_bottom = 7
	add_theme_stylebox_override("titlebar", _title_style)

	var sb_sel := _title_style.duplicate()
	sb_sel.bg_color = _title_style.bg_color.lightened(0.18)
	add_theme_stylebox_override("titlebar_selected", sb_sel)

	_base_border_color = Color(1.0, 0.28, 0.30, 1.0) if has_bp else (accent.lightened(0.10) if is_smart else Color(0.22, 0.27, 0.37, 0.92))
	_base_border_width = 2 if (has_bp or is_smart) else 1

	_panel_style = StyleBoxFlat.new()
	_panel_style.bg_color = Color(0.092, 0.110, 0.152, 0.98)
	_panel_style.border_color = _base_border_color
	_panel_style.set_border_width_all(_base_border_width)
	_panel_style.corner_radius_bottom_left = 8
	_panel_style.corner_radius_bottom_right = 8
	_panel_style.content_margin_left = 12
	_panel_style.content_margin_right = 12
	_panel_style.content_margin_top = 9
	_panel_style.content_margin_bottom = 9
	_panel_style.shadow_size = 10
	_panel_style.shadow_color = Color(0.0, 0.0, 0.0, 0.42)
	_panel_style.shadow_offset = Vector2(0, 4)
	add_theme_stylebox_override("panel", _panel_style)

	var sb_panel_sel := _panel_style.duplicate()
	sb_panel_sel.border_color = Color(0.32, 0.84, 1.0, 1.0)
	sb_panel_sel.set_border_width_all(2)
	add_theme_stylebox_override("panel_selected", sb_panel_sel)

func set_live_glow(strength: float, is_bp: bool = false) -> void:
	_live_glow = clampf(strength, 0.0, 1.0)
	_live_is_bp = is_bp
	if _panel_style == null:
		return
	if _live_glow > 0.01:
		var glow_col := Color(1.0, 0.22, 0.24, 1.0) if is_bp else Color(0.24, 1.0, 0.56, 1.0)
		_panel_style.border_color = _base_border_color.lerp(glow_col, _live_glow)
		_panel_style.set_border_width_all(3 if _live_glow > 0.25 else _base_border_width)
		if _title_style:
			_title_style.bg_color = _base_accent.lerp(glow_col.darkened(0.25), _live_glow * 0.65)
	else:
		_panel_style.border_color = _base_border_color
		_panel_style.set_border_width_all(_base_border_width)
		var has_bp: bool = graph_model != null and graph_model.has_method("has_breakpoint") and bool(graph_model.call("has_breakpoint", node_id))
		if _title_style:
			_title_style.bg_color = Color(0.68, 0.14, 0.18) if has_bp else _base_accent
	queue_redraw()

func rebuild() -> void:
	for ch in get_children():
		remove_child(ch)
		ch.queue_free()
	clear_all_slots()
	input_port_names.clear()
	output_port_names.clear()
	input_port_types.clear()
	output_port_types.clear()
	_out_labels.clear()

	if node_def.is_empty():
		title = "Unknown (%s)" % str(node_data.get("type", "?"))
		var lbl := Label.new()
		lbl.text = "Missing definition"
		add_child(lbl)
		return

	var ntype := str(node_data.get("type", ""))
	if ntype == "util/reroute" or ntype == "flow/reroute":
		var is_ex := (ntype == "flow/reroute")
		var pt := T.EXEC if is_ex else T.VARIANT
		title = "▶" if is_ex else "•"
		var dot_c := Control.new()
		dot_c.custom_minimum_size = Vector2(36, 16)
		add_child(dot_c)
		input_port_names.append("in")
		input_port_types.append(pt)
		output_port_names.append("out")
		output_port_types.append(pt)
		set_slot(0, true, T.slot_id(pt), T.port_color(pt), true, T.slot_id(pt), T.port_color(pt))
		return

	var base_title := str(node_def.get("title", "Node"))
	var badge := str(node_def.get("badge", ""))
	var desc := str(node_def.get("desc", ""))
	title = ("★ " + base_title) if badge == "SMART BLOCK" else base_title
	tooltip_text = desc if not desc.is_empty() else base_title

	if ntype == "var/get" or ntype == "var/set":
		var vn := str(node_data.get("props", {}).get("var_name", ""))
		if not vn.is_empty():
			title = "%s: %s" % ["Get" if ntype == "var/get" else "Set", vn]
	elif ntype == "event/on_key_pressed":
		var act := str(node_data.get("props", {}).get("action", "jump"))
		title = "When Pressed: %s" % act
	elif ntype == "fn/define":
		var fnm := str(node_data.get("props", {}).get("func_name", "fn"))
		var rtp := str(node_data.get("props", {}).get("return_type", "void"))
		title = "⚡ Function: %s() -> %s" % [fnm, rtp]
	elif ntype == "fn/call" or ntype == "fn/call_pure":
		var fnm := str(node_data.get("props", {}).get("func_name", "fn"))
		title = "%s: %s()" % ["Pure Fn" if ntype == "fn/call_pure" else "Call Fn", fnm]
	elif ntype == "fn/subgraph":
		var sgp := str(node_data.get("props", {}).get("graph_path", "")).get_file()
		title = "★ SubGraph: %s" % (sgp if not sgp.is_empty() else "External")
	elif ntype == "ai/set_state":
		var ns := str(node_data.get("inputs", {}).get("new_state", "chase"))
		title = "AI: State -> %s" % ns
	elif ntype == "ai/memory_set":
		title = "AI Remember: %s" % str(node_data.get("props", {}).get("key", "last_seen_pos"))
	elif ntype == "ai/memory_get":
		title = "AI Recall: %s" % str(node_data.get("props", {}).get("key", "last_seen_pos"))
	if graph_model != null and graph_model.has_method("has_breakpoint") and bool(graph_model.call("has_breakpoint", node_id)):
		title = "🔴 " + title

	var in_pins: Array = node_def.get("inputs", [])
	var out_pins: Array = node_def.get("outputs", [])
	var row_count := maxi(in_pins.size(), out_pins.size())
	var slot_idx := 0

	# 1. Port rows (inputs on left, outputs on right)
	for i in row_count:
		var hbox := HBoxContainer.new()
		hbox.custom_minimum_size = Vector2(200, 26)
		hbox.add_theme_constant_override("separation", 12)

		var has_in := i < in_pins.size()
		var has_out := i < out_pins.size()
		var in_type := T.VARIANT
		var out_type := T.VARIANT

		if has_in:
			var ip: Dictionary = in_pins[i]
			in_type = _resolve_pin_type(ip)
			input_port_names.append(str(ip.name))
			input_port_types.append(in_type)
			var left_box := HBoxContainer.new()
			left_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			left_box.add_theme_constant_override("separation", 6)
			var lbl := Label.new()
			lbl.text = "▶" if in_type == T.EXEC else str(ip.label)
			lbl.tooltip_text = T.friendly_type(in_type)
			lbl.add_theme_font_size_override("font_size", 12)
			left_box.add_child(lbl)

			if in_type != T.EXEC and graph_model and graph_model.get_input_connection(node_id, str(ip.name)).is_empty():
				var ed := _create_inline_input_editor(str(ip.name), in_type, ip.get("default"))
				if ed:
					left_box.add_child(ed)
			hbox.add_child(left_box)
		else:
			var spacer := Control.new()
			spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			hbox.add_child(spacer)

		if has_out:
			var op: Dictionary = out_pins[i]
			out_type = _resolve_pin_type(op)
			output_port_names.append(str(op.name))
			output_port_types.append(out_type)
			var out_lbl := _resolve_dynamic_out_label(ntype, str(op.name), str(op.label))
			var lbl_r := Label.new()
			lbl_r.text = ("▶ " + out_lbl).strip_edges() if out_type == T.EXEC else out_lbl
			lbl_r.tooltip_text = T.friendly_type(out_type)
			lbl_r.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			lbl_r.add_theme_font_size_override("font_size", 12)
			_out_labels[str(op.name)] = lbl_r
			hbox.add_child(lbl_r)

		add_child(hbox)
		set_slot(
			slot_idx,
			has_in, T.slot_id(in_type), T.port_color(in_type),
			has_out, T.slot_id(out_type), T.port_color(out_type)
		)
		slot_idx += 1

	# 2. Property rows (below ports)
	var props_spec: Array = node_def.get("props", [])
	for ps in props_spec:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		var lbl := Label.new()
		lbl.text = str(ps.label) + ":"
		lbl.add_theme_font_size_override("font_size", 11)
		lbl.modulate = Color(0.78, 0.84, 0.94)
		row.add_child(lbl)
		var ctrl := _create_prop_editor(ps)
		if ctrl:
			ctrl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(ctrl)
		add_child(row)
		set_slot(slot_idx, false, 0, Color.WHITE, false, 0, Color.WHITE)
		slot_idx += 1

	# 3. Subtle 1-line helper hint on Smart Blocks so beginners immediately understand them
	if badge == "SMART BLOCK" and not desc.is_empty():
		var hint_lbl := Label.new()
		hint_lbl.text = desc
		hint_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		hint_lbl.custom_minimum_size = Vector2(240, 0)
		hint_lbl.add_theme_font_size_override("font_size", 10)
		hint_lbl.modulate = Color(0.68, 0.78, 0.90, 0.88)
		add_child(hint_lbl)
		set_slot(slot_idx, false, 0, Color.WHITE, false, 0, Color.WHITE)

func _resolve_dynamic_out_label(ntype: String, pin_name: String, fallback: String) -> String:
	var props: Dictionary = node_data.get("props", {})
	if ntype == "ai/state_machine" and pin_name.begins_with("s") and pin_name.length() == 2:
		var pk := "state_" + pin_name.substr(1)
		var sv := str(props.get(pk, "")).strip_edges()
		if not sv.is_empty():
			return sv
	elif ntype == "flow/switch_string" and pin_name.begins_with("s") and pin_name.length() == 2:
		var pk := "v" + pin_name.substr(1)
		var sv := str(props.get(pk, "")).strip_edges()
		if not sv.is_empty():
			return sv
	return fallback

func _refresh_dynamic_labels() -> void:
	var ntype := str(node_data.get("type", ""))
	if ntype == "ai/state_machine" or ntype == "flow/switch_string":
		for op in node_def.get("outputs", []):
			var oname := str(op.name)
			if _out_labels.has(oname) and is_instance_valid(_out_labels[oname]):
				var lbl_r: Label = _out_labels[oname]
				var out_lbl := _resolve_dynamic_out_label(ntype, oname, str(op.label))
				lbl_r.text = ("▶ " + out_lbl).strip_edges() if str(op.type) == T.EXEC else out_lbl
	elif ntype == "ai/set_state":
		var bp_pfx := "🔴 " if (graph_model != null and graph_model.has_method("has_breakpoint") and bool(graph_model.call("has_breakpoint", node_id))) else ""
		title = "%sAI: State -> %s" % [bp_pfx, str(node_data.get("inputs", {}).get("new_state", "chase"))]
	elif ntype == "ai/memory_set":
		var bp_pfx := "🔴 " if (graph_model != null and graph_model.has_method("has_breakpoint") and bool(graph_model.call("has_breakpoint", node_id))) else ""
		title = "%sAI Remember: %s" % [bp_pfx, str(node_data.get("props", {}).get("key", "last_seen_pos"))]
	elif ntype == "ai/memory_get":
		var bp_pfx := "🔴 " if (graph_model != null and graph_model.has_method("has_breakpoint") and bool(graph_model.call("has_breakpoint", node_id))) else ""
		title = "%sAI Recall: %s" % [bp_pfx, str(node_data.get("props", {}).get("key", "last_seen_pos"))]

func _resolve_pin_type(pin: Dictionary) -> String:
	var ptype := str(pin.type)
	var ntype := str(node_data.get("type", ""))
	if (ntype == "var/get" or ntype == "var/set") and str(pin.name) == "value" and graph_model:
		var vn := str(node_data.get("props", {}).get("var_name", ""))
		var vdef: Dictionary = graph_model.find_variable(vn)
		if not vdef.is_empty():
			return str(vdef.get("type", T.VARIANT))
	return ptype

func _create_inline_input_editor(pin_name: String, pin_type: String, default_val: Variant) -> Control:
	if not node_data.has("inputs") or not (node_data["inputs"] is Dictionary):
		node_data["inputs"] = {}
	var inputs_dict: Dictionary = node_data["inputs"]
	var cur = inputs_dict.get(pin_name, default_val)
	match pin_type:
		T.FLOAT:
			var sb := SpinBox.new()
			var fval := float(cur) if cur != null else 0.0
			sb.min_value = -100000.0
			sb.max_value = 100000.0
			sb.step = 0.001 if ((absf(fval) > 0.0 and absf(fval) < 0.05) or pin_name.contains("sens") or pin_name.contains("width")) else 0.05
			sb.value = fval
			sb.custom_minimum_size = Vector2(78, 0)
			sb.value_changed.connect(func(v: float):
				node_data["inputs"][pin_name] = v
				data_changed.emit()
			)
			return sb
		T.INT:
			var sb := SpinBox.new()
			sb.min_value = -100000
			sb.max_value = 100000
			sb.step = 1
			sb.rounded = true
			sb.value = int(cur) if cur != null else 0
			sb.custom_minimum_size = Vector2(64, 0)
			sb.value_changed.connect(func(v: float):
				node_data["inputs"][pin_name] = int(v)
				data_changed.emit()
			)
			return sb
		T.BOOL:
			var cb := CheckBox.new()
			cb.button_pressed = bool(cur)
			cb.toggled.connect(func(v: bool):
				node_data["inputs"][pin_name] = v
				data_changed.emit()
			)
			return cb
		T.STRING:
			var le := LineEdit.new()
			le.text = str(cur) if cur != null else ""
			le.custom_minimum_size = Vector2(96, 0)
			le.text_changed.connect(func(v: String):
				node_data["inputs"][pin_name] = v
				_refresh_dynamic_labels()
				data_changed.emit()
			)
			return le
		T.VEC3:
			var arr := [0.0, 0.0, 0.0]
			if cur is Array and cur.size() >= 3:
				arr = [float(cur[0]), float(cur[1]), float(cur[2])]
			elif cur is Vector3:
				arr = [cur.x, cur.y, cur.z]
			return _create_vec_editor(pin_name, arr, ["X", "Y", "Z"], [Color(1.0, 0.45, 0.45), Color(0.45, 1.0, 0.55), Color(0.45, 0.72, 1.0)])
		T.VEC2:
			var arr := [0.0, 0.0]
			if cur is Array and cur.size() >= 2:
				arr = [float(cur[0]), float(cur[1])]
			elif cur is Vector2:
				arr = [cur.x, cur.y]
			return _create_vec_editor(pin_name, arr, ["X", "Y"], [Color(1.0, 0.45, 0.45), Color(0.45, 1.0, 0.55)])
		T.COLOR:
			var cp := ColorPickerButton.new()
			cp.custom_minimum_size = Vector2(46, 22)
			var c := Color.WHITE
			if cur is Array and cur.size() >= 4:
				c = Color(float(cur[0]), float(cur[1]), float(cur[2]), float(cur[3]))
			elif cur is Color:
				c = cur
			cp.color = c
			cp.color_changed.connect(func(nc: Color):
				node_data["inputs"][pin_name] = [nc.r, nc.g, nc.b, nc.a]
				data_changed.emit()
			)
			return cp
	return null

func _create_vec_editor(pin_name: String, initial_vals: Array, labels: Array, colors: Array) -> HBoxContainer:
	var box := HBoxContainer.new()
	box.add_theme_constant_override("separation", 3)
	var vals := initial_vals.duplicate()
	for i in vals.size():
		var ax_lbl := Label.new()
		ax_lbl.text = str(labels[i])
		ax_lbl.add_theme_font_size_override("font_size", 10)
		ax_lbl.add_theme_color_override("font_color", colors[i])
		box.add_child(ax_lbl)

		var sb := SpinBox.new()
		sb.min_value = -10000.0
		sb.max_value = 10000.0
		sb.step = 0.25
		sb.value = float(vals[i])
		sb.custom_minimum_size = Vector2(54, 0)
		var axis_idx := i
		sb.value_changed.connect(func(v: float):
			var cur_arr = node_data["inputs"].get(pin_name, vals.duplicate())
			if not (cur_arr is Array) or cur_arr.size() < vals.size():
				cur_arr = vals.duplicate()
			cur_arr[axis_idx] = v
			node_data["inputs"][pin_name] = cur_arr
			data_changed.emit()
		)
		box.add_child(sb)
	return box

func _create_prop_editor(ps: Dictionary) -> Control:
	if not node_data.has("props") or not (node_data["props"] is Dictionary):
		node_data["props"] = {}
	var pname := str(ps.name)
	var ptype := str(ps.type)
	var props_dict: Dictionary = node_data["props"]
	var cur = props_dict.get(pname, ps.get("default"))

	match ptype:
		"var_ref":
			var opt := OptionButton.new()
			var sel_idx := 0
			var names: Array[String] = []
			if graph_model:
				for v in graph_model.variables:
					names.append(str(v.get("name", "")))
			if names.is_empty():
				opt.add_item("(no variables)")
				opt.disabled = true
			else:
				for i in names.size():
					opt.add_item(names[i])
					if names[i] == str(cur):
						sel_idx = i
				opt.selected = sel_idx
				if str(cur).is_empty():
					node_data["props"][pname] = names[0]
				opt.item_selected.connect(func(idx: int):
					node_data["props"][pname] = opt.get_item_text(idx)
					call_deferred("rebuild")
					data_changed.emit()
				)
			return opt
		"enum":
			var opt := OptionButton.new()
			var opts: Array = ps.get("options", [])
			var sel := 0
			for i in opts.size():
				opt.add_item(str(opts[i]))
				if str(opts[i]) == str(cur):
					sel = i
			opt.selected = sel
			opt.item_selected.connect(func(idx: int):
				node_data["props"][pname] = opt.get_item_text(idx)
				data_changed.emit()
			)
			return opt
		"float":
			var sb := SpinBox.new()
			var fval := float(cur) if cur != null else 0.0
			sb.min_value = -100000.0
			sb.max_value = 100000.0
			sb.step = 0.001 if ((absf(fval) > 0.0 and absf(fval) < 0.05) or pname.contains("sens") or pname.contains("width")) else 0.05
			sb.value = fval
			sb.value_changed.connect(func(v: float):
				node_data["props"][pname] = v
				data_changed.emit()
			)
			return sb
		"int":
			var sb := SpinBox.new()
			sb.min_value = -100000
			sb.max_value = 100000
			sb.step = 1
			sb.rounded = true
			sb.value = int(cur) if cur != null else 0
			sb.value_changed.connect(func(v: float):
				node_data["props"][pname] = int(v)
				data_changed.emit()
			)
			return sb
		"bool":
			var cb := CheckBox.new()
			cb.button_pressed = bool(cur)
			cb.toggled.connect(func(v: bool):
				node_data["props"][pname] = v
				data_changed.emit()
			)
			return cb
		_:
			var le := LineEdit.new()
			le.text = str(cur) if cur != null else ""
			le.custom_minimum_size = Vector2(120, 0)
			le.text_changed.connect(func(v: String):
				node_data["props"][pname] = v
				_refresh_dynamic_labels()
				data_changed.emit()
			)
			return le

func get_input_port_name(port_idx: int) -> String:
	return input_port_names[port_idx] if port_idx >= 0 and port_idx < input_port_names.size() else ""

func get_output_port_name(port_idx: int) -> String:
	return output_port_names[port_idx] if port_idx >= 0 and port_idx < output_port_names.size() else ""

func get_nf_input_port_type(port_idx: int) -> String:
	return input_port_types[port_idx] if port_idx >= 0 and port_idx < input_port_types.size() else T.VARIANT

func get_nf_output_port_type(port_idx: int) -> String:
	return output_port_types[port_idx] if port_idx >= 0 and port_idx < output_port_types.size() else T.VARIANT

func find_input_port_index(port_name: String) -> int:
	return input_port_names.find(port_name)

func find_output_port_index(port_name: String) -> int:
	return output_port_names.find(port_name)

func is_output_exec(port_idx: int) -> bool:
	return port_idx >= 0 and port_idx < output_port_types.size() and output_port_types[port_idx] == T.EXEC

func is_input_exec(port_idx: int) -> bool:
	return port_idx >= 0 and port_idx < input_port_types.size() and input_port_types[port_idx] == T.EXEC

@tool
extends GraphNode
## Visual GraphNode widget for NodeForge Shader Studio:
## - Supports compact Reroute dot (`•`) nodes
## - Blender-style `[👁]` Solo Preview toggle right on every node!
## - Inline ColorPickerButton, Float SpinBox, Vec2/Vec3 editors, and live Uniform selector

const ST = preload("res://addons/nodeforge/shader/shader_types.gd")
const Registry = preload("res://addons/nodeforge/shader/shader_registry.gd")

signal data_changed()
signal solo_preview_toggled(node_id: int)

var node_id: int = 0
var node_data: Dictionary = {}
var node_def: Dictionary = {}
var shader_model: RefCounted = null
var is_solo_active: bool = false

var input_port_names: Array[String] = []
var output_port_names: Array[String] = []
var input_port_types: Array[String] = []
var output_port_types: Array[String] = []

func setup(p_node_data: Dictionary, p_shader_model: RefCounted, p_is_solo: bool = false) -> void:
	node_data = p_node_data
	node_id = int(p_node_data.get("id", 0))
	shader_model = p_shader_model
	is_solo_active = p_is_solo
	name = "NFSNode_%d" % node_id
	node_def = Registry.get_def(str(p_node_data.get("type", "")))
	var pos_arr = p_node_data.get("pos", [0.0, 0.0])
	if pos_arr is Array and pos_arr.size() >= 2:
		position_offset = Vector2(float(pos_arr[0]), float(pos_arr[1]))
	resizable = false
	_apply_style()
	rebuild()

func _apply_style() -> void:
	var ntype := str(node_data.get("type", ""))
	var accent: Color = node_def.get("color", Color(0.28, 0.34, 0.46))
	var is_fx := str(node_def.get("badge", "")) in ["SMART FX", "OUTPUT", "2D OUTPUT", "POST-FX", "2D FX", "SKY FX", "SKY OUTPUT", "PARTICLES", "PARTICLE FX"]

	var sb_title := StyleBoxFlat.new()
	sb_title.bg_color = Color(0.92, 0.68, 0.12) if is_solo_active else accent
	sb_title.corner_radius_top_left = 7
	sb_title.corner_radius_top_right = 7
	sb_title.content_margin_left = 8 if ntype == "util/reroute" else 10
	sb_title.content_margin_right = 8 if ntype == "util/reroute" else 10
	sb_title.content_margin_top = 3 if ntype == "util/reroute" else 6
	sb_title.content_margin_bottom = 3 if ntype == "util/reroute" else 6
	add_theme_stylebox_override("titlebar", sb_title)

	var sb_sel := sb_title.duplicate()
	sb_sel.bg_color = sb_title.bg_color.lightened(0.20)
	add_theme_stylebox_override("titlebar_selected", sb_sel)

	var sb_panel := StyleBoxFlat.new()
	sb_panel.bg_color = Color(0.11, 0.12, 0.16, 0.97)
	sb_panel.border_color = Color(1.0, 0.84, 0.22) if is_solo_active else (accent.lightened(0.18) if is_fx else Color(0.26, 0.30, 0.38, 0.9))
	sb_panel.set_border_width_all(2 if (is_fx or is_solo_active) else 1)
	sb_panel.corner_radius_bottom_left = 7
	sb_panel.corner_radius_bottom_right = 7
	sb_panel.content_margin_left = 6 if ntype == "util/reroute" else 10
	sb_panel.content_margin_right = 6 if ntype == "util/reroute" else 10
	sb_panel.content_margin_top = 4 if ntype == "util/reroute" else 8
	sb_panel.content_margin_bottom = 4 if ntype == "util/reroute" else 8
	add_theme_stylebox_override("panel", sb_panel)

	var sb_panel_sel := sb_panel.duplicate()
	sb_panel_sel.border_color = Color(0.35, 0.90, 1.0, 1.0)
	sb_panel_sel.set_border_width_all(2)
	add_theme_stylebox_override("panel_selected", sb_panel_sel)

func rebuild() -> void:
	for ch in get_children():
		remove_child(ch)
		ch.queue_free()
	clear_all_slots()
	input_port_names.clear()
	output_port_names.clear()
	input_port_types.clear()
	output_port_types.clear()

	if node_def.is_empty():
		title = "Unknown"
		return

	var ntype := str(node_data.get("type", ""))
	if ntype == "util/reroute":
		title = "•"
		var dot_row := Control.new()
		dot_row.custom_minimum_size = Vector2(36, 16)
		add_child(dot_row)
		input_port_names.append("in")
		input_port_types.append(ST.ANY)
		output_port_names.append("out")
		output_port_types.append(ST.ANY)
		set_slot(0, true, ST.slot_id(ST.ANY), ST.port_color(ST.ANY), true, ST.slot_id(ST.ANY), ST.port_color(ST.ANY))
		return

	var base_title := str(node_def.get("title", "Shader Node"))
	var badge := str(node_def.get("badge", ""))
	var desc := str(node_def.get("desc", ""))
	title = ("★ " + base_title) if badge == "SMART FX" else base_title
	if ntype == "in/uniform":
		var un := str(node_data.get("props", {}).get("uniform_name", ""))
		if not un.is_empty():
			title = "Param: %s" % un
	if is_solo_active:
		title = "[SOLO] " + title
	tooltip_text = desc if not desc.is_empty() else base_title

	var in_pins: Array = node_def.get("inputs", [])
	var out_pins: Array = node_def.get("outputs", [])
	var row_count := maxi(in_pins.size(), out_pins.size())
	var slot_idx := 0

	for i in row_count:
		var hbox := HBoxContainer.new()
		hbox.custom_minimum_size = Vector2(205, 26)
		hbox.add_theme_constant_override("separation", 10)

		var has_in := i < in_pins.size()
		var has_out := i < out_pins.size()
		var in_t := ST.ANY
		var out_t := ST.ANY

		if has_in:
			var ip: Dictionary = in_pins[i]
			in_t = _resolve_pin_type(ip)
			input_port_names.append(str(ip.name))
			input_port_types.append(in_t)
			var left_b := HBoxContainer.new()
			left_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			left_b.add_theme_constant_override("separation", 6)
			var lbl := Label.new()
			lbl.text = str(ip.label)
			lbl.tooltip_text = ST.friendly(in_t)
			lbl.add_theme_font_size_override("font_size", 12)
			left_b.add_child(lbl)

			var skip_inline := str(ip.name) in ["uv", "vertex_offset", "bump_height", "normal_map", "backlight", "ao", "specular", "clearcoat", "normal_depth", "anisotropy", "rim", "sss_strength", "fog", "discard_mask", "velocity", "incident", "normal", "nref"]
			if shader_model and shader_model.get_input_connection(node_id, str(ip.name)).is_empty() and not skip_inline:
				var ed := _create_inline_editor(str(ip.name), in_t, ip.get("default"))
				if ed:
					left_b.add_child(ed)
			hbox.add_child(left_b)
		else:
			var sp := Control.new()
			sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			hbox.add_child(sp)

		if has_out:
			var op: Dictionary = out_pins[i]
			out_t = _resolve_pin_type(op)
			output_port_names.append(str(op.name))
			output_port_types.append(out_t)
			var lbl_r := Label.new()
			lbl_r.text = str(op.label)
			lbl_r.tooltip_text = ST.friendly(out_t)
			lbl_r.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			lbl_r.add_theme_font_size_override("font_size", 12)
			hbox.add_child(lbl_r)

		add_child(hbox)
		set_slot(slot_idx, has_in, ST.slot_id(in_t), ST.port_color(in_t), has_out, ST.slot_id(out_t), ST.port_color(out_t))
		slot_idx += 1

	# Properties
	for ps in node_def.get("props", []):
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		var lbl := Label.new()
		lbl.text = str(ps.label) + ":"
		lbl.add_theme_font_size_override("font_size", 11)
		lbl.modulate = Color(0.80, 0.86, 0.94)
		row.add_child(lbl)
		var ctrl := _create_prop_editor(ps)
		if ctrl:
			ctrl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(ctrl)
		add_child(row)
		set_slot(slot_idx, false, 0, Color.WHITE, false, 0, Color.WHITE)
		slot_idx += 1

	# Blender-style Solo Preview button on any node with outputs!
	if not out_pins.is_empty():
		var foot := HBoxContainer.new()
		var btn_solo := Button.new()
		btn_solo.text = "● Soloing (Click to Exit)" if is_solo_active else "● Solo Preview"
		btn_solo.tooltip_text = "Inspect THIS node's output alone on the 3D sphere (like Blender Node Wrangler!)"
		btn_solo.add_theme_font_size_override("font_size", 10)
		btn_solo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn_solo.pressed.connect(func(): solo_preview_toggled.emit(node_id))
		foot.add_child(btn_solo)
		add_child(foot)
		set_slot(slot_idx, false, 0, Color.WHITE, false, 0, Color.WHITE)

func _resolve_pin_type(pin: Dictionary) -> String:
	var pt := str(pin.type)
	if str(node_data.get("type", "")) == "in/uniform" and shader_model:
		var un := str(node_data.get("props", {}).get("uniform_name", ""))
		var udef: Dictionary = shader_model.find_uniform(un)
		if not udef.is_empty():
			return str(udef.get("type", ST.FLOAT))
	return pt

func _create_inline_editor(pin_name: String, pin_type: String, default_val: Variant) -> Control:
	if not node_data.has("inputs") or not (node_data["inputs"] is Dictionary):
		node_data["inputs"] = {}
	var cur = node_data["inputs"].get(pin_name, default_val)
	match pin_type:
		ST.FLOAT, ST.ANY:
			var sb := SpinBox.new()
			var fval := float(cur) if (cur is float or cur is int) else 0.0
			sb.min_value = -1000.0
			sb.max_value = 1000.0
			sb.step = 0.001 if ((absf(fval) > 0.0 and absf(fval) < 0.05) or pin_name.contains("width")) else 0.05
			sb.value = fval
			sb.custom_minimum_size = Vector2(76, 0)
			sb.value_changed.connect(func(v: float):
				node_data["inputs"][pin_name] = v
				data_changed.emit()
			)
			return sb
		ST.COLOR:
			var cp := ColorPickerButton.new()
			cp.custom_minimum_size = Vector2(46, 22)
			var c := Color.WHITE
			if cur is Array and cur.size() >= 3:
				c = Color(float(cur[0]), float(cur[1]), float(cur[2]), float(cur[3]) if cur.size() >= 4 else 1.0)
			cp.color = c
			cp.color_changed.connect(func(nc: Color):
				node_data["inputs"][pin_name] = [nc.r, nc.g, nc.b, nc.a]
				data_changed.emit()
			)
			return cp
	return null

func _create_prop_editor(ps: Dictionary) -> Control:
	if not node_data.has("props") or not (node_data["props"] is Dictionary):
		node_data["props"] = {}
	var pname := str(ps.name)
	var ptype := str(ps.type)
	var cur = node_data["props"].get(pname, ps.get("default"))
	match ptype:
		"color":
			var cp := ColorPickerButton.new()
			cp.custom_minimum_size = Vector2(80, 24)
			var c := Color.WHITE
			if cur is Array and cur.size() >= 3:
				c = Color(float(cur[0]), float(cur[1]), float(cur[2]), float(cur[3]) if cur.size() >= 4 else 1.0)
			cp.color = c
			cp.color_changed.connect(func(nc: Color):
				node_data["props"][pname] = [nc.r, nc.g, nc.b, nc.a]
				data_changed.emit()
			)
			return cp
		"float":
			var sb := SpinBox.new()
			var fval := float(cur) if cur != null else 0.0
			sb.min_value = -1000.0
			sb.max_value = 1000.0
			sb.step = 0.001 if ((absf(fval) > 0.0 and absf(fval) < 0.05) or pname.contains("width")) else 0.05
			sb.value = fval
			sb.value_changed.connect(func(v: float):
				node_data["props"][pname] = v
				data_changed.emit()
			)
			return sb
		"uniform_ref":
			var opt := OptionButton.new()
			var names: Array[String] = []
			if shader_model:
				for u in shader_model.uniforms:
					names.append(str(u.get("name", "")))
			if names.is_empty():
				opt.add_item("(no parameters)")
				opt.disabled = true
			else:
				var sel := 0
				for i in names.size():
					opt.add_item(names[i])
					if names[i] == str(cur): sel = i
				opt.selected = sel
				if str(cur).is_empty():
					node_data["props"][pname] = names[0]
				opt.item_selected.connect(func(idx: int):
					node_data["props"][pname] = opt.get_item_text(idx)
					call_deferred("rebuild")
					data_changed.emit()
				)
			return opt
		_:
			var le := LineEdit.new()
			le.text = str(cur) if cur != null else ""
			le.text_changed.connect(func(v: String):
				node_data["props"][pname] = v
				data_changed.emit()
			)
			return le

func get_input_port_name(port_idx: int) -> String:
	return input_port_names[port_idx] if port_idx >= 0 and port_idx < input_port_names.size() else ""

func get_output_port_name(port_idx: int) -> String:
	return output_port_names[port_idx] if port_idx >= 0 and port_idx < output_port_names.size() else ""

func get_nf_input_port_type(port_idx: int) -> String:
	return input_port_types[port_idx] if port_idx >= 0 and port_idx < input_port_types.size() else ST.ANY

func get_nf_output_port_type(port_idx: int) -> String:
	return output_port_types[port_idx] if port_idx >= 0 and port_idx < output_port_types.size() else ST.ANY

func find_input_port_index(port_name: String) -> int:
	return input_port_names.find(port_name)

func find_output_port_index(port_name: String) -> int:
	return output_port_names.find(port_name)

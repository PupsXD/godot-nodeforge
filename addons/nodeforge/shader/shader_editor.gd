@tool
extends Control
## NodeForge Shader Studio — Visual 3D Shader Editor for Humans.
## - Live interactive 3D Material Preview (Sphere/Cube/Torus/Capsule/Plane + ACES Bloom)
## - Blender-style Solo Node Preview (click 👁 on ANY node to inspect it alone!)
## - Smart FX blocks (Fresnel Rim, Hologram, Dissolve, Pulse, Water, Cyber Grid, Toon)
## - Smart Context Drop, Reroutes, Undo/Redo, Duplicate, Group-Frame drag, Apply to Selected Mesh!

const Compat = preload("res://addons/nodeforge/core/compat.gd")
const ST = preload("res://addons/nodeforge/shader/shader_types.gd")
const ShaderModel = preload("res://addons/nodeforge/shader/shader_model.gd")
const ShaderRegistry = preload("res://addons/nodeforge/shader/shader_registry.gd")
const ShaderTemplates = preload("res://addons/nodeforge/shader/shader_templates.gd")
const ShaderCompiler = preload("res://addons/nodeforge/shader/shader_compiler.gd")
const ShaderNodeWidget = preload("res://addons/nodeforge/shader/shader_node_widget.gd")
const ShaderSearchPopup = preload("res://addons/nodeforge/shader/shader_search_popup.gd")
const PreviewViewport = preload("res://addons/nodeforge/shader/shader_preview_viewport.gd")
const NFTheme = preload("res://addons/nodeforge/editor/nf_theme.gd")

const MAX_UNDO := 60

var plugin: EditorPlugin = null
var current_shader: RefCounted = null
var _widgets: Dictionary = {} # node_id -> ShaderNodeWidget
var _group_frames: Dictionary = {} # group_id -> GraphFrame
var _solo_node_id: int = -1
var _pending_spawn_pos: Vector2 = Vector2(260, 160)
var _pending_wire: Dictionary = {}
var _suppress_signals: bool = false
var _pro_mode: bool = false
var _undo_stack: Array = []
var _redo_stack: Array = []
var _fit_frames_left: int = 0

# UI controls
var _shader_list: ItemList
var _uniform_box: VBoxContainer
var _graph_edit: GraphEdit
var _preview_vp: VBoxContainer
var _code_box: VBoxContainer
var _code_edit: CodeEdit
var _status_lbl: Label
var _btn_undo: Button
var _btn_redo: Button
var _btn_code: Button
var _type_opt: OptionButton
var _render_opt: OptionButton
var _cull_cb: CheckBox
var _new_u_name: LineEdit
var _new_u_type: OptionButton
var _search_popup: PopupPanel

# Dialogs
var _tpl_dialog: ConfirmationDialog
var _tpl_list: ItemList
var _tpl_desc: Label
var _tpl_name: LineEdit
var _group_dialog: ConfirmationDialog
var _group_title: LineEdit
var _node_ctx_menu: PopupMenu
var _ctx_node_id: int = -1

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	_build_ui()
	_refresh_project_shaders()
	if _shader_list.item_count > 0:
		var pick := 0
		for i in _shader_list.item_count:
			if str(_shader_list.get_item_text(i)).begins_with("cyber_shield"):
				pick = i
				break
		_shader_list.select(pick)
		_open_shader_file(str(_shader_list.get_item_metadata(pick)))
	else:
		_load_shader_model(ShaderTemplates.create_from_template("forcefield_shield", "cyber_shield_fx"))

func _shortcut_input(event: InputEvent) -> void:
	if not visible or not (event is InputEventKey) or not event.pressed or event.echo:
		return
	var ke := event as InputEventKey
	if ke.ctrl_pressed:
		if ke.keycode == KEY_Z:
			if ke.shift_pressed: redo()
			else: undo()
			accept_event()
		elif ke.keycode == KEY_Y:
			redo()
			accept_event()
		elif ke.keycode == KEY_S:
			save_and_compile_current()
			accept_event()
		elif ke.keycode == KEY_D:
			duplicate_selected_nodes()
			accept_event()
		elif ke.keycode == KEY_G:
			_open_group_dialog()
			accept_event()
	elif ke.shift_pressed and ke.keycode == KEY_A:
		_open_quick_search()
		accept_event()
	elif not ke.ctrl_pressed and not ke.alt_pressed and not ke.shift_pressed and ke.keycode == KEY_F:
		var fo := get_viewport().gui_get_focus_owner()
		if not (fo is LineEdit or fo is TextEdit or fo is CodeEdit):
			fit_view()
			accept_event()

func _build_ui() -> void:
	var root_vb := VBoxContainer.new()
	root_vb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root_vb.add_theme_constant_override("separation", 0)
	add_child(root_vb)

	# --- TOOLBAR ---
	var tb_panel := NFTheme.make_toolbar_panel()
	root_vb.add_child(tb_panel)
	var tb := HBoxContainer.new()
	tb.add_theme_constant_override("separation", 6)
	tb_panel.add_child(tb)

	var btn_add := Button.new()
	btn_add.text = "+ Node"
	btn_add.tooltip_text = "Add a shader node (Shift+A, right-click, or drag any wire onto empty space!)"
	btn_add.pressed.connect(_open_quick_search)
	tb.add_child(btn_add)

	var btn_tpl := Button.new()
	btn_tpl.text = "+ Preset"
	btn_tpl.tooltip_text = "Start from 34 ready-made FX shaders across all 5 modes"
	btn_tpl.pressed.connect(_open_tpl_dialog)
	tb.add_child(btn_tpl)

	var sh_canvas_menu := MenuButton.new()
	sh_canvas_menu.text = "Canvas ▾"
	sh_canvas_menu.flat = false
	NFTheme.style_ghost_button(sh_canvas_menu, 9, 5)
	var scp := sh_canvas_menu.get_popup()
	scp.add_item("Add Reroute Dot (•)", 1)
	scp.add_item("Wrap Selected in Group (Ctrl+G)", 2)
	scp.add_item("Fit View (F)", 3)
	scp.id_pressed.connect(func(id: int):
		match id:
			1:
				_pending_wire.clear()
				_pending_spawn_pos = (_graph_edit.scroll_offset + _graph_edit.size * 0.4) / maxf(0.25, _graph_edit.zoom)
				_on_node_chosen("util/reroute")
			2: _open_group_dialog()
			3: fit_view()
	)
	tb.add_child(sh_canvas_menu)

	_btn_undo = Button.new()
	_btn_undo.text = "↶"
	_btn_undo.disabled = true
	NFTheme.style_ghost_button(_btn_undo, 7, 4)
	_btn_undo.pressed.connect(undo)
	tb.add_child(_btn_undo)

	_btn_redo = Button.new()
	_btn_redo.text = "↷"
	_btn_redo.disabled = true
	NFTheme.style_ghost_button(_btn_redo, 7, 4)
	_btn_redo.pressed.connect(redo)
	tb.add_child(_btn_redo)

	tb.add_child(VSeparator.new())

	_type_opt = OptionButton.new()
	_type_opt.add_item("3D Material")
	_type_opt.add_item("2D Sprite")
	_type_opt.add_item("Post-FX")
	_type_opt.add_item("3D Sky")
	_type_opt.add_item("GPU Particles")
	_type_opt.tooltip_text = "Switch shader mode across ALL 5 Godot 4 types"
	_type_opt.item_selected.connect(_on_shader_type_changed)
	tb.add_child(_type_opt)

	_render_opt = OptionButton.new()
	_render_opt.add_item("Opaque")
	_render_opt.add_item("Transparent")
	_render_opt.add_item("Additive Glow")
	_render_opt.add_item("Unshaded")
	_render_opt.add_item("Transparent Unshaded")
	_render_opt.item_selected.connect(func(idx: int):
		if _suppress_signals or current_shader == null: return
		_push_undo()
		current_shader.render_mode = ST.RENDER_MODES[idx]
		_recompile_and_preview()
	)
	tb.add_child(_render_opt)

	_cull_cb = CheckBox.new()
	_cull_cb.text = "2-Sided"
	_cull_cb.tooltip_text = "Render both front and back faces"
	_cull_cb.toggled.connect(func(on: bool):
		if _suppress_signals or current_shader == null: return
		_push_undo()
		current_shader.cull_mode = "disabled" if on else "back"
		_recompile_and_preview()
	)
	tb.add_child(_cull_cb)

	tb.add_child(VSeparator.new())

	var btn_save := Button.new()
	btn_save.text = "▶ Save .gdshader"
	btn_save.tooltip_text = "Save shader graph and compile native .gdshader (Ctrl+S)"
	NFTheme.style_primary_button(btn_save)
	btn_save.pressed.connect(save_and_compile_current)
	tb.add_child(btn_save)

	var btn_tres := Button.new()
	btn_tres.text = ".tres"
	btn_tres.tooltip_text = "Export drag-and-drop ShaderMaterial (.tres) with current parameter values!"
	btn_tres.pressed.connect(save_material_tres)
	tb.add_child(btn_tres)

	var btn_apply := Button.new()
	btn_apply.text = "Apply"
	btn_apply.tooltip_text = "Compile and apply a ShaderMaterial directly onto the selected node in Godot!"
	btn_apply.pressed.connect(apply_to_selected_mesh)
	tb.add_child(btn_apply)

	_btn_code = Button.new()
	_btn_code.toggle_mode = true
	_btn_code.button_pressed = false
	_btn_code.text = "</> GLSL"
	_btn_code.tooltip_text = "Show or hide compiled .gdshader code below the 3D preview"
	NFTheme.style_pill_toggle(_btn_code, Color(0.22, 0.19, 0.34, 1.0), Color(0.68, 0.56, 1.0, 0.9))
	_btn_code.toggled.connect(func(on: bool):
		if _code_box:
			_code_box.visible = on
	)
	tb.add_child(_btn_code)

	_status_lbl = Label.new()
	_status_lbl.text = "Ready"
	_status_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_status_lbl.clip_text = true
	_status_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_status_lbl.add_theme_font_size_override("font_size", 11)
	_status_lbl.add_theme_color_override("font_color", NFTheme.ACCENT_GREEN)
	tb.add_child(_status_lbl)

	# --- MAIN 3-PANE LAYOUT ---
	var main_split := HSplitContainer.new()
	main_split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_vb.add_child(main_split)

	# LEFT: Project Shaders + Uniform Parameters
	var left_panel := NFTheme.make_sidebar_panel(252.0)
	main_split.add_child(left_panel)
	var left_vb := VBoxContainer.new()
	left_vb.add_theme_constant_override("separation", 8)
	left_panel.add_child(left_vb)

	var s_hdr := HBoxContainer.new()
	var lbl_s := NFTheme.make_section_header("Shader Graphs", Color(0.82, 0.62, 1.0))
	lbl_s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s_hdr.add_child(lbl_s)
	var btn_ref := Button.new()
	btn_ref.text = "↻"
	btn_ref.tooltip_text = "Refresh Shaders"
	NFTheme.style_ghost_button(btn_ref, 6, 1)
	btn_ref.pressed.connect(_refresh_project_shaders)
	s_hdr.add_child(btn_ref)
	left_vb.add_child(s_hdr)

	_shader_list = ItemList.new()
	_shader_list.custom_minimum_size = Vector2(0, 148)
	_shader_list.item_selected.connect(func(idx: int):
		_open_shader_file(str(_shader_list.get_item_metadata(idx)))
	)
	left_vb.add_child(_shader_list)

	left_vb.add_child(HSeparator.new())

	left_vb.add_child(NFTheme.make_section_header("Shader Parameters", Color(1.0, 0.84, 0.45)))

	var add_u := HBoxContainer.new()
	add_u.add_theme_constant_override("separation", 4)
	_new_u_name = LineEdit.new()
	_new_u_name.placeholder_text = "Param..."
	_new_u_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_new_u_name.text_submitted.connect(func(_t): _on_add_uniform())
	add_u.add_child(_new_u_name)
	_new_u_type = OptionButton.new()
	_new_u_type.custom_minimum_size = Vector2(72, 0)
	for ut in ST.UNIFORM_TYPES:
		_new_u_type.add_item(ut)
	add_u.add_child(_new_u_type)
	var btn_add_u := Button.new()
	btn_add_u.text = "+"
	btn_add_u.tooltip_text = "Add shader parameter"
	btn_add_u.pressed.connect(_on_add_uniform)
	add_u.add_child(btn_add_u)
	left_vb.add_child(add_u)

	var u_scroll := ScrollContainer.new()
	u_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_uniform_box = VBoxContainer.new()
	_uniform_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_uniform_box.add_theme_constant_override("separation", 6)
	u_scroll.add_child(_uniform_box)
	left_vb.add_child(u_scroll)

	# CENTER + RIGHT (GraphEdit + Live 3D Material Preview / Optional GLSL Code)
	var right_split := HSplitContainer.new()
	right_split.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	main_split.add_child(right_split)

	var canvas_vb := VBoxContainer.new()
	canvas_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	canvas_vb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	canvas_vb.add_theme_constant_override("separation", 2)
	right_split.add_child(canvas_vb)

	_graph_edit = GraphEdit.new()
	_graph_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_graph_edit.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_graph_edit.right_disconnects = true
	_graph_edit.show_grid = true
	_graph_edit.snapping_enabled = true
	_graph_edit.snapping_distance = 20
	if _graph_edit.has_method("set_connection_lines_thickness"):
		_graph_edit.set_connection_lines_thickness(3.0)
	if _graph_edit.has_method("set_show_minimap_button"):
		_graph_edit.set_show_minimap_button(true)
	ST.register_connections(_graph_edit)
	_graph_edit.connection_request.connect(_on_connection_request)
	_graph_edit.disconnection_request.connect(_on_disconnection_request)
	_graph_edit.delete_nodes_request.connect(_on_delete_nodes_request)
	_graph_edit.popup_request.connect(_on_popup_request)
	if _graph_edit.has_signal("connection_to_empty"):
		_graph_edit.connection_to_empty.connect(_on_connection_to_empty)
	if _graph_edit.has_signal("connection_from_empty"):
		_graph_edit.connection_from_empty.connect(_on_connection_from_empty)
	if _graph_edit.has_signal("duplicate_nodes_request"):
		_graph_edit.duplicate_nodes_request.connect(duplicate_selected_nodes)
	if _graph_edit.has_signal("begin_node_move"):
		_graph_edit.begin_node_move.connect(_push_undo)
	if _graph_edit.has_signal("end_node_move"):
		_graph_edit.end_node_move.connect(_sync_frame_rects)
	_graph_edit.gui_input.connect(_on_graph_gui_input)
	canvas_vb.add_child(_graph_edit)

	var tip := Label.new()
	tip.text = "  Tip: Click 'Solo Preview' on ANY node to inspect it alone in 3D  •  Double-click wire -> Insert Reroute Dot  •  F Fit View  •  Float & Color auto-convert!"
	tip.add_theme_font_size_override("font_size", 11)
	tip.modulate = Color(0.76, 0.80, 0.94)
	canvas_vb.add_child(tip)

	# RIGHT PANE: Live 3D Material Preview + Collapsible GLSL Code
	var right_vb := VBoxContainer.new()
	right_vb.custom_minimum_size = Vector2(340, 0)
	right_vb.add_theme_constant_override("separation", 6)
	right_split.add_child(right_vb)
	right_split.split_offset = -360

	_preview_vp = PreviewViewport.new()
	_preview_vp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_preview_vp.exit_solo_requested.connect(func():
		_solo_node_id = -1
		_rebuild_canvas()
		_recompile_and_preview()
	)
	right_vb.add_child(_preview_vp)

	_code_box = VBoxContainer.new()
	_code_box.visible = false
	_code_box.custom_minimum_size = Vector2(0, 220)
	_code_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_vb.add_child(_code_box)

	var lbl_c := Label.new()
	lbl_c.text = "Live Compiled GDShader (.gdshader)"
	lbl_c.add_theme_color_override("font_color", Color(1.0, 0.84, 0.42))
	_code_box.add_child(lbl_c)

	_code_edit = CodeEdit.new()
	_code_edit.editable = false
	_code_edit.gutters_draw_line_numbers = true
	_code_edit.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_code_edit.add_theme_font_size_override("font_size", 11)
	_code_box.add_child(_code_edit)

	# Search Popup & Dialogs
	_search_popup = ShaderSearchPopup.new()
	_search_popup.node_chosen.connect(_on_node_chosen)
	add_child(_search_popup)

	_build_tpl_dialog()

	_group_dialog = ConfirmationDialog.new()
	_group_dialog.title = "Add Shader Comment Group"
	_group_title = LineEdit.new()
	_group_title.placeholder_text = "e.g. Rim Glow & Energy Cells"
	_group_dialog.add_child(_group_title)
	_group_dialog.confirmed.connect(_on_confirm_group)
	add_child(_group_dialog)

	_node_ctx_menu = PopupMenu.new()
	_node_ctx_menu.add_item("● Toggle Solo Preview", 1)
	_node_ctx_menu.add_item("Duplicate Node (Ctrl+D)", 2)
	_node_ctx_menu.add_item("Disconnect All Wires", 3)
	_node_ctx_menu.add_item("Wrap Selected in Group (Ctrl+G)", 4)
	_node_ctx_menu.add_separator()
	_node_ctx_menu.add_item("Delete Node", 5)
	_node_ctx_menu.id_pressed.connect(_on_node_ctx_action)
	add_child(_node_ctx_menu)

func _build_tpl_dialog() -> void:
	_tpl_dialog = ConfirmationDialog.new()
	_tpl_dialog.title = "New Shader From Starter Preset"
	_tpl_dialog.ok_button_text = "Create Shader"
	var vb := VBoxContainer.new()
	vb.custom_minimum_size = Vector2(470, 350)
	vb.add_theme_constant_override("separation", 8)
	_tpl_dialog.add_child(vb)

	var lbl := Label.new()
	lbl.text = "Pick an instant 3D Shader preset (tweak colors, noise & glow live in 3D!):"
	vb.add_child(lbl)

	_tpl_list = ItemList.new()
	_tpl_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	for t in ShaderTemplates.list_templates():
		var idx := _tpl_list.add_item(str(t.title))
		_tpl_list.set_item_metadata(idx, t)
	_tpl_list.item_selected.connect(func(i: int):
		var meta: Dictionary = _tpl_list.get_item_metadata(i)
		_tpl_desc.text = str(meta.get("desc", ""))
		_tpl_name.text = str(meta.get("default_name", "custom_shader"))
	)
	vb.add_child(_tpl_list)

	_tpl_desc = Label.new()
	_tpl_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tpl_desc.add_theme_font_size_override("font_size", 11)
	_tpl_desc.add_theme_color_override("font_color", Color(0.80, 0.90, 1.0))
	vb.add_child(_tpl_desc)

	var row := HBoxContainer.new()
	var ln := Label.new()
	ln.text = "Name:"
	row.add_child(ln)
	_tpl_name = LineEdit.new()
	_tpl_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(_tpl_name)
	vb.add_child(row)

	_tpl_dialog.confirmed.connect(_on_confirm_tpl)
	add_child(_tpl_dialog)

func _sync_frame_rects() -> void:
	if current_shader == null: return
	for grp in current_shader.groups:
		var gid := int(grp.get("id", 0))
		if _group_frames.has(gid) and is_instance_valid(_group_frames[gid]):
			var gf = _group_frames[gid]
			grp["pos"] = [snappedf(gf.position_offset.x, 1.0), snappedf(gf.position_offset.y, 1.0)]
			grp["size"] = [snappedf(gf.size.x, 1.0), snappedf(gf.size.y, 1.0)]

# --- UNDO / REDO ---
func _push_undo() -> void:
	if current_shader == null: return
	_sync_frame_rects()
	_undo_stack.append(current_shader.to_dict().duplicate(true))
	if _undo_stack.size() > MAX_UNDO: _undo_stack.pop_front()
	_redo_stack.clear()
	_sync_undo_btns()

func _sync_undo_btns() -> void:
	if _btn_undo: _btn_undo.disabled = _undo_stack.is_empty()
	if _btn_redo: _btn_redo.disabled = _redo_stack.is_empty()

func undo() -> bool:
	if current_shader == null or _undo_stack.is_empty(): return false
	_redo_stack.append(current_shader.to_dict().duplicate(true))
	current_shader.apply_dict(_undo_stack.pop_back())
	_reload_ui()
	_sync_undo_btns()
	return true

func redo() -> bool:
	if current_shader == null or _redo_stack.is_empty(): return false
	_undo_stack.append(current_shader.to_dict().duplicate(true))
	current_shader.apply_dict(_redo_stack.pop_back())
	_reload_ui()
	_sync_undo_btns()
	return true

func duplicate_selected_nodes() -> int:
	if current_shader == null: return 0
	var sel_ids: Array[int] = []
	for id in _widgets:
		var w: ShaderNodeWidget = _widgets[id]
		var wt := str(w.node_data.get("type", ""))
		if w.selected and not (wt in ["out/spatial", "out/canvas_item", "out/post_fx", "out/sky", "out/particles"]):
			sel_ids.append(int(id))
	if sel_ids.is_empty(): return 0
	_push_undo()
	var id_map := {}
	for oid in sel_ids:
		var orig: Dictionary = current_shader.find_node(oid)
		var p = orig.get("pos", [0.0, 0.0])
		var cl: Dictionary = current_shader.add_node(str(orig.type), Vector2(float(p[0]) + 40.0, float(p[1]) + 40.0), orig.get("props", {}), orig.get("inputs", {}))
		id_map[oid] = int(cl.id)
	for c in current_shader.connections.duplicate(true):
		if id_map.has(int(c.from_node)) and id_map.has(int(c.to_node)):
			current_shader.add_connection(int(id_map[int(c.from_node)]), str(c.from_port), int(id_map[int(c.to_node)]), str(c.to_port))
	_rebuild_canvas()
	_recompile_and_preview()
	return id_map.size()

func _refresh_project_shaders() -> void:
	_shader_list.clear()
	var found: Array[String] = []
	_scan_dir("res://", found)
	found.sort()
	for p in found:
		var idx := _shader_list.add_item(p.get_file())
		_shader_list.set_item_metadata(idx, p)
		_shader_list.set_item_tooltip(idx, p)

func _scan_dir(dir_path: String, out: Array[String]) -> void:
	var da := DirAccess.open(dir_path)
	if not da: return
	da.list_dir_begin()
	var fn := da.get_next()
	while not fn.is_empty():
		if fn.begins_with(".") or fn == "addons":
			fn = da.get_next()
			continue
		var full := dir_path.path_join(fn)
		if da.current_is_dir(): _scan_dir(full, out)
		elif fn.ends_with(".nfs.json"): out.append(full)
		fn = da.get_next()
	da.list_dir_end()

func _open_shader_file(path: String) -> void:
	var m = ShaderModel.load_from_file(path)
	if m: _load_shader_model(m)

func _process(_delta: float) -> void:
	if _fit_frames_left > 0 and visible:
		_fit_frames_left -= 1
		if _fit_frames_left == 0:
			fit_view()

func request_fit_view() -> void:
	_fit_frames_left = 2

func _load_shader_model(model: RefCounted) -> void:
	current_shader = model
	_solo_node_id = -1
	_undo_stack.clear()
	_redo_stack.clear()
	_sync_undo_btns()
	_reload_ui()
	request_fit_view()

func fit_view() -> void:
	if _graph_edit == null or _widgets.is_empty():
		return
	var min_p := Vector2(INF, INF)
	var max_p := Vector2(-INF, -INF)
	for id in _widgets:
		var w: ShaderNodeWidget = _widgets[id]
		if not is_instance_valid(w):
			continue
		var sz := Vector2(maxf(245.0, w.size.x), maxf(120.0, w.size.y))
		min_p.x = minf(min_p.x, w.position_offset.x)
		min_p.y = minf(min_p.y, w.position_offset.y)
		max_p.x = maxf(max_p.x, w.position_offset.x + sz.x)
		max_p.y = maxf(max_p.y, w.position_offset.y + sz.y)
	for gid in _group_frames:
		var gf = _group_frames[gid]
		if not is_instance_valid(gf):
			continue
		min_p.x = minf(min_p.x, gf.position_offset.x)
		min_p.y = minf(min_p.y, gf.position_offset.y)
		max_p.x = maxf(max_p.x, gf.position_offset.x + gf.size.x)
		max_p.y = maxf(max_p.y, gf.position_offset.y + gf.size.y)
	if min_p.x == INF:
		return
	var vp := _graph_edit.size
	if vp.x < 120.0 or vp.y < 120.0:
		vp = Vector2(960.0, 720.0)
	var span := (max_p - min_p).max(Vector2(200.0, 150.0))
	var z := clampf(minf((vp.x - 70.0) / span.x, (vp.y - 105.0) / span.y), 0.45, 1.0)
	_graph_edit.zoom = z
	var center := (min_p + max_p) * 0.5
	_graph_edit.scroll_offset = center * z - Vector2(vp.x * 0.5, vp.y * 0.5 + 18.0)

func _on_graph_gui_input(event: InputEvent) -> void:
	if current_shader == null or not (event is InputEventMouseButton):
		return
	var mb := event as InputEventMouseButton
	if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed and mb.double_click and _graph_edit.has_method("get_closest_connection_at_point"):
		var hit: Dictionary = _graph_edit.get_closest_connection_at_point(mb.position, 14.0)
		if hit.is_empty():
			return
		var fw := _find_widget(hit.get("from_node", &""))
		var tw := _find_widget(hit.get("to_node", &""))
		if not fw or not tw:
			return
		var fn := fw.get_output_port_name(int(hit.get("from_port", -1)))
		var tn := tw.get_input_port_name(int(hit.get("to_port", -1)))
		if fn.is_empty() or tn.is_empty():
			return
		_push_undo()
		current_shader.remove_connection(fw.node_id, fn, tw.node_id, tn)
		var spawn_pos := (_graph_edit.scroll_offset + mb.position) / maxf(0.25, _graph_edit.zoom) - Vector2(24.0, 18.0)
		var dot_nd: Dictionary = current_shader.add_node("util/reroute", spawn_pos)
		current_shader.add_connection(fw.node_id, fn, int(dot_nd.id), "in")
		current_shader.add_connection(int(dot_nd.id), "out", tw.node_id, tn)
		_rebuild_canvas()
		_recompile_and_preview()
		accept_event()

func _reload_ui() -> void:
	if current_shader == null: return
	_suppress_signals = true
	if _type_opt:
		var t_idx := ST.SHADER_TYPES.find(str(current_shader.shader_type))
		_type_opt.selected = maxi(0, t_idx)
	var r_idx := ST.RENDER_MODES.find(str(current_shader.render_mode))
	_render_opt.selected = maxi(0, r_idx)
	_cull_cb.button_pressed = (str(current_shader.cull_mode) == "disabled")
	_cull_cb.visible = (str(current_shader.shader_type) == "spatial")
	_rebuild_uniform_panel()
	_rebuild_canvas(false)
	_suppress_signals = false
	_recompile_and_preview()

func _on_shader_type_changed(idx: int) -> void:
	if _suppress_signals or current_shader == null: return
	var new_t := ST.SHADER_TYPES[idx]
	if str(current_shader.shader_type) == new_t: return
	_push_undo()
	current_shader.shader_type = new_t
	var out_n: Dictionary = current_shader.find_output_node()
	if not out_n.is_empty():
		out_n["type"] = "out/" + new_t
	_cull_cb.visible = (new_t == "spatial")
	_rebuild_canvas()
	_recompile_and_preview()

func _rebuild_uniform_panel() -> void:
	for ch in _uniform_box.get_children():
		ch.queue_free()
	if current_shader == null: return
	for u in current_shader.uniforms:
		var uname := str(u.get("name", ""))
		var utype := str(u.get("type", ST.FLOAT))
		var ucard := NFTheme.make_card_panel(8, 6)
		var card := VBoxContainer.new()
		card.add_theme_constant_override("separation", 5)
		ucard.add_child(card)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 4)

		var dot := ColorRect.new()
		dot.color = ST.port_color(utype)
		dot.custom_minimum_size = Vector2(7, 7)
		dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(dot)

		var lbl := Label.new()
		lbl.text = uname
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.clip_text = true
		lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		lbl.add_theme_font_size_override("font_size", 11)
		row.add_child(lbl)

		var btn_get := Button.new()
		btn_get.text = "Get"
		NFTheme.style_mini_button(btn_get)
		btn_get.pressed.connect(func():
			_push_undo()
			var p := (_graph_edit.scroll_offset + _graph_edit.size * 0.35) / maxf(0.25, _graph_edit.zoom)
			current_shader.add_node("in/uniform", p, {"uniform_name": uname})
			_rebuild_canvas()
			_recompile_and_preview()
		)
		row.add_child(btn_get)

		var btn_del := Button.new()
		btn_del.text = "×"
		NFTheme.style_mini_button(btn_del, true)
		btn_del.pressed.connect(func():
			_push_undo()
			current_shader.remove_uniform(uname)
			_rebuild_uniform_panel()
			_rebuild_canvas()
			_recompile_and_preview()
		)
		row.add_child(btn_del)
		card.add_child(row)

		# Live default editor for the uniform (instant 144 FPS hot-push to 3D preview!)
		if utype == ST.COLOR:
			var cp := ColorPickerButton.new()
			cp.custom_minimum_size = Vector2(0, 22)
			var cur = u.get("default", [0.25, 0.88, 1.0, 1.0])
			cp.color = Color(float(cur[0]), float(cur[1]), float(cur[2]), float(cur[3]) if cur.size() >= 4 else 1.0)
			cp.color_changed.connect(func(nc: Color):
				u["default"] = [nc.r, nc.g, nc.b, nc.a]
				if _preview_vp and _preview_vp.has_method("set_live_uniform"):
					_preview_vp.call("set_live_uniform", uname, nc)
				_recompile_and_preview()
			)
			card.add_child(cp)
		elif utype == ST.FLOAT:
			var sb := SpinBox.new()
			sb.min_value = -100.0
			sb.max_value = 100.0
			sb.step = 0.05
			sb.value = float(u.get("default", 0.5))
			sb.value_changed.connect(func(nv: float):
				u["default"] = nv
				if _preview_vp and _preview_vp.has_method("set_live_uniform"):
					_preview_vp.call("set_live_uniform", uname, nv)
				_recompile_and_preview()
			)
			card.add_child(sb)
		elif utype == ST.TEX2D:
			var tl := Label.new()
			tl.text = "  (Assign texture in Inspector)"
			tl.add_theme_font_size_override("font_size", 10)
			tl.modulate = Color(0.95, 0.62, 0.80)
			card.add_child(tl)
		_uniform_box.add_child(ucard)

func _rebuild_canvas(sync_frames: bool = true) -> void:
	if sync_frames:
		_sync_frame_rects()
	_graph_edit.clear_connections()
	for id in _widgets:
		if is_instance_valid(_widgets[id]):
			_graph_edit.remove_child(_widgets[id])
			_widgets[id].queue_free()
	_widgets.clear()
	for gid in _group_frames:
		if is_instance_valid(_group_frames[gid]):
			_graph_edit.remove_child(_group_frames[gid])
			_group_frames[gid].queue_free()
	_group_frames.clear()
	if current_shader == null: return

	if ClassDB.class_exists("GraphFrame"):
		for grp in current_shader.groups:
			var gf = ClassDB.instantiate("GraphFrame")
			if gf == null: continue
			var gid := int(grp.get("id", 0))
			gf.name = "NFSGroup_%d" % gid
			gf.title = str(grp.get("title", "Group"))
			var p = grp.get("pos", [40.0, 40.0])
			var s = grp.get("size", [520.0, 260.0])
			var c = grp.get("color", [0.24, 0.30, 0.58, 0.42])
			gf.position_offset = Vector2(float(p[0]), float(p[1]))
			gf.size = Vector2(float(s[0]), float(s[1]))
			gf.autoshrink_enabled = false
			gf.tint_color_enabled = true
			gf.tint_color = Color(float(c[0]), float(c[1]), float(c[2]), float(c[3]))
			gf.dragged.connect(func(_fp: Vector2, tp: Vector2):
				grp["pos"] = [snappedf(tp.x, 1.0), snappedf(tp.y, 1.0)]
			)
			if gf.has_signal("resize_end"):
				gf.resize_end.connect(func(ns: Vector2):
					grp["size"] = [snappedf(ns.x, 1.0), snappedf(ns.y, 1.0)]
				)
			_graph_edit.add_child(gf)
			_group_frames[gid] = gf

	for nd in current_shader.nodes:
		var w := ShaderNodeWidget.new()
		var nid := int(nd.id)
		w.setup(nd, current_shader, nid == _solo_node_id)
		w.data_changed.connect(_recompile_and_preview)
		w.solo_preview_toggled.connect(_on_toggle_solo)
		w.dragged.connect(func(_fp: Vector2, tp: Vector2):
			nd["pos"] = [snappedf(tp.x, 1.0), snappedf(tp.y, 1.0)]
		)
		_graph_edit.add_child(w)
		_widgets[nid] = w

	# Auto-attach nodes inside Group Frames so moving a group moves all its nodes together!
	if _graph_edit.has_method("attach_graph_element_to_frame"):
		for gid in _group_frames:
			var gf = _group_frames[gid]
			var rect := Rect2(gf.position_offset, gf.size)
			for nid in _widgets:
				var w: ShaderNodeWidget = _widgets[nid]
				if rect.has_point(w.position_offset + Vector2(24, 24)):
					_graph_edit.attach_graph_element_to_frame(w.name, gf.name)

	for c in current_shader.connections:
		var fw: ShaderNodeWidget = _widgets.get(int(c.from_node), null)
		var tw: ShaderNodeWidget = _widgets.get(int(c.to_node), null)
		if fw and tw:
			var fp := fw.find_output_port_index(str(c.from_port))
			var tp := tw.find_input_port_index(str(c.to_port))
			if fp >= 0 and tp >= 0:
				_graph_edit.connect_node(fw.name, fp, tw.name, tp)

func _on_toggle_solo(node_id: int) -> void:
	_solo_node_id = -1 if _solo_node_id == node_id else node_id
	_rebuild_canvas()
	_recompile_and_preview()

func _find_widget(wname: StringName) -> ShaderNodeWidget:
	for id in _widgets:
		if _widgets[id].name == wname: return _widgets[id]
	return null

func _on_connection_request(from_node: StringName, from_port: int, to_node: StringName, to_port: int) -> void:
	if _suppress_signals or current_shader == null: return
	var fw := _find_widget(from_node)
	var tw := _find_widget(to_node)
	if not fw or not tw or fw == tw: return
	_push_undo()
	current_shader.add_connection(fw.node_id, fw.get_output_port_name(from_port), tw.node_id, tw.get_input_port_name(to_port))
	_rebuild_canvas()
	_recompile_and_preview()

func _on_disconnection_request(from_node: StringName, from_port: int, to_node: StringName, to_port: int) -> void:
	if _suppress_signals or current_shader == null: return
	var fw := _find_widget(from_node)
	var tw := _find_widget(to_node)
	if not fw or not tw: return
	_push_undo()
	current_shader.remove_connection(fw.node_id, fw.get_output_port_name(from_port), tw.node_id, tw.get_input_port_name(to_port))
	_rebuild_canvas()
	_recompile_and_preview()

func _on_connection_to_empty(from_node: StringName, from_port: int, release_pos: Vector2) -> void:
	if current_shader == null: return
	var fw := _find_widget(from_node)
	if not fw: return
	var p_name := fw.get_output_port_name(from_port)
	var p_type := fw.get_nf_output_port_type(from_port)
	_pending_spawn_pos = (_graph_edit.scroll_offset + release_pos) / maxf(0.25, _graph_edit.zoom)
	_pending_wire = {"node_id": fw.node_id, "port_name": p_name, "port_type": p_type, "from_output": true}
	_search_popup.open_filtered(Vector2i(_graph_edit.get_screen_position() + release_pos), p_type, true, _pro_mode)

func _on_connection_from_empty(to_node: StringName, to_port: int, release_pos: Vector2) -> void:
	if current_shader == null: return
	var tw := _find_widget(to_node)
	if not tw: return
	var p_name := tw.get_input_port_name(to_port)
	var p_type := tw.get_nf_input_port_type(to_port)
	_pending_spawn_pos = (_graph_edit.scroll_offset + release_pos) / maxf(0.25, _graph_edit.zoom) - Vector2(220.0, 0.0)
	_pending_wire = {"node_id": tw.node_id, "port_name": p_name, "port_type": p_type, "from_output": false}
	_search_popup.open_filtered(Vector2i(_graph_edit.get_screen_position() + release_pos), p_type, false, _pro_mode)

func _on_delete_nodes_request(names: Array[StringName]) -> void:
	if current_shader == null or names.is_empty(): return
	_push_undo()
	for nm in names:
		var w := _find_widget(nm)
		if w:
			if w.node_id == _solo_node_id: _solo_node_id = -1
			current_shader.remove_node(w.node_id)
		else:
			for gid in _group_frames:
				if _group_frames[gid].name == nm:
					current_shader.remove_group(int(gid))
					break
	_rebuild_canvas()
	_recompile_and_preview()

func _on_popup_request(at_pos: Vector2) -> void:
	if current_shader == null: return
	var click_graph_pos := (_graph_edit.scroll_offset + at_pos) / maxf(0.25, _graph_edit.zoom)
	for id in _widgets:
		var w: ShaderNodeWidget = _widgets[id]
		if is_instance_valid(w) and Rect2(w.position_offset, w.size).has_point(click_graph_pos):
			_ctx_node_id = int(id)
			w.selected = true
			_node_ctx_menu.position = Vector2i(_graph_edit.get_screen_position() + at_pos)
			_node_ctx_menu.popup()
			return
	_pending_wire.clear()
	_pending_spawn_pos = click_graph_pos
	_search_popup.open_at(Vector2i(_graph_edit.get_screen_position() + at_pos), _pro_mode)

func _on_node_ctx_action(action_id: int) -> void:
	if current_shader == null or _ctx_node_id <= 0: return
	match action_id:
		1:
			_on_toggle_solo(_ctx_node_id)
		2:
			duplicate_selected_nodes()
		3:
			_push_undo()
			for i in range(current_shader.connections.size() - 1, -1, -1):
				var c: Dictionary = current_shader.connections[i]
				if int(c.from_node) == _ctx_node_id or int(c.to_node) == _ctx_node_id:
					current_shader.connections.remove_at(i)
			_rebuild_canvas()
			_recompile_and_preview()
		4:
			_open_group_dialog()
		5:
			_push_undo()
			if _ctx_node_id == _solo_node_id: _solo_node_id = -1
			current_shader.remove_node(_ctx_node_id)
			_rebuild_canvas()
			_recompile_and_preview()

func _open_quick_search() -> void:
	if current_shader == null: return
	_pending_wire.clear()
	_pending_spawn_pos = (_graph_edit.scroll_offset + _graph_edit.size * 0.35) / maxf(0.25, _graph_edit.zoom)
	_search_popup.open_at(Vector2i(get_screen_position() + Vector2(280, 120)), _pro_mode)

func _on_node_chosen(node_type: String) -> void:
	if current_shader == null: return
	_push_undo()
	var nd: Dictionary = current_shader.add_node(node_type, _pending_spawn_pos)
	if not _pending_wire.is_empty():
		var def := ShaderRegistry.get_def(node_type)
		var from_out := bool(_pending_wire.get("from_output", true))
		var pt := str(_pending_wire.get("port_type", ST.ANY))
		var cp := ShaderRegistry.find_compatible_port(def, pt, from_out)
		if not cp.is_empty():
			if from_out:
				current_shader.add_connection(int(_pending_wire.node_id), str(_pending_wire.port_name), int(nd.id), cp)
			else:
				current_shader.add_connection(int(nd.id), cp, int(_pending_wire.node_id), str(_pending_wire.port_name))
		_pending_wire.clear()
	_rebuild_canvas()
	_recompile_and_preview()

func _on_add_uniform() -> void:
	if current_shader == null: return
	var un := _new_u_name.text.strip_edges()
	if un.is_empty(): return
	_push_undo()
	var ut := ST.UNIFORM_TYPES[_new_u_type.selected]
	current_shader.add_uniform(un, ut, ST.default_value(ut))
	_new_u_name.text = ""
	_rebuild_uniform_panel()
	_rebuild_canvas()
	_recompile_and_preview()

func _recompile_and_preview() -> void:
	if current_shader == null: return
	var comp := ShaderCompiler.new()
	var res := comp.compile(current_shader, _solo_node_id)
	var solo_title := ""
	if _solo_node_id > 0:
		var sn: Dictionary = current_shader.find_node(_solo_node_id)
		var sdef := ShaderRegistry.get_def(str(sn.get("type", "")))
		solo_title = str(sdef.get("title", "Node"))
	_code_edit.text = str(res.get("code", ""))
	if res.get("ok", false):
		var tags: Array[String] = ["%d GLSL lines" % int(res.get("line_count", 0))]
		if bool(res.get("has_bump", false)): tags.append("3D Bump")
		if bool(res.get("has_vertex", false)): tags.append("Vertex FX")
		if bool(res.get("has_light", false)): tags.append("Cel Light")
		var cstr := str(res.code)
		if cstr.contains("hint_screen_texture"): tags.append("Refract/Screen")
		if cstr.contains("hint_depth_texture"): tags.append("Depth FX")
		var smode := str(current_shader.shader_type)
		var mode_tip := "LMB Orbit • Wheel Zoom"
		if smode == "canvas_item": mode_tip = "2D Sprite Preview"
		elif smode == "post_fx": mode_tip = "Live Post-FX Overlay"
		elif smode == "sky": mode_tip = "360° Sky Preview (Drag LMB to Look Around!)"
		elif smode == "particles": mode_tip = "Live GPU Particles Compute Preview"
		tags.append(mode_tip)
		_preview_vp.apply_shader_code(cstr, solo_title, "  •  ".join(tags), smode)
		_status_lbl.text = "Shader OK (%.2f ms)" % float(res.elapsed_ms)
		_status_lbl.add_theme_color_override("font_color", Color(0.42, 0.96, 0.62))
	else:
		var errs: Array = res.get("errors", [])
		_status_lbl.text = "Shader Error: %s" % (str(errs[0]) if not errs.is_empty() else "Unknown")
		_status_lbl.add_theme_color_override("font_color", Color(1.0, 0.42, 0.42))

func save_and_compile_current() -> void:
	if current_shader == null: return
	_sync_frame_rects()
	current_shader.save_to_file()
	var comp := ShaderCompiler.new()
	var res := comp.compile_and_write(current_shader)
	_recompile_and_preview()
	if res.get("written", false):
		_status_lbl.text = "Saved -> %s (%.2f ms)" % [str(res.output_path).get_file(), float(res.elapsed_ms)]
		Compat.scan_filesystem(plugin)
		_refresh_project_shaders()

func _apply_uniform_defaults_to_mat(sm: ShaderMaterial) -> void:
	if current_shader == null or sm == null:
		return
	for u in current_shader.uniforms:
		var uname := ST.sanitize_ident(str(u.get("name", "")))
		var utype := str(u.get("type", ST.FLOAT))
		var d = u.get("default")
		match utype:
			ST.COLOR:
				if d is Array and d.size() >= 3:
					sm.set_shader_parameter(uname, Color(float(d[0]), float(d[1]), float(d[2]), float(d[3]) if d.size() >= 4 else 1.0))
			ST.FLOAT:
				sm.set_shader_parameter(uname, float(d) if d != null else 0.5)
			ST.VEC2:
				if d is Array and d.size() >= 2:
					sm.set_shader_parameter(uname, Vector2(float(d[0]), float(d[1])))
			ST.VEC3:
				if d is Array and d.size() >= 3:
					sm.set_shader_parameter(uname, Vector3(float(d[0]), float(d[1]), float(d[2])))

func save_material_tres() -> Dictionary:
	if current_shader == null:
		return {"ok": false}
	save_and_compile_current()
	var sh_path := str(current_shader.output_path)
	var sh := ResourceLoader.load(sh_path, "", ResourceLoader.CACHE_MODE_REPLACE) as Shader
	if sh == null:
		sh = Shader.new()
		sh.code = _code_edit.text
	var sm := ShaderMaterial.new()
	sm.shader = sh
	_apply_uniform_defaults_to_mat(sm)
	var tres_path := sh_path.get_basename() + ".tres"
	var err := ResourceSaver.save(sm, tres_path)
	if err == OK:
		_status_lbl.text = "Saved Material -> %s (drag onto any 3D mesh!)" % tres_path.get_file()
		_status_lbl.add_theme_color_override("font_color", Color(0.42, 0.96, 1.0))
		Compat.scan_filesystem(plugin)
		return {"ok": true, "path": tres_path}
	_status_lbl.text = "Failed to save %s (err=%d)" % [tres_path.get_file(), err]
	_status_lbl.add_theme_color_override("font_color", Color(1.0, 0.45, 0.45))
	return {"ok": false, "error": err}

func apply_to_selected_mesh() -> void:
	if current_shader == null: return
	save_and_compile_current()
	var sel := Compat.get_selected_nodes(plugin)
	if sel.is_empty():
		_status_lbl.text = "Select a MeshInstance3D, Sprite2D, or ColorRect in the Scene Tree first!"
		_status_lbl.add_theme_color_override("font_color", Color(1.0, 0.80, 0.36))
		return
	var target_node: Node = sel[0]
	var smode := str(current_shader.shader_type)
	var sh := ResourceLoader.load(str(current_shader.output_path), "", ResourceLoader.CACHE_MODE_REPLACE) as Shader
	if sh == null:
		return
	var sm := ShaderMaterial.new()
	sm.shader = sh
	_apply_uniform_defaults_to_mat(sm)
	if smode in ["canvas_item", "post_fx"] and target_node is CanvasItem:
		(target_node as CanvasItem).material = sm
		Compat.inspect_object(plugin, target_node)
		_status_lbl.text = "Applied 2D/Post-FX %s -> %s!" % [str(current_shader.output_path).get_file(), target_node.name]
		_status_lbl.add_theme_color_override("font_color", Color(0.42, 0.96, 1.0))
	elif smode == "sky" and target_node is WorldEnvironment:
		var we := target_node as WorldEnvironment
		if we.environment == null: we.environment = Environment.new()
		if we.environment.sky == null: we.environment.sky = Sky.new()
		we.environment.background_mode = Environment.BG_SKY
		we.environment.sky.sky_material = sm
		Compat.inspect_object(plugin, target_node)
		_status_lbl.text = "Applied 360° Sky %s -> %s!" % [str(current_shader.output_path).get_file(), target_node.name]
		_status_lbl.add_theme_color_override("font_color", Color(0.42, 0.96, 1.0))
	elif smode == "particles" and target_node is GPUParticles3D:
		(target_node as GPUParticles3D).process_material = sm
		Compat.inspect_object(plugin, target_node)
		_status_lbl.text = "Applied GPU Particles %s -> %s!" % [str(current_shader.output_path).get_file(), target_node.name]
		_status_lbl.add_theme_color_override("font_color", Color(0.42, 0.96, 1.0))
	elif smode == "spatial" and target_node is GeometryInstance3D:
		(target_node as GeometryInstance3D).material_override = sm
		Compat.inspect_object(plugin, target_node)
		_status_lbl.text = "Applied 3D %s -> %s!" % [str(current_shader.output_path).get_file(), target_node.name]
		_status_lbl.add_theme_color_override("font_color", Color(0.42, 0.96, 1.0))
	else:
		var need := "MeshInstance3D"
		if smode in ["canvas_item", "post_fx"]: need = "Sprite2D / ColorRect (CanvasItem)"
		elif smode == "sky": need = "WorldEnvironment"
		elif smode == "particles": need = "GPUParticles3D"
		_status_lbl.text = "Select a %s node to apply this shader!" % need
		_status_lbl.add_theme_color_override("font_color", Color(1.0, 0.45, 0.45))

func _open_tpl_dialog() -> void:
	if _tpl_list.item_count > 0:
		_tpl_list.select(0)
		var meta: Dictionary = _tpl_list.get_item_metadata(0)
		_tpl_desc.text = str(meta.get("desc", ""))
		_tpl_name.text = str(meta.get("default_name", "custom_shader"))
	_tpl_dialog.popup_centered(Vector2i(500, 410))

func _on_confirm_tpl() -> void:
	var sel := _tpl_list.get_selected_items()
	var idx := sel[0] if not sel.is_empty() else 0
	var meta: Dictionary = _tpl_list.get_item_metadata(idx)
	var nm := ST.sanitize_ident(_tpl_name.text.strip_edges(), str(meta.get("default_name", "custom_shader")))
	var m = ShaderTemplates.create_from_template(str(meta.id), nm)
	m.save_to_file()
	var comp := ShaderCompiler.new()
	comp.compile_and_write(m)
	_refresh_project_shaders()
	_load_shader_model(m)
	Compat.scan_filesystem(plugin)

func _open_group_dialog() -> void:
	if current_shader == null: return
	_group_title.text = "Shader FX Group"
	_group_dialog.popup_centered(Vector2i(320, 120))
	_group_title.grab_focus()
	_group_title.select_all()

func _on_confirm_group() -> void:
	if current_shader == null: return
	_push_undo()
	var t := _group_title.text.strip_edges()
	if t.is_empty(): t = "Shader Group"
	var min_p := Vector2(INF, INF)
	var max_p := Vector2(-INF, -INF)
	var cnt := 0
	for id in _widgets:
		var w: ShaderNodeWidget = _widgets[id]
		if w.selected:
			cnt += 1
			min_p.x = minf(min_p.x, w.position_offset.x)
			min_p.y = minf(min_p.y, w.position_offset.y)
			max_p.x = maxf(max_p.x, w.position_offset.x + maxf(220.0, w.size.x))
			max_p.y = maxf(max_p.y, w.position_offset.y + maxf(130.0, w.size.y))
	var gp := (min_p - Vector2(36.0, 52.0)) if cnt > 0 else (_graph_edit.scroll_offset + _graph_edit.size * 0.2) / maxf(0.25, _graph_edit.zoom)
	var gs := ((max_p - min_p) + Vector2(72.0, 88.0)) if cnt > 0 else Vector2(520, 260)
	current_shader.add_group(t, gp, gs, Color(0.26, 0.24, 0.56, 0.42))
	_rebuild_canvas()

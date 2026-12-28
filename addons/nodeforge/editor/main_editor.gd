@tool
extends Control
## Main screen editor panel for NodeForge v2.1 ("Visual Logic for Humans"):
## - Simple / Pro mode toggle (clean beginner UX by default, full ClassDB + C#/C++ in Pro)
## - Unreal Blueprints Smart Context Drop + Auto-Wire Delta Time!
## - Full Undo / Redo (Ctrl+Z / Ctrl+Y), Duplicate (Ctrl+D), Save & Compile (Ctrl+S)
## - 1-Click "Attach to Selected" Scene Tree integration
## - Live Beginner Graph Validator Banner with 1-Click Auto-Fix
## - Inline Variable Default Value editors + Colored Comment Group Boxes (GraphFrame)

const Compat = preload("res://addons/nodeforge/core/compat.gd")
const T = preload("res://addons/nodeforge/core/graph_types.gd")
const Registry = preload("res://addons/nodeforge/core/node_registry.gd")
const GraphModel = preload("res://addons/nodeforge/core/graph_model.gd")
const Templates = preload("res://addons/nodeforge/core/graph_templates.gd")
const Validator = preload("res://addons/nodeforge/core/graph_validator.gd")
const Compiler = preload("res://addons/nodeforge/core/compiler.gd")
const NodeWidget = preload("res://addons/nodeforge/editor/graph_node_widget.gd")
const SearchPopup = preload("res://addons/nodeforge/editor/node_search_popup.gd")
const NFTheme = preload("res://addons/nodeforge/editor/nf_theme.gd")

const Drafts = preload("res://addons/nodeforge/core/drafts.gd")
var _draft_timer := Timer.new()
var _recover := MenuButton.new()
var last_error := ""
const MAX_UNDO := 60

var plugin: EditorPlugin = null
var current_graph: RefCounted = null
var _widgets: Dictionary = {} # node_id -> NodeWidget
var _group_frames: Dictionary = {} # group_id -> GraphFrame
var _pending_spawn_pos: Vector2 = Vector2(240, 160)
var _pending_wire: Dictionary = {} # Smart Context Drop state
var _suppress_graph_signals: bool = false
var _pro_mode: bool = false

# Undo / Redo stacks (JSON-safe Dictionary snapshots)
var _undo_stack: Array = []
var _redo_stack: Array = []
var _current_issues: Array = []
var _fit_frames_left: int = 0

# UI controls
var _graph_list: ItemList
var _var_list_box: VBoxContainer
var _fn_list_box: VBoxContainer
var _new_fn_name: LineEdit
var _new_fn_ret: OptionButton
var _var_live_labels: Dictionary = {} # var_name -> Label
var _graph_edit: GraphEdit
var _find_bar: PanelContainer
var _find_edit: LineEdit
var _find_count_lbl: Label
var _find_matches: Array[int] = []
var _find_idx: int = 0
var _code_panel: PanelContainer
var _settings_bar: PanelContainer
var _validator_bar: PanelContainer
var _validator_lbl: Label
var _validator_fix_btn: Button
var _code_preview: CodeEdit
var _header_preview: CodeEdit
var _code_tabs: TabContainer
var _status_label: Label
var _btn_undo: Button
var _btn_redo: Button
var _debug_btn: Button
var _mode_btn: Button
var _code_btn: Button
var _settings_btn: Button
var _base_class_opt: OptionButton
var _custom_base_edit: LineEdit
var _class_name_edit: LineEdit
var _btn_create_tres: Button
var _lang_opt: OptionButton
var _output_edit: LineEdit
var _graph_name_edit: LineEdit
var _search_popup: PopupPanel
var _new_var_name: LineEdit
var _new_var_type: OptionButton

# Live Visual Debugger state (node glow & GraphEdit connection activity decay)
var _live_node_glows: Dictionary = {} # node_id -> { "v": float, "bp": bool }
var _live_wire_glows: Dictionary = {} # "fn|fp|tn|tp" -> { "fn": StringName, "fp": int, "tn": StringName, "tp": int, "v": float }

# Dialogs
var _tpl_dialog: ConfirmationDialog
var _tpl_list: ItemList
var _tpl_desc_lbl: Label
var _tpl_name_edit: LineEdit
var _tpl_base_opt: OptionButton
var _group_dialog: ConfirmationDialog
var _group_title_edit: LineEdit
var _rename_dialog: ConfirmationDialog
var _rename_edit: LineEdit
var _rename_kind: String = "" # "var" | "fn"
var _rename_old: String = ""
var _node_ctx_menu: PopupMenu
var _ctx_node_id: int = -1

# Multi-Document IDE Tab Manager (preserves per-tab graph, undo/redo, dirty state, zoom & scroll!)
var _open_docs: Array[Dictionary] = []
var _active_doc_idx: int = -1
var _doc_tabs: TabBar
var _graph_filter_edit: LineEdit
var _all_project_graphs: Array[String] = []
var _close_confirm_dlg: ConfirmationDialog
var _pending_close_idx: int = -1
var _suppress_tab_signals: bool = false
var _unsaved_seq: int = 0

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	_draft_timer.one_shot = true
	_draft_timer.wait_time = 1.5
	_draft_timer.timeout.connect(flush_drafts)
	add_child(_draft_timer)
	_build_ui()
	_apply_mode_visibility()
	_refresh_project_graphs()
	if _graph_list.item_count > 0:
		var pick_idx := 0
		for i in _graph_list.item_count:
			if str(_graph_list.get_item_text(i)).begins_with("smart_camera"):
				pick_idx = i
				break
		_graph_list.select(pick_idx)
		var path := str(_graph_list.get_item_metadata(pick_idx))
		if not open_graph_file(path):
			_load_graph_model(fresh_template("blank", "untitled_graph"))
			_failure("Cannot load %s. Opened an unsaved graph. Check the file format or Recover." % path)
	else:
		_load_graph_model(fresh_template("camera_orbit_3rd", "smart_camera"))
	_refresh_recovery()

func _shortcut_input(event: InputEvent) -> void:
	if not is_visible_in_tree() or not (event is InputEventKey) or not event.pressed or event.echo:
		return
	var ke := event as InputEventKey
	if ke.ctrl_pressed:
		if ke.keycode == KEY_Z:
			if ke.shift_pressed:
				redo()
			else:
				undo()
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
		elif ke.keycode == KEY_F:
			open_find_bar()
			accept_event()
		elif ke.keycode == KEY_W:
			if _active_doc_idx >= 0:
				_request_close_doc(_active_doc_idx)
			accept_event()
		elif ke.keycode == KEY_TAB:
			cycle_open_tab(-1 if ke.shift_pressed else 1)
			accept_event()
		elif ke.keycode == KEY_C:
			var fo := get_viewport().gui_get_focus_owner()
			if not (fo is LineEdit or fo is TextEdit or fo is CodeEdit):
				copy_selected_nodes()
				accept_event()
		elif ke.keycode == KEY_V:
			var fo := get_viewport().gui_get_focus_owner()
			if not (fo is LineEdit or fo is TextEdit or fo is CodeEdit):
				paste_clipboard_nodes()
				accept_event()
	elif ke.keycode == KEY_ESCAPE and _find_bar and _find_bar.visible:
		_find_bar.visible = false
		accept_event()
	elif ke.shift_pressed and ke.keycode == KEY_A:
		_pending_wire.clear()
		_pending_spawn_pos = (_graph_edit.scroll_offset + _graph_edit.size * 0.35) / maxf(0.25, _graph_edit.zoom)
		_search_popup.open_at(Vector2i(get_screen_position() + Vector2(280, 120)), str(current_graph.base_class) if current_graph else "Node3D", _pro_mode)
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

	# --- PRIMARY CLEAN TOOLBAR (3 clear visual groups, calm breathing room) ---
	var tb_panel := NFTheme.make_toolbar_panel()
	root_vb.add_child(tb_panel)

	var tb := HBoxContainer.new()
	tb.add_theme_constant_override("separation", 6)
	tb_panel.add_child(tb)

	# Group 1: Create & Canvas tools
	var btn_add := Button.new()
	btn_add.text = "+ Node"
	btn_add.tooltip_text = "Add a node (Shift+A, right-click anywhere, or drag a wire into empty space!)"
	btn_add.pressed.connect(func():
		_pending_wire.clear()
		_pending_spawn_pos = (_graph_edit.scroll_offset + _graph_edit.size * 0.35) / maxf(0.25, _graph_edit.zoom)
		_search_popup.open_at(Vector2i(get_screen_position() + Vector2(280, 110)), str(current_graph.base_class) if current_graph else "Node3D", _pro_mode)
	)
	tb.add_child(btn_add)

	var btn_tpl := Button.new()
	btn_tpl.text = "+ Template"
	btn_tpl.tooltip_text = "Create a ready-to-use system (3rd-Person Camera, FPS, WASD Player, NavMesh AI, SubGraphs, Resources...)"
	btn_tpl.pressed.connect(_open_template_dialog)
	tb.add_child(btn_tpl)
	_recover.text = "Recover ▾"
	_recover.tooltip_text = "Open a draft as a copy. Existing files are never replaced."
	_recover.get_popup().index_pressed.connect(_restore_draft)
	tb.add_child(_recover)

	var canvas_menu := MenuButton.new()
	canvas_menu.text = "Canvas ▾"
	canvas_menu.flat = false
	canvas_menu.tooltip_text = "Organize graph: Auto-Layout, Fit View, Find in Graph, Comment Group"
	NFTheme.style_ghost_button(canvas_menu, 9, 5)
	var cp := canvas_menu.get_popup()
	cp.add_item("Tidy Auto-Layout", 1)
	cp.add_item("Fit View (F)", 2)
	cp.add_item("Find in Graph (Ctrl+F)", 3)
	cp.add_separator()
	cp.add_item("Wrap Selected in Group (Ctrl+G)", 4)
	cp.add_item("Open Selected Scene Node's Graph", 5)
	cp.id_pressed.connect(func(id: int):
		match id:
			1: _auto_layout()
			2: fit_view()
			3: open_find_bar()
			4: _open_group_dialog()
			5: open_graph_from_selected_scene_node()
	)
	tb.add_child(canvas_menu)

	_btn_undo = Button.new()
	_btn_undo.text = "↶"
	_btn_undo.tooltip_text = "Undo (Ctrl+Z)"
	_btn_undo.disabled = true
	NFTheme.style_ghost_button(_btn_undo, 7, 4)
	_btn_undo.pressed.connect(undo)
	tb.add_child(_btn_undo)

	_btn_redo = Button.new()
	_btn_redo.text = "↷"
	_btn_redo.tooltip_text = "Redo (Ctrl+Y)"
	_btn_redo.disabled = true
	NFTheme.style_ghost_button(_btn_redo, 7, 4)
	_btn_redo.pressed.connect(redo)
	tb.add_child(_btn_redo)

	tb.add_child(VSeparator.new())

	# Group 2: Primary Build / Attach CTA
	var btn_save := Button.new()
	btn_save.text = "▶ Save & Compile"
	btn_save.tooltip_text = "Save graph & compile zero-overhead script (Ctrl+S)"
	NFTheme.style_primary_button(btn_save)
	btn_save.pressed.connect(save_and_compile_current)
	tb.add_child(btn_save)

	var btn_attach := Button.new()
	btn_attach.text = "Attach"
	btn_attach.tooltip_text = "Compile & attach this graph's script to the currently selected node in Godot's Scene Tree!"
	btn_attach.pressed.connect(attach_to_selected_scene_node)
	tb.add_child(btn_attach)

	_btn_create_tres = Button.new()
	_btn_create_tres.text = "+ .tres Asset"
	_btn_create_tres.tooltip_text = "Instantiate this Resource script and save a reusable .tres data asset in res://resources/!"
	_btn_create_tres.visible = false
	_btn_create_tres.pressed.connect(create_resource_tres_asset)
	tb.add_child(_btn_create_tres)

	tb.add_child(VSeparator.new())

	# Group 3: Mode & Inspector toggles
	_debug_btn = Button.new()
	_debug_btn.toggle_mode = true
	_debug_btn.button_pressed = false
	_debug_btn.text = "🐞 Debug"
	_debug_btn.tooltip_text = "Inject debug-build visual trace pulses & breakpoints (glows active nodes, wires & live variables while playing; stripped in release builds!)"
	NFTheme.style_pill_toggle(_debug_btn, Color(0.11, 0.34, 0.24, 1.0), Color(0.24, 0.92, 0.58, 0.9))
	_debug_btn.toggled.connect(func(on: bool):
		if _suppress_graph_signals or not current_graph: return
		current_graph.debug_trace = on
		_mark_active_dirty(true)
		_update_code_preview()
		_status_label.text = "Live Debug ON — Save & press Play to watch wires glow" if on else "Live Debug OFF (zero-overhead release)"
	)
	tb.add_child(_debug_btn)

	_mode_btn = Button.new()
	_mode_btn.toggle_mode = true
	_mode_btn.button_pressed = false
	_mode_btn.text = "Simple"
	_mode_btn.tooltip_text = "Simple hides raw Engine APIs. Pro unlocks ClassDB nodes & live code preview."
	NFTheme.style_pill_toggle(_mode_btn, Color(0.14, 0.24, 0.42, 1.0), NFTheme.ACCENT_CYAN)
	_mode_btn.toggled.connect(func(on: bool):
		_pro_mode = on
		_apply_mode_visibility()
	)
	tb.add_child(_mode_btn)

	_code_btn = Button.new()
	_code_btn.toggle_mode = true
	_code_btn.button_pressed = false
	_code_btn.text = "</> Code"
	_code_btn.tooltip_text = "Show/hide live compiled GDScript / C# / C++ code"
	NFTheme.style_pill_toggle(_code_btn, Color(0.22, 0.19, 0.34, 1.0), Color(0.68, 0.56, 1.0, 0.9))
	_code_btn.toggled.connect(func(on: bool):
		if _code_panel:
			_code_panel.visible = on
	)
	tb.add_child(_code_btn)

	_settings_btn = Button.new()
	_settings_btn.toggle_mode = true
	_settings_btn.button_pressed = false
	_settings_btn.text = "⚙"
	_settings_btn.tooltip_text = "Graph Settings (class_name, Extends, GDScript / C# / C++ target, Output path)"
	NFTheme.style_pill_toggle(_settings_btn, Color(0.18, 0.22, 0.32, 1.0), NFTheme.BORDER_FOCUS)
	_settings_btn.toggled.connect(func(on: bool):
		if _settings_bar:
			_settings_bar.visible = on
	)
	tb.add_child(_settings_btn)

	_status_label = Label.new()
	_status_label.text = "Ready"
	_status_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_status_label.clip_text = true
	_status_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_status_label.add_theme_font_size_override("font_size", 11)
	_status_label.add_theme_color_override("font_color", NFTheme.ACCENT_GREEN)
	tb.add_child(_status_label)

	# --- COLLAPSIBLE SETTINGS DRAWER (2 roomy rows, zero text clipping!) ---
	_settings_bar = PanelContainer.new()
	_settings_bar.visible = false
	var ssb := StyleBoxFlat.new()
	ssb.bg_color = Color(0.075, 0.090, 0.125, 1.0)
	ssb.border_color = NFTheme.BORDER_SUBTLE
	ssb.border_width_bottom = 1
	ssb.content_margin_left = 12
	ssb.content_margin_right = 12
	ssb.content_margin_top = 8
	ssb.content_margin_bottom = 8
	_settings_bar.add_theme_stylebox_override("panel", ssb)
	root_vb.add_child(_settings_bar)

	var s_vb := VBoxContainer.new()
	s_vb.add_theme_constant_override("separation", 6)
	_settings_bar.add_child(s_vb)

	var s_row1 := HBoxContainer.new()
	s_row1.add_theme_constant_override("separation", 8)
	s_vb.add_child(s_row1)

	var lbl_gn := Label.new(); lbl_gn.text = "Graph:"; lbl_gn.add_theme_color_override("font_color", NFTheme.TEXT_MUTED)
	s_row1.add_child(lbl_gn)
	_graph_name_edit = LineEdit.new()
	_graph_name_edit.placeholder_text = "GraphName"
	_graph_name_edit.custom_minimum_size = Vector2(160, 0)
	_graph_name_edit.text_changed.connect(func(v: String):
		if _suppress_graph_signals or not current_graph: return
		current_graph.graph_name = v
		_mark_active_dirty(true)
		_update_code_preview()
	)
	s_row1.add_child(_graph_name_edit)

	var lbl_cn := Label.new(); lbl_cn.text = "class_name:"; lbl_cn.add_theme_color_override("font_color", NFTheme.TEXT_MUTED)
	s_row1.add_child(lbl_cn)
	_class_name_edit = LineEdit.new()
	_class_name_edit.placeholder_text = "GlobalClass (optional)"
	_class_name_edit.tooltip_text = "Registers global GDScript class_name / C# [GlobalClass] so it appears in Add Node, New Resource & @export types!"
	_class_name_edit.custom_minimum_size = Vector2(170, 0)
	_class_name_edit.text_changed.connect(func(v: String):
		if _suppress_graph_signals or not current_graph: return
		current_graph.class_name_str = v.strip_edges()
		_mark_active_dirty(true)
		_update_code_preview()
	)
	s_row1.add_child(_class_name_edit)

	var lbl_cls := Label.new(); lbl_cls.text = "Extends:"; lbl_cls.add_theme_color_override("font_color", NFTheme.TEXT_MUTED)
	s_row1.add_child(lbl_cls)
	_base_class_opt = OptionButton.new()
	for bc in T.BASE_CLASSES:
		_base_class_opt.add_item(bc)
	_base_class_opt.item_selected.connect(_on_base_class_changed)
	s_row1.add_child(_base_class_opt)

	_custom_base_edit = LineEdit.new()
	_custom_base_edit.placeholder_text = "Custom Parent (optional)"
	_custom_base_edit.tooltip_text = "Optional: inherit from any custom class_name (e.g. BaseEnemy or WeaponData)"
	_custom_base_edit.custom_minimum_size = Vector2(165, 0)
	_custom_base_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_custom_base_edit.text_submitted.connect(func(v: String):
		var clean := v.strip_edges()
		if current_graph and not clean.is_empty():
			_push_undo()
			current_graph.base_class = clean
			_sync_resource_buttons()
			_update_code_preview()
	)
	s_row1.add_child(_custom_base_edit)

	var s_row2 := HBoxContainer.new()
	s_row2.add_theme_constant_override("separation", 8)
	s_vb.add_child(s_row2)

	var lbl_lang := Label.new(); lbl_lang.text = "Target:"; lbl_lang.add_theme_color_override("font_color", NFTheme.TEXT_MUTED)
	s_row2.add_child(lbl_lang)
	_lang_opt = OptionButton.new()
	_lang_opt.add_item("GDScript (Typed)")
	_lang_opt.add_item("C# (.NET)")
	_lang_opt.add_item("C++ (GDExtension)")
	_lang_opt.item_selected.connect(_on_lang_changed)
	s_row2.add_child(_lang_opt)

	var lbl_out := Label.new(); lbl_out.text = "Output:"; lbl_out.add_theme_color_override("font_color", NFTheme.TEXT_MUTED)
	s_row2.add_child(lbl_out)
	_output_edit = LineEdit.new()
	_output_edit.placeholder_text = "res://scripts/out.gd"
	_output_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_output_edit.text_changed.connect(func(v: String):
		if _suppress_graph_signals or not current_graph: return
		current_graph.output_path = v
		_mark_active_dirty(true)
	)
	s_row2.add_child(_output_edit)

	var btn_open_script := Button.new()
	btn_open_script.text = "Open Script"
	NFTheme.style_ghost_button(btn_open_script, 9, 4)
	btn_open_script.pressed.connect(_open_generated_script)
	s_row2.add_child(btn_open_script)

	# --- LIVE BEGINNER VALIDATOR BANNER (hidden when 0 issues!) ---
	_validator_bar = PanelContainer.new()
	_validator_bar.visible = false
	var vsb := StyleBoxFlat.new()
	vsb.bg_color = Color(0.24, 0.16, 0.08, 0.94)
	vsb.border_color = Color(0.95, 0.65, 0.22, 0.85)
	vsb.border_width_bottom = 1
	vsb.content_margin_left = 12
	vsb.content_margin_right = 12
	vsb.content_margin_top = 6
	vsb.content_margin_bottom = 6
	_validator_bar.add_theme_stylebox_override("panel", vsb)
	root_vb.add_child(_validator_bar)

	var vrow := HBoxContainer.new()
	vrow.add_theme_constant_override("separation", 8)
	_validator_bar.add_child(vrow)

	_validator_lbl = Label.new()
	_validator_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_validator_lbl.add_theme_font_size_override("font_size", 12)
	_validator_lbl.add_theme_color_override("font_color", Color(1.0, 0.88, 0.56))
	vrow.add_child(_validator_lbl)

	_validator_fix_btn = Button.new()
	_validator_fix_btn.text = "Auto-Fix"
	_validator_fix_btn.pressed.connect(_apply_first_validator_fix)
	vrow.add_child(_validator_fix_btn)

	# --- MAIN 3-PANE SPLIT ---
	var main_split := HSplitContainer.new()
	main_split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_vb.add_child(main_split)

	# LEFT SIDEBAR: Clean padded slate surface with Graphs, Variable Cards, Function Cards
	var left_panel := NFTheme.make_sidebar_panel(268.0)
	main_split.add_child(left_panel)

	var left_vb := VBoxContainer.new()
	left_vb.add_theme_constant_override("separation", 8)
	left_panel.add_child(left_vb)

	var g_hdr := HBoxContainer.new()
	var lbl_g := NFTheme.make_section_header("Project Graphs", Color(0.55, 0.86, 1.0))
	lbl_g.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	g_hdr.add_child(lbl_g)
	var btn_rescan := Button.new()
	btn_rescan.text = "↻"
	btn_rescan.tooltip_text = "Refresh Project Graphs"
	NFTheme.style_ghost_button(btn_rescan, 6, 1)
	btn_rescan.pressed.connect(_refresh_project_graphs)
	g_hdr.add_child(btn_rescan)
	left_vb.add_child(g_hdr)

	_graph_filter_edit = LineEdit.new()
	_graph_filter_edit.placeholder_text = "Filter graphs..."
	_graph_filter_edit.clear_button_enabled = true
	_graph_filter_edit.text_changed.connect(func(_t): _rebuild_graph_list_items())
	left_vb.add_child(_graph_filter_edit)

	_graph_list = ItemList.new()
	_graph_list.custom_minimum_size = Vector2(0, 112)
	_graph_list.item_selected.connect(func(idx: int):
		if _suppress_tab_signals: return
		open_graph_file(str(_graph_list.get_item_metadata(idx)))
	)
	left_vb.add_child(_graph_list)

	left_vb.add_child(HSeparator.new())

	left_vb.add_child(NFTheme.make_section_header("Variables", Color(0.45, 0.92, 0.68)))

	var add_var_row := HBoxContainer.new()
	add_var_row.add_theme_constant_override("separation", 4)
	_new_var_name = LineEdit.new()
	_new_var_name.placeholder_text = "Var name..."
	_new_var_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_new_var_name.text_submitted.connect(func(_t): _on_add_variable())
	add_var_row.add_child(_new_var_name)
	_new_var_type = OptionButton.new()
	_new_var_type.custom_minimum_size = Vector2(72, 0)
	for vt in T.VARIABLE_TYPES:
		_new_var_type.add_item(vt)
	add_var_row.add_child(_new_var_type)
	var btn_add_var := Button.new()
	btn_add_var.text = "+"
	btn_add_var.tooltip_text = "Add variable"
	btn_add_var.pressed.connect(_on_add_variable)
	add_var_row.add_child(btn_add_var)
	left_vb.add_child(add_var_row)

	var var_scroll := ScrollContainer.new()
	var_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_var_list_box = VBoxContainer.new()
	_var_list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_var_list_box.add_theme_constant_override("separation", 6)
	var_scroll.add_child(_var_list_box)
	left_vb.add_child(var_scroll)

	left_vb.add_child(HSeparator.new())

	left_vb.add_child(NFTheme.make_section_header("Functions & SubGraphs", Color(0.46, 0.82, 1.0)))

	var add_fn_row := HBoxContainer.new()
	add_fn_row.add_theme_constant_override("separation", 4)
	_new_fn_name = LineEdit.new()
	_new_fn_name.placeholder_text = "Fn name..."
	_new_fn_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_new_fn_name.text_submitted.connect(func(_t): _on_add_function())
	add_fn_row.add_child(_new_fn_name)
	_new_fn_ret = OptionButton.new()
	_new_fn_ret.custom_minimum_size = Vector2(68, 0)
	for rt in ["float", "int", "bool", "String", "Vector3", "void", "Variant"]:
		_new_fn_ret.add_item(rt)
	add_fn_row.add_child(_new_fn_ret)
	var btn_add_fn := Button.new()
	btn_add_fn.text = "+"
	btn_add_fn.tooltip_text = "Create typed Function & drop 'Define Function' block"
	btn_add_fn.pressed.connect(_on_add_function)
	add_fn_row.add_child(btn_add_fn)
	left_vb.add_child(add_fn_row)

	var fn_scroll := ScrollContainer.new()
	fn_scroll.custom_minimum_size = Vector2(0, 108)
	_fn_list_box = VBoxContainer.new()
	_fn_list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_fn_list_box.add_theme_constant_override("separation", 5)
	fn_scroll.add_child(_fn_list_box)
	left_vb.add_child(fn_scroll)

	# CENTER + RIGHT SPLIT (GraphEdit + Collapsible Live Code Preview)
	var right_split := HSplitContainer.new()
	right_split.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	main_split.add_child(right_split)

	var canvas_vb := VBoxContainer.new()
	canvas_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	canvas_vb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	canvas_vb.add_theme_constant_override("separation", 0)
	right_split.add_child(canvas_vb)

	# Multi-Document IDE Tab Strip (Ctrl+Tab to cycle, Ctrl+W or × to close, drag to reorder)
	var tabs_strip := PanelContainer.new()
	var tssb := StyleBoxFlat.new()
	tssb.bg_color = NFTheme.BG_HEADER
	tssb.border_color = NFTheme.BORDER_SUBTLE
	tssb.border_width_bottom = 1
	tssb.content_margin_left = 6
	tssb.content_margin_right = 6
	tssb.content_margin_top = 4
	tssb.content_margin_bottom = 0
	tabs_strip.add_theme_stylebox_override("panel", tssb)
	_doc_tabs = TabBar.new()
	_doc_tabs.tab_close_display_policy = TabBar.CLOSE_BUTTON_SHOW_ALWAYS
	_doc_tabs.drag_to_rearrange_enabled = true
	_doc_tabs.scrolling_enabled = true
	_doc_tabs.close_with_middle_mouse = true
	_doc_tabs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_doc_tabs.tab_changed.connect(_on_doc_tab_changed)
	_doc_tabs.tab_close_pressed.connect(_request_close_doc)
	_doc_tabs.active_tab_rearranged.connect(_on_doc_tab_rearranged)
	tabs_strip.add_child(_doc_tabs)
	canvas_vb.add_child(tabs_strip)

	# Inline Ctrl+F Graph Search Bar (clean dark drawer)
	_find_bar = PanelContainer.new()
	_find_bar.visible = false
	var fsb := StyleBoxFlat.new()
	fsb.bg_color = Color(0.080, 0.096, 0.132, 1.0)
	fsb.border_color = NFTheme.BORDER_SUBTLE
	fsb.border_width_bottom = 1
	fsb.content_margin_left = 10
	fsb.content_margin_right = 10
	fsb.content_margin_top = 5
	fsb.content_margin_bottom = 5
	_find_bar.add_theme_stylebox_override("panel", fsb)
	var find_hb := HBoxContainer.new()
	find_hb.add_theme_constant_override("separation", 6)
	_find_bar.add_child(find_hb)
	var flbl := Label.new(); flbl.text = "🔍"; flbl.add_theme_color_override("font_color", NFTheme.TEXT_MUTED)
	find_hb.add_child(flbl)
	_find_edit = LineEdit.new()
	_find_edit.placeholder_text = "Find node, variable, or function... (Enter / Esc)"
	_find_edit.custom_minimum_size = Vector2(240, 0)
	_find_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_find_edit.text_changed.connect(_on_find_text_changed)
	_find_edit.text_submitted.connect(func(_t): _step_find(1))
	find_hb.add_child(_find_edit)
	_find_count_lbl = Label.new(); _find_count_lbl.text = "0/0"; _find_count_lbl.add_theme_font_size_override("font_size", 11); _find_count_lbl.add_theme_color_override("font_color", NFTheme.TEXT_MUTED)
	find_hb.add_child(_find_count_lbl)
	var fprev := Button.new(); fprev.text = "◀"; NFTheme.style_ghost_button(fprev, 6, 2); fprev.pressed.connect(func(): _step_find(-1)); find_hb.add_child(fprev)
	var fnext := Button.new(); fnext.text = "▶"; NFTheme.style_ghost_button(fnext, 6, 2); fnext.pressed.connect(func(): _step_find(1)); find_hb.add_child(fnext)
	var fclose := Button.new(); fclose.text = "×"; NFTheme.style_ghost_button(fclose, 6, 2); fclose.pressed.connect(func(): _find_bar.visible = false); find_hb.add_child(fclose)
	canvas_vb.add_child(_find_bar)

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
	T.register_graph_connections(_graph_edit)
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

	var foot := PanelContainer.new()
	var ftsb := StyleBoxFlat.new()
	ftsb.bg_color = NFTheme.BG_HEADER
	ftsb.border_color = NFTheme.BORDER_SUBTLE
	ftsb.border_width_top = 1
	ftsb.content_margin_left = 10
	ftsb.content_margin_right = 10
	ftsb.content_margin_top = 3
	ftsb.content_margin_bottom = 3
	foot.add_theme_stylebox_override("panel", ftsb)
	var tip_lbl := Label.new()
	tip_lbl.text = "Shift+A / RMB Add  ·  Ctrl+Tab Switch Tabs  ·  Ctrl+W Close Tab  ·  Ctrl+F Find  ·  Ctrl+C/V Copy/Paste  ·  RMB Node 🔴 Breakpoint  ·  F Fit"
	tip_lbl.clip_text = true
	tip_lbl.add_theme_font_size_override("font_size", 10)
	tip_lbl.add_theme_color_override("font_color", NFTheme.TEXT_SUBTLE)
	foot.add_child(tip_lbl)
	canvas_vb.add_child(foot)

	# RIGHT: COLLAPSIBLE LIVE CODE PREVIEW (calm surface with crisp header)
	_code_panel = PanelContainer.new()
	_code_panel.custom_minimum_size = Vector2(360, 0)
	_code_panel.visible = false
	var cpsb := StyleBoxFlat.new()
	cpsb.bg_color = NFTheme.BG_SURFACE
	cpsb.border_color = NFTheme.BORDER_SUBTLE
	cpsb.border_width_left = 1
	cpsb.content_margin_left = 10
	cpsb.content_margin_right = 10
	cpsb.content_margin_top = 10
	cpsb.content_margin_bottom = 10
	_code_panel.add_theme_stylebox_override("panel", cpsb)
	right_split.add_child(_code_panel)
	right_split.split_offset = -380

	var code_vb := VBoxContainer.new()
	code_vb.add_theme_constant_override("separation", 6)
	_code_panel.add_child(code_vb)

	var lbl_code := NFTheme.make_section_header("Compiled Output", Color(0.95, 0.80, 0.42))
	lbl_code.clip_text = true
	code_vb.add_child(lbl_code)

	_code_tabs = TabContainer.new()
	_code_tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	code_vb.add_child(_code_tabs)

	_code_preview = CodeEdit.new()
	_code_preview.name = "Source"
	_code_preview.editable = false
	_code_preview.gutters_draw_line_numbers = true
	_code_preview.add_theme_font_size_override("font_size", 12)
	_code_tabs.add_child(_code_preview)

	_header_preview = CodeEdit.new()
	_header_preview.name = "Header (.h)"
	_header_preview.editable = false
	_header_preview.gutters_draw_line_numbers = true
	_header_preview.add_theme_font_size_override("font_size", 12)
	_code_tabs.add_child(_header_preview)

	# Search Popup & Dialogs
	_search_popup = SearchPopup.new()
	_search_popup.node_chosen.connect(_on_node_chosen)
	add_child(_search_popup)

	_build_template_dialog()

	_group_dialog = ConfirmationDialog.new()
	_group_dialog.title = "Add Comment Group Frame"
	var gvb := VBoxContainer.new()
	_group_title_edit = LineEdit.new()
	_group_title_edit.placeholder_text = "e.g. Camera Orbit & Shake"
	gvb.add_child(_group_title_edit)
	_group_dialog.add_child(gvb)
	_group_dialog.confirmed.connect(_on_confirm_add_group)
	add_child(_group_dialog)

	_node_ctx_menu = PopupMenu.new()
	_node_ctx_menu.add_item("Open SubGraph in New Tab ↗", 7)
	_node_ctx_menu.add_item("Toggle Breakpoint 🔴", 5)
	_node_ctx_menu.add_separator()
	_node_ctx_menu.add_item("Duplicate Node (Ctrl+D)", 1)
	_node_ctx_menu.add_item("Copy Selected (Ctrl+C)", 6)
	_node_ctx_menu.add_item("Disconnect All Wires", 2)
	_node_ctx_menu.add_item("Wrap Selected in Group (Ctrl+G)", 3)
	_node_ctx_menu.add_separator()
	_node_ctx_menu.add_item("Delete Node", 4)
	_node_ctx_menu.id_pressed.connect(_on_node_ctx_action)
	add_child(_node_ctx_menu)

	_close_confirm_dlg = ConfirmationDialog.new()
	_close_confirm_dlg.title = "Unsaved Graph Changes"
	_close_confirm_dlg.ok_button_text = "Save & Close"
	_close_confirm_dlg.add_button("Discard", true, "discard")
	_close_confirm_dlg.confirmed.connect(_on_close_dlg_save)
	_close_confirm_dlg.custom_action.connect(_on_close_dlg_action)
	add_child(_close_confirm_dlg)

	_rename_dialog = ConfirmationDialog.new()
	_rename_dialog.title = "Refactor Rename"
	var rvb := VBoxContainer.new()
	_rename_edit = LineEdit.new()
	_rename_edit.placeholder_text = "new_identifier"
	rvb.add_child(_rename_edit)
	_rename_dialog.add_child(rvb)
	_rename_dialog.confirmed.connect(_on_confirm_rename)
	add_child(_rename_dialog)

func _build_template_dialog() -> void:
	_tpl_dialog = ConfirmationDialog.new()
	_tpl_dialog.title = "New Graph From Starter Template"
	_tpl_dialog.ok_button_text = "Create Graph"

	var vb := VBoxContainer.new()
	vb.custom_minimum_size = Vector2(480, 360)
	vb.add_theme_constant_override("separation", 8)
	_tpl_dialog.add_child(vb)

	var lbl_pick := Label.new()
	lbl_pick.text = "Pick a ready-to-use game system (every slider is editable inside the blocks!):"
	lbl_pick.add_theme_font_size_override("font_size", 12)
	vb.add_child(lbl_pick)

	_tpl_list = ItemList.new()
	_tpl_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var tpls := Templates.list_templates()
	for t in tpls:
		var idx := _tpl_list.add_item(str(t.title))
		_tpl_list.set_item_metadata(idx, t)
	_tpl_list.item_selected.connect(_on_template_selected)
	vb.add_child(_tpl_list)

	_tpl_desc_lbl = Label.new()
	_tpl_desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tpl_desc_lbl.add_theme_font_size_override("font_size", 11)
	_tpl_desc_lbl.add_theme_color_override("font_color", Color(0.76, 0.90, 1.0))
	vb.add_child(_tpl_desc_lbl)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var l_nm := Label.new()
	l_nm.text = "Name:"
	row.add_child(l_nm)
	_tpl_name_edit = LineEdit.new()
	_tpl_name_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(_tpl_name_edit)

	var l_bc := Label.new()
	l_bc.text = "Node:"
	row.add_child(l_bc)
	_tpl_base_opt = OptionButton.new()
	for bc in T.BASE_CLASSES:
		_tpl_base_opt.add_item(bc)
	row.add_child(_tpl_base_opt)
	vb.add_child(row)

	_tpl_dialog.confirmed.connect(_on_confirm_template)
	add_child(_tpl_dialog)

func _sync_frame_rects() -> void:
	if current_graph == null:
		return
	for grp in current_graph.groups:
		var gid := int(grp.get("id", 0))
		if _group_frames.has(gid) and is_instance_valid(_group_frames[gid]):
			var gf = _group_frames[gid]
			grp["pos"] = [snappedf(gf.position_offset.x, 1.0), snappedf(gf.position_offset.y, 1.0)]
			grp["size"] = [snappedf(gf.size.x, 1.0), snappedf(gf.size.y, 1.0)]

# --- UNDO / REDO ---
func _push_undo() -> void:
	if current_graph == null:
		return
	_sync_frame_rects()
	_undo_stack.append(current_graph.to_dict().duplicate(true))
	if _undo_stack.size() > MAX_UNDO:
		_undo_stack.pop_front()
	_redo_stack.clear()
	_mark_active_dirty(true)
	_sync_undo_buttons()

func _sync_undo_buttons() -> void:
	if _btn_undo:
		_btn_undo.disabled = _undo_stack.is_empty()
	if _btn_redo:
		_btn_redo.disabled = _redo_stack.is_empty()

func undo() -> bool:
	if current_graph == null or _undo_stack.is_empty():
		return false
	_redo_stack.append(current_graph.to_dict().duplicate(true))
	var prev: Dictionary = _undo_stack.pop_back()
	current_graph.apply_dict(prev)
	_mark_active_dirty(true)
	_reload_ui_from_current_graph()
	_sync_undo_buttons()
	return true

func redo() -> bool:
	if current_graph == null or _redo_stack.is_empty():
		return false
	_undo_stack.append(current_graph.to_dict().duplicate(true))
	var nxt: Dictionary = _redo_stack.pop_back()
	current_graph.apply_dict(nxt)
	_mark_active_dirty(true)
	_reload_ui_from_current_graph()
	_sync_undo_buttons()
	return true

func duplicate_selected_nodes() -> int:
	if current_graph == null:
		return 0
	var sel_ids: Array[int] = []
	for id in _widgets:
		var w: NodeWidget = _widgets[id]
		if w.selected:
			sel_ids.append(int(id))
	if sel_ids.is_empty():
		return 0
	_push_undo()
	var id_map: Dictionary = {} # old_id -> new_id
	for old_id in sel_ids:
		var orig: Dictionary = current_graph.find_node(old_id)
		if orig.is_empty():
			continue
		var p = orig.get("pos", [0.0, 0.0])
		var new_pos := Vector2(float(p[0]) + 40.0, float(p[1]) + 40.0)
		var cloned: Dictionary = current_graph.add_node(
			str(orig.get("type", "")),
			new_pos,
			orig.get("props", {}),
			orig.get("inputs", {})
		)
		id_map[old_id] = int(cloned.id)
	# Also duplicate internal wires connecting duplicated nodes!
	var orig_conns: Array = current_graph.connections.duplicate(true)
	for c in orig_conns:
		var fn := int(c.from_node)
		var tn := int(c.to_node)
		if id_map.has(fn) and id_map.has(tn):
			current_graph.add_connection(int(id_map[fn]), str(c.from_port), int(id_map[tn]), str(c.to_port), false)
	_rebuild_canvas()
	for new_id in id_map.values():
		if _widgets.has(int(new_id)):
			_widgets[int(new_id)].selected = true
	_update_code_preview()
	return id_map.size()

func _apply_mode_visibility() -> void:
	_mode_btn.text = "Pro" if _pro_mode else "Simple"
	_mode_btn.set_pressed_no_signal(_pro_mode)
	_code_btn.set_pressed_no_signal(_pro_mode)
	_code_panel.visible = _pro_mode

func _refresh_project_graphs() -> void:
	_all_project_graphs.clear()
	_scan_dir_for_graphs("res://", _all_project_graphs)
	_all_project_graphs.sort()
	_rebuild_graph_list_items()

func _rebuild_graph_list_items() -> void:
	if _graph_list == null:
		return
	var needle := _graph_filter_edit.text.strip_edges().to_lower() if _graph_filter_edit else ""
	_suppress_tab_signals = true
	_graph_list.clear()
	for p in _all_project_graphs:
		var fn := p.get_file()
		if not needle.is_empty() and fn.to_lower().find(needle) == -1 and p.to_lower().find(needle) == -1:
			continue
		var idx := _graph_list.add_item(fn)
		_graph_list.set_item_metadata(idx, p)
		_graph_list.set_item_tooltip(idx, p)
	_suppress_tab_signals = false
	_sync_graph_list_selection()

func _sync_graph_list_selection() -> void:
	if _graph_list == null or current_graph == null:
		return
	var cur_p := str(current_graph.source_path)
	_suppress_tab_signals = true
	_graph_list.deselect_all()
	for i in _graph_list.item_count:
		if str(_graph_list.get_item_metadata(i)) == cur_p:
			_graph_list.select(i)
			break
	_suppress_tab_signals = false

func _scan_dir_for_graphs(dir_path: String, out: Array[String]) -> void:
	var da := DirAccess.open(dir_path)
	if not da:
		return
	da.list_dir_begin()
	var fname := da.get_next()
	while not fname.is_empty():
		if fname.begins_with(".") or fname == "addons":
			fname = da.get_next()
			continue
		var full := dir_path.path_join(fname)
		if da.current_is_dir():
			_scan_dir_for_graphs(full, out)
		elif fname.ends_with(".nfg.json"):
			out.append(full)
		fname = da.get_next()
	da.list_dir_end()

func _open_graph_file(path: String) -> void:
	open_graph_file(path)

func open_graph_file(path: String) -> bool:
	if path.is_empty():
		return false
	# If already open in a tab, switch to it WITHOUT losing unsaved edits!
	for i in _open_docs.size():
		var d: Dictionary = _open_docs[i]
		if str(d.get("key", "")) == path or (d.get("graph") != null and str(d["graph"].source_path) == path):
			_switch_to_doc(i)
			return true
	var g = GraphModel.load_from_file(path)
	if g == null:
		return _failure("Cannot load %s. Check the file format or Recover." % path)
	_open_or_focus_graph_model(g, false)
	return true

func open_graph_from_selected_scene_node() -> bool:
	var sel := Compat.get_selected_nodes(plugin)
	if sel.is_empty():
		if _status_label:
			_status_label.text = "Select a node in Godot's Scene Tree first"
			_status_label.add_theme_color_override("font_color", Color(1.0, 0.78, 0.35))
		return false
	var info := Compat.resolve_nodeforge_from_scene_node(sel[0] as Node)
	if str(info.get("kind", "")) == "logic" and not str(info.get("path", "")).is_empty():
		return open_graph_file(str(info.path))
	if _status_label:
		_status_label.text = "Selected node has no NodeForge Logic script attached"
		_status_label.add_theme_color_override("font_color", Color(1.0, 0.78, 0.35))
	return false

func _doc_tab_title(doc: Dictionary) -> String:
	var g = doc.get("graph")
	var base := str(g.source_path).get_file() if (g and not str(g.source_path).is_empty()) else (str(g.graph_name) if g else "Untitled")
	return (base + " ●") if bool(doc.get("dirty", false)) else base

func _refresh_doc_tabs_ui() -> void:
	if _doc_tabs == null:
		return
	_suppress_tab_signals = true
	while _doc_tabs.tab_count > _open_docs.size():
		_doc_tabs.remove_tab(_doc_tabs.tab_count - 1)
	for i in _open_docs.size():
		var title := _doc_tab_title(_open_docs[i])
		var g = _open_docs[i].get("graph")
		var tip := str(g.source_path) if g else ""
		if i < _doc_tabs.tab_count:
			_doc_tabs.set_tab_title(i, title)
			_doc_tabs.set_tab_tooltip(i, tip)
		else:
			_doc_tabs.add_tab(title)
			_doc_tabs.set_tab_tooltip(i, tip)
	if _active_doc_idx >= 0 and _active_doc_idx < _doc_tabs.tab_count:
		_doc_tabs.current_tab = _active_doc_idx
	_suppress_tab_signals = false

func _mark_active_dirty(dirty: bool) -> void:
	if _active_doc_idx < 0 or _active_doc_idx >= _open_docs.size():
		return
	if dirty and _draft_timer.is_stopped():
		_draft_timer.start()
	if bool(_open_docs[_active_doc_idx].get("dirty", false)) == dirty:
		return
	_open_docs[_active_doc_idx]["dirty"] = dirty
	_refresh_doc_tabs_ui()

func _snapshot_active_doc_state() -> void:
	if _active_doc_idx < 0 or _active_doc_idx >= _open_docs.size():
		return
	_sync_frame_rects()
	var doc: Dictionary = _open_docs[_active_doc_idx]
	doc["undo"] = _undo_stack.duplicate()
	doc["redo"] = _redo_stack.duplicate()
	if _graph_edit:
		doc["scroll"] = _graph_edit.scroll_offset
		doc["zoom"] = _graph_edit.zoom
		doc["has_view"] = true

func _open_or_focus_graph_model(graph: RefCounted, mark_dirty: bool = false) -> void:
	if graph == null:
		return
	var key := str(graph.source_path)
	if key.is_empty():
		_unsaved_seq += 1
		key = "unsaved:%d" % _unsaved_seq
	# Reuse existing tab if same file key is already open
	for i in _open_docs.size():
		if str(_open_docs[i].get("key", "")) == key:
			_switch_to_doc(i)
			return
	_snapshot_active_doc_state()
	_open_docs.append({
		"key": key,
		"disk": _disk_state(key),
		"graph": graph,
		"dirty": mark_dirty,
		"undo": [],
		"redo": [],
		"scroll": Vector2.ZERO,
		"zoom": 1.0,
		"has_view": false,
	})
	_active_doc_idx = -1
	_switch_to_doc(_open_docs.size() - 1)
	if mark_dirty:
		_draft_timer.start()

func _switch_to_doc(idx: int) -> void:
	if idx < 0 or idx >= _open_docs.size():
		return
	if idx == _active_doc_idx and current_graph == _open_docs[idx].get("graph"):
		_refresh_doc_tabs_ui()
		_sync_graph_list_selection()
		return
	if _active_doc_idx >= 0 and _active_doc_idx < _open_docs.size():
		_snapshot_active_doc_state()
	_active_doc_idx = idx
	var doc: Dictionary = _open_docs[idx]
	current_graph = doc["graph"]
	_undo_stack = (doc.get("undo", []) as Array).duplicate()
	_redo_stack = (doc.get("redo", []) as Array).duplicate()
	_live_node_glows.clear()
	_live_wire_glows.clear()
	_sync_undo_buttons()
	_reload_ui_from_current_graph()
	_refresh_doc_tabs_ui()
	_sync_graph_list_selection()
	if bool(doc.get("has_view", false)) and _graph_edit:
		_graph_edit.zoom = float(doc.get("zoom", 1.0))
		_graph_edit.scroll_offset = doc.get("scroll", Vector2.ZERO)
		_fit_frames_left = 0
	else:
		request_fit_view()

func cycle_open_tab(step: int) -> void:
	if _open_docs.size() <= 1:
		return
	var nxt := (_active_doc_idx + step + _open_docs.size()) % _open_docs.size()
	_switch_to_doc(nxt)

func _on_doc_tab_changed(tab_idx: int) -> void:
	if _suppress_tab_signals:
		return
	_switch_to_doc(tab_idx)

func _on_doc_tab_rearranged(idx_to: int) -> void:
	if _active_doc_idx < 0 or _active_doc_idx >= _open_docs.size() or idx_to < 0 or idx_to >= _open_docs.size():
		return
	var moved: Dictionary = _open_docs[_active_doc_idx]
	_open_docs.remove_at(_active_doc_idx)
	_open_docs.insert(idx_to, moved)
	_active_doc_idx = idx_to

func _request_close_doc(idx: int) -> void:
	if idx < 0 or idx >= _open_docs.size():
		return
	if bool(_open_docs[idx].get("dirty", false)):
		_pending_close_idx = idx
		var nm := _doc_tab_title(_open_docs[idx]).replace(" ●", "")
		_close_confirm_dlg.dialog_text = "'%s' has unsaved changes. Save & compile before closing?" % nm
		_close_confirm_dlg.popup_centered(Vector2i(420, 120))
		return
	close_doc_immediate(idx)

func _on_close_dlg_save() -> void:
	if _pending_close_idx < 0 or _pending_close_idx >= _open_docs.size():
		return
	var target := _pending_close_idx
	_pending_close_idx = -1
	_switch_to_doc(target)
	if save_and_compile_current():
		close_doc_immediate(target)

func _on_close_dlg_action(act: StringName) -> void:
	if str(act) == "discard" and _pending_close_idx >= 0:
		var target := _pending_close_idx
		_pending_close_idx = -1
		_close_confirm_dlg.hide()
		Drafts.clear(_open_docs[target].graph.source_path)
		_refresh_recovery()
		close_doc_immediate(target)

func close_doc_immediate(idx: int) -> void:
	if idx < 0 or idx >= _open_docs.size():
		return
	_snapshot_active_doc_state()
	_open_docs.remove_at(idx)
	if _open_docs.is_empty():
		_active_doc_idx = -1
		_open_or_focus_graph_model(fresh_template("blank", "untitled_graph"), false)
		return
	var next_idx := clampi(idx if idx < _open_docs.size() else _open_docs.size() - 1, 0, _open_docs.size() - 1)
	_active_doc_idx = -1
	_switch_to_doc(next_idx)

func get_open_doc_count() -> int:
	return _open_docs.size()

func is_active_doc_dirty() -> bool:
	return _active_doc_idx >= 0 and _active_doc_idx < _open_docs.size() and bool(_open_docs[_active_doc_idx].get("dirty", false))

func save_all_dirty_docs() -> int:
	var saved := 0
	var orig := _active_doc_idx
	for i in _open_docs.size():
		if bool(_open_docs[i].get("dirty", false)):
			_switch_to_doc(i)
			if save_and_compile_current():
				saved += 1
	if orig >= 0 and orig < _open_docs.size() and orig != _active_doc_idx:
		_switch_to_doc(orig)
	return saved

func _process(delta: float) -> void:
	if _fit_frames_left > 0 and visible:
		_fit_frames_left -= 1
		if _fit_frames_left == 0:
			fit_view()
	# Smooth decay for Live Visual Debugger node glow & active wire energy!
	if not _live_node_glows.is_empty():
		var rem_n: Array = []
		for nid in _live_node_glows:
			var st: Dictionary = _live_node_glows[nid]
			st["v"] = maxf(0.0, float(st["v"]) - delta * 2.0)
			if _widgets.has(nid) and is_instance_valid(_widgets[nid]):
				_widgets[nid].set_live_glow(float(st["v"]), bool(st["bp"]))
			if float(st["v"]) <= 0.001:
				rem_n.append(nid)
		for rn in rem_n:
			_live_node_glows.erase(rn)
	if not _live_wire_glows.is_empty() and _graph_edit and _graph_edit.has_method("set_connection_activity"):
		var rem_w: Array = []
		for wk in _live_wire_glows:
			var ws: Dictionary = _live_wire_glows[wk]
			ws["v"] = maxf(0.0, float(ws["v"]) - delta * 2.2)
			_graph_edit.call("set_connection_activity", ws["fn"], int(ws["fp"]), ws["tn"], int(ws["tp"]), float(ws["v"]))
			if float(ws["v"]) <= 0.001:
				rem_w.append(wk)
		for rw in rem_w:
			_live_wire_glows.erase(rw)

func on_live_debug_hit(graph_path: String, node_id: int, is_bp: bool, vars_snapshot: Dictionary) -> void:
	if current_graph == null:
		return
	var cur_src := str(current_graph.source_path)
	var cur_nm := str(current_graph.graph_name)
	if graph_path != cur_src and graph_path != cur_nm and graph_path.get_file() != cur_src.get_file():
		# Auto-jump to matching open tab (or open file) when a Breakpoint fires in another script!
		if visible and is_bp and not graph_path.is_empty() and FileAccess.file_exists(graph_path):
			open_graph_file(graph_path)
		else:
			return
	if current_graph == null:
		return
	_live_node_glows[node_id] = {"v": 1.0, "bp": is_bp}
	if _widgets.has(node_id) and is_instance_valid(_widgets[node_id]):
		_widgets[node_id].set_live_glow(1.0, is_bp)
	if _graph_edit and _graph_edit.has_method("set_connection_activity"):
		for c in current_graph.connections:
			var fn_id := int(c.from_node)
			var tn_id := int(c.to_node)
			if fn_id == node_id or tn_id == node_id:
				if _widgets.has(fn_id) and _widgets.has(tn_id):
					var fw: NodeWidget = _widgets[fn_id]
					var tw: NodeWidget = _widgets[tn_id]
					var fp := fw.find_output_port_index(str(c.from_port))
					var tp := tw.find_input_port_index(str(c.to_port))
					if fp >= 0 and tp >= 0:
						var wk := "%s|%d|%s|%d" % [fw.name, fp, tw.name, tp]
						_live_wire_glows[wk] = {"fn": fw.name, "fp": fp, "tn": tw.name, "tp": tp, "v": 1.0}
						_graph_edit.call("set_connection_activity", fw.name, fp, tw.name, tp, 1.0)
	for vn in vars_snapshot:
		if _var_live_labels.has(vn) and is_instance_valid(_var_live_labels[vn]):
			(_var_live_labels[vn] as Label).text = "= " + str(vars_snapshot[vn])
			(_var_live_labels[vn] as Label).visible = true
	if _status_label:
		var nd_title := (str(_widgets[node_id].title) if _widgets.has(node_id) else ("#%d" % node_id)).replace("🔴 ", "")
		_status_label.text = ("🔴 BREAKPOINT #%d · %s" if is_bp else "🐞 LIVE #%d · %s") % [node_id, nd_title]
		_status_label.add_theme_color_override("font_color", Color(1.0, 0.36, 0.36) if is_bp else Color(0.28, 1.0, 0.62))
	if is_bp:
		focus_node(node_id)

func focus_node(node_id: int) -> void:
	if not _widgets.has(node_id) or not is_instance_valid(_widgets[node_id]) or _graph_edit == null:
		return
	for id in _widgets:
		if is_instance_valid(_widgets[id]):
			_widgets[id].selected = (int(id) == node_id)
	var w: NodeWidget = _widgets[node_id]
	var z := maxf(0.5, _graph_edit.zoom)
	var center := w.position_offset + Vector2(maxf(220.0, w.size.x), maxf(100.0, w.size.y)) * 0.5
	_graph_edit.scroll_offset = center * z - _graph_edit.size * 0.5

func open_find_bar() -> void:
	if _find_bar:
		_find_bar.visible = true
		_find_edit.grab_focus()
		_find_edit.select_all()
		_on_find_text_changed(_find_edit.text)

func _on_find_text_changed(q: String) -> void:
	_find_matches.clear()
	_find_idx = 0
	var needle := q.strip_edges().to_lower()
	if current_graph and not needle.is_empty():
		for n in current_graph.nodes:
			var nid := int(n.id)
			var w_title := str(_widgets[nid].title) if _widgets.has(nid) else ""
			var hay := (w_title + " " + str(n.get("type", "")) + " " + JSON.stringify(n.get("props", {}))).to_lower()
			if hay.find(needle) != -1:
				_find_matches.append(nid)
	if _find_matches.is_empty():
		_find_count_lbl.text = "0/0"
	else:
		_find_count_lbl.text = "1/%d" % _find_matches.size()
		focus_node(_find_matches[0])

func _step_find(delta_i: int) -> void:
	if _find_matches.is_empty():
		return
	_find_idx = (_find_idx + delta_i + _find_matches.size()) % _find_matches.size()
	_find_count_lbl.text = "%d/%d" % [_find_idx + 1, _find_matches.size()]
	focus_node(_find_matches[_find_idx])

func copy_selected_nodes() -> int:
	if current_graph == null:
		return 0
	var sel_ids: Array[int] = []
	for id in _widgets:
		if is_instance_valid(_widgets[id]) and _widgets[id].selected:
			sel_ids.append(int(id))
	if sel_ids.is_empty():
		return 0
	var clip: Dictionary = current_graph.serialize_subset(sel_ids)
	if clip.is_empty():
		return 0
	DisplayServer.clipboard_set("NODEFORGE_CLIP_V1:" + JSON.stringify(clip))
	if _status_label:
		_status_label.text = "Copied %d node(s) — paste in any graph with Ctrl+V!" % sel_ids.size()
		_status_label.add_theme_color_override("font_color", Color(0.42, 0.92, 1.0))
	return sel_ids.size()

func paste_clipboard_nodes() -> int:
	if current_graph == null:
		return 0
	var raw := DisplayServer.clipboard_get()
	if not raw.begins_with("NODEFORGE_CLIP_V1:"):
		return 0
	var parsed = JSON.parse_string(raw.substr("NODEFORGE_CLIP_V1:".length()))
	if not (parsed is Dictionary):
		return 0
	_push_undo()
	var anchor := (_graph_edit.scroll_offset + _graph_edit.size * 0.30) / maxf(0.25, _graph_edit.zoom)
	var created: Array[int] = current_graph.paste_subset(parsed, anchor)
	_rebuild_canvas()
	for id in _widgets:
		if is_instance_valid(_widgets[id]):
			_widgets[id].selected = created.has(int(id))
	_update_code_preview()
	if _status_label and not created.is_empty():
		_status_label.text = "Pasted %d node(s)!" % created.size()
		_status_label.add_theme_color_override("font_color", Color(0.42, 0.96, 0.65))
	return created.size()

func request_fit_view() -> void:
	_fit_frames_left = 2

func _load_graph_model(graph: RefCounted) -> void:
	_open_or_focus_graph_model(graph, false)

func fit_view() -> void:
	if _graph_edit == null or _widgets.is_empty():
		return
	var min_p := Vector2(INF, INF)
	var max_p := Vector2(-INF, -INF)
	for id in _widgets:
		var w: NodeWidget = _widgets[id]
		if not is_instance_valid(w):
			continue
		var sz := Vector2(maxf(250.0, w.size.x), maxf(115.0, w.size.y))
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
	var z := clampf(minf((vp.x - 80.0) / span.x, (vp.y - 110.0) / span.y), 0.45, 1.0)
	_graph_edit.zoom = z
	var center := (min_p + max_p) * 0.5
	_graph_edit.scroll_offset = center * z - Vector2(vp.x * 0.5, vp.y * 0.5 + 18.0)

func _on_graph_gui_input(event: InputEvent) -> void:
	if current_graph == null or not (event is InputEventMouseButton):
		return
	var mb := event as InputEventMouseButton
	if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed and mb.double_click and _graph_edit.has_method("get_closest_connection_at_point"):
		var hit: Dictionary = _graph_edit.get_closest_connection_at_point(mb.position, 14.0)
		if hit.is_empty():
			return
		var fw := _find_widget_by_name(hit.get("from_node", &""))
		var tw := _find_widget_by_name(hit.get("to_node", &""))
		if not fw or not tw:
			return
		var fp := int(hit.get("from_port", -1))
		var tp := int(hit.get("to_port", -1))
		var fn := fw.get_output_port_name(fp)
		var tn := tw.get_input_port_name(tp)
		if fn.is_empty() or tn.is_empty():
			return
		_push_undo()
		var is_ex := fw.is_output_exec(fp)
		current_graph.remove_connection(fw.node_id, fn, tw.node_id, tn)
		var spawn_pos := (_graph_edit.scroll_offset + mb.position) / maxf(0.25, _graph_edit.zoom) - Vector2(24.0, 18.0)
		var dot_nd: Dictionary = current_graph.add_node("flow/reroute" if is_ex else "util/reroute", spawn_pos)
		current_graph.add_connection(fw.node_id, fn, int(dot_nd.id), "in", is_ex)
		current_graph.add_connection(int(dot_nd.id), "out", tw.node_id, tn, is_ex)
		_rebuild_canvas()
		_update_code_preview()
		accept_event()

func _reload_ui_from_current_graph() -> void:
	if current_graph == null:
		return
	_suppress_graph_signals = true
	_graph_name_edit.text = str(current_graph.graph_name)
	_output_edit.text = str(current_graph.output_path)

	var bc_idx := T.BASE_CLASSES.find(str(current_graph.base_class))
	_base_class_opt.selected = maxi(0, bc_idx)
	if _custom_base_edit:
		_custom_base_edit.text = "" if bc_idx >= 0 else str(current_graph.base_class)
	if _class_name_edit:
		_class_name_edit.text = str(current_graph.class_name_str)
	_sync_resource_buttons()

	var lang_idx := T.TARGET_LANGUAGES.find(str(current_graph.target_language))
	_lang_opt.selected = maxi(0, lang_idx)

	if _debug_btn:
		_debug_btn.set_pressed_no_signal(bool(current_graph.debug_trace))
	_rebuild_variable_panel()
	_rebuild_function_panel()
	_rebuild_canvas(false)
	_suppress_graph_signals = false
	_update_code_preview()

func _rebuild_variable_panel() -> void:
	_var_live_labels.clear()
	for ch in _var_list_box.get_children():
		ch.queue_free()
	if not current_graph:
		return
	for v in current_graph.variables:
		var vname := str(v.get("name", ""))
		var vtype := str(v.get("type", T.FLOAT))
		var card_panel := NFTheme.make_card_panel(8, 6)
		var card := VBoxContainer.new()
		card.add_theme_constant_override("separation", 5)
		card_panel.add_child(card)

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 4)

		var dot := ColorRect.new()
		dot.color = T.port_color(vtype)
		dot.custom_minimum_size = Vector2(7, 7)
		dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(dot)

		var lbl := Label.new()
		lbl.text = vname
		lbl.tooltip_text = "%s (%s)" % [vname, T.friendly_type(vtype)]
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.clip_text = true
		lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		lbl.add_theme_font_size_override("font_size", 11)
		row.add_child(lbl)

		var live_lbl := Label.new()
		live_lbl.visible = false
		live_lbl.add_theme_font_size_override("font_size", 10)
		live_lbl.add_theme_color_override("font_color", Color(0.32, 1.0, 0.66))
		row.add_child(live_lbl)
		_var_live_labels[vname] = live_lbl

		var btn_ren := Button.new()
		btn_ren.text = "✎"
		btn_ren.tooltip_text = "Refactor Rename variable across entire graph"
		NFTheme.style_mini_button(btn_ren)
		btn_ren.pressed.connect(func(): _open_rename_dialog("var", vname))
		row.add_child(btn_ren)

		var btn_get := Button.new()
		btn_get.text = "G"
		btn_get.tooltip_text = "Drop Get Variable block"
		NFTheme.style_mini_button(btn_get)
		btn_get.pressed.connect(func(): _spawn_var_node("var/get", vname))
		row.add_child(btn_get)

		var btn_set := Button.new()
		btn_set.text = "S"
		btn_set.tooltip_text = "Drop Set Variable block"
		NFTheme.style_mini_button(btn_set)
		btn_set.pressed.connect(func(): _spawn_var_node("var/set", vname))
		row.add_child(btn_set)

		var btn_del := Button.new()
		btn_del.text = "×"
		btn_del.tooltip_text = "Delete variable"
		NFTheme.style_mini_button(btn_del, true)
		btn_del.pressed.connect(func():
			_push_undo()
			current_graph.remove_variable(vname)
			_rebuild_variable_panel()
			_rebuild_canvas()
			_update_code_preview()
		)
		row.add_child(btn_del)
		card.add_child(row)

		# Inline default value & @export toggle on clean second row
		var val_ed := _create_var_default_editor(v)
		var val_row := HBoxContainer.new()
		val_row.add_theme_constant_override("separation", 6)
		var exp_cb := CheckBox.new()
		exp_cb.text = "Exp"
		exp_cb.add_theme_font_size_override("font_size", 10)
		exp_cb.add_theme_color_override("font_color", NFTheme.TEXT_MUTED)
		exp_cb.tooltip_text = "Show slider in Godot Inspector (@export)"
		exp_cb.button_pressed = bool(v.get("exported", true))
		exp_cb.toggled.connect(func(on: bool):
			_push_undo()
			v["exported"] = on
			_update_code_preview()
		)
		val_row.add_child(exp_cb)
		if val_ed:
			val_ed.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			val_row.add_child(val_ed)
		card.add_child(val_row)

		_var_list_box.add_child(card_panel)

func _create_var_default_editor(v: Dictionary) -> Control:
	var vtype := str(v.get("type", T.FLOAT))
	var cur = v.get("default", T.default_value(vtype))
	match vtype:
		T.FLOAT:
			var sb := SpinBox.new()
			sb.min_value = -100000.0
			sb.max_value = 100000.0
			sb.step = 0.1
			sb.value = float(cur) if cur != null else 0.0
			sb.value_changed.connect(func(nv: float):
				v["default"] = nv
				_update_code_preview()
			)
			return sb
		T.INT:
			var sb := SpinBox.new()
			sb.min_value = -100000
			sb.max_value = 100000
			sb.step = 1
			sb.rounded = true
			sb.value = int(cur) if cur != null else 0
			sb.value_changed.connect(func(nv: float):
				v["default"] = int(nv)
				_update_code_preview()
			)
			return sb
		T.BOOL:
			var cb := CheckBox.new()
			cb.text = "True"
			cb.button_pressed = bool(cur)
			cb.toggled.connect(func(nv: bool):
				v["default"] = nv
				_update_code_preview()
			)
			return cb
		T.STRING, T.NODE_PATH:
			var le := LineEdit.new()
			le.text = str(cur) if cur != null else ""
			le.text_changed.connect(func(nv: String):
				v["default"] = nv
				_update_code_preview()
			)
			return le
		T.RESOURCE, T.PACKED_SCENE, T.TEXTURE2D, T.AUDIO_STREAM, T.MATERIAL:
			var vb := VBoxContainer.new()
			vb.add_theme_constant_override("separation", 2)
			var sub_le := LineEdit.new()
			sub_le.placeholder_text = "Subtype (e.g. WeaponData)"
			sub_le.text = str(v.get("subtype", ""))
			sub_le.text_changed.connect(func(nv: String):
				v["subtype"] = nv.strip_edges()
				_update_code_preview()
			)
			vb.add_child(sub_le)
			var pth_le := LineEdit.new()
			pth_le.placeholder_text = "Optional res://...tres"
			pth_le.text = str(cur) if cur is String else ""
			pth_le.text_changed.connect(func(nv: String):
				v["default"] = nv.strip_edges()
				_update_code_preview()
			)
			vb.add_child(pth_le)
			return vb
		T.VEC3:
			var arr := [0.0, 0.0, 0.0]
			if cur is Array and cur.size() >= 3:
				arr = [float(cur[0]), float(cur[1]), float(cur[2])]
			var hb := HBoxContainer.new()
			hb.add_theme_constant_override("separation", 2)
			for i in 3:
				var sb := SpinBox.new()
				sb.min_value = -10000.0
				sb.max_value = 10000.0
				sb.step = 0.25
				sb.value = float(arr[i])
				sb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				var idx := i
				sb.value_changed.connect(func(nv: float):
					var a = v.get("default", [0.0, 0.0, 0.0])
					if not (a is Array) or a.size() < 3:
						a = [0.0, 0.0, 0.0]
					a[idx] = nv
					v["default"] = a
					_update_code_preview()
				)
				hb.add_child(sb)
			return hb
	return null

func _rebuild_function_panel() -> void:
	if _fn_list_box == null:
		return
	for ch in _fn_list_box.get_children():
		ch.queue_free()
	if not current_graph:
		return
	# Collect functions declared either in current_graph.functions or via fn/define nodes
	var seen := {}
	var fn_items: Array = []
	for f in current_graph.functions:
		var nm := str(f.get("name", ""))
		if not nm.is_empty() and not seen.has(nm):
			seen[nm] = true
			fn_items.append({"name": nm, "ret": str(f.get("return_type", "float"))})
	for n in current_graph.nodes:
		if str(n.get("type", "")) == "fn/define":
			var nm := str(n.get("props", {}).get("func_name", ""))
			if not nm.is_empty() and not seen.has(nm):
				seen[nm] = true
				fn_items.append({"name": nm, "ret": str(n.get("props", {}).get("return_type", "float"))})
	for item in fn_items:
		var fnm := str(item.name)
		var rtp := str(item.ret)
		var fcard := NFTheme.make_card_panel(8, 5)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 3)
		fcard.add_child(row)

		var lbl := Label.new()
		lbl.text = "%s() → %s" % [fnm, rtp]
		lbl.tooltip_text = "%s() -> %s" % [fnm, rtp]
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.clip_text = true
		lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		lbl.add_theme_font_size_override("font_size", 11)
		lbl.add_theme_color_override("font_color", Color(0.72, 0.90, 1.0))
		row.add_child(lbl)

		var b_ren := Button.new(); b_ren.text = "✎"; b_ren.tooltip_text = "Refactor Rename function"
		NFTheme.style_mini_button(b_ren)
		b_ren.pressed.connect(func(): _open_rename_dialog("fn", fnm))
		row.add_child(b_ren)

		var b_call := Button.new(); b_call.text = "Call"; b_call.tooltip_text = "Drop Call Function (Exec)"
		NFTheme.style_mini_button(b_call)
		b_call.pressed.connect(func(): _spawn_fn_node("fn/call", fnm))
		row.add_child(b_call)

		var b_pure := Button.new(); b_pure.text = "Fn"; b_pure.tooltip_text = "Drop Pure Function Call (Inline)"
		NFTheme.style_mini_button(b_pure)
		b_pure.pressed.connect(func(): _spawn_fn_node("fn/call_pure", fnm))
		row.add_child(b_pure)

		var b_del := Button.new(); b_del.text = "×"; b_del.tooltip_text = "Remove function"
		NFTheme.style_mini_button(b_del, true)
		b_del.pressed.connect(func():
			_push_undo()
			current_graph.remove_function(fnm)
			_rebuild_function_panel()
			_update_code_preview()
		)
		row.add_child(b_del)
		_fn_list_box.add_child(fcard)

func _on_add_function() -> void:
	if not current_graph:
		return
	var fnm := T.sanitize_ident(_new_fn_name.text.strip_edges(), "")
	if fnm.is_empty():
		return
	_push_undo()
	var rtp := _new_fn_ret.get_item_text(_new_fn_ret.selected)
	current_graph.add_function(fnm, rtp)
	var pos := (_graph_edit.scroll_offset + _graph_edit.size * 0.25) / maxf(0.25, _graph_edit.zoom)
	current_graph.add_node("fn/define", pos, {"func_name": fnm, "return_type": rtp, "a_type": "float", "b_type": "float", "c_type": "Variant"})
	_new_fn_name.text = ""
	_rebuild_function_panel()
	_rebuild_canvas()
	_update_code_preview()

func _spawn_fn_node(node_type: String, fnm: String) -> void:
	if not current_graph:
		return
	_push_undo()
	var pos := (_graph_edit.scroll_offset + _graph_edit.size * 0.35) / maxf(0.25, _graph_edit.zoom)
	current_graph.add_node(node_type, pos, {"func_name": fnm})
	_rebuild_canvas()
	_update_code_preview()

func _open_rename_dialog(kind: String, old_name: String) -> void:
	_rename_kind = kind
	_rename_old = old_name
	_rename_dialog.title = "Refactor Rename %s '%s'" % ["Variable" if kind == "var" else "Function", old_name]
	_rename_edit.text = old_name
	_rename_dialog.popup_centered(Vector2i(340, 120))
	_rename_edit.grab_focus()
	_rename_edit.select_all()

func _on_confirm_rename() -> void:
	if not current_graph:
		return
	var nv := _rename_edit.text.strip_edges()
	if nv.is_empty() or nv == _rename_old:
		return
	_push_undo()
	var res: Dictionary = current_graph.rename_variable(_rename_old, nv) if _rename_kind == "var" else current_graph.rename_function(_rename_old, nv)
	if bool(res.get("ok", false)):
		_rebuild_variable_panel()
		_rebuild_function_panel()
		_rebuild_canvas()
		_update_code_preview()
		_status_label.text = "Renamed '%s' -> '%s' (%d node(s) updated)" % [_rename_old, str(res.new_name), int(res.updated_nodes)]
		_status_label.add_theme_color_override("font_color", Color(0.42, 0.96, 0.72))
	else:
		_status_label.text = str(res.get("error", "Rename failed"))
		_status_label.add_theme_color_override("font_color", Color(1.0, 0.45, 0.42))

func _spawn_var_node(node_type: String, vname: String) -> void:
	if not current_graph:
		return
	_push_undo()
	var pos := (_graph_edit.scroll_offset + _graph_edit.size * 0.35) / maxf(0.25, _graph_edit.zoom)
	current_graph.add_node(node_type, pos, { "var_name": vname })
	_rebuild_canvas()
	_update_code_preview()

func _rebuild_canvas(sync_frames: bool = true) -> void:
	if sync_frames:
		_sync_frame_rects()
	_graph_edit.clear_connections()
	for id in _widgets:
		var w = _widgets[id]
		if is_instance_valid(w):
			_graph_edit.remove_child(w)
			w.queue_free()
	_widgets.clear()
	for gid in _group_frames:
		var gf = _group_frames[gid]
		if is_instance_valid(gf):
			# GraphEdit schedules frame ordering for the next idle turn.
			gf.name = "retired_%d" % gf.get_instance_id()
			gf.hide()
			gf.queue_free()
	_group_frames.clear()
	if not current_graph:
		return

	# 1. Render Comment Group Frames behind nodes
	if ClassDB.class_exists("GraphFrame"):
		for grp in current_graph.groups:
			var gf = ClassDB.instantiate("GraphFrame")
			if gf == null:
				continue
			var gid := int(grp.get("id", 0))
			gf.name = "NFGroup_%d" % gid
			gf.title = str(grp.get("title", "Group"))
			var p = grp.get("pos", [40.0, 40.0])
			var s = grp.get("size", [520.0, 260.0])
			var c = grp.get("color", [0.20, 0.34, 0.56, 0.42])
			gf.position_offset = Vector2(float(p[0]), float(p[1]))
			gf.size = Vector2(float(s[0]), float(s[1]))
			gf.autoshrink_enabled = false
			gf.tint_color_enabled = true
			gf.tint_color = Color(float(c[0]), float(c[1]), float(c[2]), float(c[3]))
			gf.dragged.connect(func(from_pos: Vector2, to_pos: Vector2):
				var delta := to_pos - from_pos
				var old_rect := Rect2(from_pos, gf.size)
				grp["pos"] = [snappedf(to_pos.x, 1.0), snappedf(to_pos.y, 1.0)]
				for nid in _widgets:
					var w: NodeWidget = _widgets[nid]
					if is_instance_valid(w) and not w.selected and old_rect.has_point(w.position_offset + Vector2(24, 24)):
						w.position_offset += delta
						var mnd: Dictionary = current_graph.find_node(int(nid))
						if not mnd.is_empty():
							mnd["pos"] = [snappedf(w.position_offset.x, 1.0), snappedf(w.position_offset.y, 1.0)]
				_mark_active_dirty(true)
			)
			if gf.has_signal("resize_end"):
				gf.resize_end.connect(func(new_sz: Vector2):
					grp["size"] = [snappedf(new_sz.x, 1.0), snappedf(new_sz.y, 1.0)]
					_mark_active_dirty(true)
				)
			_graph_edit.add_child(gf)
			_group_frames[gid] = gf

	# 2. Render GraphNodes
	for nd in current_graph.nodes:
		var w := NodeWidget.new()
		w.setup(nd, current_graph)
		w.data_changed.connect(func():
			_mark_active_dirty(true)
			_update_code_preview()
		)
		w.dragged.connect(func(_from_pos: Vector2, to_pos: Vector2):
			nd["pos"] = [snappedf(to_pos.x, 1.0), snappedf(to_pos.y, 1.0)]
			_mark_active_dirty(true)
		)
		_graph_edit.add_child(w)
		_widgets[int(nd.id)] = w

	# 3. Restore wires
	for c in current_graph.connections:
		var fw: NodeWidget = _widgets.get(int(c.from_node), null)
		var tw: NodeWidget = _widgets.get(int(c.to_node), null)
		if fw and tw:
			var fp := fw.find_output_port_index(str(c.from_port))
			var tp := tw.find_input_port_index(str(c.to_port))
			if fp >= 0 and tp >= 0:
				_graph_edit.connect_node(fw.name, fp, tw.name, tp)

func _find_widget_by_name(wname: StringName) -> NodeWidget:
	for id in _widgets:
		var w: NodeWidget = _widgets[id]
		if w.name == wname:
			return w
	return null

func _find_group_id_by_name(gname: StringName) -> int:
	for gid in _group_frames:
		if _group_frames[gid].name == gname:
			return int(gid)
	return -1

## Beginner Quality-of-Life: when wiring an exec pin from Every Frame / Every Physics Tick
## (or any chain descending from one) into a node that accepts `delta`, auto-connect Delta Time!
func _auto_wire_delta_if_helpful(from_node_id: int, to_node_id: int) -> void:
	if current_graph == null:
		return
	var to_nd: Dictionary = current_graph.find_node(to_node_id)
	if to_nd.is_empty():
		return
	var to_def := Registry.get_def(str(to_nd.get("type", "")), str(current_graph.base_class))
	var wants_delta := false
	for ip in to_def.get("inputs", []):
		if str(ip.name) == "delta":
			wants_delta = true
			break
	if not wants_delta or not current_graph.get_input_connection(to_node_id, "delta").is_empty():
		return
	var from_nd: Dictionary = current_graph.find_node(from_node_id)
	var ft := str(from_nd.get("type", ""))
	if ft == "event/process" or ft == "event/physics_process":
		current_graph.add_connection(from_node_id, "delta", to_node_id, "delta", false)
	else:
		var up_evt := Validator._find_upstream_delta_event(current_graph, from_node_id, 0)
		if up_evt > 0:
			current_graph.add_connection(up_evt, "delta", to_node_id, "delta", false)

func _on_connection_request(from_node: StringName, from_port: int, to_node: StringName, to_port: int) -> void:
	if _suppress_graph_signals or not current_graph:
		return
	var fw := _find_widget_by_name(from_node)
	var tw := _find_widget_by_name(to_node)
	if not fw or not tw or fw == tw:
		return
	var f_name := fw.get_output_port_name(from_port)
	var t_name := tw.get_input_port_name(to_port)
	if f_name.is_empty() or t_name.is_empty():
		return
	_push_undo()
	var is_exec := fw.is_output_exec(from_port)
	current_graph.add_connection(fw.node_id, f_name, tw.node_id, t_name, is_exec)
	if is_exec:
		_auto_wire_delta_if_helpful(fw.node_id, tw.node_id)
	_rebuild_canvas()
	_update_code_preview()

func _on_disconnection_request(from_node: StringName, from_port: int, to_node: StringName, to_port: int) -> void:
	if _suppress_graph_signals or not current_graph:
		return
	var fw := _find_widget_by_name(from_node)
	var tw := _find_widget_by_name(to_node)
	if not fw or not tw:
		return
	_push_undo()
	current_graph.remove_connection(fw.node_id, fw.get_output_port_name(from_port), tw.node_id, tw.get_input_port_name(to_port))
	_rebuild_canvas()
	_update_code_preview()

func _on_connection_to_empty(from_node: StringName, from_port: int, release_position: Vector2) -> void:
	if not current_graph:
		return
	var fw := _find_widget_by_name(from_node)
	if not fw:
		return
	var p_name := fw.get_output_port_name(from_port)
	var p_type := fw.get_nf_output_port_type(from_port)
	if p_name.is_empty():
		return
	_pending_spawn_pos = (_graph_edit.scroll_offset + release_position) / maxf(0.25, _graph_edit.zoom)
	_pending_wire = {
		"node_id": fw.node_id,
		"port_name": p_name,
		"port_type": p_type,
		"from_output": true,
	}
	var screen_pt := Vector2i(_graph_edit.get_screen_position() + release_position)
	_search_popup.open_filtered(screen_pt, str(current_graph.base_class), p_type, true, _pro_mode)

func _on_connection_from_empty(to_node: StringName, to_port: int, release_position: Vector2) -> void:
	if not current_graph:
		return
	var tw := _find_widget_by_name(to_node)
	if not tw:
		return
	var p_name := tw.get_input_port_name(to_port)
	var p_type := tw.get_nf_input_port_type(to_port)
	if p_name.is_empty():
		return
	_pending_spawn_pos = (_graph_edit.scroll_offset + release_position) / maxf(0.25, _graph_edit.zoom) - Vector2(220.0, 0.0)
	_pending_wire = {
		"node_id": tw.node_id,
		"port_name": p_name,
		"port_type": p_type,
		"from_output": false,
	}
	var screen_pt := Vector2i(_graph_edit.get_screen_position() + release_position)
	_search_popup.open_filtered(screen_pt, str(current_graph.base_class), p_type, false, _pro_mode)

func _on_delete_nodes_request(node_names: Array[StringName]) -> void:
	if not current_graph or node_names.is_empty():
		return
	_push_undo()
	for nm in node_names:
		var w := _find_widget_by_name(nm)
		if w:
			current_graph.remove_node(w.node_id)
		else:
			var gid := _find_group_id_by_name(nm)
			if gid >= 0:
				current_graph.remove_group(gid)
	_rebuild_canvas()
	_update_code_preview()

func _on_popup_request(at_position: Vector2) -> void:
	if not current_graph:
		return
	var click_graph_pos := (_graph_edit.scroll_offset + at_position) / maxf(0.25, _graph_edit.zoom)
	for id in _widgets:
		var w: NodeWidget = _widgets[id]
		if is_instance_valid(w) and Rect2(w.position_offset, w.size).has_point(click_graph_pos):
			_ctx_node_id = int(id)
			w.selected = true
			var nd_d: Dictionary = current_graph.find_node(_ctx_node_id)
			var is_sub := str(nd_d.get("type", "")) == "fn/subgraph"
			var sub_idx := _node_ctx_menu.get_item_index(7)
			if sub_idx >= 0:
				_node_ctx_menu.set_item_disabled(sub_idx, not is_sub)
			_node_ctx_menu.position = Vector2i(_graph_edit.get_screen_position() + at_position)
			_node_ctx_menu.popup()
			return
	_pending_wire.clear()
	_pending_spawn_pos = click_graph_pos
	var screen_pt := Vector2i(_graph_edit.get_screen_position() + at_position)
	_search_popup.open_at(screen_pt, str(current_graph.base_class), _pro_mode)

func _on_node_ctx_action(action_id: int) -> void:
	if current_graph == null or _ctx_node_id <= 0:
		return
	match action_id:
		1:
			duplicate_selected_nodes()
		2:
			_push_undo()
			for i in range(current_graph.connections.size() - 1, -1, -1):
				var c: Dictionary = current_graph.connections[i]
				if int(c.from_node) == _ctx_node_id or int(c.to_node) == _ctx_node_id:
					current_graph.connections.remove_at(i)
			_rebuild_canvas()
			_update_code_preview()
		3:
			_open_group_dialog()
		4:
			_push_undo()
			current_graph.remove_node(_ctx_node_id)
			_rebuild_canvas()
			_update_code_preview()
		5:
			_push_undo()
			var bp_on: bool = current_graph.toggle_breakpoint(_ctx_node_id)
			_rebuild_canvas()
			_update_code_preview()
			_status_label.text = "🔴 Breakpoint SET on node #%d" % _ctx_node_id if bp_on else "Breakpoint removed from node #%d" % _ctx_node_id
		6:
			copy_selected_nodes()
		7:
			var nd_s: Dictionary = current_graph.find_node(_ctx_node_id)
			var sgp := str(nd_s.get("props", {}).get("graph_path", "")).strip_edges()
			if not sgp.is_empty() and FileAccess.file_exists(sgp):
				open_graph_file(sgp)
			elif _status_label:
				_status_label.text = "SubGraph file not found: %s" % sgp
				_status_label.add_theme_color_override("font_color", Color(1.0, 0.50, 0.42))

func _on_node_chosen(node_type: String) -> void:
	if not current_graph:
		return
	_push_undo()
	var new_nd: Dictionary = current_graph.add_node(node_type, _pending_spawn_pos)
	if not _pending_wire.is_empty():
		var def := Registry.get_def(node_type, str(current_graph.base_class))
		var from_output := bool(_pending_wire.get("from_output", true))
		var p_type := str(_pending_wire.get("port_type", T.VARIANT))
		var compat_port := Registry.find_compatible_port(def, p_type, from_output)
		if not compat_port.is_empty():
			var is_exec := (p_type == T.EXEC)
			if from_output:
				current_graph.add_connection(int(_pending_wire.node_id), str(_pending_wire.port_name), int(new_nd.id), compat_port, is_exec)
				if is_exec:
					_auto_wire_delta_if_helpful(int(_pending_wire.node_id), int(new_nd.id))
			else:
				current_graph.add_connection(int(new_nd.id), compat_port, int(_pending_wire.node_id), str(_pending_wire.port_name), is_exec)
				if is_exec:
					_auto_wire_delta_if_helpful(int(new_nd.id), int(_pending_wire.node_id))
		_pending_wire.clear()
	_rebuild_canvas()
	_update_code_preview()

func _on_add_variable() -> void:
	if not current_graph:
		return
	var vn := _new_var_name.text.strip_edges()
	if vn.is_empty():
		return
	_push_undo()
	var vt := T.VARIABLE_TYPES[_new_var_type.selected]
	current_graph.add_variable(vn, vt, T.default_value(vt), true)
	_new_var_name.text = ""
	_rebuild_variable_panel()
	_rebuild_canvas()
	_update_code_preview()

func _on_base_class_changed(idx: int) -> void:
	if _suppress_graph_signals or not current_graph:
		return
	_push_undo()
	current_graph.base_class = T.BASE_CLASSES[idx]
	if _custom_base_edit:
		_custom_base_edit.text = ""
	_sync_resource_buttons()
	_update_code_preview()

func _on_lang_changed(idx: int) -> void:
	if _suppress_graph_signals or not current_graph:
		return
	_push_undo()
	current_graph.target_language = T.TARGET_LANGUAGES[idx]
	current_graph.sync_output_extension()
	_output_edit.text = str(current_graph.output_path)
	_update_code_preview()

func _auto_layout() -> void:
	if not current_graph:
		return
	_push_undo()
	current_graph.auto_layout(340.0, 210.0)
	_rebuild_canvas()
	fit_view()

func _layout_chain(node_id: int, x: float, y: float, placed: Dictionary) -> void:
	if placed.has(node_id):
		return
	placed[node_id] = true
	var n: Dictionary = current_graph.find_node(node_id)
	if n.is_empty():
		return
	n["pos"] = [x, y]
	var sub_y := y + 145.0
	for c in current_graph.connections:
		if int(c.to_node) == node_id and not placed.has(int(c.from_node)):
			_layout_chain(int(c.from_node), maxf(20.0, x - 270.0), sub_y, placed)
			sub_y += 120.0
	var next_y := y
	for c in current_graph.connections:
		if int(c.from_node) == node_id and str(c.from_port) in ["out", "true", "false", "collected", "hurt", "died", "hit", "miss", "then_0", "then_1", "then_2", "body", "done"]:
			_layout_chain(int(c.to_node), x + 330.0, next_y, placed)
			next_y += 180.0

func _refresh_validator_banner() -> void:
	if not current_graph:
		_validator_bar.visible = false
		return
	_current_issues = Validator.validate(current_graph)
	if _current_issues.is_empty():
		_validator_bar.visible = false
		return
	# Prioritize errors > warnings > tips
	var chosen: Dictionary = _current_issues[0]
	for iss in _current_issues:
		if str(iss.severity) == "error":
			chosen = iss
			break
	var icon := "✖ " if str(chosen.severity) == "error" else ("⚠ " if str(chosen.severity) == "warning" else "💡 ")
	var extra := (" (+%d more)" % (_current_issues.size() - 1)) if _current_issues.size() > 1 else ""
	_validator_lbl.text = "%s%s%s" % [icon, str(chosen.message), extra]
	_validator_fix_btn.visible = not str(chosen.get("fix_kind", "")).is_empty()
	_validator_bar.visible = true

func _apply_first_validator_fix() -> void:
	if current_graph == null or _current_issues.is_empty():
		return
	var target_issue: Dictionary = {}
	for iss in _current_issues:
		if str(iss.severity) == "error" and not str(iss.get("fix_kind", "")).is_empty():
			target_issue = iss
			break
	if target_issue.is_empty():
		for iss in _current_issues:
			if not str(iss.get("fix_kind", "")).is_empty():
				target_issue = iss
				break
	if target_issue.is_empty():
		return
	_push_undo()
	if Validator.apply_fix(current_graph, target_issue):
		_reload_ui_from_current_graph()

func _update_code_preview() -> void:
	if not current_graph:
		return
	var res := Compiler.compile_graph(current_graph)
	_code_preview.text = str(res.get("code", ""))
	_header_preview.text = str(res.get("header", "// Header only generated for C++ (GDExtension) target"))
	if res.get("ok", false):
		_status_label.text = "OK (%s · %.2f ms)" % [str(res.language).to_upper(), float(res.elapsed_ms)]
		_status_label.add_theme_color_override("font_color", Color(0.42, 0.96, 0.58))
	else:
		var errs: Array = res.get("errors", [])
		_status_label.text = "Errors (%d): %s" % [errs.size(), str(errs[0]) if not errs.is_empty() else ""]
		_status_label.add_theme_color_override("font_color", Color(1.0, 0.42, 0.42))
	_refresh_validator_banner()

func _disk_state(path: String) -> String:
	return FileAccess.get_sha256(path) if FileAccess.file_exists(path) else ""

func _failure(message: String) -> bool:
	last_error = message
	_status_label.text = message
	_status_label.tooltip_text = message
	_status_label.add_theme_color_override("font_color", Color(1.0, 0.48, 0.45))
	return false

func save_and_compile_current() -> bool:
	if not current_graph or _active_doc_idx < 0:
		return false
	_sync_frame_rects()
	var doc := _open_docs[_active_doc_idx]
	if _disk_state(current_graph.source_path) != str(doc.get("disk", "")):
		_mark_active_dirty(true)
		flush_drafts()
		return _failure("File changed on disk. Use Recover to open your draft as a copy.")
	var res := Compiler.save_graph(current_graph, doc.disk)
	if not res.get("written", false):
		_mark_active_dirty(true)
		flush_drafts()
		return _failure("Save failed · " + " · ".join(res.get("errors", [])))
	# Script resources are cached by path. Update the existing object too, so newly
	# exported properties appear on already attached non-tool placeholders.
	if Engine.is_editor_hint() and res.language == "gdscript" and ResourceLoader.has_cached(res.output_path):
		var cached := ResourceLoader.load(res.output_path) as GDScript
		if cached and cached.source_code != res.code:
			cached.source_code = res.code
			if cached.reload(true) != OK:
				doc.disk = _disk_state(current_graph.source_path)
				_mark_active_dirty(true)
				return _failure("Script written but editor reload failed · " + str(res.output_path))
	last_error = ""
	doc["key"] = str(current_graph.source_path)
	doc["disk"] = _disk_state(current_graph.source_path)
	doc["dirty"] = false
	Drafts.clear(current_graph.source_path)
	_refresh_recovery()
	_refresh_doc_tabs_ui()
	_update_code_preview()
	_status_label.text = "Saved → %s (%.2f ms)" % [str(res.output_path).get_file(), float(res.elapsed_ms)]
	_status_label.tooltip_text = res.output_path
	Compat.scan_filesystem(plugin)
	_refresh_project_graphs()
	return true

func flush_drafts() -> void:
	for doc in _open_docs:
		if doc.dirty:
			var err := Drafts.save(doc.graph)
			if err != OK:
				_failure("Recovery write failed · " + error_string(err))
	_refresh_recovery()

func _refresh_recovery() -> void:
	var menu := _recover.get_popup()
	if menu.visible:
		return
	menu.clear()
	for item in Drafts.entries():
		menu.add_item("%s   %s" % [item.get("time", ""), item.source])
		menu.set_item_metadata(menu.item_count - 1, item)
	_recover.visible = menu.item_count > 0

func _restore_draft(index: int) -> void:
	var item: Dictionary = _recover.get_popup().get_item_metadata(index)
	var data: Dictionary = item.graph
	if int(data.get("format_version", 0)) != GraphModel.FORMAT_VERSION or not GraphModel.data_error(data).is_empty() or not data.has("graph_name"):
		_failure("Unsupported or damaged draft")
		return
	var copy = fresh_template("blank", str(data.graph_name) + "_recovered")
	var path := str(copy.output_path)
	var nm := str(copy.graph_name)
	copy.apply_dict(data)
	copy.output_path = path
	copy.sync_output_extension()
	copy.graph_name = nm
	if not copy.class_name_str.is_empty():
		copy.class_name_str = nm
	_open_or_focus_graph_model(copy, true)

func _name_taken(graph: RefCounted) -> bool:
	for path in [graph.source_path, graph.output_path, graph.output_path.get_basename() + ".cs", graph.output_path.get_basename() + ".cpp"]:
		if FileAccess.file_exists(path):
			return true
	for doc in _open_docs:
		if doc.key == graph.source_path or doc.graph.output_path == graph.output_path:
			return true
	return false

func fresh_template(id: String, nm: String, base: String = "") -> RefCounted:
	var graph = Templates.create_from_template(id, nm, base)
	var suffix := 2
	while _name_taken(graph):
		graph = Templates.create_from_template(id, "%s_%d" % [nm, suffix], base)
		suffix += 1
	return graph

func _sync_resource_buttons() -> void:
	if _btn_create_tres and current_graph:
		var bc := str(current_graph.base_class)
		_btn_create_tres.visible = (bc == "Resource" or (ClassDB.class_exists(bc) and ClassDB.is_parent_class(bc, "Resource")))

func create_resource_tres_asset() -> Dictionary:
	if not current_graph:
		return {"ok": false}
	if str(current_graph.target_language) != "gdscript":
		_status_label.text = ".tres creation requires GDScript target (switch in ⚙ Settings)"
		_status_label.add_theme_color_override("font_color", Color(1.0, 0.78, 0.35))
		return {"ok": false}
	if not save_and_compile_current():
		return {"ok": false, "error": last_error}
	var scr := ResourceLoader.load(str(current_graph.output_path), "", ResourceLoader.CACHE_MODE_REPLACE)
	if scr == null or not (scr is Script):
		_status_label.text = "Compile Resource script first!"
		_status_label.add_theme_color_override("font_color", Color(1.0, 0.45, 0.45))
		return {"ok": false}
	var inst = (scr as Script).new()
	if not (inst is Resource):
		_status_label.text = "Graph must extend Resource to create a .tres asset!"
		_status_label.add_theme_color_override("font_color", Color(1.0, 0.45, 0.45))
		return {"ok": false}
	var snake := T.sanitize_ident(str(current_graph.graph_name).to_snake_case(), "custom_res")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://resources"))
	var tres_path := "res://resources/%s_asset.tres" % snake
	var n := 2
	while FileAccess.file_exists(tres_path):
		tres_path = "res://resources/%s_asset_%d.tres" % [snake, n]
		n += 1
	var err := ResourceSaver.save(inst as Resource, tres_path)
	if err == OK:
		Compat.scan_filesystem(plugin)
		var loaded := ResourceLoader.load(tres_path, "", ResourceLoader.CACHE_MODE_REPLACE)
		if loaded:
			Compat.inspect_object(plugin, loaded)
		_status_label.text = "Created Resource -> %s!" % tres_path.get_file()
		_status_label.add_theme_color_override("font_color", Color(0.36, 0.96, 0.80))
		return {"ok": true, "path": tres_path}
	return {"ok": false, "error": err}

func attach_to_selected_scene_node() -> void:
	if not current_graph:
		return
	if str(current_graph.target_language) != "gdscript":
		_status_label.text = "Attach works with GDScript target (switch in ⚙ Settings)"
		_status_label.add_theme_color_override("font_color", Color(1.0, 0.78, 0.35))
		return
	var selected := Compat.get_selected_nodes(plugin)
	if selected.size() != 1:
		_status_label.text = "Select one node in the Scene Tree, then click Attach!"
		_status_label.add_theme_color_override("font_color", Color(1.0, 0.78, 0.35))
		return
	attach_graph(selected[0])

func attach_graph(target_node: Node) -> bool:
	if not is_instance_valid(target_node) or not current_graph or current_graph.target_language != "gdscript":
		return _failure("Attach requires a scene node and GDScript.")
	var previous := target_node.get_script() as Script
	if previous and (previous.resource_path != current_graph.output_path or Compat.extract_nodeforge_source(previous.resource_path) != current_graph.source_path):
		return _failure("Script already attached. Open the existing graph in Designer to add a mechanic.")
	var req_cls := str(current_graph.base_class)
	if ClassDB.class_exists(req_cls) and not target_node.is_class(req_cls):
		return _failure("Requires %s, selected %s" % [req_cls, target_node.get_class()])
	var overrides := {}
	if Engine.is_editor_hint() and previous:
		for prop in previous.get_script_property_list():
			if prop.usage & PROPERTY_USAGE_STORAGE and prop.usage & PROPERTY_USAGE_SCRIPT_VARIABLE and prop.name in target_node:
				var value: Variant = target_node.get(prop.name)
				if value != previous.get_property_default_value(prop.name):
					overrides[prop.name] = value
	if not save_and_compile_current():
		return false
	var scr: Script = previous if previous else ResourceLoader.load(current_graph.output_path) as Script
	if previous and Engine.is_editor_hint():
		# The node may still reference an older Script than the path cache. Refresh
		# that exact resource, then materialise its export list before rebinding.
		previous.source_code = FileAccess.get_file_as_string(current_graph.output_path)
		if previous.reload(true) != OK:
			return _failure("Godot could not refresh the attached script.")
		previous.get_script_property_list()
	# A non-@tool script is a placeholder in the editor. Its code was parsed by save_graph.
	if scr == null or scr.get_instance_base_type() == &"" or not target_node.is_class(scr.get_instance_base_type()):
		return _failure("Cannot attach compiled script to " + target_node.get_class())
	if previous == null:
		if plugin:
			var history := plugin.get_undo_redo()
			history.create_action("Attach NodeForge graph", UndoRedo.MERGE_DISABLE, target_node)
			history.add_do_method(target_node, "set_script", scr)
			history.add_undo_method(target_node, "set_script", null)
			history.commit_action()
		else:
			target_node.set_script(scr)
	elif Engine.is_editor_hint():
		# Some Godot versions leave the previous placeholder's export list intact.
		target_node.set_script(null)
		target_node.set_script(scr)
		for field in overrides:
			if field in target_node:
				target_node.set(field, overrides[field])
		target_node.notify_property_list_changed()
	if target_node.get_script() != scr:
		return _failure("Godot did not assign the script.")
	Compat.inspect_object(plugin, target_node)
	_status_label.text = "Attached %s → %s" % [str(current_graph.output_path).get_file(), target_node.name]
	return true

func _open_generated_script() -> void:
	if not current_graph:
		return
	if FileAccess.file_exists(str(current_graph.output_path)):
		var res := ResourceLoader.load(str(current_graph.output_path))
		if res:
			Compat.edit_resource(plugin, res)

func _open_template_dialog() -> void:
	if _tpl_list.item_count > 0:
		_tpl_list.select(0)
		_on_template_selected(0)
	_tpl_dialog.popup_centered(Vector2i(520, 440))

func _on_template_selected(idx: int) -> void:
	var meta: Dictionary = _tpl_list.get_item_metadata(idx)
	_tpl_desc_lbl.text = str(meta.get("desc", ""))
	_tpl_name_edit.text = str(meta.get("default_name", "my_behavior"))
	var bc := str(meta.get("base_class", "Node3D"))
	var bc_idx := T.BASE_CLASSES.find(bc)
	_tpl_base_opt.selected = maxi(0, bc_idx)

func _on_confirm_template() -> void:
	var sel := _tpl_list.get_selected_items()
	var idx := sel[0] if not sel.is_empty() else 0
	var meta: Dictionary = _tpl_list.get_item_metadata(idx)
	var tpl_id := str(meta.get("id", "blank"))
	var nm := T.sanitize_ident(_tpl_name_edit.text.strip_edges(), str(meta.get("default_name", "my_behavior")))
	var bc := T.BASE_CLASSES[_tpl_base_opt.selected]
	var g = Templates.create_from_template(tpl_id, nm, bc)
	if _name_taken(g):
		var candidate = fresh_template(tpl_id, nm, bc)
		_tpl_name_edit.text = str(candidate.source_path).get_file().trim_suffix(".nfg.json")
		_tpl_desc_lbl.text = "Name already in use. Create a separate copy with this name, or cancel."
		_failure("Name already in use. Existing files and edits were kept.")
		_tpl_dialog.popup_centered.call_deferred(Vector2i(520, 440))
		return
	_open_or_focus_graph_model(g, true)
	save_and_compile_current()

func _open_group_dialog() -> void:
	if not current_graph:
		return
	_group_title_edit.text = "My Logic Group"
	_group_dialog.popup_centered(Vector2i(320, 120))
	_group_title_edit.grab_focus()
	_group_title_edit.select_all()

func _on_confirm_add_group() -> void:
	if not current_graph:
		return
	_push_undo()
	var title_txt := _group_title_edit.text.strip_edges()
	if title_txt.is_empty():
		title_txt = "Logic Group"
	var min_p := Vector2(INF, INF)
	var max_p := Vector2(-INF, -INF)
	var sel_cnt := 0
	for id in _widgets:
		var w: NodeWidget = _widgets[id]
		if w.selected:
			sel_cnt += 1
			min_p.x = minf(min_p.x, w.position_offset.x)
			min_p.y = minf(min_p.y, w.position_offset.y)
			max_p.x = maxf(max_p.x, w.position_offset.x + maxf(240.0, w.size.x))
			max_p.y = maxf(max_p.y, w.position_offset.y + maxf(140.0, w.size.y))
	var gpos := Vector2(80, 60)
	var gsz := Vector2(560, 280)
	if sel_cnt > 0:
		gpos = min_p - Vector2(36.0, 52.0)
		gsz = (max_p - min_p) + Vector2(72.0, 88.0)
	else:
		gpos = (_graph_edit.scroll_offset + _graph_edit.size * 0.20) / maxf(0.25, _graph_edit.zoom)
	var palette := [
		Color(0.20, 0.34, 0.62, 0.42),
		Color(0.16, 0.48, 0.46, 0.42),
		Color(0.52, 0.24, 0.48, 0.42),
		Color(0.54, 0.38, 0.16, 0.42),
	]
	var col: Color = palette[current_graph.groups.size() % palette.size()]
	current_graph.add_group(title_txt, gpos, gsz, col)
	_rebuild_canvas()

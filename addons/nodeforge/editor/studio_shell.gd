@tool
extends Control
## Editor shell for Designer, Logic, Shader and VFX.

const MainEditor = preload("res://addons/nodeforge/editor/main_editor.gd")
const ShaderEditor = preload("res://addons/nodeforge/shader/shader_editor.gd")
const VfxEditor = preload("res://addons/nodeforge/vfx/vfx_editor.gd")
const GlobalInstaller = preload("res://addons/nodeforge/core/global_installer.gd")
const QuickTools = preload("res://addons/nodeforge/core/scene_quick_tools.gd")
const Compat = preload("res://addons/nodeforge/core/compat.gd")
const NFTheme = preload("res://addons/nodeforge/editor/nf_theme.gd")

var plugin: EditorPlugin = null
const Designer = preload("res://addons/nodeforge/designer/workspace.gd")
var designer: Control
var _btn_designer: Button
var logic_editor: Control = null
var shader_editor: Control = null
var vfx_editor: Control = null
var _btn_logic: Button
var _btn_shader: Button
var _btn_vfx: Button
var _install_lbl: Label
var _install_dlg: FileDialog
var _active_tab: int = 0 # 0 = Logic, 1 = Shader, 2 = Particle VFX, 3 = Designer

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	theme = NFTheme.build_studio_theme()

	var app_bg := ColorRect.new()
	app_bg.color = NFTheme.BG_APP
	app_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(app_bg)

	var vb := VBoxContainer.new()
	vb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vb.add_theme_constant_override("separation", 0)
	add_child(vb)

	# Sleek top Studio Switcher header (calm, uncluttered segmented capsule)
	var bar_panel := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = NFTheme.BG_HEADER
	sb.border_color = NFTheme.BORDER_SUBTLE
	sb.border_width_bottom = 1
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	bar_panel.add_theme_stylebox_override("panel", sb)
	vb.add_child(bar_panel)

	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 10)
	bar_panel.add_child(hb)

	var brand := Label.new()
	brand.text = "NODEFORGE"
	brand.add_theme_font_size_override("font_size", 13)
	brand.add_theme_color_override("font_color", NFTheme.TEXT_PRIMARY)
	hb.add_child(brand)

	var ver_pill := PanelContainer.new()
	ver_pill.add_theme_stylebox_override("panel", NFTheme.flat(Color(0.11, 0.22, 0.34, 0.9), Color(0.28, 0.72, 0.98, 0.5), 10, 7, 2, 1))
	var ver_lbl := Label.new()
	ver_lbl.text = "v8.0"
	ver_lbl.add_theme_font_size_override("font_size", 10)
	ver_lbl.add_theme_color_override("font_color", NFTheme.ACCENT_CYAN)
	ver_pill.add_child(ver_lbl)
	hb.add_child(ver_pill)

	# Segmented Studio Tabs capsule
	var seg_panel := PanelContainer.new()
	seg_panel.add_theme_stylebox_override("panel", NFTheme.flat(NFTheme.BG_APP, NFTheme.BORDER_SUBTLE, 7, 3, 3, 1))
	var seg_hb := HBoxContainer.new()
	seg_hb.add_theme_constant_override("separation", 3)
	seg_panel.add_child(seg_hb)
	hb.add_child(seg_panel)

	_btn_designer = Button.new()
	_btn_designer.toggle_mode = true
	_btn_designer.text = "Designer"
	_btn_designer.tooltip_text = "Собрать механику на выбранном объекте"
	_btn_designer.pressed.connect(func(): switch_tab(3))
	NFTheme.style_segmented_tab(_btn_designer)
	seg_hb.add_child(_btn_designer)

	_btn_logic = Button.new()
	_btn_logic.toggle_mode = true
	_btn_logic.button_pressed = true
	_btn_logic.text = "⚡ Logic Graphs"
	_btn_logic.tooltip_text = "Visual Gameplay Logic -> Zero-Overhead GDScript / C# / C++"
	_btn_logic.pressed.connect(func(): switch_tab(0))
	NFTheme.style_segmented_tab(_btn_logic)
	seg_hb.add_child(_btn_logic)

	_btn_shader = Button.new()
	_btn_shader.toggle_mode = true
	_btn_shader.button_pressed = false
	_btn_shader.text = "✨ Shaders"
	_btn_shader.tooltip_text = "Visual 5-Mode Shader Studio -> Native .gdshader"
	_btn_shader.pressed.connect(func(): switch_tab(1))
	NFTheme.style_segmented_tab(_btn_shader)
	seg_hb.add_child(_btn_shader)

	_btn_vfx = Button.new()
	_btn_vfx.toggle_mode = true
	_btn_vfx.button_pressed = false
	_btn_vfx.text = "★ Particle VFX"
	_btn_vfx.tooltip_text = "Live 3D GPU Particle Designer -> Native GPUParticles3D .tscn Prefab"
	_btn_vfx.pressed.connect(func(): switch_tab(2))
	NFTheme.style_segmented_tab(_btn_vfx)
	seg_hb.add_child(_btn_vfx)

	_install_lbl = Label.new()
	_install_lbl.size_flags_horizontal = SIZE_EXPAND_FILL
	_install_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_install_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_install_lbl.mouse_filter = MOUSE_FILTER_STOP
	_install_lbl.add_theme_font_size_override("font_size", 11)
	_install_lbl.add_theme_color_override("font_color", NFTheme.ACCENT_GREEN)
	hb.add_child(_install_lbl)

	var quick_btn := MenuButton.new()
	quick_btn.text = "Quick-Setup ▾"
	quick_btn.flat = false
	quick_btn.tooltip_text = "1-click scene & project helpers (Cinematic Sky, WASD InputMap, Proto NavMesh Floor, Player+Camera Rig)"
	NFTheme.style_ghost_button(quick_btn, 9, 4)
	var qp := quick_btn.get_popup()
	qp.add_item("Add Cinematic Sky + Sun + ACES Bloom", 1)
	qp.add_item("Setup Standard InputMap (WASD + Jump + Fire)", 2)
	qp.add_item("Drop 32m Proto Floor + Baked NavMesh", 3)
	qp.add_item("Drop Player + SmartCamera Rig", 4)
	qp.add_separator()
	qp.add_item("Drop 3D Shader Showcase Gallery (10 Live Materials!)", 5)
	qp.id_pressed.connect(_on_quick_tool)
	hb.add_child(quick_btn)

	var btn_inst := Button.new()
	btn_inst.text = "Install..."
	btn_inst.tooltip_text = "Link & auto-enable NodeForge into any other Godot 4 project folder in 1 click!"
	NFTheme.style_ghost_button(btn_inst, 9, 4)
	btn_inst.pressed.connect(func(): _install_dlg.popup_centered(Vector2i(680, 440)))
	hb.add_child(btn_inst)
	var adapt_bar := func():
		brand.visible = size.x >= 870
		ver_pill.visible = brand.visible
		_btn_logic.text = "Logic" if size.x < 710 else "Logic Graphs"
		_btn_shader.text = "Shaders"
		_btn_vfx.text = "VFX" if size.x < 710 else "Particle VFX"
		quick_btn.text = "Setup" if size.x < 710 else "Quick-Setup"
		hb.add_theme_constant_override("separation", 4 if size.x < 710 else 10)
		_install_lbl.visible = size.x >= 870
		if not _install_lbl.visible:
			seg_panel.size_flags_horizontal = SIZE_EXPAND_FILL
		else:
			seg_panel.size_flags_horizontal = SIZE_FILL
	resized.connect(adapt_bar)
	adapt_bar.call()

	_install_dlg = FileDialog.new()
	_install_dlg.title = "Pick Any Godot Project Folder to Auto-Install NodeForge"
	_install_dlg.file_mode = FileDialog.FILE_MODE_OPEN_DIR
	_install_dlg.access = FileDialog.ACCESS_FILESYSTEM
	_install_dlg.dir_selected.connect(func(dir_p: String):
		var res := GlobalInstaller.install_into_project(dir_p)
		_install_lbl.text = str(res.get("message", ""))
		_show_tool_result(res)
	)
	add_child(_install_dlg)

	# Content stack
	var stack := Control.new()
	stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stack.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(stack)

	logic_editor = MainEditor.new()
	logic_editor.plugin = plugin
	stack.add_child(logic_editor)

	shader_editor = ShaderEditor.new()
	shader_editor.plugin = plugin
	shader_editor.visible = false
	stack.add_child(shader_editor)

	vfx_editor = VfxEditor.new()
	vfx_editor.plugin = plugin
	vfx_editor.visible = false
	stack.add_child(vfx_editor)
	designer = Designer.new()
	designer.editor = logic_editor
	designer.visible = false
	designer.open_graph.connect(func(id: int):
		switch_tab(0)
		if id > 0:
			logic_editor._fit_frames_left = 0
			logic_editor.focus_node.call_deferred(id)
	)
	stack.add_child(designer)

func on_shown() -> void:
	if _active_tab == 3:
		designer.follow_selection()
	if _active_tab == 0 and logic_editor and logic_editor.has_method("request_fit_view"):
		logic_editor.call("request_fit_view")
	elif _active_tab == 1 and shader_editor and shader_editor.has_method("request_fit_view"):
		shader_editor.call("request_fit_view")

func switch_tab(tab_idx: int) -> void:
	_active_tab = tab_idx
	designer.visible = tab_idx == 3
	_btn_designer.set_pressed_no_signal(tab_idx == 3)
	if tab_idx == 3:
		designer.follow_selection()
	if logic_editor:
		logic_editor.visible = (tab_idx == 0)
		if tab_idx == 0 and logic_editor.has_method("request_fit_view"):
			logic_editor.call("request_fit_view")
	if shader_editor:
		shader_editor.visible = (tab_idx == 1)
		if tab_idx == 1 and shader_editor.has_method("request_fit_view"):
			shader_editor.call("request_fit_view")
	if vfx_editor:
		vfx_editor.visible = (tab_idx == 2)
	if _btn_logic: _btn_logic.set_pressed_no_signal(tab_idx == 0)
	if _btn_shader: _btn_shader.set_pressed_no_signal(tab_idx == 1)
	if _btn_vfx: _btn_vfx.set_pressed_no_signal(tab_idx == 2)

func on_live_debug_hit(graph_path: String, node_id: int, is_bp: bool, vars_snapshot: Dictionary) -> void:
	if logic_editor and logic_editor.has_method("on_live_debug_hit"):
		logic_editor.call("on_live_debug_hit", graph_path, node_id, is_bp, vars_snapshot)

func open_logic_graph(path: String) -> bool:
	if logic_editor and logic_editor.has_method("open_graph_file"):
		switch_tab(0)
		return bool(logic_editor.call("open_graph_file", path))
	return false

func open_shader_graph(path: String) -> bool:
	if shader_editor and shader_editor.has_method("open_shader_file"):
		switch_tab(1)
		return bool(shader_editor.call("open_shader_file", path))
	return false

func on_scene_node_selected(node: Node) -> bool:
	## Auto-opens/focuses the NodeForge Logic Graph or Shader attached to a selected SceneTree node.
	var info := Compat.resolve_nodeforge_from_scene_node(node)
	var kind := str(info.get("kind", ""))
	var src := str(info.get("path", ""))
	if kind == "logic" and not src.is_empty():
		return open_logic_graph(src)
	if kind == "shader" and not src.is_empty():
		return open_shader_graph(src)
	return false

func save_all_dirty_docs() -> int:
	var cnt := 0
	if logic_editor and logic_editor.has_method("save_all_dirty_docs"):
		cnt += int(logic_editor.call("save_all_dirty_docs"))
	if shader_editor and shader_editor.has_method("save_all_dirty_docs"):
		cnt += int(shader_editor.call("save_all_dirty_docs"))
	return cnt

func save_and_compile_current() -> void:
	if _active_tab in [0,3] and logic_editor and logic_editor.has_method("save_and_compile_current"):
		logic_editor.call("save_and_compile_current")
	elif _active_tab == 1 and shader_editor and shader_editor.has_method("save_and_compile_current"):
		shader_editor.call("save_and_compile_current")
	elif _active_tab == 2 and vfx_editor and vfx_editor.has_method("save_and_export_current"):
		vfx_editor.call("save_and_export_current")

func _on_quick_tool(id: int) -> void:
	var res := {"ok": false, "message": ""}
	match id:
		1: res = QuickTools.add_cinematic_sky_and_sun(plugin)
		2: res = QuickTools.setup_standard_input_map()
		3: res = QuickTools.drop_proto_navmesh_floor(plugin)
		4: res = QuickTools.drop_player_and_camera_rig(plugin)
		5: res = QuickTools.drop_shader_showcase_gallery(plugin)
	if _install_lbl:
		_install_lbl.text = str(res.get("message", ""))
		_show_tool_result(res)

func _show_tool_result(res: Dictionary) -> void:
	var ok := bool(res.get("ok", false))
	_install_lbl.tooltip_text = _install_lbl.text
	_install_lbl.add_theme_color_override("font_color", NFTheme.ACCENT_GREEN if ok else Color(1.0, 0.67, 0.49))
	if designer.visible:
		designer.notice(_install_lbl.text, not ok)
	elif not _install_lbl.visible or not ok:
		var feedback := AcceptDialog.new()
		feedback.title = "NodeForge"
		feedback.dialog_text = _install_lbl.text
		add_child(feedback)
		feedback.confirmed.connect(feedback.queue_free)
		feedback.canceled.connect(feedback.queue_free)
		feedback.popup_centered()

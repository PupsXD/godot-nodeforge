@tool
extends Control
## Unified NodeForge v3.0 Studio Shell — seamlessly hosts BOTH:
##  1. Logic Graphs (*.nfg.json -> Zero-Overhead GDScript / C# / C++)
##  2. Shader Studio (*.nfs.json -> Live 3D Material Preview -> Native .gdshader)

const MainEditor = preload("res://addons/nodeforge/editor/main_editor.gd")
const ShaderEditor = preload("res://addons/nodeforge/shader/shader_editor.gd")
const VfxEditor = preload("res://addons/nodeforge/vfx/vfx_editor.gd")
const GlobalInstaller = preload("res://addons/nodeforge/core/global_installer.gd")
const QuickTools = preload("res://addons/nodeforge/core/scene_quick_tools.gd")

var plugin: EditorPlugin = null
var logic_editor: Control = null
var shader_editor: Control = null
var vfx_editor: Control = null
var _btn_logic: Button
var _btn_shader: Button
var _btn_vfx: Button
var _install_lbl: Label
var _install_dlg: FileDialog
var _active_tab: int = 0 # 0 = Logic, 1 = Shader, 2 = Particle VFX

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL

	var vb := VBoxContainer.new()
	vb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vb.add_theme_constant_override("separation", 4)
	add_child(vb)

	# Sleek top Studio Switcher header
	var bar_panel := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.08, 0.095, 0.135, 1.0)
	sb.border_color = Color(0.20, 0.26, 0.38, 1.0)
	sb.border_width_bottom = 1
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4
	bar_panel.add_theme_stylebox_override("panel", sb)
	vb.add_child(bar_panel)

	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 8)
	bar_panel.add_child(hb)

	var brand := Label.new()
	brand.text = "NODEFORGE v7.0"
	brand.add_theme_font_size_override("font_size", 13)
	brand.add_theme_color_override("font_color", Color(0.38, 0.90, 1.0))
	hb.add_child(brand)

	hb.add_child(VSeparator.new())

	_btn_logic = Button.new()
	_btn_logic.toggle_mode = true
	_btn_logic.button_pressed = true
	_btn_logic.text = "⚡ Logic Graphs"
	_btn_logic.tooltip_text = "Visual Gameplay Logic -> Zero-Overhead GDScript / C# / C++"
	_btn_logic.pressed.connect(func(): switch_tab(0))
	hb.add_child(_btn_logic)

	_btn_shader = Button.new()
	_btn_shader.toggle_mode = true
	_btn_shader.button_pressed = false
	_btn_shader.text = "✨ Shader Studio"
	_btn_shader.tooltip_text = "Visual 3D Material Studio -> Native .gdshader"
	_btn_shader.pressed.connect(func(): switch_tab(1))
	hb.add_child(_btn_shader)

	_btn_vfx = Button.new()
	_btn_vfx.toggle_mode = true
	_btn_vfx.button_pressed = false
	_btn_vfx.text = "★ Particle VFX"
	_btn_vfx.tooltip_text = "Live 3D GPU Particle Designer -> Native GPUParticles3D .tscn Prefab"
	_btn_vfx.pressed.connect(func(): switch_tab(2))
	hb.add_child(_btn_vfx)

	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(sp)

	_install_lbl = Label.new()
	_install_lbl.text = ""
	_install_lbl.add_theme_font_size_override("font_size", 11)
	_install_lbl.add_theme_color_override("font_color", Color(0.45, 0.96, 0.65))
	hb.add_child(_install_lbl)

	var quick_btn := MenuButton.new()
	quick_btn.text = "⚙ Quick-Setup"
	quick_btn.flat = false
	quick_btn.tooltip_text = "1-click scene & project helpers (Cinematic Sky, WASD InputMap, Proto NavMesh Floor, Player+Camera Rig)"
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
	btn_inst.text = "+ Install in Another Project"
	btn_inst.tooltip_text = "Link & auto-enable NodeForge into any other Godot 4 project folder in 1 click!"
	btn_inst.pressed.connect(func(): _install_dlg.popup_centered(Vector2i(680, 440)))
	hb.add_child(btn_inst)

	_install_dlg = FileDialog.new()
	_install_dlg.title = "Pick Any Godot Project Folder to Auto-Install NodeForge"
	_install_dlg.file_mode = FileDialog.FILE_MODE_OPEN_DIR
	_install_dlg.access = FileDialog.ACCESS_FILESYSTEM
	_install_dlg.dir_selected.connect(func(dir_p: String):
		var res := GlobalInstaller.install_into_project(dir_p)
		_install_lbl.text = str(res.get("message", ""))
		_install_lbl.add_theme_color_override("font_color", Color(0.45, 0.96, 0.65) if bool(res.get("ok", false)) else Color(1.0, 0.48, 0.42))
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

func on_shown() -> void:
	if _active_tab == 0 and logic_editor and logic_editor.has_method("request_fit_view"):
		logic_editor.call("request_fit_view")
	elif _active_tab == 1 and shader_editor and shader_editor.has_method("request_fit_view"):
		shader_editor.call("request_fit_view")

func switch_tab(tab_idx: int) -> void:
	_active_tab = tab_idx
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

func save_and_compile_current() -> void:
	if _active_tab == 0 and logic_editor and logic_editor.has_method("save_and_compile_current"):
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
		_install_lbl.add_theme_color_override("font_color", Color(0.45, 0.96, 0.65) if bool(res.get("ok", false)) else Color(1.0, 0.78, 0.36))

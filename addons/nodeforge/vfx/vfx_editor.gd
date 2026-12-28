@tool
extends Control
## NodeForge Particle VFX Studio — Visual 3D GPU Particle Designer for Humans.
## - 10 Instant 1-Click AAA VFX Presets (Portal Sparks, Energy Explosion, Embers, Level-Up, Loot Pop...)
## - Live interactive 3D GPUParticles3D stage (ACES Bloom, Orbit + Wheel Zoom, Floor Grid, Burst Replay)
## - Clean human-friendly sliders & 3-stop Color Ramp (Start -> Mid -> End)
## - Exports 100% pure native Godot GPUParticles3D .tscn prefabs (zero runtime overhead!)
## - 1-Click "Drop Into Active Scene" right under your selected Godot node!

const Compat = preload("res://addons/nodeforge/core/compat.gd")
const VfxModel = preload("res://addons/nodeforge/vfx/vfx_model.gd")
const VfxPresets = preload("res://addons/nodeforge/vfx/vfx_presets.gd")
const NFTheme = preload("res://addons/nodeforge/editor/nf_theme.gd")

var plugin: EditorPlugin = null
var current_vfx: RefCounted = null
var _suppress_ui: bool = false

# Preview 3D nodes
var _vp_container: SubViewportContainer
var _vp: SubViewport
var _pivot: Node3D
var _cam: Camera3D
var _gpu_particles: GPUParticles3D
var _env: Environment
var _sky_mat: ProceduralSkyMaterial
var _dragging: bool = false
var _yaw: float = 0.55
var _pitch: float = -0.30
var _cam_dist: float = 5.4

# UI controls
var _preset_list: ItemList
var _saved_list: ItemList
var _name_edit: LineEdit
var _status_lbl: Label
var _hud_lbl: Label

# Inspector controls
var _sp_amount: SpinBox
var _sp_life: SpinBox
var _cb_oneshot: CheckBox
var _sp_expl: SpinBox
var _opt_shape: OptionButton
var _sp_rad: SpinBox
var _sp_spd_min: SpinBox
var _sp_spd_max: SpinBox
var _sp_spread: SpinBox
var _sp_grav: SpinBox
var _sp_orbit: SpinBox
var _sp_damp: SpinBox
var _opt_mesh: OptionButton
var _sp_sz_s: SpinBox
var _sp_sz_e: SpinBox
var _cp_start: ColorPickerButton
var _cp_mid: ColorPickerButton
var _cp_end: ColorPickerButton
var _sp_glow: SpinBox
var _cb_add: CheckBox

const EMIT_SHAPES := ["point", "sphere", "ring", "box"]
const MESH_SHAPES := ["orb", "diamond", "spark", "cube", "ring_mesh"]

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	_build_ui()
	_refresh_saved_vfx()
	_load_model(VfxPresets.create_preset("portal_sparks", "portal_sparks_vfx"))
	if _preset_list.item_count > 0:
		_preset_list.select(0)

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

	var l_nm := Label.new()
	l_nm.text = "VFX:"
	l_nm.add_theme_color_override("font_color", NFTheme.TEXT_MUTED)
	tb.add_child(l_nm)

	_name_edit = LineEdit.new()
	_name_edit.custom_minimum_size = Vector2(175, 0)
	_name_edit.text_changed.connect(func(v: String):
		if _suppress_ui or current_vfx == null: return
		var sn := VfxModel.sanitize_name(v)
		current_vfx.vfx_name = sn
		current_vfx.source_path = "res://vfx/%s.nfv.json" % sn
		current_vfx.output_path = "res://vfx/%s.tscn" % sn
	)
	tb.add_child(_name_edit)

	var btn_burst := Button.new()
	btn_burst.text = "▶ Replay"
	btn_burst.tooltip_text = "Restart particle emission (ideal for One-Shot explosions & hit sparks!)"
	btn_burst.pressed.connect(replay_burst)
	tb.add_child(btn_burst)

	var light_opt := OptionButton.new()
	light_opt.add_item("Dark Stage")
	light_opt.add_item("Neon Cyber")
	light_opt.add_item("Daylight")
	light_opt.item_selected.connect(_set_stage_lighting)
	tb.add_child(light_opt)

	var btn_rst := Button.new()
	btn_rst.text = "Reset Cam"
	NFTheme.style_ghost_button(btn_rst, 8, 4)
	btn_rst.pressed.connect(func():
		_yaw = 0.55; _pitch = -0.30; _cam_dist = 5.4
		_update_orbit()
	)
	tb.add_child(btn_rst)

	tb.add_child(VSeparator.new())

	var btn_save := Button.new()
	btn_save.text = "▶ Save .tscn"
	btn_save.tooltip_text = "Save native GPUParticles3D scene to res://vfx/<name>.tscn (spawnable from Logic Graphs!)"
	NFTheme.style_primary_button(btn_save)
	btn_save.pressed.connect(save_and_export_current)
	tb.add_child(btn_save)

	var btn_drop := Button.new()
	btn_drop.text = "+ Drop in Scene"
	btn_drop.tooltip_text = "Save .tscn and drop this GPUParticles3D prefab straight into Godot's active Scene Tree!"
	btn_drop.pressed.connect(drop_into_active_scene)
	tb.add_child(btn_drop)

	_status_lbl = Label.new()
	_status_lbl.text = "Ready"
	_status_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_status_lbl.clip_text = true
	_status_lbl.add_theme_font_size_override("font_size", 11)
	_status_lbl.add_theme_color_override("font_color", NFTheme.ACCENT_GREEN)
	tb.add_child(_status_lbl)

	# --- 3-PANE SPLIT ---
	var split1 := HSplitContainer.new()
	split1.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_vb.add_child(split1)

	# LEFT: 10 Instant Presets + Saved Prefabs
	var left_panel := NFTheme.make_sidebar_panel(252.0)
	split1.add_child(left_panel)
	var left_vb := VBoxContainer.new()
	left_vb.add_theme_constant_override("separation", 8)
	left_panel.add_child(left_vb)

	var lbl_p := NFTheme.make_section_header("Instant VFX Presets", Color(1.0, 0.78, 0.36))
	left_vb.add_child(lbl_p)

	_preset_list = ItemList.new()
	_preset_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	for p in VfxPresets.list_presets():
		var idx := _preset_list.add_item(str(p.title))
		_preset_list.set_item_metadata(idx, p)
	_preset_list.item_selected.connect(func(idx: int):
		var meta: Dictionary = _preset_list.get_item_metadata(idx)
		_load_model(VfxPresets.create_preset(str(meta.id), str(meta.default_name)))
	)
	left_vb.add_child(_preset_list)

	left_vb.add_child(HSeparator.new())

	var lbl_sv := Label.new()
	lbl_sv.text = "Saved VFX Prefabs (*.nfv.json)"
	lbl_sv.add_theme_color_override("font_color", Color(0.55, 0.88, 1.0))
	left_vb.add_child(lbl_sv)

	_saved_list = ItemList.new()
	_saved_list.custom_minimum_size = Vector2(0, 125)
	_saved_list.item_selected.connect(func(idx: int):
		var m = VfxModel.load_from_file(str(_saved_list.get_item_metadata(idx)))
		if m: _load_model(m)
	)
	left_vb.add_child(_saved_list)

	# CENTER + RIGHT
	var split2 := HSplitContainer.new()
	split2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	split2.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split1.add_child(split2)

	# CENTER: BIG LIVE 3D PARTICLE STAGE
	var stage_vb := VBoxContainer.new()
	stage_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stage_vb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stage_vb.add_theme_constant_override("separation", 3)
	split2.add_child(stage_vb)

	_vp_container = SubViewportContainer.new()
	_vp_container.stretch = true
	_vp_container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_vp_container.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_vp_container.gui_input.connect(_on_vp_input)
	stage_vb.add_child(_vp_container)

	_vp = SubViewport.new()
	_vp.own_world_3d = true
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_vp.msaa_3d = Viewport.MSAA_4X
	_vp_container.add_child(_vp)

	_build_3d_stage()

	_hud_lbl = Label.new()
	_hud_lbl.text = "  LMB Drag: Orbit  •  Wheel: Zoom  •  Click 'Save .tscn Prefab' to spawn from Logic Graphs!"
	_hud_lbl.add_theme_font_size_override("font_size", 11)
	_hud_lbl.modulate = Color(0.74, 0.82, 0.94)
	stage_vb.add_child(_hud_lbl)

	# RIGHT: HUMAN-FRIENDLY VFX INSPECTOR
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(310, 0)
	split2.add_child(scroll)
	split2.split_offset = -325

	var insp := VBoxContainer.new()
	insp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	insp.add_theme_constant_override("separation", 7)
	scroll.add_child(insp)

	_add_section(insp, "Colors & HDR Glow", Color(1.0, 0.80, 0.36))
	var col_row := HBoxContainer.new()
	col_row.add_theme_constant_override("separation", 6)
	_cp_start = _make_color_btn("Start", col_row)
	_cp_mid = _make_color_btn("Mid", col_row)
	_cp_end = _make_color_btn("Fade", col_row)
	insp.add_child(col_row)

	_sp_glow = _add_float_row(insp, "Glow Power (HDR):", 0.0, 8.0, 0.1)
	_cb_add = CheckBox.new()
	_cb_add.text = "Additive Neon Glow (Blend Add)"
	_cb_add.toggled.connect(func(_v): _push_ui_to_model())
	insp.add_child(_cb_add)

	_add_section(insp, "Timing & Burst", Color(0.45, 0.92, 1.0))
	_sp_amount = _add_int_row(insp, "Particle Count:", 4, 500)
	_sp_life = _add_float_row(insp, "Lifetime (sec):", 0.15, 10.0, 0.05)
	_sp_expl = _add_float_row(insp, "Explosiveness (0..1):", 0.0, 1.0, 0.05)
	_cb_oneshot = CheckBox.new()
	_cb_oneshot.text = "One-Shot Burst (Explosions / Hits)"
	_cb_oneshot.toggled.connect(func(_v): _push_ui_to_model())
	insp.add_child(_cb_oneshot)

	_add_section(insp, "Emitter & Motion", Color(0.55, 0.96, 0.65))
	_opt_shape = _add_opt_row(insp, "Emitter Shape:", ["Point", "Sphere", "Ring", "Wide Box"])
	_sp_rad = _add_float_row(insp, "Emitter Radius:", 0.05, 6.0, 0.05)
	_sp_spd_min = _add_float_row(insp, "Min Speed:", 0.0, 20.0, 0.1)
	_sp_spd_max = _add_float_row(insp, "Max Speed:", 0.0, 25.0, 0.1)
	_sp_spread = _add_float_row(insp, "Spread Angle (deg):", 0.0, 180.0, 2.0)
	_sp_grav = _add_float_row(insp, "Gravity Y (-down / +up):", -25.0, 12.0, 0.2)
	_sp_orbit = _add_float_row(insp, "Vortex Swirl Force:", -12.0, 12.0, 0.2)
	_sp_damp = _add_float_row(insp, "Air Drag / Damping:", 0.0, 8.0, 0.1)

	_add_section(insp, "Particle Mesh & Size", Color(0.84, 0.62, 1.0))
	_opt_mesh = _add_opt_row(insp, "Particle Shape:", ["Glowing Orb", "Faceted Diamond", "Spark Streak", "Cube", "Energy Ring"])
	_sp_sz_s = _add_float_row(insp, "Start Size:", 0.02, 2.0, 0.02)
	_sp_sz_e = _add_float_row(insp, "End Size:", 0.0, 2.0, 0.02)

func _build_3d_stage() -> void:
	_env = Environment.new()
	var sky := Sky.new()
	_sky_mat = ProceduralSkyMaterial.new()
	sky.sky_material = _sky_mat
	_env.background_mode = Environment.BG_SKY
	_env.sky = sky
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	_env.ambient_light_energy = 0.45
	_env.tonemap_mode = Environment.TONE_MAPPER_ACES
	_env.glow_enabled = true
	_env.glow_intensity = 0.65
	_env.glow_bloom = 0.20
	_env.glow_hdr_threshold = 1.05
	var we := WorldEnvironment.new()
	we.environment = _env
	_vp.add_child(we)

	var sun := DirectionalLight3D.new()
	sun.light_energy = 1.4
	sun.rotation_degrees = Vector3(-40.0, 35.0, 0.0)
	_vp.add_child(sun)
	_set_stage_lighting(0)

	# Sleek subtle cyber grid reference floor
	var fl := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(18.0, 18.0)
	fl.mesh = pm
	fl.position = Vector3(0.0, -1.1, 0.0)
	var fl_sh := Shader.new()
	fl_sh.code = "shader_type spatial;\nvarying vec3 wp;\nvoid vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }\nvoid fragment() { vec2 g = abs(fract(wp.xz * 0.5 - 0.5) - 0.5); float m = (1.0 - smoothstep(0.0, 0.025, min(g.x, g.y))) * smoothstep(8.5, 1.5, length(wp.xz)); ALBEDO = mix(vec3(0.03, 0.04, 0.065), vec3(0.14, 0.65, 0.85), m); EMISSION = vec3(0.14, 0.72, 0.95) * m * 0.65; ROUGHNESS = 0.32; METALLIC = 0.5; }\n"
	var fl_mat := ShaderMaterial.new()
	fl_mat.shader = fl_sh
	fl.material_override = fl_mat
	_vp.add_child(fl)

	# Small emitter origin ring marker
	var ring := MeshInstance3D.new()
	var rm := TorusMesh.new()
	rm.inner_radius = 0.24
	rm.outer_radius = 0.28
	ring.mesh = rm
	ring.position = Vector3(0.0, -1.06, 0.0)
	var rmat := StandardMaterial3D.new()
	rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rmat.albedo_color = Color(0.28, 0.85, 1.0, 0.55)
	rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ring.material_override = rmat
	_vp.add_child(ring)

	_pivot = Node3D.new()
	_vp.add_child(_pivot)
	_cam = Camera3D.new()
	_cam.fov = 45.0
	_pivot.add_child(_cam)
	_cam.current = true
	_update_orbit()

	_gpu_particles = GPUParticles3D.new()
	_gpu_particles.position = Vector3(0.0, -0.45, 0.0)
	_vp.add_child(_gpu_particles)

func _set_stage_lighting(idx: int) -> void:
	if not _sky_mat or not _env: return
	match idx:
		0: # Dark Stage
			_sky_mat.sky_top_color = Color(0.015, 0.02, 0.04)
			_sky_mat.sky_horizon_color = Color(0.05, 0.06, 0.11)
			_sky_mat.ground_bottom_color = Color(0.01, 0.012, 0.02)
			_sky_mat.ground_horizon_color = Color(0.03, 0.04, 0.07)
			_env.ambient_light_energy = 0.35
		1: # Neon Cyber
			_sky_mat.sky_top_color = Color(0.05, 0.08, 0.18)
			_sky_mat.sky_horizon_color = Color(0.32, 0.16, 0.34)
			_sky_mat.ground_bottom_color = Color(0.02, 0.03, 0.07)
			_sky_mat.ground_horizon_color = Color(0.12, 0.10, 0.20)
			_env.ambient_light_energy = 0.55
		2: # Daylight
			_sky_mat.sky_top_color = Color(0.24, 0.54, 0.92)
			_sky_mat.sky_horizon_color = Color(0.74, 0.85, 0.96)
			_sky_mat.ground_bottom_color = Color(0.15, 0.17, 0.20)
			_sky_mat.ground_horizon_color = Color(0.45, 0.48, 0.52)
			_env.ambient_light_energy = 1.0

func _add_section(parent: VBoxContainer, txt: String, col: Color) -> void:
	var lbl := Label.new()
	lbl.text = txt
	lbl.add_theme_font_size_override("font_size", 12)
	lbl.add_theme_color_override("font_color", col)
	parent.add_child(lbl)

func _make_color_btn(title: String, parent: HBoxContainer) -> ColorPickerButton:
	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var l := Label.new()
	l.text = title
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", 10)
	vb.add_child(l)
	var cp := ColorPickerButton.new()
	cp.custom_minimum_size = Vector2(0, 24)
	cp.color_changed.connect(func(_c): _push_ui_to_model())
	vb.add_child(cp)
	parent.add_child(vb)
	return cp

func _add_float_row(parent: VBoxContainer, title: String, mn: float, mx: float, stp: float) -> SpinBox:
	var hb := HBoxContainer.new()
	var l := Label.new()
	l.text = title
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.add_theme_font_size_override("font_size", 11)
	hb.add_child(l)
	var sb := SpinBox.new()
	sb.min_value = mn; sb.max_value = mx; sb.step = stp
	sb.custom_minimum_size = Vector2(88, 0)
	sb.value_changed.connect(func(_v): _push_ui_to_model())
	hb.add_child(sb)
	parent.add_child(hb)
	return sb

func _add_int_row(parent: VBoxContainer, title: String, mn: int, mx: int) -> SpinBox:
	var sb := _add_float_row(parent, title, float(mn), float(mx), 1.0)
	sb.rounded = true
	return sb

func _add_opt_row(parent: VBoxContainer, title: String, items: Array) -> OptionButton:
	var hb := HBoxContainer.new()
	var l := Label.new()
	l.text = title
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.add_theme_font_size_override("font_size", 11)
	hb.add_child(l)
	var opt := OptionButton.new()
	for it in items: opt.add_item(str(it))
	opt.item_selected.connect(func(_i): _push_ui_to_model())
	hb.add_child(opt)
	parent.add_child(hb)
	return opt

func _load_model(m: RefCounted) -> void:
	current_vfx = m
	_suppress_ui = true
	_name_edit.text = str(m.vfx_name)
	_sp_amount.value = int(m.amount)
	_sp_life.value = float(m.lifetime)
	_cb_oneshot.button_pressed = bool(m.one_shot)
	_sp_expl.value = float(m.explosiveness)
	_opt_shape.selected = maxi(0, EMIT_SHAPES.find(str(m.emission_shape)))
	_sp_rad.value = float(m.emission_radius)
	_sp_spd_min.value = float(m.speed_min)
	_sp_spd_max.value = float(m.speed_max)
	_sp_spread.value = float(m.spread)
	_sp_grav.value = float(m.gravity_y)
	_sp_orbit.value = float(m.orbit_vel)
	_sp_damp.value = float(m.damping)
	_opt_mesh.selected = maxi(0, MESH_SHAPES.find(str(m.particle_shape)))
	_sp_sz_s.value = float(m.size_start)
	_sp_sz_e.value = float(m.size_end)
	_cp_start.color = VfxModel._to_col(m.color_start)
	_cp_mid.color = VfxModel._to_col(m.color_mid)
	_cp_end.color = VfxModel._to_col(m.color_end)
	_sp_glow.value = float(m.glow_energy)
	_cb_add.button_pressed = bool(m.additive_blend)
	_suppress_ui = false
	_sync_live_preview()

func _push_ui_to_model() -> void:
	if _suppress_ui or current_vfx == null: return
	current_vfx.amount = int(_sp_amount.value)
	current_vfx.lifetime = float(_sp_life.value)
	current_vfx.one_shot = _cb_oneshot.button_pressed
	current_vfx.explosiveness = float(_sp_expl.value)
	current_vfx.emission_shape = EMIT_SHAPES[clampi(_opt_shape.selected, 0, EMIT_SHAPES.size() - 1)]
	current_vfx.emission_radius = float(_sp_rad.value)
	current_vfx.speed_min = float(_sp_spd_min.value)
	current_vfx.speed_max = float(_sp_spd_max.value)
	current_vfx.spread = float(_sp_spread.value)
	current_vfx.gravity_y = float(_sp_grav.value)
	current_vfx.orbit_vel = float(_sp_orbit.value)
	current_vfx.damping = float(_sp_damp.value)
	current_vfx.particle_shape = MESH_SHAPES[clampi(_opt_mesh.selected, 0, MESH_SHAPES.size() - 1)]
	current_vfx.size_start = float(_sp_sz_s.value)
	current_vfx.size_end = float(_sp_sz_e.value)
	current_vfx.color_start = [_cp_start.color.r, _cp_start.color.g, _cp_start.color.b, _cp_start.color.a]
	current_vfx.color_mid = [_cp_mid.color.r, _cp_mid.color.g, _cp_mid.color.b, _cp_mid.color.a]
	current_vfx.color_end = [_cp_end.color.r, _cp_end.color.g, _cp_end.color.b, _cp_end.color.a]
	current_vfx.glow_energy = float(_sp_glow.value)
	current_vfx.additive_blend = _cb_add.button_pressed
	_sync_live_preview()

func _sync_live_preview() -> void:
	if current_vfx == null or not is_instance_valid(_gpu_particles): return
	current_vfx.apply_to_gpu_particles(_gpu_particles)
	_gpu_particles.restart()
	_gpu_particles.emitting = true
	_hud_lbl.text = "  %d GPU Particles  •  %.2fs Lifetime  •  %s  •  LMB Orbit / Wheel Zoom  •  Output: %s" % [
		int(current_vfx.amount), float(current_vfx.lifetime),
		"One-Shot Burst" if bool(current_vfx.one_shot) else "Continuous Loop",
		str(current_vfx.output_path),
	]

func replay_burst() -> void:
	if is_instance_valid(_gpu_particles):
		_gpu_particles.restart()
		_gpu_particles.emitting = true

func save_and_export_current() -> void:
	if current_vfx == null: return
	current_vfx.save_to_file()
	var res: Dictionary = current_vfx.export_tscn()
	if bool(res.get("ok", false)):
		_status_lbl.text = "Exported -> %s (%.2f ms)" % [str(res.output_path).get_file(), float(res.elapsed_ms)]
		_status_lbl.add_theme_color_override("font_color", Color(0.45, 0.96, 0.68))
		Compat.scan_filesystem(plugin)
		_refresh_saved_vfx()
	else:
		_status_lbl.text = "Export error: %s" % str(res.get("error", ""))
		_status_lbl.add_theme_color_override("font_color", Color(1.0, 0.45, 0.45))

func drop_into_active_scene() -> void:
	if current_vfx == null: return
	save_and_export_current()
	if plugin == null:
		_status_lbl.text = "Open inside Godot Editor to drop into Scene Tree"
		return
	var ei = plugin.get_editor_interface()
	var root_nd: Node = ei.get_edited_scene_root() if ei and ei.has_method("get_edited_scene_root") else null
	if root_nd == null:
		_status_lbl.text = "Open a 3D scene in Godot first!"
		_status_lbl.add_theme_color_override("font_color", Color(1.0, 0.78, 0.36))
		return
	var sel := Compat.get_selected_nodes(plugin)
	var parent_nd: Node = sel[0] if not sel.is_empty() else root_nd
	var packed := ResourceLoader.load(str(current_vfx.output_path), "", ResourceLoader.CACHE_MODE_REPLACE) as PackedScene
	if packed:
		var inst := packed.instantiate()
		parent_nd.add_child(inst)
		inst.owner = root_nd
		Compat.inspect_object(plugin, inst)
		_status_lbl.text = "Dropped %s under %s!" % [inst.name, parent_nd.name]
		_status_lbl.add_theme_color_override("font_color", Color(0.42, 0.96, 1.0))

func _refresh_saved_vfx() -> void:
	_saved_list.clear()
	var dir_p := "res://vfx"
	if not DirAccess.dir_exists_absolute(ProjectSettings.globalize_path(dir_p)):
		return
	var da := DirAccess.open(dir_p)
	if not da: return
	var files: Array[String] = []
	da.list_dir_begin()
	var fn := da.get_next()
	while not fn.is_empty():
		if fn.ends_with(".nfv.json"): files.append(dir_p.path_join(fn))
		fn = da.get_next()
	da.list_dir_end()
	files.sort()
	for p in files:
		var idx := _saved_list.add_item(p.get_file())
		_saved_list.set_item_metadata(idx, p)

func _on_vp_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			_dragging = mb.pressed
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			_cam_dist = clampf(_cam_dist - 0.45, 2.5, 11.0)
			_update_orbit()
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_cam_dist = clampf(_cam_dist + 0.45, 2.5, 11.0)
			_update_orbit()
	elif event is InputEventMouseMotion and _dragging:
		_yaw -= event.relative.x * 0.012
		_pitch = clampf(_pitch - event.relative.y * 0.012, -1.25, 0.65)
		_update_orbit()

func _update_orbit() -> void:
	if is_instance_valid(_pivot):
		_pivot.rotation = Vector3(_pitch, _yaw, 0.0)
	if is_instance_valid(_cam):
		_cam.look_at_from_position(Vector3(0.0, 0.75, _cam_dist), Vector3(0.0, 0.15, 0.0), Vector3.UP)

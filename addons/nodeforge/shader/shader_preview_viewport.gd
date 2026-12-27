@tool
extends VBoxContainer
## Live Interactive 3D Material Preview Widget for NodeForge Shader Studio.
## Features an isolated SubViewport (own_world_3d = true), studio ACES+Bloom lighting,
## drag-to-orbit camera, mesh switcher (Sphere / Cube / Torus / Capsule / Plane),
## auto-turntable toggle, and Blender-style Solo Node Preview banner!

signal exit_solo_requested()

var _vp_container: SubViewportContainer
var _vp: SubViewport
var _pivot: Node3D
var _cam: Camera3D
var _mesh_inst: MeshInstance3D
var _shader_mat: ShaderMaterial
var _shader: Shader
var _sky_mat: ProceduralSkyMaterial
var _env: Environment
var _key_light: DirectionalLight3D
var _rim_light: DirectionalLight3D
var _solo_bar: HBoxContainer
var _solo_lbl: Label
var _spin_btn: Button

var _auto_spin: bool = true
var _dragging: bool = false
var _yaw: float = 0.45
var _pitch: float = -0.28
var _cam_dist: float = 4.35

func _init() -> void:
	custom_minimum_size = Vector2(320, 290)
	add_theme_constant_override("separation", 4)
	_build_preview_ui()

func _build_preview_ui() -> void:
	# Header + Mesh Switcher bar
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 4)
	add_child(top)

	var lbl := Label.new()
	lbl.text = "Live 3D Preview"
	lbl.add_theme_color_override("font_color", Color(0.55, 0.90, 1.0))
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(lbl)

	var mesh_opt := OptionButton.new()
	mesh_opt.add_item("Sphere")
	mesh_opt.add_item("Cube")
	mesh_opt.add_item("Torus")
	mesh_opt.add_item("Capsule")
	mesh_opt.add_item("Plane")
	mesh_opt.item_selected.connect(_set_preview_mesh)
	top.add_child(mesh_opt)

	var light_opt := OptionButton.new()
	light_opt.add_item("Neon")
	light_opt.add_item("Daylight")
	light_opt.add_item("Sunset")
	light_opt.add_item("Dark")
	light_opt.tooltip_text = "Switch studio lighting mood to test how your shader looks in different scenes!"
	light_opt.item_selected.connect(_set_lighting_preset)
	top.add_child(light_opt)

	_spin_btn = Button.new()
	_spin_btn.toggle_mode = true
	_spin_btn.button_pressed = true
	_spin_btn.text = "Spin"
	_spin_btn.tooltip_text = "Auto-rotate preview mesh (drag with LMB anytime to inspect)"
	_spin_btn.toggled.connect(func(on: bool): _auto_spin = on)
	top.add_child(_spin_btn)

	# Solo Node Preview banner (hidden unless inspecting a single node!)
	_solo_bar = HBoxContainer.new()
	_solo_bar.visible = false
	add_child(_solo_bar)

	_solo_lbl = Label.new()
	_solo_lbl.text = "● Solo Node Preview"
	_solo_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_solo_lbl.add_theme_font_size_override("font_size", 11)
	_solo_lbl.add_theme_color_override("font_color", Color(1.0, 0.86, 0.35))
	_solo_bar.add_child(_solo_lbl)

	var btn_exit_solo := Button.new()
	btn_exit_solo.text = "Show Final"
	btn_exit_solo.pressed.connect(func(): exit_solo_requested.emit())
	_solo_bar.add_child(btn_exit_solo)

	# Embedded isolated 3D SubViewport
	_vp_container = SubViewportContainer.new()
	_vp_container.stretch = true
	_vp_container.custom_minimum_size = Vector2(300, 240)
	_vp_container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_vp_container.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_vp_container.gui_input.connect(_on_vp_input)
	add_child(_vp_container)

	_vp = SubViewport.new()
	_vp.own_world_3d = true
	_vp.transparent_bg = false
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_vp.msaa_3d = Viewport.MSAA_4X
	_vp_container.add_child(_vp)

	# Studio lighting + Procedural Sky + ACES + HDR Bloom
	_env = Environment.new()
	var sky := Sky.new()
	_sky_mat = ProceduralSkyMaterial.new()
	_sky_mat.sky_top_color = Color(0.05, 0.08, 0.16)
	_sky_mat.sky_horizon_color = Color(0.24, 0.18, 0.32)
	_sky_mat.ground_bottom_color = Color(0.03, 0.04, 0.08)
	_sky_mat.ground_horizon_color = Color(0.10, 0.12, 0.20)
	sky.sky_material = _sky_mat
	_env.background_mode = Environment.BG_SKY
	_env.sky = sky
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	_env.ambient_light_energy = 0.65
	_env.tonemap_mode = Environment.TONE_MAPPER_ACES
	_env.glow_enabled = true
	_env.glow_intensity = 0.85
	_env.glow_bloom = 0.32
	_env.glow_hdr_threshold = 0.95
	var we := WorldEnvironment.new()
	we.environment = _env
	_vp.add_child(we)

	_key_light = DirectionalLight3D.new()
	_key_light.light_color = Color(1.0, 0.92, 0.82)
	_key_light.light_energy = 2.0
	_key_light.rotation_degrees = Vector3(-35.0, 42.0, 0.0)
	_vp.add_child(_key_light)

	_rim_light = DirectionalLight3D.new()
	_rim_light.light_color = Color(0.38, 0.72, 1.0)
	_rim_light.light_energy = 1.1
	_rim_light.rotation_degrees = Vector3(-18.0, -135.0, 0.0)
	_vp.add_child(_rim_light)

	# Subtle dark reference pedestal ring so transparent / dissolve shaders read clearly!
	var bg_ring := MeshInstance3D.new()
	var bm := CylinderMesh.new()
	bm.top_radius = 1.15
	bm.bottom_radius = 1.25
	bm.height = 0.08
	bg_ring.mesh = bm
	bg_ring.position = Vector3(0.0, -1.14, 0.0)
	var ped_mat := StandardMaterial3D.new()
	ped_mat.albedo_color = Color(0.09, 0.11, 0.16)
	ped_mat.roughness = 0.28
	ped_mat.metallic = 0.55
	bg_ring.material_override = ped_mat
	_vp.add_child(bg_ring)

	_pivot = Node3D.new()
	_vp.add_child(_pivot)

	_cam = Camera3D.new()
	_cam.keep_aspect = Camera3D.KEEP_WIDTH
	_cam.fov = 38.0
	_pivot.add_child(_cam)
	_cam.look_at_from_position(Vector3(0.0, 0.35, _cam_dist), Vector3(0.0, -0.05, 0.0), Vector3.UP)
	_cam.current = true
	_update_orbit()

	_shader = Shader.new()
	_shader_mat = ShaderMaterial.new()
	_shader_mat.shader = _shader

	_mesh_inst = MeshInstance3D.new()
	_mesh_inst.material_override = _shader_mat
	_vp.add_child(_mesh_inst)
	_set_preview_mesh(0)

func _set_preview_mesh(idx: int) -> void:
	match idx:
		0:
			var m := SphereMesh.new()
			m.radius = 0.92
			m.height = 1.84
			m.radial_segments = 48
			m.rings = 24
			_mesh_inst.mesh = m
		1:
			var m := BoxMesh.new()
			m.size = Vector3(1.38, 1.38, 1.38)
			m.subdivide_width = 12
			m.subdivide_height = 12
			m.subdivide_depth = 12
			_mesh_inst.mesh = m
		2:
			var m := TorusMesh.new()
			m.inner_radius = 0.46
			m.outer_radius = 0.98
			m.rings = 48
			m.ring_segments = 24
			_mesh_inst.mesh = m
		3:
			var m := CapsuleMesh.new()
			m.radius = 0.55
			m.height = 1.85
			_mesh_inst.mesh = m
		4:
			var m := PlaneMesh.new()
			m.size = Vector2(2.1, 2.1)
			m.subdivide_width = 24
			m.subdivide_depth = 24
			_mesh_inst.mesh = m

func apply_shader_code(gdshader_code: String, solo_label: String = "") -> void:
	if _shader == null:
		return
	_shader.code = gdshader_code
	_shader_mat.shader = _shader
	if solo_label.is_empty():
		_solo_bar.visible = false
	else:
		_solo_lbl.text = "● Solo Preview: %s" % solo_label
		_solo_bar.visible = true

func _process(delta: float) -> void:
	if not visible:
		return
	if _auto_spin and not _dragging and is_instance_valid(_mesh_inst):
		_mesh_inst.rotate_y(delta * 0.55)

func set_live_uniform(uname: String, val: Variant) -> void:
	if _shader_mat:
		_shader_mat.set_shader_parameter(uname, val)

func _set_lighting_preset(idx: int) -> void:
	if not _sky_mat or not _env or not _key_light or not _rim_light:
		return
	match idx:
		0: # Neon
			_sky_mat.sky_top_color = Color(0.05, 0.08, 0.16)
			_sky_mat.sky_horizon_color = Color(0.24, 0.18, 0.32)
			_sky_mat.ground_bottom_color = Color(0.03, 0.04, 0.08)
			_sky_mat.ground_horizon_color = Color(0.10, 0.12, 0.20)
			_env.ambient_light_energy = 0.65
			_key_light.light_color = Color(1.0, 0.92, 0.82)
			_key_light.light_energy = 2.0
			_rim_light.light_color = Color(0.38, 0.72, 1.0)
			_rim_light.light_energy = 1.1
		1: # Daylight Studio
			_sky_mat.sky_top_color = Color(0.22, 0.52, 0.92)
			_sky_mat.sky_horizon_color = Color(0.72, 0.84, 0.96)
			_sky_mat.ground_bottom_color = Color(0.16, 0.18, 0.22)
			_sky_mat.ground_horizon_color = Color(0.45, 0.50, 0.56)
			_env.ambient_light_energy = 1.1
			_key_light.light_color = Color(1.0, 0.98, 0.92)
			_key_light.light_energy = 2.6
			_rim_light.light_color = Color(0.75, 0.88, 1.0)
			_rim_light.light_energy = 0.9
		2: # Sunset Golden Hour
			_sky_mat.sky_top_color = Color(0.12, 0.10, 0.28)
			_sky_mat.sky_horizon_color = Color(0.92, 0.42, 0.24)
			_sky_mat.ground_bottom_color = Color(0.06, 0.04, 0.08)
			_sky_mat.ground_horizon_color = Color(0.34, 0.18, 0.16)
			_env.ambient_light_energy = 0.75
			_key_light.light_color = Color(1.0, 0.66, 0.36)
			_key_light.light_energy = 2.5
			_rim_light.light_color = Color(0.55, 0.35, 0.95)
			_rim_light.light_energy = 1.2
		3: # Dark Rim (pure glow showcase)
			_sky_mat.sky_top_color = Color(0.015, 0.018, 0.03)
			_sky_mat.sky_horizon_color = Color(0.04, 0.05, 0.08)
			_sky_mat.ground_bottom_color = Color(0.01, 0.01, 0.02)
			_sky_mat.ground_horizon_color = Color(0.02, 0.025, 0.04)
			_env.ambient_light_energy = 0.25
			_key_light.light_color = Color(0.8, 0.88, 1.0)
			_key_light.light_energy = 0.8
			_rim_light.light_color = Color(0.28, 0.88, 1.0)
			_rim_light.light_energy = 1.4

func _on_vp_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			_dragging = mb.pressed
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			_cam_dist = clampf(_cam_dist - 0.35, 2.8, 7.2)
			_update_orbit()
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_cam_dist = clampf(_cam_dist + 0.35, 2.8, 7.2)
			_update_orbit()
	elif event is InputEventMouseMotion and _dragging:
		_yaw -= event.relative.x * 0.012
		_pitch = clampf(_pitch - event.relative.y * 0.012, -1.2, 1.2)
		_update_orbit()

func _update_orbit() -> void:
	if is_instance_valid(_pivot):
		_pivot.rotation = Vector3(_pitch, _yaw, 0.0)
	if is_instance_valid(_cam):
		_cam.look_at_from_position(Vector3(0.0, 0.35, _cam_dist), Vector3(0.0, -0.05, 0.0), Vector3.UP)

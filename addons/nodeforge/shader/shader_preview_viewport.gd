@tool
extends VBoxContainer
## Pro Studio 3D Material Preview Widget for NodeForge Shader Studio v4.0.
## Features:
##  - 7 Preview Meshes including multi-part Studio Shader Ball & Faceted Crystal
##  - 4 Lighting Rigs (Neon / Daylight / Sunset / Dark)
##  - 3 Backdrops (Studio Sky / Alpha Checkerboard / Void Black)
##  - Live Bloom, Wireframe, Spin, Reset Cam, LMB Orbit & Mouse Wheel Zoom
##  - Blender-style Solo Node Preview banner + Live GLSL Complexity Stats

signal exit_solo_requested()

var _vp_container: SubViewportContainer
var _vp: SubViewport
var _pivot: Node3D
var _cam: Camera3D
var _mesh_root: Node3D
var _bg_ring: MeshInstance3D
var _mesh_inst: MeshInstance3D
var _mesh_ring: MeshInstance3D
var _inner_core: MeshInstance3D
var _checker_wall: MeshInstance3D
var _shader_mat: ShaderMaterial
var _shader: Shader
var _shader_2d: Shader
var _shader_mat_2d: ShaderMaterial
var _sky_shader: Shader
var _sky_shader_mat: ShaderMaterial
var _ptcl_shader: Shader
var _ptcl_shader_mat: ShaderMaterial
var _gpu_particles: GPUParticles3D
var _post_layer: CanvasLayer
var _post_rect: ColorRect
var _post_demo_mat: StandardMaterial3D
var _sprite_panel: Control
var _sprite_rect: TextureRect
var _preview_mode: String = "spatial" # spatial | canvas_item | post_fx | sky | particles
var _sky_mat: ProceduralSkyMaterial
var _env: Environment
var _key_light: DirectionalLight3D
var _rim_light: DirectionalLight3D
var _solo_bar: HBoxContainer
var _solo_lbl: Label
var _stats_lbl: Label
var _spin_btn: Button

var _auto_spin: bool = true
var _dragging: bool = false
var _yaw: float = 0.45
var _pitch: float = -0.24
var _cam_dist: float = 4.45
var _cur_mesh_idx: int = 0

func _init() -> void:
	custom_minimum_size = Vector2(335, 310)
	add_theme_constant_override("separation", 4)
	_build_preview_ui()

func _build_preview_ui() -> void:
	# Row 1: Title + Mesh Switcher + Lighting Rig
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 4)
	add_child(top)

	var lbl := Label.new()
	lbl.text = "3D Preview"
	lbl.add_theme_color_override("font_color", Color(0.55, 0.90, 1.0))
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(lbl)

	var mesh_opt := OptionButton.new()
	mesh_opt.add_item("Shader Ball")
	mesh_opt.add_item("Sphere")
	mesh_opt.add_item("Crystal")
	mesh_opt.add_item("Torus")
	mesh_opt.add_item("Cube")
	mesh_opt.add_item("Capsule")
	mesh_opt.add_item("Plane")
	mesh_opt.tooltip_text = "Switch 3D preview mesh (Shader Ball shows reflections + inner transparency core!)"
	mesh_opt.item_selected.connect(_set_preview_mesh)
	top.add_child(mesh_opt)

	var light_opt := OptionButton.new()
	light_opt.add_item("Neon")
	light_opt.add_item("Daylight")
	light_opt.add_item("Sunset")
	light_opt.add_item("Dark")
	light_opt.tooltip_text = "Switch studio lighting mood"
	light_opt.item_selected.connect(_set_lighting_preset)
	top.add_child(light_opt)

	# Row 2: Backdrop + Bloom + Wireframe + Spin + Reset
	var bar2 := HBoxContainer.new()
	bar2.add_theme_constant_override("separation", 4)
	add_child(bar2)

	var bg_opt := OptionButton.new()
	bg_opt.add_item("Sky BG")
	bg_opt.add_item("Alpha Grid")
	bg_opt.add_item("Void Black")
	bg_opt.tooltip_text = "Switch preview backdrop (Alpha Grid helps inspect transparency & dissolve!)"
	bg_opt.item_selected.connect(_set_backdrop_mode)
	bar2.add_child(bg_opt)

	var btn_bloom := Button.new()
	btn_bloom.toggle_mode = true
	btn_bloom.button_pressed = true
	btn_bloom.text = "Bloom"
	btn_bloom.tooltip_text = "Toggle ACES HDR Glow / Bloom"
	btn_bloom.toggled.connect(func(on: bool):
		if _env: _env.glow_enabled = on
	)
	bar2.add_child(btn_bloom)

	var btn_wire := Button.new()
	btn_wire.toggle_mode = true
	btn_wire.button_pressed = false
	btn_wire.text = "Wire"
	btn_wire.tooltip_text = "Toggle 3D Wireframe overlay (inspect vertex displacement!)"
	btn_wire.toggled.connect(func(on: bool):
		if _vp:
			_vp.debug_draw = Viewport.DEBUG_DRAW_WIREFRAME if on else Viewport.DEBUG_DRAW_DISABLED
	)
	bar2.add_child(btn_wire)

	_spin_btn = Button.new()
	_spin_btn.toggle_mode = true
	_spin_btn.button_pressed = true
	_spin_btn.text = "Spin"
	_spin_btn.toggled.connect(func(on: bool): _auto_spin = on)
	bar2.add_child(_spin_btn)

	var btn_rst := Button.new()
	btn_rst.text = "Rst"
	btn_rst.tooltip_text = "Reset preview camera angle & zoom"
	btn_rst.pressed.connect(func():
		_yaw = 0.45
		_pitch = -0.24
		_cam_dist = 4.45
		_update_orbit()
	)
	bar2.add_child(btn_rst)

	# Solo Node Preview banner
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
	_vp_container.custom_minimum_size = Vector2(310, 240)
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
	sky.sky_material = _sky_mat
	_env.background_mode = Environment.BG_SKY
	_env.background_color = Color(0.015, 0.018, 0.028)
	_env.sky = sky
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	_env.ambient_light_energy = 0.65
	_env.tonemap_mode = Environment.TONE_MAPPER_ACES
	_env.glow_enabled = true
	_env.glow_intensity = 0.85
	_env.glow_bloom = 0.30
	_env.glow_hdr_threshold = 0.95
	var we := WorldEnvironment.new()
	we.environment = _env
	_vp.add_child(we)

	_key_light = DirectionalLight3D.new()
	_key_light.rotation_degrees = Vector3(-35.0, 42.0, 0.0)
	_vp.add_child(_key_light)

	_rim_light = DirectionalLight3D.new()
	_rim_light.rotation_degrees = Vector3(-18.0, -135.0, 0.0)
	_vp.add_child(_rim_light)
	_set_lighting_preset(0)

	# Studio dark metallic pedestal base
	_bg_ring = MeshInstance3D.new()
	var bm := CylinderMesh.new()
	bm.top_radius = 1.15
	bm.bottom_radius = 1.26
	bm.height = 0.08
	_bg_ring.mesh = bm
	_bg_ring.position = Vector3(0.0, -1.16, 0.0)
	var ped_mat := StandardMaterial3D.new()
	ped_mat.albedo_color = Color(0.085, 0.10, 0.15)
	ped_mat.roughness = 0.25
	ped_mat.metallic = 0.62
	_bg_ring.material_override = ped_mat
	_vp.add_child(_bg_ring)

	_pivot = Node3D.new()
	_vp.add_child(_pivot)

	_cam = Camera3D.new()
	_cam.keep_aspect = Camera3D.KEEP_WIDTH
	_cam.fov = 38.0
	_pivot.add_child(_cam)

	# Camera-facing Checkerboard Backdrop (shown in "Alpha Grid" mode!)
	_checker_wall = MeshInstance3D.new()
	var cw_m := PlaneMesh.new()
	cw_m.size = Vector2(9.0, 9.0)
	_checker_wall.mesh = cw_m
	_checker_wall.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	_checker_wall.position = Vector3(0.0, 0.0, -2.5)
	var cw_sh := Shader.new()
	cw_sh.code = "shader_type spatial;\nrender_mode unshaded;\nvoid fragment() { vec2 g = floor(UV * 26.0); float c = mod(g.x + g.y, 2.0); ALBEDO = mix(vec3(0.14, 0.16, 0.20), vec3(0.26, 0.29, 0.35), c); }\n"
	var cw_mat := ShaderMaterial.new()
	cw_mat.shader = cw_sh
	_checker_wall.material_override = cw_mat
	_checker_wall.visible = false
	_pivot.add_child(_checker_wall)

	_cam.current = true
	_update_orbit()

	_shader = Shader.new()
	_shader_mat = ShaderMaterial.new()
	_shader_mat.shader = _shader

	_mesh_root = Node3D.new()
	_vp.add_child(_mesh_root)

	_mesh_inst = MeshInstance3D.new()
	_mesh_inst.material_override = _shader_mat
	_mesh_root.add_child(_mesh_inst)

	# Sculpted equatorial shader ring + inner dark-chrome reference core (used by Studio Shader Ball!)
	_mesh_ring = MeshInstance3D.new()
	var rt := TorusMesh.new()
	rt.inner_radius = 0.78
	rt.outer_radius = 1.06
	rt.rings = 48
	rt.ring_segments = 24
	_mesh_ring.mesh = rt
	_mesh_ring.rotation_degrees = Vector3(24.0, 0.0, 14.0)
	_mesh_ring.material_override = _shader_mat
	_mesh_root.add_child(_mesh_ring)

	_inner_core = MeshInstance3D.new()
	var ic := SphereMesh.new()
	ic.radius = 0.44
	ic.height = 0.88
	_inner_core.mesh = ic
	var core_mat := StandardMaterial3D.new()
	core_mat.albedo_color = Color(0.14, 0.16, 0.22)
	core_mat.metallic = 0.90
	core_mat.roughness = 0.16
	_inner_core.material_override = core_mat
	_mesh_root.add_child(_inner_core)

	_set_preview_mesh(0)

	# Full-screen Post-FX overlay inside the 3D SubViewport (active in "post_fx" mode!)
	_shader_2d = Shader.new()
	_shader_mat_2d = ShaderMaterial.new()
	_shader_mat_2d.shader = _shader_2d

	# Live 360° Procedural Sky + Live GPU Particles preview materials (active in "sky" / "particles" modes!)
	_sky_shader = Shader.new()
	_sky_shader_mat = ShaderMaterial.new()
	_sky_shader_mat.shader = _sky_shader

	_ptcl_shader = Shader.new()
	_ptcl_shader_mat = ShaderMaterial.new()
	_ptcl_shader_mat.shader = _ptcl_shader

	_gpu_particles = GPUParticles3D.new()
	_gpu_particles.amount = 260
	_gpu_particles.lifetime = 2.4
	_gpu_particles.preprocess = 1.2
	_gpu_particles.position = Vector3(0.0, -0.85, 0.0)
	_gpu_particles.visibility_aabb = AABB(Vector3(-5, -5, -5), Vector3(10, 10, 10))
	_gpu_particles.process_material = _ptcl_shader_mat
	var pm := SphereMesh.new()
	pm.radius = 0.048
	pm.height = 0.096
	pm.radial_segments = 12
	pm.rings = 6
	var pdraw := StandardMaterial3D.new()
	pdraw.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pdraw.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	pdraw.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pdraw.vertex_color_use_as_albedo = true
	pm.material = pdraw
	_gpu_particles.draw_pass_1 = pm
	_gpu_particles.visible = false
	_gpu_particles.emitting = false
	_vp.add_child(_gpu_particles)

	_post_demo_mat = StandardMaterial3D.new()
	_post_demo_mat.albedo_color = Color(0.95, 0.34, 0.28)
	_post_demo_mat.metallic = 0.35
	_post_demo_mat.roughness = 0.22
	_post_demo_mat.emission_enabled = true
	_post_demo_mat.emission = Color(0.16, 0.85, 1.0)
	_post_demo_mat.emission_energy_multiplier = 0.45

	_post_layer = CanvasLayer.new()
	_post_layer.visible = false
	_vp.add_child(_post_layer)
	_post_rect = ColorRect.new()
	_post_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_post_rect.material = _shader_mat_2d
	_post_layer.add_child(_post_rect)

	# Crisp 2D Sprite Preview panel (active in "canvas_item" mode!)
	_sprite_panel = Control.new()
	_sprite_panel.visible = false
	_sprite_panel.custom_minimum_size = Vector2(310, 240)
	_sprite_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sprite_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(_sprite_panel)

	var chk_bg := ColorRect.new()
	chk_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var chk_sh := Shader.new()
	chk_sh.code = "shader_type canvas_item;\nvoid fragment() { vec2 g = floor(FRAGCOORD.xy / 14.0); float c = mod(g.x + g.y, 2.0); COLOR = vec4(mix(vec3(0.12, 0.14, 0.18), vec3(0.20, 0.23, 0.29), c), 1.0); }\n"
	var chk_m := ShaderMaterial.new()
	chk_m.shader = chk_sh
	chk_bg.material = chk_m
	_sprite_panel.add_child(chk_bg)

	var center_c := CenterContainer.new()
	center_c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_sprite_panel.add_child(center_c)

	_sprite_rect = TextureRect.new()
	_sprite_rect.texture = _build_demo_2d_sprite_tex()
	_sprite_rect.custom_minimum_size = Vector2(220, 220)
	_sprite_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_sprite_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_sprite_rect.material = _shader_mat_2d
	center_c.add_child(_sprite_rect)

	# Compact bottom stats / controls caption
	_stats_lbl = Label.new()
	_stats_lbl.text = "LMB: Orbit  •  Wheel: Zoom  •  Studio Shader Ball"
	_stats_lbl.add_theme_font_size_override("font_size", 10)
	_stats_lbl.modulate = Color(0.68, 0.78, 0.90)
	add_child(_stats_lbl)

func _build_crystal_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sides := 6
	var r := 0.72
	var top_p := Vector3(0.0, 1.05, 0.0)
	var bot_p := Vector3(0.0, -1.05, 0.0)
	var upper_y := 0.28
	var lower_y := -0.28
	for i in sides:
		var a0 := (float(i) / float(sides)) * TAU
		var a1 := (float(i + 1) / float(sides)) * TAU
		var u0 := Vector3(cos(a0) * r, upper_y, sin(a0) * r)
		var u1 := Vector3(cos(a1) * r, upper_y, sin(a1) * r)
		var l0 := Vector3(cos(a0) * r * 0.92, lower_y, sin(a0) * r * 0.92)
		var l1 := Vector3(cos(a1) * r * 0.92, lower_y, sin(a1) * r * 0.92)
		var f0 := float(i) / float(sides)
		var f1 := float(i + 1) / float(sides)
		# Top crown facet
		st.set_uv(Vector2((f0 + f1) * 0.5, 0.0)); st.add_vertex(top_p)
		st.set_uv(Vector2(f1, 0.35)); st.add_vertex(u1)
		st.set_uv(Vector2(f0, 0.35)); st.add_vertex(u0)
		# Middle girdle quad
		st.set_uv(Vector2(f0, 0.35)); st.add_vertex(u0)
		st.set_uv(Vector2(f1, 0.35)); st.add_vertex(u1)
		st.set_uv(Vector2(f1, 0.65)); st.add_vertex(l1)
		st.set_uv(Vector2(f0, 0.35)); st.add_vertex(u0)
		st.set_uv(Vector2(f1, 0.65)); st.add_vertex(l1)
		st.set_uv(Vector2(f0, 0.65)); st.add_vertex(l0)
		# Bottom point facet
		st.set_uv(Vector2(f0, 0.65)); st.add_vertex(l0)
		st.set_uv(Vector2(f1, 0.65)); st.add_vertex(l1)
		st.set_uv(Vector2((f0 + f1) * 0.5, 1.0)); st.add_vertex(bot_p)
	st.generate_normals()
	return st.commit()

func _set_preview_mesh(idx: int) -> void:
	_cur_mesh_idx = idx
	_mesh_ring.visible = (idx == 0)
	_inner_core.visible = (idx == 0)
	match idx:
		0: # Studio Shader Ball
			var m := SphereMesh.new()
			m.radius = 0.84
			m.height = 1.68
			m.radial_segments = 48
			m.rings = 24
			_mesh_inst.mesh = m
		1: # Pure Sphere
			var m := SphereMesh.new()
			m.radius = 0.92
			m.height = 1.84
			m.radial_segments = 48
			m.rings = 24
			_mesh_inst.mesh = m
		2: # Faceted Crystal
			_mesh_inst.mesh = _build_crystal_mesh()
		3: # Torus
			var m := TorusMesh.new()
			m.inner_radius = 0.46
			m.outer_radius = 0.98
			m.rings = 48
			m.ring_segments = 24
			_mesh_inst.mesh = m
		4: # Cube
			var m := BoxMesh.new()
			m.size = Vector3(1.36, 1.36, 1.36)
			m.subdivide_width = 16
			m.subdivide_height = 16
			m.subdivide_depth = 16
			_mesh_inst.mesh = m
		5: # Capsule
			var m := CapsuleMesh.new()
			m.radius = 0.54
			m.height = 1.82
			_mesh_inst.mesh = m
		6: # High-res Plane
			var m := PlaneMesh.new()
			m.size = Vector2(2.15, 2.15)
			m.subdivide_width = 32
			m.subdivide_depth = 32
			_mesh_inst.mesh = m

func _set_backdrop_mode(idx: int) -> void:
	if not _env or not _checker_wall:
		return
	match idx:
		0: # Studio Sky
			_env.background_mode = Environment.BG_SKY
			_checker_wall.visible = false
		1: # Alpha Grid
			_env.background_mode = Environment.BG_COLOR
			_checker_wall.visible = true
		2: # Void Black
			_env.background_mode = Environment.BG_COLOR
			_env.background_color = Color(0.01, 0.012, 0.02)
			_checker_wall.visible = false

func _build_demo_2d_sprite_tex() -> ImageTexture:
	var sz := 128
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var cx := float(sz) * 0.5
	var cy := float(sz) * 0.5
	for y in sz:
		for x in sz:
			var dx := (float(x) - cx) / (float(sz) * 0.34)
			var dy := (float(y) - cy) / (float(sz) * 0.42)
			# Crisp faceted gem / shield silhouette with generous transparent margin for 2D Outline!
			var d_gem := absf(dx) * 1.15 + absf(dy)
			var in_gem := d_gem < 0.92 and absf(dx) < 0.68
			if in_gem:
				var shade := clampf(1.0 - d_gem * 0.55 + (0.22 if dx < 0.0 else -0.14) + (0.18 if dy < 0.0 else -0.12), 0.25, 1.0)
				var col := Color(0.18 * shade, 0.72 * shade + 0.16, 1.0 * shade, 1.0)
				if d_gem < 0.36:
					col = col.lerp(Color(1.0, 0.96, 0.72, 1.0), 0.72)
				img.set_pixel(x, y, col)
	return ImageTexture.create_from_image(img)

func apply_shader_code(gdshader_code: String, solo_label: String = "", stats_text: String = "", shader_mode: String = "spatial") -> void:
	if _shader == null:
		return
	_preview_mode = shader_mode
	if shader_mode == "canvas_item":
		_vp_container.visible = false
		_sprite_panel.visible = true
		_post_layer.visible = false
		if _gpu_particles:
			_gpu_particles.visible = false
			_gpu_particles.emitting = false
		_shader_2d.code = gdshader_code
		_shader_mat_2d.shader = _shader_2d
	elif shader_mode == "post_fx":
		_vp_container.visible = true
		_sprite_panel.visible = false
		_post_layer.visible = true
		_mesh_root.visible = true
		if _bg_ring: _bg_ring.visible = true
		if _gpu_particles:
			_gpu_particles.visible = false
			_gpu_particles.emitting = false
		if _env and _env.sky: _env.sky.sky_material = _sky_mat
		_mesh_inst.material_override = _post_demo_mat
		_mesh_ring.material_override = _post_demo_mat
		_shader_2d.code = gdshader_code
		_shader_mat_2d.shader = _shader_2d
	elif shader_mode == "sky":
		_vp_container.visible = true
		_sprite_panel.visible = false
		_post_layer.visible = false
		_mesh_root.visible = false
		if _bg_ring: _bg_ring.visible = false
		if _checker_wall: _checker_wall.visible = false
		if _gpu_particles:
			_gpu_particles.visible = false
			_gpu_particles.emitting = false
		_sky_shader.code = gdshader_code
		_sky_shader_mat.shader = _sky_shader
		if _env and _env.sky:
			_env.background_mode = Environment.BG_SKY
			_env.sky.sky_material = _sky_shader_mat
	elif shader_mode == "particles":
		_vp_container.visible = true
		_sprite_panel.visible = false
		_post_layer.visible = false
		_mesh_root.visible = false
		if _bg_ring: _bg_ring.visible = true
		if _env and _env.sky: _env.sky.sky_material = _sky_mat
		_ptcl_shader.code = gdshader_code
		_ptcl_shader_mat.shader = _ptcl_shader
		if _gpu_particles:
			_gpu_particles.process_material = _ptcl_shader_mat
			_gpu_particles.visible = true
			_gpu_particles.emitting = true
	else:
		_vp_container.visible = true
		_sprite_panel.visible = false
		_post_layer.visible = false
		_mesh_root.visible = true
		if _bg_ring: _bg_ring.visible = true
		if _gpu_particles:
			_gpu_particles.visible = false
			_gpu_particles.emitting = false
		if _env and _env.sky: _env.sky.sky_material = _sky_mat
		_mesh_inst.material_override = _shader_mat
		_mesh_ring.material_override = _shader_mat
		_shader.code = gdshader_code
		_shader_mat.shader = _shader
	if solo_label.is_empty():
		_solo_bar.visible = false
	else:
		_solo_lbl.text = "● Solo Preview: %s" % solo_label
		_solo_bar.visible = true
	if _stats_lbl and not stats_text.is_empty():
		_stats_lbl.text = stats_text

func set_live_uniform(uname: String, val: Variant) -> void:
	if _shader_mat:
		_shader_mat.set_shader_parameter(uname, val)
	if _shader_mat_2d:
		_shader_mat_2d.set_shader_parameter(uname, val)
	if _sky_shader_mat:
		_sky_shader_mat.set_shader_parameter(uname, val)
	if _ptcl_shader_mat:
		_ptcl_shader_mat.set_shader_parameter(uname, val)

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
			_rim_light.light_energy = 1.15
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
		3: # Dark Rim
			_sky_mat.sky_top_color = Color(0.015, 0.018, 0.03)
			_sky_mat.sky_horizon_color = Color(0.04, 0.05, 0.08)
			_sky_mat.ground_bottom_color = Color(0.01, 0.01, 0.02)
			_sky_mat.ground_horizon_color = Color(0.02, 0.025, 0.04)
			_env.ambient_light_energy = 0.25
			_key_light.light_color = Color(0.8, 0.88, 1.0)
			_key_light.light_energy = 0.85
			_rim_light.light_color = Color(0.28, 0.88, 1.0)
			_rim_light.light_energy = 1.4

func _process(delta: float) -> void:
	if not visible:
		return
	if _auto_spin and not _dragging and is_instance_valid(_mesh_root):
		_mesh_root.rotate_y(delta * 0.52)

func _on_vp_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			_dragging = mb.pressed
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			_cam_dist = clampf(_cam_dist - 0.35, 2.7, 7.2)
			_update_orbit()
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_cam_dist = clampf(_cam_dist + 0.35, 2.7, 7.2)
			_update_orbit()
	elif event is InputEventMouseMotion and _dragging:
		_yaw -= event.relative.x * 0.012
		_pitch = clampf(_pitch - event.relative.y * 0.012, -1.2, 1.2)
		_update_orbit()

func _update_orbit() -> void:
	if is_instance_valid(_pivot):
		_pivot.rotation = Vector3(_pitch, _yaw, 0.0)
	if is_instance_valid(_cam):
		_cam.look_at_from_position(Vector3(0.0, 0.34, _cam_dist), Vector3(0.0, -0.05, 0.0), Vector3.UP)

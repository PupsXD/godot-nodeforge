extends Node3D
## Neon Cyber Arena for testing NodeForge-compiled scripts + real Godot 4.8 NavMesh!
## Player (CharacterBody3D), 3 NavMesh Drones (NavigationAgent3D), and 8 Crystals
## are ALL powered by zero-overhead scripts compiled from res://graphs/*.nfg.json.

var _crystals_collected: int = 0
var _total_crystals: int = 8
var _player: CharacterBody3D
var _camera: Camera3D
var _hud_score: Label
var _hud_fps: Label
var _hud_banner: Label
var _banner_timer: float = 3.0
var _smooth_fps: float = 60.0

func _ready() -> void:
	add_to_group("game_manager")
	_setup_environment()
	_build_arena_and_navmesh()
	_spawn_player()
	_spawn_drones()
	_spawn_crystals()
	_build_hud()

func _make_mat(albedo: Color, metallic: float = 0.25, roughness: float = 0.45, emission: Color = Color.BLACK, emit_energy: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = albedo
	m.metallic = metallic
	m.roughness = roughness
	if emit_energy > 0.0:
		m.emission_enabled = true
		m.emission = emission
		m.emission_energy_multiplier = emit_energy
	return m

func _add_static_box(parent: Node, pos: Vector3, sz: Vector3, mat: Material, add_collider: bool = true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	if add_collider:
		var sb := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = sz
		cs.shape = bs
		sb.add_child(cs)
		mi.add_child(sb)
	return mi

func _setup_environment() -> void:
	var env := Environment.new()
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.05, 0.08, 0.18)
	sky_mat.sky_horizon_color = Color(0.55, 0.26, 0.34)
	sky_mat.ground_bottom_color = Color(0.03, 0.04, 0.08)
	sky_mat.ground_horizon_color = Color(0.18, 0.14, 0.24)
	sky_mat.sun_angle_max = 18.0
	sky.sky_material = sky_mat
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.glow_enabled = true
	env.glow_intensity = 0.75
	env.glow_bloom = 0.28
	env.glow_hdr_threshold = 0.95
	env.ssao_enabled = true
	env.fog_enabled = true
	env.fog_light_color = Color(0.24, 0.18, 0.34)
	env.fog_density = 0.012
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	var sun := DirectionalLight3D.new()
	sun.light_color = Color(1.0, 0.82, 0.64)
	sun.light_energy = 2.4
	sun.shadow_enabled = true
	sun.rotation_degrees = Vector3(-34.0, 38.0, 0.0)
	add_child(sun)

func _make_shader_mat(shader_path: String) -> Material:
	if FileAccess.file_exists(shader_path):
		var sh := load(shader_path) as Shader
		if sh:
			var sm := ShaderMaterial.new()
			sm.shader = sh
			return sm
	return _make_mat(Color(0.2, 0.85, 1.0), 0.3, 0.3)

func _build_arena_and_navmesh() -> void:
	var nav_region := NavigationRegion3D.new()
	nav_region.name = "ArenaNavMesh"
	add_child(nav_region)

	var floor_mat := _make_shader_mat("res://shaders/cyber_floor_fx.gdshader")
	var wall_mat := _make_mat(Color(0.13, 0.15, 0.22), 0.55, 0.35)
	var pillar_mat := _make_mat(Color(0.16, 0.18, 0.26), 0.60, 0.30)
	var cyan_neon := _make_mat(Color(0.2, 0.95, 1.0), 0.1, 0.2, Color(0.2, 0.95, 1.0), 2.0)
	var mag_neon := _make_mat(Color(1.0, 0.22, 0.72), 0.1, 0.2, Color(1.0, 0.22, 0.72), 2.0)
	var gold_neon := _make_mat(Color(1.0, 0.78, 0.22), 0.2, 0.2, Color(1.0, 0.75, 0.20), 2.2)

	# Arena floor (38 x 38m) rendered cleanly by NodeForge Shader Studio's Triplanar Cyber Grid shader!
	_add_static_box(nav_region, Vector3(0, -0.5, 0), Vector3(38, 1.0, 38), floor_mat, true)

	# Outer perimeter walls
	var half := 19.0
	_add_static_box(nav_region, Vector3(0, 1.2, -half), Vector3(38.0, 2.4, 1.0), wall_mat, true)
	_add_static_box(nav_region, Vector3(0, 1.2,  half), Vector3(38.0, 2.4, 1.0), wall_mat, true)
	_add_static_box(nav_region, Vector3(-half, 1.2, 0), Vector3(1.0, 2.4, 38.0), wall_mat, true)
	_add_static_box(nav_region, Vector3( half, 1.2, 0), Vector3(1.0, 2.4, 38.0), wall_mat, true)

	# Neon top trim along perimeter walls
	_add_static_box(self, Vector3(0, 2.48, -half), Vector3(38.0, 0.18, 0.35), cyan_neon, false)
	_add_static_box(self, Vector3(0, 2.48,  half), Vector3(38.0, 0.18, 0.35), cyan_neon, false)
	_add_static_box(self, Vector3(-half, 2.48, 0), Vector3(0.35, 0.18, 38.0), mag_neon, false)
	_add_static_box(self, Vector3( half, 2.48, 0), Vector3(0.35, 0.18, 38.0), mag_neon, false)

	# Interior cover walls & architectural pillars (NavMesh routes drones around these!)
	var obstacles := [
		[Vector3(-7.0, 1.5, -5.0), Vector3(2.8, 3.0, 5.5)],
		[Vector3( 7.0, 1.5, -5.0), Vector3(2.8, 3.0, 5.5)],
		[Vector3(-7.0, 1.5,  6.5), Vector3(5.2, 3.0, 2.4)],
		[Vector3( 7.0, 1.5,  6.5), Vector3(5.2, 3.0, 2.4)],
		[Vector3( 0.0, 2.2, -10.5), Vector3(6.0, 4.4, 2.2)],
		[Vector3( 0.0, 1.1,  2.0), Vector3(2.8, 2.2, 2.8)],
	]
	for idx in obstacles.size():
		var p: Vector3 = obstacles[idx][0]
		var s: Vector3 = obstacles[idx][1]
		_add_static_box(nav_region, p, s, pillar_mat, true)
		var ring_mat := cyan_neon if idx % 2 == 0 else mag_neon
		_add_static_box(self, Vector3(p.x, p.y + s.y * 0.5 + 0.1, p.z), Vector3(s.x + 0.18, 0.16, s.z + 0.18), ring_mat, false)

	# Center neon arch landmark + NodeForge Forcefield Energy Shield Portal!
	_add_static_box(self, Vector3(-6.0, 4.5, -14.5), Vector3(1.1, 9.0, 1.1), pillar_mat, false)
	_add_static_box(self, Vector3( 6.0, 4.5, -14.5), Vector3(1.1, 9.0, 1.1), pillar_mat, false)
	_add_static_box(self, Vector3( 0.0, 9.0, -14.5), Vector3(13.2, 1.0, 1.3), pillar_mat, false)
	_add_static_box(self, Vector3( 0.0, 8.4, -14.5), Vector3(11.6, 0.25, 0.5), gold_neon, false)

	var shield_mat := _make_shader_mat("res://shaders/cyber_shield_fx.gdshader")
	var portal_mat := _make_shader_mat("res://shaders/portal_vortex_fx.gdshader")
	var portal_pane := MeshInstance3D.new()
	var pm := BoxMesh.new()
	pm.size = Vector3(10.8, 7.8, 0.18)
	portal_pane.mesh = pm
	portal_pane.position = Vector3(0.0, 4.2, -14.5)
	portal_pane.material_override = portal_mat
	add_child(portal_pane)

	# Glowing translucent Forcefield Orb hovering over the central podium!
	var center_orb := MeshInstance3D.new()
	var osm := SphereMesh.new()
	osm.radius = 1.65
	osm.height = 3.3
	osm.radial_segments = 40
	osm.rings = 20
	center_orb.mesh = osm
	center_orb.position = Vector3(0.0, 4.1, 2.0)
	center_orb.material_override = shield_mat
	add_child(center_orb)

	# Attach live GPU Particle VFX prefabs exported by NodeForge Particle VFX Studio!
	if FileAccess.file_exists("res://vfx/portal_sparks_vfx.tscn"):
		var pvfx := (load("res://vfx/portal_sparks_vfx.tscn") as PackedScene).instantiate() as Node3D
		if pvfx:
			pvfx.position = Vector3(0.0, 2.6, 2.0)
			add_child(pvfx)
	if FileAccess.file_exists("res://vfx/level_up_vfx.tscn"):
		for bx in [-5.8, 5.8]:
			var bvfx := (load("res://vfx/level_up_vfx.tscn") as PackedScene).instantiate() as Node3D
			if bvfx:
				bvfx.position = Vector3(bx, 0.2, -13.6)
				add_child(bvfx)

	# Distant skyline monoliths outside arena
	var sky_mat := _make_mat(Color(0.06, 0.07, 0.12), 0.4, 0.6)
	for i in 12:
		var ang := (float(i) / 12.0) * TAU
		var rad := 34.0 + float(i % 3) * 6.0
		var h := 14.0 + float((i * 11) % 24)
		var pos := Vector3(cos(ang) * rad, h * 0.5 - 2.0, sin(ang) * rad)
		_add_static_box(self, pos, Vector3(5.0, h, 5.0), sky_mat, false)
		_add_static_box(self, Vector3(pos.x, pos.y + h * 0.5 - 0.8, pos.z), Vector3(5.3, 0.55, 5.3), cyan_neon if i % 2 == 0 else mag_neon, false)

	# Bake real Godot 4.8 Recast/Detour NavigationMesh from static colliders (fast, zero warnings!)
	var nav_mesh := NavigationMesh.new()
	nav_mesh.cell_height = 0.25
	nav_mesh.agent_radius = 0.75
	nav_mesh.agent_height = 1.75
	nav_mesh.agent_max_climb = 0.5
	nav_mesh.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	nav_region.navigation_mesh = nav_mesh
	nav_region.bake_navigation_mesh(false)

func _spawn_player() -> void:
	_player = CharacterBody3D.new()
	_player.name = "Player"
	_player.position = Vector3(0.0, 1.2, 11.5)
	_player.add_to_group("player")
	_player.set_script(load("res://scripts/player_controller.gd"))

	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.5
	cap.height = 1.8
	cs.shape = cap
	_player.add_child(cs)

	# Sleek iridescent cyber runner avatar (using NodeForge Iridescent Holo Foil shader!)
	var body_mi := MeshInstance3D.new()
	var cm := CapsuleMesh.new()
	cm.radius = 0.48
	cm.height = 1.75
	body_mi.mesh = cm
	body_mi.material_override = _make_shader_mat("res://shaders/iridescent_armor_fx.gdshader")
	_player.add_child(body_mi)

	var visor := MeshInstance3D.new()
	var vm := BoxMesh.new()
	vm.size = Vector3(0.62, 0.22, 0.35)
	visor.mesh = vm
	visor.position = Vector3(0.0, 0.45, -0.34)
	visor.material_override = _make_mat(Color(0.3, 1.0, 1.0), 0.1, 0.1, Color(0.25, 0.98, 1.0), 4.0)
	_player.add_child(visor)

	var light := OmniLight3D.new()
	light.light_color = Color(0.25, 0.9, 1.0)
	light.light_energy = 2.2
	light.omni_range = 7.5
	light.position = Vector3(0, 0.8, 0)
	_player.add_child(light)

	add_child(_player)

	_camera = Camera3D.new()
	_camera.name = "SmartOrbitCamera"
	_camera.fov = 58.0
	_camera.position = Vector3(0.0, 10.5, 22.0)
	_camera.add_to_group("camera")
	_camera.set_script(load("res://scripts/smart_camera.gd"))
	add_child(_camera)
	_camera.current = true

func _spawn_drones() -> void:
	var drone_script := load("res://scripts/nav_drone_ai.gd")
	var drone_positions := [
		Vector3(-12.5, 1.1, -11.5),
		Vector3( 12.5, 1.1, -11.5),
		Vector3(  0.0, 1.1, -15.0),
	]
	var shell_mat := _make_mat(Color(0.15, 0.12, 0.20), 0.75, 0.22)
	var eye_mat := _make_mat(Color(1.0, 0.18, 0.32), 0.1, 0.1, Color(1.0, 0.18, 0.35), 4.5)

	for i in drone_positions.size():
		var drone := CharacterBody3D.new()
		drone.name = "NavDrone_%d" % (i + 1)
		drone.position = drone_positions[i]
		drone.set_script(drone_script)
		drone.set("move_speed", 4.2 + float(i) * 0.55)

		var cs := CollisionShape3D.new()
		var sp := SphereShape3D.new()
		sp.radius = 0.65
		cs.shape = sp
		drone.add_child(cs)

		var hull := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.65
		sm.height = 1.15
		hull.mesh = sm
		hull.material_override = shell_mat
		drone.add_child(hull)

		var eye := MeshInstance3D.new()
		var em := BoxMesh.new()
		em.size = Vector3(0.72, 0.22, 0.28)
		eye.mesh = em
		eye.position = Vector3(0.0, 0.10, 0.56)
		eye.material_override = eye_mat
		drone.add_child(eye)

		var ring := MeshInstance3D.new()
		var rm := TorusMesh.new()
		rm.inner_radius = 0.72
		rm.outer_radius = 0.90
		ring.mesh = rm
		ring.material_override = eye_mat
		drone.add_child(ring)

		var dl := OmniLight3D.new()
		dl.light_color = Color(1.0, 0.22, 0.42)
		dl.light_energy = 2.0
		dl.omni_range = 6.5
		drone.add_child(dl)

		var agent := NavigationAgent3D.new()
		agent.name = "NavigationAgent3D"
		agent.path_desired_distance = 0.6
		agent.target_desired_distance = 1.2
		drone.add_child(agent)

		add_child(drone)

func _spawn_crystals() -> void:
	var crystal_script := load("res://scripts/energy_crystal.gd")
	var crystal_mat := _make_shader_mat("res://shaders/energy_crystal_fx.gdshader")
	var spots := [
		Vector3(-12.0, 1.3,  8.0),
		Vector3( 12.0, 1.3,  8.0),
		Vector3(-12.0, 1.3, -2.5),
		Vector3( 12.0, 1.3, -2.5),
		Vector3( -3.5, 1.3, -4.5),
		Vector3(  3.5, 1.3, -4.5),
		Vector3(  0.0, 1.3,  6.5),
		Vector3(  0.0, 1.3, -13.0),
	]
	_total_crystals = spots.size()
	for i in spots.size():
		var c := Node3D.new()
		c.name = "EnergyCrystal_%d" % (i + 1)
		c.position = spots[i]
		c.set_script(crystal_script)
		c.set("spin_speed", 2.0 + float(i % 3) * 0.55)

		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.82, 0.82, 0.82)
		mi.mesh = bm
		mi.rotation_degrees = Vector3(35.0, 45.0, 35.0)
		mi.material_override = crystal_mat
		c.add_child(mi)
		add_child(c)

func _make_hud_pill(border_col: Color) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.07, 0.12, 0.78)
	sb.border_color = border_col
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(8)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	p.add_theme_stylebox_override("panel", sb)
	return p

func _build_hud() -> void:
	var cl := CanvasLayer.new()
	add_child(cl)

	var root_ui := Control.new()
	root_ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cl.add_child(root_ui)

	# Top-left status glass card
	var top_left := _make_hud_pill(Color(0.24, 0.85, 1.0, 0.65))
	top_left.set_anchors_preset(Control.PRESET_TOP_LEFT)
	top_left.position = Vector2(20, 18)
	root_ui.add_child(top_left)

	var tl_vb := VBoxContainer.new()
	tl_vb.add_theme_constant_override("separation", 3)
	top_left.add_child(tl_vb)

	var title := Label.new()
	title.text = "NODEFORGE v4.0  //  LOGIC + SHADERS + GPU PARTICLES + NAVMESH"
	title.add_theme_font_size_override("font_size", 18)
	title.add_theme_color_override("font_color", Color(0.36, 0.95, 1.0))
	tl_vb.add_child(title)

	_hud_score = Label.new()
	_hud_score.text = "CRYSTALS: 0 / %d   •   3 NAVMESH DRONES   •   5 SHADERS + 3 GPU VFX" % _total_crystals
	_hud_score.add_theme_font_size_override("font_size", 15)
	_hud_score.add_theme_color_override("font_color", Color(1.0, 0.88, 0.36))
	tl_vb.add_child(_hud_score)

	# Top-right FPS pill (resolution-independent anchor!)
	var fps_pill := _make_hud_pill(Color(0.35, 0.95, 0.58, 0.60))
	fps_pill.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	fps_pill.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	fps_pill.offset_right = -20
	fps_pill.offset_top = 18
	root_ui.add_child(fps_pill)

	_hud_fps = Label.new()
	_hud_fps.text = "FPS 60"
	_hud_fps.add_theme_font_size_override("font_size", 16)
	_hud_fps.add_theme_color_override("font_color", Color(0.55, 1.0, 0.68))
	fps_pill.add_child(_hud_fps)

	# Subtle top-center notification banner (clear of the central Forcefield Orb!)
	_hud_banner = Label.new()
	_hud_banner.text = ""
	_hud_banner.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_hud_banner.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_hud_banner.offset_top = 86
	_hud_banner.add_theme_font_size_override("font_size", 20)
	_hud_banner.add_theme_color_override("font_color", Color(1.0, 0.92, 0.38))
	root_ui.add_child(_hud_banner)

	# Bottom-left controls pill (resolution-independent anchor!)
	var hint_pill := _make_hud_pill(Color(0.45, 0.55, 0.78, 0.45))
	hint_pill.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	hint_pill.grow_vertical = Control.GROW_DIRECTION_BEGIN
	hint_pill.offset_left = 20
	hint_pill.offset_bottom = -18
	root_ui.add_child(hint_pill)

	var hint := Label.new()
	hint.text = "WASD: Move  •  Shift: Sprint  •  Space: Jump  •  Hold RMB + Drag: Orbit Camera  •  Wheel: Zoom  •  Pickups trigger Camera Shake"
	hint.add_theme_font_size_override("font_size", 14)
	hint.add_theme_color_override("font_color", Color(0.86, 0.92, 0.98))
	hint_pill.add_child(hint)

func on_crystal_collected(amount: Variant = 1) -> void:
	_crystals_collected += int(amount)
	get_tree().call_group("camera", "trigger_shake", 0.45)
	_hud_score.text = "CRYSTALS: %d / %d   |   3 NAVMESH DRONES ACTIVE (nav_drone_ai.nfg.json)" % [_crystals_collected, _total_crystals]
	if _crystals_collected >= _total_crystals:
		_hud_banner.text = "ALL ENERGY CRYSTALS COLLECTED!"
		_banner_timer = 999.0

func _process(delta: float) -> void:
	if _hud_fps:
		var inst_fps := 1.0 / maxf(delta, 0.001)
		_smooth_fps = lerpf(_smooth_fps, clampf(inst_fps, 1.0, 240.0), 0.15)
		var engine_fps: float = Engine.get_frames_per_second()
		var show_fps: int = int(engine_fps) if engine_fps >= 10.0 else int(round(_smooth_fps))
		_hud_fps.text = "FPS %d" % show_fps
	if _banner_timer > 0.0:
		_banner_timer -= delta
		if _banner_timer <= 0.0 and _hud_banner:
			_hud_banner.text = ""

@tool
extends RefCounted
## 1-Click Godot Scene & Project Quick-Setup Tools for NodeForge v4.0.
## Eliminates the repetitive 15-minute boilerplate in every new Godot 4 project!

const Compat = preload("res://addons/nodeforge/core/compat.gd")

static func add_cinematic_sky_and_sun(plugin: EditorPlugin, override_root: Node = null) -> Dictionary:
	var root := override_root if override_root != null else _get_edited_root(plugin)
	if root == null:
		return {"ok": false, "message": "Open a 3D scene first!"}

	var we := WorldEnvironment.new()
	we.name = "NodeForgeSky"
	var env := Environment.new()
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color(0.06, 0.12, 0.28)
	sm.sky_horizon_color = Color(0.56, 0.34, 0.42)
	sm.ground_bottom_color = Color(0.04, 0.05, 0.09)
	sm.ground_horizon_color = Color(0.20, 0.16, 0.26)
	sky.sky_material = sm
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.60
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.glow_enabled = true
	env.glow_intensity = 0.72
	env.glow_bloom = 0.24
	env.glow_hdr_threshold = 0.98
	env.ssao_enabled = true
	we.environment = env
	root.add_child(we)
	we.owner = root

	var sun := DirectionalLight3D.new()
	sun.name = "NodeForgeSun"
	sun.light_color = Color(1.0, 0.88, 0.72)
	sun.light_energy = 2.2
	sun.shadow_enabled = true
	sun.rotation_degrees = Vector3(-36.0, 40.0, 0.0)
	root.add_child(sun)
	sun.owner = root
	return {"ok": true, "message": "Added Cinematic Sky + ACES Bloom + Sun!"}

static func setup_standard_input_map() -> Dictionary:
	var actions := {
		"move_left":    [KEY_A, KEY_LEFT],
		"move_right":   [KEY_D, KEY_RIGHT],
		"move_forward": [KEY_W, KEY_UP],
		"move_back":    [KEY_S, KEY_DOWN],
		"jump":         [KEY_SPACE],
		"sprint":       [KEY_SHIFT],
		"interact":     [KEY_E],
		"dash":         [KEY_Q],
	}
	var added: Array[String] = []
	for act_name in actions:
		var setting_key := "input/%s" % act_name
		if not ProjectSettings.has_setting(setting_key):
			var evs: Array = []
			for kc in actions[act_name]:
				var ev := InputEventKey.new()
				ev.physical_keycode = kc
				evs.append(ev)
			ProjectSettings.set_setting(setting_key, {"deadzone": 0.2, "events": evs})
			added.append(setting_key)
	if not ProjectSettings.has_setting("input/fire"):
		var mb := InputEventMouseButton.new()
		mb.button_index = MOUSE_BUTTON_LEFT
		ProjectSettings.set_setting("input/fire", {"deadzone": 0.2, "events": [mb]})
		added.append("input/fire")
	if not added.is_empty():
		var error := ProjectSettings.save()
		if error != OK:
			for setting in added:
				ProjectSettings.set_setting(setting, null)
			return {"ok": false, "message": "Cannot save InputMap · " + error_string(error)}
	return {"ok": true, "message": "InputMap ready (+%d actions saved to project.godot)!" % added.size()}

static func drop_proto_navmesh_floor(plugin: EditorPlugin, override_root: Node = null) -> Dictionary:
	var root := override_root if override_root != null else _get_edited_root(plugin)
	if root == null:
		return {"ok": false, "message": "Open a 3D scene first!"}
	var nav := NavigationRegion3D.new()
	nav.name = "ProtoNavArena"
	root.add_child(nav)
	nav.owner = root

	var mi := MeshInstance3D.new()
	mi.name = "ProtoFloor"
	var bm := BoxMesh.new()
	bm.size = Vector3(32.0, 1.0, 32.0)
	mi.mesh = bm
	mi.position = Vector3(0.0, -0.5, 0.0)
	if FileAccess.file_exists("res://shaders/cyber_floor_fx.gdshader"):
		var sm := ShaderMaterial.new()
		sm.shader = load("res://shaders/cyber_floor_fx.gdshader") as Shader
		mi.material_override = sm
	nav.add_child(mi)
	mi.owner = root

	var sb := StaticBody3D.new()
	sb.name = "FloorCollider"
	mi.add_child(sb)
	sb.owner = root
	var cs := CollisionShape3D.new()
	cs.name = "FloorShape"
	var bs := BoxShape3D.new()
	bs.size = Vector3(32.0, 1.0, 32.0)
	cs.shape = bs
	sb.add_child(cs)
	cs.owner = root

	var nm := NavigationMesh.new()
	nm.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	nav.navigation_mesh = nm
	nav.bake_navigation_mesh(false)
	return {"ok": true, "message": "Added 32x32m Proto Floor + Baked NavMesh!"}

static func drop_player_and_camera_rig(plugin: EditorPlugin, override_root: Node = null) -> Dictionary:
	var root := override_root if override_root != null else _get_edited_root(plugin)
	if root == null:
		return {"ok": false, "message": "Open a 3D scene first!"}
	var plr := CharacterBody3D.new()
	plr.name = "Player"
	plr.position = Vector3(0.0, 1.2, 0.0)
	plr.add_to_group("player", true)
	root.add_child(plr)
	plr.owner = root

	var cs := CollisionShape3D.new()
	cs.name = "Collider"
	var cap := CapsuleShape3D.new()
	cap.radius = 0.48; cap.height = 1.8
	cs.shape = cap
	plr.add_child(cs)
	cs.owner = root

	var mi := MeshInstance3D.new()
	mi.name = "AvatarMesh"
	var cm := CapsuleMesh.new()
	cm.radius = 0.46; cm.height = 1.75
	mi.mesh = cm
	plr.add_child(mi)
	mi.owner = root

	var cam := Camera3D.new()
	cam.name = "SmartCamera"
	cam.position = Vector3(0.0, 6.0, 10.0)
	cam.add_to_group("camera", true)
	root.add_child(cam)
	cam.owner = root
	Compat.inspect_object(plugin, plr)
	return {"ok": true, "message": "Added Player (group 'player') + SmartCamera (group 'camera')!"}

static func drop_shader_showcase_gallery(plugin: EditorPlugin, override_root: Node = null) -> Dictionary:
	var root := override_root if override_root != null else _get_edited_root(plugin)
	if root == null:
		return {"ok": false, "message": "Open a 3D scene first!"}
	var ShaderTemplates = preload("res://addons/nodeforge/shader/shader_templates.gd")
	var ShaderCompiler = preload("res://addons/nodeforge/shader/shader_compiler.gd")

	var gal := Node3D.new()
	gal.name = "NodeForgeShaderShowcase"
	root.add_child(gal)
	gal.owner = root

	var items := [
		["refract_crystal", "Prism Glass\n(Screen Refract)"],
		["magic_potion", "Magic Potion\n(Fill + Wobble)"],
		["anime_cel_toon", "Anime Cel Toon\n(Custom light())"],
		["cosmic_nebula", "Cosmic Nebula\n(Domain FBM)"],
		["ancient_rune_stone", "Ancient Rune Stone\n(3D Bump Relief)"],
		["molten_magma", "Molten Magma\n(3D Bump Lava)"],
		["sonar_pulse_barrier", "Sonar Pulse\n(3D Wave + Hex)"],
		["depth_ocean_foam", "Caustic Ocean\n(Depth Foam)"],
		["iridescent_armor", "Iridescent Armor\n(Holo Foil)"],
		["hex_forcefield", "Hex Forcefield\n(Shield Lattice)"],
	]

	var sc := ShaderCompiler.new()
	var ped_mat := StandardMaterial3D.new()
	ped_mat.albedo_color = Color(0.08, 0.10, 0.14)
	ped_mat.metallic = 0.72
	ped_mat.roughness = 0.24
	var core_mat := StandardMaterial3D.new()
	core_mat.albedo_color = Color(0.14, 0.16, 0.24)
	core_mat.metallic = 0.92
	core_mat.roughness = 0.14

	for i in items.size():
		var tid: String = items[i][0]
		var caption: String = items[i][1]
		var col := i % 5
		var row := i / 5
		var base_pos := Vector3((col - 2.0) * 3.1, 0.0, (row - 0.5) * 3.6)

		var ped := MeshInstance3D.new()
		ped.name = "Pedestal_%s" % tid
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.85; cyl.bottom_radius = 1.0; cyl.height = 0.42
		ped.mesh = cyl
		ped.position = base_pos + Vector3(0.0, 0.21, 0.0)
		ped.material_override = ped_mat
		gal.add_child(ped)
		ped.owner = root

		var sm_model = ShaderTemplates.create_from_template(tid, tid + "_show")
		var res := sc.compile(sm_model, -1)
		var sh := Shader.new()
		sh.code = str(res.get("code", ""))
		var mat := ShaderMaterial.new()
		mat.shader = sh

		var ball := MeshInstance3D.new()
		ball.name = "ShaderBall_%s" % tid
		var sp := SphereMesh.new()
		sp.radius = 0.76; sp.height = 1.52; sp.radial_segments = 48; sp.rings = 24
		ball.mesh = sp
		ball.position = base_pos + Vector3(0.0, 1.38, 0.0)
		ball.rotation_degrees = Vector3(0.0, 180.0, 0.0)
		ball.material_override = mat
		gal.add_child(ball)
		ball.owner = root

		# Inner chrome reference core inside transparent/refractive balls so refraction & depth pop!
		if tid in ["refract_crystal", "sonar_pulse_barrier", "depth_ocean_foam", "hex_forcefield"]:
			var core := MeshInstance3D.new()
			core.name = "Core_%s" % tid
			var cs := SphereMesh.new()
			cs.radius = 0.36; cs.height = 0.72
			core.mesh = cs
			core.material_override = core_mat
			ball.add_child(core)
			core.owner = root

		var lbl := Label3D.new()
		lbl.name = "Label_%s" % tid
		lbl.text = caption
		lbl.font_size = 38
		lbl.pixel_size = 0.005
		lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lbl.modulate = Color(0.86, 0.94, 1.0)
		lbl.position = base_pos + Vector3(0.0, 2.48, 0.0)
		gal.add_child(lbl)
		lbl.owner = root

	Compat.inspect_object(plugin, gal)
	return {"ok": true, "message": "Dropped 3D Shader Showcase Gallery (10 live materials)!"}

static func _get_edited_root(plugin: EditorPlugin) -> Node:
	if plugin == null:
		return null
	var ei = plugin.get_editor_interface()
	if ei and ei.has_method("get_edited_scene_root"):
		return ei.get_edited_scene_root()
	return null

@tool
extends RefCounted
## 1-Click Godot Scene & Project Quick-Setup Tools for NodeForge v4.0.
## Eliminates the repetitive 15-minute boilerplate in every new Godot 4 project!

const Compat = preload("res://addons/nodeforge/core/compat.gd")

static func add_cinematic_sky_and_sun(plugin: EditorPlugin) -> Dictionary:
	var root := _get_edited_root(plugin)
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
	}
	var added := 0
	for act_name in actions:
		var setting_key := "input/%s" % act_name
		if not ProjectSettings.has_setting(setting_key):
			var evs: Array = []
			for kc in actions[act_name]:
				var ev := InputEventKey.new()
				ev.physical_keycode = kc
				evs.append(ev)
			ProjectSettings.set_setting(setting_key, {"deadzone": 0.2, "events": evs})
			added += 1
	if not ProjectSettings.has_setting("input/fire"):
		var mb := InputEventMouseButton.new()
		mb.button_index = MOUSE_BUTTON_LEFT
		ProjectSettings.set_setting("input/fire", {"deadzone": 0.2, "events": [mb]})
		added += 1
	ProjectSettings.save()
	return {"ok": true, "message": "InputMap ready (+%d actions saved to project.godot)!" % added}

static func drop_proto_navmesh_floor(plugin: EditorPlugin) -> Dictionary:
	var root := _get_edited_root(plugin)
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

static func drop_player_and_camera_rig(plugin: EditorPlugin) -> Dictionary:
	var root := _get_edited_root(plugin)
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

static func _get_edited_root(plugin: EditorPlugin) -> Node:
	if plugin == null:
		return null
	var ei = plugin.get_editor_interface()
	if ei and ei.has_method("get_edited_scene_root"):
		return ei.get_edited_scene_root()
	return null

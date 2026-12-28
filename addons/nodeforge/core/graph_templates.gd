@tool
extends RefCounted
## Starter Templates for NodeForge v2.0 — 1-click working game systems in clean, readable graphs!

const T = preload("res://addons/nodeforge/core/graph_types.gd")
const GraphModel = preload("res://addons/nodeforge/core/graph_model.gd")

static func list_templates() -> Array:
	return [
		{
			"id": "camera_orbit_3rd",
			"title": "Camera: 3rd-Person Orbit + Shake",
			"base_class": "Camera3D",
			"default_name": "smart_camera",
			"desc": "GTA / Souls-style 3rd-person orbit camera (hold RMB + scroll zoom) with smooth follow and screen shake on hits/jumps. Just 4 blocks!",
		},
		{
			"id": "camera_topdown",
			"title": "Camera: Top-Down / Isometric Smooth",
			"base_class": "Camera3D",
			"default_name": "topdown_camera",
			"desc": "Smooth fixed-angle camera following the player from above (editable X/Y/Z offset right on the block) + screen shake event.",
		},
		{
			"id": "camera_fps",
			"title": "Camera: First-Person Look (FPS)",
			"base_class": "Camera3D",
			"default_name": "fps_camera",
			"desc": "First-person mouse-look camera that pitches smoothly and rotates the parent player body.",
		},
		{
			"id": "player_simple",
			"title": "3D Player: WASD + Sprint + Jump (2 Blocks!)",
			"base_class": "CharacterBody3D",
			"default_name": "simple_player",
			"desc": "Camera-relative 3D character controller with walk, sprint, jump, gravity, and auto-turn — literally 2 connected blocks.",
		},
		{
			"id": "enemy_nav_chase",
			"title": "Enemy AI: NavMesh Chaser",
			"base_class": "CharacterBody3D",
			"default_name": "enemy_chaser",
			"desc": "Navigates around walls via Godot NavMesh to chase the player, with an 'In Range' branch ready for attacks.",
		},
		{
			"id": "pickup_crystal",
			"title": "Collectible Loot / Coin (Spin + Shake)",
			"base_class": "Node3D",
			"default_name": "loot_pickup",
			"desc": "Spins & floats smoothly, detects when the player walks near, adds score, triggers camera shake, and destroys itself.",
		},
		{
			"id": "hitscan_shooter",
			"title": "Interact / Raycast Gun (Aim + Shake)",
			"base_class": "Node3D",
			"default_name": "raycast_shooter",
			"desc": "Press Left Mouse / Fire to shoot a 3D raycast from the center of the camera with cooldown, hit detection, and screen shake.",
		},
		{
			"id": "health_system",
			"title": "Health & Death System (HP + Delay)",
			"base_class": "Node3D",
			"default_name": "health_component",
			"desc": "Tracks Max HP, triggers screen shake when hurt, and waits 1.2s before destroying the object when HP hits 0.",
		},
		{
			"id": "player_2d_topdown",
			"title": "2D Player: Top-Down WASD + Sprint (2 Blocks!)",
			"base_class": "CharacterBody2D",
			"default_name": "player_2d",
			"desc": "Instant 2D top-down character controller (WASD + Arrows + Shift Sprint) — works in any 2D scene with zero setup!",
		},
		{
			"id": "juicy_loot_vfx",
			"title": "Juicy Collectible: VFX Burst + Scale Punch + Shake",
			"base_class": "Node3D",
			"default_name": "juicy_loot",
			"desc": "Full game-feel loot pickup: floats, pops a Particle VFX Studio burst, triggers camera shake, and cleans itself up!",
		},
		{
			"id": "camera_sprint_fov",
			"title": "Camera: 3rd-Person Orbit + Sprint FOV Kick",
			"base_class": "Camera3D",
			"default_name": "action_camera",
			"desc": "3rd-person orbit camera that dynamically widens FOV when holding Shift/Sprint for high-speed action feel!",
		},
		{
			"id": "trigger_damage_zone",
			"title": "Trigger Zone: Trap / Lava Damage Area (Area3D)",
			"base_class": "Area3D",
			"default_name": "damage_zone",
			"desc": "Fires automatically when the Player enters an Area3D: deals damage via Call Method, applies knockback & pops VFX!",
		},
		{
			"id": "explosive_barrel",
			"title": "AoE Explosive Barrel (Blast + Knockback + Slow-Mo)",
			"base_class": "Node3D",
			"default_name": "explosive_barrel",
			"desc": "Explodes on custom event: Overlap Sphere damages & launches nearby bodies, pops VFX, triggers slow-mo & shake!",
		},
		{
			"id": "pause_save_hud",
			"title": "UI Button: Save High Score & Update HUD Label",
			"base_class": "Button",
			"default_name": "save_score_btn",
			"desc": "When UI Button Clicked: rolls bonus points, saves high score to disk (ConfigFile), joins text & updates a HUD Label!",
		},
		{
			"id": "platformer_2d_coyote",
			"title": "2D Platformer: Side-Scroller + Coyote Jump (2 Blocks!)",
			"base_class": "CharacterBody2D",
			"default_name": "platformer_hero",
			"desc": "Responsive 2D platformer controller with A/D run, gravity, and forgiving coyote-time jump in 2 connected blocks!",
		},
		{
			"id": "door_flipflop_tween",
			"title": "Interactive Door: Toggle the Nearest Sliding Door",
			"base_class": "Node3D",
			"default_name": "sliding_door",
			"desc": "Press Interact (E) near a player-group node to open or close the closest doorway. Set the radius and opening offset per door.",
		},
		{
			"id": "ai_state_machine",
			"title": "Enemy AI: Full State Machine (Idle / Chase / Attack)",
			"base_class": "CharacterBody3D",
			"default_name": "boss_fsm",
			"desc": "Clean visual State Machine using Switch on Text (idle / chase / attack) + NavMesh Chase + Smooth Look!",
		},
		{
			"id": "fps_cursor_raycast",
			"title": "FPS Rig: Lock Mouse + Loop Enemies + 3D Sound",
			"base_class": "Node3D",
			"default_name": "fps_manager",
			"desc": "Locks FPS cursor on Start, and on Fire iterates all nodes in group 'enemies' with For Each + spatial 3D sound!",
		},
		{
			"id": "resource_weapon_data",
			"title": "★ Data Resource: WeaponData (class_name + .tres!)",
			"base_class": "Resource",
			"default_name": "weapon_data",
			"desc": "Creates a global 'class_name WeaponData extends Resource' container (damage, fire_rate, PackedScene, AudioStream, Texture2D) -> click '+ Create .tres' to mint weapons!",
		},
		{
			"id": "resource_equip_user",
			"title": "★ Gameplay: Equip Resource (.tres) & Spawn PackedScene",
			"base_class": "Node3D",
			"default_name": "weapon_holder",
			"desc": "Exports a Weapon Resource & PackedScene prefab in Inspector: reads damage from the .tres asset and spawns projectiles on Fire!",
		},
		{
			"id": "subgraph_damage_calc",
			"title": "★ SubGraph / Function: Crit Damage Calculator (Reusable!)",
			"base_class": "Node3D",
			"default_name": "sub_damage",
			"desc": "Defines a typed reusable function calc_damage(base, armor, crit) -> float with Return, callable locally or from any other graph via SubGraph!",
		},
		{
			"id": "ai_stealth_guard",
			"title": "★ AI: Stealth Guard (6-State FSM + Vision Cone + Investigate)",
			"base_class": "CharacterBody3D",
			"default_name": "stealth_guard_ai",
			"desc": "AAA Stealth Guard FSM: Wanders on NavMesh -> Vision Cone + Wall Raycast -> Chases -> Investigates Last Seen Pos -> Attacks with interrupt-safe State Timer!",
		},
		{
			"id": "ai_ranged_archer",
			"title": "★ AI: Tactical Ranged / Boss FSM (Strafe + Weighted Attacks)",
			"base_class": "CharacterBody3D",
			"default_name": "ranged_tactician_ai",
			"desc": "Kiting archer/mage FSM: Keeps 9m ideal distance while strafing, faces target smoothly, and picks from Weighted Random Attacks!",
		},
		{
			"id": "blank",
			"title": "Blank Graph (Start From Scratch)",
			"base_class": "Node3D",
			"default_name": "my_behavior",
			"desc": "Clean empty canvas with When Game Starts and Every Frame ready for your own logic.",
		},
	]

static func create_from_template(template_id: String, name_str: String, custom_base_class: String = "") -> RefCounted:
	var snake := T.sanitize_ident(name_str.to_snake_case(), "my_behavior")
	var src_path := "res://graphs/%s.nfg.json" % snake
	var out_path := "res://scripts/%s.gd" % snake

	var g = load("res://addons/nodeforge/core/graph_model.gd").new()
	g.graph_name = T.to_pascal_case(name_str)
	g.target_language = "gdscript"
	g.source_path = src_path
	g.output_path = out_path

	match template_id:
		"camera_orbit_3rd":
			g.base_class = custom_base_class if not custom_base_class.is_empty() else "Camera3D"
			g.add_variable("distance", T.FLOAT, 10.5, true)
			g.add_variable("height", T.FLOAT, 2.0, true)
			g.add_variable("smoothness", T.FLOAT, 9.0, true)
			var n_proc: Dictionary = g.add_node("event/process", Vector2(70, 120))
			var n_vdist: Dictionary = g.add_node("var/get", Vector2(70, 240), {"var_name": "distance"})
			var n_vhgt: Dictionary = g.add_node("var/get", Vector2(70, 360), {"var_name": "height"})
			var n_vsmooth: Dictionary = g.add_node("var/get", Vector2(70, 480), {"var_name": "smoothness"})
			var n_orbit: Dictionary = g.add_node("cam/third_person_orbit", Vector2(390, 120), {
				"target_group": "player", "rmb_only": true, "avoid_walls": true, "min_pitch": -65.0, "max_pitch": -10.0,
			}, {"sensitivity": 0.004})
			g.add_connection(int(n_proc.id), "out", int(n_orbit.id), "in", true)
			g.add_connection(int(n_proc.id), "delta", int(n_orbit.id), "delta", false)
			g.add_connection(int(n_vdist.id), "value", int(n_orbit.id), "distance", false)
			g.add_connection(int(n_vhgt.id), "value", int(n_orbit.id), "height", false)
			g.add_connection(int(n_vsmooth.id), "value", int(n_orbit.id), "smoothness", false)

			var n_fn: Dictionary = g.add_node("event/function", Vector2(70, 665), {"func_name": "trigger_shake"})
			var n_shk: Dictionary = g.add_node("cam/screen_shake", Vector2(390, 665), {}, {"strength": 0.45, "decay": 3.5})
			g.add_connection(int(n_fn.id), "out", int(n_shk.id), "in", true)
			g.add_connection(int(n_fn.id), "arg", int(n_shk.id), "strength", false)

			g.add_group("3rd-Person Orbit & Smooth Follow (Hold RMB + Scroll)", Vector2(40, 72), Vector2(730, 520), Color(0.20, 0.30, 0.62, 0.42))
			g.add_group("Juicy Screen Shake (Called on Pickup / Hit)", Vector2(40, 615), Vector2(730, 215), Color(0.55, 0.22, 0.45, 0.42))

		"camera_topdown":
			g.base_class = custom_base_class if not custom_base_class.is_empty() else "Camera3D"
			var n_proc: Dictionary = g.add_node("event/process", Vector2(60, 90))
			var n_fol: Dictionary = g.add_node("cam/smooth_follow", Vector2(360, 90), {"target_group": "player"}, {
				"offset": [0.0, 9.5, 11.5], "smoothness": 7.0, "look_height": 1.2,
			})
			g.add_connection(int(n_proc.id), "out", int(n_fol.id), "in", true)
			g.add_connection(int(n_proc.id), "delta", int(n_fol.id), "delta", false)

			var n_fn: Dictionary = g.add_node("event/function", Vector2(60, 380), {"func_name": "trigger_shake"})
			var n_shk: Dictionary = g.add_node("cam/screen_shake", Vector2(360, 380), {}, {"strength": 0.4, "decay": 3.5})
			g.add_connection(int(n_fn.id), "out", int(n_shk.id), "in", true)
			g.add_connection(int(n_fn.id), "arg", int(n_shk.id), "strength", false)

			g.add_group("Top-Down / Isometric Follow Camera", Vector2(30, 40), Vector2(690, 290), Color(0.20, 0.32, 0.62, 0.42))
			g.add_group("Screen Shake Event", Vector2(30, 345), Vector2(690, 195), Color(0.55, 0.22, 0.45, 0.42))

		"camera_fps":
			g.base_class = custom_base_class if not custom_base_class.is_empty() else "Camera3D"
			var n_ready: Dictionary = g.add_node("event/ready", Vector2(60, 90))
			var n_fps: Dictionary = g.add_node("cam/first_person_look", Vector2(350, 90), {"rmb_only": true}, {"sensitivity": 0.003, "max_pitch": 82.0})
			g.add_connection(int(n_ready.id), "out", int(n_fps.id), "in", true)
			g.add_group("First-Person Mouse Look (Attach to Camera3D inside Player)", Vector2(30, 40), Vector2(650, 230), Color(0.22, 0.36, 0.66, 0.42))

		"player_simple":
			g.base_class = custom_base_class if not custom_base_class.is_empty() else "CharacterBody3D"
			var n_phys: Dictionary = g.add_node("event/physics_process", Vector2(60, 90))
			var n_wasd: Dictionary = g.add_node("move/wasd_character", Vector2(350, 90), {
				"camera_relative": true, "face_move_dir": true,
			}, {"speed": 8.0, "sprint_speed": 13.0, "jump_force": 8.5, "gravity": 22.0})
			g.add_connection(int(n_phys.id), "out", int(n_wasd.id), "in", true)
			g.add_connection(int(n_phys.id), "delta", int(n_wasd.id), "delta", false)
			g.add_group("Complete 3D Movement (WASD + Shift Sprint + Space Jump)", Vector2(30, 40), Vector2(670, 320), Color(0.14, 0.42, 0.68, 0.42))

		"enemy_nav_chase":
			g.base_class = custom_base_class if not custom_base_class.is_empty() else "CharacterBody3D"
			var n_phys: Dictionary = g.add_node("event/physics_process", Vector2(60, 90))
			var n_chase: Dictionary = g.add_node("ai/nav_chase", Vector2(330, 90), {
				"target_group": "player", "agent_path": "NavigationAgent3D",
			}, {"speed": 4.8, "stop_dist": 1.6})
			var n_if: Dictionary = g.add_node("flow/branch", Vector2(680, 90))
			var n_cd: Dictionary = g.add_node("flow/cooldown", Vector2(930, 90), {}, {"seconds": 1.2})
			var n_shk: Dictionary = g.add_node("scene/call_group", Vector2(1190, 90), {"group": "camera", "method": "trigger_shake"}, {"arg": 0.35})
			g.add_connection(int(n_phys.id), "out", int(n_chase.id), "in", true)
			g.add_connection(int(n_phys.id), "delta", int(n_chase.id), "delta", false)
			g.add_connection(int(n_chase.id), "out", int(n_if.id), "in", true)
			g.add_connection(int(n_chase.id), "in_range", int(n_if.id), "cond", false)
			g.add_connection(int(n_if.id), "true", int(n_cd.id), "in", true)
			g.add_connection(int(n_cd.id), "out", int(n_shk.id), "in", true)
			g.add_group("NavMesh Chase + Hit Feedback When In Range", Vector2(30, 40), Vector2(1440, 290), Color(0.12, 0.48, 0.56, 0.42))

		"pickup_crystal":
			g.base_class = custom_base_class if not custom_base_class.is_empty() else "Node3D"
			var n_proc: Dictionary = g.add_node("event/process", Vector2(60, 90))
			var n_bob: Dictionary = g.add_node("move/float_bob", Vector2(320, 90), {}, {"spin_speed": 2.4, "bob_height": 0.30, "bob_speed": 3.0})
			var n_pk: Dictionary = g.add_node("game/pickup_when_near", Vector2(640, 90), {"target_group": "player"}, {"radius": 1.8})
			var n_score: Dictionary = g.add_node("scene/call_group", Vector2(940, 60), {"group": "game_manager", "method": "on_crystal_collected"}, {"arg": 1})
			var n_shk: Dictionary = g.add_node("scene/call_group", Vector2(940, 230), {"group": "camera", "method": "trigger_shake"}, {"arg": 0.42})
			var n_seq: Dictionary = g.add_node("flow/sequence", Vector2(940, -100)) # Unused; chain cleanly instead!
			g.remove_node(int(n_seq.id))
			var n_del: Dictionary = g.add_node("scene/queue_free", Vector2(1240, 120))
			g.add_connection(int(n_proc.id), "out", int(n_bob.id), "in", true)
			g.add_connection(int(n_proc.id), "delta", int(n_bob.id), "delta", false)
			g.add_connection(int(n_bob.id), "out", int(n_pk.id), "in", true)
			g.add_connection(int(n_pk.id), "collected", int(n_score.id), "in", true)
			g.add_connection(int(n_score.id), "out", int(n_shk.id), "in", true)
			g.add_connection(int(n_shk.id), "out", int(n_del.id), "in", true)
			g.add_group("Floating Collectible -> Add Score -> Camera Shake -> Destroy", Vector2(30, 20), Vector2(1430, 370), Color(0.46, 0.26, 0.66, 0.42))

		"hitscan_shooter":
			g.base_class = custom_base_class if not custom_base_class.is_empty() else "Node3D"
			var n_key: Dictionary = g.add_node("event/on_key_pressed", Vector2(60, 90), {"action": "fire"})
			var n_cd: Dictionary = g.add_node("flow/cooldown", Vector2(320, 90), {}, {"seconds": 0.18})
			var n_ray: Dictionary = g.add_node("phys/raycast_camera", Vector2(580, 90), {}, {"distance": 65.0})
			var n_shk: Dictionary = g.add_node("scene/call_group", Vector2(920, 60), {"group": "camera", "method": "trigger_shake"}, {"arg": 0.28})
			var n_prt: Dictionary = g.add_node("util/print", Vector2(1220, 60))
			g.add_connection(int(n_key.id), "out", int(n_cd.id), "in", true)
			g.add_connection(int(n_cd.id), "out", int(n_ray.id), "in", true)
			g.add_connection(int(n_ray.id), "hit", int(n_shk.id), "in", true)
			g.add_connection(int(n_shk.id), "out", int(n_prt.id), "in", true)
			g.add_connection(int(n_ray.id), "hit_pos", int(n_prt.id), "text", false)
			g.add_group("Hitscan Raycast Gun / Camera Interact (LMB)", Vector2(30, 25), Vector2(1460, 280), Color(0.58, 0.26, 0.34, 0.42))

		"health_system":
			g.base_class = custom_base_class if not custom_base_class.is_empty() else "Node3D"
			var n_evt: Dictionary = g.add_node("event/function", Vector2(60, 100), {"func_name": "take_damage"})
			var n_hp: Dictionary = g.add_node("game/health_damage", Vector2(340, 100), {}, {"damage": 25.0, "max_hp": 100.0})
			var n_shk: Dictionary = g.add_node("scene/call_group", Vector2(680, 60), {"group": "camera", "method": "trigger_shake"}, {"arg": 0.35})
			var n_wait: Dictionary = g.add_node("flow/wait", Vector2(680, 230), {}, {"seconds": 1.2})
			var n_die: Dictionary = g.add_node("scene/queue_free", Vector2(960, 230))
			g.add_connection(int(n_evt.id), "out", int(n_hp.id), "in", true)
			g.add_connection(int(n_evt.id), "arg", int(n_hp.id), "damage", false)
			g.add_connection(int(n_hp.id), "hurt", int(n_shk.id), "in", true)
			g.add_connection(int(n_hp.id), "died", int(n_wait.id), "in", true)
			g.add_connection(int(n_wait.id), "out", int(n_die.id), "in", true)
			g.add_group("Health & Death Flow (Trigger via Call Group 'take_damage')", Vector2(30, 68), Vector2(1180, 355), Color(0.62, 0.20, 0.28, 0.42))

		"player_2d_topdown":
			g.base_class = custom_base_class if not custom_base_class.is_empty() else "CharacterBody2D"
			var n_p2: Dictionary = g.add_node("event/physics_process", Vector2(70, 120))
			var n_w2: Dictionary = g.add_node("move/topdown_2d_wasd", Vector2(380, 120), {"rotate_to_move": true}, {"speed": 280.0, "sprint_speed": 440.0})
			g.add_connection(int(n_p2.id), "out", int(n_w2.id), "in", true)
			g.add_connection(int(n_p2.id), "delta", int(n_w2.id), "delta", false)
			g.add_group("2D Top-Down Character (WASD + Shift Sprint)", Vector2(40, 68), Vector2(690, 295), Color(0.14, 0.48, 0.62, 0.42))

		"juicy_loot_vfx":
			g.base_class = custom_base_class if not custom_base_class.is_empty() else "Node3D"
			var n_pr: Dictionary = g.add_node("event/process", Vector2(60, 120))
			var n_bb: Dictionary = g.add_node("move/float_bob", Vector2(330, 120), {}, {"spin_speed": 2.4, "bob_height": 0.28, "bob_speed": 3.0})
			var n_pk: Dictionary = g.add_node("game/pickup_when_near", Vector2(650, 120), {"target_group": "player"}, {"radius": 1.8})
			var n_vf: Dictionary = g.add_node("fx/spawn_vfx", Vector2(960, 100), {"vfx_path": "res://vfx/loot_pop_vfx.tscn", "use_self_pos": true})
			var n_sk: Dictionary = g.add_node("scene/call_group", Vector2(1280, 100), {"group": "camera", "method": "trigger_shake"}, {"arg": 0.42})
			var n_qf: Dictionary = g.add_node("scene/queue_free", Vector2(1590, 100))
			g.add_connection(int(n_pr.id), "out", int(n_bb.id), "in", true)
			g.add_connection(int(n_pr.id), "delta", int(n_bb.id), "delta", false)
			g.add_connection(int(n_bb.id), "out", int(n_pk.id), "in", true)
			g.add_connection(int(n_pk.id), "collected", int(n_vf.id), "in", true)
			g.add_connection(int(n_vf.id), "out", int(n_sk.id), "in", true)
			g.add_connection(int(n_sk.id), "out", int(n_qf.id), "in", true)
			g.add_group("Logic + Particle VFX Bridge: Collectible Pop + Camera Shake", Vector2(30, 68), Vector2(1760, 315), Color(0.52, 0.24, 0.68, 0.42))

		"camera_sprint_fov":
			g.base_class = custom_base_class if not custom_base_class.is_empty() else "Camera3D"
			var n_pr: Dictionary = g.add_node("event/process", Vector2(60, 120))
			var n_or: Dictionary = g.add_node("cam/third_person_orbit", Vector2(360, 110), {
				"target_group": "player", "rmb_only": true, "avoid_walls": true, "min_pitch": -65.0, "max_pitch": -10.0,
			}, {"distance": 10.5, "height": 2.0, "smoothness": 9.0, "sensitivity": 0.004})
			var n_sp: Dictionary = g.add_node("input/is_action_pressed", Vector2(360, 470), {"action": "sprint"})
			var n_sl: Dictionary = g.add_node("logic/select", Vector2(690, 440), {}, {"on_true": 74.0, "on_false": 58.0})
			var n_fv: Dictionary = g.add_node("cam/fov_kick", Vector2(1000, 210), {}, {"speed": 8.0})
			g.add_connection(int(n_pr.id), "out", int(n_or.id), "in", true)
			g.add_connection(int(n_pr.id), "delta", int(n_or.id), "delta", false)
			g.add_connection(int(n_or.id), "out", int(n_fv.id), "in", true)
			g.add_connection(int(n_pr.id), "delta", int(n_fv.id), "delta", false)
			g.add_connection(int(n_sp.id), "value", int(n_sl.id), "cond", false)
			g.add_connection(int(n_sl.id), "value", int(n_fv.id), "target_fov", false)
			g.add_group("3rd-Person Orbit + Dynamic Sprint FOV Kick", Vector2(30, 68), Vector2(1265, 540), Color(0.20, 0.34, 0.66, 0.42))

		"trigger_damage_zone":
			g.base_class = custom_base_class if not custom_base_class.is_empty() else "Area3D"
			var n_ent: Dictionary = g.add_node("event/on_body_entered", Vector2(50, 120), {"area_path": ""})
			var n_grp: Dictionary = g.add_node("scene/is_in_group", Vector2(340, 290), {"group": "player"})
			var n_if: Dictionary = g.add_node("flow/branch", Vector2(610, 120))
			var n_dmg: Dictionary = g.add_node("scene/call_node_method", Vector2(900, 90), {"method": "take_damage"}, {"arg": 25.0})
			var n_imp: Dictionary = g.add_node("phys/apply_impulse", Vector2(1220, 90), {}, {"impulse": [0.0, 7.0, 0.0]})
			var n_vfx: Dictionary = g.add_node("fx/spawn_vfx", Vector2(1540, 90), {"vfx_path": "res://vfx/hit_sparks_vfx.tscn", "use_self_pos": true})
			g.add_connection(int(n_ent.id), "out", int(n_if.id), "in", true)
			g.add_connection(int(n_ent.id), "body", int(n_grp.id), "target", false)
			g.add_connection(int(n_grp.id), "value", int(n_if.id), "cond", false)
			g.add_connection(int(n_if.id), "true", int(n_dmg.id), "in", true)
			g.add_connection(int(n_ent.id), "body", int(n_dmg.id), "target", false)
			g.add_connection(int(n_dmg.id), "out", int(n_imp.id), "in", true)
			g.add_connection(int(n_ent.id), "body", int(n_imp.id), "target", false)
			g.add_connection(int(n_imp.id), "out", int(n_vfx.id), "in", true)
			g.add_group("Area3D Trigger Trap (Auto-Wired Signal + Knockback + VFX)", Vector2(20, 60), Vector2(1790, 390), Color(0.66, 0.22, 0.24, 0.42))

		"explosive_barrel":
			g.base_class = custom_base_class if not custom_base_class.is_empty() else "Node3D"
			var n_ev: Dictionary = g.add_node("event/function", Vector2(40, 120), {"func_name": "explode"})
			var n_ov: Dictionary = g.add_node("phys/overlap_sphere", Vector2(340, 120), {"use_self_pos": true}, {"radius": 6.5})
			var n_dm: Dictionary = g.add_node("scene/call_node_method", Vector2(690, 70), {"method": "take_damage"}, {"arg": 60.0})
			var n_im: Dictionary = g.add_node("phys/apply_impulse", Vector2(1010, 70), {}, {"impulse": [0.0, 9.5, 0.0]})
			var n_vf: Dictionary = g.add_node("fx/spawn_vfx", Vector2(690, 290), {"vfx_path": "res://vfx/energy_explosion_vfx.tscn", "use_self_pos": true})
			var n_sl: Dictionary = g.add_node("scene/set_time_scale", Vector2(1010, 290), {"pause_tree": false}, {"scale": 0.35})
			var n_wt: Dictionary = g.add_node("flow/wait", Vector2(1310, 290), {}, {"seconds": 0.14})
			var n_rs: Dictionary = g.add_node("scene/set_time_scale", Vector2(1590, 290), {"pause_tree": false}, {"scale": 1.0})
			var n_qf: Dictionary = g.add_node("scene/queue_free", Vector2(1890, 290))
			g.add_connection(int(n_ev.id), "out", int(n_ov.id), "in", true)
			g.add_connection(int(n_ov.id), "each_body", int(n_dm.id), "in", true)
			g.add_connection(int(n_ov.id), "body", int(n_dm.id), "target", false)
			g.add_connection(int(n_dm.id), "out", int(n_im.id), "in", true)
			g.add_connection(int(n_ov.id), "body", int(n_im.id), "target", false)
			g.add_connection(int(n_ov.id), "done", int(n_vf.id), "in", true)
			g.add_connection(int(n_vf.id), "out", int(n_sl.id), "in", true)
			g.add_connection(int(n_sl.id), "out", int(n_wt.id), "in", true)
			g.add_connection(int(n_wt.id), "out", int(n_rs.id), "in", true)
			g.add_connection(int(n_rs.id), "out", int(n_qf.id), "in", true)
			g.add_group("AoE Explosion (Overlap Sphere + Impulse + Hit-Stop Slow-Mo)", Vector2(15, 35), Vector2(2050, 440), Color(0.72, 0.32, 0.14, 0.42))

		"pause_save_hud":
			g.base_class = custom_base_class if not custom_base_class.is_empty() else "Button"
			g.add_variable("rolled_score", T.INT, 0, false)
			var n_bt: Dictionary = g.add_node("event/on_button_pressed", Vector2(40, 120), {"button_path": ""})
			var n_rn: Dictionary = g.add_node("math/random_int", Vector2(40, 290), {}, {"min": 100, "max": 999})
			var n_roll: Dictionary = g.add_node("var/set", Vector2(340, 120), {"var_name": "rolled_score"})
			var n_sv: Dictionary = g.add_node("scene/save_value", Vector2(640, 120), {"section": "player", "key": "high_score"})
			var n_if: Dictionary = g.add_node("flow/branch", Vector2(940, 120))
			var n_ct: Dictionary = g.add_node("str/concat", Vector2(940, 360), {}, {"a": "Saved Score: "})
			var n_lb: Dictionary = g.add_node("ui/set_label_text", Vector2(1240, 100), {"label_path": "../ScoreLabel"})
			var n_fail: Dictionary = g.add_node("ui/set_label_text", Vector2(1240, 330), {"label_path": "../ScoreLabel"}, {"text": "Score could not be saved."})
			g.add_connection(int(n_bt.id), "out", int(n_roll.id), "in", true)
			g.add_connection(int(n_rn.id), "value", int(n_roll.id), "value", false)
			g.add_connection(int(n_roll.id), "out", int(n_sv.id), "in", true)
			g.add_connection(int(n_roll.id), "value", int(n_sv.id), "value", false)
			g.add_connection(int(n_roll.id), "value", int(n_ct.id), "b", false)
			g.add_connection(int(n_sv.id), "out", int(n_if.id), "in", true)
			g.add_connection(int(n_sv.id), "ok", int(n_if.id), "cond", false)
			g.add_connection(int(n_if.id), "true", int(n_lb.id), "in", true)
			g.add_connection(int(n_if.id), "false", int(n_fail.id), "in", true)
			g.add_connection(int(n_ct.id), "value", int(n_lb.id), "text", false)
			g.add_group("Roll Once, Save and Display the Result", Vector2(15, 65), Vector2(1520, 500), Color(0.22, 0.50, 0.44, 0.42))

		"platformer_2d_coyote":
			g.base_class = custom_base_class if not custom_base_class.is_empty() else "CharacterBody2D"
			var n_ph: Dictionary = g.add_node("event/physics_process", Vector2(70, 120))
			var n_pl: Dictionary = g.add_node("move/platformer_2d", Vector2(390, 120), {"coyote_time": 0.12}, {"speed": 310.0, "jump_force": 540.0, "gravity": 1400.0})
			g.add_connection(int(n_ph.id), "out", int(n_pl.id), "in", true)
			g.add_connection(int(n_ph.id), "delta", int(n_pl.id), "delta", false)
			g.add_group("2D Platformer Controller (A/D + Gravity + Coyote Jump)", Vector2(40, 68), Vector2(720, 320), Color(0.16, 0.50, 0.64, 0.42))

		"door_flipflop_tween":
			g.base_class = custom_base_class if not custom_base_class.is_empty() else "Node3D"
			g.add_variable("interaction_radius", T.FLOAT, 3.0, true)
			g.add_variable("opening_offset", T.VEC3, [0.0, 3.2, 0.0], true)
			var n_ready: Dictionary = g.add_node("event/ready", Vector2(50, 90))
			var n_radius: Dictionary = g.add_node("var/get", Vector2(50, 240), {"var_name": "interaction_radius"})
			var n_register: Dictionary = g.add_node("game/register_sliding_door", Vector2(380, 90))
			var n_key: Dictionary = g.add_node("event/on_key_pressed", Vector2(50, 430), {"action": "interact"})
			var n_offset: Dictionary = g.add_node("var/get", Vector2(50, 590), {"var_name": "opening_offset"})
			var n_slide: Dictionary = g.add_node("game/toggle_nearest_door", Vector2(380, 430))
			g.add_connection(int(n_ready.id), "out", int(n_register.id), "in", true)
			g.add_connection(int(n_radius.id), "value", int(n_register.id), "radius", false)
			g.add_connection(int(n_key.id), "out", int(n_slide.id), "in", true)
			g.add_connection(int(n_offset.id), "value", int(n_slide.id), "offset", false)
			g.add_group("Remember the Closed Doorway", Vector2(20, 35), Vector2(675, 345), Color(0.32, 0.44, 0.64, 0.42))
			g.add_group("Interact with the Closest Doorway", Vector2(20, 380), Vector2(675, 370), Color(0.32, 0.44, 0.64, 0.42))

		"ai_state_machine":
			g.base_class = custom_base_class if not custom_base_class.is_empty() else "CharacterBody3D"
			g.add_variable("ai_state", T.STRING, "chase", true)
			var n_ph: Dictionary = g.add_node("event/physics_process", Vector2(40, 120))
			var n_gs: Dictionary = g.add_node("var/get", Vector2(40, 290), {"var_name": "ai_state"})
			var n_sw: Dictionary = g.add_node("flow/switch_string", Vector2(340, 120), {"v0": "idle", "v1": "chase", "v2": "attack"})
			var n_ch: Dictionary = g.add_node("ai/nav_chase", Vector2(690, 160), {"target_group": "player", "agent_path": "NavigationAgent3D"}, {"speed": 5.0, "stop_dist": 2.0})
			var n_pt: Dictionary = g.add_node("node3d/look_at_smooth", Vector2(690, 410), {}, {"speed": 9.0})
			var n_gp: Dictionary = g.add_node("nav3d/get_group_node_pos", Vector2(340, 430), {"group": "player"})
			g.add_connection(int(n_ph.id), "out", int(n_sw.id), "in", true)
			g.add_connection(int(n_gs.id), "value", int(n_sw.id), "state", false)
			g.add_connection(int(n_sw.id), "s1", int(n_ch.id), "in", true)
			g.add_connection(int(n_ph.id), "delta", int(n_ch.id), "delta", false)
			g.add_connection(int(n_sw.id), "s2", int(n_pt.id), "in", true)
			g.add_connection(int(n_ph.id), "delta", int(n_pt.id), "delta", false)
			g.add_connection(int(n_gp.id), "value", int(n_pt.id), "target", false)
			g.add_group("Visual AI State Machine (Switch: idle / chase / attack)", Vector2(15, 65), Vector2(1040, 540), Color(0.54, 0.24, 0.56, 0.42))

		"fps_cursor_raycast":
			g.base_class = custom_base_class if not custom_base_class.is_empty() else "Node3D"
			var n_rd: Dictionary = g.add_node("event/ready", Vector2(40, 80))
			var n_ms: Dictionary = g.add_node("input/set_mouse_mode", Vector2(340, 80), {"mode": "captured"})
			var n_ky: Dictionary = g.add_node("event/on_key_pressed", Vector2(40, 260), {"action": "fire"})
			var n_gl: Dictionary = g.add_node("scene/get_nodes_in_group", Vector2(40, 410), {"group": "enemies"})
			var n_fe: Dictionary = g.add_node("arr/for_each", Vector2(340, 260))
			var n_cm: Dictionary = g.add_node("scene/call_node_method", Vector2(680, 240), {"method": "take_damage"}, {"arg": 10.0})
			var n_au: Dictionary = g.add_node("audio/play_sound_3d", Vector2(680, 420), {"sound_path": "res://sfx/blast.ogg", "use_self_pos": true})
			g.add_connection(int(n_rd.id), "out", int(n_ms.id), "in", true)
			g.add_connection(int(n_ky.id), "out", int(n_fe.id), "in", true)
			g.add_connection(int(n_gl.id), "value", int(n_fe.id), "list", false)
			g.add_connection(int(n_fe.id), "body", int(n_cm.id), "in", true)
			g.add_connection(int(n_fe.id), "item", int(n_cm.id), "target", false)
			g.add_connection(int(n_fe.id), "done", int(n_au.id), "in", true)
			g.add_group("FPS Cursor Lock + For-Each Group Broadcast + 3D Spatial Audio", Vector2(15, 35), Vector2(1020, 540), Color(0.22, 0.42, 0.68, 0.42))

		"resource_weapon_data":
			g.base_class = "Resource"
			g.class_name_str = "WeaponData"
			g.add_variable("weapon_name", T.STRING, "Plasma Rifle", true)
			g.add_variable("damage", T.FLOAT, 25.0, true)
			g.add_variable("fire_rate", T.FLOAT, 0.18, true)
			g.add_variable("projectile_scene", T.PACKED_SCENE, null, true)
			g.add_variable("fire_sound", T.AUDIO_STREAM, null, true)
			g.add_variable("icon", T.TEXTURE2D, null, true)
			g.add_group("Custom Resource Container (Edit Variables on Left -> Click '+ Create .tres Asset'!)", Vector2(40, 60), Vector2(680, 220), Color(0.16, 0.54, 0.44, 0.42))

		"resource_equip_user":
			g.base_class = custom_base_class if not custom_base_class.is_empty() else "Node3D"
			g.add_variable("weapon_data", T.RESOURCE, null, true)
			g.add_variable("bullet_prefab", T.PACKED_SCENE, null, true)
			var n_ky: Dictionary = g.add_node("event/on_key_pressed", Vector2(40, 120), {"action": "fire"})
			var n_gw: Dictionary = g.add_node("var/get", Vector2(40, 290), {"var_name": "weapon_data"})
			var n_gb: Dictionary = g.add_node("var/get", Vector2(40, 410), {"var_name": "bullet_prefab"})
			var n_gp: Dictionary = g.add_node("res/get_prop", Vector2(320, 280), {"prop_name": "damage"}, {"fallback": 10.0})
			var n_ct: Dictionary = g.add_node("str/concat", Vector2(600, 280), {}, {"a": "Fired Weapon! Damage="})
			var n_sp: Dictionary = g.add_node("scene/spawn_packed", Vector2(340, 110))
			var n_pr: Dictionary = g.add_node("util/print", Vector2(880, 120))
			g.add_connection(int(n_ky.id), "out", int(n_sp.id), "in", true)
			g.add_connection(int(n_gb.id), "value", int(n_sp.id), "scene", false)
			g.add_connection(int(n_gw.id), "value", int(n_gp.id), "resource", false)
			g.add_connection(int(n_gp.id), "value", int(n_ct.id), "b", false)
			g.add_connection(int(n_sp.id), "out", int(n_pr.id), "in", true)
			g.add_connection(int(n_ct.id), "value", int(n_pr.id), "text", false)
			g.add_group("Equip Resource (.tres) -> Read Damage -> Spawn PackedScene", Vector2(15, 65), Vector2(1130, 480), Color(0.20, 0.50, 0.58, 0.42))

		"subgraph_damage_calc":
			g.base_class = custom_base_class if not custom_base_class.is_empty() else "Node3D"
			g.add_function("calc_damage", T.FLOAT, T.FLOAT, T.FLOAT, T.FLOAT)
			var n_fn: Dictionary = g.add_node("fn/define", Vector2(40, 80), {"func_name": "calc_damage", "return_type": "float", "a_type": "float", "b_type": "float", "c_type": "float"})
			var n_sub: Dictionary = g.add_node("math/sub", Vector2(360, 140))
			var n_mul: Dictionary = g.add_node("math/mul", Vector2(640, 160))
			var n_max: Dictionary = g.add_node("math/max", Vector2(920, 160), {}, {"b": 1.0})
			var n_ret: Dictionary = g.add_node("fn/return", Vector2(1200, 80), {"has_value": true})
			g.add_connection(int(n_fn.id), "a", int(n_sub.id), "a", false)
			g.add_connection(int(n_fn.id), "b", int(n_sub.id), "b", false)
			g.add_connection(int(n_sub.id), "value", int(n_mul.id), "a", false)
			g.add_connection(int(n_fn.id), "c", int(n_mul.id), "b", false)
			g.add_connection(int(n_mul.id), "value", int(n_max.id), "a", false)
			g.add_connection(int(n_fn.id), "out", int(n_ret.id), "in", true)
			g.add_connection(int(n_max.id), "value", int(n_ret.id), "value", false)

			var n_rd: Dictionary = g.add_node("event/ready", Vector2(40, 380))
			var n_cp: Dictionary = g.add_node("fn/call_pure", Vector2(360, 420), {"func_name": "calc_damage"}, {"a": 50.0, "b": 10.0, "c": 2.0})
			var n_ct: Dictionary = g.add_node("str/concat", Vector2(680, 420), {}, {"a": "Crit Damage = "})
			var n_pr: Dictionary = g.add_node("util/print", Vector2(980, 380))
			g.add_connection(int(n_rd.id), "out", int(n_pr.id), "in", true)
			g.add_connection(int(n_cp.id), "result", int(n_ct.id), "b", false)
			g.add_connection(int(n_ct.id), "value", int(n_pr.id), "text", false)
			g.add_group("Reusable Typed Function / SubGraph: calc_damage(a, b, c) -> float", Vector2(15, 35), Vector2(1460, 290), Color(0.18, 0.44, 0.66, 0.42))
			g.add_group("Test Call On Ready (Pure Function Call)", Vector2(15, 345), Vector2(1240, 210), Color(0.24, 0.52, 0.40, 0.42))

		"ai_stealth_guard":
			g.base_class = custom_base_class if not custom_base_class.is_empty() else "CharacterBody3D"
			var n_ph: Dictionary = g.add_node("event/physics_process", Vector2(40, 480))
			var n_fsm: Dictionary = g.add_node("ai/state_machine", Vector2(320, 360), {
				"initial_state": "patrol", "state_0": "patrol", "state_1": "investigate",
				"state_2": "chase", "state_3": "attack", "state_4": "stagger", "state_5": "retreat",
			})
			# Lane 1: Patrol (Wander + Vision Cone -> chase)
			var n_seq_p: Dictionary = g.add_node("flow/sequence", Vector2(700, 60))
			var n_wnd: Dictionary = g.add_node("ai/wander", Vector2(1010, 40), {"agent_path": "NavigationAgent3D"}, {"radius": 8.0, "speed": 2.6, "wait_sec": 1.5})
			var n_see_p: Dictionary = g.add_node("ai/can_see_target", Vector2(1370, 40), {"target_group": "player", "check_walls": true}, {"range": 15.0, "fov_deg": 110.0, "eye_height": 1.4})
			var n_to_ch: Dictionary = g.add_node("ai/set_state", Vector2(1740, 70), {"ignore_if_same": true}, {"new_state": "chase"})

			# Lane 2: Investigate (Recall last_seen_pos -> Move To Point -> arrived & state_time >= 2.5 -> patrol)
			var n_mem: Dictionary = g.add_node("ai/memory_get", Vector2(700, 560), {"key": "last_seen_pos"})
			var n_mv_inv: Dictionary = g.add_node("ai/move_to_point", Vector2(1020, 490), {"agent_path": "NavigationAgent3D", "face_move_dir": true}, {"speed": 3.4, "stop_dist": 1.4})
			var n_br_inv: Dictionary = g.add_node("flow/branch", Vector2(1390, 490))
			var n_cmp_inv: Dictionary = g.add_node("logic/compare", Vector2(1390, 650), {"op": ">="}, {"b": 2.5})
			var n_to_pat: Dictionary = g.add_node("ai/set_state", Vector2(1740, 490), {"ignore_if_same": true}, {"new_state": "patrol"})

			# Lane 3: Chase (Vision Cone -> Move To Target -> melee attack; or not_seen -> investigate)
			var n_see_c: Dictionary = g.add_node("ai/can_see_target", Vector2(700, 940), {"target_group": "player", "check_walls": true}, {"range": 20.0, "fov_deg": 160.0, "eye_height": 1.4})
			var n_mv_c: Dictionary = g.add_node("ai/move_to_point", Vector2(1070, 940), {"agent_path": "NavigationAgent3D", "face_move_dir": true}, {"speed": 5.8, "stop_dist": 2.4})
			var n_to_atk: Dictionary = g.add_node("ai/set_state", Vector2(1440, 940), {"ignore_if_same": true}, {"new_state": "attack"})
			var n_to_inv: Dictionary = g.add_node("ai/set_state", Vector2(1790, 1085), {"ignore_if_same": true}, {"new_state": "investigate"})

			# Lane 4: Attack (Wait state_time >= 0.65 -> strike player -> back to chase)
			var n_cmp_atk: Dictionary = g.add_node("logic/compare", Vector2(700, 1410), {"op": ">="}, {"b": 0.65})
			var n_br_atk: Dictionary = g.add_node("flow/branch", Vector2(1040, 1390))
			var n_hit: Dictionary = g.add_node("scene/call_group", Vector2(1380, 1390), {"group": "player", "method": "take_damage"}, {"arg": 20.0})
			var n_atk_ch: Dictionary = g.add_node("ai/set_state", Vector2(1740, 1385), {"ignore_if_same": false}, {"new_state": "chase"})

			g.add_connection(int(n_ph.id), "out", int(n_fsm.id), "in", true)
			g.add_connection(int(n_ph.id), "delta", int(n_fsm.id), "delta", false)
			g.add_connection(int(n_fsm.id), "s0", int(n_seq_p.id), "in", true)
			g.add_connection(int(n_seq_p.id), "then_0", int(n_wnd.id), "in", true)
			g.add_connection(int(n_ph.id), "delta", int(n_wnd.id), "delta", false)
			g.add_connection(int(n_seq_p.id), "then_1", int(n_see_p.id), "in", true)
			g.add_connection(int(n_see_p.id), "seen", int(n_to_ch.id), "in", true)

			g.add_connection(int(n_fsm.id), "s1", int(n_mv_inv.id), "in", true)
			g.add_connection(int(n_ph.id), "delta", int(n_mv_inv.id), "delta", false)
			g.add_connection(int(n_mem.id), "value", int(n_mv_inv.id), "target_pos", false)
			g.add_connection(int(n_mv_inv.id), "arrived", int(n_br_inv.id), "in", true)
			g.add_connection(int(n_fsm.id), "state_time", int(n_cmp_inv.id), "a", false)
			g.add_connection(int(n_cmp_inv.id), "value", int(n_br_inv.id), "cond", false)
			g.add_connection(int(n_br_inv.id), "true", int(n_to_pat.id), "in", true)

			g.add_connection(int(n_fsm.id), "s2", int(n_see_c.id), "in", true)
			g.add_connection(int(n_see_c.id), "seen", int(n_mv_c.id), "in", true)
			g.add_connection(int(n_ph.id), "delta", int(n_mv_c.id), "delta", false)
			g.add_connection(int(n_see_c.id), "target_pos", int(n_mv_c.id), "target_pos", false)
			g.add_connection(int(n_mv_c.id), "arrived", int(n_to_atk.id), "in", true)
			g.add_connection(int(n_see_c.id), "not_seen", int(n_to_inv.id), "in", true)

			g.add_connection(int(n_fsm.id), "s3", int(n_br_atk.id), "in", true)
			g.add_connection(int(n_fsm.id), "state_time", int(n_cmp_atk.id), "a", false)
			g.add_connection(int(n_cmp_atk.id), "value", int(n_br_atk.id), "cond", false)
			g.add_connection(int(n_br_atk.id), "true", int(n_hit.id), "in", true)
			g.add_connection(int(n_hit.id), "out", int(n_atk_ch.id), "in", true)

			g.add_group("6-State FSM Hub", Vector2(18, 310), Vector2(620, 620), Color(0.16, 0.42, 0.36, 0.38))
			g.add_group("STATE: PATROL (Wander + FOV Vision Cone)", Vector2(675, -5), Vector2(1420, 435), Color(0.16, 0.36, 0.54, 0.34))
			g.add_group("STATE: INVESTIGATE (Blackboard Memory -> Search -> Patrol)", Vector2(675, 445), Vector2(1420, 435), Color(0.48, 0.36, 0.14, 0.34))
			g.add_group("STATE: CHASE (Track Target -> Melee Range / Lose Sight)", Vector2(675, 895), Vector2(1440, 435), Color(0.54, 0.24, 0.16, 0.34))
			g.add_group("STATE: ATTACK (0.65s Windup -> Strike Player -> Chase)", Vector2(675, 1345), Vector2(1420, 275), Color(0.52, 0.16, 0.26, 0.34))

		"ai_ranged_archer":
			g.base_class = custom_base_class if not custom_base_class.is_empty() else "CharacterBody3D"
			var n_ph: Dictionary = g.add_node("event/physics_process", Vector2(40, 220))
			var n_fsm: Dictionary = g.add_node("ai/state_machine", Vector2(320, 110), {
				"initial_state": "idle", "state_0": "idle", "state_1": "strafe",
				"state_2": "volley", "state_3": "retreat", "state_4": "stagger", "state_5": "dead",
			})
			var n_find: Dictionary = g.add_node("ai/find_nearest", Vector2(700, 60), {"group": "player"}, {"max_range": 22.0})
			var n_to_st: Dictionary = g.add_node("ai/set_state", Vector2(1060, 60), {"ignore_if_same": true}, {"new_state": "strafe"})

			var n_find2: Dictionary = g.add_node("ai/find_nearest", Vector2(700, 370), {"group": "player"}, {"max_range": 26.0})
			var n_strf: Dictionary = g.add_node("ai/strafe_keep_dist", Vector2(1060, 360), {}, {"ideal_dist": 9.5, "speed": 4.2, "strafe_speed": 3.2})
			var n_cd: Dictionary = g.add_node("flow/cooldown", Vector2(1420, 380), {}, {"seconds": 1.6})
			var n_wr: Dictionary = g.add_node("ai/weighted_random", Vector2(1720, 360), {}, {"w0": 60.0, "w1": 30.0, "w2": 10.0, "w3": 0.0})
			var n_shot: Dictionary = g.add_node("scene/call_group", Vector2(2080, 320), {"group": "player", "method": "take_damage"}, {"arg": 15.0})
			var n_aoe: Dictionary = g.add_node("fx/spawn_vfx", Vector2(2080, 520), {"vfx_path": "res://vfx/energy_explosion_vfx.tscn", "use_self_pos": true})

			g.add_connection(int(n_ph.id), "out", int(n_fsm.id), "in", true)
			g.add_connection(int(n_ph.id), "delta", int(n_fsm.id), "delta", false)
			g.add_connection(int(n_fsm.id), "s0", int(n_find.id), "in", true)
			g.add_connection(int(n_find.id), "found", int(n_to_st.id), "in", true)
			g.add_connection(int(n_fsm.id), "s1", int(n_find2.id), "in", true)
			g.add_connection(int(n_find2.id), "found", int(n_strf.id), "in", true)
			g.add_connection(int(n_ph.id), "delta", int(n_strf.id), "delta", false)
			g.add_connection(int(n_find2.id), "target_pos", int(n_strf.id), "target_pos", false)
			g.add_connection(int(n_strf.id), "out", int(n_cd.id), "in", true)
			g.add_connection(int(n_cd.id), "out", int(n_wr.id), "in", true)
			g.add_connection(int(n_wr.id), "opt_0", int(n_shot.id), "in", true)
			g.add_connection(int(n_wr.id), "opt_1", int(n_aoe.id), "in", true)
			g.add_group("STATE: IDLE (Acquire Nearest Target)", Vector2(675, 15), Vector2(720, 290), Color(0.18, 0.42, 0.36, 0.36))
			g.add_group("STATE: STRAFE (Keep Ideal Distance + Weighted Random Attacks)", Vector2(675, 320), Vector2(1720, 420), Color(0.24, 0.34, 0.62, 0.36))

		_:
			g.base_class = custom_base_class if not custom_base_class.is_empty() else "Node3D"
			g.add_node("event/ready", Vector2(80, 100))
			g.add_node("event/process", Vector2(80, 280))

	return g

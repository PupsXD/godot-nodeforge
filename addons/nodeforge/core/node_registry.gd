@tool
extends RefCounted
## NodeForge v2.0 Node Registry:
## - Plain-English titles, 1-line beginner hints ("desc"), and synonym search ("keywords")
## - High-level "Smart Mega-Blocks" (Camera Orbit/Follow/FPS/Shake, WASD+Jump, NavMesh Chase, Timers, Pickups)
##   that compile to clean, readable, zero-overhead GDScript / C# / C++
## - Live ClassDB introspection for Pro mode (auto-adapts to Godot 4.8, 4.9, 4.10+)

const T = preload("res://addons/nodeforge/core/graph_types.gd")

static var _static_defs: Dictionary = {}
static var _dynamic_cache: Dictionary = {} # base_class -> Dictionary

## Preferred category display order in the search menu (beginner categories first!)
const CATEGORY_ORDER: Array[String] = [
	"Events",
	"Camera",
	"Movement",
	"AI & NavMesh",
	"Gameplay",
	"Flow & Timers",
	"Lists & Maps",
	"Resources",
	"Input",
	"Variables",
	"3D Transform",
	"2D Transform",
	"Math",
	"Math/Vector3",
	"Math/Vector2",
	"Logic",
	"Values",
	"CharacterBody3D",
	"Scene",
	"Utility",
]

static func _pin(p_name: String, p_label: String, p_type: String, p_default: Variant = null) -> Dictionary:
	return {
		"name": p_name,
		"label": p_label,
		"type": p_type,
		"default": p_default if p_default != null else T.default_value(p_type),
	}

static func _prop(p_name: String, p_label: String, p_type: String, p_default: Variant, p_options: Array = []) -> Dictionary:
	return {
		"name": p_name,
		"label": p_label,
		"type": p_type,
		"default": p_default,
		"options": p_options,
	}

static func _reg(
	d: Dictionary,
	id: String,
	title: String,
	category: String,
	kind: String,
	inputs: Array,
	outputs: Array,
	props: Array = [],
	color: Color = Color(0.24, 0.28, 0.36),
	desc: String = "",
	keywords: String = "",
	beginner: bool = true,
	badge: String = ""
) -> void:
	d[id] = {
		"id": id,
		"title": title,
		"category": category,
		"kind": kind, # event | exec | pure | dynamic_call | dynamic_pure
		"inputs": inputs,
		"outputs": outputs,
		"props": props,
		"color": color,
		"desc": desc,
		"keywords": keywords,
		"beginner": beginner,
		"badge": badge,
	}

static func get_static_defs() -> Dictionary:
	if not _static_defs.is_empty():
		return _static_defs
	var d := {}
	var C_EVT := Color(0.76, 0.20, 0.26)
	var C_CAM := Color(0.32, 0.36, 0.78)
	var C_MOV := Color(0.16, 0.48, 0.78)
	var C_AI := Color(0.12, 0.56, 0.64)
	var C_GAME := Color(0.54, 0.28, 0.72)
	var C_FLOW := Color(0.32, 0.36, 0.44)
	var C_VAR := Color(0.20, 0.54, 0.42)
	var C_MATH := Color(0.18, 0.50, 0.30)
	var C_INP := Color(0.70, 0.44, 0.14)
	var C_ACT := Color(0.20, 0.42, 0.72)
	var C_UTIL := Color(0.42, 0.34, 0.56)

	# --- EVENTS ---
	_reg(d, "event/ready", "When Game Starts", "Events", "event",
		[], [_pin("out", "", T.EXEC)], [], C_EVT,
		"Runs once when this object enters the scene (Godot _ready).",
		"start begin init ready spawn onready")
	_reg(d, "event/process", "Every Frame", "Events", "event",
		[], [_pin("out", "", T.EXEC), _pin("delta", "Delta Time", T.FLOAT)], [], C_EVT,
		"Runs every visual frame. Connect cameras, animations, and timers here.",
		"update tick loop frame process camera animate")
	_reg(d, "event/physics_process", "Every Physics Tick", "Events", "event",
		[], [_pin("out", "", T.EXEC), _pin("delta", "Delta Time", T.FLOAT)], [], C_EVT,
		"Runs at a steady 60 Hz for physics. Connect character walking and AI here.",
		"physics fixed update movement walk run body")
	_reg(d, "event/on_key_pressed", "When Action Pressed", "Events", "event",
		[], [_pin("out", "", T.EXEC)],
		[_prop("action", "Input Action", "string", "jump")], C_EVT,
		"Fires once whenever the chosen key/button action is pressed (no If needed!).",
		"key button input press jump shoot fire trigger space")
	_reg(d, "event/function", "Custom Event / Function", "Events", "event",
		[], [_pin("out", "", T.EXEC), _pin("arg", "Arg", T.VARIANT)],
		[_prop("func_name", "Event Name", "string", "on_custom_action")], C_EVT,
		"A named entry point other graphs can trigger with Call Group Event.",
		"function custom method signal call group callback")
	_reg(d, "event/on_body_entered", "When Object Enters Area", "Events", "event",
		[], [_pin("out", "", T.EXEC), _pin("body", "Entered Body", T.NODE)],
		[_prop("area_path", "Area Path (empty=self)", "string", "")], C_EVT,
		"Fires when a player/enemy enters an Area3D or Area2D trigger zone! Auto-connects body_entered.",
		"area trigger enter collision overlap zone trap portal sensor", true, "SMART BLOCK")
	_reg(d, "event/on_body_exited", "When Object Leaves Area", "Events", "event",
		[], [_pin("out", "", T.EXEC), _pin("body", "Exited Body", T.NODE)],
		[_prop("area_path", "Area Path (empty=self)", "string", "")], C_EVT,
		"Fires when an object leaves an Area3D or Area2D trigger zone! Auto-connects body_exited.",
		"area trigger exit leave zone sensor", true, "SMART BLOCK")
	_reg(d, "event/on_button_pressed", "When UI Button Clicked", "Events", "event",
		[], [_pin("out", "", T.EXEC)],
		[_prop("button_path", "Button Path (empty=self)", "string", "")], C_EVT,
		"Fires when a UI Button is clicked! Auto-connects the pressed signal in _ready().",
		"ui button click pressed menu hud start pause", true, "SMART BLOCK")
	_reg(d, "event/on_anim_finished", "When Animation Finishes", "Events", "event",
		[], [_pin("out", "", T.EXEC), _pin("anim_name", "Anim Name", T.STRING)],
		[_prop("anim_path", "AnimationPlayer Path", "string", "AnimationPlayer")], C_EVT,
		"Fires when an AnimationPlayer clip ends — great for chaining attack combos or cutscenes!",
		"animation finished ended clip combo cutscene player", true, "SMART BLOCK")
	_reg(d, "event/on_area_entered", "When Area Touches Area", "Events", "event",
		[], [_pin("out", "", T.EXEC), _pin("area", "Other Area", T.NODE)],
		[_prop("area_path", "Area Path (empty=self)", "string", "")], C_EVT,
		"Fires when an Area3D or Area2D overlaps another Area (hitboxes, hurtboxes, triggers!).",
		"area overlap hitbox hurtbox entered collision", true, "SMART BLOCK")
	_reg(d, "event/on_timeout", "Repeating Timer Event", "Events", "event",
		[], [_pin("out", "", T.EXEC)],
		[_prop("wait_time", "Every N Seconds", "float", 1.5), _prop("one_shot", "Run Only Once", "bool", false)], C_EVT,
		"Auto-creates a Godot Timer in _ready() and fires repeatedly every N seconds (spawners, poison ticks, waves!).",
		"timer interval repeat spawn tick periodic alarm", true, "SMART BLOCK")
	_reg(d, "event/on_mouse_click_3d", "When 3D Object Clicked", "Events", "event",
		[], [_pin("out", "", T.EXEC), _pin("click_pos", "Click World Pos", T.VEC3)],
		[_prop("collider_path", "Collider Path (empty=self)", "string", "")], C_EVT,
		"Fires when the player left-clicks directly on this Area3D / StaticBody3D / RigidBody3D (RTS, RPG, interactive doors!).",
		"click mouse 3d object interact select pick rts", true, "SMART BLOCK")
	_reg(d, "event/on_tree_exiting", "When Destroyed / Exiting", "Events", "event",
		[], [_pin("out", "", T.EXEC)], [], C_EVT,
		"Runs right before this object leaves the scene (_exit_tree) — ideal for dropping loot or cleanup!",
		"exit destroy cleanup death despawn tree_exiting")

	# --- CAMERA (High-level Cinemachine-style Smart Blocks!) ---
	_reg(d, "cam/third_person_orbit", "Camera: 3rd-Person Orbit", "Camera", "exec",
		[
			_pin("in", "", T.EXEC),
			_pin("delta", "Delta Time", T.FLOAT, 0.016),
			_pin("distance", "Distance", T.FLOAT, 9.5),
			_pin("height", "Height", T.FLOAT, 2.2),
			_pin("smoothness", "Smoothness", T.FLOAT, 10.0),
			_pin("sensitivity", "Mouse Sens", T.FLOAT, 0.004),
		],
		[_pin("out", "", T.EXEC)],
		[
			_prop("target_group", "Follow Group", "string", "player"),
			_prop("rmb_only", "Hold RMB to Orbit", "bool", true),
			_prop("avoid_walls", "Avoid Walls (SpringArm)", "bool", true),
			_prop("min_pitch", "Min Pitch (deg)", "float", -65.0),
			_prop("max_pitch", "Max Pitch (deg)", "float", -8.0),
		], C_CAM,
		"Complete 3rd-person camera! Mouse orbit, scroll zoom, smooth follow, wall anti-clip & built-in shake.",
		"camera orbit third person tps follow mouse zoom wall clip springarm souls gta cinemachine", true, "SMART BLOCK")

	_reg(d, "cam/smooth_follow", "Camera: Smooth Follow", "Camera", "exec",
		[
			_pin("in", "", T.EXEC),
			_pin("delta", "Delta Time", T.FLOAT, 0.016),
			_pin("offset", "Offset (X,Y,Z)", T.VEC3, [0.0, 8.5, 11.0]),
			_pin("smoothness", "Smoothness", T.FLOAT, 7.0),
			_pin("look_height", "Look Height", T.FLOAT, 1.2),
		],
		[_pin("out", "", T.EXEC)],
		[_prop("target_group", "Follow Group", "string", "player")], C_CAM,
		"Smoothly glides behind a target from a fixed offset — ideal for Top-Down, Isometric, or 2.5D cameras.",
		"camera follow smooth chase topdown isometric 2.5d cinemachine", true, "SMART BLOCK")

	_reg(d, "cam/first_person_look", "Camera: First-Person Look", "Camera", "exec",
		[
			_pin("in", "", T.EXEC),
			_pin("sensitivity", "Mouse Sens", T.FLOAT, 0.003),
			_pin("max_pitch", "Max Tilt (deg)", T.FLOAT, 82.0),
		],
		[_pin("out", "", T.EXEC)],
		[_prop("rmb_only", "Hold RMB to Look", "bool", true)], C_CAM,
		"First-person mouse look! Rotates camera pitch and parent body yaw smoothly with clamping.",
		"camera fps first person mouse look shooter", true, "SMART BLOCK")

	_reg(d, "cam/screen_shake", "Camera: Screen Shake", "Camera", "exec",
		[
			_pin("in", "", T.EXEC),
			_pin("strength", "Strength", T.FLOAT, 0.45),
			_pin("decay", "Fade Speed", T.FLOAT, 3.5),
		],
		[_pin("out", "", T.EXEC)], [], C_CAM,
		"Adds juicy decaying camera shake on hits, jumps, or pickups. Auto-blends with Camera blocks!",
		"camera shake screen trauma punch impact juice hit feedback", true, "SMART BLOCK")

	_reg(d, "cam/look_at_target", "Camera: Look At Point", "Camera", "exec",
		[
			_pin("in", "", T.EXEC),
			_pin("target", "Target Pos", T.VEC3, [0.0, 1.0, 0.0]),
		],
		[_pin("out", "", T.EXEC)], [], C_CAM,
		"Aims this camera or 3D object directly toward a world position.",
		"camera aim look at target face orient")

	_reg(d, "cam/make_current", "Camera: Switch To This Camera", "Camera", "exec",
		[_pin("in", "", T.EXEC)], [_pin("out", "", T.EXEC)], [], C_CAM,
		"Makes this Camera3D the active viewport camera (great for cutscenes & view toggles!).",
		"camera switch active current cutscene toggle")

	# --- MOVEMENT (High-level Smart Blocks!) ---
	_reg(d, "move/wasd_character", "Move: WASD + Jump (3D)", "Movement", "exec",
		[
			_pin("in", "", T.EXEC),
			_pin("delta", "Delta Time", T.FLOAT, 0.016),
			_pin("speed", "Walk Speed", T.FLOAT, 8.0),
			_pin("sprint_speed", "Sprint Speed", T.FLOAT, 12.5),
			_pin("jump_force", "Jump Height", T.FLOAT, 8.5),
			_pin("gravity", "Gravity", T.FLOAT, 22.0),
		],
		[
			_pin("out", "", T.EXEC),
			_pin("is_moving", "Is Moving", T.BOOL),
			_pin("speed_now", "Current Speed", T.FLOAT),
		],
		[
			_prop("camera_relative", "Move Relative to Camera", "bool", true),
			_prop("face_move_dir", "Auto-Turn to Walk Dir", "bool", true),
		], C_MOV,
		"Full 3D CharacterBody3D movement: WASD, Sprint, Jump, Gravity & camera-relative steering in 1 block!",
		"move walk run jump wasd controller character player 3d platformer", true, "SMART BLOCK")

	_reg(d, "move/float_bob", "Animate: Spin & Float", "Movement", "exec",
		[
			_pin("in", "", T.EXEC),
			_pin("delta", "Delta Time", T.FLOAT, 0.016),
			_pin("spin_speed", "Spin Speed", T.FLOAT, 2.2),
			_pin("bob_height", "Float Height", T.FLOAT, 0.30),
			_pin("bob_speed", "Float Speed", T.FLOAT, 3.0),
		],
		[_pin("out", "", T.EXEC)], [], C_MOV,
		"Makes coins, crystals, or pickups smoothly spin and bob up & down in place.",
		"animate spin rotate float bob hover crystal coin pickup loot", true, "SMART BLOCK")

	# --- AI & NAVMESH (High-level + granular NavMesh!) ---
	_reg(d, "ai/nav_chase", "AI: Chase Target (NavMesh)", "AI & NavMesh", "exec",
		[
			_pin("in", "", T.EXEC),
			_pin("delta", "Delta Time", T.FLOAT, 0.016),
			_pin("speed", "Chase Speed", T.FLOAT, 4.8),
			_pin("stop_dist", "Stop Distance", T.FLOAT, 1.5),
		],
		[
			_pin("out", "", T.EXEC),
			_pin("in_range", "Reached Target", T.BOOL),
			_pin("distance", "Distance", T.FLOAT),
		],
		[
			_prop("target_group", "Chase Group", "string", "player"),
			_prop("agent_path", "NavAgent Node", "string", "NavigationAgent3D"),
		], C_AI,
		"Chases the target around obstacles using Godot NavMesh and turns smoothly to face them.",
		"ai enemy chase follow navmesh navigation pathfind drone", true, "SMART BLOCK")

	_reg(d, "ai/nav_patrol", "AI: Patrol A <-> B (NavMesh)", "AI & NavMesh", "exec",
		[
			_pin("in", "", T.EXEC),
			_pin("delta", "Delta Time", T.FLOAT, 0.016),
			_pin("point_a", "Point A", T.VEC3, [-6.0, 0.0, 0.0]),
			_pin("point_b", "Point B", T.VEC3, [6.0, 0.0, 0.0]),
			_pin("speed", "Walk Speed", T.FLOAT, 3.5),
		],
		[_pin("out", "", T.EXEC)],
		[_prop("agent_path", "NavAgent Node", "string", "NavigationAgent3D")], C_AI,
		"Patrols back and forth between Point A and Point B along the NavMesh.",
		"ai enemy patrol guard waypoints navmesh navigation", true, "SMART BLOCK")

	_reg(d, "nav3d/set_target", "Nav: Set Target Point", "AI & NavMesh", "exec",
		[_pin("in", "", T.EXEC), _pin("target", "Target Pos", T.VEC3)],
		[_pin("out", "", T.EXEC)],
		[_prop("agent_path", "Agent Node", "string", "NavigationAgent3D")], C_AI,
		"Tells NavigationAgent3D where to pathfind next.",
		"navmesh destination pathfind target")
	_reg(d, "nav3d/get_next_pos", "Nav: Next Path Step", "AI & NavMesh", "pure",
		[], [_pin("value", "Next Pos", T.VEC3)],
		[_prop("agent_path", "Agent Node", "string", "NavigationAgent3D")], C_AI,
		"Returns the next corner along the calculated NavMesh path.",
		"navmesh next waypoint path position")
	_reg(d, "nav3d/is_finished", "Nav: Reached Destination?", "AI & NavMesh", "pure",
		[], [_pin("value", "Finished", T.BOOL)],
		[_prop("agent_path", "Agent Node", "string", "NavigationAgent3D")], C_AI,
		"True when the NavMesh agent has arrived at its target.",
		"navmesh arrived finished done")
	_reg(d, "nav3d/get_group_node_pos", "Find Object Pos (by Group)", "AI & NavMesh", "pure",
		[], [_pin("value", "World Pos", T.VEC3), _pin("found", "Found", T.BOOL)],
		[_prop("group", "Group Name", "string", "player")], C_AI,
		"Gets the 3D position of the first node in a group (e.g. 'player').",
		"find player position target group location")

	# --- PRO AI & STATE MACHINE TOOLKIT (v7.2 — 12 SMART AI/FSM NODES!) ---
	_reg(d, "ai/state_machine", "AI State Machine (6 States + Timer)", "AI & NavMesh", "exec",
		[
			_pin("in", "", T.EXEC),
			_pin("delta", "Delta Time", T.FLOAT, 0.016),
		],
		[
			_pin("s0", "State 0", T.EXEC),
			_pin("s1", "State 1", T.EXEC),
			_pin("s2", "State 2", T.EXEC),
			_pin("s3", "State 3", T.EXEC),
			_pin("s4", "State 4", T.EXEC),
			_pin("s5", "State 5", T.EXEC),
			_pin("default", "Other", T.EXEC),
			_pin("current_state", "State", T.STRING),
			_pin("state_time", "State Time (s)", T.FLOAT),
			_pin("is_enter", "Just Entered?", T.BOOL),
		],
		[
			_prop("initial_state", "Start State", "string", "patrol"),
			_prop("state_0", "State 0", "string", "patrol"),
			_prop("state_1", "State 1", "string", "investigate"),
			_prop("state_2", "State 2", "string", "chase"),
			_prop("state_3", "State 3", "string", "attack"),
			_prop("state_4", "State 4", "string", "stagger"),
			_prop("state_5", "State 5", "string", "retreat"),
		], C_AI,
		"Full 6-state visual FSM with built-in State Time (interrupt-safe!) and Just Entered (OnEnter) pulse — zero boilerplate variables needed!",
		"ai state machine fsm 6 states timer enter transition patrol chase attack boss", true, "SMART BLOCK")

	_reg(d, "ai/set_state", "AI: Change State (FSM)", "AI & NavMesh", "exec",
		[
			_pin("in", "", T.EXEC),
			_pin("new_state", "New State", T.STRING, "chase"),
		],
		[_pin("out", "", T.EXEC)],
		[_prop("ignore_if_same", "Ignore If Already In State", "bool", true)], C_AI,
		"Switches the AI State Machine cleanly: updates Previous State, resets State Time to 0, and triggers Just Entered on the next tick!",
		"ai set change state transition fsm switch enter", true, "SMART BLOCK")

	_reg(d, "ai/get_state", "AI: State & Timer Info", "AI & NavMesh", "pure",
		[],
		[
			_pin("state", "Current State", T.STRING),
			_pin("prev_state", "Prev State", T.STRING),
			_pin("time", "State Time (s)", T.FLOAT),
			_pin("is_enter", "Just Entered?", T.BOOL),
		], [], C_AI,
		"Reads the current FSM state, previous state, elapsed seconds in state, and Just Entered flag from anywhere in the graph.",
		"ai get state timer previous enter fsm info")

	_reg(d, "ai/can_see_target", "AI: Can See Target (FOV + LoS)", "AI & NavMesh", "exec",
		[
			_pin("in", "", T.EXEC),
			_pin("range", "Sight Range (m)", T.FLOAT, 16.0),
			_pin("fov_deg", "Vision Cone (deg)", T.FLOAT, 110.0),
			_pin("eye_height", "Eye Height (m)", T.FLOAT, 1.4),
		],
		[
			_pin("seen", "On Seen", T.EXEC),
			_pin("not_seen", "Not Seen", T.EXEC),
			_pin("target", "Target Node", T.NODE),
			_pin("target_pos", "Target Pos", T.VEC3),
			_pin("distance", "Distance", T.FLOAT),
		],
		[
			_prop("target_group", "Target Group", "string", "player"),
			_prop("check_walls", "Check Walls (Raycast)", "bool", true),
		], C_AI,
		"Full stealth perception: checks nearest target in group within Sight Range, Vision Cone FOV, and 3D Line-of-Sight — auto-saves 'last_seen_pos' to AI Memory!",
		"ai vision sight perception fov cone stealth raycast line of sight see player", true, "SMART BLOCK")

	_reg(d, "ai/find_nearest", "AI: Find Nearest In Group", "AI & NavMesh", "exec",
		[
			_pin("in", "", T.EXEC),
			_pin("max_range", "Max Range (m)", T.FLOAT, 30.0),
		],
		[
			_pin("found", "On Found", T.EXEC),
			_pin("none", "None", T.EXEC),
			_pin("target", "Nearest Node", T.NODE),
			_pin("target_pos", "Target Pos", T.VEC3),
			_pin("distance", "Distance", T.FLOAT),
		],
		[_prop("group", "Target Group", "string", "player")], C_AI,
		"Finds the closest Node3D in a Godot Group within Max Range (perfect for multi-player, cover spots, medkits or squad targeting!).",
		"ai find nearest closest target group cover enemy player")

	_reg(d, "ai/move_to_point", "AI: Move To Point (NavMesh)", "AI & NavMesh", "exec",
		[
			_pin("in", "", T.EXEC),
			_pin("delta", "Delta Time", T.FLOAT, 0.016),
			_pin("target_pos", "Destination", T.VEC3, [0.0, 0.0, 0.0]),
			_pin("speed", "Move Speed", T.FLOAT, 4.5),
			_pin("stop_dist", "Arrive Dist", T.FLOAT, 1.2),
		],
		[
			_pin("moving", "Moving", T.EXEC),
			_pin("arrived", "On Arrived", T.EXEC),
			_pin("distance", "Distance", T.FLOAT),
		],
		[
			_prop("agent_path", "NavAgent Node", "string", "NavigationAgent3D"),
			_prop("face_move_dir", "Smooth Turn To Path", "bool", true),
		], C_AI,
		"Navigates via NavMesh to any 3D point (e.g. last_seen_pos or cover), smoothly turns to face movement, and splits into Moving vs On Arrived!",
		"ai move to point navmesh investigate cover waypoint destination", true, "SMART BLOCK")

	_reg(d, "ai/wander", "AI: Wander Random Nav Point", "AI & NavMesh", "exec",
		[
			_pin("in", "", T.EXEC),
			_pin("delta", "Delta Time", T.FLOAT, 0.016),
			_pin("radius", "Wander Radius", T.FLOAT, 8.0),
			_pin("speed", "Walk Speed", T.FLOAT, 2.6),
			_pin("wait_sec", "Pause Time (s)", T.FLOAT, 1.5),
		],
		[
			_pin("out", "", T.EXEC),
			_pin("is_waiting", "Paused?", T.BOOL),
		],
		[_prop("agent_path", "NavAgent Node", "string", "NavigationAgent3D")], C_AI,
		"Natural ambient patrol: picks random points around spawn within Wander Radius, walks via NavMesh, pauses, then picks a new point!",
		"ai wander roam random patrol ambient guard npc navmesh", true, "SMART BLOCK")

	_reg(d, "ai/strafe_keep_dist", "AI: Strafe / Keep Distance", "AI & NavMesh", "exec",
		[
			_pin("in", "", T.EXEC),
			_pin("delta", "Delta Time", T.FLOAT, 0.016),
			_pin("target_pos", "Target Pos", T.VEC3, [0.0, 0.0, 0.0]),
			_pin("ideal_dist", "Ideal Range (m)", T.FLOAT, 9.0),
			_pin("speed", "Move Speed", T.FLOAT, 4.2),
			_pin("strafe_speed", "Strafe Speed", T.FLOAT, 3.0),
		],
		[
			_pin("out", "", T.EXEC),
			_pin("distance", "Distance", T.FLOAT),
			_pin("in_sweet_spot", "In Range?", T.BOOL),
		], [], C_AI,
		"Tactical ranged AI movement: backs away if too close, closes in if too far, strafes sideways around Target Pos, and faces the target!",
		"ai strafe kite keep distance ranged archer shooter flee orbit", true, "SMART BLOCK")

	_reg(d, "ai/turn_toward", "AI: Smooth Turn Toward Point", "AI & NavMesh", "exec",
		[
			_pin("in", "", T.EXEC),
			_pin("delta", "Delta Time", T.FLOAT, 0.016),
			_pin("target_pos", "Target Pos", T.VEC3, [0.0, 0.0, 0.0]),
			_pin("turn_speed", "Turn Speed", T.FLOAT, 8.0),
		],
		[
			_pin("out", "", T.EXEC),
			_pin("is_facing", "Facing Target?", T.BOOL),
		], [], C_AI,
		"Smoothly rotates yaw toward Target Pos and outputs Facing Target? (true within ~12 deg) — ideal before firing or melee lunges!",
		"ai turn face rotate yaw aim target look smooth")

	_reg(d, "ai/weighted_random", "AI: Weighted Random Choice (4)", "AI & NavMesh", "exec",
		[
			_pin("in", "", T.EXEC),
			_pin("w0", "Weight 0", T.FLOAT, 50.0),
			_pin("w1", "Weight 1", T.FLOAT, 30.0),
			_pin("w2", "Weight 2", T.FLOAT, 15.0),
			_pin("w3", "Weight 3", T.FLOAT, 5.0),
		],
		[
			_pin("opt_0", "Option 0", T.EXEC),
			_pin("opt_1", "Option 1", T.EXEC),
			_pin("opt_2", "Option 2", T.EXEC),
			_pin("opt_3", "Option 3", T.EXEC),
		], [], C_AI,
		"Picks 1 of 4 branches using weighted probability (e.g. Boss attack selector: 50% Slash, 30% Dash, 15% AoE, 5% Ultimate!).",
		"ai weighted random choice attack selector boss rng probability branch", true, "SMART BLOCK")

	_reg(d, "ai/memory_set", "AI: Remember Value (Blackboard)", "AI & NavMesh", "exec",
		[
			_pin("in", "", T.EXEC),
			_pin("value", "Value", T.VARIANT, null),
		],
		[_pin("out", "", T.EXEC)],
		[_prop("key", "Memory Key", "string", "last_seen_pos")], C_AI,
		"Stores any position, target, or value in this AI's built-in Blackboard dictionary.",
		"ai memory blackboard remember store set last seen")

	_reg(d, "ai/memory_get", "AI: Recall Memory (Blackboard)", "AI & NavMesh", "pure",
		[_pin("fallback", "Default", T.VARIANT, null)],
		[_pin("value", "Value", T.VARIANT), _pin("has_key", "Known?", T.BOOL)],
		[_prop("key", "Memory Key", "string", "last_seen_pos")], C_AI,
		"Reads a value from this AI's Blackboard (e.g. 'last_seen_pos' auto-saved by AI: Can See Target!).",
		"ai memory blackboard recall get last seen pos")

	# --- Designer components and rule actions (GDScript) ---
	_reg(d, "designer/dash", "Рывок", "Designer", "exec",
		[_pin("in", "", T.EXEC), _pin("distance", "Дистанция", T.FLOAT, 4), _pin("cooldown", "Пауза", T.FLOAT, 0.65), _pin("cost", "Расход", T.FLOAT, 20)],
		[_pin("out", "", T.EXEC)], [], C_MOV, "Рывок с учётом столкновений.", "dash")
	_reg(d, "designer/stamina", "Выносливость", "Designer", "exec",
		[_pin("in", "", T.EXEC), _pin("delta", "Delta", T.FLOAT, 0.016), _pin("maximum", "Запас", T.FLOAT, 100), _pin("regen", "Восстановление", T.FLOAT, 12), _pin("drain", "Расход", T.FLOAT, 18)],
		[_pin("out", "", T.EXEC)], [], C_MOV, "Ограничивает спринт и рывки.", "stamina")
	_reg(d, "designer/inventory", "Инвентарь", "Designer", "exec",
		[_pin("in", "", T.EXEC)], [_pin("out", "", T.EXEC)],
		[_prop("item", "На старте", "string", ""), _prop("count", "Кол-во", "int", 1)], C_GAME, "Хранит количество предметов у этого объекта.", "inventory")
	_reg(d, "designer/visitor", "Игрок внутри зоны", "Designer", "exec",
		[_pin("in", "", T.EXEC)], [_pin("out", "В зоне", T.EXEC), _pin("body", "Игрок", T.NODE)],
		[_prop("group","Группа","string","player")], C_GAME, "Продолжить, если игрок внутри Area3D или Area2D.", "zone interact area")
	_reg(d, "designer/quantity", "Показать количество", "Designer", "exec",
		[_pin("in","",T.EXEC),_pin("target","У кого",T.NODE)], [_pin("out","",T.EXEC)],
		[_prop("item","Предмет","string","key"),_prop("label_path","Надпись","string","")], C_GAME, "Количество предметов на HUD.", "inventory count label")
	_reg(d, "designer/toggle", "Переключить видимость", "Designer", "exec",
		[_pin("in","",T.EXEC)], [_pin("out","",T.EXEC)], [_prop("visible_path","Объект","string",""), _prop("mode","Видимость","enum","toggle",["toggle","show","hide"])],
		C_GAME, "Включить или отключить видимость объекта.", "toggle visibility light")
	_reg(d, "designer/pause", "Пауза с меню", "Designer", "exec",
		[_pin("in","",T.EXEC)], [_pin("out","",T.EXEC)], [],
		C_GAME, "Переключить паузу, показать этот Control и освободить курсор.", "pause resume menu")
	_reg(d, "designer/quit", "Завершить игру", "Designer", "exec",
		[_pin("in","",T.EXEC)], [_pin("out","",T.EXEC)], [], C_GAME, "Закрыть игру.", "quit exit")
	_reg(d, "designer/has_item", "Есть предмет?", "Designer", "pure",
		[_pin("target", "У кого", T.NODE)], [_pin("value", "Есть", T.BOOL)],
		[_prop("item", "Предмет", "string", "red_key"), _prop("minimum","Не меньше","int",1)], C_GAME, "Проверить инвентарь.", "key inventory")
	_reg(d, "designer/item", "Изменить инвентарь", "Designer", "exec",
		[_pin("in", "", T.EXEC), _pin("target", "У кого", T.NODE)], [_pin("out", "", T.EXEC)],
		[_prop("item", "Предмет", "string", "red_key"), _prop("count", "Изменение", "int", 1)], C_GAME, "Положительное число добавляет предмет, отрицательное забирает.", "give remove item")
	_reg(d, "designer/open", "Открыть дверь", "Designer", "exec",
		[_pin("in", "", T.EXEC), _pin("height", "Высота", T.FLOAT, 3.2)], [_pin("out", "", T.EXEC)],
		[_prop("door_path", "Дверь", "string", "")], C_GAME, "Поднять дверь от исходной позиции.", "open door")
	_reg(d, "designer/play", "Проиграть звук", "Designer", "exec",
		[_pin("in", "", T.EXEC)], [_pin("out", "", T.EXEC)], [_prop("audio_path", "Источник", "string", "")],
		C_GAME, "Запустить выбранный AudioStreamPlayer.", "play sound")
	_reg(d, "designer/self", "Этот объект", "Designer", "pure",
		[], [_pin("value", "Объект", T.NODE)], [], C_GAME, "Владелец этого графа.", "actor self")

	# --- GAMEPLAY ---
	_reg(d, "game/register_sliding_door", "Register Sliding Door", "Gameplay", "exec",
		[_pin("in", "", T.EXEC), _pin("radius", "Interaction Radius", T.FLOAT, 3.0)],
		[_pin("out", "", T.EXEC)], [_prop("target_group", "Player Group", "string", "player")], C_GAME,
		"Run on Ready to remember this door's closed position and interaction radius.", "door proximity interaction register")
	_reg(d, "game/toggle_nearest_door", "Toggle Nearest Sliding Door", "Gameplay", "exec",
		[_pin("in", "", T.EXEC), _pin("offset", "Opening Offset", T.VEC3, [0.0, 3.2, 0.0]), _pin("duration", "Duration", T.FLOAT, 0.65)],
		[_pin("out", "", T.EXEC)], [], C_GAME,
		"Toggles this door if its doorway is closest to a player in range. A second press reverses the slide.", "door toggle interact tween nearest")
	_reg(d, "game/pickup_when_near", "Pickup: When Player Near", "Gameplay", "exec",
		[
			_pin("in", "", T.EXEC),
			_pin("radius", "Pickup Radius", T.FLOAT, 1.8),
		],
		[_pin("collected", "On Collected", T.EXEC), _pin("out", "Otherwise", T.EXEC)],
		[_prop("target_group", "Collector Group", "string", "player")], C_GAME,
		"Checks if the player walked within Pickup Radius — fires On Collected!",
		"pickup collect coin crystal trigger proximity distance near", true, "SMART BLOCK")

	_reg(d, "game/health_damage", "Health: Take Damage / Death", "Gameplay", "exec",
		[
			_pin("in", "", T.EXEC),
			_pin("damage", "Damage", T.FLOAT, 25.0),
			_pin("max_hp", "Max HP", T.FLOAT, 100.0),
		],
		[
			_pin("hurt", "On Hurt", T.EXEC),
			_pin("died", "On Died", T.EXEC),
			_pin("hp_left", "HP Left", T.FLOAT),
		], [], C_GAME,
		"Tracks HP automatically! Subtracts Damage, outputs HP Left, and splits into On Hurt vs On Died.",
		"health hp damage hurt die death kill hit points life", true, "SMART BLOCK")

	_reg(d, "phys/raycast_camera", "Physics: Raycast From Camera", "Gameplay", "exec",
		[
			_pin("in", "", T.EXEC),
			_pin("distance", "Max Range (m)", T.FLOAT, 60.0),
		],
		[
			_pin("hit", "On Hit", T.EXEC),
			_pin("miss", "On Miss", T.EXEC),
			_pin("hit_pos", "Hit Point", T.VEC3),
			_pin("hit_node", "Hit Object", T.NODE),
		], [_prop("exclude_self", "Ignore shooter (GD)", "bool", false)], C_GAME,
		"Shoots a 3D ray straight from the center of the active camera — instant hitscan gun or 'Look & Interact'!",
		"raycast shoot gun laser hitscan interact look target physics", true, "SMART BLOCK")

	_reg(d, "scene/spawn_scene", "Spawn: Prefab / Projectile", "Gameplay", "exec",
		[
			_pin("in", "", T.EXEC),
			_pin("pos", "Spawn Pos", T.VEC3, [0.0, 1.0, 0.0]),
			_pin("launch_speed", "Launch Speed", T.FLOAT, 0.0),
		],
		[_pin("out", "", T.EXEC), _pin("spawned", "Spawned Node", T.NODE)],
		[_prop("scene_path", "Scene (.tscn)", "string", "")], C_GAME,
		"Spawns any saved .tscn scene at Spawn Pos (and launches it forward if Launch Speed > 0!).",
		"spawn instantiate prefab bullet projectile particle effect tscn", true, "SMART BLOCK")

	_reg(d, "audio/play_sound", "Audio: Play Sound Effect", "Gameplay", "exec",
		[
			_pin("in", "", T.EXEC),
			_pin("volume_db", "Volume (dB)", T.FLOAT, 0.0),
			_pin("pitch_jitter", "Random Pitch", T.FLOAT, 0.08),
		],
		[_pin("out", "", T.EXEC)],
		[_prop("sound_path", "Audio (.wav/.ogg)", "string", "")], C_GAME,
		"Plays a one-shot sound effect (auto-cleans up when finished) with optional pitch variation.",
		"audio sound sfx play wav ogg music effect", true, "SMART BLOCK")

	_reg(d, "ui/set_label_text", "UI: Set Label Text", "Gameplay", "exec",
		[
			_pin("in", "", T.EXEC),
			_pin("text", "New Text", T.STRING, "Hello!"),
		],
		[_pin("out", "", T.EXEC)],
		[_prop("label_path", "Label Path", "string", "")], C_GAME,
		"Updates the text on any Label node in the scene (for HP, Score, Prompts).",
		"ui hud label text score prompt display")

	_reg(d, "fx/set_shader_param", "Shader: Set Material Parameter", "Gameplay", "exec",
		[
			_pin("in", "", T.EXEC),
			_pin("value", "New Value", T.VARIANT, 0.5),
		],
		[_pin("out", "", T.EXEC)],
		[_prop("mesh_path", "Mesh Path (empty=self)", "string", ""), _prop("param_name", "Shader Param", "string", "dissolve_amount")], C_GAME,
		"Animates any Shader Studio uniform parameter (like dissolve_amount, shield_color, glow) live from gameplay logic!",
		"shader material uniform parameter dissolve glow bridge fx", true, "SMART BLOCK")

	_reg(d, "fx/spawn_vfx", "VFX: Spawn Particle Burst", "Gameplay", "exec",
		[
			_pin("in", "", T.EXEC),
			_pin("pos", "Spawn Pos (0=Self)", T.VEC3, [0.0, 0.0, 0.0]),
		],
		[_pin("out", "", T.EXEC)],
		[_prop("vfx_path", "VFX Prefab (.tscn)", "string", "res://vfx/loot_pop_vfx.tscn"), _prop("use_self_pos", "At My Position", "bool", true)], C_GAME,
		"Spawns a Particle VFX Studio .tscn burst, fires it, and auto-destroys it cleanly when finished!",
		"vfx particle burst explosion sparks spawn effect prefab", true, "SMART BLOCK")

	_reg(d, "fx/tween_punch", "Juice: Scale Punch / Bounce", "Gameplay", "exec",
		[
			_pin("in", "", T.EXEC),
			_pin("scale_boost", "Punch Scale", T.FLOAT, 1.32),
			_pin("duration", "Duration (s)", T.FLOAT, 0.18),
		],
		[_pin("out", "", T.EXEC)], [], C_GAME,
		"Instant snappy squash-and-stretch scale bounce via Tween — makes hits, jumps & buttons feel juicy!",
		"juice tween punch bounce squash stretch scale feel", true, "SMART BLOCK")

	_reg(d, "fx/hit_flash", "Juice: Damage Flash", "Gameplay", "exec",
		[
			_pin("in", "", T.EXEC),
			_pin("duration", "Flash Time (s)", T.FLOAT, 0.12),
		],
		[_pin("out", "", T.EXEC)],
		[_prop("mesh_path", "Mesh Path (empty=self)", "string", "")], C_GAME,
		"Flashes a 3D mesh bright white-hot for a split second on damage — classic arcade/action hit feedback!",
		"juice hit flash white damage blink feedback", true, "SMART BLOCK")

	_reg(d, "cam/fov_kick", "Camera: Smooth FOV Kick", "Camera", "exec",
		[
			_pin("in", "", T.EXEC),
			_pin("delta", "Delta Time", T.FLOAT, 0.016),
			_pin("target_fov", "Target FOV", T.FLOAT, 72.0),
			_pin("speed", "Blend Speed", T.FLOAT, 8.0),
		],
		[_pin("out", "", T.EXEC)], [], C_CAM,
		"Smoothly blends Camera3D FOV (great for sprinting, dashing, nitro boosts, or aiming down sights!).",
		"camera fov zoom sprint dash ads kick smooth", true, "SMART BLOCK")

	_reg(d, "ui/progress_bar", "UI: Smooth Health / Progress Bar", "Gameplay", "exec",
		[
			_pin("in", "", T.EXEC),
			_pin("value", "Value", T.FLOAT, 50.0),
			_pin("max_value", "Max Value", T.FLOAT, 100.0),
		],
		[_pin("out", "", T.EXEC)],
		[_prop("bar_path", "ProgressBar Path", "string", "")], C_GAME,
		"Smoothly tweens any ProgressBar or TextureProgressBar value (instant animated HP / XP bar!).",
		"ui hud health bar progress stamina xp tween", true, "SMART BLOCK")

	_reg(d, "anim/play", "Animation: Play Clip", "Gameplay", "exec",
		[
			_pin("in", "", T.EXEC),
			_pin("speed", "Speed", T.FLOAT, 1.0),
			_pin("blend", "Blend (s)", T.FLOAT, 0.15),
		],
		[_pin("out", "", T.EXEC)],
		[_prop("anim_path", "AnimationPlayer Path", "string", "AnimationPlayer"), _prop("anim_name", "Clip Name", "string", "idle")], C_GAME,
		"Plays an animation clip on AnimationPlayer (skips restarting if already playing!).",
		"animation play clip walk run attack idle blend", true, "SMART BLOCK")

	_reg(d, "anim/stop", "Animation: Stop", "Gameplay", "exec",
		[_pin("in", "", T.EXEC)], [_pin("out", "", T.EXEC)],
		[_prop("anim_path", "AnimationPlayer Path", "string", "AnimationPlayer")], C_GAME,
		"Stops the currently playing AnimationPlayer clip.",
		"animation stop pause cancel")

	_reg(d, "phys/apply_impulse", "Physics: Apply Impulse / Knockback", "Gameplay", "exec",
		[
			_pin("in", "", T.EXEC),
			_pin("target", "Target (empty=self)", T.NODE),
			_pin("impulse", "Impulse Vector", T.VEC3, [0.0, 6.0, -8.0]),
		],
		[_pin("out", "", T.EXEC)], [], C_GAME,
		"Pushes a RigidBody3D (apply_central_impulse) or knocks back a CharacterBody3D (velocity += impulse)!",
		"physics impulse force knockback push explosion launch jump", true, "SMART BLOCK")

	_reg(d, "phys/overlap_sphere", "Physics: Area Blast / Sphere Check", "Gameplay", "exec",
		[
			_pin("in", "", T.EXEC),
			_pin("center", "Center (0=Self)", T.VEC3, [0.0, 0.0, 0.0]),
			_pin("radius", "Blast Radius (m)", T.FLOAT, 5.0),
		],
		[
			_pin("each_body", "For Each Body", T.EXEC),
			_pin("body", "Hit Body", T.NODE),
			_pin("done", "After Blast", T.EXEC),
		],
		[_prop("use_self_pos", "Around My Position", "bool", true)], C_GAME,
		"Finds every physics body inside a 3D sphere and runs 'For Each Body' — instant AoE explosions & shockwaves!",
		"physics overlap sphere blast explosion aoe radius query area", true, "SMART BLOCK")

	_reg(d, "move/topdown_2d_wasd", "2D Player: Top-Down WASD", "Movement", "exec",
		[
			_pin("in", "", T.EXEC),
			_pin("delta", "Delta Time", T.FLOAT, 0.016),
			_pin("speed", "Move Speed (px/s)", T.FLOAT, 280.0),
			_pin("sprint_speed", "Sprint Speed", T.FLOAT, 440.0),
		],
		[_pin("out", "", T.EXEC), _pin("is_moving", "Is Moving?", T.BOOL)],
		[_prop("rotate_to_move", "Rotate Toward Move", "bool", true)], C_MOV,
		"Complete 2D top-down CharacterBody2D movement (WASD + Arrows + Shift Sprint) — zero InputMap setup needed!",
		"2d wasd movement player character topdown rpg move", true, "SMART BLOCK")

	_reg(d, "move/platformer_2d", "2D Player: Platformer + Coyote Jump", "Movement", "exec",
		[
			_pin("in", "", T.EXEC),
			_pin("delta", "Delta Time", T.FLOAT, 0.016),
			_pin("speed", "Run Speed (px/s)", T.FLOAT, 300.0),
			_pin("jump_force", "Jump Force", T.FLOAT, 540.0),
			_pin("gravity", "Gravity", T.FLOAT, 1400.0),
		],
		[_pin("out", "", T.EXEC), _pin("is_moving", "Is Moving?", T.BOOL), _pin("on_floor", "On Ground?", T.BOOL)],
		[_prop("coyote_time", "Coyote Time (s)", "float", 0.12)], C_MOV,
		"Responsive 2D side-scroller CharacterBody2D controller with A/D run, Gravity & forgiving Coyote-Time Jump!",
		"2d platformer side scroller jump coyote gravity mario celeste", true, "SMART BLOCK")

	_reg(d, "audio/play_sound_3d", "Audio: Play 3D Spatial Sound", "Gameplay", "exec",
		[
			_pin("in", "", T.EXEC),
			_pin("pos", "World Pos (0=Self)", T.VEC3, [0.0, 0.0, 0.0]),
			_pin("volume_db", "Volume (dB)", T.FLOAT, 0.0),
		],
		[_pin("out", "", T.EXEC)],
		[_prop("sound_path", "Audio (.wav/.ogg)", "string", ""), _prop("use_self_pos", "At My Position", "bool", true)], C_GAME,
		"Plays a positional 3D sound effect (AudioStreamPlayer3D) that attenuates with distance and auto-cleans up!",
		"audio 3d spatial sound sfx positional distance", true, "SMART BLOCK")

	_reg(d, "phys/raycast_points", "Physics: 3D Line-of-Sight Raycast (A -> B)", "Gameplay", "exec",
		[
			_pin("in", "", T.EXEC),
			_pin("from", "From Pos", T.VEC3, [0.0, 1.0, 0.0]),
			_pin("to", "To Pos", T.VEC3, [0.0, 1.0, -10.0]),
		],
		[
			_pin("hit", "Blocked / Hit", T.EXEC),
			_pin("clear", "Line Clear", T.EXEC),
			_pin("hit_pos", "Hit Point", T.VEC3),
			_pin("hit_node", "Hit Object", T.NODE),
		], [], C_GAME,
		"Casts a 3D ray directly from Point A to Point B — perfect for AI vision / line-of-sight & ground checks!",
		"raycast line of sight los visibility ai check points ground", true, "SMART BLOCK")

	_reg(d, "phys2d/raycast", "Physics 2D: Raycast (A -> B)", "Gameplay", "exec",
		[
			_pin("in", "", T.EXEC),
			_pin("from", "From 2D", T.VEC2, [0.0, 0.0]),
			_pin("to", "To 2D", T.VEC2, [200.0, 0.0]),
		],
		[
			_pin("hit", "On Hit", T.EXEC),
			_pin("miss", "On Miss", T.EXEC),
			_pin("hit_pos", "Hit Point", T.VEC2),
			_pin("hit_node", "Hit Object", T.NODE),
		], [], C_GAME,
		"Casts a 2D physics ray from A to B (instant 2D laser gun, wall sensor or ledge check!).",
		"2d raycast laser shoot wall check physics", true, "SMART BLOCK")

	_reg(d, "cam/camera2d_follow", "Camera 2D: Smooth Follow + Shake", "Camera", "exec",
		[
			_pin("in", "", T.EXEC),
			_pin("delta", "Delta Time", T.FLOAT, 0.016),
			_pin("smoothness", "Smoothness", T.FLOAT, 8.0),
		],
		[_pin("out", "", T.EXEC)],
		[_prop("target_group", "Follow Group", "string", "player")], C_CAM,
		"Smoothly follows the target 2D node (attach to Camera2D) with built-in trauma screen shake!",
		"camera 2d follow smooth shake topdown platformer", true, "SMART BLOCK")

	# --- FLOW & TIMERS ---
	_reg(d, "flow/branch", "If (Condition)", "Flow & Timers", "exec",
		[_pin("in", "", T.EXEC), _pin("cond", "If True?", T.BOOL, true)],
		[_pin("true", "Yes (True)", T.EXEC), _pin("false", "No (False)", T.EXEC)], [], C_FLOW,
		"Splits logic into Yes or No branches based on a True/False check.",
		"if branch condition check bool")
	_reg(d, "flow/wait", "Wait (Delay Seconds)", "Flow & Timers", "exec",
		[_pin("in", "", T.EXEC), _pin("seconds", "Seconds", T.FLOAT, 1.0)],
		[_pin("out", "After Wait", T.EXEC)], [], C_FLOW,
		"Pauses this chain for N seconds, then continues automatically.",
		"wait delay timer sleep pause seconds timeout")
	_reg(d, "flow/cooldown", "Cooldown (Rate Limit)", "Flow & Timers", "exec",
		[_pin("in", "", T.EXEC), _pin("seconds", "Cooldown (s)", T.FLOAT, 0.5)],
		[_pin("out", "Ready", T.EXEC)], [], C_FLOW,
		"Lets execution pass at most once every N seconds (great for shooting & sounds).",
		"cooldown throttle limit rate fire delay")
	_reg(d, "flow/sequence", "Do In Order (Sequence)", "Flow & Timers", "exec",
		[_pin("in", "", T.EXEC)],
		[_pin("then_0", "Step 1", T.EXEC), _pin("then_1", "Step 2", T.EXEC), _pin("then_2", "Step 3", T.EXEC)], [], C_FLOW,
		"Runs Step 1, then Step 2, then Step 3 in clean order.",
		"sequence order steps multi chain")
	_reg(d, "flow/do_once", "Do Only Once", "Flow & Timers", "exec",
		[_pin("in", "", T.EXEC)], [_pin("out", "First Time", T.EXEC)], [], C_FLOW,
		"Runs its output only the very first time execution reaches it.",
		"once single first time trigger")
	_reg(d, "flow/for_loop", "Repeat N Times (For Loop)", "Flow & Timers", "exec",
		[_pin("in", "", T.EXEC), _pin("from", "Start", T.INT, 0), _pin("to", "End", T.INT, 5)],
		[_pin("body", "Each Step", T.EXEC), _pin("index", "Step #", T.INT), _pin("done", "After Loop", T.EXEC)], [], C_FLOW,
		"Repeats a chain of nodes from Start up to End.",
		"for loop repeat iterate count")
	_reg(d, "flow/while_loop", "Repeat While True", "Flow & Timers", "exec",
		[_pin("in", "", T.EXEC), _pin("cond", "While True", T.BOOL, false)],
		[_pin("body", "Each Step", T.EXEC), _pin("done", "After Loop", T.EXEC)], [], C_FLOW,
		"Repeats while Condition remains true (be careful not to loop forever).",
		"while loop repeat", false)
	_reg(d, "flow/return", "Stop Here (Return)", "Flow & Timers", "exec",
		[_pin("in", "", T.EXEC)], [], [], C_FLOW,
		"Stops running the rest of this event immediately.",
		"return stop exit abort")
	_reg(d, "flow/flip_flop", "Flip-Flop (Toggle A / B)", "Flow & Timers", "exec",
		[_pin("in", "", T.EXEC)],
		[_pin("a", "First (A)", T.EXEC), _pin("b", "Second (B)", T.EXEC), _pin("is_a", "Is A?", T.BOOL)], [], C_FLOW,
		"Blueprint classic! Alternates between A and B each time triggered — instant Doors, Flashlights & Toggles!",
		"flip flop toggle alternate switch door light on off", true, "SMART BLOCK")
	_reg(d, "flow/gate", "Gate (Open / Close Flow)", "Flow & Timers", "exec",
		[_pin("enter", "Enter", T.EXEC), _pin("is_open", "Is Open?", T.BOOL, true)],
		[_pin("out", "Passed", T.EXEC)], [], C_FLOW,
		"Only allows execution through when Is Open is true (clean readable lock/guard!).",
		"gate lock pass guard allow enable")
	_reg(d, "flow/switch_int", "Switch on Number (0 / 1 / 2)", "Flow & Timers", "exec",
		[_pin("in", "", T.EXEC), _pin("value", "Number", T.INT, 0)],
		[_pin("case_0", "If 0", T.EXEC), _pin("case_1", "If 1", T.EXEC), _pin("case_2", "If 2", T.EXEC), _pin("default", "Other", T.EXEC)], [], C_FLOW,
		"Clean match/switch branch on whole numbers 0, 1, 2, or Default!",
		"switch match case int number select branch", true, "SMART BLOCK")
	_reg(d, "flow/switch_string", "State Machine (Switch Text)", "Flow & Timers", "exec",
		[_pin("in", "", T.EXEC), _pin("state", "State Name", T.STRING, "idle")],
		[_pin("s0", "State 0", T.EXEC), _pin("s1", "State 1", T.EXEC), _pin("s2", "State 2", T.EXEC), _pin("default", "Other", T.EXEC)],
		[_prop("v0", "State 0", "string", "idle"), _prop("v1", "State 1", "string", "chase"), _prop("v2", "State 2", "string", "attack")], C_FLOW,
		"Visual State Machine! Routes execution to State 0 / 1 / 2 (e.g. idle / chase / attack) cleanly via match/switch!",
		"state machine fsm switch string match ai idle patrol chase attack", true, "SMART BLOCK")
	_reg(d, "flow/repeat_every", "Interval Gate (Every N Sec)", "Flow & Timers", "exec",
		[_pin("in", "", T.EXEC), _pin("delta", "Delta Time", T.FLOAT, 0.016), _pin("interval", "Seconds", T.FLOAT, 1.0)],
		[_pin("out", "On Tick", T.EXEC)], [], C_FLOW,
		"Put inside Every Frame to fire its output cleanly once every N seconds!",
		"interval every seconds timer tick loop periodic")

	# --- LISTS (ARRAYS) & MAPS (DICTIONARIES) ---
	_reg(d, "arr/make", "List: Create Empty Array", "Lists & Maps", "pure",
		[], [_pin("value", "List", T.ARRAY)], [], C_VAR,
		"Creates a new empty List (Array) to hold items, enemies, or waypoints.", "array list new empty collection")
	_reg(d, "arr/push", "List: Add Item (Append)", "Lists & Maps", "exec",
		[_pin("in", "", T.EXEC), _pin("list", "List", T.ARRAY), _pin("item", "Item", T.VARIANT)],
		[_pin("out", "", T.EXEC)], [], C_VAR,
		"Appends an item to the end of a List (Array).", "array list add push append insert")
	_reg(d, "arr/get", "List: Get Item [Index]", "Lists & Maps", "pure",
		[_pin("list", "List", T.ARRAY), _pin("index", "Index", T.INT, 0)],
		[_pin("value", "Item", T.VARIANT)], [], C_VAR,
		"Safely reads item at [Index] from a List (returns null if out of bounds).", "array list get item index read")
	_reg(d, "arr/set", "List: Set Item [Index]", "Lists & Maps", "exec",
		[_pin("in", "", T.EXEC), _pin("list", "List", T.ARRAY), _pin("index", "Index", T.INT, 0), _pin("item", "Value", T.VARIANT)],
		[_pin("out", "", T.EXEC)], [], C_VAR,
		"Replaces item at [Index] in a List (if within bounds).", "array list set write index")
	_reg(d, "arr/size", "List: Count / Length", "Lists & Maps", "pure",
		[_pin("list", "List", T.ARRAY)], [_pin("value", "Count", T.INT)], [], C_VAR,
		"Returns how many items are currently in the List.", "array list size count length")
	_reg(d, "arr/remove", "List: Remove At [Index]", "Lists & Maps", "exec",
		[_pin("in", "", T.EXEC), _pin("list", "List", T.ARRAY), _pin("index", "Index", T.INT, 0)],
		[_pin("out", "", T.EXEC)], [], C_VAR,
		"Removes the item at [Index] from a List.", "array list remove delete pop index")
	_reg(d, "arr/contains", "List: Contains Item?", "Lists & Maps", "pure",
		[_pin("list", "List", T.ARRAY), _pin("item", "Item", T.VARIANT)],
		[_pin("value", "Found?", T.BOOL)], [], C_VAR,
		"Returns True if the List contains this Item.", "array list contains has find search")
	_reg(d, "arr/for_each", "Loop: For Each Item in List", "Lists & Maps", "exec",
		[_pin("in", "", T.EXEC), _pin("list", "List", T.ARRAY)],
		[_pin("body", "For Each", T.EXEC), _pin("item", "Item", T.VARIANT), _pin("index", "Index", T.INT), _pin("done", "After Loop", T.EXEC)], [], C_FLOW,
		"Iterates through every item in any List (Array) — combine with 'Get All Objects in Group'!",
		"for each loop array list iterate every items", true, "SMART BLOCK")
	_reg(d, "dict/make", "Map: Create Empty Dictionary", "Lists & Maps", "pure",
		[], [_pin("value", "Map", T.DICT)], [], C_VAR,
		"Creates a new Key->Value Dictionary for stats, inventory counts, or quests.", "dictionary map table hash new")
	_reg(d, "dict/get", "Map: Get Value [Key]", "Lists & Maps", "pure",
		[_pin("map", "Map", T.DICT), _pin("key", "Key", T.STRING, "gold"), _pin("fallback", "Default", T.VARIANT, 0)],
		[_pin("value", "Value", T.VARIANT)], [], C_VAR,
		"Reads the value stored under Key in a Dictionary (or Default if missing).", "dictionary map get key lookup")
	_reg(d, "dict/set", "Map: Set Value [Key]", "Lists & Maps", "exec",
		[_pin("in", "", T.EXEC), _pin("map", "Map", T.DICT), _pin("key", "Key", T.STRING, "gold"), _pin("value", "Value", T.VARIANT, 10)],
		[_pin("out", "", T.EXEC)], [], C_VAR,
		"Stores a Value under Key in a Dictionary.", "dictionary map set key store write")
	_reg(d, "dict/has", "Map: Has Key?", "Lists & Maps", "pure",
		[_pin("map", "Map", T.DICT), _pin("key", "Key", T.STRING, "gold")],
		[_pin("value", "Exists?", T.BOOL)], [], C_VAR,
		"True if the Dictionary contains this Key.", "dictionary map has contains key")

	# --- VARIABLES ---
	_reg(d, "var/get", "Get Variable", "Variables", "pure",
		[], [_pin("value", "Value", T.VARIANT)],
		[_prop("var_name", "Variable", "var_ref", "")], C_VAR,
		"Reads a Graph Variable defined in the left sidebar.",
		"get read variable property")
	_reg(d, "var/set", "Set Variable", "Variables", "exec",
		[_pin("in", "", T.EXEC), _pin("value", "New Value", T.VARIANT)],
		[_pin("out", "", T.EXEC), _pin("value", "Value", T.VARIANT)],
		[_prop("var_name", "Variable", "var_ref", "")], C_VAR,
		"Stores a new value into a Graph Variable.",
		"set write change store variable")

	# --- VALUES ---
	_reg(d, "val/float", "Number (Decimal)", "Values", "pure",
		[], [_pin("value", "Value", T.FLOAT)], [_prop("value", "Value", "float", 0.0)], C_VAR,
		"A constant decimal number like 3.5.", "float number decimal constant")
	_reg(d, "val/int", "Whole Number (Int)", "Values", "pure",
		[], [_pin("value", "Value", T.INT)], [_prop("value", "Value", "int", 0)], C_VAR,
		"A constant whole number like 10.", "int integer number constant")
	_reg(d, "val/bool", "Yes / No (Bool)", "Values", "pure",
		[], [_pin("value", "Value", T.BOOL)], [_prop("value", "Value", "bool", false)], C_VAR,
		"A True or False constant.", "bool boolean true false")
	_reg(d, "val/string", "Text (String)", "Values", "pure",
		[], [_pin("value", "Text", T.STRING)], [_prop("value", "Value", "string", "")], C_VAR,
		"A piece of text.", "string text message label")
	_reg(d, "val/vec3", "Make 3D Vector", "Values", "pure",
		[_pin("x", "X", T.FLOAT, 0.0), _pin("y", "Y", T.FLOAT, 0.0), _pin("z", "Z", T.FLOAT, 0.0)],
		[_pin("value", "Vec3", T.VEC3)], [], C_VAR,
		"Combines X, Y, Z numbers into a 3D position or direction.", "vector3 xyz make position direction")
	_reg(d, "val/break_vec3", "Split 3D Vector", "Values", "pure",
		[_pin("vec", "Vec3", T.VEC3)],
		[_pin("x", "X", T.FLOAT), _pin("y", "Y", T.FLOAT), _pin("z", "Z", T.FLOAT)], [], C_VAR,
		"Splits a 3D Vector into separate X, Y, Z numbers.", "vector3 break split xyz")
	_reg(d, "val/vec2", "Make 2D Vector", "Values", "pure",
		[_pin("x", "X", T.FLOAT, 0.0), _pin("y", "Y", T.FLOAT, 0.0)],
		[_pin("value", "Vec2", T.VEC2)], [], C_VAR,
		"Combines X and Y into a 2D vector.", "vector2 xy make")
	_reg(d, "val/break_vec2", "Split 2D Vector", "Values", "pure",
		[_pin("vec", "Vec2", T.VEC2)],
		[_pin("x", "X", T.FLOAT), _pin("y", "Y", T.FLOAT)], [], C_VAR,
		"Splits a 2D vector into X and Y.", "vector2 break split xy")

	# --- MATH ---
	_reg(d, "math/add", "Add (+)", "Math", "pure",
		[_pin("a", "A", T.VARIANT, 0.0), _pin("b", "B", T.VARIANT, 0.0)], [_pin("value", "Result", T.VARIANT)], [], C_MATH,
		"Adds A + B (works on numbers and vectors).", "add plus sum +")
	_reg(d, "math/sub", "Subtract (-)", "Math", "pure",
		[_pin("a", "A", T.VARIANT, 0.0), _pin("b", "B", T.VARIANT, 0.0)], [_pin("value", "Result", T.VARIANT)], [], C_MATH,
		"Subtracts A - B.", "subtract minus diff -")
	_reg(d, "math/mul", "Multiply (*)", "Math", "pure",
		[_pin("a", "A", T.VARIANT, 1.0), _pin("b", "B", T.VARIANT, 1.0)], [_pin("value", "Result", T.VARIANT)], [], C_MATH,
		"Multiplies A * B.", "multiply times scale *")
	_reg(d, "math/div", "Divide (/)", "Math", "pure",
		[_pin("a", "A", T.VARIANT, 1.0), _pin("b", "B", T.VARIANT, 1.0)], [_pin("value", "Result", T.VARIANT)], [], C_MATH,
		"Divides A / B.", "divide ratio /")
	_reg(d, "math/lerp", "Smooth Blend (Lerp)", "Math", "pure",
		[_pin("a", "From", T.FLOAT, 0.0), _pin("b", "To", T.FLOAT, 1.0), _pin("t", "Speed (0..1)", T.FLOAT, 0.15)],
		[_pin("value", "Result", T.FLOAT)], [], C_MATH,
		"Smoothly blends a number from A toward B.", "lerp smooth blend interpolate ease")
	_reg(d, "math/clamp", "Keep In Range (Clamp)", "Math", "pure",
		[_pin("x", "Value", T.FLOAT, 0.0), _pin("min", "Min", T.FLOAT, 0.0), _pin("max", "Max", T.FLOAT, 1.0)],
		[_pin("value", "Result", T.FLOAT)], [], C_MATH,
		"Keeps a number safely between Min and Max.", "clamp limit min max range")
	_reg(d, "math/sin", "Wave (Sin)", "Math", "pure",
		[_pin("x", "Angle", T.FLOAT, 0.0)], [_pin("value", "Sin", T.FLOAT)], [], C_MATH,
		"Smooth sine wave between -1 and 1 (great for bobbing & pulsing).", "sin wave oscillate pulse")
	_reg(d, "math/cos", "Wave (Cos)", "Math", "pure",
		[_pin("x", "Angle", T.FLOAT, 0.0)], [_pin("value", "Cos", T.FLOAT)], [], C_MATH,
		"Smooth cosine wave between -1 and 1.", "cos wave circle orbit")
	_reg(d, "math/atan2", "Angle From Direction (Atan2)", "Math", "pure",
		[_pin("y", "Y", T.FLOAT, 0.0), _pin("x", "X", T.FLOAT, 1.0)], [_pin("value", "Rad", T.FLOAT)], [], C_MATH,
		"Turns an X/Y direction into a rotation angle in radians.", "atan2 angle direction yaw", false)
	_reg(d, "math/lerp_angle", "Smooth Turn Angle", "Math", "pure",
		[_pin("from", "From", T.FLOAT, 0.0), _pin("to", "To", T.FLOAT, 0.0), _pin("t", "Speed", T.FLOAT, 0.15)],
		[_pin("value", "Rad", T.FLOAT)], [], C_MATH,
		"Smoothly rotates an angle without 360-degree snapping.", "lerp angle turn rotate smooth", false)
	_reg(d, "math/vec3_normalize", "Direction Only (Normalize)", "Math/Vector3", "pure",
		[_pin("v", "Vec3", T.VEC3)], [_pin("value", "Unit", T.VEC3)], [], C_MATH,
		"Shrinks a 3D vector to length 1 while keeping its direction.", "normalize unit direction vec3")
	_reg(d, "math/vec3_length", "Vector Length", "Math/Vector3", "pure",
		[_pin("v", "Vec3", T.VEC3)], [_pin("value", "Length", T.FLOAT)], [], C_MATH,
		"Measures how long (or fast) a 3D vector is.", "length magnitude speed vec3")
	_reg(d, "math/vec3_distance", "Distance Between 2 Points", "Math/Vector3", "pure",
		[_pin("a", "Point A", T.VEC3), _pin("b", "Point B", T.VEC3)], [_pin("value", "Meters", T.FLOAT)], [], C_MATH,
		"Measures distance in meters between two 3D points.", "distance near range between vec3")
	_reg(d, "math/vec3_lerp", "Smooth 3D Move (Lerp)", "Math/Vector3", "pure",
		[_pin("a", "From", T.VEC3), _pin("b", "To", T.VEC3), _pin("t", "Speed (0..1)", T.FLOAT, 0.1)],
		[_pin("value", "Result", T.VEC3)], [], C_MATH,
		"Smoothly glides a 3D position from A toward B.", "lerp smooth glide position vec3")
	_reg(d, "math/vec3_dot", "Vector3 Dot Product", "Math/Vector3", "pure",
		[_pin("a", "A", T.VEC3), _pin("b", "B", T.VEC3)], [_pin("value", "Dot", T.FLOAT)], [], C_MATH,
		"Measures alignment between two 3D directions (1 = same way, 0 = 90 deg, -1 = opposite).", "dot product angle facing vec3")
	_reg(d, "math/vec3_cross", "Vector3 Cross Product", "Math/Vector3", "pure",
		[_pin("a", "A", T.VEC3), _pin("b", "B", T.VEC3)], [_pin("value", "Cross", T.VEC3)], [], C_MATH,
		"Computes a 3D vector perpendicular to both A and B.", "cross product perpendicular normal vec3")

	_reg(d, "math/random_float", "Random Decimal (Min..Max)", "Math", "pure",
		[_pin("min", "Min", T.FLOAT, 0.0), _pin("max", "Max", T.FLOAT, 1.0)], [_pin("value", "Random", T.FLOAT)], [], C_MATH,
		"Picks a random decimal number between Min and Max.", "random range float chance rng")
	_reg(d, "math/random_int", "Random Whole Number (Min..Max)", "Math", "pure",
		[_pin("min", "Min", T.INT, 1), _pin("max", "Max", T.INT, 6)], [_pin("value", "Random", T.INT)], [], C_MATH,
		"Rolls a random whole number from Min to Max (inclusive — great for dice & loot tables!).", "random int dice roll rng")
	_reg(d, "math/abs", "Positive Only (Abs)", "Math", "pure",
		[_pin("x", "Value", T.FLOAT, 0.0)], [_pin("value", "|X|", T.FLOAT)], [], C_MATH,
		"Removes minus sign (turns -5 into 5).", "abs absolute positive magnitude")
	_reg(d, "math/min", "Smaller Of Two (Min)", "Math", "pure",
		[_pin("a", "A", T.FLOAT, 0.0), _pin("b", "B", T.FLOAT, 1.0)], [_pin("value", "Min", T.FLOAT)], [], C_MATH,
		"Returns whichever of A or B is smaller.", "min minimum smallest lower")
	_reg(d, "math/max", "Larger Of Two (Max)", "Math", "pure",
		[_pin("a", "A", T.FLOAT, 0.0), _pin("b", "B", T.FLOAT, 1.0)], [_pin("value", "Max", T.FLOAT)], [], C_MATH,
		"Returns whichever of A or B is larger.", "max maximum largest higher")
	_reg(d, "math/round", "Round / Floor / Ceil", "Math", "pure",
		[_pin("x", "Value", T.FLOAT, 0.0)], [_pin("value", "Rounded", T.FLOAT)],
		[_prop("mode", "Mode", "enum", "round", ["round", "floor", "ceil"])], C_MATH,
		"Rounds a decimal to the nearest, lower (floor), or upper (ceil) whole number.", "round floor ceil snap whole")
	_reg(d, "math/mod", "Remainder / Wrap (Mod)", "Math", "pure",
		[_pin("a", "Value", T.FLOAT, 5.0), _pin("b", "Divisor", T.FLOAT, 3.0)], [_pin("value", "Mod", T.FLOAT)], [], C_MATH,
		"Returns the positive remainder of A divided by B (great for wrapping loops & timers).", "mod modulo remainder wrap fposmod")
	_reg(d, "str/concat", "Join Text (A + B)", "Values", "pure",
		[_pin("a", "Text A", T.STRING, "HP: "), _pin("b", "Text B", T.STRING, "100")], [_pin("value", "Combined", T.STRING)], [], C_VAR,
		"Joins two pieces of text (or text + any number!) for HUD Labels and debug prints.", "string concat join format text label hud")
	_reg(d, "str/length", "Text: Length", "Values", "pure",
		[_pin("text", "Text", T.STRING, "")], [_pin("value", "Chars", T.INT)], [], C_VAR,
		"Returns the number of characters in a String.", "string length chars size")
	_reg(d, "str/contains", "Text: Contains?", "Values", "pure",
		[_pin("text", "Text", T.STRING, ""), _pin("sub", "Search", T.STRING, "")], [_pin("value", "Found?", T.BOOL)], [], C_VAR,
		"True if Text contains Search.", "string contains search match find")
	_reg(d, "str/replace", "Text: Replace", "Values", "pure",
		[_pin("text", "Text", T.STRING, ""), _pin("from", "Find", T.STRING, ""), _pin("to", "Replace With", T.STRING, "")],
		[_pin("value", "Result", T.STRING)], [], C_VAR,
		"Replaces all occurrences of Find with Replace With.", "string replace substitute format")
	_reg(d, "str/case", "Text: Upper / Lowercase", "Values", "pure",
		[_pin("text", "Text", T.STRING, "")], [_pin("value", "Result", T.STRING)],
		[_prop("mode", "Case", "enum", "upper", ["upper", "lower"])], C_VAR,
		"Converts text to UPPERCASE or lowercase.", "string upper lower case")

	_reg(d, "math/pow", "Power (A ^ B)", "Math", "pure",
		[_pin("a", "Base", T.FLOAT, 2.0), _pin("b", "Exp", T.FLOAT, 2.0)], [_pin("value", "Result", T.FLOAT)], [], C_MATH,
		"Raises Base to the power of Exp.", "power pow exponent")
	_reg(d, "math/sqrt", "Square Root (Sqrt)", "Math", "pure",
		[_pin("x", "Value", T.FLOAT, 4.0)], [_pin("value", "Sqrt", T.FLOAT)], [], C_MATH,
		"Safe square root of max(0, X).", "sqrt root")
	_reg(d, "math/sign", "Sign (-1 / 0 / +1)", "Math", "pure",
		[_pin("x", "Value", T.FLOAT, 0.0)], [_pin("value", "Sign", T.FLOAT)], [], C_MATH,
		"Returns -1 for negative, 0 for zero, +1 for positive.", "sign direction positive negative")
	_reg(d, "math/deg_to_rad", "Degrees -> Radians", "Math", "pure",
		[_pin("deg", "Degrees", T.FLOAT, 90.0)], [_pin("value", "Radians", T.FLOAT)], [], C_MATH,
		"Converts degrees (0..360) into radians for Godot rotation!", "deg rad degrees radians angle")
	_reg(d, "math/rad_to_deg", "Radians -> Degrees", "Math", "pure",
		[_pin("rad", "Radians", T.FLOAT, 1.57)], [_pin("value", "Degrees", T.FLOAT)], [], C_MATH,
		"Converts radians into human-friendly degrees.", "rad deg radians degrees angle")
	_reg(d, "math/remap", "Remap Range", "Math", "pure",
		[_pin("x", "Value", T.FLOAT, 0.5), _pin("in_min", "In Min", T.FLOAT, 0.0), _pin("in_max", "In Max", T.FLOAT, 1.0), _pin("out_min", "Out Min", T.FLOAT, 0.0), _pin("out_max", "Out Max", T.FLOAT, 100.0)],
		[_pin("value", "Mapped", T.FLOAT)], [], C_MATH,
		"Maps a number smoothly from one range to another (e.g. speed 0..10 -> FOV 60..85!).", "remap map range convert scale")
	_reg(d, "math/move_toward", "Step Toward (Move Toward)", "Math", "pure",
		[_pin("from", "Current", T.FLOAT, 0.0), _pin("to", "Target", T.FLOAT, 10.0), _pin("step", "Max Step", T.FLOAT, 1.0)],
		[_pin("value", "Next", T.FLOAT)], [], C_MATH,
		"Moves Current toward Target by at most Max Step without overshooting (perfect for acceleration & friction!).", "move toward accelerate friction approach")

	# --- MATH / VECTOR2 ---
	_reg(d, "math/vec2_normalize", "2D Direction (Normalize)", "Math/Vector2", "pure",
		[_pin("v", "Vec2", T.VEC2)], [_pin("value", "Unit", T.VEC2)], [], C_MATH,
		"Scales a 2D vector to length 1.", "vec2 normalize direction 2d")
	_reg(d, "math/vec2_length", "2D Vector Length", "Math/Vector2", "pure",
		[_pin("v", "Vec2", T.VEC2)], [_pin("value", "Length", T.FLOAT)], [], C_MATH,
		"Measures the length of a 2D vector.", "vec2 length speed magnitude 2d")
	_reg(d, "math/vec2_distance", "2D Distance Between Points", "Math/Vector2", "pure",
		[_pin("a", "Point A", T.VEC2), _pin("b", "Point B", T.VEC2)], [_pin("value", "Pixels", T.FLOAT)], [], C_MATH,
		"Measures pixel distance between two 2D points.", "vec2 distance range 2d")
	_reg(d, "math/vec2_lerp", "2D Smooth Move (Lerp)", "Math/Vector2", "pure",
		[_pin("a", "From", T.VEC2), _pin("b", "To", T.VEC2), _pin("t", "Speed (0..1)", T.FLOAT, 0.15)],
		[_pin("value", "Result", T.VEC2)], [], C_MATH,
		"Smoothly interpolates a 2D vector from A toward B.", "vec2 lerp smooth 2d")

	# --- LOGIC & COMPARE ---
	_reg(d, "logic/compare", "Compare (A ? B)", "Logic", "pure",
		[_pin("a", "A", T.VARIANT, 0.0), _pin("b", "B", T.VARIANT, 0.0)], [_pin("value", "Is True?", T.BOOL)],
		[_prop("op", "Operator", "enum", ">", ["==", "!=", "<", "<=", ">", ">="])], C_MATH,
		"Compares two values (>, <, ==, !=) and outputs Yes/No.", "compare equal greater less > < ==")
	_reg(d, "logic/and", "Both True (And)", "Logic", "pure",
		[_pin("a", "A", T.BOOL, false), _pin("b", "B", T.BOOL, false)], [_pin("value", "Result", T.BOOL)], [], C_MATH,
		"True only when both A and B are true.", "and && both")
	_reg(d, "logic/or", "Either True (Or)", "Logic", "pure",
		[_pin("a", "A", T.BOOL, false), _pin("b", "B", T.BOOL, false)], [_pin("value", "Result", T.BOOL)], [], C_MATH,
		"True when either A or B is true.", "or || either")
	_reg(d, "logic/not", "Flip Yes/No (Not)", "Logic", "pure",
		[_pin("a", "A", T.BOOL, false)], [_pin("value", "Result", T.BOOL)], [], C_MATH,
		"Turns True into False and False into True.", "not ! invert flip")
	_reg(d, "logic/select", "Pick A or B (Select)", "Logic", "pure",
		[_pin("cond", "Use A?", T.BOOL, true), _pin("on_true", "If Yes (A)", T.VARIANT, 1.0), _pin("on_false", "If No (B)", T.VARIANT, 0.0)],
		[_pin("value", "Picked", T.VARIANT)], [], C_MATH,
		"Outputs value A when True, or value B when False.", "select ternary pick choose switch")
	_reg(d, "logic/is_type", "Logic: Is Class / Type?", "Logic", "pure",
		[_pin("target", "Object / Resource", T.VARIANT)], [_pin("value", "Matches?", T.BOOL)],
		[_prop("type_name", "Class / class_name", "string", "CharacterBody3D")], C_FLOW,
		"Checks whether an object or resource is a Godot class or custom class_name (e.g. CharacterBody3D, WeaponData)!",
		"is class type class_name isinstance check cast", true, "SMART BLOCK")

	# --- RESOURCES (.tres / PackedScene / Custom Data!) ---
	_reg(d, "res/load", "Resource: Load Asset (.tres / .tscn / .png)", "Resources", "pure",
		[_pin("path", "Resource Path", T.STRING, "res://resources/weapon.tres")],
		[_pin("resource", "Resource", T.RESOURCE)], [], C_VAR,
		"Loads any Godot Resource (.tres data, PackedScene, Texture2D, AudioStream, Material) safely from disk!",
		"resource load tres tscn asset file data texture sound", true, "SMART BLOCK")
	_reg(d, "res/save", "Resource: Save To Disk (.tres)", "Resources", "exec",
		[_pin("in", "", T.EXEC), _pin("resource", "Resource", T.RESOURCE), _pin("path", "Save Path", T.STRING, "user://save_data.tres")],
		[_pin("out", "", T.EXEC), _pin("ok", "Saved?", T.BOOL)], [], C_VAR,
		"Saves any custom Resource (stats, inventory, RPG profile) directly to disk as a native Godot .tres file!",
		"resource save tres disk persist export data", true, "SMART BLOCK")
	_reg(d, "res/duplicate", "Resource: Unique Copy (Duplicate)", "Resources", "pure",
		[_pin("resource", "Resource", T.RESOURCE)],
		[_pin("value", "Unique Copy", T.RESOURCE)],
		[_prop("deep", "Deep Copy", "bool", true)], C_VAR,
		"Clones a Resource so modifying its stats or material affects ONLY this instance!",
		"resource duplicate clone copy unique instance")
	_reg(d, "res/get_prop", "Resource: Get Field / Property", "Resources", "pure",
		[_pin("resource", "Resource / Object", T.RESOURCE), _pin("fallback", "Default", T.VARIANT, 0)],
		[_pin("value", "Value", T.VARIANT)],
		[_prop("prop_name", "Field Name", "string", "damage")], C_VAR,
		"Reads any exported field (e.g. damage, max_hp, weapon_name, icon) from an attached Resource (.tres)!",
		"resource get property field read stats weapon item tres", true, "SMART BLOCK")
	_reg(d, "res/set_prop", "Resource: Set Field / Property", "Resources", "exec",
		[_pin("in", "", T.EXEC), _pin("resource", "Resource / Object", T.RESOURCE), _pin("value", "New Value", T.VARIANT, 10)],
		[_pin("out", "", T.EXEC)],
		[_prop("prop_name", "Field Name", "string", "damage")], C_VAR,
		"Updates any field on a Resource or Object at runtime (combine with Duplicate for per-enemy stats!).",
		"resource set property field write stats weapon item tres", true, "SMART BLOCK")
	_reg(d, "scene/spawn_packed", "Scene: Spawn PackedScene Variable", "Resources", "exec",
		[_pin("in", "", T.EXEC), _pin("scene", "PackedScene", T.PACKED_SCENE), _pin("pos", "Spawn Pos (3D)", T.VEC3, [0.0, 0.0, 0.0])],
		[_pin("out", "", T.EXEC), _pin("spawned", "Spawned Node", T.NODE)], [], C_UTIL,
		"Spawns any Inspector-assigned PackedScene variable (e.g. bullet_prefab or weapon.projectile_scene) into the active scene!",
		"spawn packedscene prefab instantiate variable bullet enemy", true, "SMART BLOCK")

	# --- INPUT ---
	_reg(d, "input/is_action_pressed", "Is Key Held?", "Input", "pure",
		[], [_pin("value", "Held", T.BOOL)], [_prop("action", "Action", "string", "ui_accept")], C_INP,
		"True as long as the player holds this action down (e.g. sprint).", "input key held down pressed")
	_reg(d, "input/is_action_just_pressed", "Was Key Just Pressed?", "Input", "pure",
		[], [_pin("value", "Just Pressed", T.BOOL)], [_prop("action", "Action", "string", "jump")], C_INP,
		"True on the single frame the player presses this key (e.g. jump).", "input key just pressed tap jump")
	_reg(d, "input/get_axis", "Get Left/Right Axis", "Input", "pure",
		[], [_pin("value", "Axis (-1..1)", T.FLOAT)],
		[_prop("negative", "Negative", "string", "move_left"), _prop("positive", "Positive", "string", "move_right")], C_INP,
		"Returns -1, 0, or +1 from two opposing keys.", "input axis steer horizontal")
	_reg(d, "input/get_vector", "Get WASD Stick (2D)", "Input", "pure",
		[], [_pin("value", "Move 2D", T.VEC2)], [
			_prop("neg_x", "Left", "string", "move_left"),
			_prop("pos_x", "Right", "string", "move_right"),
			_prop("neg_y", "Forward", "string", "move_forward"),
			_prop("pos_y", "Back", "string", "move_back"),
		], C_INP,
		"Reads 4 directional keys (WASD / Stick) as a normalized 2D vector.", "input wasd stick movement vector")
	_reg(d, "input/set_mouse_mode", "Mouse: Lock / Unlock Cursor", "Input", "exec",
		[_pin("in", "", T.EXEC)], [_pin("out", "", T.EXEC)],
		[_prop("mode", "Cursor Mode", "enum", "captured", ["captured", "visible", "hidden", "confined"])], C_INP,
		"Locks the mouse cursor for FPS games (Captured) or unlocks it for Pause Menus (Visible)!",
		"mouse cursor lock capture unlock hide fps menu", true, "SMART BLOCK")
	_reg(d, "input/get_mouse_pos", "Get Mouse Screen Pos (2D)", "Input", "pure",
		[], [_pin("value", "Mouse 2D", T.VEC2)], [], C_INP,
		"Gets the current mouse cursor position inside the viewport.", "mouse cursor position 2d screen aim")

	# --- 3D TRANSFORM ---
	_reg(d, "node3d/get_position", "Get My Position", "3D Transform", "pure",
		[], [_pin("value", "Position", T.VEC3)], [], C_ACT,
		"Gets this object's local 3D position.", "position location where get")
	_reg(d, "node3d/set_position", "Set My Position", "3D Transform", "exec",
		[_pin("in", "", T.EXEC), _pin("pos", "Position", T.VEC3)], [_pin("out", "", T.EXEC)], [], C_ACT,
		"Teleports or moves this object to a local 3D position.", "position teleport move set")
	_reg(d, "node3d/get_global_position", "Get World Position", "3D Transform", "pure",
		[], [_pin("value", "World Pos", T.VEC3)], [], C_ACT,
		"Gets this object's position in world space.", "global world position")
	_reg(d, "node3d/get_rotation_y", "Get Facing Angle (Y)", "3D Transform", "pure",
		[], [_pin("value", "Yaw (rad)", T.FLOAT)], [], C_ACT,
		"Gets the horizontal facing angle in radians.", "rotation yaw angle facing")
	_reg(d, "node3d/set_rotation_y", "Set Facing Angle (Y)", "3D Transform", "exec",
		[_pin("in", "", T.EXEC), _pin("angle", "Yaw (rad)", T.FLOAT, 0.0)], [_pin("out", "", T.EXEC)], [], C_ACT,
		"Sets the horizontal facing angle in radians.", "rotation yaw angle turn")
	_reg(d, "node3d/rotate_y", "Spin Horizontally (Y)", "3D Transform", "exec",
		[_pin("in", "", T.EXEC), _pin("angle", "Delta Rad", T.FLOAT, 0.0)], [_pin("out", "", T.EXEC)], [], C_ACT,
		"Rotates around the vertical Y axis by Delta radians.", "spin rotate turn y")
	_reg(d, "node3d/rotate_x", "Tilt Up/Down (X)", "3D Transform", "exec",
		[_pin("in", "", T.EXEC), _pin("angle", "Delta Rad", T.FLOAT, 0.0)], [_pin("out", "", T.EXEC)], [], C_ACT,
		"Tilts around the X axis (pitch).", "tilt pitch rotate x")
	_reg(d, "node3d/translate", "Move By Offset", "3D Transform", "exec",
		[_pin("in", "", T.EXEC), _pin("offset", "Offset", T.VEC3)], [_pin("out", "", T.EXEC)], [], C_ACT,
		"Moves this object by a local 3D offset.", "translate shift move offset")
	_reg(d, "node3d/get_scale", "Get My 3D Scale", "3D Transform", "pure",
		[], [_pin("value", "Scale", T.VEC3)], [], C_ACT, "Gets this 3D object's current scale.", "scale size 3d get")
	_reg(d, "node3d/set_scale", "Set My 3D Scale", "3D Transform", "exec",
		[_pin("in", "", T.EXEC), _pin("scale", "Scale", T.VEC3, [1.0, 1.0, 1.0])], [_pin("out", "", T.EXEC)], [], C_ACT,
		"Sets this 3D object's scale.", "scale size 3d set")
	_reg(d, "node3d/get_forward", "Get Forward Direction (-Z)", "3D Transform", "pure",
		[], [_pin("value", "Forward", T.VEC3)], [], C_ACT,
		"Returns the world-space forward direction vector this 3D object is facing!", "forward dir facing z basis aim")
	_reg(d, "node3d/get_right", "Get Right Direction (+X)", "3D Transform", "pure",
		[], [_pin("value", "Right", T.VEC3)], [], C_ACT,
		"Returns the world-space right direction vector of this 3D object.", "right dir strafe x basis")
	_reg(d, "node3d/look_at_smooth", "3D: Smooth Rotate Toward Point", "3D Transform", "exec",
		[_pin("in", "", T.EXEC), _pin("delta", "Delta Time", T.FLOAT, 0.016), _pin("target", "Target Pos", T.VEC3), _pin("speed", "Turn Speed", T.FLOAT, 8.0)],
		[_pin("out", "", T.EXEC)], [], C_ACT,
		"Smoothly rotates this 3D object horizontally (yaw) to face Target Pos — great for turrets & enemies!",
		"look at smooth rotate face turret enemy yaw 3d", true, "SMART BLOCK")

	# --- 2D TRANSFORM ---
	_reg(d, "node2d/get_pos", "2D: Get My Position", "2D Transform", "pure",
		[], [_pin("value", "Pos 2D", T.VEC2)], [], C_ACT, "Gets this Node2D's local position.", "2d position get")
	_reg(d, "node2d/set_pos", "2D: Set My Position", "2D Transform", "exec",
		[_pin("in", "", T.EXEC), _pin("pos", "Pos 2D", T.VEC2)], [_pin("out", "", T.EXEC)], [], C_ACT,
		"Sets this Node2D's local position.", "2d position set teleport")
	_reg(d, "node2d/look_at_mouse", "2D: Aim / Look At Mouse", "2D Transform", "exec",
		[_pin("in", "", T.EXEC)], [_pin("out", "", T.EXEC)], [], C_ACT,
		"Rotates this 2D character or gun directly toward the mouse cursor!", "2d look aim mouse cursor turret gun rotate", true, "SMART BLOCK")

	# --- CHARACTER BODY 3D ---
	_reg(d, "body3d/get_velocity", "Get Body Velocity", "CharacterBody3D", "pure",
		[], [_pin("value", "Velocity", T.VEC3)], [], C_ACT,
		"Reads current CharacterBody3D velocity.", "velocity speed body")
	_reg(d, "body3d/set_velocity", "Set Body Velocity", "CharacterBody3D", "exec",
		[_pin("in", "", T.EXEC), _pin("vel", "Velocity", T.VEC3)], [_pin("out", "", T.EXEC)], [], C_ACT,
		"Sets CharacterBody3D velocity before Move And Slide.", "velocity speed set body")
	_reg(d, "body3d/is_on_floor", "Is Touching Ground?", "CharacterBody3D", "pure",
		[], [_pin("value", "On Ground", T.BOOL)], [], C_ACT,
		"True when the character is standing on the floor (for jumping).", "floor ground landed jump")
	_reg(d, "body3d/move_and_slide", "Move & Collide (Slide)", "CharacterBody3D", "exec",
		[_pin("in", "", T.EXEC)], [_pin("out", "", T.EXEC), _pin("collided", "Hit Wall?", T.BOOL)], [], C_ACT,
		"Applies velocity and slides smoothly along walls and floors.", "move slide physics collide")

	# --- SCENE & UTILITY ---
	_reg(d, "scene/get_node", "Get Child / Node", "Scene", "pure",
		[], [_pin("value", "Node", T.NODE)], [_prop("path", "Node Path", "string", "")], C_UTIL,
		"Finds another node in the scene tree by path.", "get node find child")
	_reg(d, "scene/queue_free", "Destroy Self", "Scene", "exec",
		[_pin("in", "", T.EXEC)], [_pin("out", "", T.EXEC)], [], C_UTIL,
		"Safely deletes this object from the scene (queue_free).", "destroy delete remove kill despawn queue_free")
	_reg(d, "scene/set_visible", "Show / Hide Object", "Scene", "exec",
		[_pin("in", "", T.EXEC), _pin("visible", "Visible", T.BOOL, true)], [_pin("out", "", T.EXEC)], [], C_UTIL,
		"Shows or hides this object visually.", "show hide visible toggle")
	_reg(d, "scene/call_group", "Trigger Group Event", "Scene", "exec",
		[_pin("in", "", T.EXEC), _pin("arg", "Value", T.VARIANT, 1)], [_pin("out", "", T.EXEC)],
		[_prop("group", "Target Group", "string", "game_manager"), _prop("method", "Event Name", "string", "on_crystal_collected")], C_UTIL,
		"Calls a named event on all nodes in a group (e.g. trigger camera shake or add score!).",
		"call group broadcast event notify score shake")
	_reg(d, "scene/call_node_method", "Call Method on Object", "Scene", "exec",
		[_pin("in", "", T.EXEC), _pin("target", "Target Object", T.NODE), _pin("arg", "Arg", T.VARIANT, 25.0)],
		[_pin("out", "", T.EXEC)],
		[_prop("method", "Method Name", "string", "take_damage")], C_UTIL,
		"Safely calls a method on any Node (e.g. call take_damage on Raycast Hit Object or Area Entered Body!).",
		"call method node object target damage interact invoke", true, "SMART BLOCK")
	_reg(d, "scene/is_in_group", "Is Object In Group?", "Scene", "pure",
		[_pin("target", "Object", T.NODE)], [_pin("value", "In Group?", T.BOOL)],
		[_prop("group", "Group Name", "string", "player")], C_UTIL,
		"Checks if a Node belongs to a group (e.g. check if the body entering an Area is 'player'!).",
		"group check tag player enemy filter area")
	_reg(d, "scene/emit_signal", "Emit Custom Signal", "Scene", "exec",
		[_pin("in", "", T.EXEC), _pin("arg", "Value", T.VARIANT, 0)],
		[_pin("out", "", T.EXEC)],
		[_prop("signal_name", "Signal Name", "string", "on_triggered")], C_UTIL,
		"Declares a native Godot signal on this script and emits it with a value!",
		"signal emit event broadcast custom notify")
	_reg(d, "scene/change_scene", "Load / Change Level", "Scene", "exec",
		[_pin("in", "", T.EXEC)], [_pin("out", "", T.EXEC)],
		[_prop("scene_path", "Scene (.tscn)", "string", "res://scenes/main.tscn")], C_UTIL,
		"Switches to another Godot level or menu .tscn scene.",
		"scene change load level menu transition")
	_reg(d, "scene/reload_scene", "Restart Current Level", "Scene", "exec",
		[_pin("in", "", T.EXEC)], [_pin("out", "", T.EXEC)], [], C_UTIL,
		"Reloads the currently active scene from scratch (instant retry / respawn!).",
		"reload restart retry respawn reset level scene")
	_reg(d, "scene/set_time_scale", "Slow-Mo / Pause Time", "Scene", "exec",
		[_pin("in", "", T.EXEC), _pin("scale", "Time Speed (1=Normal)", T.FLOAT, 0.25)],
		[_pin("out", "", T.EXEC)],
		[_prop("pause_tree", "Hard Pause Tree", "bool", false)], C_UTIL,
		"Changes Engine.time_scale for cinematic hit-stop / slow-motion (or pauses the entire SceneTree!).",
		"slowmo slow motion time scale pause hitstop bullet time", true, "SMART BLOCK")
	_reg(d, "scene/save_value", "Save Game Data (Disk)", "Scene", "exec",
		[_pin("in", "", T.EXEC), _pin("value", "Value", T.VARIANT, 0)],
		[_pin("out", "", T.EXEC), _pin("ok", "Saved?", T.BOOL)],
		[_prop("section", "Category", "string", "player"), _prop("key", "Key Name", "string", "high_score")], C_UTIL,
		"Saves any number, text, or bool permanently to user://savegame.cfg!",
		"save disk configfile persist high score checkpoint data", true, "SMART BLOCK")
	_reg(d, "scene/load_value", "Load Game Data (Disk)", "Scene", "pure",
		[_pin("fallback", "Default If Empty", T.VARIANT, 0)],
		[_pin("value", "Loaded Value", T.VARIANT)],
		[_prop("section", "Category", "string", "player"), _prop("key", "Key Name", "string", "high_score")], C_UTIL,
		"Reads a saved value from user://savegame.cfg (returns Default If Empty on first launch).",
		"load disk configfile persist high score checkpoint data", true, "SMART BLOCK")
	_reg(d, "scene/get_nodes_in_group", "Get All Objects in Group (List)", "Scene", "pure",
		[], [_pin("value", "Objects", T.ARRAY)],
		[_prop("group", "Group Name", "string", "enemies")], C_UTIL,
		"Returns a List (Array) of all nodes in a group — wire straight into 'For Each Item in List'!",
		"get nodes group array list enemies all", true, "SMART BLOCK")
	_reg(d, "scene/add_to_group", "Add Object To Group", "Scene", "exec",
		[_pin("in", "", T.EXEC)], [_pin("out", "", T.EXEC)],
		[_prop("group", "Group Name", "string", "enemies")], C_UTIL,
		"Tags this object into a Godot group at runtime.", "add group tag register")
	_reg(d, "scene/tween_move", "Tween: Smooth Move To Pos", "Scene", "exec",
		[_pin("in", "", T.EXEC), _pin("target_pos", "Target Pos (3D)", T.VEC3, [0.0, 3.0, 0.0]), _pin("duration", "Duration (s)", T.FLOAT, 0.8)],
		[_pin("out", "", T.EXEC)], [], C_UTIL,
		"Smoothly animates this object's position to Target Pos via Tween — instant Doors, Lifts & Moving Platforms!",
		"tween move glide animate door lift platform smooth", true, "SMART BLOCK")
	_reg(d, "scene/tween_fade", "Tween: Smooth Fade UI / Sprite", "Scene", "exec",
		[_pin("in", "", T.EXEC), _pin("target_alpha", "Target Alpha (0..1)", T.FLOAT, 0.0), _pin("duration", "Duration (s)", T.FLOAT, 0.4)],
		[_pin("out", "", T.EXEC)], [], C_UTIL,
		"Smoothly fades any 2D Sprite or UI Control opacity (modulate:a) in or out via Tween!",
		"tween fade alpha opacity modulate ui sprite smooth", true, "SMART BLOCK")
	_reg(d, "util/print", "Print Debug Message", "Utility", "exec",
		[_pin("in", "", T.EXEC), _pin("text", "Message", T.STRING, "Hello!")], [_pin("out", "", T.EXEC)], [], C_UTIL,
		"Prints a message to Godot's Output panel for debugging.", "print log debug message console")
	_reg(d, "util/reroute", "• Reroute (Data)", "Utility", "pure",
		[_pin("in", "", T.VARIANT, 0.0)], [_pin("out", "", T.VARIANT)], [], C_FLOW,
		"Compact pass-through dot to bend and organize data wires cleanly.", "reroute dot bend wire clean")
	_reg(d, "flow/reroute", "• Reroute (Exec)", "Flow & Timers", "exec",
		[_pin("in", "", T.EXEC)], [_pin("out", "", T.EXEC)], [], C_FLOW,
		"Compact pass-through dot to bend execution (▶) wires cleanly.", "reroute dot bend flow wire clean")
	_reg(d, "util/code_expr", "Raw Code Expression (Pro)", "Utility", "pure",
		[_pin("a", "a", T.VARIANT, 0.0), _pin("b", "b", T.VARIANT, 0.0)], [_pin("value", "Result", T.VARIANT)],
		[_prop("code", "Expr", "string", "a + b")], C_UTIL,
		"Pro escape hatch: inline a raw code expression using {a} and {b}.", "code raw expression inline", false)
	_reg(d, "util/code_stmt", "Raw Code Statement (Pro)", "Utility", "exec",
		[_pin("in", "", T.EXEC), _pin("a", "a", T.VARIANT, 0.0), _pin("b", "b", T.VARIANT, 0.0)], [_pin("out", "", T.EXEC)],
		[_prop("code", "Code", "string", "pass")], C_UTIL,
		"Pro escape hatch: emit raw statements using {a} and {b}.", "code raw statement inline", false)

	# === FUNCTIONS & SUBGRAPHS (v7.0 Pro Blueprint Parity!) ===
	var C_FN := Color(0.24, 0.56, 0.78)
	var FN_TYPES := ["void", "float", "int", "bool", "String", "Vector2", "Vector3", "Variant"]
	var FN_ARG_TYPES := ["float", "int", "bool", "String", "Vector2", "Vector3", "Variant"]
	_reg(d, "fn/define", "★ Define Function (Typed Entry)", "Functions & SubGraphs", "event",
		[], [_pin("out", "", T.EXEC), _pin("a", "Arg A", T.VARIANT), _pin("b", "Arg B", T.VARIANT), _pin("c", "Arg C", T.VARIANT)],
		[
			_prop("func_name", "Function Name", "string", "calc_damage"),
			_prop("return_type", "Return Type", "enum", "float", FN_TYPES),
			_prop("a_type", "Arg A Type", "enum", "float", FN_ARG_TYPES),
			_prop("b_type", "Arg B Type", "enum", "float", FN_ARG_TYPES),
			_prop("c_type", "Arg C Type", "enum", "Variant", FN_ARG_TYPES),
		], C_FN,
		"Declares a reusable typed function with up to 3 inputs (A, B, C) and a Return value — callable locally or as an external SubGraph!",
		"function define method subgraph macro reusable def", true, "SUBGRAPH")
	_reg(d, "fn/return", "↩ Return Value (Exit Function)", "Functions & SubGraphs", "exec",
		[_pin("in", "", T.EXEC), _pin("value", "Return Value", T.VARIANT, 0.0)], [],
		[_prop("has_value", "Return Value?", "bool", true)], C_FN,
		"Returns a value from the current Define Function block and exits the function.",
		"return exit function result value output", true, "SUBGRAPH")
	_reg(d, "fn/call", "⚡ Call Function (Exec)", "Functions & SubGraphs", "exec",
		[_pin("in", "", T.EXEC), _pin("a", "Arg A", T.VARIANT, 0.0), _pin("b", "Arg B", T.VARIANT, 0.0), _pin("c", "Arg C", T.VARIANT, 0.0)],
		[_pin("out", "", T.EXEC), _pin("result", "Result", T.VARIANT)],
		[_prop("func_name", "Function Name", "string", "calc_damage")], C_FN,
		"Calls a local Define Function with arguments A, B, C and outputs its Return Value.",
		"call function invoke method local subgraph", true, "SUBGRAPH")
	_reg(d, "fn/call_pure", "⚡ Pure Function Call (Inline)", "Functions & SubGraphs", "pure",
		[_pin("a", "Arg A", T.VARIANT, 0.0), _pin("b", "Arg B", T.VARIANT, 0.0), _pin("c", "Arg C", T.VARIANT, 0.0)],
		[_pin("result", "Result", T.VARIANT)],
		[_prop("func_name", "Function Name", "string", "calc_damage")], C_FN,
		"Pure Blueprint-style function call — wire directly into math, conditions, or labels with no ▶ exec wire needed!",
		"call pure function inline math expression subgraph", true, "SUBGRAPH")
	_reg(d, "fn/subgraph", "★ SubGraph: Call External Graph (.nfg.json)", "Functions & SubGraphs", "exec",
		[_pin("in", "", T.EXEC), _pin("a", "Arg A", T.VARIANT, 0.0), _pin("b", "Arg B", T.VARIANT, 0.0), _pin("c", "Arg C", T.VARIANT, 0.0)],
		[_pin("out", "", T.EXEC), _pin("result", "Result", T.VARIANT)],
		[_prop("graph_path", "SubGraph (.nfg.json)", "string", "res://graphs/sub_damage.nfg.json"), _prop("entry_func", "Entry Function (Blank=First)", "string", "")], C_FN,
		"Inlines a reusable external .nfg.json SubGraph directly into compiled GDScript / C# / C++ with ZERO runtime overhead!",
		"subgraph external macro module reusable library include", true, "SUBGRAPH")

	_static_defs = d
	return _static_defs

static func get_dynamic_classdb_defs(base_class: String) -> Dictionary:
	if _dynamic_cache.has(base_class):
		return _dynamic_cache[base_class]
	var d := {}
	if not ClassDB.class_exists(base_class):
		_dynamic_cache[base_class] = d
		return d

	var C_DYN := Color(0.24, 0.34, 0.52)
	var seen_methods := {}
	var methods := ClassDB.class_get_method_list(base_class, false)
	for m in methods:
		var mname: String = str(m.get("name", ""))
		if mname.is_empty() or mname.begins_with("_") or seen_methods.has(mname):
			continue
		var flags: int = int(m.get("flags", 0))
		if (flags & METHOD_FLAG_VIRTUAL) != 0 or (flags & METHOD_FLAG_VARARG) != 0:
			continue
		var args: Array = m.get("args", [])
		if args.size() > 4:
			continue
		var has_unsupported_arg := false
		for a in args:
			var vt: int = int(a.get("type", TYPE_NIL))
			if vt not in [TYPE_NIL, TYPE_BOOL, TYPE_INT, TYPE_FLOAT, TYPE_STRING, TYPE_STRING_NAME, TYPE_VECTOR2, TYPE_VECTOR3, TYPE_COLOR, TYPE_NODE_PATH, TYPE_ARRAY, TYPE_DICTIONARY, TYPE_OBJECT]:
				has_unsupported_arg = true
				break
		if has_unsupported_arg:
			continue
		seen_methods[mname] = true
		var ret_info: Dictionary = m.get("return", {})
		var ret_type := T.godot_variant_type_to_nf(int(ret_info.get("type", TYPE_NIL)))
		var has_ret: bool = int(ret_info.get("type", TYPE_NIL)) != TYPE_NIL
		var is_const: bool = (flags & METHOD_FLAG_CONST) != 0

		var in_pins: Array = []
		var out_pins: Array = []
		var kind := "dynamic_call"
		if is_const and has_ret:
			kind = "dynamic_pure"
		else:
			in_pins.append(_pin("in", "", T.EXEC))
			out_pins.append(_pin("out", "", T.EXEC))

		for a in args:
			var aname := str(a.get("name", "arg"))
			var atype := T.godot_variant_type_to_nf(int(a.get("type", TYPE_NIL)))
			in_pins.append(_pin(aname, aname, atype))

		if has_ret:
			out_pins.append(_pin("return", "Return", ret_type))

		var node_id := "classdb/%s.%s" % [base_class, mname]
		d[node_id] = {
			"id": node_id,
			"title": "%s.%s()" % [base_class, mname],
			"category": "Engine API (%s)" % base_class,
			"kind": kind,
			"class_name_ref": base_class,
			"method_name": mname,
			"inputs": in_pins,
			"outputs": out_pins,
			"props": [],
			"color": C_DYN,
			"desc": "Native Godot %s.%s() method discovered live from ClassDB." % [base_class, mname],
			"keywords": "%s %s api engine classdb" % [base_class, mname],
			"beginner": false,
			"badge": "API",
		}

	_dynamic_cache[base_class] = d
	return d

static func get_all_defs(base_class: String = "Node3D", include_pro: bool = true) -> Dictionary:
	var combined := {}
	var sd := get_static_defs()
	for k in sd:
		var def: Dictionary = sd[k]
		if include_pro or bool(def.get("beginner", true)):
			combined[k] = def
	if include_pro:
		var dyn := get_dynamic_classdb_defs(base_class)
		for k in dyn:
			combined[k] = dyn[k]
	return combined

static func get_def(node_type: String, base_class: String = "Node3D") -> Dictionary:
	var sd := get_static_defs()
	if sd.has(node_type):
		return sd[node_type]
	var dyn := get_dynamic_classdb_defs(base_class)
	if dyn.has(node_type):
		return dyn[node_type]
	if node_type.begins_with("classdb/"):
		var rest := node_type.substr(8)
		var dot := rest.find(".")
		if dot > 0:
			var cls := rest.substr(0, dot)
			var other := get_dynamic_classdb_defs(cls)
			if other.has(node_type):
				return other[node_type]
	return {}

## Returns the first compatible port name on `def` for Smart Context Drop auto-wiring.
## If `need_input` is true, looks for an input pin accepting `dragged_type`.
## Otherwise looks for an output pin producing a type compatible with `dragged_type`.
static func find_compatible_port(def: Dictionary, dragged_type: String, need_input: bool) -> String:
	var pins: Array = def.get("inputs", []) if need_input else def.get("outputs", [])
	# Prefer exact type match first
	for p in pins:
		if str(p.type) == dragged_type:
			return str(p.name)
	# Fall back to any compatible type
	for p in pins:
		var pt := str(p.type)
		var ok := T.are_types_compatible(dragged_type, pt) if need_input else T.are_types_compatible(pt, dragged_type)
		if ok:
			return str(p.name)
	return ""

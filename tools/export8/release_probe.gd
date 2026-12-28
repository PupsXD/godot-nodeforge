extends Node3D
## Runs inside the exported release, using normal input, physics and Area3D signals.
## No editor classes, graph JSON, or NodeForge runtime are available here.

@onready var player: CharacterBody3D = $Player
var frames := 0
var hp_at_start := 0.0
var origin := Vector3.ZERO
var entered := 0

func _ready() -> void:
	if not OS.has_feature("windows") or not OS.has_feature("x86_64") or OS.has_feature("editor"):
		_fail("Expected the exported Windows x86_64 runtime")
		return
	if DirAccess.dir_exists_absolute("res://addons/nodeforge") or DirAccess.dir_exists_absolute("res://graphs"):
		_fail("Runtime project unexpectedly contains editor sources")
		return
	if not player.has_method("take_damage") or not player.is_in_group("player"):
		_fail("Player behavior or persistent player group missing from release")
		return
	hp_at_start = float(player.get("_nf_hp"))
	if not is_equal_approx(hp_at_start, 100.0):
		_fail("Unexpected starting health: %s" % hp_at_start)
		return
	origin = player.position
	$Trap.body_entered.connect(_on_body_entered)
	Input.action_press("move_forward")

func _on_body_entered(body: Node) -> void:
	if body == player:
		entered += 1

func _physics_process(_delta: float) -> void:
	frames += 1
	var distance := origin.z - player.position.z
	var hp := float(player.get("_nf_hp"))
	if distance > 4.0:
		Input.action_release("move_forward")
		if entered != 1 or not is_equal_approx(hp, 75.0):
			_fail("Trap signal or damage incorrect: entered=%d hp=%s" % [entered, hp])
			return
		print("EXPORTED_GAME_OK hp=100->75 entered=", entered, " moved=", snappedf(distance, 0.01), "m frames=", frames)
		set_physics_process(false)
		get_tree().quit(0)
	elif frames >= 240:
		_fail("No forward movement through trap within four seconds; distance=%s hp=%s" % [distance, hp])

func _fail(reason: String) -> void:
	set_physics_process(false)
	Input.action_release("move_forward")
	printerr("EXPORTED_GAME_FAIL ", reason)
	get_tree().quit(1)

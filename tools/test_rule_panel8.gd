extends SceneTree
const RulePanel = preload("res://addons/nodeforge/designer/rule_panel.gd")
const Rules = preload("res://addons/nodeforge/designer/rules.gd")
const Graph = preload("res://addons/nodeforge/core/graph_model.gd")

var count := 0
var failed := 0
var captured := {}

func expect(ok: bool, label: String) -> void:
	count += 1
	if not ok:
		failed += 1
		push_error(label)

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var scene := Node3D.new()
	root.add_child(scene)
	var area := Area3D.new()
	area.name = "DoorZone"
	scene.add_child(area)
	var door := MeshInstance3D.new()
	door.name = "Door"
	scene.add_child(door)
	var hint := Label.new()
	hint.name = "Hint"
	scene.add_child(hint)
	var audio := AudioStreamPlayer3D.new()
	audio.name = "DoorSound"
	scene.add_child(audio)
	var g = Graph.create_default("Gate", "Area3D")
	var panel := RulePanel.new()
	panel.bind_graph(g, area)
	root.add_child(panel)
	panel.size = Vector2(670, 400)
	panel.rule_requested.connect(func(next): captured = next)
	for i in 30:
		var extra := Node3D.new()
		extra.name = "Room%d" % i
		scene.add_child(extra)
	panel._door_example()
	var choice = panel._branches.yes.get_child(0)
	var filter = choice.get_node("Filter")
	filter.text = "door"
	filter.text_changed.emit("door")
	expect(filter.visible and choice.get_node("Target").item_count<=3, "target search handles large scenes")
	filter.clear()
	filter.text_changed.emit("")
	panel._send()
	expect(captured.get("when") == "enter" and captured.get("value") == "red_key", "Door example uses zone and inventory condition")
	if not captured.is_empty():
		expect(captured.yes.size() == 3 and captured.yes[0].path == "../Door" and captured.yes[1].path == "../DoorSound" and captured.yes[2].kind == "take", "Auto-selected paths and key removal")
		expect(captured.no.size() == 1 and captured.no[0].path == "../Hint", "Else branch targets a Label")
		var result := Rules.build(g, captured)
		expect(result.ok, "Public spec compiles into ordinary graph blocks: %s" % str(result))
	var first = panel._branches.yes.get_child(0)
	first.get_node("Down").pressed.emit()
	panel._send()
	expect(captured.yes[0].kind=="sound" and captured.yes[1].path=="../Door","reorder actions without losing targets")
	first.get_node("Up").pressed.emit()
	expect(first.get_index()==0 and first.get_node("Up").disabled,"first action cannot move out of bounds")
	var sound := panel._branches.yes.get_child(1).get_node("Target") as OptionButton
	expect(sound.item_count == 2, "Sound picker excludes nonaudio nodes")
	sound.select(0)
	panel._condition_value.text = "blue_key"
	panel.bind_graph(g, area)
	panel._send()
	expect(captured.get("value") == "blue_key" and captured.yes.size() == 2, "Refresh preserves a form and omitted sound")
	var row = panel._branches.yes.get_child(1)
	row.get_child(-1).pressed.emit()
	expect(panel._branches.yes.get_child_count() == 2, "Row deletion updates the branch")
	panel._add_row("yes", "wait", "0,5")
	panel._send()
	expect(captured.yes.back().value == "0.5", "Multiple actions retain order and decimal input")
	panel.bind_graph(g, null)
	captured = {}
	panel._send()
	expect(panel._scene_hint.visible and captured.is_empty() and panel._status.visible, "Missing host requires a valid scene target")
	panel.bind_graph(Graph.create_default("Other", "Node"), null)
	expect(not panel._door.visible and panel._when.is_item_disabled(0), "unavailable events disabled for a plain node")
	panel._send()
	expect(captured.get("when") == "start" and captured.no.is_empty(), "A different graph starts a fresh rule")
	panel.free()
	scene.free()
	print("NodeForge visual rules: %d/%d checks passed" % [count - failed,count])
	quit(0 if failed == 0 else 1)

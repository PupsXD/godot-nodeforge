extends SceneTree
const Graph = preload("res://addons/nodeforge/core/graph_model.gd")
const Rules = preload("res://addons/nodeforge/designer/rules.gd")
const Compiler = preload("res://addons/nodeforge/core/compiler.gd")
const RulePanel = preload("res://addons/nodeforge/designer/rule_panel.gd")
var total := 0
var failed := 0

func expect(ok: bool, label: String):
	total += 1
	if not ok:
		failed += 1
		push_error(label)

func generate(base: String, data: Dictionary) -> GDScript:
	var g = Graph.new()
	g.base_class = base
	var res := Rules.build(g,data)
	expect(res.ok,"build rule " + str(res))
	var output := Compiler.compile_graph(g)
	var script := GDScript.new()
	script.source_code = output.code
	expect(output.ok and script.reload()==OK,"compile " + str(output.errors))
	return script

func _initialize():
	run.call_deferred()

func run():
	var room := Node3D.new()
	root.add_child(room)
	var label := Label.new()
	label.name = "Count"
	room.add_child(label)
	var lamp := SpotLight3D.new()
	lamp.name = "Lamp"
	room.add_child(lamp)
	var area := Area3D.new()
	var hero := CharacterBody3D.new()
	hero.add_to_group("player")
	hero.position.x = 6
	for collision in [area,hero]:
		var shape := CollisionShape3D.new()
		shape.shape = SphereShape3D.new()
		collision.add_child(shape)
	room.add_child(hero)
	var rule := {"when":"interact","action":"interact","condition":"item","value":"key","minimum":2,
		"yes":[{"kind":"toggle","path":"../Lamp"},{"kind":"quantity","value":"key","path":"../Count"}],
		"no":[{"kind":"text","value":"locked","path":"../Count"}]}
	area.set_script(generate("Area3D",rule))
	room.add_child(area)
	hero.set_meta("_nf_items",{"key":1})
	if not InputMap.has_action("interact"): InputMap.add_action("interact")
	var event := InputEventAction.new()
	event.action = "interact"
	event.pressed = true
	for frame in 4: await physics_frame
	area.call("_unhandled_input",event)
	expect(label.text.is_empty(),"ignore remote interaction")
	hero.position.x = 0
	for frame in 4: await physics_frame
	area.call("_unhandled_input",event)
	expect(label.text=="locked" and lamp.visible,"threshold rejects a single item")
	hero.set_meta("_nf_items",{"key":2})
	area.call("_unhandled_input",event)
	expect(label.text=="2" and not lamp.visible,"interactor owns the counted inventory")
	var panel = RulePanel.new()
	room.add_child(panel)
	var graph = Graph.new()
	graph.base_class = "Area3D"
	panel.bind_graph(graph,area)
	panel.edit_rule(2,rule)
	expect(panel._input_action.visible and panel._minimum.visible and panel._minimum.value==2,"restore interaction and quantity")
	expect(panel._candidates("scene").has("res://scenes/main.tscn"), "list project scenes")
	generate("Control",{"when":"press","action":"ui_cancel","yes":[{"kind":"pause"}]})
	generate("Button",{"when":"click","yes":[{"kind":"scene","path":"res://scenes/main.tscn"}]})
	generate("Node",{"when":"start","yes":[{"kind":"animation","path":"Clip","value":"enter"},{"kind":"retry"}]})
	var leave := generate("Node",{"when":"press","action":"ui_cancel","yes":[{"kind":"quit"}]})
	var cam_graph = Graph.new()
	cam_graph.base_class = "Camera3D"
	expect(Rules.Mechanics.add(cam_graph,"fps_look").ok,"add camera look")
	var cam_script := GDScript.new()
	cam_script.source_code = Compiler.compile_graph(cam_graph).code
	expect(cam_script.reload()==OK,"compile camera look")
	var eyes := Camera3D.new()
	eyes.set_script(cam_script)
	hero.add_child(eyes)
	eyes.set("sensitivity",0.005)
	var motion := InputEventMouseMotion.new()
	motion.relative = Vector2(1800,0)
	motion.screen_relative = Vector2(60,0)
	eyes.call("_unhandled_input",motion)
	expect(is_equal_approx(hero.rotation.y,-0.3),"live sensitivity ignores viewport stretch")
	var wait_script := generate("Node",{"when":"start","yes":[{"kind":"wait","value":"1"}]})
	expect(wait_script.source_code.contains(", false).timeout"),"Designer waits pause with the game")
	# Exercise the generated quit action last. A paused tree must still exit,
	# and the scheduled quit must survive the menu being removed.
	var menu := Node.new()
	menu.set_script(leave)
	room.add_child(menu)
	var channels := [AudioStreamPlayer.new(), AudioStreamPlayer2D.new(), AudioStreamPlayer3D.new()]
	for channel in channels:
		channel.stream = AudioStreamGenerator.new()
		menu.add_child(channel)
		channel.play()
	# Start the mixer before pausing even when the editor catches up on
	# several physics ticks in its first frame.
	await create_timer(0.5).timeout
	expect(channels.all(func(c): return c.playing), "test streams started")
	paused = true
	await process_frame
	event.action = "ui_cancel"
	menu.call("_unhandled_input",event)
	expect(channels.all(func(c): return not c.playing), "quit stops active audio in a paused menu")
	room.free()
	print("QUEST ",total-failed,"/",total)
	if failed:
		quit(1)
		return
	await create_timer(2.0, true, false, true).timeout
	push_error("Quit action did not exit")
	quit(1)

extends SceneTree
## Integrated editor, native code generation and execution. Requires a disposable QA project.
const Shell = preload("res://addons/nodeforge/editor/studio_shell.gd")
const Graph = preload("res://addons/nodeforge/core/graph_model.gd")
const Compiler = preload("res://addons/nodeforge/core/compiler.gd")
const Mechanics = preload("res://addons/nodeforge/designer/mechanics.gd")
const Validator = preload("res://addons/nodeforge/core/graph_validator.gd")
var failures := 0
var checks := 0

func _initialize():
	call_deferred("run")

func check(ok: bool, label: String):
	checks += 1
	if not ok:
		failures += 1
		push_error(label)

func run():
	if not str(ProjectSettings.get_setting("application/config/name")).begins_with("NodeForge8QA"):
		quit(2)
		return
	var scene := Node3D.new()
	root.add_child(scene)
	var hero := CharacterBody3D.new()
	hero.name = "Hero"
	scene.add_child(hero)
	var area := Area3D.new()
	area.name = "DoorZone"
	scene.add_child(area)
	var door := Node3D.new()
	door.name = "Door"
	door.position = Vector3(6,0,1)
	scene.add_child(door)
	var hint := Label.new()
	hint.name = "Hint"
	scene.add_child(hint)
	var shell = Shell.new()
	root.add_child(shell)
	shell.switch_tab(3)
	var d = shell.designer
	var ed = shell.logic_editor
	check(d._save.disabled and not d._catalog.visible,"unselected scene does not offer edits on an unrelated graph")
	d._edit_without_host()
	check(not d._save.disabled and d._catalog.visible,"explicit graph-only mode")
	hero.name = "Лесной Герой"
	d.bind_host(hero)
	check(ed.current_graph.source_path.get_file().begins_with("lesnoy_geroy_behavior"), "Russian object names produce readable paths")
	hero.name = "Hero"
	shell.set_anchors_preset(Control.PRESET_TOP_LEFT)
	shell.size = Vector2(640, 480)
	for frame in 4: await process_frame
	check(d.size.x <= 640 and d._save.get_global_rect().end.x <= 640, "compact toolbar keeps attach visible")
	shell.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	d._filter_catalog("WASD, бег")
	check(d._available.get_children().filter(func(row): return row.visible).size() == 1, "search matches movement details")
	d._filter_catalog("no matches")
	check(d._no_results.visible, "empty search gives feedback")
	d._start_player()
	check(ed.current_graph.designer.parts.size()==2 and not d._no_results.visible, "starter adds movement and health")
	d._undo_pressed(false)
	check(ed.current_graph.nodes.is_empty(), "starter rolls back in a single undo")
	d.add_mechanic("movement")
	d.add_mechanic("health")
	d._undo_pressed(false)
	check(Mechanics.find(ed.current_graph,"game/health_damage").is_empty(), "undo removes entire part")
	d._undo_pressed(true)
	for key in ["inventory", "stamina", "dash", "shooting"]:
		d.add_mechanic(key)
	var g = ed.current_graph
	check(g.designer.get("parts",[]).size() == 6, "six mechanics in same document")
	check(g.nodes.filter(func(n): return n.type == "event/physics_process").size() == 1, "shared physics event")
	check(d._installed.get_child_count()==6, "movement is not listed twice as an FPS controller")
	var before: Dictionary = g.to_dict()
	d.add_mechanic("health")
	check(g.to_dict() == before, "duplicate mechanic is non-destructive")
	d.add_rule({"when":"start", "yes":[{"kind":"give","value":"red_key"}]})
	check(g.nodes.filter(func(n): return n.type == "event/ready").size() == 1, "one ready method")
	d._set_defaults({"speed":9.0})
	check(g.find_variable("speed").default == 9.0, "change default")
	d.save()
	if not hero.get_script():
		push_error(ed.last_error)
		quit(1)
		return
	check(hero.has_method("take_damage") and hero.has_method("_physics_process"),"attach combined graph")
	d._set_instance({"speed":10.0})
	check(hero.get("speed") == 10.0 and g.find_variable("speed").default == 9.0, "instance override")
	check(hero.call("_nf_preview","apply",[{"speed":12.0}]) and hero.get("speed")==12.0, "live preview applies numeric exports")
	check(not hero.call("_nf_preview","apply",[{"speed":17,"position":1}]) and hero.get("speed")==12.0, "reject a mixed invalid batch without applying")
	var saved = Graph.load_from_file(g.source_path)
	check(saved != null and saved.find_variable("speed").default == 9.0 and saved.designer.parts.size()==7,"reopen and preserve schema")
	check(not Compiler.compile_graph(g,"csharp").ok, "no silent translation of Designer-only nodes")
	hero.request_ready()
	scene.remove_child(hero)
	scene.add_child(hero)
	check(hero.get_meta("_nf_items",{}).get("red_key",0) == 1, "give item on ready")
	d.bind_host(area)
	shell.on_live_debug_hit(g.source_path,1,true,{})
	check(ed.current_graph != g,"background breakpoint cannot redirect Designer edits")
	d._tabs.current_tab = 1
	d._rules._door_example()
	d._rules._send()
	check(ed.current_graph.designer.get("parts",[]).size()==1, "visual rule to graph")
	var before_edit: int = ed.current_graph.nodes.size()
	d._rules._branches.no.get_child(0).get_node("Value").text = "Нужен ключ!"
	d._rules._send()
	check(ed.current_graph.nodes.size() == before_edit and ed.current_graph.designer.parts.size()==1,"edit rule without duplicating branches")
	d.save()
	if not area.get_script():
		push_error(ed.last_error)
		quit(1)
		return
	area.request_ready()
	scene.remove_child(area)
	scene.add_child(area)
	area.body_entered.emit(hero)
	await create_timer(0.55).timeout
	check(door.position.is_equal_approx(Vector3(6,3.2,1)), "door opens relative to initial position")
	check(hero.get_meta("_nf_items",{}).get("red_key",-1)==0, "one key consumed")
	area.body_entered.emit(hero)
	check(hint.text=="Нужен ключ!", "else branch displays edited message")
	var reloaded = Graph.load_from_file(ed.current_graph.source_path)
	var frame: int = reloaded.designer.parts[0].frame
	var fork = Graph.new()
	fork.apply_dict(reloaded.to_dict())
	Mechanics.find(fork,"designer/open").props.door_path = "../Moved"
	check(not Mechanics.remove(fork,frame).ok, "manual edits protected")
	check(Mechanics.remove(reloaded,frame).ok and reloaded.nodes.is_empty(),"isolated rule removable after reopen")
	d.bind_host(hero)
	check(ed.current_graph == g,"reselecting hero returns to correct graph")
	d.assign_player(hero)
	check(hero.is_in_group("player"), "fix missing player membership")
	d._tabs.current_tab = 3
	d._observe(g.source_path,1,"/root/World/Hero","test")
	check(d._log.item_count==1 and d._log.get_item_text(0).ends_with("test"),"why timeline")
	for recipe in Mechanics.CATALOG:
		var test = Graph.new()
		test.base_class = Mechanics.CATALOG[recipe][1]
		var result := Mechanics.add(test,recipe)
		check(result.ok,recipe + " insertion · " + str(result))
		var code := Compiler.compile_graph(test)
		var sample := GDScript.new()
		sample.source_code = code.code
		check(code.ok and sample.reload()==OK,recipe + " compiles · " + str(code.errors))
	await process_frame
	shell.free()
	scene.free()
	print("DESIGNER_8 ", checks-failures,"/",checks)
	quit(0 if failures==0 else 1)

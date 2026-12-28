extends SceneTree

const Balance = preload("res://addons/nodeforge/designer/balance_panel.gd")
const Store = preload("res://addons/nodeforge/designer/balance_store.gd")
const Model = preload("res://addons/nodeforge/core/graph_model.gd")

var checks := 0
var failures := 0
var requests := {}
var path := "user://nodeforge-test-balance-%s.json" % ResourceUID.create_id()

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(message)

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var panel := Balance.new()
	panel.library.path = path
	var host := Node.new()
	root.add_child(host)
	var graph = Model.create_default("Баланс", "Node")
	graph.add_variable("max_hp", "int", 100, true)
	graph.add_variable("move_speed", "float", 4.8, true)
	graph.add_variable("damage", "float", 25, true)
	graph.add_variable("hidden", "float", 2, false)
	graph.add_variable("flag", "bool", false, true)
	panel.bind_graph(graph, host)
	root.add_child(panel)
	panel.size = Vector2(660, 400)
	await process_frame
	check(panel._fields.size() == 3 and not panel._fields.has("hidden"), "Shows only exported numeric fields")
	check(panel._fields.max_hp.check.text == "Запас здоровья", "Uses Russian labels")
	check(panel.library.rows.size() == 3 and not FileAccess.file_exists(path), "Library starts with editable examples without creating files")
	check(panel._comparison.columns == 4 and panel._comparison.get_root().get_child_count() == 3, "All parameter columns visible")
	panel._filter.select(3)
	panel._compare()
	check(panel._comparison.get_root().get_child_count() == 1 and panel._comparison.get_root().get_child(0).get_text(1) == "25.0", "Category filter")
	panel._fold.button_pressed = false
	check(not panel._comparison.visible and not panel._filter.visible, "collapse comparison with category filter")
	panel._fold.button_pressed = true
	check(panel._comparison.visible and panel._filter.visible, "resume comparison without clearing values")
	panel._filter.select(0)
	panel._compare()
	panel.apply_requested.connect(func(v): requests.graph = v)
	panel.instance_requested.connect(func(v): requests.instance = v)
	panel.preview_requested.connect(func(v): requests.preview = v)
	var row = panel._presets.get_root().get_child(1)
	row.select(0)
	check(panel._fields.move_speed.check.button_pressed and not panel._fields.max_hp.check.button_pressed, "Enemy preset selects only matching variables")
	panel._graph_button.pressed.emit()
	check(requests.get("graph") == {"move_speed": 4.8}, "Graph update emits matching values only")
	panel._fields.max_hp.input.text = "125"
	panel._fields.max_hp.input.text_changed.emit("125")
	panel._fields.move_speed.input.text = "6,25"
	panel._instance_button.pressed.emit()
	panel._preview_button.pressed.emit()
	check(requests.get("instance") == {"max_hp": 125, "move_speed": 6.25} and requests.get("preview") == requests.get("instance"), "Typed locale-aware values reach instance and Play destinations")
	panel.bind_graph(graph, host)
	check(panel._fields.max_hp.input.text == "125", "Refresh preserves a pending edit")
	panel._name_edit.text = "Быстрый дрон"
	panel._write_preset(true)
	check(FileAccess.file_exists(path) and panel.library.rows.size() == 4, "Creates named preset")
	panel._name_edit.text = "Разведчик"
	panel._write_preset(false)
	check(panel.library.rows.back().name == "Разведчик" and FileAccess.file_exists(path + ".bak"), "Renames and backs up preset")
	var other := Store.new()
	other.path = path
	check(other.read().is_empty() and other.rows.back().values.max_hp == 125, "Reload preserves exported int")
	var stale := other.rows.duplicate(true)
	var external: Array = panel.library.rows.duplicate(true)
	external.back().name = "Новый разведчик"
	check(panel.library.write(external).is_empty(), "Independent writer commits")
	stale.back().name = "Устаревший"
	check(not other.write(stale).is_empty(), "Outdated edits rejected at commit")
	check(other.read().is_empty() and other.rows.back().name == "Новый разведчик", "Further reload receives latest version")
	var duplicate := other.rows.duplicate(true)
	var new_row: Dictionary = duplicate.back().duplicate(true)
	new_row.id += "-copy"
	duplicate.append(new_row)
	check(not other.write(duplicate).is_empty(), "Rejects duplicate names in the same category")
	panel._fields.max_hp.input.text = "1.5"
	panel._fields.max_hp.check.button_pressed = true
	requests.clear()
	panel._request("graph")
	check(requests.is_empty() and panel._status.text.contains("Проверьте"), "Invalid int prevents the whole apply")
	panel.bind_graph(null, null)
	check(panel._fields.is_empty() and panel._graph_button.disabled, "Closing graph clears stale target")
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string("unrelated")
	file.close()
	check(not other.read().is_empty() and not other.write(stale).is_empty(), "Protects malformed JSON on disk")
	panel.free()
	host.free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path + ".bak"))
	print("NodeForge balance: %d/%d checks passed" % [checks - failures, checks])
	quit(0 if failures == 0 else 1)

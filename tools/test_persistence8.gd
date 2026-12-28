extends SceneTree
## Run with godot --headless --audio-driver Dummy --path <project> --script res://tools/test_persistence8.gd

const Model = preload("res://addons/nodeforge/core/graph_model.gd")
const Compiler = preload("res://addons/nodeforge/core/compiler.gd")
const SafeFiles = preload("res://addons/nodeforge/core/safe_files.gd")

var folder := "user://nodeforge-persistence8-%s" % ResourceUID.create_id()
var checks := 0
var failures: Array[String] = []

func check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures.append(message)
		push_error(message)

func put(path: String, text: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)
	file.close()

func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
	_test_migration()
	_test_graph_save()
	_test_native_outputs()
	_test_transaction()
	_remove_test_tree(folder)
	print("NodeForge persistence: %d/%d checks passed" % [checks - failures.size(), checks])
	quit(0 if failures.is_empty() else 1)

func _test_migration() -> void:
	for original in ["res://graphs/energy_crystal.nfg.json", "res://graphs/smart_camera.nfg.json"]:
		var path := folder.path_join(original.get_file())
		var legacy := FileAccess.get_file_as_string(original)
		put(path, legacy)
		var graph = Model.load_from_file(path)
		check(graph != null, "Loads sample graph: " + original)
		if graph == null:
			continue
		check(graph.format_version == 3 and graph.designer.is_empty(), "Upgrades legacy defaults in memory")
		check(FileAccess.get_file_as_string(path) == legacy, "Opening a legacy sample preserves its bytes")
		graph.designer = {"nested": {"value": 20}}
		var snapshot: Dictionary = graph.to_dict()
		graph.designer.nested.value = 25
		graph.apply_dict(snapshot)
		check(graph.designer.nested.value == 20, "Designer participates in an independent undo snapshot")
		var last_id: int = graph.alloc_id()
		var max_id := 0
		for node in graph.nodes:
			max_id = maxi(max_id, node.id)
		check(last_id > max_id, "Migrated graph allocates fresh node IDs")
		check(graph.save_to_file() == OK, "Explicit save migrates graph")
		check(FileAccess.get_file_as_string(path + ".bak") == legacy, "Migration keeps complete previous source")
		var again = Model.load_from_file(path)
		check(again != null and again.designer.nested.value == 20, "Designer state survives reload")
	var path := folder.path_join("bad.json")
	for text in ['{}', '{"nodes": [], "format_version": 4}', '{"nodes": [],"format_version": 2.5}', '{"nodes":[null]}', '{"nodes":[],"designer":[]}', '{"nodes":[],"connections":[{}]}', 'bad json']:
		put(path, text)
		check(Model.load_from_file(path) == null, "Rejects invalid document: " + text)

func _test_graph_save() -> void:
	var graph = Model.create_default("PersistenceTest", "Node", folder.path_join("original.nfg.json"))
	graph.output_path = folder.path_join("compiled.gd")
	var result := Compiler.save_graph(graph)
	check(result.ok and result.written, "Writes graph and GDScript together: %s" % str(result.errors))
	if not result.ok:
		return
	var initial := FileAccess.get_file_as_string(graph.output_path)
	var initial_json := FileAccess.get_file_as_string(graph.source_path)
	graph.add_variable("health", "float", 10.0)
	check(Compiler.save_graph(graph).ok, "Updates working files")
	check(FileAccess.get_file_as_string(graph.output_path + ".bak") == initial, "Code backup is prior working code")
	check(FileAccess.get_file_as_string(graph.source_path + ".bak") == initial_json, "Source backup is prior graph")
	check(Compiler.save_graph(graph).ok, "Identical save succeeds")
	check(FileAccess.get_file_as_string(graph.output_path + ".bak") == initial, "Identical save preserves last distinct backup")
	var current := FileAccess.get_file_as_string(graph.output_path)
	var current_json := FileAccess.get_file_as_string(graph.source_path)
	graph.base_class = "MissingNodeForgeRegressionTestClass"
	print("Expected diagnostic follows: unknown base class in generated GDScript")
	result = Compiler.save_graph(graph)
	check(not result.ok and not result.written and not result.errors.is_empty(), "Real GDScript reload blocks an invalid script")
	check(FileAccess.get_file_as_string(graph.output_path) == current and FileAccess.get_file_as_string(graph.source_path) == current_json, "Invalid candidate preserves source and code")
	graph.base_class = "Node"
	var original_path: String = graph.source_path
	check(graph.save_to_file(folder) != OK and graph.source_path == original_path, "Failed Save As preserves source binding")
	var n: Dictionary = graph.add_node("var/get", Vector2.ZERO, {"var_name": "missing"})
	result = Compiler.compile_graph(graph)
	check(not result.ok and str(result.errors).contains("variable") and result.has("code"), "Compiler preview exposes validator errors")
	graph.remove_node(n.id)
	var design: Dictionary = graph.add_node("designer/test", Vector2.ZERO)
	check(not Compiler.compile_graph(graph, "csharp").ok and not Compiler.compile_graph(graph, "cpp").ok, "Designer nodes require GDScript")
	graph.remove_node(design.id)
	var marker := "# Generated by NodeForge v2\n# @nodeforge_source: %s\nextends Node\n" % graph.source_path
	put(graph.output_path, marker)
	graph.source_path = folder.path_join("other.nfg.json")
	check(not Compiler.save_graph(graph).ok and not FileAccess.file_exists(graph.source_path), "Refuses output of another live graph")
	graph.source_path = original_path
	put(graph.output_path, "extends Node # handmade\n")
	result = Compiler.save_graph(graph)
	check(not result.ok and str(result.errors).contains("generator signature"), "Protects handmade GDScript")
	check(FileAccess.get_file_as_string(graph.output_path) == "extends Node # handmade\n" and FileAccess.get_file_as_string(graph.source_path) == current_json, "Handwritten file and graph are unchanged")
	graph.source_path = ""
	graph.output_path = folder.path_join("scratch.gd")
	check(Compiler.compile_and_write(graph).written, "Ad hoc graph writes without source path")
	check(not Compiler.save_graph(graph).ok, "Explicit graph save requires a source path")
	graph.output_path = ""
	check(not Compiler.compile_and_write(graph).ok, "Missing output path propagates")
	graph.output_path = folder.path_join("blocker/child.gd")
	put(folder.path_join("blocker"), "file")
	check(not Compiler.compile_and_write(graph).ok, "Directory creation error propagates")
	graph.output_path = folder.path_join("blocked.gd")
	graph.source_path = folder.path_join("other.txt")
	put(graph.source_path, "unrelated")
	check(not Compiler.save_graph(graph).ok and not FileAccess.file_exists(graph.output_path), "Invalid existing source blocks the whole transaction")

func _test_native_outputs() -> void:
	var graph = Model.create_default("Native", "Node", folder.path_join("native.nfg.json"))
	graph.target_language = "cpp"
	graph.output_path = folder.path_join("native.cpp")
	var header := folder.path_join("native.h")
	var result := Compiler.save_graph(graph)
	check(result.ok and result.get("header_path") == header and FileAccess.file_exists(header), "C++ saves implementation, header and graph")
	if not result.ok:
		return
	var original_cpp := FileAccess.get_file_as_string(graph.output_path)
	var original_header := FileAccess.get_file_as_string(header)
	var original_graph := FileAccess.get_file_as_string(graph.source_path)
	put(header, "// hand-written header\n")
	graph.class_name_str = "RevisedNative"
	result = Compiler.save_graph(graph)
	check(not result.ok and not result.written and str(result.errors).contains("native.h"), "Header rejection identifies path")
	check(FileAccess.get_file_as_string(graph.output_path) == original_cpp and FileAccess.get_file_as_string(graph.source_path) == original_graph and FileAccess.get_file_as_string(header) == "// hand-written header\n", "Header failure preserves all three files")
	put(header, original_header)
	check(Compiler.save_graph(graph).ok, "Retry succeeds after header is restored")
	check(FileAccess.get_file_as_string(header + ".bak") == original_header and FileAccess.get_file_as_string(graph.output_path + ".bak") == original_cpp, "Both C++ files retain prior working version")
	graph.target_language = "csharp"
	graph.output_path = folder.path_join("Native.cs")
	check(Compiler.save_graph(graph).ok and FileAccess.file_exists(graph.output_path), "C# output and source save successfully")

func _test_transaction() -> void:
	var path := folder.path_join("balance.json")
	check(SafeFiles.write_text(path, "old") == OK and SafeFiles.write_text(path, "new") == OK, "Safe text writer supports balance and drafts")
	check(FileAccess.get_file_as_string(path + ".bak") == "old", "Safe text writer backs up prior bytes")
	DirAccess.make_dir_absolute(ProjectSettings.globalize_path(path + ".nodeforge-lock"))
	check(SafeFiles.write_text(path, "stale") != OK and FileAccess.get_file_as_string(path) == "new", "Competing writer cannot corrupt current files")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path + ".nodeforge-lock"))
	var first := ProjectSettings.globalize_path(folder.path_join("first"))
	var second := ProjectSettings.globalize_path(folder.path_join("second"))
	put(first, "old first")
	put(second, "old second")
	put(first + ".tmp", "new first")
	# Simulate a filesystem error after the first replacement and second original move.
	var stages := [
		{"path": first, "temp": first + ".tmp", "old": first + ".old", "moved": false, "installed": false},
		{"path": second, "temp": second + ".missing", "old": second + ".old", "moved": false, "installed": false},
	]
	var rollback := SafeFiles._commit(stages)
	check(rollback.error != OK and str(rollback.message).contains("second"), "Late commit failure is reported")
	check(FileAccess.get_file_as_string(first) == "old first" and FileAccess.get_file_as_string(second) == "old second", "Late commit failure rolls back installed and displaced originals")
	var overlap := SafeFiles.write_many([{"path": path, "text": "a"}, {"path": path + ".bak", "text": "b"}])
	check(overlap.error != OK and FileAccess.get_file_as_string(path) == "new", "Transaction rejects overlapping paths")

func _remove_test_tree(path: String) -> void:
	for name in DirAccess.get_files_at(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path.path_join(name)))
	for name in DirAccess.get_directories_at(path):
		_remove_test_tree(path.path_join(name))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

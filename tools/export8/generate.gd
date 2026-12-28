extends SceneTree
## Build the fixture with the same mechanics API used by the Designer. The verifier
## copies just the generated GDScripts into a second, plugin-free runtime project.

const Model = preload("res://addons/nodeforge/core/graph_model.gd")
const Compiler = preload("res://addons/nodeforge/core/compiler.gd")
const Designer = preload("res://addons/nodeforge/designer/mechanics.gd")

func _initialize() -> void:
	if not str(ProjectSettings.get_setting("application/config/name")).begins_with("NodeForge8QA"):
		printerr("Export fixtures must be generated in an isolated QA project.")
		quit(2)
		return
	for name_and_class in [["player", "CharacterBody3D"], ["trap", "Area3D"]]:
		var graph := Model.new()
		var file := str(name_and_class[0])
		graph.graph_name = file.capitalize()
		graph.base_class = str(name_and_class[1])
		graph.source_path = "res://qa_output/%s.nfg.json" % file
		graph.output_path = "res://qa_output/%s.gd" % file
		var mechanics := ["movement", "health"] if file == "player" else ["trap"]
		for mechanic in mechanics:
			var change: Dictionary = Designer.add(graph, mechanic)
			if not change.get("ok", false):
				printerr("Could not add ", mechanic, " to ", file, ": ", change)
				quit(1)
				return
		var result := Compiler.save_graph(graph)
		if not result.ok or not result.written:
			printerr("Could not compile ", file, ": ", result.errors)
			quit(1)
			return
	print("EXPORT_FIXTURE_READY")
	quit()

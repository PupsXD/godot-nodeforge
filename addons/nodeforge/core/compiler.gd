@tool
extends RefCounted
## Unified compilation facade for NodeForge graphs (GDScript / C# / C++ GDExtension).

const GDCompiler = preload("res://addons/nodeforge/core/compiler_gdscript.gd")
const CSCompiler = preload("res://addons/nodeforge/core/compiler_csharp.gd")
const CPPCompiler = preload("res://addons/nodeforge/core/compiler_cpp.gd")

static func compile_graph(graph: RefCounted, override_language: String = "") -> Dictionary:
	var t0 := Time.get_ticks_usec()
	var lang := override_language if not override_language.is_empty() else str(graph.target_language)
	var result: Dictionary
	match lang:
		"csharp":
			result = CSCompiler.new().compile(graph)
		"cpp":
			result = CPPCompiler.new().compile(graph)
		_:
			result = GDCompiler.new().compile(graph)
	result["language"] = lang
	result["elapsed_ms"] = (Time.get_ticks_usec() - t0) / 1000.0
	return result

static func compile_and_write(graph: RefCounted) -> Dictionary:
	var res := compile_graph(graph)
	if not res.get("ok", false):
		res["written"] = false
		return res

	var out_path := str(graph.output_path)
	if out_path.is_empty():
		res["ok"] = false
		res["errors"].append("Output path is empty")
		res["written"] = false
		return res

	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out_path.get_base_dir()))
	var f := FileAccess.open(out_path, FileAccess.WRITE)
	if not f:
		res["ok"] = false
		res["errors"].append("Cannot write %s" % out_path)
		res["written"] = false
		return res
	f.store_string(str(res["code"]))
	f.close()

	# Also write companion .h file for C++ GDExtension target
	var hdr := str(res.get("header", ""))
	if str(res["language"]) == "cpp" and not hdr.is_empty():
		var h_path := out_path.get_basename() + ".h"
		var hf := FileAccess.open(h_path, FileAccess.WRITE)
		if hf:
			hf.store_string(hdr)
			hf.close()
		res["header_path"] = h_path

	res["written"] = true
	res["output_path"] = out_path
	return res

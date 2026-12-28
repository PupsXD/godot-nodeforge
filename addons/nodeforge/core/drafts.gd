@tool
extends RefCounted
## Editor-only recovery. A recovered file always opens under a new name.
const SafeFiles = preload("res://addons/nodeforge/core/safe_files.gd")

static func folder() -> String:
	return "user://nodeforge/" + ProjectSettings.globalize_path("res://").sha256_text().left(20)

static func path_for(source: String) -> String:
	return folder().path_join(source.sha256_text() + ".draft")

static func save(graph: RefCounted) -> Error:
	var payload := {"source": graph.source_path, "graph": graph.to_dict(), "time": Time.get_datetime_string_from_system(false, true)}
	return SafeFiles.write_text(path_for(graph.source_path), JSON.stringify(payload))

static func clear(source: String) -> void:
	var path := path_for(source)
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

static func entries() -> Array[Dictionary]:
	var items: Array[Dictionary] = []
	if not DirAccess.dir_exists_absolute(ProjectSettings.globalize_path(folder())):
		return items
	for name in DirAccess.get_files_at(folder()):
		if not name.ends_with(".draft"):
			continue
		var record = JSON.parse_string(FileAccess.get_file_as_string(folder().path_join(name)))
		if record is Dictionary and record.get("graph") is Dictionary and record.get("source") is String:
			items.append(record)
	items.sort_custom(func(a, b): return str(a.get("time", "")) > str(b.get("time", "")))
	return items

@tool
extends RefCounted
## Stages a related set of files and rolls back replacements on an I/O failure.
## Backups use the destination's original bytes, including BOM and line endings.

static func write_text(path: String, content: String) -> Error:
	return write_many([{"path": path, "text": content}]).error

static func _failure(path: String, err: Error, action: String) -> Dictionary:
	return {"error": err, "message": "%s: %s (%s)" % [path, action, error_string(err)]}

static func _key(path: String) -> String:
	var absolute := ProjectSettings.globalize_path(path).simplify_path()
	return absolute.to_lower() if OS.get_name() == "Windows" else absolute

static func same_path(first: String, second: String) -> bool:
	return _key(first) == _key(second)

## Each entry has path, text and optionally a guard(old_text) returning an error message.
static func write_many(entries: Array) -> Dictionary:
	var paths := {}
	var locks: Array[String] = []
	var changed: Array = []
	var stages: Array = []
	var result := {"error": OK, "message": ""}
	for entry in entries:
		var path := str(entry.path)
		if path.strip_edges().is_empty() or path.ends_with("/") or path.ends_with("\\"):
			return _failure(path, ERR_INVALID_PARAMETER, "Expected a file path")
		for reserved in [path, path + ".bak"]:
			var key := _key(reserved)
			if paths.has(key):
				return _failure(path, ERR_INVALID_PARAMETER, "Overlapping transaction paths")
			paths[key] = true
	# All participants reserve their destinations before inspecting ownership or staging.
	# An interrupted process leaves a named lock directory and its recovery files intact.
	for entry in entries:
		var path := ProjectSettings.globalize_path(str(entry.path)).simplify_path()
		var err := DirAccess.make_dir_recursive_absolute(path.get_base_dir())
		if err != OK:
			result = _failure(path, err, "Cannot create destination directory")
			break
		for target in [path, path + ".bak"]:
			var lock_dir: String = target + ".nodeforge-lock"
			err = DirAccess.make_dir_absolute(lock_dir)
			if err != OK:
				result = _failure(lock_dir, err, "Cannot reserve destination")
				break
			locks.append(lock_dir)
		if result.error != OK:
			break
	if result.error == OK:
		for entry in entries:
			result = _prepare(entry, changed)
			if result.error != OK:
				break
	if result.error == OK:
		for change in changed:
			result = _stage(change, stages)
			if result.error != OK:
				break
	if result.error == OK:
		result = _commit(stages)
	for stage in stages:
		if FileAccess.file_exists(stage.temp):
			DirAccess.remove_absolute(stage.temp)
	for lock_dir in locks:
		DirAccess.remove_absolute(lock_dir)
	return result

static func _prepare(entry: Dictionary, changed: Array) -> Dictionary:
	var path := ProjectSettings.globalize_path(str(entry.path)).simplify_path()
	if DirAccess.dir_exists_absolute(path):
		return _failure(path, ERR_FILE_CANT_WRITE, "Destination is a directory")
	# Compare the editor's baseline inside the same reservation as the write.
	# An empty baseline means the caller created a new, unsaved graph.
	if entry.has("expected_sha256"):
		var exists := FileAccess.file_exists(path)
		if (exists and (entry.expected_sha256 == "" or FileAccess.get_sha256(path) != entry.expected_sha256)) or (not exists and entry.expected_sha256 != ""):
			return _failure(path, ERR_ALREADY_IN_USE, "File changed on disk. Recover your draft as a copy")
	var bytes := str(entry.text).to_utf8_buffer()
	if FileAccess.file_exists(path):
		var original := FileAccess.open(path, FileAccess.READ)
		if original == null:
			return _failure(path, FileAccess.get_open_error(), "Cannot read original")
		var length := original.get_length()
		var previous := original.get_buffer(length)
		original.close()
		if previous.size() != length:
			return _failure(path, ERR_FILE_CANT_READ, "Incomplete original")
		if entry.has("guard"):
			var reason := str(entry.guard.call(previous.get_string_from_utf8()))
			if not reason.is_empty():
				return _failure(path, ERR_ALREADY_IN_USE, reason)
		if previous == bytes:
			return {"error": OK, "message": ""}
		changed.append({"path": path + ".bak", "bytes": previous})
	changed.append({"path": path, "bytes": bytes})
	return {"error": OK, "message": ""}

static func _stage(change: Dictionary, stages: Array) -> Dictionary:
	var path: String = change.path
	if DirAccess.dir_exists_absolute(path):
		return _failure(path, ERR_FILE_CANT_WRITE, "Destination is a directory")
	var suffix := ".nodeforge-%s" % ResourceUID.create_id()
	var temp := path + suffix + ".tmp"
	var stage := {"path": path, "temp": temp, "old": path + suffix + ".old", "moved": false, "installed": false}
	stages.append(stage)
	var file := FileAccess.open(temp, FileAccess.WRITE)
	if file == null:
		return _failure(path, FileAccess.get_open_error(), "Cannot open staging file")
	file.store_buffer(change.bytes)
	file.flush()
	var err := file.get_error()
	file.close()
	if err != OK or FileAccess.get_file_as_bytes(temp) != change.bytes:
		return _failure(path, ERR_FILE_CANT_WRITE, "Staging verification failed")
	return {"error": OK, "message": ""}

static func _commit(stages: Array) -> Dictionary:
	var result := {"error": OK, "message": ""}
	for stage in stages:
		if FileAccess.file_exists(stage.path):
			var move_err := DirAccess.rename_absolute(stage.path, stage.old)
			if move_err != OK:
				result = _failure(stage.path, move_err, "Cannot move original to recovery file")
				break
			stage.moved = true
		var install_err := DirAccess.rename_absolute(stage.temp, stage.path)
		if install_err != OK:
			result = _failure(stage.path, install_err, "Cannot install staged file")
			break
		stage.installed = true
	if result.error != OK:
		for index in range(stages.size() - 1, -1, -1):
			var stage: Dictionary = stages[index]
			if stage.installed and DirAccess.remove_absolute(stage.path) != OK:
				result.message += "\nCannot remove partial replacement: " + str(stage.path)
				continue
			if stage.moved and DirAccess.rename_absolute(stage.old, stage.path) != OK:
				result.message += "\nRecover original from " + str(stage.old)
	else:
		for stage in stages:
			if stage.moved:
				DirAccess.remove_absolute(stage.old)
	return result

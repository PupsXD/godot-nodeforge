@tool
extends RefCounted
## Installs or links NodeForge into ANY Godot 4 project in 1 click (zero CLI needed!).
## Uses Windows Directory Junctions (no admin needed) pointing to a single master copy
## so all projects stay automatically updated, safely enables plugin.cfg in project.godot,
## and adds addons/nodeforge/ to .git/info/exclude if the target is a Git repo.

static func install_into_project(target_project_dir: String, master_addon_dir: String = "") -> Dictionary:
	var proj_dir := target_project_dir.replace("\\", "/").rstrip("/")
	var pgodot := proj_dir.path_join("project.godot")
	if not FileAccess.file_exists(pgodot):
		return {"ok": false, "message": "No project.godot found in: %s" % proj_dir}

	var src_dir := master_addon_dir
	if src_dir.is_empty():
		src_dir = ProjectSettings.globalize_path("res://addons/nodeforge")
	src_dir = src_dir.replace("\\", "/").rstrip("/")

	var dst_addons := proj_dir.path_join("addons")
	var dst_dir := dst_addons.path_join("nodeforge")

	if dst_dir.to_lower() != src_dir.to_lower():
		DirAccess.make_dir_recursive_absolute(dst_addons)
		if not DirAccess.dir_exists_absolute(dst_dir):
			var linked := false
			if OS.get_name() == "Windows":
				var win_dst := dst_dir.replace("/", "\\")
				var win_src := src_dir.replace("/", "\\")
				var out := []
				var code := OS.execute("cmd.exe", ["/c", "mklink", "/J", win_dst, win_src], out, true)
				linked = (code == 0) and DirAccess.dir_exists_absolute(dst_dir)
			if not linked:
				_copy_dir_recursive(src_dir, dst_dir)

	# Backup project.godot once before editing
	var bak_path := pgodot + ".bak_nodeforge"
	if not FileAccess.file_exists(bak_path):
		var orig := FileAccess.get_file_as_string(pgodot)
		var bf := FileAccess.open(bak_path, FileAccess.WRITE)
		if bf:
			bf.store_string(orig)
			bf.close()

	# Safely enable res://addons/nodeforge/plugin.cfg inside [editor_plugins]
	var cfg := ConfigFile.new()
	var err := cfg.load(pgodot)
	if err != OK:
		return {"ok": false, "message": "Could not parse project.godot (err=%d)" % err}

	var enabled_raw = cfg.get_value("editor_plugins", "enabled", PackedStringArray())
	var enabled: PackedStringArray = PackedStringArray()
	if enabled_raw is PackedStringArray:
		enabled = enabled_raw
	elif enabled_raw is Array:
		for x in enabled_raw:
			enabled.append(str(x))

	var plugin_entry := "res://addons/nodeforge/plugin.cfg"
	if not enabled.has(plugin_entry):
		enabled.append(plugin_entry)
		cfg.set_value("editor_plugins", "enabled", enabled)
		var serr := cfg.save(pgodot)
		if serr != OK:
			return {"ok": false, "message": "Failed saving project.godot (err=%d)" % serr}

	# Keep target Git working tree clean via .git/info/exclude (skip master repo!)
	var git_exclude := proj_dir.path_join(".git/info/exclude")
	if dst_dir.to_lower() != src_dir.to_lower() and FileAccess.file_exists(git_exclude):
		var ex_txt := FileAccess.get_file_as_string(git_exclude)
		if not ex_txt.contains("addons/nodeforge"):
			var ef := FileAccess.open(git_exclude, FileAccess.WRITE)
			if ef:
				ef.store_string(ex_txt.rstrip("\r\n") + "\naddons/nodeforge/\nproject.godot.bak_nodeforge\n")
				ef.close()

	return {"ok": true, "message": "NodeForge linked & enabled in %s!" % proj_dir.get_file()}

static func _copy_dir_recursive(src: String, dst: String) -> void:
	DirAccess.make_dir_recursive_absolute(dst)
	var da := DirAccess.open(src)
	if not da:
		return
	da.list_dir_begin()
	var fn := da.get_next()
	while not fn.is_empty():
		if fn.begins_with("."):
			fn = da.get_next()
			continue
		var s := src.path_join(fn)
		var d := dst.path_join(fn)
		if da.current_is_dir():
			_copy_dir_recursive(s, d)
		else:
			DirAccess.copy_absolute(s, d)
		fn = da.get_next()
	da.list_dir_end()

extends SceneTree
## Only use with a disposable QA project. Tests intentionally attempt failed writes.
const Shell = preload("res://addons/nodeforge/editor/studio_shell.gd")
const Drafts = preload("res://addons/nodeforge/core/drafts.gd")
var failures := 0

func _initialize():
	call_deferred("run")

func check(ok: bool, label: String):
	print("PASS " if ok else "FAIL ", label)
	if not ok:
		failures += 1

func run():
	if not str(ProjectSettings.get_setting("application/config/name")).begins_with("NodeForge8QA"):
		quit(2)
		return
	var unreadable := "res://000_qa/smart_camera_future.nfg.json"
	var payload := '{"format_version":9000}'
	check(Drafts.SafeFiles.write_text(unreadable, payload) == OK, "future graph fixture")
	var shell = Shell.new()
	root.add_child(shell)
	var ed = shell.logic_editor
	check(ed.current_graph != null and ed.current_graph.source_path != unreadable and ed.last_error.contains(unreadable) and FileAccess.get_file_as_string(unreadable) == payload, "unsupported first graph opens independent editable fallback")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(unreadable))
	var graph = ed.fresh_template("blank", "qa_collision", "Node3D")
	ed._open_or_focus_graph_model(graph, true)
	check(ed.save_and_compile_current(), "initial save")
	var original := FileAccess.get_file_as_string(graph.source_path)
	ed._on_node_chosen("event/process")
	check(not ed._current_issues.is_empty() and not ed._status_label.text.begins_with("OK"), "duplicate event blocked in preview")
	var count: int = ed.get_open_doc_count()
	ed._pending_close_idx = ed._active_doc_idx
	ed._on_close_dlg_save()
	check(ed.is_active_doc_dirty() and count == ed.get_open_doc_count() and FileAccess.get_file_as_string(graph.source_path) == original, "Save & Close keeps dirty tab and valid file")
	check(FileAccess.file_exists(Drafts.path_for(graph.source_path)), "recovery snapshot written")
	ed._tpl_list.select(0)
	ed._tpl_name_edit.text = graph.source_path.get_file().trim_suffix(".nfg.json")
	ed._on_confirm_template()
	check(ed.current_graph == graph and ed.is_active_doc_dirty() and graph.nodes.size() == 3 and FileAccess.get_file_as_string(graph.source_path) == original, "collision preserves live and saved graph")
	ed._restore_draft(0)
	check(ed.current_graph != graph and ed.current_graph.nodes.size() == 3 and ed.current_graph.source_path != graph.source_path, "recover under new path")
	ed.close_doc_immediate(ed._active_doc_idx)
	ed._open_or_focus_graph_model(graph)
	check(ed.undo() and ed.save_and_compile_current(), "undo survived, corrected graph saves")
	var stale: Dictionary = ed.Compiler.save_graph(graph, "")
	check(not stale.written and FileAccess.get_file_as_string(graph.source_path) == original, "conflict checked under write lock")
	var broken: Dictionary = graph.to_dict()
	broken.nodes.append(broken.nodes.front().duplicate(true))
	var popup := ed._recover.get_popup() as PopupMenu
	popup.add_item("Broken draft")
	popup.set_item_metadata(popup.item_count-1, {"graph":broken})
	ed._restore_draft(popup.item_count-1)
	check(ed.current_graph == graph and ed.get_open_doc_count()==count,"invalid draft rejected before creating a document")
	var hero := CharacterBody3D.new()
	root.add_child(hero)
	check(ed.attach_graph(hero), "attach free slot")
	var original_script = hero.get_script()
	var other = ed.fresh_template("health_system", "qa_protect")
	ed._open_or_focus_graph_model(other, true)
	check(not ed.attach_graph(hero) and hero.get_script() == original_script, "second script cannot replace movement")
	other.source_path = "res://project.godot/impossible.nfg.json"
	check(not ed.save_and_compile_current() and ed.is_active_doc_dirty() and not FileAccess.file_exists(other.output_path), "bad destination preserves dirty state and no orphan script")
	Drafts.clear(other.source_path)
	hero.free()
	await process_frame
	await process_frame
	shell.free()
	quit(1 if failures else 0)

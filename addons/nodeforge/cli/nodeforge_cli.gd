extends SceneTree
## Headless / GPU CLI Bridge for NodeForge Studio v7.0 & NodeForge MCP Server.
## Usage:
##   godot --headless --audio-driver Dummy --path <proj> --script res://addons/nodeforge/cli/nodeforge_cli.gd -- <req.json> <resp.json>
## For GPU preview rendering (`action == "render_preview"`), run without `--headless` (e.g. minimized + `--audio-driver Dummy`).

const T = preload("res://addons/nodeforge/core/graph_types.gd")
const GraphModel = preload("res://addons/nodeforge/core/graph_model.gd")
const Registry = preload("res://addons/nodeforge/core/node_registry.gd")
const Templates = preload("res://addons/nodeforge/core/graph_templates.gd")
const Validator = preload("res://addons/nodeforge/core/graph_validator.gd")
const Compiler = preload("res://addons/nodeforge/core/compiler.gd")

const ST = preload("res://addons/nodeforge/shader/shader_types.gd")
const ShaderModel = preload("res://addons/nodeforge/shader/shader_model.gd")
const ShaderRegistry = preload("res://addons/nodeforge/shader/shader_registry.gd")
const ShaderTemplates = preload("res://addons/nodeforge/shader/shader_templates.gd")
const ShaderCompiler = preload("res://addons/nodeforge/shader/shader_compiler.gd")

const VfxModel = preload("res://addons/nodeforge/vfx/vfx_model.gd")
const VfxPresets = preload("res://addons/nodeforge/vfx/vfx_presets.gd")
const QuickTools = preload("res://addons/nodeforge/core/scene_quick_tools.gd")

var _started: bool = false
var _render_wait_frames: int = -1
var _render_out_png: String = ""
var _render_resp_path: String = ""
var _render_meta: Dictionary = {}

func _process(_delta: float) -> bool:
	if not _started:
		_started = true
		_dispatch()
		return false
	if _render_wait_frames > 0:
		_render_wait_frames -= 1
		if _render_wait_frames == 0:
			var img := root.get_viewport().get_texture().get_image()
			if img:
				DirAccess.make_dir_recursive_absolute(_render_out_png.get_base_dir())
				img.save_png(_render_out_png)
				_render_meta["ok"] = true
				_render_meta["image_path"] = _render_out_png
				_render_meta["width"] = img.get_width()
				_render_meta["height"] = img.get_height()
			else:
				_render_meta["ok"] = false
				_render_meta["error"] = "Viewport capture returned null image (ensure Godot ran without --headless)."
			_write_json(_render_resp_path, _render_meta)
			for c in root.get_children():
				c.free()
			quit(0 if bool(_render_meta.get("ok", false)) else 1)
	return false

func _dispatch() -> void:
	var uargs := OS.get_cmdline_user_args()
	if uargs.size() < 2:
		push_error("nodeforge_cli.gd requires: -- <req.json> <resp.json>")
		quit(2)
		return
	var req_path := str(uargs[0])
	var resp_path := str(uargs[1])
	var f := FileAccess.open(req_path, FileAccess.READ)
	if not f:
		_write_json(resp_path, {"ok": false, "error": "Cannot read request file: " + req_path})
		quit(1)
		return
	var req = JSON.parse_string(f.get_as_text())
	f.close()
	if not (req is Dictionary):
		_write_json(resp_path, {"ok": false, "error": "Invalid JSON request payload"})
		quit(1)
		return

	var action := str(req.get("action", ""))
	var params: Dictionary = req.get("params", {})
	var res: Dictionary = {}

	match action:
		"discover": res = _act_discover(params)
		"catalog": res = _act_catalog(params)
		"logic_inspect": res = _act_logic_inspect(params)
		"logic_create": res = _act_logic_create(params)
		"logic_edit": res = _act_logic_edit(params)
		"logic_compile": res = _act_logic_compile(params)
		"resource_create": res = _act_resource_create(params)
		"shader_create": res = _act_shader_create(params)
		"vfx_create": res = _act_vfx_create(params)
		"scene_wire": res = _act_scene_wire(params)
		"render_preview":
			_start_render_preview(params, resp_path)
			return
		_:
			res = {"ok": false, "error": "Unknown NodeForge CLI action: " + action}

	_write_json(resp_path, res)
	quit(0 if bool(res.get("ok", false)) else 1)

func _write_json(path: String, data: Dictionary) -> void:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(data, "\t"))
		f.close()

func _scan_ext(dir_path: String, suffix: String, out: Array[String]) -> void:
	var da := DirAccess.open(dir_path)
	if not da: return
	da.list_dir_begin()
	var fn := da.get_next()
	while not fn.is_empty():
		if fn.begins_with(".") or fn == "addons":
			fn = da.get_next()
			continue
		var full := dir_path.path_join(fn)
		if da.current_is_dir(): _scan_ext(full, suffix, out)
		elif fn.ends_with(suffix): out.append(full)
		fn = da.get_next()
	da.list_dir_end()

# --- 1. DISCOVER ---
func _act_discover(_params: Dictionary) -> Dictionary:
	var graphs: Array[String] = []
	var shaders: Array[String] = []
	var vfxs: Array[String] = []
	var ress: Array[String] = []
	var scenes: Array[String] = []
	_scan_ext("res://", ".nfg.json", graphs)
	_scan_ext("res://", ".nfs.json", shaders)
	_scan_ext("res://", ".nfv.json", vfxs)
	_scan_ext("res://", ".tres", ress)
	_scan_ext("res://", ".tscn", scenes)
	graphs.sort(); shaders.sort(); vfxs.sort(); ress.sort(); scenes.sort()

	var graph_info: Array = []
	for gp in graphs:
		var g = GraphModel.load_from_file(gp)
		if g:
			graph_info.append({
				"path": gp,
				"graph_name": g.graph_name,
				"class_name": g.class_name_str,
				"base_class": g.base_class,
				"target_language": g.target_language,
				"output_path": g.output_path,
				"nodes": g.nodes.size(),
				"variables": g.variables.size(),
				"functions": g.functions.size(),
				"breakpoints": g.breakpoints.size(),
				"debug_trace": g.debug_trace,
			})

	var shader_info: Array = []
	for sp in shaders:
		var s = ShaderModel.load_from_file(sp)
		if s:
			shader_info.append({
				"path": sp,
				"shader_name": s.shader_name,
				"shader_type": s.shader_type,
				"render_mode": s.render_mode,
				"output_path": s.output_path,
				"nodes": s.nodes.size(),
			})

	return {
		"ok": true,
		"godot_version": str(Engine.get_version_info().get("string", "4.x")),
		"counts": {
			"logic_manual_nodes": Registry.get_static_defs().size(),
			"logic_templates": Templates.list_templates().size(),
			"shader_nodes": ShaderRegistry.get_all_defs(true).size(),
			"shader_presets": ShaderTemplates.list_templates().size(),
			"shader_types": ST.SHADER_TYPES,
			"vfx_presets": VfxPresets.list_presets().size(),
		},
		"project_graphs": graph_info,
		"project_shaders": shader_info,
		"project_vfx": vfxs,
		"project_resources": ress,
		"project_scenes": scenes,
		"templates": {
			"logic": Templates.list_templates().map(func(x): return {"id": x.id, "title": x.title, "base_class": x.base_class}),
			"shader": ShaderTemplates.list_templates().map(func(x): return {"id": x.id, "title": x.title}),
			"vfx": VfxPresets.list_presets().map(func(x): return {"id": x.id, "title": x.title}),
		},
	}

# --- 2. CATALOG ---
func _act_catalog(params: Dictionary) -> Dictionary:
	var domain := str(params.get("domain", "logic")).to_lower()
	var search := str(params.get("search", "")).to_lower().strip_edges()
	var category := str(params.get("category", "")).to_lower().strip_edges()
	var limit := clampi(int(params.get("limit", 80)), 1, 500)

	if domain == "vfx":
		return {
			"ok": true,
			"domain": "vfx",
			"presets": VfxPresets.list_presets(),
			"editable_fields": ["amount", "lifetime", "one_shot", "explosiveness", "emission_shape", "emission_radius", "particle_shape", "particle_size", "speed_min", "speed_max", "spread_deg", "gravity_y", "vortex_swirl", "glow_strength", "additive", "color_start", "color_mid", "color_end"],
		}

	var defs: Dictionary = {}
	if domain == "shader":
		defs = ShaderRegistry.get_all_defs(true)
	else:
		var base_cls := str(params.get("base_class", "Node3D"))
		var include_pro := bool(params.get("include_pro", false))
		defs = Registry.get_all_defs(base_cls, include_pro) if include_pro else Registry.get_static_defs()

	var matched: Array = []
	var keys: Array = defs.keys()
	keys.sort()
	for k in keys:
		var d: Dictionary = defs[k]
		if not category.is_empty() and str(d.get("category", "")).to_lower().find(category) == -1:
			continue
		if not search.is_empty():
			var hay := (str(d.get("id", "")) + " " + str(d.get("title", "")) + " " + str(d.get("keywords", "")) + " " + str(d.get("desc", ""))).to_lower()
			if hay.find(search) == -1:
				continue
		matched.append({
			"id": d.get("id", k),
			"title": d.get("title", ""),
			"category": d.get("category", ""),
			"kind": d.get("kind", "shader"),
			"desc": d.get("desc", ""),
			"inputs": d.get("inputs", []),
			"outputs": d.get("outputs", []),
			"props": d.get("props", []),
		})
		if matched.size() >= limit:
			break

	return {
		"ok": true,
		"domain": domain,
		"total_available": defs.size(),
		"returned": matched.size(),
		"nodes": matched,
	}

# --- 3. LOGIC INSPECT ---
func _act_logic_inspect(params: Dictionary) -> Dictionary:
	var gp := str(params.get("graph_path", ""))
	var g = GraphModel.load_from_file(gp)
	if g == null:
		return {"ok": false, "error": "Graph not found: " + gp}
	var issues := Validator.validate(g)
	return {
		"ok": true,
		"graph": g.to_dict(),
		"issues": issues,
	}

# --- 4. LOGIC CREATE ---
func _act_logic_create(params: Dictionary) -> Dictionary:
	var gname := str(params.get("graph_name", "NewBehavior"))
	var base_cls := str(params.get("base_class", ""))
	var tpl_id := str(params.get("template_id", ""))
	var g: RefCounted = null
	if not tpl_id.is_empty():
		g = Templates.create_from_template(tpl_id, gname, base_cls)
	else:
		g = load("res://addons/nodeforge/core/graph_model.gd").new()
		g.graph_name = T.to_pascal_case(gname)
		g.base_class = base_cls if not base_cls.is_empty() else "Node3D"
		var snake := T.sanitize_ident(gname.to_snake_case(), "new_behavior")
		g.source_path = "res://graphs/%s.nfg.json" % snake
		g.output_path = "res://scripts/%s.gd" % snake

	if params.has("class_name"):
		g.class_name_str = str(params.get("class_name", "")).strip_edges()
	if params.has("target_language"):
		g.target_language = str(params.get("target_language", "gdscript"))
		g.sync_output_extension()
	if params.has("graph_path") and not str(params.graph_path).is_empty():
		g.source_path = str(params.graph_path)
	if params.has("output_path") and not str(params.output_path).is_empty():
		g.output_path = str(params.output_path)

	if FileAccess.file_exists(g.source_path) or FileAccess.file_exists(g.output_path):
		return {"ok": false, "error": "Graph or output exists. Use logic_edit or choose a new name."}
	_apply_logic_mutations(g, params)
	return _save_and_verify_logic(g, bool(params.get("auto_fix", true)))

# --- 5. LOGIC EDIT ---
func _act_logic_edit(params: Dictionary) -> Dictionary:
	var gp := str(params.get("graph_path", ""))
	var g = GraphModel.load_from_file(gp)
	if g == null:
		return {"ok": false, "error": "Graph not found: " + gp}
	if params.has("class_name"): g.class_name_str = str(params.class_name).strip_edges()
	if params.has("base_class") and not str(params.base_class).is_empty(): g.base_class = str(params.base_class)
	if params.has("target_language"):
		g.target_language = str(params.target_language)
		g.sync_output_extension()
	if params.has("output_path") and not str(params.output_path).is_empty(): g.output_path = str(params.output_path)

	for rem_v in params.get("remove_variables", []):
		g.remove_variable(str(rem_v))
	for rem_f in params.get("remove_functions", []):
		g.remove_function(str(rem_f))
	for rem_n in params.get("remove_nodes", []):
		g.remove_node(int(rem_n))
	for rem_c in params.get("remove_connections", []):
		if rem_c is Dictionary:
			g.remove_connection(int(rem_c.get("from_node", 0)), str(rem_c.get("from_port", "")), int(rem_c.get("to_node", 0)), str(rem_c.get("to_port", "")))
	for up_n in params.get("update_nodes", []):
		if up_n is Dictionary:
			var nd: Dictionary = g.find_node(int(up_n.get("id", 0)))
			if not nd.is_empty():
				if up_n.has("props") and up_n.props is Dictionary:
					for pk in up_n.props: nd["props"][pk] = up_n.props[pk]
				if up_n.has("inputs") and up_n.inputs is Dictionary:
					for ik in up_n.inputs: nd["inputs"][ik] = up_n.inputs[ik]
				if up_n.has("pos") and up_n.pos is Array and up_n.pos.size() >= 2:
					nd["pos"] = [float(up_n.pos[0]), float(up_n.pos[1])]

	_apply_logic_mutations(g, params)
	return _save_and_verify_logic(g, bool(params.get("auto_fix", true)))

func _apply_logic_mutations(g: RefCounted, params: Dictionary) -> void:
	for fdef in params.get("functions", []):
		if fdef is Dictionary:
			g.add_function(
				str(fdef.get("name", "my_func")),
				str(fdef.get("return_type", T.VARIANT)),
				str(fdef.get("a_type", T.FLOAT)),
				str(fdef.get("b_type", T.FLOAT)),
				str(fdef.get("c_type", T.FLOAT))
			)
	for v in params.get("variables", []):
		if v is Dictionary:
			g.add_variable(
				str(v.get("name", "v")),
				str(v.get("type", T.FLOAT)),
				v.get("default", null),
				bool(v.get("exported", true)),
				str(v.get("subtype", ""))
			)
	var alias_map: Dictionary = {} # optional user "ref" -> actual allocated node_id
	for n in params.get("nodes", []):
		if n is Dictionary:
			var p = n.get("pos", [100.0, 100.0])
			var pv := Vector2(float(p[0]), float(p[1])) if (p is Array and p.size() >= 2) else Vector2(100, 100)
			var created: Dictionary = g.add_node(str(n.get("type", "")), pv, n.get("props", {}), n.get("inputs", {}))
			if n.has("ref"):
				alias_map[str(n.ref)] = int(created.id)
	for c in params.get("connections", []):
		if c is Dictionary:
			var fn_id := int(alias_map[str(c.from_node)]) if alias_map.has(str(c.from_node)) else int(c.get("from_node", 0))
			var tn_id := int(alias_map[str(c.to_node)]) if alias_map.has(str(c.to_node)) else int(c.get("to_node", 0))
			g.add_connection(fn_id, str(c.get("from_port", "out")), tn_id, str(c.get("to_port", "in")), bool(c.get("is_exec", false)))
	for grp in params.get("groups", []):
		if grp is Dictionary:
			var p = grp.get("pos", [40.0, 40.0])
			var s = grp.get("size", [520.0, 260.0])
			g.add_group(str(grp.get("title", "Group")), Vector2(float(p[0]), float(p[1])), Vector2(float(s[0]), float(s[1])))
	if params.has("debug_trace"):
		g.debug_trace = bool(params.get("debug_trace", false))
	if params.has("breakpoints") and params.breakpoints is Array:
		g.breakpoints.clear()
		for bpid in params.breakpoints:
			var bid := int(alias_map[str(bpid)]) if alias_map.has(str(bpid)) else int(bpid)
			if bid > 0 and not g.breakpoints.has(bid):
				g.breakpoints.append(bid)
	if params.has("rename_variable") and params.rename_variable is Dictionary:
		var rv: Dictionary = params.rename_variable
		g.rename_variable(str(rv.get("old", "")), str(rv.get("new", "")))
	if params.has("rename_function") and params.rename_function is Dictionary:
		var rf: Dictionary = params.rename_function
		g.rename_function(str(rf.get("old", "")), str(rf.get("new", "")))
	if bool(params.get("auto_layout", false)):
		g.auto_layout()

func _save_and_verify_logic(g: RefCounted, auto_fix: bool) -> Dictionary:
	if auto_fix:
		for _pass in 4:
			var iss := Validator.validate(g)
			var fixed_any := false
			for i in iss:
				if not str(i.get("fix_kind", "")).is_empty():
					if Validator.apply_fix(g, i):
						fixed_any = true
			if not fixed_any:
				break
	var comp := Compiler.save_graph(g)
	var gd_parse_ok := true
	var gd_parse_err := ""
	if str(g.target_language) == "gdscript" and bool(comp.get("ok", false)):
		var loaded := ResourceLoader.load(str(g.output_path), "", ResourceLoader.CACHE_MODE_REPLACE)
		if loaded is GDScript:
			var perr := (loaded as GDScript).reload()
			gd_parse_ok = (perr == OK)
			if not gd_parse_ok:
				gd_parse_err = "GDScript reload failed with error code %d" % perr
		else:
			var gs := GDScript.new()
			gs.source_code = str(comp.get("code", ""))
			var perr := gs.reload()
			gd_parse_ok = (perr == OK)
			if not gd_parse_ok:
				gd_parse_err = "GDScript reload failed with error code %d" % perr
	return {
		"ok": bool(comp.get("ok", false)) and gd_parse_ok,
		"graph_path": str(g.source_path),
		"output_path": str(g.output_path),
		"class_name": str(g.class_name_str),
		"base_class": str(g.base_class),
		"target_language": str(g.target_language),
		"gd_parse_ok": gd_parse_ok,
		"gd_parse_err": gd_parse_err,
		"issues": Validator.validate(g),
		"errors": comp.get("errors", []),
		"elapsed_ms": comp.get("elapsed_ms", 0.0),
		"code": str(comp.get("code", "")),
		"header": str(comp.get("header", "")),
	}

# --- 6. LOGIC COMPILE ---
func _act_logic_compile(params: Dictionary) -> Dictionary:
	var gp := str(params.get("graph_path", ""))
	var lang := str(params.get("language", ""))
	if not gp.is_empty():
		var g = GraphModel.load_from_file(gp)
		if g == null:
			return {"ok": false, "error": "Graph not found: " + gp}
		if not lang.is_empty():
			g.target_language = lang
			g.sync_output_extension()
		return _save_and_verify_logic(g, false)

	var all_graphs: Array[String] = []
	_scan_ext("res://", ".nfg.json", all_graphs)
	all_graphs.sort()
	var results: Array = []
	var all_ok := true
	for p in all_graphs:
		var g = GraphModel.load_from_file(p)
		if g == null: continue
		var r := _save_and_verify_logic(g, false)
		r.erase("code"); r.erase("header")
		results.append(r)
		if not bool(r.ok): all_ok = false
	return {"ok": all_ok, "compiled": results.size(), "results": results}

# --- 7. RESOURCE CREATE (class_name Resource + .tres Asset!) ---
func _act_resource_create(params: Dictionary) -> Dictionary:
	var script_path := str(params.get("script_path", ""))
	var cls_name := str(params.get("class_name", "")).strip_edges()
	var created_graph_path := ""

	# Optional Step A: Define & compile a brand-new custom Resource class graph
	if script_path.is_empty():
		var rname := str(params.get("resource_name", cls_name if not cls_name.is_empty() else "CustomData"))
		var g = load("res://addons/nodeforge/core/graph_model.gd").new()
		g.graph_name = T.to_pascal_case(rname)
		g.class_name_str = T.to_pascal_case(cls_name if not cls_name.is_empty() else rname)
		g.base_class = str(params.get("base_class", "Resource"))
		g.target_language = "gdscript"
		var snake := T.sanitize_ident(g.class_name_str.to_snake_case(), "custom_data")
		g.source_path = "res://graphs/%s.nfg.json" % snake
		g.output_path = "res://scripts/%s.gd" % snake
		for fld in params.get("fields", []):
			if fld is Dictionary:
				g.add_variable(
					str(fld.get("name", "val")),
					str(fld.get("type", T.FLOAT)),
					fld.get("default", null),
					true,
					str(fld.get("subtype", ""))
				)
		var sv := _save_and_verify_logic(g, false)
		if not bool(sv.ok):
			return sv
		created_graph_path = str(g.source_path)
		script_path = str(g.output_path)

	# Step B: Instantiate Resource & save .tres asset if requested
	var tres_path := str(params.get("tres_path", ""))
	var saved_tres := ""
	if not tres_path.is_empty():
		var scr := ResourceLoader.load(script_path, "", ResourceLoader.CACHE_MODE_REPLACE)
		if not (scr is Script):
			return {"ok": false, "error": "Failed to load Resource script: " + script_path}
		var inst = (scr as Script).new()
		if not (inst is Resource):
			return {"ok": false, "error": "Script does not extend Resource: " + script_path}
		var vals: Dictionary = params.get("values", {})
		for k in vals:
			var v = vals[k]
			if v is String and (v as String).begins_with("res://") and ResourceLoader.exists(v):
				inst.set(str(k), ResourceLoader.load(v))
			else:
				inst.set(str(k), v)
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(tres_path.get_base_dir()))
		var err := ResourceSaver.save(inst as Resource, tres_path)
		if err != OK:
			return {"ok": false, "error": "ResourceSaver.save failed with error %d" % err}
		saved_tres = tres_path

	return {
		"ok": true,
		"graph_path": created_graph_path,
		"script_path": script_path,
		"class_name": cls_name,
		"tres_path": saved_tres,
	}

# --- 8. SHADER CREATE ---
func _act_shader_create(params: Dictionary) -> Dictionary:
	var sname := str(params.get("shader_name", "custom_shader"))
	var preset_id := str(params.get("preset_id", ""))
	var m: RefCounted = null
	if not preset_id.is_empty():
		m = ShaderTemplates.create_from_template(preset_id, sname)
	else:
		m = load("res://addons/nodeforge/shader/shader_model.gd").new()
		var snake := ST.sanitize_ident(sname, "custom_shader")
		m.shader_name = sname
		m.shader_type = str(params.get("shader_type", "spatial"))
		m.render_mode = str(params.get("render_mode", "opaque"))
		m.cull_mode = str(params.get("cull_mode", "back"))
		m.source_path = "res://shaders/%s.nfs.json" % snake
		m.output_path = "res://shaders/%s.gdshader" % snake

	if params.has("shader_type"): m.shader_type = str(params.shader_type)
	if params.has("render_mode"): m.render_mode = str(params.render_mode)
	if params.has("cull_mode"): m.cull_mode = str(params.cull_mode)
	if params.has("shader_path") and not str(params.shader_path).is_empty(): m.source_path = str(params.shader_path)
	if params.has("output_path") and not str(params.output_path).is_empty(): m.output_path = str(params.output_path)

	for u in params.get("uniforms", []):
		if u is Dictionary:
			var un := str(u.get("name", "param"))
			var existing: Dictionary = m.find_uniform(un)
			if not existing.is_empty():
				existing["default"] = u.get("default", existing.get("default"))
			else:
				m.add_uniform(un, str(u.get("type", ST.FLOAT)), u.get("default", null))

	var alias_map: Dictionary = {}
	for n in params.get("nodes", []):
		if n is Dictionary:
			var p = n.get("pos", [100.0, 100.0])
			var pv := Vector2(float(p[0]), float(p[1])) if (p is Array and p.size() >= 2) else Vector2(100, 100)
			var created: Dictionary = m.add_node(str(n.get("type", "")), pv, n.get("props", {}), n.get("inputs", {}))
			if n.has("ref"): alias_map[str(n.ref)] = int(created.id)
	for c in params.get("connections", []):
		if c is Dictionary:
			var fn_id := int(alias_map[str(c.from_node)]) if alias_map.has(str(c.from_node)) else int(c.get("from_node", 0))
			var tn_id := int(alias_map[str(c.to_node)]) if alias_map.has(str(c.to_node)) else int(c.get("to_node", 0))
			m.add_connection(fn_id, str(c.get("from_port", "")), tn_id, str(c.get("to_port", "")))

	m.save_to_file()
	var sc := ShaderCompiler.new()
	var res := sc.compile_and_write(m)
	var tres_path := ""
	if bool(res.get("ok", false)) and bool(params.get("export_tres", true)):
		var sh := Shader.new()
		sh.code = str(res.code)
		var sm := ShaderMaterial.new()
		var loaded_sh := ResourceLoader.load(str(m.output_path), "", ResourceLoader.CACHE_MODE_REPLACE) as Shader
		sm.shader = loaded_sh if loaded_sh else sh
		_apply_shader_uniforms(sm, m.uniforms)
		tres_path = str(m.output_path).get_basename() + ".tres"
		ResourceSaver.save(sm, tres_path)

	return {
		"ok": bool(res.get("ok", false)),
		"shader_path": str(m.source_path),
		"output_path": str(m.output_path),
		"tres_path": tres_path,
		"shader_type": str(m.shader_type),
		"line_count": int(res.get("line_count", 0)),
		"elapsed_ms": float(res.get("elapsed_ms", 0.0)),
		"errors": res.get("errors", []),
		"code": str(res.get("code", "")),
	}

func _apply_shader_uniforms(sm: ShaderMaterial, uniforms: Array) -> void:
	for u in uniforms:
		var un := ST.sanitize_ident(str(u.get("name", "")))
		var ut := str(u.get("type", ST.FLOAT))
		var dv = u.get("default")
		match ut:
			ST.COLOR:
				if dv is Array and dv.size() >= 3:
					sm.set_shader_parameter(un, Color(float(dv[0]), float(dv[1]), float(dv[2]), float(dv[3]) if dv.size() >= 4 else 1.0))
			ST.FLOAT:
				sm.set_shader_parameter(un, float(dv) if dv != null else 0.5)
			ST.VEC2:
				if dv is Array and dv.size() >= 2:
					sm.set_shader_parameter(un, Vector2(float(dv[0]), float(dv[1])))
			ST.VEC3:
				if dv is Array and dv.size() >= 3:
					sm.set_shader_parameter(un, Vector3(float(dv[0]), float(dv[1]), float(dv[2])))
			ST.TEX2D:
				if dv is String and (dv as String).begins_with("res://") and ResourceLoader.exists(dv):
					sm.set_shader_parameter(un, ResourceLoader.load(dv))

# --- 9. VFX CREATE ---
func _act_vfx_create(params: Dictionary) -> Dictionary:
	var vname := str(params.get("vfx_name", "custom_vfx"))
	var preset_id := str(params.get("preset_id", "energy_explosion"))
	var vm = VfxPresets.create_preset(preset_id, vname)
	var overrides: Dictionary = params.get("overrides", {})
	for k in overrides:
		if k in vm:
			vm.set(k, overrides[k])
	if params.has("output_path") and not str(params.output_path).is_empty():
		vm.output_path = str(params.output_path)
	vm.save_to_file()
	var res: Dictionary = vm.export_tscn()
	return {
		"ok": bool(res.get("ok", false)),
		"vfx_path": str(vm.source_path),
		"output_path": str(vm.output_path),
		"amount": int(vm.amount),
		"lifetime": float(vm.lifetime),
		"particle_shape": str(vm.particle_shape),
		"elapsed_ms": float(res.get("elapsed_ms", 0.0)),
	}

# --- 10. SCENE WIRE & QUICK-SETUP ---
func _act_scene_wire(params: Dictionary) -> Dictionary:
	var sub := str(params.get("wire_action", ""))
	if sub == "quick_setup":
		var tool_id := str(params.get("tool_id", ""))
		if tool_id == "input_map":
			return QuickTools.setup_standard_input_map()
		var scene_path := str(params.get("scene_path", ""))
		if scene_path.is_empty() or not ResourceLoader.exists(scene_path):
			return {"ok": false, "error": "quick_setup tool '%s' requires an existing scene_path (.tscn)" % tool_id}
		var ps := ResourceLoader.load(scene_path) as PackedScene
		var sroot := ps.instantiate()
		var qres: Dictionary = {}
		match tool_id:
			"cinematic_sky": qres = QuickTools.add_cinematic_sky_and_sun(null, sroot)
			"navmesh_floor": qres = QuickTools.drop_proto_navmesh_floor(null, sroot)
			"player_camera_rig": qres = QuickTools.drop_player_and_camera_rig(null, sroot)
			"shader_gallery": qres = QuickTools.drop_shader_showcase_gallery(null, sroot)
			_:
				sroot.free()
				return {"ok": false, "error": "Unknown quick_setup tool_id: " + tool_id}
		var packed := PackedScene.new()
		packed.pack(sroot)
		ResourceSaver.save(packed, scene_path)
		sroot.free()
		return qres

	var scene_path := str(params.get("scene_path", ""))
	if scene_path.is_empty() or not ResourceLoader.exists(scene_path):
		return {"ok": false, "error": "Scene not found: " + scene_path}
	var ps := ResourceLoader.load(scene_path, "", ResourceLoader.CACHE_MODE_REPLACE) as PackedScene
	if ps == null:
		return {"ok": false, "error": "Cannot load PackedScene: " + scene_path}
	var sroot := ps.instantiate()
	var node_path := str(params.get("node_path", "."))
	var target: Node = sroot if (node_path == "." or node_path.is_empty()) else sroot.get_node_or_null(node_path)
	if target == null:
		sroot.free()
		return {"ok": false, "error": "Target node not found in scene: " + node_path}

	match sub:
		"attach_script":
			var sp := str(params.get("script_path", ""))
			var scr := ResourceLoader.load(sp, "", ResourceLoader.CACHE_MODE_REPLACE)
			if not (scr is Script):
				sroot.free()
				return {"ok": false, "error": "Cannot load script: " + sp}
			if target.get_script() != null and target.get_script() != scr:
				sroot.free()
				return {"ok": false, "error": "Existing script protected. Edit its graph or select another node."}
			target.set_script(scr)
			var props_map: Dictionary = params.get("properties", {})
			for pk in props_map:
				var pv = props_map[pk]
				if pv is String and (pv as String).begins_with("res://") and ResourceLoader.exists(pv):
					target.set(str(pk), ResourceLoader.load(pv))
				else:
					target.set(str(pk), pv)
		"apply_material":
			var mp := str(params.get("material_path", ""))
			var mres := ResourceLoader.load(mp, "", ResourceLoader.CACHE_MODE_REPLACE)
			var smat: Material = null
			if mres is Material:
				smat = mres as Material
			elif mres is Shader:
				var sm := ShaderMaterial.new()
				sm.shader = mres as Shader
				smat = sm
			if smat == null:
				sroot.free()
				return {"ok": false, "error": "Cannot load Material or Shader: " + mp}
			if target is GeometryInstance3D:
				(target as GeometryInstance3D).material_override = smat
			elif target is CanvasItem:
				(target as CanvasItem).material = smat
			elif target is WorldEnvironment:
				var we := target as WorldEnvironment
				if we.environment == null: we.environment = Environment.new()
				if we.environment.sky == null: we.environment.sky = Sky.new()
				we.environment.background_mode = Environment.BG_SKY
				we.environment.sky.sky_material = smat
			elif target is GPUParticles3D:
				(target as GPUParticles3D).process_material = smat
			else:
				sroot.free()
				return {"ok": false, "error": "Node class '%s' does not accept a material/shader" % target.get_class()}
		"instance_scene":
			var child_p := str(params.get("prefab_path", ""))
			var cps := ResourceLoader.load(child_p, "", ResourceLoader.CACHE_MODE_REPLACE) as PackedScene
			if cps == null:
				sroot.free()
				return {"ok": false, "error": "Cannot load prefab PackedScene: " + child_p}
			var inst := cps.instantiate()
			if params.has("instance_name") and not str(params.instance_name).is_empty():
				inst.name = str(params.instance_name)
			target.add_child(inst)
			inst.owner = sroot
			var pos_arr = params.get("position", [])
			if inst is Node3D and pos_arr is Array and pos_arr.size() >= 3:
				(inst as Node3D).position = Vector3(float(pos_arr[0]), float(pos_arr[1]), float(pos_arr[2]))
		_:
			sroot.free()
			return {"ok": false, "error": "Unknown wire_action: " + sub}

	var out_ps := PackedScene.new()
	var pack_err := out_ps.pack(sroot)
	var save_err := ResourceSaver.save(out_ps, scene_path) if pack_err == OK else pack_err
	sroot.free()
	return {"ok": save_err == OK, "scene_path": scene_path, "wire_action": sub, "node_path": node_path}

# --- 11. GPU VULKAN 1:1 PREVIEW RENDER ---
func _start_render_preview(params: Dictionary, resp_path: String) -> void:
	_render_resp_path = resp_path
	_render_out_png = str(params.get("out_png", ProjectSettings.globalize_path("res://nodeforge_preview.png")))
	var target_path := str(params.get("asset_path", ""))
	var smode := "spatial"
	var sh_code := ""
	var uniforms: Array = []

	if target_path.ends_with(".nfs.json"):
		var m = ShaderModel.load_from_file(target_path)
		if m == null:
			_write_json(resp_path, {"ok": false, "error": "Shader graph not found: " + target_path})
			quit(1); return
		var res := ShaderCompiler.new().compile(m, -1)
		sh_code = str(res.code)
		smode = str(m.shader_type)
		uniforms = m.uniforms
	elif target_path.ends_with(".gdshader"):
		sh_code = FileAccess.get_file_as_string(target_path)
		if sh_code.contains("shader_type sky;"): smode = "sky"
		elif sh_code.contains("shader_type particles;"): smode = "particles"
		elif sh_code.contains("shader_type canvas_item;"): smode = "post_fx" if sh_code.contains("hint_screen_texture") else "canvas_item"
	elif target_path.ends_with(".nfv.json") or target_path.ends_with(".tscn"):
		var tscn_p := target_path
		if target_path.ends_with(".nfv.json"):
			var vm = VfxModel.load_from_file(target_path)
			if vm: vm.export_tscn(); tscn_p = str(vm.output_path)
		_build_vfx_preview_scene(tscn_p)
		_render_meta = {"asset_path": target_path, "mode": "vfx"}
		_render_wait_frames = 28
		return
	else:
		_write_json(resp_path, {"ok": false, "error": "Unsupported preview asset (expected .nfs.json, .gdshader, .nfv.json, or .tscn): " + target_path})
		quit(1); return

	var sh := Shader.new(); sh.code = sh_code
	var mat := ShaderMaterial.new(); mat.shader = sh
	_apply_shader_uniforms(mat, uniforms)

	_build_shader_preview_scene(mat, smode)
	_render_meta = {"asset_path": target_path, "mode": smode}
	_render_wait_frames = 24

func _build_vfx_preview_scene(tscn_p: String) -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.03, 0.04, 0.07)
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.glow_enabled = true; env.glow_intensity = 0.85; env.glow_bloom = 0.25
	var we := WorldEnvironment.new(); we.environment = env; root.add_child(we)
	var ps := ResourceLoader.load(tscn_p, "", ResourceLoader.CACHE_MODE_REPLACE) as PackedScene
	if ps:
		var inst := ps.instantiate()
		if inst is GPUParticles3D:
			(inst as GPUParticles3D).preprocess = 1.2
			(inst as GPUParticles3D).emitting = true
		root.add_child(inst)
	var cam := Camera3D.new(); cam.fov = 42.0
	cam.look_at_from_position(Vector3(0.0, 1.3, 5.2), Vector3(0.0, 0.5, 0.0), Vector3.UP)
	cam.current = true; root.add_child(cam)

func _build_shader_preview_scene(mat: ShaderMaterial, smode: String) -> void:
	if smode == "canvas_item":
		var bg := ColorRect.new(); bg.color = Color(0.11, 0.13, 0.17); bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); root.add_child(bg)
		var cc := CenterContainer.new(); cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); root.add_child(cc)
		var tr := TextureRect.new(); tr.custom_minimum_size = Vector2(420, 420); tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		var img := Image.create(128, 128, false, Image.FORMAT_RGBA8); img.fill(Color(0, 0, 0, 0))
		for y in 128:
			for x in 128:
				var dx := (float(x) - 64.0) / 44.0; var dy := (float(y) - 64.0) / 54.0
				var dg := absf(dx) * 1.15 + absf(dy)
				if dg < 0.92 and absf(dx) < 0.68:
					img.set_pixel(x, y, Color(0.20, 0.78, 1.0, 1.0))
		tr.texture = ImageTexture.create_from_image(img); tr.material = mat; cc.add_child(tr)
		return

	var env := Environment.new()
	var sky := Sky.new()
	if smode == "sky":
		sky.sky_material = mat
	else:
		var psm := ProceduralSkyMaterial.new()
		psm.sky_top_color = Color(0.05, 0.09, 0.18); psm.sky_horizon_color = Color(0.22, 0.19, 0.32)
		psm.ground_bottom_color = Color(0.02, 0.03, 0.06); psm.ground_horizon_color = Color(0.09, 0.11, 0.18)
		sky.sky_material = psm
	env.background_mode = Environment.BG_SKY; env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY; env.ambient_light_energy = 0.7
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.glow_enabled = true; env.glow_intensity = 0.72; env.glow_bloom = 0.22; env.glow_hdr_threshold = 1.0
	var we := WorldEnvironment.new(); we.environment = env; root.add_child(we)

	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-28.0, 38.0, 0.0); sun.light_energy = 2.0; root.add_child(sun)
	var cam := Camera3D.new(); cam.fov = 45.0; cam.current = true
	if smode == "sky":
		cam.rotation_degrees = Vector3(16.0, 20.0, 0.0)
		root.add_child(cam)
		return
	cam.look_at_from_position(Vector3(0.0, 0.45, 3.9), Vector3(0.0, 0.0, 0.0), Vector3.UP)
	root.add_child(cam)

	if smode == "particles":
		var gp := GPUParticles3D.new(); gp.amount = 280; gp.lifetime = 2.4; gp.preprocess = 1.6; gp.position = Vector3(0.0, -1.1, 0.0)
		gp.visibility_aabb = AABB(Vector3(-5, -5, -5), Vector3(10, 10, 10)); gp.process_material = mat
		var sm := SphereMesh.new(); sm.radius = 0.05; sm.height = 0.10
		var dm := StandardMaterial3D.new(); dm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; dm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD; dm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; dm.vertex_color_use_as_albedo = true
		sm.material = dm; gp.draw_pass_1 = sm; gp.emitting = true; root.add_child(gp)
		return

	var sp := MeshInstance3D.new()
	var smesh := SphereMesh.new(); smesh.radius = 0.9; smesh.height = 1.8; smesh.radial_segments = 64; smesh.rings = 32
	sp.mesh = smesh; sp.rotation_degrees = Vector3(0, 180, 0)
	if smode == "post_fx":
		var dm := StandardMaterial3D.new(); dm.albedo_color = Color(0.95, 0.34, 0.28); dm.metallic = 0.35; dm.roughness = 0.22
		sp.material_override = dm
		var cl := CanvasLayer.new(); root.add_child(cl)
		var cr := ColorRect.new(); cr.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); cr.material = mat; cl.add_child(cr)
	else:
		sp.material_override = mat
	root.add_child(sp)

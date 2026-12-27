@tool
extends RefCounted
## Compiles a NodeForge ShaderModel (*.nfs.json) into clean, zero-overhead Godot 4 .gdshader code!
## Supports:
##  - Fragment & Vertex stages (Vertex Wave / Offset works seamlessly!)
##  - Auto-coercion between Float / Vec2 / Vec3 / Color (no beginner type errors!)
##  - On-demand procedural GLSL helpers (Noise, Voronoi) emitted ONLY when used
##  - Blender-style Solo Node Preview (`solo_node_id > 0` renders any single node directly to ALBEDO!)

const ST = preload("res://addons/nodeforge/shader/shader_types.gd")
const Registry = preload("res://addons/nodeforge/shader/shader_registry.gd")

var _model: RefCounted
var _errors: Array[String] = []
var _need_noise: bool = false
var _need_fbm: bool = false
var _need_voronoi: bool = false
var _need_hex: bool = false
var _need_hsv: bool = false
var _need_world_pos: bool = false
var _need_world_normal: bool = false
var _need_local_pos: bool = false
var _need_screen_tex: bool = false
var _need_depth_tex: bool = false
var _need_cel_light: bool = false
var _cel_shadow_lit: String = "vec3(0.22, 0.16, 0.38)"
var _cel_soft_lit: String = "0.04"
var _cel_spec_lit: String = "0.65"
var _frag_stmts: Array[String] = []
var _vert_stmts: Array[String] = []
var _cache: Dictionary = {} # "stage:node_id.port" -> { "expr": String, "type": String }
var _tmp_id: int = 0

func compile(model: RefCounted, solo_node_id: int = -1) -> Dictionary:
	var t0 := Time.get_ticks_usec()
	_model = model
	_errors.clear()
	_need_noise = false
	_need_fbm = false
	_need_voronoi = false
	_need_hex = false
	_need_hsv = false
	_need_world_pos = false
	_need_world_normal = false
	_need_local_pos = false
	_need_screen_tex = false
	_need_depth_tex = false
	_need_cel_light = false
	_cel_shadow_lit = "vec3(0.22, 0.16, 0.38)"
	_cel_soft_lit = "0.04"
	_cel_spec_lit = "0.65"
	_frag_stmts.clear()
	_vert_stmts.clear()
	_cache.clear()
	_tmp_id = 0

	var out_node: Dictionary = model.find_output_node()
	if out_node.is_empty() and solo_node_id < 0:
		_errors.append("Missing Master Output node.")
		return {"ok": false, "code": "", "errors": _errors.duplicate(), "elapsed_ms": 0.0}

	var stype := str(model.shader_type)
	if not out_node.is_empty():
		var ot := str(out_node.get("type", "out/spatial"))
		if ot == "out/canvas_item": stype = "canvas_item"
		elif ot == "out/post_fx": stype = "post_fx"
	var is_2d := (stype == "canvas_item" or stype == "post_fx")

	var is_solo := solo_node_id > 0
	var frag_tail: Array[String] = []
	var vert_tail: Array[String] = []

	if is_solo:
		var sn: Dictionary = model.find_node(solo_node_id)
		if sn.is_empty():
			is_solo = false
		else:
			var sdef := Registry.get_def(str(sn.get("type", "")))
			var outs: Array = sdef.get("outputs", [])
			if outs.is_empty():
				is_solo = false
			else:
				var first_port := str(outs[0].name)
				var res := _eval_output(solo_node_id, first_port, "frag", 0)
				var rgb := ST.coerce_glsl(res.expr, res.type, ST.COLOR)
				if is_2d:
					frag_tail.append("\tCOLOR = vec4(%s, 1.0);" % rgb)
				else:
					frag_tail.append("\tALBEDO = %s;" % rgb)
					frag_tail.append("\tALPHA = 1.0;")

	if not is_solo:
		var onid := int(out_node.get("id", 0))
		if stype == "canvas_item":
			if not model.get_input_connection(onid, "vertex_offset").is_empty():
				var vo2 := _eval_input(out_node, "vertex_offset", ST.VEC2, "vert")
				vert_tail.append("\tVERTEX += %s;" % vo2.expr)
			var col2 := _eval_input(out_node, "color", ST.COLOR, "frag")
			var alp2 := _eval_input(out_node, "alpha", ST.FLOAT, "frag")
			frag_tail.append("\tCOLOR = vec4(%s, clamp(%s, 0.0, 1.0));" % [col2.expr, alp2.expr])
		elif stype == "post_fx":
			_need_screen_tex = true
			var col_p := _eval_input(out_node, "color", ST.COLOR, "frag")
			var str_p := _eval_input(out_node, "strength", ST.FLOAT, "frag")
			frag_tail.append("\tvec3 _nf_src_scr = texture(_nf_screen_tex, SCREEN_UV).rgb;")
			frag_tail.append("\tCOLOR = vec4(mix(_nf_src_scr, %s, clamp(%s, 0.0, 1.0)), 1.0);" % [col_p.expr, str_p.expr])
		else:
			# 3D Spatial Full PBR!
			if not model.get_input_connection(onid, "vertex_offset").is_empty():
				var vres := _eval_input(out_node, "vertex_offset", ST.VEC3, "vert")
				vert_tail.append("\tVERTEX += %s;" % vres.expr)

			var alb := _eval_input(out_node, "albedo", ST.COLOR, "frag")
			frag_tail.append("\tALBEDO = %s;" % alb.expr)

			if not model.get_input_connection(onid, "emission").is_empty():
				var em := _eval_input(out_node, "emission", ST.COLOR, "frag")
				frag_tail.append("\tEMISSION = %s;" % em.expr)

			var rgh := _eval_input(out_node, "roughness", ST.FLOAT, "frag")
			frag_tail.append("\tROUGHNESS = clamp(%s, 0.0, 1.0);" % rgh.expr)

			var met := _eval_input(out_node, "metallic", ST.FLOAT, "frag")
			frag_tail.append("\tMETALLIC = clamp(%s, 0.0, 1.0);" % met.expr)

			if not model.get_input_connection(onid, "ao").is_empty():
				var ao := _eval_input(out_node, "ao", ST.FLOAT, "frag")
				frag_tail.append("\tAO = clamp(%s, 0.0, 1.0);" % ao.expr)
			if not model.get_input_connection(onid, "specular").is_empty():
				var spc := _eval_input(out_node, "specular", ST.FLOAT, "frag")
				frag_tail.append("\tSPECULAR = clamp(%s, 0.0, 1.0);" % spc.expr)
			if not model.get_input_connection(onid, "clearcoat").is_empty():
				var cc := _eval_input(out_node, "clearcoat", ST.FLOAT, "frag")
				frag_tail.append("\tCLEARCOAT = clamp(%s, 0.0, 1.0);" % cc.expr)
			if not model.get_input_connection(onid, "backlight").is_empty():
				var bl := _eval_input(out_node, "backlight", ST.COLOR, "frag")
				frag_tail.append("\tBACKLIGHT = %s;" % bl.expr)
			if not model.get_input_connection(onid, "normal_map").is_empty():
				var nm := _eval_input(out_node, "normal_map", ST.COLOR, "frag")
				var nd := _eval_input(out_node, "normal_depth", ST.FLOAT, "frag")
				frag_tail.append("\tNORMAL_MAP = %s;" % nm.expr)
				frag_tail.append("\tNORMAL_MAP_DEPTH = %s;" % nd.expr)

			var rmode := str(model.render_mode)
			if rmode in ["transparent", "additive", "transparent_unshaded"] or not model.get_input_connection(onid, "alpha").is_empty():
				var alp := _eval_input(out_node, "alpha", ST.FLOAT, "frag")
				frag_tail.append("\tALPHA = clamp(%s, 0.0, 1.0);" % alp.expr)

			var has_sc_conn: bool = not model.get_input_connection(onid, "alpha_scissor").is_empty()
			var sc_val: float = float(out_node.get("inputs", {}).get("alpha_scissor", 0.0))
			if has_sc_conn or sc_val > 0.001:
				var asc := _eval_input(out_node, "alpha_scissor", ST.FLOAT, "frag")
				frag_tail.append("\tALPHA_SCISSOR_THRESHOLD = clamp(%s, 0.0, 1.0);" % asc.expr)

			# Screen-space Mikkelsen procedural bump mapping (zero normal-map textures needed!)
			if not model.get_input_connection(onid, "bump_height").is_empty():
				var bh := _eval_input(out_node, "bump_height", ST.FLOAT, "frag")
				var bs := _eval_input(out_node, "bump_strength", ST.FLOAT, "frag")
				frag_tail.append("\tfloat _nf_bh = %s;" % bh.expr)
				frag_tail.append("\tvec3 _nf_r1 = cross(dFdy(VERTEX), NORMAL);")
				frag_tail.append("\tvec3 _nf_r2 = cross(NORMAL, dFdx(VERTEX));")
				frag_tail.append("\tfloat _nf_det = dot(dFdx(VERTEX), _nf_r1);")
				frag_tail.append("\tvec3 _nf_grad = sign(_nf_det) * (dFdx(_nf_bh) * _nf_r1 + dFdy(_nf_bh) * _nf_r2);")
				frag_tail.append("\tNORMAL = normalize(abs(_nf_det) * NORMAL - _nf_grad * (%s));" % bs.expr)

	# --- Assemble final .gdshader ---
	var lines: Array[String] = []
	lines.append("// Generated by NodeForge Shader Studio v5.0 (Godot %s) — Zero-Overhead Native GDShader" % Engine.get_version_info().get("string", "4.x"))
	if not str(model.source_path).is_empty():
		lines.append("// @nodeforge_shader: %s" % str(model.source_path))
	lines.append("shader_type canvas_item;" if is_2d else "shader_type spatial;")

	var rmodes: Array[String] = []
	if is_2d:
		if not is_solo and str(model.render_mode) == "additive":
			rmodes.append("blend_add")
		elif is_solo or stype == "post_fx" or str(model.render_mode) in ["unshaded", "transparent_unshaded"]:
			rmodes.append("unshaded")
	else:
		if is_solo:
			rmodes.append("unshaded")
		else:
			match str(model.render_mode):
				"transparent": rmodes.append("blend_mix")
				"additive":
					rmodes.append("blend_add")
					rmodes.append("depth_draw_never")
					rmodes.append("unshaded")
				"unshaded": rmodes.append("unshaded")
				"transparent_unshaded":
					rmodes.append("blend_mix")
					rmodes.append("unshaded")
		if str(model.cull_mode) == "disabled":
			rmodes.append("cull_disabled")
	if not rmodes.is_empty():
		lines.append("render_mode %s;" % ", ".join(rmodes))
	lines.append("")

	# Uniforms (editable in Godot Material Inspector!)
	for u in model.uniforms:
		lines.append(ST.glsl_uniform_decl(
			ST.sanitize_ident(str(u.get("name", "param"))),
			str(u.get("type", ST.FLOAT)),
			u.get("default")
		))
	if not model.uniforms.is_empty():
		lines.append("")

	if _need_screen_tex:
		lines.append("uniform sampler2D _nf_screen_tex : hint_screen_texture, filter_linear_mipmap;")
	if _need_depth_tex:
		lines.append("uniform sampler2D _nf_depth_tex : hint_depth_texture, filter_linear_mipmap;")
	if _need_screen_tex or _need_depth_tex:
		lines.append("")

	if _need_world_pos:
		lines.append("varying vec3 _nf_world_pos;")
	if _need_world_normal:
		lines.append("varying vec3 _nf_world_normal;")
	if _need_local_pos:
		lines.append("varying vec3 _nf_local_pos;")
	if _need_world_pos or _need_world_normal or _need_local_pos:
		lines.append("")

	# Procedural GLSL helpers (emitted ONLY when actually needed!)
	if _need_noise or _need_fbm or _need_voronoi or _need_hex:
		lines.append("float _nf_hash21(vec2 p) {")
		lines.append("\tp = fract(p * vec2(123.34, 456.21));")
		lines.append("\tp += dot(p, p + 45.32);")
		lines.append("\treturn fract(p.x * p.y);")
		lines.append("}")
		lines.append("")

	if _need_noise or _need_fbm:
		lines.append("float _nf_noise(vec2 p) {")
		lines.append("\tvec2 i = floor(p); vec2 f = fract(p);")
		lines.append("\tf = f * f * (3.0 - 2.0 * f);")
		lines.append("\tfloat a = _nf_hash21(i);")
		lines.append("\tfloat b = _nf_hash21(i + vec2(1.0, 0.0));")
		lines.append("\tfloat c = _nf_hash21(i + vec2(0.0, 1.0));")
		lines.append("\tfloat d = _nf_hash21(i + vec2(1.0, 1.0));")
		lines.append("\treturn mix(mix(a, b, f.x), mix(c, d, f.x), f.y);")
		lines.append("}")
		lines.append("")

	if _need_fbm:
		lines.append("float _nf_fbm(vec2 p) {")
		lines.append("\tfloat v = 0.0; float a = 0.5;")
		lines.append("\tfor (int i = 0; i < 4; i++) {")
		lines.append("\t\tv += a * _nf_noise(p);")
		lines.append("\t\tp = p * 2.03 + vec2(17.1, 31.7);")
		lines.append("\t\ta *= 0.5;")
		lines.append("\t}")
		lines.append("\treturn v;")
		lines.append("}")
		lines.append("")

	if _need_hex:
		lines.append("vec2 _nf_hex(vec2 p, float lw) {")
		lines.append("\tvec2 r = vec2(1.0, 1.7320508); vec2 h = r * 0.5;")
		lines.append("\tvec2 a = mod(p, r) - h; vec2 b = mod(p - h, r) - h;")
		lines.append("\tvec2 gv = dot(a, a) < dot(b, b) ? a : b;")
		lines.append("\tvec2 id = p - gv;")
		lines.append("\tvec2 ap = abs(gv);")
		lines.append("\tfloat ed = 0.5 - max(dot(ap, normalize(r)), ap.x);")
		lines.append("\tfloat border = 1.0 - smoothstep(0.0, max(0.01, lw), ed);")
		lines.append("\tfloat cell_id = _nf_hash21(floor(id * 2.0 + 0.5));")
		lines.append("\treturn vec2(clamp(border, 0.0, 1.0), cell_id);")
		lines.append("}")
		lines.append("")

	if _need_hsv:
		lines.append("vec3 _nf_hsv2rgb(vec3 c) {")
		lines.append("\tvec3 p = abs(fract(c.xxx + vec3(1.0, 2.0/3.0, 1.0/3.0)) * 6.0 - 3.0);")
		lines.append("\treturn c.z * mix(vec3(1.0), clamp(p - 1.0, 0.0, 1.0), c.y);")
		lines.append("}")
		lines.append("vec3 _nf_rgb2hsv(vec3 c) {")
		lines.append("\tvec4 K = vec4(0.0, -1.0/3.0, 2.0/3.0, -1.0);")
		lines.append("\tvec4 p = mix(vec4(c.bg, K.wz), vec4(c.gb, K.xy), step(c.b, c.g));")
		lines.append("\tvec4 q = mix(vec4(p.xyw, c.r), vec4(c.r, p.yzx), step(p.x, c.r));")
		lines.append("\tfloat d = q.x - min(q.w, q.y);")
		lines.append("\treturn vec3(abs(q.z + (q.w - q.y) / (6.0 * d + 1e-4)), d / (q.x + 1e-4), q.x);")
		lines.append("}")
		lines.append("")

	if _need_voronoi:
		lines.append("vec2 _nf_voronoi(vec2 x, float t) {")
		lines.append("\tvec2 n = floor(x); vec2 f = fract(x);")
		lines.append("\tfloat md = 8.0; float md2 = 8.0;")
		lines.append("\tfor (int j = -1; j <= 1; j++) {")
		lines.append("\t\tfor (int i = -1; i <= 1; i++) {")
		lines.append("\t\t\tvec2 g = vec2(float(i), float(j));")
		lines.append("\t\t\tfloat h = _nf_hash21(n + g);")
		lines.append("\t\t\tvec2 o = 0.5 + 0.42 * sin(t + 6.2831 * vec2(h, fract(h * 17.3)));")
		lines.append("\t\t\tfloat d = length(g + o - f);")
		lines.append("\t\t\tif (d < md) { md2 = md; md = d; } else if (d < md2) { md2 = d; }")
		lines.append("\t\t}")
		lines.append("\t}")
		lines.append("\treturn vec2(clamp(1.0 - smoothstep(0.03, 0.22, md2 - md), 0.0, 1.0), clamp(md, 0.0, 1.0));")
		lines.append("}")
		lines.append("")

	# Vertex function (only emitted if needed)
	if (not is_2d and (_need_world_pos or _need_world_normal or _need_local_pos)) or not _vert_stmts.is_empty() or not vert_tail.is_empty():
		lines.append("void vertex() {")
		for vs in _vert_stmts:
			lines.append(vs)
		for vt in vert_tail:
			lines.append(vt)
		if not is_2d:
			if _need_world_pos:
				lines.append("\t_nf_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;")
			if _need_world_normal:
				lines.append("\t_nf_world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);")
			if _need_local_pos:
				lines.append("\t_nf_local_pos = VERTEX;")
		lines.append("}")
		lines.append("")

	# Fragment function
	lines.append("void fragment() {")
	for fs in _frag_stmts:
		lines.append(fs)
	for ft in frag_tail:
		lines.append(ft)
	lines.append("}")

	# Optional custom Anime Cel / Toon Lighting function
	if _need_cel_light and not is_solo:
		lines.append("")
		lines.append("void light() {")
		lines.append("\tfloat _nf_ndotl = dot(NORMAL, LIGHT);")
		lines.append("\tfloat _nf_sw = max(0.015, %s);" % _cel_soft_lit)
		lines.append("\tfloat _nf_b1 = smoothstep(0.02 - _nf_sw, 0.02 + _nf_sw, _nf_ndotl);")
		lines.append("\tfloat _nf_b2 = smoothstep(0.48 - _nf_sw, 0.48 + _nf_sw, _nf_ndotl);")
		lines.append("\tfloat _nf_lit = mix(0.18, mix(0.58, 1.0, _nf_b2), _nf_b1);")
		lines.append("\tvec3 _nf_scol = mix(%s, vec3(1.0), _nf_lit);" % _cel_shadow_lit)
		lines.append("\tDIFFUSE_LIGHT += ALBEDO * _nf_scol * LIGHT_COLOR * ATTENUATION * 0.31831;")
		lines.append("\tvec3 _nf_h = normalize(LIGHT + VIEW);")
		lines.append("\tfloat _nf_sp = smoothstep(0.955, 0.975, max(0.0, dot(NORMAL, _nf_h))) * _nf_b2;")
		lines.append("\tSPECULAR_LIGHT += LIGHT_COLOR * ATTENUATION * _nf_sp * (%s) * 0.32;" % _cel_spec_lit)
		lines.append("}")

	var elapsed_ms := float(Time.get_ticks_usec() - t0) / 1000.0
	var code_str := "\n".join(lines) + "\n"
	return {
		"ok": _errors.is_empty(),
		"code": code_str,
		"errors": _errors.duplicate(),
		"elapsed_ms": elapsed_ms,
		"line_count": lines.size(),
		"has_vertex": (not vert_tail.is_empty()),
		"has_bump": code_str.contains("dFdx(_nf_bh)"),
		"has_light": (_need_cel_light and not is_solo),
	}

func compile_and_write(model: RefCounted) -> Dictionary:
	var res := compile(model, -1)
	res["written"] = false
	res["output_path"] = str(model.output_path)
	if not res.ok:
		return res
	var out_p := str(model.output_path)
	if out_p.is_empty():
		return res
	var dir_p := out_p.get_base_dir()
	if not dir_p.is_empty():
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir_p))
	var f := FileAccess.open(out_p, FileAccess.WRITE)
	if f:
		f.store_string(str(res.code))
		f.close()
		res["written"] = true
	return res

func _next_tmp(prefix: String = "v") -> String:
	_tmp_id += 1
	return "_%s_%d" % [prefix, _tmp_id]

func _emit_stmt(stage: String, line: String) -> void:
	if stage == "vert":
		_vert_stmts.append("\t" + line)
	else:
		_frag_stmts.append("\t" + line)

func _in_expr(node: Dictionary, pin_name: String, expected_t: String, stage: String) -> String:
	var r: Dictionary = _eval_input(node, pin_name, expected_t, stage)
	return str(r.get("expr", "0.0"))

func _eval_input(node: Dictionary, pin_name: String, expected_t: String, stage: String) -> Dictionary:
	var nid := int(node.get("id", 0))
	var conn: Dictionary = _model.get_input_connection(nid, pin_name)
	if not conn.is_empty():
		var res := _eval_output(int(conn.from_node), str(conn.from_port), stage, 0)
		return {
			"expr": ST.coerce_glsl(res.expr, res.type, expected_t),
			"type": expected_t if expected_t != ST.ANY else res.type,
		}
	# Default UV pin resolves directly to Godot's UV!
	if pin_name == "uv" and expected_t == ST.VEC2:
		return {"expr": "UV", "type": ST.VEC2}
	var inputs: Dictionary = node.get("inputs", {})
	if inputs.has(pin_name):
		return {"expr": ST.format_glsl_literal(inputs[pin_name], expected_t), "type": expected_t}
	var def := Registry.get_def(str(node.get("type", "")))
	for p in def.get("inputs", []):
		if str(p.name) == pin_name:
			return {"expr": ST.format_glsl_literal(p.get("default"), expected_t), "type": expected_t}
	return {"expr": ST.format_glsl_literal(ST.default_value(expected_t), expected_t), "type": expected_t}

func _eval_output(node_id: int, port_name: String, stage: String, depth: int) -> Dictionary:
	if depth > 48:
		_errors.append("Shader cycle detected at node %d" % node_id)
		return {"expr": "0.0", "type": ST.FLOAT}
	var key := "%s:%d.%s" % [stage, node_id, port_name]
	if _cache.has(key):
		return _cache[key]

	var node: Dictionary = _model.find_node(node_id)
	if node.is_empty():
		return {"expr": "0.0", "type": ST.FLOAT}
	var ntype := str(node.get("type", ""))
	var props: Dictionary = node.get("props", {})
	var res := {"expr": "0.0", "type": ST.FLOAT}

	match ntype:
		"util/reroute":
			res = _eval_input(node, "in", ST.ANY, stage)

		"val/color":
			res = {"expr": ST.format_glsl_literal(props.get("color", [1.0, 1.0, 1.0, 1.0]), ST.COLOR), "type": ST.COLOR}
		"val/float":
			res = {"expr": ST.format_glsl_literal(props.get("value", 0.5), ST.FLOAT), "type": ST.FLOAT}
		"val/vec3":
			var x := _in_expr(node, "x", ST.FLOAT, stage)
			var y := _in_expr(node, "y", ST.FLOAT, stage)
			var z := _in_expr(node, "z", ST.FLOAT, stage)
			res = {"expr": "vec3(%s, %s, %s)" % [x, y, z], "type": ST.VEC3}

		"in/uniform":
			var uname := ST.sanitize_ident(str(props.get("uniform_name", "")), "")
			var udef: Dictionary = _model.find_uniform(uname)
			if udef.is_empty():
				res = {"expr": "0.5", "type": ST.FLOAT}
			else:
				var ut := str(udef.get("type", ST.FLOAT))
				res = {"expr": ("%s.rgb" % uname) if ut == ST.COLOR else uname, "type": ut}

		"in/uv":
			res = {"expr": "UV", "type": ST.VEC2}
		"in/uv_scroll":
			var uv := _in_expr(node, "uv", ST.VEC2, stage)
			var sx := _in_expr(node, "speed_x", ST.FLOAT, stage)
			var sy := _in_expr(node, "speed_y", ST.FLOAT, stage)
			res = {"expr": "(%s + vec2(%s, %s) * TIME)" % [uv, sx, sy], "type": ST.VEC2}
		"in/uv_tile":
			var uv := _in_expr(node, "uv", ST.VEC2, stage)
			var tx := _in_expr(node, "tile_x", ST.FLOAT, stage)
			var ty := _in_expr(node, "tile_y", ST.FLOAT, stage)
			res = {"expr": "(%s * vec2(%s, %s))" % [uv, tx, ty], "type": ST.VEC2}
		"in/time":
			var spd := _in_expr(node, "speed", ST.FLOAT, stage)
			res = {"expr": "(TIME * (%s))" % spd, "type": ST.FLOAT}
		"in/fresnel":
			var pw := _in_expr(node, "power", ST.FLOAT, stage)
			res = {"expr": "pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), max(0.1, %s))" % pw, "type": ST.FLOAT}
		"in/world_pos":
			_need_world_pos = true
			res = {"expr": "(MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz" if stage == "vert" else "_nf_world_pos", "type": ST.VEC3}
		"in/local_pos":
			_need_local_pos = true
			var lsrc := "VERTEX" if stage == "vert" else "_nf_local_pos"
			_cache["%s:%d.pos" % [stage, node_id]] = {"expr": lsrc, "type": ST.VEC3}
			_cache["%s:%d.height" % [stage, node_id]] = {"expr": "clamp(%s.y * 0.5 + 0.5, 0.0, 1.0)" % lsrc, "type": ST.FLOAT}
			return _cache[key]
		"in/normal_world":
			_need_world_normal = true
			var sh := _in_expr(node, "sharpness", ST.FLOAT, stage)
			var off := _in_expr(node, "offset", ST.FLOAT, stage)
			var tn := _next_tmp("wnrm")
			var tm := _next_tmp("topm")
			_emit_stmt(stage, "vec3 %s = normalize(_nf_world_normal);" % tn)
			_emit_stmt(stage, "float %s = clamp(pow(clamp(%s.y + (%s), 0.0, 1.0), max(0.2, %s)), 0.0, 1.0);" % [tm, tn, off, sh])
			_cache["%s:%d.top_mask" % [stage, node_id]] = {"expr": tm, "type": ST.FLOAT}
			_cache["%s:%d.normal" % [stage, node_id]] = {"expr": tn, "type": ST.VEC3}
			return _cache[key]
		"uv/polar":
			var uv := _in_expr(node, "uv", ST.VEC2, stage)
			var zm := _in_expr(node, "zoom", ST.FLOAT, stage)
			var rp := _in_expr(node, "repeat", ST.FLOAT, stage)
			var td := _next_tmp("pdir")
			_emit_stmt(stage, "vec2 %s = (%s) - vec2(0.5);" % [td, uv])
			res = {"expr": "vec2(length(%s) * 2.0 * (%s), (atan(%s.y, %s.x) / 6.28318 + 0.5) * (%s))" % [td, zm, td, td, rp], "type": ST.VEC2}
		"uv/twirl":
			var uv := _in_expr(node, "uv", ST.VEC2, stage)
			var st := _in_expr(node, "strength", ST.FLOAT, stage)
			var spd := _in_expr(node, "speed", ST.FLOAT, stage)
			var td := _next_tmp("twd")
			var ta := _next_tmp("twa")
			var tcs := _next_tmp("twc")
			var tsn := _next_tmp("tws")
			_emit_stmt(stage, "vec2 %s = (%s) - vec2(0.5);" % [td, uv])
			_emit_stmt(stage, "float %s = (%s) * length(%s) + TIME * (%s);" % [ta, st, td, spd])
			_emit_stmt(stage, "float %s = cos(%s); float %s = sin(%s);" % [tcs, ta, tsn, ta])
			res = {"expr": "(vec2(%s.x * %s - %s.y * %s, %s.x * %s + %s.y * %s) + vec2(0.5))" % [td, tcs, td, tsn, td, tsn, td, tcs], "type": ST.VEC2}
		"uv/pixelate":
			var uv := _in_expr(node, "uv", ST.VEC2, stage)
			var px := _in_expr(node, "pixels", ST.FLOAT, stage)
			res = {"expr": "(floor((%s) * max(1.0, %s)) / max(1.0, %s))" % [uv, px, px], "type": ST.VEC2}
		"uv/rotate":
			var uv := _in_expr(node, "uv", ST.VEC2, stage)
			var ang := _in_expr(node, "angle", ST.FLOAT, stage)
			var spd := _in_expr(node, "speed", ST.FLOAT, stage)
			var td := _next_tmp("rtd")
			var ta := _next_tmp("rta")
			var tc := _next_tmp("rtc")
			var ts := _next_tmp("rts")
			_emit_stmt(stage, "vec2 %s = (%s) - vec2(0.5);" % [td, uv])
			_emit_stmt(stage, "float %s = radians(%s) + TIME * (%s);" % [ta, ang, spd])
			_emit_stmt(stage, "float %s = cos(%s); float %s = sin(%s);" % [tc, ta, ts, ta])
			res = {"expr": "(vec2(%s.x * %s - %s.y * %s, %s.x * %s + %s.y * %s) + vec2(0.5))" % [td, tc, td, ts, td, ts, td, tc], "type": ST.VEC2}
		"in/vertex_color":
			_cache["%s:%d.color" % [stage, node_id]] = {"expr": "COLOR.rgb", "type": ST.COLOR}
			_cache["%s:%d.alpha" % [stage, node_id]] = {"expr": "COLOR.a", "type": ST.FLOAT}
			return _cache[key]
		"in/view_dir":
			res = {"expr": "normalize(VIEW)", "type": ST.VEC3}
		"in/screen_uv":
			res = {"expr": "SCREEN_UV", "type": ST.VEC2}

		# --- SMART FX ---
		"fx/fresnel_rim":
			var col := _in_expr(node, "color", ST.COLOR, stage)
			var pw := _in_expr(node, "power", ST.FLOAT, stage)
			var inten := _in_expr(node, "intensity", ST.FLOAT, stage)
			var tm := _next_tmp("fres")
			_emit_stmt(stage, "float %s = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), max(0.1, %s));" % [tm, pw])
			_cache["%s:%d.mask" % [stage, node_id]] = {"expr": tm, "type": ST.FLOAT}
			_cache["%s:%d.glow" % [stage, node_id]] = {"expr": "((%s) * %s * (%s))" % [col, tm, inten], "type": ST.COLOR}
			return _cache[key]

		"fx/hologram":
			_need_world_pos = true
			var col := _in_expr(node, "color", ST.COLOR, stage)
			var lines_n := _in_expr(node, "lines", ST.FLOAT, stage)
			var spd := _in_expr(node, "speed", ST.FLOAT, stage)
			var flk := _in_expr(node, "flicker", ST.FLOAT, stage)
			var tf := _next_tmp("hfres")
			var ts := _next_tmp("hscan")
			var tfl := _next_tmp("hflk")
			var ta := _next_tmp("halp")
			_emit_stmt(stage, "float %s = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 2.4);" % tf)
			_emit_stmt(stage, "float %s = 0.55 + 0.45 * sin(_nf_world_pos.y * (%s) + TIME * (%s) * 4.0);" % [ts, lines_n, spd])
			_emit_stmt(stage, "float %s = 1.0 - (%s) * (0.5 + 0.5 * sin(TIME * 37.0) * sin(TIME * 13.0));" % [tfl, flk])
			_emit_stmt(stage, "float %s = clamp((0.22 + %s * 0.85) * %s * %s, 0.0, 1.0);" % [ta, tf, ts, tfl])
			_cache["%s:%d.alpha" % [stage, node_id]] = {"expr": ta, "type": ST.FLOAT}
			_cache["%s:%d.glow" % [stage, node_id]] = {"expr": "((%s) * (1.2 + %s * 2.6) * %s * %s)" % [col, tf, ts, tfl], "type": ST.COLOR}
			return _cache[key]

		"fx/dissolve":
			_need_noise = true
			var prog := _in_expr(node, "progress", ST.FLOAT, stage)
			var sc := _in_expr(node, "scale", ST.FLOAT, stage)
			var ec := _in_expr(node, "edge_color", ST.COLOR, stage)
			var ew := _in_expr(node, "edge_width", ST.FLOAT, stage)
			var tn := _next_tmp("dn")
			var ta := _next_tmp("da")
			var te := _next_tmp("de")
			_emit_stmt(stage, "float %s = _nf_noise(UV * (%s)) * 0.65 + _nf_noise(UV * (%s) * 2.1 + 3.7) * 0.35;" % [tn, sc, sc])
			_emit_stmt(stage, "float %s = smoothstep((%s) - 0.02, (%s) + 0.02, %s);" % [ta, prog, prog, tn])
			_emit_stmt(stage, "float %s = %s * (1.0 - smoothstep((%s), (%s) + max(0.01, %s), %s));" % [te, ta, prog, prog, ew, tn])
			_cache["%s:%d.alpha" % [stage, node_id]] = {"expr": ta, "type": ST.FLOAT}
			_cache["%s:%d.burn_glow" % [stage, node_id]] = {"expr": "((%s) * %s * 4.5)" % [ec, te], "type": ST.COLOR}
			return _cache[key]

		"fx/pulse_glow":
			var ca := _in_expr(node, "color_a", ST.COLOR, stage)
			var cb := _in_expr(node, "color_b", ST.COLOR, stage)
			var spd := _in_expr(node, "speed", ST.FLOAT, stage)
			var inten := _in_expr(node, "intensity", ST.FLOAT, stage)
			var tw := _next_tmp("pw")
			_emit_stmt(stage, "float %s = 0.5 + 0.5 * sin(TIME * (%s));" % [tw, spd])
			_cache["%s:%d.wave" % [stage, node_id]] = {"expr": tw, "type": ST.FLOAT}
			_cache["%s:%d.glow" % [stage, node_id]] = {"expr": "(mix(%s, %s, %s) * (%s))" % [ca, cb, tw, inten], "type": ST.COLOR}
			return _cache[key]

		"fx/stylized_water":
			var sh := _in_expr(node, "shallow", ST.COLOR, stage)
			var dp := _in_expr(node, "deep", ST.COLOR, stage)
			var spd := _in_expr(node, "speed", ST.FLOAT, stage)
			var hgt := _in_expr(node, "height", ST.FLOAT, stage)
			if port_name == "vertex_wave":
				var tw := _next_tmp("wv")
				_emit_stmt(stage, "float %s = (sin(VERTEX.x * 2.2 + TIME * (%s)) + cos(VERTEX.z * 2.6 - TIME * (%s) * 0.8)) * 0.5 * (%s);" % [tw, spd, spd, hgt])
				res = {"expr": "vec3(0.0, %s, 0.0)" % tw, "type": ST.VEC3}
			else:
				_need_voronoi = true
				var tv := _next_tmp("wvor")
				var tcol := _next_tmp("wcol")
				_emit_stmt(stage, "vec2 %s = _nf_voronoi(UV * 7.0 + vec2(TIME * (%s) * 0.12, -TIME * (%s) * 0.08), TIME * (%s));" % [tv, spd, spd, spd])
				_emit_stmt(stage, "vec3 %s = mix(%s, %s, clamp(%s.y, 0.0, 1.0));" % [tcol, dp, sh, tv])
				_cache["%s:%d.color" % [stage, node_id]] = {"expr": tcol, "type": ST.COLOR}
				_cache["%s:%d.foam" % [stage, node_id]] = {"expr": "(vec3(0.75, 0.96, 1.0) * %s.x * 1.4)" % tv, "type": ST.COLOR}
				return _cache[key]

		"fx/cyber_grid":
			_need_world_pos = true
			var bc := _in_expr(node, "base_color", ST.COLOR, stage)
			var lc := _in_expr(node, "line_color", ST.COLOR, stage)
			var sc := _in_expr(node, "scale", ST.FLOAT, stage)
			var lw := _in_expr(node, "line_width", ST.FLOAT, stage)
			var gp := _in_expr(node, "glow", ST.FLOAT, stage)
			var tg := _next_tmp("grid")
			var tm := _next_tmp("gmask")
			_emit_stmt(stage, "vec2 %s = abs(fract(_nf_world_pos.xz * (%s) - 0.5) - 0.5);" % [tg, sc])
			_emit_stmt(stage, "float %s = 1.0 - smoothstep(0.0, max(0.005, %s), min(%s.x, %s.y));" % [tm, lw, tg, tg])
			_cache["%s:%d.albedo" % [stage, node_id]] = {"expr": "mix(%s, %s, %s)" % [bc, lc, tm], "type": ST.COLOR}
			_cache["%s:%d.emission" % [stage, node_id]] = {"expr": "((%s) * %s * (%s))" % [lc, tm, gp], "type": ST.COLOR}
			return _cache[key]

		"fx/toon_ramp":
			var v := _in_expr(node, "value", ST.FLOAT, stage)
			var sh := _in_expr(node, "shadow", ST.COLOR, stage)
			var lt := _in_expr(node, "lit", ST.COLOR, stage)
			var stp := _in_expr(node, "steps", ST.FLOAT, stage)
			res = {"expr": "mix(%s, %s, clamp(floor(clamp(%s, 0.0, 0.999) * max(1.0, %s)) / max(1.0, (%s) - 1.0), 0.0, 1.0))" % [sh, lt, v, stp, stp], "type": ST.COLOR}

		"fx/portal_vortex":
			_need_fbm = true
			var cc := _in_expr(node, "core_color", ST.COLOR, stage)
			var oc := _in_expr(node, "outer_color", ST.COLOR, stage)
			var sw := _in_expr(node, "swirl", ST.FLOAT, stage)
			var spd := _in_expr(node, "speed", ST.FLOAT, stage)
			var td := _next_tmp("pvd")
			var tr := _next_tmp("pvr")
			var ta := _next_tmp("pva")
			var tn := _next_tmp("pvn")
			var tmask := _next_tmp("pvm")
			_emit_stmt(stage, "vec2 %s = UV - vec2(0.5);" % td)
			_emit_stmt(stage, "float %s = length(%s) * 2.0;" % [tr, td])
			_emit_stmt(stage, "float %s = atan(%s.y, %s.x) + (1.0 - clamp(%s, 0.0, 1.0)) * (%s) - TIME * (%s);" % [ta, td, td, tr, sw, spd])
			_emit_stmt(stage, "float %s = _nf_fbm(vec2(cos(%s) * %s * 3.0 + TIME * 0.4, sin(%s) * %s * 3.0 - TIME * 0.4));" % [tn, ta, tr, ta, tr])
			_emit_stmt(stage, "float %s = smoothstep(1.0, 0.12, %s) * smoothstep(0.18, 0.78, %s + (1.0 - %s) * 0.48);" % [tmask, tr, tn, tr])
			_cache["%s:%d.alpha" % [stage, node_id]] = {"expr": "clamp(%s + smoothstep(0.32, 0.04, %s), 0.0, 1.0)" % [tmask, tr], "type": ST.FLOAT}
			_cache["%s:%d.glow" % [stage, node_id]] = {"expr": "(mix(%s, %s, clamp(smoothstep(0.55, 0.06, %s) + %s * 0.45, 0.0, 1.0)) * (1.2 + %s * 2.4))" % [oc, cc, tr, tn, tmask], "type": ST.COLOR}
			return _cache[key]

		"fx/stylized_fire":
			_need_fbm = true
			var hc := _in_expr(node, "hot_color", ST.COLOR, stage)
			var mc := _in_expr(node, "mid_color", ST.COLOR, stage)
			var spd := _in_expr(node, "speed", ST.FLOAT, stage)
			var sc := _in_expr(node, "scale", ST.FLOAT, stage)
			var tn := _next_tmp("fn")
			var ts := _next_tmp("fsh")
			var ta := _next_tmp("fa")
			_emit_stmt(stage, "float %s = _nf_fbm(vec2(UV.x * (%s), UV.y * (%s) + TIME * (%s)));" % [tn, sc, sc, spd])
			_emit_stmt(stage, "float %s = clamp((1.0 - UV.y) * 1.15 - abs(UV.x - 0.5) * 1.45 + (%s - 0.42) * 0.95, 0.0, 1.0);" % [ts, tn])
			_emit_stmt(stage, "float %s = smoothstep(0.18, 0.42, %s);" % [ta, ts])
			_cache["%s:%d.alpha" % [stage, node_id]] = {"expr": ta, "type": ST.FLOAT}
			_cache["%s:%d.glow" % [stage, node_id]] = {"expr": "(mix(%s, %s, smoothstep(0.35, 0.85, %s)) * %s * 2.8)" % [mc, hc, ts, ta], "type": ST.COLOR}
			return _cache[key]

		"fx/iridescent_foil":
			_need_hsv = true
			var bc := _in_expr(node, "base_color", ST.COLOR, stage)
			var shf := _in_expr(node, "shift", ST.FLOAT, stage)
			var strg := _in_expr(node, "strength", ST.FLOAT, stage)
			var pw := _in_expr(node, "power", ST.FLOAT, stage)
			var tf := _next_tmp("irf")
			var train := _next_tmp("ircol")
			_emit_stmt(stage, "float %s = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), max(0.2, %s));" % [tf, pw])
			_emit_stmt(stage, "vec3 %s = _nf_hsv2rgb(vec3(fract(%s * 1.15 + (%s) + TIME * 0.08), 0.88, 1.0));" % [train, tf, shf])
			_cache["%s:%d.albedo" % [stage, node_id]] = {"expr": "mix(%s, %s, clamp(%s * 0.65, 0.0, 1.0))" % [bc, train, tf], "type": ST.COLOR}
			_cache["%s:%d.sheen" % [stage, node_id]] = {"expr": "(%s * %s * (%s))" % [train, tf, strg], "type": ST.COLOR}
			return _cache[key]

		"fx/glitch_fx":
			_need_noise = true
			var bc := _in_expr(node, "color", ST.COLOR, stage)
			var gc := _in_expr(node, "glitch_color", ST.COLOR, stage)
			var inten := _in_expr(node, "intensity", ST.FLOAT, stage)
			var spd := _in_expr(node, "speed", ST.FLOAT, stage)
			var tb := _next_tmp("glband")
			var tp := _next_tmp("glpulse")
			var tuv := _next_tmp("gluv")
			_emit_stmt(stage, "float %s = _nf_hash21(vec2(floor(UV.y * 18.0), floor(TIME * (%s))));" % [tb, spd])
			_emit_stmt(stage, "float %s = step(0.76, %s) * (%s);" % [tp, tb, inten])
			_emit_stmt(stage, "vec2 %s = UV + vec2((%s - 0.5) * 0.18 * %s, 0.0);" % [tuv, tb, tp])
			_cache["%s:%d.uv_distort" % [stage, node_id]] = {"expr": tuv, "type": ST.VEC2}
			_cache["%s:%d.glow" % [stage, node_id]] = {"expr": "(mix(%s, %s, clamp(%s, 0.0, 1.0)) * (1.2 + %s * 2.2))" % [bc, gc, tp, tp], "type": ST.COLOR}
			return _cache[key]

		"fx/molten_lava":
			_need_voronoi = true
			_need_fbm = true
			var cc := _in_expr(node, "crust_color", ST.COLOR, stage)
			var lc := _in_expr(node, "lava_color", ST.COLOR, stage)
			var sc := _in_expr(node, "scale", ST.FLOAT, stage)
			var spd := _in_expr(node, "speed", ST.FLOAT, stage)
			var tf := _next_tmp("lvf")
			var tv := _next_tmp("lvv")
			var tcr := _next_tmp("lvcrk")
			_emit_stmt(stage, "float %s = _nf_fbm(UV * (%s) * 0.75 + vec2(TIME * (%s) * 0.25, -TIME * (%s) * 0.18));" % [tf, sc, spd, spd])
			_emit_stmt(stage, "vec2 %s = _nf_voronoi(UV * (%s) + vec2(%s * 0.65), TIME * (%s));" % [tv, sc, tf, spd])
			_emit_stmt(stage, "float %s = smoothstep(0.18, 0.85, %s.x);" % [tcr, tv])
			_cache["%s:%d.albedo" % [stage, node_id]] = {"expr": "mix(%s, %s, %s * 0.4)" % [cc, lc, tcr], "type": ST.COLOR}
			_cache["%s:%d.emission" % [stage, node_id]] = {"expr": "((%s) * %s * (1.8 + %s * 2.2))" % [lc, tcr, tf], "type": ST.COLOR}
			_cache["%s:%d.bump" % [stage, node_id]] = {"expr": "((1.0 - %s) * (0.45 + %s * 0.55))" % [tcr, tf], "type": ST.FLOAT}
			return _cache[key]

		"fx/wind_sway":
			var st := _in_expr(node, "strength", ST.FLOAT, stage)
			var spd := _in_expr(node, "speed", ST.FLOAT, stage)
			var gst := _in_expr(node, "gust", ST.FLOAT, stage)
			var tm := _next_tmp("wm")
			var tw := _next_tmp("ww")
			if stage == "vert":
				_emit_stmt(stage, "float %s = clamp(VERTEX.y + 0.8, 0.0, 2.0) * 0.5;" % tm)
				_emit_stmt(stage, "float %s = sin(TIME * (%s) + VERTEX.x * (%s) + VERTEX.z * 1.3) * (%s) * %s;" % [tw, spd, gst, st, tm])
				res = {"expr": "vec3(%s, 0.0, %s * 0.55)" % [tw, tw], "type": ST.VEC3}
			else:
				res = {"expr": "vec3(0.0)", "type": ST.VEC3}

		"fx/refract_glass":
			_need_screen_tex = true
			_need_noise = true
			var tint := _in_expr(node, "tint", ST.COLOR, stage)
			var rstr := _in_expr(node, "refract_str", ST.FLOAT, stage)
			var chrm := _in_expr(node, "chroma", ST.FLOAT, stage)
			var frst := _in_expr(node, "frost", ST.FLOAT, stage)
			var tn := _next_tmp("rgn")
			var toff := _next_tmp("rgoff")
			var tlod := _next_tmp("rglod")
			var trgb := _next_tmp("rgrgb")
			var tfr := _next_tmp("rgfr")
			_emit_stmt(stage, "vec2 %s = vec2(_nf_noise(UV * 8.0 + TIME * 0.18) - 0.5, _nf_noise(UV * 8.0 - TIME * 0.15 + 4.3) - 0.5);" % tn)
			_emit_stmt(stage, "vec2 %s = (NORMAL.xy * 0.72 + %s * (%s)) * (%s);" % [toff, tn, frst, rstr])
			_emit_stmt(stage, "float %s = clamp((%s) * 2.6, 0.0, 4.0);" % [tlod, frst])
			_emit_stmt(stage, "vec3 %s = vec3(textureLod(_nf_screen_tex, clamp(SCREEN_UV + %s * (1.0 + (%s)), vec2(0.002), vec2(0.998)), %s).r, textureLod(_nf_screen_tex, clamp(SCREEN_UV + %s, vec2(0.002), vec2(0.998)), %s).g, textureLod(_nf_screen_tex, clamp(SCREEN_UV + %s * (1.0 - (%s)), vec2(0.002), vec2(0.998)), %s).b);" % [trgb, toff, chrm, tlod, toff, tlod, toff, chrm, tlod])
			_emit_stmt(stage, "float %s = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 2.8);" % tfr)
			_cache["%s:%d.color" % [stage, node_id]] = {"expr": "mix(%s * mix(vec3(1.0), %s, 0.45), %s, %s * 0.52)" % [trgb, tint, tint, tfr], "type": ST.COLOR}
			_cache["%s:%d.glare" % [stage, node_id]] = {"expr": "((%s) * %s * 1.45 + %s * 0.18)" % [tint, tfr, trgb], "type": ST.COLOR}
			_cache["%s:%d.bump" % [stage, node_id]] = {"expr": "(%s.x + 0.5)" % tn, "type": ST.FLOAT}
			return _cache[key]

		"fx/depth_foam":
			_need_depth_tex = true
			_need_noise = true
			var fc := _in_expr(node, "foam_color", ST.COLOR, stage)
			var dr := _in_expr(node, "depth_range", ST.FLOAT, stage)
			var en := _in_expr(node, "edge_noise", ST.FLOAT, stage)
			var spd := _in_expr(node, "speed", ST.FLOAT, stage)
			var traw := _next_tmp("dfraw")
			var tvw := _next_tmp("dfvw")
			var tdif := _next_tmp("dfdif")
			var tn := _next_tmp("dfn")
			var ted := _next_tmp("dfed")
			var trng := _next_tmp("dfrng")
			_emit_stmt(stage, "float %s = texture(_nf_depth_tex, SCREEN_UV).x;" % traw)
			_emit_stmt(stage, "vec4 %s = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, %s, 1.0);" % [tvw, traw])
			_emit_stmt(stage, "float %s = max(0.0, -(%s.z / max(0.0001, %s.w)) - (-VERTEX.z));" % [tdif, tvw, tvw])
			_emit_stmt(stage, "float %s = _nf_noise(UV * 16.0 + vec2(TIME * (%s) * 0.3, -TIME * (%s) * 0.25));" % [tn, spd, spd])
			_emit_stmt(stage, "float %s = 1.0 - smoothstep(0.0, max(0.04, %s), %s + (%s - 0.5) * (%s) * 0.35);" % [ted, dr, tdif, tn, en])
			_emit_stmt(stage, "float %s = clamp(smoothstep(0.38, 0.74, %s + 0.16 * sin(%s * 16.0 - TIME * (%s) * 3.0) * %s), 0.0, 1.0);" % [trng, ted, tdif, spd, ted])
			_cache["%s:%d.foam_mask" % [stage, node_id]] = {"expr": trng, "type": ST.FLOAT}
			_cache["%s:%d.foam_glow" % [stage, node_id]] = {"expr": "((%s) * %s * 0.92)" % [fc, trng], "type": ST.COLOR}
			_cache["%s:%d.depth_fade" % [stage, node_id]] = {"expr": "clamp(%s / max(0.04, %s), 0.0, 1.0)" % [tdif, dr], "type": ST.FLOAT}
			return _cache[key]

		"fx/liquid_potion":
			_need_local_pos = true
			_need_noise = true
			var lc := _in_expr(node, "liquid_color", ST.COLOR, stage)
			var sc := _in_expr(node, "surface_color", ST.COLOR, stage)
			var fl := _in_expr(node, "fill", ST.FLOAT, stage)
			var wb := _in_expr(node, "wobble", ST.FLOAT, stage)
			var twv := _next_tmp("lqwv")
			var tlvl := _next_tmp("lqlv")
			var tin := _next_tmp("lqin")
			var tmen := _next_tmp("lqmn")
			var tbub := _next_tmp("lqbb")
			var tfr := _next_tmp("lqfr")
			_emit_stmt(stage, "float %s = _nf_local_pos.y + (sin(_nf_local_pos.x * 4.8 + TIME * 3.2) + cos(_nf_local_pos.z * 5.1 - TIME * 2.8)) * 0.5 * (%s);" % [twv, wb])
			_emit_stmt(stage, "float %s = mix(-0.78, 0.78, clamp(%s, 0.0, 1.0));" % [tlvl, fl])
			_emit_stmt(stage, "float %s = 1.0 - smoothstep(%s - 0.02, %s + 0.02, %s);" % [tin, tlvl, tlvl, twv])
			_emit_stmt(stage, "float %s = (1.0 - smoothstep(0.0, 0.09, abs(%s - %s))) * %s;" % [tmen, twv, tlvl, tin])
			_emit_stmt(stage, "float %s = smoothstep(0.75, 0.89, _nf_noise(vec2(_nf_local_pos.x * 5.5 + _nf_local_pos.z * 3.2, _nf_local_pos.y * 7.0 - TIME * 2.1))) * %s;" % [tbub, tin])
			_emit_stmt(stage, "float %s = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 2.8);" % tfr)
			_cache["%s:%d.alpha" % [stage, node_id]] = {"expr": tin, "type": ST.FLOAT}
			_cache["%s:%d.color" % [stage, node_id]] = {"expr": "(FRONT_FACING ? mix((%s) * 0.55, %s, clamp(%s * 0.75 + %s * 0.55 + %s * 0.30, 0.0, 1.0)) : mix((%s) * 0.70, %s, 0.35))" % [lc, sc, tmen, tbub, tfr, lc, sc], "type": ST.COLOR}
			_cache["%s:%d.emission" % [stage, node_id]] = {"expr": "((FRONT_FACING ? ((%s) * 0.14 + (%s) * (%s * 0.58 + %s * 0.65 + %s * 0.20)) : (%s) * 0.30) * %s)" % [lc, sc, tmen, tbub, tfr, lc, tin], "type": ST.COLOR}
			return _cache[key]

		"fx/cel_toon":
			_need_cel_light = true
			var bc := _in_expr(node, "base_color", ST.COLOR, stage)
			var rc := _in_expr(node, "rim_color", ST.COLOR, stage)
			var sh_conn: Dictionary = _model.get_input_connection(node_id, "shadow_tint")
			if sh_conn.is_empty():
				_cel_shadow_lit = _in_expr(node, "shadow_tint", ST.COLOR, stage)
			else:
				var sn: Dictionary = _model.find_node(int(sh_conn.from_node))
				if str(sn.get("type", "")) == "in/uniform":
					_cel_shadow_lit = _in_expr(node, "shadow_tint", ST.COLOR, stage)
			if _model.get_input_connection(node_id, "softness").is_empty():
				_cel_soft_lit = _in_expr(node, "softness", ST.FLOAT, stage)
			if _model.get_input_connection(node_id, "specular").is_empty():
				_cel_spec_lit = _in_expr(node, "specular", ST.FLOAT, stage)
			var tfr := _next_tmp("celfr")
			_emit_stmt(stage, "float %s = smoothstep(0.68, 0.75, 1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0));" % tfr)
			_cache["%s:%d.albedo" % [stage, node_id]] = {"expr": bc, "type": ST.COLOR}
			_cache["%s:%d.rim_glow" % [stage, node_id]] = {"expr": "((%s) * %s * 0.62)" % [rc, tfr], "type": ST.COLOR}
			return _cache[key]

		"fx/aurora_nebula":
			_need_fbm = true
			_need_noise = true
			_need_local_pos = true
			var ca := _in_expr(node, "color_a", ST.COLOR, stage)
			var cb := _in_expr(node, "color_b", ST.COLOR, stage)
			var cc := _in_expr(node, "color_c", ST.COLOR, stage)
			var spd := _in_expr(node, "speed", ST.FLOAT, stage)
			var strb := _in_expr(node, "stars", ST.FLOAT, stage)
			var tp := _next_tmp("nbp")
			var tq := _next_tmp("nbq")
			var tr := _next_tmp("nbr")
			var tf := _next_tmp("nbf")
			var tcell := _next_tmp("nbcl")
			var tsh := _next_tmp("nbsh")
			var tst := _next_tmp("nbst")
			var tneb := _next_tmp("nbcol")
			_emit_stmt(stage, "vec2 %s = _nf_local_pos.xy + vec2(_nf_local_pos.z * 0.62, -_nf_local_pos.z * 0.48);" % tp)
			_emit_stmt(stage, "vec2 %s = vec2(_nf_fbm(%s * 1.9 + vec2(TIME * (%s), -TIME * (%s) * 0.6)), _nf_fbm(%s * 1.9 + vec2(5.2, 1.3) - vec2(TIME * (%s) * 0.7, TIME * (%s) * 0.4)));" % [tq, tp, spd, spd, tp, spd, spd])
			_emit_stmt(stage, "float %s = _nf_fbm(%s * 2.2 + %s * 2.1 + vec2(TIME * (%s) * 0.25));" % [tr, tp, tq, spd])
			_emit_stmt(stage, "float %s = smoothstep(0.32, 0.80, %s);" % [tf, tr])
			_emit_stmt(stage, "vec2 %s = %s * 16.0;" % [tcell, tp])
			_emit_stmt(stage, "float %s = _nf_hash21(floor(%s));" % [tsh, tcell])
			_emit_stmt(stage, "float %s = step(0.83, %s) * smoothstep(0.22, 0.04, length(fract(%s) - vec2(0.5))) * (0.6 + 0.4 * sin(TIME * 4.2 + %s * 35.0)) * (%s);" % [tst, tsh, tcell, tsh, strb])
			_emit_stmt(stage, "vec3 %s = mix(%s, %s, clamp(%s.y * 1.4 - 0.15, 0.0, 1.0));" % [tneb, cb, cc, tq])
			_cache["%s:%d.albedo" % [stage, node_id]] = {"expr": "mix(%s, %s, %s * 0.72)" % [ca, tneb, tf], "type": ST.COLOR}
			_cache["%s:%d.emission" % [stage, node_id]] = {"expr": "(%s * pow(%s, 1.8) * 1.10 + vec3(0.92, 0.97, 1.0) * %s * 1.55)" % [tneb, tf, tst], "type": ST.COLOR}
			_cache["%s:%d.mask" % [stage, node_id]] = {"expr": tf, "type": ST.FLOAT}
			return _cache[key]

		"fx/impact_ripple":
			_need_local_pos = true
			var rc := _in_expr(node, "ring_color", ST.COLOR, stage)
			var fq := _in_expr(node, "frequency", ST.FLOAT, stage)
			var spd := _in_expr(node, "speed", ST.FLOAT, stage)
			var sh := _in_expr(node, "sharpness", ST.FLOAT, stage)
			var tm := _next_tmp("ripm")
			_emit_stmt(stage, "float %s = pow(0.5 + 0.5 * sin((length(_nf_local_pos) * 1.4 + _nf_local_pos.y) * (%s) - TIME * (%s) * 3.2), max(1.0, %s));" % [tm, fq, spd, sh])
			_cache["%s:%d.mask" % [stage, node_id]] = {"expr": tm, "type": ST.FLOAT}
			_cache["%s:%d.glow" % [stage, node_id]] = {"expr": "((%s) * %s * 1.55)" % [rc, tm], "type": ST.COLOR}
			return _cache[key]

		"fx/carved_stone":
			_need_voronoi = true
			_need_fbm = true
			var sc := _in_expr(node, "stone_color", ST.COLOR, stage)
			var rc := _in_expr(node, "rune_color", ST.COLOR, stage)
			var scl := _in_expr(node, "scale", ST.FLOAT, stage)
			var gp := _in_expr(node, "glow_power", ST.FLOAT, stage)
			var tv := _next_tmp("stv")
			var tf := _next_tmp("stf")
			var tcr := _next_tmp("stcr")
			var tpls := _next_tmp("stpl")
			_emit_stmt(stage, "vec2 %s = _nf_voronoi(UV * (%s), 0.35);" % [tv, scl])
			_emit_stmt(stage, "float %s = _nf_fbm(UV * (%s) * 2.4);" % [tf, scl])
			_emit_stmt(stage, "float %s = smoothstep(0.38, 0.88, %s.x);" % [tcr, tv])
			_emit_stmt(stage, "float %s = 0.65 + 0.35 * sin(TIME * 2.4 + %s.y * 6.28318);" % [tpls, tv])
			_cache["%s:%d.albedo" % [stage, node_id]] = {"expr": "mix((%s) * (0.45 + %s * 0.55), %s, %s * 0.30)" % [sc, tf, rc, tcr], "type": ST.COLOR}
			_cache["%s:%d.rune_glow" % [stage, node_id]] = {"expr": "((%s) * %s * %s * (%s))" % [rc, tcr, tpls, gp], "type": ST.COLOR}
			_cache["%s:%d.bump" % [stage, node_id]] = {"expr": "((1.0 - %s) * 0.72 + %s * 0.28)" % [tcr, tf], "type": ST.FLOAT}
			return _cache[key]

		# --- 2D SPRITE & SCREEN POST-FX ---
		"fx2d/outline":
			var oc := _in_expr(node, "outline_color", ST.COLOR, stage)
			var thk := _in_expr(node, "thickness", ST.FLOAT, stage)
			var pls := _in_expr(node, "pulse", ST.FLOAT, stage)
			var tbase := _next_tmp("o2b")
			var tsz := _next_tmp("o2s")
			var tmx := _next_tmp("o2m")
			var tedge := _next_tmp("o2e")
			var tgl := _next_tmp("o2g")
			_emit_stmt(stage, "vec4 %s = texture(TEXTURE, UV);" % tbase)
			_emit_stmt(stage, "vec2 %s = TEXTURE_PIXEL_SIZE * max(0.5, %s);" % [tsz, thk])
			_emit_stmt(stage, "float %s = 0.0;" % tmx)
			_emit_stmt(stage, "%s = max(%s, texture(TEXTURE, UV + vec2(%s.x, 0.0)).a);" % [tmx, tmx, tsz])
			_emit_stmt(stage, "%s = max(%s, texture(TEXTURE, UV - vec2(%s.x, 0.0)).a);" % [tmx, tmx, tsz])
			_emit_stmt(stage, "%s = max(%s, texture(TEXTURE, UV + vec2(0.0, %s.y)).a);" % [tmx, tmx, tsz])
			_emit_stmt(stage, "%s = max(%s, texture(TEXTURE, UV - vec2(0.0, %s.y)).a);" % [tmx, tmx, tsz])
			_emit_stmt(stage, "%s = max(%s, texture(TEXTURE, UV + %s * 0.707).a);" % [tmx, tmx, tsz])
			_emit_stmt(stage, "%s = max(%s, texture(TEXTURE, UV - %s * 0.707).a);" % [tmx, tmx, tsz])
			_emit_stmt(stage, "%s = max(%s, texture(TEXTURE, UV + vec2(%s.x, -%s.y) * 0.707).a);" % [tmx, tmx, tsz, tsz])
			_emit_stmt(stage, "%s = max(%s, texture(TEXTURE, UV + vec2(-%s.x, %s.y) * 0.707).a);" % [tmx, tmx, tsz, tsz])
			_emit_stmt(stage, "float %s = clamp(%s - %s.a, 0.0, 1.0);" % [tedge, tmx, tbase])
			_emit_stmt(stage, "float %s = 1.0 + (%s) * (0.5 + 0.5 * sin(TIME * 4.2));" % [tgl, pls])
			_cache["%s:%d.color" % [stage, node_id]] = {"expr": "mix(%s.rgb, (%s) * %s, %s)" % [tbase, oc, tgl, tedge], "type": ST.COLOR}
			_cache["%s:%d.alpha" % [stage, node_id]] = {"expr": "clamp(%s.a + %s, 0.0, 1.0)" % [tbase, tedge], "type": ST.FLOAT}
			return _cache[key]

		"fx2d/holo_foil":
			_need_hsv = true
			var spd := _in_expr(node, "speed", ST.FLOAT, stage)
			var strg := _in_expr(node, "strength", ST.FLOAT, stage)
			var dens := _in_expr(node, "density", ST.FLOAT, stage)
			var tb := _next_tmp("hf2b")
			var td := _next_tmp("hf2d")
			var trb := _next_tmp("hf2r")
			var tsh := _next_tmp("hf2s")
			_emit_stmt(stage, "vec4 %s = texture(TEXTURE, UV);" % tb)
			_emit_stmt(stage, "float %s = (UV.x * 0.8 + UV.y * 0.55) * (%s) + TIME * (%s) * 0.35;" % [td, dens, spd])
			_emit_stmt(stage, "vec3 %s = _nf_hsv2rgb(vec3(fract(%s), 0.88, 1.0));" % [trb, td])
			_emit_stmt(stage, "float %s = pow(0.5 + 0.5 * sin((UV.x - UV.y) * 18.0 + TIME * (%s) * 2.4), 3.0);" % [tsh, spd])
			_cache["%s:%d.color" % [stage, node_id]] = {"expr": "mix(%s.rgb, %s.rgb * 0.55 + %s * (0.85 + %s * 0.9), clamp(%s, 0.0, 1.0))" % [tb, tb, trb, tsh, strg], "type": ST.COLOR}
			_cache["%s:%d.alpha" % [stage, node_id]] = {"expr": "%s.a" % tb, "type": ST.FLOAT}
			return _cache[key]

		"fx2d/dissolve":
			_need_noise = true
			var prog := _in_expr(node, "progress", ST.FLOAT, stage)
			var sc := _in_expr(node, "scale", ST.FLOAT, stage)
			var ec := _in_expr(node, "edge_color", ST.COLOR, stage)
			var ew := _in_expr(node, "edge_width", ST.FLOAT, stage)
			var tb := _next_tmp("d2b")
			var tn := _next_tmp("d2n")
			var ta := _next_tmp("d2a")
			var te := _next_tmp("d2e")
			_emit_stmt(stage, "vec4 %s = texture(TEXTURE, UV);" % tb)
			_emit_stmt(stage, "float %s = _nf_noise(UV * (%s)) * 0.65 + _nf_noise(UV * (%s) * 2.2 + 3.1) * 0.35;" % [tn, sc, sc])
			_emit_stmt(stage, "float %s = smoothstep((%s) - 0.02, (%s) + 0.02, %s);" % [ta, prog, prog, tn])
			_emit_stmt(stage, "float %s = %s * (1.0 - smoothstep((%s), (%s) + max(0.01, %s), %s));" % [te, ta, prog, prog, ew, tn])
			_cache["%s:%d.color" % [stage, node_id]] = {"expr": "mix(%s.rgb, (%s) * 2.4, %s)" % [tb, ec, te], "type": ST.COLOR}
			_cache["%s:%d.alpha" % [stage, node_id]] = {"expr": "(%s.a * %s)" % [tb, ta], "type": ST.FLOAT}
			return _cache[key]

		"post/crt_retro":
			_need_screen_tex = true
			var scl := _in_expr(node, "scanlines", ST.FLOAT, stage)
			var ch := _in_expr(node, "chroma", ST.FLOAT, stage)
			var vig := _in_expr(node, "vignette", ST.FLOAT, stage)
			var crv := _in_expr(node, "curvature", ST.FLOAT, stage)
			var tc := _next_tmp("crt_c")
			var tuv := _next_tmp("crt_uv")
			var tin := _next_tmp("crt_in")
			var trgb := _next_tmp("crt_rgb")
			var tsl := _next_tmp("crt_sl")
			var tvg := _next_tmp("crt_vg")
			_emit_stmt(stage, "vec2 %s = SCREEN_UV * 2.0 - 1.0;" % tc)
			_emit_stmt(stage, "vec2 %s = SCREEN_UV + %s * dot(%s, %s) * (%s) * 0.35;" % [tuv, tc, tc, tc, crv])
			_emit_stmt(stage, "float %s = step(0.0, %s.x) * step(%s.x, 1.0) * step(0.0, %s.y) * step(%s.y, 1.0);" % [tin, tuv, tuv, tuv, tuv])
			_emit_stmt(stage, "vec3 %s = vec3(texture(_nf_screen_tex, clamp(%s + vec2(%s, 0.0), vec2(0.001), vec2(0.999))).r, texture(_nf_screen_tex, clamp(%s, vec2(0.001), vec2(0.999))).g, texture(_nf_screen_tex, clamp(%s - vec2(%s, 0.0), vec2(0.001), vec2(0.999))).b);" % [trgb, tuv, ch, tuv, tuv, ch])
			_emit_stmt(stage, "float %s = 1.0 - (%s) * (0.5 + 0.5 * sin(%s.y * 520.0 + TIME * 4.0));" % [tsl, scl, tuv])
			_emit_stmt(stage, "float %s = clamp(1.0 - dot(%s, %s) * (%s) * 0.65, 0.0, 1.0);" % [tvg, tc, tc, vig])
			res = {"expr": "(%s * %s * %s * %s)" % [trgb, tsl, tvg, tin], "type": ST.COLOR}

		"post/night_vision":
			_need_screen_tex = true
			_need_noise = true
			var tnt := _in_expr(node, "tint", ST.COLOR, stage)
			var gn := _in_expr(node, "gain", ST.FLOAT, stage)
			var grn := _in_expr(node, "grain", ST.FLOAT, stage)
			var vig := _in_expr(node, "vignette", ST.FLOAT, stage)
			var tsrc := _next_tmp("nv_s")
			var tlum := _next_tmp("nv_l")
			var tn := _next_tmp("nv_n")
			var tc := _next_tmp("nv_c")
			var tvg := _next_tmp("nv_v")
			_emit_stmt(stage, "vec3 %s = texture(_nf_screen_tex, SCREEN_UV).rgb;" % tsrc)
			_emit_stmt(stage, "float %s = dot(%s, vec3(0.299, 0.587, 0.114)) * (%s);" % [tlum, tsrc, gn])
			_emit_stmt(stage, "float %s = (_nf_hash21(floor(SCREEN_UV * 360.0) + vec2(fract(TIME * 31.0) * 100.0)) - 0.5) * (%s);" % [tn, grn])
			_emit_stmt(stage, "vec2 %s = SCREEN_UV * 2.0 - 1.0;" % tc)
			_emit_stmt(stage, "float %s = smoothstep(1.35, 0.35, length(%s) * (0.5 + (%s) * 0.75));" % [tvg, tc, vig])
			res = {"expr": "(clamp((%s) * clamp(%s + %s, 0.0, 1.6), vec3(0.0), vec3(1.5)) * %s)" % [tnt, tlum, tn, tvg], "type": ST.COLOR}

		"post/pixel_mosaic":
			_need_screen_tex = true
			var pres := _in_expr(node, "pixel_res", ST.FLOAT, stage)
			var lvls := _in_expr(node, "color_steps", ST.FLOAT, stage)
			var tsz := _next_tmp("px_s")
			var tuv := _next_tmp("px_uv")
			var tcol := _next_tmp("px_c")
			_emit_stmt(stage, "vec2 %s = vec2(max(16.0, (%s) * 1.777), max(16.0, %s));" % [tsz, pres, pres])
			_emit_stmt(stage, "vec2 %s = (floor(SCREEN_UV * %s) + vec2(0.5)) / %s;" % [tuv, tsz, tsz])
			_emit_stmt(stage, "vec3 %s = texture(_nf_screen_tex, clamp(%s, vec2(0.001), vec2(0.999))).rgb;" % [tcol, tuv])
			res = {"expr": "(floor(%s * max(2.0, %s) + 0.5) / max(2.0, %s))" % [tcol, lvls, lvls], "type": ST.COLOR}

		# --- PATTERNS ---
		"pat/noise":
			_need_noise = true
			var uv := _in_expr(node, "uv", ST.VEC2, stage)
			var sc := _in_expr(node, "scale", ST.FLOAT, stage)
			var spd := _in_expr(node, "speed", ST.FLOAT, stage)
			res = {"expr": "_nf_noise((%s) * (%s) + vec2(TIME * (%s), TIME * (%s) * 0.6))" % [uv, sc, spd, spd], "type": ST.FLOAT}

		"pat/voronoi":
			_need_voronoi = true
			var uv := _in_expr(node, "uv", ST.VEC2, stage)
			var sc := _in_expr(node, "scale", ST.FLOAT, stage)
			var spd := _in_expr(node, "speed", ST.FLOAT, stage)
			var tv := _next_tmp("vor")
			_emit_stmt(stage, "vec2 %s = _nf_voronoi((%s) * (%s), TIME * (%s));" % [tv, uv, sc, spd])
			_cache["%s:%d.edges" % [stage, node_id]] = {"expr": "%s.x" % tv, "type": ST.FLOAT}
			_cache["%s:%d.cells" % [stage, node_id]] = {"expr": "%s.y" % tv, "type": ST.FLOAT}
			return _cache[key]

		"pat/checker":
			var uv := _in_expr(node, "uv", ST.VEC2, stage)
			var sc := _in_expr(node, "scale", ST.FLOAT, stage)
			res = {"expr": "mod(floor((%s).x * (%s)) + floor((%s).y * (%s)), 2.0)" % [uv, sc, uv, sc], "type": ST.FLOAT}

		"pat/stripes":
			var uv := _in_expr(node, "uv", ST.VEC2, stage)
			var cnt := _in_expr(node, "count", ST.FLOAT, stage)
			var spd := _in_expr(node, "speed", ST.FLOAT, stage)
			res = {"expr": "(0.5 + 0.5 * sin((%s).y * (%s) * 6.28318 + TIME * (%s) * 4.0))" % [uv, cnt, spd], "type": ST.FLOAT}

		"pat/fbm":
			_need_fbm = true
			var uv := _in_expr(node, "uv", ST.VEC2, stage)
			var sc := _in_expr(node, "scale", ST.FLOAT, stage)
			var spd := _in_expr(node, "speed", ST.FLOAT, stage)
			res = {"expr": "_nf_fbm((%s) * (%s) + vec2(TIME * (%s), -TIME * (%s) * 0.7))" % [uv, sc, spd, spd], "type": ST.FLOAT}

		"pat/hex_grid":
			_need_hex = true
			var uv := _in_expr(node, "uv", ST.VEC2, stage)
			var sc := _in_expr(node, "scale", ST.FLOAT, stage)
			var lw := _in_expr(node, "line_width", ST.FLOAT, stage)
			var th := _next_tmp("hex")
			_emit_stmt(stage, "vec2 %s = _nf_hex((%s) * (%s), %s);" % [th, uv, sc, lw])
			_cache["%s:%d.edges" % [stage, node_id]] = {"expr": "%s.x" % th, "type": ST.FLOAT}
			_cache["%s:%d.cells" % [stage, node_id]] = {"expr": "(0.5 + 0.5 * sin(TIME * 2.2 + %s.y * 6.28318))" % th, "type": ST.FLOAT}
			return _cache[key]

		"pat/radial_grad":
			var uv := _in_expr(node, "uv", ST.VEC2, stage)
			var rad := _in_expr(node, "radius", ST.FLOAT, stage)
			var sft := _in_expr(node, "softness", ST.FLOAT, stage)
			res = {"expr": "(1.0 - smoothstep(max(0.0, (%s) - (%s)), (%s) + max(0.005, %s), length((%s) - vec2(0.5))))" % [rad, sft, rad, sft, uv], "type": ST.FLOAT}

		"pat/gradient_linear":
			var uv := _in_expr(node, "uv", ST.VEC2, stage)
			var ang := _in_expr(node, "angle", ST.FLOAT, stage)
			var ta := _next_tmp("gang")
			_emit_stmt(stage, "float %s = radians(%s);" % [ta, ang])
			res = {"expr": "clamp(dot((%s) - vec2(0.5), vec2(cos(%s), sin(%s))) + 0.5, 0.0, 1.0)" % [uv, ta, ta], "type": ST.FLOAT}

		# --- COLORS & MATH ---
		"col/mix":
			var a := _in_expr(node, "a", ST.COLOR, stage)
			var b := _in_expr(node, "b", ST.COLOR, stage)
			var t := _in_expr(node, "t", ST.FLOAT, stage)
			res = {"expr": "mix(%s, %s, clamp(%s, 0.0, 1.0))" % [a, b, t], "type": ST.COLOR}
		"col/brightness":
			var c := _in_expr(node, "color", ST.COLOR, stage)
			var amt := _in_expr(node, "amount", ST.FLOAT, stage)
			res = {"expr": "((%s) * (%s))" % [c, amt], "type": ST.COLOR}

		"col/ramp3":
			var t := _in_expr(node, "t", ST.FLOAT, stage)
			var lo := _in_expr(node, "low", ST.COLOR, stage)
			var md := _in_expr(node, "mid", ST.COLOR, stage)
			var hi := _in_expr(node, "high", ST.COLOR, stage)
			var mp := _in_expr(node, "mid_pos", ST.FLOAT, stage)
			var tt := _next_tmp("rmpt")
			var tm := _next_tmp("rmpm")
			_emit_stmt(stage, "float %s = clamp(%s, 0.0, 1.0);" % [tt, t])
			_emit_stmt(stage, "float %s = clamp(%s, 0.02, 0.98);" % [tm, mp])
			res = {"expr": "(%s < %s ? mix(%s, %s, %s / %s) : mix(%s, %s, (%s - %s) / (1.0 - %s)))" % [tt, tm, lo, md, tt, tm, md, hi, tt, tm, tm], "type": ST.COLOR}

		"col/hsv_shift":
			_need_hsv = true
			var c := _in_expr(node, "color", ST.COLOR, stage)
			var hue := _in_expr(node, "hue", ST.FLOAT, stage)
			var sat := _in_expr(node, "sat", ST.FLOAT, stage)
			var th := _next_tmp("hsv")
			_emit_stmt(stage, "vec3 %s = _nf_rgb2hsv(%s);" % [th, c])
			res = {"expr": "_nf_hsv2rgb(vec3(fract(%s.x + (%s)), clamp(%s.y * (%s), 0.0, 1.0), %s.z))" % [th, hue, th, sat, th], "type": ST.COLOR}

		"tex/sample":
			var uv := _in_expr(node, "uv", ST.VEC2, stage)
			var conn: Dictionary = _model.get_input_connection(node_id, "tex")
			var tsamp := _next_tmp("tex")
			if conn.is_empty():
				_emit_stmt(stage, "vec4 %s = vec4(1.0);" % tsamp)
			else:
				var tres := _eval_output(int(conn.from_node), str(conn.from_port), stage, depth + 1)
				_emit_stmt(stage, "vec4 %s = texture(%s, %s);" % [tsamp, str(tres.expr), uv])
			_cache["%s:%d.color" % [stage, node_id]] = {"expr": "%s.rgb" % tsamp, "type": ST.COLOR}
			_cache["%s:%d.alpha" % [stage, node_id]] = {"expr": "%s.a" % tsamp, "type": ST.FLOAT}
			return _cache[key]

		"tex/triplanar":
			_need_world_pos = true
			_need_world_normal = true
			var sc := _in_expr(node, "scale", ST.FLOAT, stage)
			var sh := _in_expr(node, "sharpness", ST.FLOAT, stage)
			var conn: Dictionary = _model.get_input_connection(node_id, "tex")
			var tb := _next_tmp("trip_b")
			var tcol := _next_tmp("trip_c")
			if conn.is_empty():
				_emit_stmt(stage, "vec3 %s = vec3(1.0);" % tcol)
			else:
				var tres := _eval_output(int(conn.from_node), str(conn.from_port), stage, depth + 1)
				var tn := str(tres.expr)
				_emit_stmt(stage, "vec3 %s = pow(abs(normalize(_nf_world_normal)), vec3(max(0.5, %s)));" % [tb, sh])
				_emit_stmt(stage, "%s /= max(0.0001, %s.x + %s.y + %s.z);" % [tb, tb, tb, tb])
				_emit_stmt(stage, "vec3 %s = texture(%s, _nf_world_pos.zy * (%s)).rgb * %s.x + texture(%s, _nf_world_pos.xz * (%s)).rgb * %s.y + texture(%s, _nf_world_pos.xy * (%s)).rgb * %s.z;" % [tcol, tn, sc, tb, tn, sc, tb, tn, sc, tb])
			res = {"expr": tcol, "type": ST.COLOR}

		"tex/sprite_sample":
			var uv := _in_expr(node, "uv", ST.VEC2, stage)
			var ts := _next_tmp("spr")
			_emit_stmt(stage, "vec4 %s = texture(TEXTURE, %s);" % [ts, uv])
			_cache["%s:%d.color" % [stage, node_id]] = {"expr": "%s.rgb" % ts, "type": ST.COLOR}
			_cache["%s:%d.alpha" % [stage, node_id]] = {"expr": "%s.a" % ts, "type": ST.FLOAT}
			return _cache[key]

		"tex/screen_sample":
			_need_screen_tex = true
			var has_uv: bool = not _model.get_input_connection(node_id, "uv").is_empty()
			var suv := _in_expr(node, "uv", ST.VEC2, stage) if has_uv else "SCREEN_UV"
			var lod := _in_expr(node, "blur_lod", ST.FLOAT, stage)
			res = {"expr": "textureLod(_nf_screen_tex, clamp(%s, vec2(0.001), vec2(0.999)), clamp(%s, 0.0, 4.0)).rgb" % [suv, lod], "type": ST.COLOR}

		"math/add", "math/sub", "math/mul":
			var op := "+" if ntype == "math/add" else ("-" if ntype == "math/sub" else "*")
			var ra := _eval_input(node, "a", ST.ANY, stage)
			var rb := _eval_input(node, "b", ST.ANY, stage)
			var out_t := _promote_type(ra.type, rb.type)
			var ea := ST.coerce_glsl(ra.expr, ra.type, out_t)
			var eb := ST.coerce_glsl(rb.expr, rb.type, out_t)
			res = {"expr": "(%s %s %s)" % [ea, op, eb], "type": out_t}

		"math/sin":
			var x := _in_expr(node, "x", ST.FLOAT, stage)
			res = {"expr": "(0.5 + 0.5 * sin(%s))" % x, "type": ST.FLOAT}
		"math/smoothstep":
			var x := _in_expr(node, "x", ST.FLOAT, stage)
			var e0 := _in_expr(node, "edge0", ST.FLOAT, stage)
			var e1 := _in_expr(node, "edge1", ST.FLOAT, stage)
			res = {"expr": "smoothstep(%s, %s, %s)" % [e0, e1, x], "type": ST.FLOAT}
		"math/power":
			var b := _in_expr(node, "base", ST.FLOAT, stage)
			var e := _in_expr(node, "exp", ST.FLOAT, stage)
			res = {"expr": "pow(max(0.0001, %s), %s)" % [b, e], "type": ST.FLOAT}
		"math/one_minus":
			var x := _in_expr(node, "x", ST.FLOAT, stage)
			res = {"expr": "(1.0 - (%s))" % x, "type": ST.FLOAT}
		"math/clamp":
			var x := _in_expr(node, "x", ST.FLOAT, stage)
			var lo := _in_expr(node, "lo", ST.FLOAT, stage)
			var hi := _in_expr(node, "hi", ST.FLOAT, stage)
			res = {"expr": "clamp(%s, %s, %s)" % [x, lo, hi], "type": ST.FLOAT}

		"math/remap":
			var x := _in_expr(node, "x", ST.FLOAT, stage)
			var imn := _in_expr(node, "in_min", ST.FLOAT, stage)
			var imx := _in_expr(node, "in_max", ST.FLOAT, stage)
			var omn := _in_expr(node, "out_min", ST.FLOAT, stage)
			var omx := _in_expr(node, "out_max", ST.FLOAT, stage)
			res = {"expr": "mix(%s, %s, clamp(((%s) - (%s)) / max(0.0001, (%s) - (%s)), 0.0, 1.0))" % [omn, omx, x, imn, imx, imn], "type": ST.FLOAT}

		"math/step":
			var e := _in_expr(node, "edge", ST.FLOAT, stage)
			var x := _in_expr(node, "x", ST.FLOAT, stage)
			res = {"expr": "step(%s, %s)" % [e, x], "type": ST.FLOAT}

		"math/abs":
			var x := _in_expr(node, "x", ST.FLOAT, stage)
			res = {"expr": "abs(%s)" % x, "type": ST.FLOAT}

		"math/div":
			var ra := _eval_input(node, "a", ST.ANY, stage)
			var rb := _eval_input(node, "b", ST.ANY, stage)
			var out_t := _promote_type(ra.type, rb.type)
			var ea := ST.coerce_glsl(ra.expr, ra.type, out_t)
			var eb := ST.coerce_glsl(rb.expr, rb.type, out_t)
			var eps := "0.0001" if out_t == ST.FLOAT else ("vec2(0.0001)" if out_t == ST.VEC2 else "vec3(0.0001)")
			res = {"expr": "(%s / max(abs(%s), %s))" % [ea, eb, eps], "type": out_t}
		"math/fract":
			var rx := _eval_input(node, "x", ST.ANY, stage)
			res = {"expr": "fract(%s)" % rx.expr, "type": rx.type}
		"math/floor":
			var rx := _eval_input(node, "x", ST.ANY, stage)
			res = {"expr": "floor(%s)" % rx.expr, "type": rx.type}
		"math/ceil":
			var rx := _eval_input(node, "x", ST.ANY, stage)
			res = {"expr": "ceil(%s)" % rx.expr, "type": rx.type}
		"math/mod":
			res = {"expr": "mod(%s, max(0.0001, %s))" % [_in_expr(node, "a", ST.FLOAT, stage), _in_expr(node, "b", ST.FLOAT, stage)], "type": ST.FLOAT}
		"math/min", "math/max":
			var fn_mm := "min" if ntype == "math/min" else "max"
			var ra := _eval_input(node, "a", ST.ANY, stage)
			var rb := _eval_input(node, "b", ST.ANY, stage)
			var out_t := _promote_type(ra.type, rb.type)
			res = {"expr": "%s(%s, %s)" % [fn_mm, ST.coerce_glsl(ra.expr, ra.type, out_t), ST.coerce_glsl(rb.expr, rb.type, out_t)], "type": out_t}
		"math/cos":
			res = {"expr": "(0.5 + 0.5 * cos(%s))" % _in_expr(node, "x", ST.FLOAT, stage), "type": ST.FLOAT}
		"math/sqrt":
			res = {"expr": "sqrt(max(0.0, %s))" % _in_expr(node, "x", ST.FLOAT, stage), "type": ST.FLOAT}
		"math/atan2":
			res = {"expr": "atan(%s, %s)" % [_in_expr(node, "y", ST.FLOAT, stage), _in_expr(node, "x", ST.FLOAT, stage)], "type": ST.FLOAT}
		"math/mix_num":
			var ra := _eval_input(node, "a", ST.ANY, stage)
			var rb := _eval_input(node, "b", ST.ANY, stage)
			var out_t := _promote_type(ra.type, rb.type)
			var t := _in_expr(node, "t", ST.FLOAT, stage)
			res = {"expr": "mix(%s, %s, clamp(%s, 0.0, 1.0))" % [ST.coerce_glsl(ra.expr, ra.type, out_t), ST.coerce_glsl(rb.expr, rb.type, out_t), t], "type": out_t}

		"vec/dot":
			res = {"expr": "dot(%s, %s)" % [_in_expr(node, "a", ST.VEC3, stage), _in_expr(node, "b", ST.VEC3, stage)], "type": ST.FLOAT}
		"vec/cross":
			res = {"expr": "cross(%s, %s)" % [_in_expr(node, "a", ST.VEC3, stage), _in_expr(node, "b", ST.VEC3, stage)], "type": ST.VEC3}
		"vec/normalize":
			res = {"expr": "normalize(%s)" % _in_expr(node, "v", ST.VEC3, stage), "type": ST.VEC3}
		"vec/length":
			res = {"expr": "length(%s)" % _in_expr(node, "v", ST.VEC3, stage), "type": ST.FLOAT}
		"vec/distance":
			res = {"expr": "distance(%s, %s)" % [_in_expr(node, "a", ST.VEC3, stage), _in_expr(node, "b", ST.VEC3, stage)], "type": ST.FLOAT}
		"vec/split3":
			var v := _in_expr(node, "v", ST.VEC3, stage)
			var tv := _next_tmp("sp3")
			_emit_stmt(stage, "vec3 %s = %s;" % [tv, v])
			_cache["%s:%d.x" % [stage, node_id]] = {"expr": "%s.x" % tv, "type": ST.FLOAT}
			_cache["%s:%d.y" % [stage, node_id]] = {"expr": "%s.y" % tv, "type": ST.FLOAT}
			_cache["%s:%d.z" % [stage, node_id]] = {"expr": "%s.z" % tv, "type": ST.FLOAT}
			return _cache[key]
		"vec/make2":
			res = {"expr": "vec2(%s, %s)" % [_in_expr(node, "x", ST.FLOAT, stage), _in_expr(node, "y", ST.FLOAT, stage)], "type": ST.VEC2}
		"vec/split2":
			var v := _in_expr(node, "v", ST.VEC2, stage)
			var tv := _next_tmp("sp2")
			_emit_stmt(stage, "vec2 %s = %s;" % [tv, v])
			_cache["%s:%d.x" % [stage, node_id]] = {"expr": "%s.x" % tv, "type": ST.FLOAT}
			_cache["%s:%d.y" % [stage, node_id]] = {"expr": "%s.y" % tv, "type": ST.FLOAT}
			return _cache[key]

		"util/glsl_expr":
			var raw := str(props.get("code", "0.0"))
			var ra := _eval_input(node, "a", ST.ANY, stage)
			var rb := _eval_input(node, "b", ST.ANY, stage)
			res = {"expr": "(%s)" % raw.replace("{a}", ra.expr).replace("{b}", rb.expr), "type": _promote_type(ra.type, rb.type)}

		_:
			_errors.append("Unknown shader node %d (%s)" % [node_id, ntype])

	_cache[key] = res
	return res

func _promote_type(a: String, b: String) -> String:
	if a == ST.COLOR or b == ST.COLOR: return ST.COLOR
	if a == ST.VEC3 or b == ST.VEC3: return ST.VEC3
	if a == ST.VEC2 or b == ST.VEC2: return ST.VEC2
	return ST.FLOAT

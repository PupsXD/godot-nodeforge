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
var _need_noise3d: bool = false
var _need_voronoi: bool = false
var _need_voronoi3d: bool = false
var _need_hex: bool = false
var _need_hsv: bool = false
var _need_world_pos: bool = false
var _need_world_normal: bool = false
var _need_local_pos: bool = false
var _need_screen_tex: bool = false
var _need_depth_tex: bool = false
var _need_cel_light: bool = false
var _cur_stype: String = "spatial"
var _cel_shadow_lit: String = "vec3(0.22, 0.16, 0.38)"
var _cel_soft_lit: String = "0.04"
var _cel_spec_lit: String = "0.65"
var _frag_stmts: Array[String] = []
var _vert_stmts: Array[String] = []
var _cache: Dictionary = {} # "stage:node_id.port" -> { "expr": String, "type": String }
var _eval_depth: int = 0
var _eval_stack: Dictionary = {}
var _tmp_id: int = 0

func compile(model: RefCounted, solo_node_id: int = -1) -> Dictionary:
	var t0 := Time.get_ticks_usec()
	_model = model
	_errors.clear()
	_need_noise = false
	_need_fbm = false
	_need_noise3d = false
	_need_voronoi = false
	_need_voronoi3d = false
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
	_eval_depth = 0
	_eval_stack.clear()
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
		elif ot == "out/sky": stype = "sky"
		elif ot == "out/particles": stype = "particles"
	_cur_stype = stype
	var is_2d := (stype == "canvas_item" or stype == "post_fx")
	var is_sky := (stype == "sky")
	var is_ptcl := (stype == "particles")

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
				var res := _eval_output(solo_node_id, first_port, "ptcl" if is_ptcl else ("sky" if is_sky else "frag"), 0)
				var rgb := ST.coerce_glsl(res.expr, res.type, ST.COLOR)
				if is_2d:
					frag_tail.append("\tCOLOR = vec4(%s, 1.0);" % rgb)
				elif is_sky:
					frag_tail.append("\tCOLOR = %s;" % rgb)
				elif is_ptcl:
					frag_tail.append("\tCOLOR = vec4(%s, 1.0);" % rgb)
				else:
					frag_tail.append("\tALBEDO = %s;" % rgb)
					frag_tail.append("\tALPHA = 1.0;")

	if not is_solo:
		var onid := int(out_node.get("id", 0))
		if is_sky:
			var scol := _eval_input(out_node, "color", ST.COLOR, "sky")
			frag_tail.append("\tCOLOR = %s;" % scol.expr)
		elif is_ptcl:
			var pvel := _eval_input(out_node, "velocity", ST.VEC3, "ptcl")
			var pcol := _eval_input(out_node, "color", ST.COLOR, "ptcl")
			var pscl := _eval_input(out_node, "scale", ST.FLOAT, "ptcl")
			var pswl := _eval_input(out_node, "swirl", ST.FLOAT, "ptcl")
			frag_tail.append("\tvec3 _nf_pvel = %s;" % pvel.expr)
			frag_tail.append("\tfloat _nf_pswl = %s;" % pswl.expr)
			frag_tail.append("\tif (abs(_nf_pswl) > 0.001) { vec3 _pr = vec3(TRANSFORM[3].x - EMISSION_TRANSFORM[3].x, 0.0, TRANSFORM[3].z - EMISSION_TRANSFORM[3].z); _nf_pvel += vec3(-_pr.z, 0.0, _pr.x) * _nf_pswl; }")
			frag_tail.append("\tVELOCITY = _nf_pvel;")
			frag_tail.append("\tfloat _nf_psc = max(0.01, %s);" % pscl.expr)
			frag_tail.append("\tTRANSFORM[0] = vec4(_nf_psc, 0.0, 0.0, 0.0);")
			frag_tail.append("\tTRANSFORM[1] = vec4(0.0, _nf_psc, 0.0, 0.0);")
			frag_tail.append("\tTRANSFORM[2] = vec4(0.0, 0.0, _nf_psc, 0.0);")
			frag_tail.append("\tfloat _nf_penv = smoothstep(0.0, 0.10, CUSTOM.y) * (1.0 - smoothstep(0.72, 1.0, CUSTOM.y));")
			frag_tail.append("\tCOLOR = vec4(%s, _nf_penv);" % pcol.expr)
		elif stype == "canvas_item":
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

			if not model.get_input_connection(onid, "discard_mask").is_empty():
				var dm := _eval_input(out_node, "discard_mask", ST.FLOAT, "frag")
				frag_tail.append("\tif ((%s) < 0.5) { discard; }" % dm.expr)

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
			if not model.get_input_connection(onid, "anisotropy").is_empty():
				var an := _eval_input(out_node, "anisotropy", ST.FLOAT, "frag")
				frag_tail.append("\tANISOTROPY = clamp(%s, -1.0, 1.0);" % an.expr)
			if not model.get_input_connection(onid, "rim").is_empty():
				var rm := _eval_input(out_node, "rim", ST.FLOAT, "frag")
				frag_tail.append("\tRIM = clamp(%s, 0.0, 1.0);" % rm.expr)
			if not model.get_input_connection(onid, "sss_strength").is_empty():
				var ss := _eval_input(out_node, "sss_strength", ST.FLOAT, "frag")
				frag_tail.append("\tSSS_STRENGTH = clamp(%s, 0.0, 1.0);" % ss.expr)
			if not model.get_input_connection(onid, "fog").is_empty():
				var fg := _eval_input(out_node, "fog", ST.COLOR, "frag")
				frag_tail.append("\tFOG = vec4(%s, 0.72);" % fg.expr)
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
				frag_tail.append("\tvec3 _nf_slope = clamp((_nf_grad / max(abs(_nf_det), 0.0001)) * (%s) * 0.045, vec3(-1.25), vec3(1.25));" % bs.expr)
				frag_tail.append("\tNORMAL = normalize(NORMAL - _nf_slope);")

	# --- Assemble final .gdshader ---
	var lines: Array[String] = []
	lines.append("// Generated by NodeForge Shader Studio v6.0 (Godot %s) — Zero-Overhead Native GDShader" % Engine.get_version_info().get("string", "4.x"))
	if not str(model.source_path).is_empty():
		lines.append("// @nodeforge_shader: %s" % str(model.source_path))
	lines.append("shader_type %s;" % ("sky" if is_sky else ("particles" if is_ptcl else ("canvas_item" if is_2d else "spatial"))))

	var rmodes: Array[String] = []
	if is_sky or is_ptcl:
		pass
	elif is_2d:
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

	if not is_sky and not is_ptcl:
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

	if is_ptcl:
		lines.append("float _nf_prand(inout uint s) {")
		lines.append("\ts = s * 747796405u + 2891336453u;")
		lines.append("\tuint w = ((s >> ((s >> 28u) + 4u)) ^ s) * 277803737u;")
		lines.append("\treturn float((w >> 22u) ^ w) / 4294967295.0;")
		lines.append("}")
		lines.append("")

	# Procedural GLSL helpers (emitted ONLY when actually needed!)
	if _need_noise or _need_fbm or _need_voronoi or _need_hex:
		lines.append("float _nf_hash21(vec2 p) {")
		lines.append("\tivec2 ip = ivec2(floor(p + 0.5));")
		lines.append("\tuint h = uint(ip.x * 374761393 + ip.y * 668265263);")
		lines.append("\th = (h ^ (h >> 13u)) * 1274126177u;")
		lines.append("\treturn float(h ^ (h >> 16u)) / 4294967295.0;")
		lines.append("}")
		lines.append("")

	if _need_noise or _need_fbm:
		lines.append("float _nf_noise(vec2 p) {")
		lines.append("\tvec2 i = floor(p); vec2 f = p - i;")
		lines.append("\tf = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);")
		lines.append("\tfloat a = _nf_hash21(i);")
		lines.append("\tfloat b = _nf_hash21(i + vec2(1.0, 0.0));")
		lines.append("\tfloat c = _nf_hash21(i + vec2(0.0, 1.0));")
		lines.append("\tfloat d = _nf_hash21(i + vec2(1.0, 1.0));")
		lines.append("\treturn mix(mix(a, b, f.x), mix(c, d, f.x), f.y);")
		lines.append("}")
		lines.append("")

	if _need_fbm:
		lines.append("float _nf_fbm(vec2 p) {")
		lines.append("\tvec2 q = p; float v = 0.0; float a = 0.5;")
		lines.append("\tmat2 rot = mat2(vec2(0.80, 0.60), vec2(-0.60, 0.80));")
		lines.append("\tfor (int i = 0; i < 5; i++) {")
		lines.append("\t\tv += a * _nf_noise(q);")
		lines.append("\t\tq = rot * q * 2.04 + vec2(17.1, 31.7);")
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

	if _need_noise3d or _need_voronoi3d:
		lines.append("float _nf_hash31(vec3 p) {")
		lines.append("\tivec3 ip = ivec3(floor(p + 0.5));")
		lines.append("\tuint h = uint(ip.x * 374761393 + ip.y * 668265263 + ip.z * 2147483647);")
		lines.append("\th = (h ^ (h >> 13u)) * 1274126177u;")
		lines.append("\treturn float(h ^ (h >> 16u)) / 4294967295.0;")
		lines.append("}")
		lines.append("vec3 _nf_hash33(vec3 p) {")
		lines.append("\tvec3 q = fract(p * vec3(443.897, 441.423, 437.195));")
		lines.append("\tq += dot(q, q.yxz + 19.19);")
		lines.append("\treturn fract((q.xxy + q.yxx) * q.zyx);")
		lines.append("}")
		lines.append("")

	if _need_noise3d:
		lines.append("float _nf_noise3d(vec3 p) {")
		lines.append("\tvec3 i = floor(p); vec3 f = p - i;")
		lines.append("\tf = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);")
		lines.append("\tfloat n000 = _nf_hash31(i + vec3(0.0, 0.0, 0.0));")
		lines.append("\tfloat n100 = _nf_hash31(i + vec3(1.0, 0.0, 0.0));")
		lines.append("\tfloat n010 = _nf_hash31(i + vec3(0.0, 1.0, 0.0));")
		lines.append("\tfloat n110 = _nf_hash31(i + vec3(1.0, 1.0, 0.0));")
		lines.append("\tfloat n001 = _nf_hash31(i + vec3(0.0, 0.0, 1.0));")
		lines.append("\tfloat n101 = _nf_hash31(i + vec3(1.0, 0.0, 1.0));")
		lines.append("\tfloat n011 = _nf_hash31(i + vec3(0.0, 1.0, 1.0));")
		lines.append("\tfloat n111 = _nf_hash31(i + vec3(1.0, 1.0, 1.0));")
		lines.append("\tfloat nx00 = mix(n000, n100, f.x); float nx10 = mix(n010, n110, f.x);")
		lines.append("\tfloat nx01 = mix(n001, n101, f.x); float nx11 = mix(n011, n111, f.x);")
		lines.append("\treturn mix(mix(nx00, nx10, f.y), mix(nx01, nx11, f.y), f.z);")
		lines.append("}")
		lines.append("float _nf_fbm3d(vec3 p) {")
		lines.append("\tvec3 q = p; float v = 0.0; float a = 0.5;")
		lines.append("\tfor (int i = 0; i < 3; i++) { v += a * _nf_noise3d(q); q = q * 2.05 + vec3(13.1, 29.7, 41.3); a *= 0.5; }")
		lines.append("\treturn v;")
		lines.append("}")
		lines.append("")

	if _need_voronoi3d:
		lines.append("vec2 _nf_voronoi3d(vec3 x, float t) {")
		lines.append("\tvec3 n = floor(x); vec3 f = fract(x);")
		lines.append("\tfloat md = 8.0; float md2 = 8.0;")
		lines.append("\tfor (int k = -1; k <= 1; k++) {")
		lines.append("\t\tfor (int j = -1; j <= 1; j++) {")
		lines.append("\t\t\tfor (int i = -1; i <= 1; i++) {")
		lines.append("\t\t\t\tvec3 g = vec3(float(i), float(j), float(k));")
		lines.append("\t\t\t\tvec3 h = _nf_hash33(n + g);")
		lines.append("\t\t\t\tvec3 o = 0.5 + 0.40 * sin(t + 6.2831 * h);")
		lines.append("\t\t\t\tfloat d = length(g + o - f);")
		lines.append("\t\t\t\tif (d < md) { md2 = md; md = d; } else if (d < md2) { md2 = d; }")
		lines.append("\t\t\t}")
		lines.append("\t\t}")
		lines.append("\t}")
		lines.append("\treturn vec2(clamp(1.0 - smoothstep(0.04, 0.24, md2 - md), 0.0, 1.0), clamp(md, 0.0, 1.0));")
		lines.append("}")
		lines.append("")

	if is_sky:
		lines.append("void sky() {")
		for fs in _frag_stmts:
			lines.append(fs)
		for ft in frag_tail:
			lines.append(ft)
		lines.append("}")
	elif is_ptcl:
		lines.append("void start() {")
		lines.append("\tuint _s = RANDOM_SEED + INDEX * 1664525u + uint(TIME * 1000.0) * 1013904223u;")
		lines.append("\tfloat _r0 = _nf_prand(_s); float _r1 = _nf_prand(_s); float _r2 = _nf_prand(_s);")
		lines.append("\tCUSTOM = vec4(_r0, 0.0, _r1 * 6.283185, _r2);")
		lines.append("\tfloat _ang = CUSTOM.z; float _rad = 0.18 + _r2 * 0.72;")
		lines.append("\tTRANSFORM = EMISSION_TRANSFORM;")
		lines.append("\tTRANSFORM[3].xyz += vec3(cos(_ang) * _rad, (_r0 - 0.5) * 0.22, sin(_ang) * _rad);")
		lines.append("\tVELOCITY = vec3(cos(_ang) * 0.5, 1.6 + _r0 * 1.1, sin(_ang) * 0.5);")
		lines.append("\tCOLOR = vec4(1.0);")
		lines.append("}")
		lines.append("")
		lines.append("void process() {")
		lines.append("\tCUSTOM.y = clamp(CUSTOM.y + DELTA / max(0.05, LIFETIME), 0.0, 1.0);")
		for fs in _frag_stmts:
			lines.append(fs)
		for ft in frag_tail:
			lines.append(ft)
		lines.append("}")
	else:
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
	# Default UV pin resolves cleanly per shader type!
	if pin_name == "uv" and expected_t == ST.VEC2:
		if _cur_stype == "sky": return {"expr": "SKY_COORDS", "type": ST.VEC2}
		if _cur_stype == "particles": return {"expr": "vec2(CUSTOM.x, CUSTOM.y)", "type": ST.VEC2}
		return {"expr": "UV", "type": ST.VEC2}
	var inputs: Dictionary = node.get("inputs", {})
	if inputs.has(pin_name):
		var iv = inputs[pin_name]
		var lit_t := expected_t
		if lit_t == ST.ANY:
			if iv is Array:
				lit_t = ST.VEC2 if (iv as Array).size() == 2 else ST.VEC3
			else:
				lit_t = ST.FLOAT
		return {"expr": ST.format_glsl_literal(iv, lit_t), "type": lit_t}
	var def := Registry.get_def(str(node.get("type", "")))
	for p in def.get("inputs", []):
		if str(p.name) == pin_name:
			var dv = p.get("default")
			var lit_t := expected_t
			if lit_t == ST.ANY:
				lit_t = ST.VEC3 if (dv is Array and (dv as Array).size() >= 3) else ST.FLOAT
			return {"expr": ST.format_glsl_literal(dv, lit_t), "type": lit_t}
	return {"expr": ST.format_glsl_literal(ST.default_value(expected_t), expected_t), "type": expected_t}

func _eval_output(node_id: int, port_name: String, stage: String, _depth: int = 0) -> Dictionary:
	var key := "%s:%d.%s" % [stage, node_id, port_name]
	if _cache.has(key):
		return _cache[key]
	if _eval_depth > 48 or _eval_stack.has(key):
		_errors.append("Shader cycle detected at node %d" % node_id)
		return {"expr": "0.0", "type": ST.FLOAT}
	_eval_depth += 1
	_eval_stack[key] = true
	var out := _eval_output_body(node_id, port_name, stage, key)
	_eval_stack.erase(key)
	_eval_depth -= 1
	return out

func _eval_output_body(node_id: int, port_name: String, stage: String, key: String) -> Dictionary:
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
			if stage != "vert":
				_need_world_normal = true
			var sh := _in_expr(node, "sharpness", ST.FLOAT, stage)
			var off := _in_expr(node, "offset", ST.FLOAT, stage)
			var tn := _next_tmp("wnrm")
			var tm := _next_tmp("topm")
			var nsrc := "normalize(NORMAL)" if stage == "vert" else "normalize(_nf_world_normal)"
			_emit_stmt(stage, "vec3 %s = %s;" % [tn, nsrc])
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
		"in/normal_view":
			res = {"expr": "normalize(NORMAL)", "type": ST.VEC3}
		"in/fragcoord":
			_cache["%s:%d.xy" % [stage, node_id]] = {"expr": "FRAGCOORD.xy", "type": ST.VEC2}
			_cache["%s:%d.x" % [stage, node_id]] = {"expr": "FRAGCOORD.x", "type": ST.FLOAT}
			_cache["%s:%d.y" % [stage, node_id]] = {"expr": "FRAGCOORD.y", "type": ST.FLOAT}
			return _cache[key]
		"in/camera_pos":
			res = {"expr": "CAMERA_POSITION_WORLD", "type": ST.VEC3}
		"in/object_pos":
			res = {"expr": "NODE_POSITION_WORLD", "type": ST.VEC3}
		"in/front_facing":
			res = {"expr": "(FRONT_FACING ? 1.0 : 0.0)", "type": ST.FLOAT}
		"in/depth_linear":
			_need_depth_tex = true
			var rng := _in_expr(node, "range", ST.FLOAT, stage)
			var traw := _next_tmp("dlraw")
			var tvw := _next_tmp("dlvw")
			var tdif := _next_tmp("dldif")
			var tfd := _next_tmp("dlfd")
			_emit_stmt(stage, "float %s = texture(_nf_depth_tex, SCREEN_UV).x;" % traw)
			_emit_stmt(stage, "vec4 %s = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, %s, 1.0);" % [tvw, traw])
			_emit_stmt(stage, "float %s = max(0.0, -(%s.z / max(0.0001, %s.w)) - (-VERTEX.z));" % [tdif, tvw, tvw])
			_emit_stmt(stage, "float %s = clamp(%s / max(0.04, %s), 0.0, 1.0);" % [tfd, tdif, rng])
			_cache["%s:%d.depth" % [stage, node_id]] = {"expr": tfd, "type": ST.FLOAT}
			_cache["%s:%d.edge" % [stage, node_id]] = {"expr": "(1.0 - %s)" % tfd, "type": ST.FLOAT}
			return _cache[key]
		"in/eye_dir":
			_cache["%s:%d.dir" % [stage, node_id]] = {"expr": "EYEDIR", "type": ST.VEC3}
			_cache["%s:%d.horizon" % [stage, node_id]] = {"expr": "EYEDIR.y", "type": ST.FLOAT}
			return _cache[key]
		"in/sun_dir":
			var tsd := _next_tmp("sund")
			_emit_stmt(stage, "vec3 %s = LIGHT0_ENABLED ? normalize(LIGHT0_DIRECTION) : normalize(vec3(0.36, 0.22, -0.90));" % tsd)
			_cache["%s:%d.dir" % [stage, node_id]] = {"expr": tsd, "type": ST.VEC3}
			_cache["%s:%d.sun_dot" % [stage, node_id]] = {"expr": "max(0.0, dot(normalize(EYEDIR), %s))" % tsd, "type": ST.FLOAT}
			return _cache[key]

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

		"fx/parallax_depth":
			_need_local_pos = true
			_need_noise3d = true
			_need_voronoi3d = true
			var dc := _in_expr(node, "deep_color", ST.COLOR, stage)
			var sc := _in_expr(node, "surface_color", ST.COLOR, stage)
			var dp := _in_expr(node, "depth", ST.FLOAT, stage)
			var scl := _in_expr(node, "scale", ST.FLOAT, stage)
			var lyr := _in_expr(node, "layers", ST.FLOAT, stage)
			var tdir := _next_tmp("pld")
			var tacc := _next_tmp("pla")
			var tflt := _next_tmp("plf")
			var tfr := _next_tmp("plfr")
			var ttop := _next_tmp("pltp")
			_emit_stmt(stage, "vec3 %s = normalize((inverse(MODEL_MATRIX) * vec4((INV_VIEW_MATRIX * vec4(-VIEW, 0.0)).xyz, 0.0)).xyz);" % tdir)
			_emit_stmt(stage, "vec3 %s = vec3(0.0); float %s = 0.0;" % [tacc, tflt])
			_emit_stmt(stage, "int _nf_pl_n = clamp(int(%s), 2, 6);" % lyr)
			_emit_stmt(stage, "for (int _pi = 0; _pi < 6; _pi++) { if (_pi >= _nf_pl_n) break; float _pf = (float(_pi) + 0.5) / float(_nf_pl_n); vec3 _pp = (_nf_local_pos + %s * _pf * (%s)) * (%s); vec2 _pv = _nf_voronoi3d(_pp, TIME * 0.25); float _pn = _nf_fbm3d(_pp * 1.4 - vec3(0.0, TIME * 0.15, 0.0)); float _pc = smoothstep(0.50, 0.92, _pv.x) * (1.0 - _pf * 0.50); float _pg = smoothstep(0.58, 0.88, _pn) * (1.0 - _pf * 0.45); %s += mix((%s) * (0.45 + 0.55 * (1.0 - _pf)), %s, clamp(_pc * 0.82 + _pg * 0.35, 0.0, 1.0)) * (1.0 - _pf * 0.28); %s += _pc; }" % [tdir, dp, scl, tacc, dc, sc, tflt])
			_emit_stmt(stage, "%s /= float(_nf_pl_n); %s = clamp(%s / float(_nf_pl_n) * 1.55, 0.0, 1.0);" % [tacc, tflt, tflt])
			_emit_stmt(stage, "float %s = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 2.8);" % tfr)
			_emit_stmt(stage, "float %s = _nf_voronoi3d(_nf_local_pos * (%s) * 1.5, 0.0).x;" % [ttop, scl])
			_cache["%s:%d.albedo" % [stage, node_id]] = {"expr": "mix(%s, %s, clamp(%s * 0.38 + %s * 0.18, 0.0, 1.0))" % [tacc, sc, tfr, ttop], "type": ST.COLOR}
			_cache["%s:%d.emission" % [stage, node_id]] = {"expr": "(%s * 0.24 + (%s) * (%s * 0.58 + %s * 0.55))" % [tacc, sc, tflt, tfr], "type": ST.COLOR}
			_cache["%s:%d.bump" % [stage, node_id]] = {"expr": "(1.0 - %s * 0.35)" % ttop, "type": ST.FLOAT}
			return _cache[key]

		"fx/matcap":
			var bc := _in_expr(node, "base_color", ST.COLOR, stage)
			var spc := _in_expr(node, "spec_color", ST.COLOR, stage)
			var rmc := _in_expr(node, "rim_color", ST.COLOR, stage)
			var gls := _in_expr(node, "gloss", ST.FLOAT, stage)
			var mtl := _in_expr(node, "metalness", ST.FLOAT, stage)
			var tn := _next_tmp("mcn")
			var tk := _next_tmp("mck")
			var tf := _next_tmp("mcf")
			var tr := _next_tmp("mcr")
			var tb := _next_tmp("mcb")
			var tcol := _next_tmp("mcc")
			_emit_stmt(stage, "vec3 %s = normalize(NORMAL);" % tn)
			_emit_stmt(stage, "float %s = pow(max(0.0, dot(%s, normalize(vec3(-0.36, 0.64, 0.68)))), mix(6.0, 64.0, clamp(%s, 0.0, 1.0)));" % [tk, tn, gls])
			_emit_stmt(stage, "float %s = clamp(dot(%s, normalize(vec3(0.45, 0.35, 0.82))) * 0.5 + 0.5, 0.0, 1.0);" % [tf, tn])
			_emit_stmt(stage, "float %s = pow(1.0 - clamp(%s.z, 0.0, 1.0), 2.4);" % [tr, tn])
			_emit_stmt(stage, "float %s = smoothstep(-0.35, 0.25, %s.y) * (0.45 + 0.55 * (%s));" % [tb, tn, mtl])
			_emit_stmt(stage, "vec3 %s = (%s) * mix(0.22, 1.05, %s * 0.62 + %s * 0.38) + (%s) * (%s * (0.85 + (%s) * 0.70)) + (%s) * (%s * 0.78);" % [tcol, bc, tf, tb, spc, tk, mtl, rmc, tr])
			_cache["%s:%d.albedo" % [stage, node_id]] = {"expr": "%s * 0.28" % tcol, "type": ST.COLOR}
			_cache["%s:%d.emission" % [stage, node_id]] = {"expr": "%s * 0.72" % tcol, "type": ST.COLOR}
			return _cache[key]

		# --- SKY & GPU PARTICLES SMART BLOCKS ---
		"sky/stylized_day":
			_need_fbm = true
			var zen := _in_expr(node, "zenith", ST.COLOR, stage)
			var hor := _in_expr(node, "horizon", ST.COLOR, stage)
			var gnd := _in_expr(node, "ground", ST.COLOR, stage)
			var sun := _in_expr(node, "sun_color", ST.COLOR, stage)
			var csp := _in_expr(node, "cloud_speed", ST.FLOAT, stage)
			var ccv := _in_expr(node, "cloud_cover", ST.FLOAT, stage)
			var ted := _next_tmp("sked")
			var tsd := _next_tmp("sksd")
			var tsky := _next_tmp("skbg")
			var tsdot := _next_tmp("skdt")
			var tsglw := _next_tmp("sksg")
			var tcuv := _next_tmp("skcu")
			var tcn := _next_tmp("skcn")
			var tcm := _next_tmp("skcm")
			var tcl := _next_tmp("skcl")
			_emit_stmt(stage, "vec3 %s = normalize(EYEDIR);" % ted)
			_emit_stmt(stage, "vec3 %s = LIGHT0_ENABLED ? normalize(LIGHT0_DIRECTION) : normalize(vec3(0.32, 0.22, -0.92));" % tsd)
			_emit_stmt(stage, "vec3 %s = %s.y >= 0.0 ? mix(%s, %s, pow(clamp(%s.y, 0.0, 1.0), 0.52)) : mix(%s, %s, pow(clamp(-%s.y, 0.0, 1.0), 0.38));" % [tsky, ted, hor, zen, ted, hor, gnd, ted])
			_emit_stmt(stage, "float %s = max(0.0, dot(%s, %s));" % [tsdot, ted, tsd])
			_emit_stmt(stage, "vec3 %s = (%s) * (smoothstep(0.9978, 0.9993, %s) * 1.45 + pow(%s, 36.0) * 0.42 + pow(%s, 6.0) * 0.16);" % [tsglw, sun, tsdot, tsdot, tsdot])
			_emit_stmt(stage, "vec2 %s = %s.xz / (max(0.04, %s.y) + 0.22) * 1.15 + vec2(TIME * (%s), -TIME * (%s) * 0.45);" % [tcuv, ted, ted, csp, csp])
			_emit_stmt(stage, "float %s = _nf_fbm(%s + vec2(_nf_fbm(%s * 0.7 + vec2(3.1, 1.4)) * 0.65)) * 0.72 + _nf_fbm(%s * 2.4 + vec2(4.2, 1.7)) * 0.28;" % [tcn, tcuv, tcuv, tcuv])
			_emit_stmt(stage, "float %s = smoothstep(1.0 - clamp(%s, 0.1, 0.9), 1.0 - clamp(%s, 0.1, 0.9) + 0.26, %s) * smoothstep(0.03, 0.22, %s.y);" % [tcm, ccv, ccv, tcn, ted])
			_emit_stmt(stage, "vec3 %s = mix((%s) * 0.55 + (%s) * 0.45, mix(vec3(1.0, 0.96, 0.90), %s, 0.55), clamp(%s * 0.85 + pow(%s, 6.0) * 0.55, 0.0, 1.0));" % [tcl, hor, zen, sun, tcn, tsdot])
			res = {"expr": "(mix(%s + %s, %s, %s * 0.86))" % [tsky, tsglw, tcl, tcm], "type": ST.COLOR}

		"sky/cosmic_aurora":
			_need_fbm = true
			_need_noise3d = true
			var nc := _in_expr(node, "night_color", ST.COLOR, stage)
			var aa := _in_expr(node, "aurora_a", ST.COLOR, stage)
			var ab := _in_expr(node, "aurora_b", ST.COLOR, stage)
			var spd := _in_expr(node, "speed", ST.FLOAT, stage)
			var sdns := _in_expr(node, "star_density", ST.FLOAT, stage)
			var ted := _next_tmp("aued")
			var tbg := _next_tmp("aubg")
			var tsg := _next_tmp("ausg")
			var tsh := _next_tmp("aush")
			var tst := _next_tmp("aust")
			var tauv := _next_tmp("auuv")
			var tcur := _next_tmp("aucr")
			var trbn := _next_tmp("aurb")
			var tcol := _next_tmp("aucl")
			_emit_stmt(stage, "vec3 %s = normalize(EYEDIR);" % ted)
			_emit_stmt(stage, "vec3 %s = mix((%s) * 1.45, (%s) * 0.35, smoothstep(-0.05, 0.65, %s.y));" % [tbg, nc, nc, ted])
			_emit_stmt(stage, "vec3 %s = %s * 105.0;" % [tsg, ted])
			_emit_stmt(stage, "vec3 %s = _nf_hash33(floor(%s));" % [tsh, tsg])
			_emit_stmt(stage, "float %s = step(0.952, %s.x) * smoothstep(0.32, 0.06, length(fract(%s) - vec3(0.5))) * (0.65 + 0.35 * sin(TIME * 3.5 + %s.y * 42.0)) * smoothstep(-0.02, 0.14, %s.y) * (%s);" % [tst, tsh, tsg, tsh, ted, sdns])
			_emit_stmt(stage, "vec2 %s = %s.xz / (max(0.05, %s.y) + 0.35);" % [tauv, ted, ted])
			_emit_stmt(stage, "float %s = _nf_fbm(%s * 1.35 + vec2(TIME * (%s) * 0.22, -TIME * (%s) * 0.14));" % [tcur, tauv, spd, spd])
			_emit_stmt(stage, "float %s = smoothstep(0.05, 0.26, %s.y) * (1.0 - smoothstep(0.38, 0.82, %s.y)) * pow(0.5 + 0.5 * sin(%s.x * 3.6 + %s.y * 2.2 + %s * 6.5 + TIME * (%s)), 3.0) * smoothstep(0.24, 0.72, %s);" % [trbn, ted, ted, tauv, tauv, tcur, spd, tcur])
			_emit_stmt(stage, "vec3 %s = mix(%s, %s, clamp(smoothstep(0.16, 0.56, %s.y) + (%s - 0.3) * 0.55, 0.0, 1.0));" % [tcol, aa, ab, ted, tcur])
			res = {"expr": "(%s + vec3(0.86, 0.94, 1.0) * %s * 1.25 + %s * %s * 1.35)" % [tbg, tst, tcol, trbn], "type": ST.COLOR}

		"ptcl/vortex_field":
			var cc := _in_expr(node, "core_color", ST.COLOR, stage)
			var oc := _in_expr(node, "outer_color", ST.COLOR, stage)
			var sw := _in_expr(node, "swirl_speed", ST.FLOAT, stage)
			var lf := _in_expr(node, "lift_speed", ST.FLOAT, stage)
			var rd := _in_expr(node, "radius", ST.FLOAT, stage)
			var tpos := _next_tmp("vp_p")
			var trad := _next_tmp("vp_r")
			var ttan := _next_tmp("vp_t")
			var tpull := _next_tmp("vp_in")
			var tvel := _next_tmp("vp_v")
			_emit_stmt(stage, "vec3 %s = TRANSFORM[3].xyz - EMISSION_TRANSFORM[3].xyz;" % tpos)
			_emit_stmt(stage, "vec2 %s = vec2(%s.x, %s.z);" % [trad, tpos, tpos])
			_emit_stmt(stage, "float _nf_vr = max(0.08, length(%s));" % trad)
			_emit_stmt(stage, "vec3 %s = vec3(-%s.y / _nf_vr, 0.0, %s.x / _nf_vr);" % [ttan, trad, trad])
			_emit_stmt(stage, "float _nf_tr = (%s) * (0.28 + 0.78 * CUSTOM.y) * (0.70 + 0.45 * CUSTOM.w);" % rd)
			_emit_stmt(stage, "vec3 %s = vec3(%s.x / _nf_vr, 0.0, %s.y / _nf_vr) * (_nf_tr - _nf_vr) * 4.2;" % [tpull, trad, trad])
			_emit_stmt(stage, "vec3 %s = %s * (%s) + %s + vec3(0.0, (%s) * (0.75 + 0.5 * CUSTOM.x), 0.0);" % [tvel, ttan, sw, tpull, lf])
			_cache["%s:%d.velocity" % [stage, node_id]] = {"expr": tvel, "type": ST.VEC3}
			_cache["%s:%d.color" % [stage, node_id]] = {"expr": "(mix(%s, %s, clamp(CUSTOM.y * 1.10, 0.0, 1.0)) * 0.82)" % [cc, oc], "type": ST.COLOR}
			_cache["%s:%d.scale" % [stage, node_id]] = {"expr": "(0.38 + 0.62 * sin(CUSTOM.y * 3.14159) * (0.65 + 0.45 * CUSTOM.x))", "type": ST.FLOAT}
			return _cache[key]

		"ptcl/fountain_burst":
			var hc := _in_expr(node, "hot_color", ST.COLOR, stage)
			var cc := _in_expr(node, "cool_color", ST.COLOR, stage)
			var bs := _in_expr(node, "burst_speed", ST.FLOAT, stage)
			var gr := _in_expr(node, "gravity", ST.FLOAT, stage)
			var sp := _in_expr(node, "spread", ST.FLOAT, stage)
			var tage := _next_tmp("fb_age")
			var tspd := _next_tmp("fb_sp")
			var tvel := _next_tmp("fb_v")
			_emit_stmt(stage, "float %s = CUSTOM.y * LIFETIME;" % tage)
			_emit_stmt(stage, "float %s = (%s) * (0.30 + 0.70 * CUSTOM.w) * (%s);" % [tspd, sp, bs])
			_emit_stmt(stage, "vec3 %s = vec3(cos(CUSTOM.z) * %s, (%s) * (0.75 + 0.45 * CUSTOM.x) - (%s) * %s, sin(CUSTOM.z) * %s);" % [tvel, tspd, bs, gr, tage, tspd])
			_cache["%s:%d.velocity" % [stage, node_id]] = {"expr": tvel, "type": ST.VEC3}
			_cache["%s:%d.color" % [stage, node_id]] = {"expr": "(mix(%s, %s, smoothstep(0.10, 0.85, CUSTOM.y)) * 1.6)" % [hc, cc], "type": ST.COLOR}
			_cache["%s:%d.scale" % [stage, node_id]] = {"expr": "(1.15 - CUSTOM.y * 0.75)", "type": ST.FLOAT}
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

		"pat/brick":
			_need_noise = true
			var uv := _in_expr(node, "uv", ST.VEC2, stage)
			var cols := _in_expr(node, "cols", ST.FLOAT, stage)
			var rows := _in_expr(node, "rows", ST.FLOAT, stage)
			var mrt := _in_expr(node, "mortar", ST.FLOAT, stage)
			var ba := _in_expr(node, "brick_a", ST.COLOR, stage)
			var bb := _in_expr(node, "brick_b", ST.COLOR, stage)
			var mc := _in_expr(node, "mortar_color", ST.COLOR, stage)
			var tp := _next_tmp("bkp")
			var trw := _next_tmp("bkrw")
			var tid := _next_tmp("bkid")
			var tf := _next_tmp("bkf")
			var tm := _next_tmp("bkm")
			var th := _next_tmp("bkh")
			var tgr := _next_tmp("bkgr")
			_emit_stmt(stage, "vec2 %s = (%s) * vec2(max(1.0, %s), max(1.0, %s));" % [tp, uv, cols, rows])
			_emit_stmt(stage, "float %s = floor(%s.y);" % [trw, tp])
			_emit_stmt(stage, "%s.x += mod(%s, 2.0) * 0.5;" % [tp, trw])
			_emit_stmt(stage, "vec2 %s = floor(%s); vec2 %s = fract(%s);" % [tid, tp, tf, tp])
			_emit_stmt(stage, "float %s = smoothstep((%s) * 0.45, (%s) * 1.45, min(%s.x, 1.0 - %s.x)) * smoothstep((%s) * 0.65, (%s) * 1.85, min(%s.y, 1.0 - %s.y));" % [tm, mrt, mrt, tf, tf, mrt, mrt, tf, tf])
			_emit_stmt(stage, "float %s = _nf_hash21(%s);" % [th, tid])
			_emit_stmt(stage, "float %s = _nf_noise((%s) * 26.0);" % [tgr, uv])
			_cache["%s:%d.mask" % [stage, node_id]] = {"expr": tm, "type": ST.FLOAT}
			_cache["%s:%d.color" % [stage, node_id]] = {"expr": "mix(%s, mix(%s, %s, %s) * (0.82 + %s * 0.28), %s)" % [mc, ba, bb, th, tgr, tm], "type": ST.COLOR}
			_cache["%s:%d.bump" % [stage, node_id]] = {"expr": "(%s * 0.85 + %s * 0.15)" % [tm, tgr], "type": ST.FLOAT}
			return _cache[key]

		"pat/wave_bands":
			_need_fbm = true
			var uv := _in_expr(node, "uv", ST.VEC2, stage)
			var sc := _in_expr(node, "scale", ST.FLOAT, stage)
			var dst := _in_expr(node, "distortion", ST.FLOAT, stage)
			var dtl := _in_expr(node, "detail", ST.FLOAT, stage)
			var tw := _next_tmp("wbw")
			_emit_stmt(stage, "float %s = _nf_fbm((%s) * max(0.5, %s));" % [tw, uv, dtl])
			res = {"expr": "(0.5 + 0.5 * sin(((%s).x + (%s).y * 0.35) * (%s) + %s * (%s) * 6.28318))" % [uv, uv, sc, tw, dst], "type": ST.FLOAT}

		"pat/simplex_3d":
			_need_local_pos = true
			_need_noise3d = true
			var sc := _in_expr(node, "scale", ST.FLOAT, stage)
			var spd := _in_expr(node, "speed", ST.FLOAT, stage)
			var p3 := "EYEDIR" if _cur_stype == "sky" else ("TRANSFORM[3].xyz" if _cur_stype == "particles" else ("VERTEX" if stage == "vert" else "_nf_local_pos"))
			res = {"expr": "_nf_fbm3d(%s * (%s) + vec3(TIME * (%s), -TIME * (%s) * 0.6, TIME * (%s) * 0.4))" % [p3, sc, spd, spd, spd], "type": ST.FLOAT}

		"pat/voronoi_3d":
			_need_local_pos = true
			_need_voronoi3d = true
			var sc := _in_expr(node, "scale", ST.FLOAT, stage)
			var spd := _in_expr(node, "speed", ST.FLOAT, stage)
			var p3 := "EYEDIR" if _cur_stype == "sky" else ("TRANSFORM[3].xyz" if _cur_stype == "particles" else ("VERTEX" if stage == "vert" else "_nf_local_pos"))
			var tv := _next_tmp("v3d")
			_emit_stmt(stage, "vec2 %s = _nf_voronoi3d(%s * (%s), TIME * (%s));" % [tv, p3, sc, spd])
			_cache["%s:%d.edges" % [stage, node_id]] = {"expr": "%s.x" % tv, "type": ST.FLOAT}
			_cache["%s:%d.cells" % [stage, node_id]] = {"expr": "%s.y" % tv, "type": ST.FLOAT}
			return _cache[key]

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
				var tres := _eval_output(int(conn.from_node), str(conn.from_port), stage, 0)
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
				var tres := _eval_output(int(conn.from_node), str(conn.from_port), stage, 0)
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
		"math/tan": res = {"expr": "tan(%s)" % _in_expr(node, "x", ST.FLOAT, stage), "type": ST.FLOAT}
		"math/asin": res = {"expr": "asin(clamp(%s, -1.0, 1.0))" % _in_expr(node, "x", ST.FLOAT, stage), "type": ST.FLOAT}
		"math/acos": res = {"expr": "acos(clamp(%s, -1.0, 1.0))" % _in_expr(node, "x", ST.FLOAT, stage), "type": ST.FLOAT}
		"math/exp": res = {"expr": "exp(clamp(%s, -20.0, 20.0))" % _in_expr(node, "x", ST.FLOAT, stage), "type": ST.FLOAT}
		"math/log": res = {"expr": "log(max(0.0001, %s))" % _in_expr(node, "x", ST.FLOAT, stage), "type": ST.FLOAT}
		"math/sign": res = {"expr": "sign(%s)" % _in_expr(node, "x", ST.FLOAT, stage), "type": ST.FLOAT}
		"math/round":
			var rx := _eval_input(node, "x", ST.ANY, stage)
			res = {"expr": "round(%s)" % rx.expr, "type": rx.type}
		"math/negate":
			var rx := _eval_input(node, "x", ST.ANY, stage)
			res = {"expr": "(-(%s))" % rx.expr, "type": rx.type}
		"math/fwidth": res = {"expr": "fwidth(%s)" % _in_expr(node, "x", ST.FLOAT, stage), "type": ST.FLOAT}
		"math/ddx_ddy":
			var x := _in_expr(node, "x", ST.FLOAT, stage)
			var tx := _next_tmp("ddv")
			_emit_stmt(stage, "float %s = %s;" % [tx, x])
			_cache["%s:%d.dx" % [stage, node_id]] = {"expr": "dFdx(%s)" % tx, "type": ST.FLOAT}
			_cache["%s:%d.dy" % [stage, node_id]] = {"expr": "dFdy(%s)" % tx, "type": ST.FLOAT}
			return _cache[key]
		"math/compare_switch":
			var ca := _in_expr(node, "a", ST.FLOAT, stage)
			var cb := _in_expr(node, "b", ST.FLOAT, stage)
			var rt := _eval_input(node, "on_true", ST.ANY, stage)
			var rf := _eval_input(node, "on_false", ST.ANY, stage)
			var out_t := _promote_type(rt.type, rf.type)
			res = {"expr": "((%s) > (%s) ? %s : %s)" % [ca, cb, ST.coerce_glsl(rt.expr, rt.type, out_t), ST.coerce_glsl(rf.expr, rf.type, out_t)], "type": out_t}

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
		"vec/reflect":
			res = {"expr": "reflect(%s, normalize(%s))" % [_in_expr(node, "incident", ST.VEC3, stage), _in_expr(node, "normal", ST.VEC3, stage)], "type": ST.VEC3}
		"vec/refract":
			res = {"expr": "refract(normalize(%s), normalize(%s), %s)" % [_in_expr(node, "incident", ST.VEC3, stage), _in_expr(node, "normal", ST.VEC3, stage), _in_expr(node, "ior", ST.FLOAT, stage)], "type": ST.VEC3}
		"vec/faceforward":
			res = {"expr": "faceforward(%s, %s, %s)" % [_in_expr(node, "n", ST.VEC3, stage), _in_expr(node, "i", ST.VEC3, stage), _in_expr(node, "nref", ST.VEC3, stage)], "type": ST.VEC3}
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

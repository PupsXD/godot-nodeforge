@tool
extends RefCounted
## Unified type system & automatic GLSL coercion rules for NodeForge Shader Studio.
## Beginners never get stuck converting Float -> Color or Color -> Float: compatible wires auto-coerce!

const FLOAT := "float"
const VEC2 := "vec2"
const VEC3 := "vec3"
const COLOR := "color"
const TEX2D := "sampler2D"
const ANY := "any"

const SLOT_ID := {
	FLOAT: 1,
	VEC2: 2,
	VEC3: 3,
	COLOR: 4,
	TEX2D: 5,
	ANY: 6,
}

const PORT_COLOR := {
	FLOAT: Color(0.35, 0.86, 0.98, 1.0),
	VEC2: Color(0.46, 0.92, 0.48, 1.0),
	VEC3: Color(0.68, 0.56, 1.00, 1.0),
	COLOR: Color(1.00, 0.78, 0.24, 1.0),
	TEX2D: Color(0.96, 0.42, 0.68, 1.0),
	ANY: Color(0.76, 0.79, 0.84, 1.0),
}

const FRIENDLY_LABEL := {
	FLOAT: "Number (Float)",
	VEC2: "UV / 2D Vector",
	VEC3: "3D Vector (XYZ)",
	COLOR: "Color (RGB)",
	TEX2D: "Texture 2D",
	ANY: "Any Signal",
}

const UNIFORM_TYPES: Array[String] = [COLOR, FLOAT, TEX2D, VEC3, VEC2]

const RENDER_MODES: Array[String] = [
	"opaque",
	"transparent",
	"additive",
	"unshaded",
	"transparent_unshaded",
]

const SHADER_TYPES: Array[String] = [
	"spatial",
	"canvas_item",
	"post_fx",
	"sky",
	"particles",
]

const CULL_MODES: Array[String] = ["back", "disabled"]

static func slot_id(t: String) -> int:
	return int(SLOT_ID.get(t, SLOT_ID[ANY]))

static func port_color(t: String) -> Color:
	return PORT_COLOR.get(t, PORT_COLOR[ANY])

static func friendly(t: String) -> String:
	return str(FRIENDLY_LABEL.get(t, t))

static func default_value(t: String) -> Variant:
	match t:
		FLOAT: return 0.5
		VEC2: return [0.0, 0.0]
		VEC3: return [0.0, 0.0, 0.0]
		COLOR: return [0.25, 0.88, 1.0, 1.0]
		_: return 0.0

static func are_compatible(from_t: String, to_t: String) -> bool:
	if from_t == TEX2D or to_t == TEX2D:
		return from_t == TEX2D and to_t == TEX2D
	return true # All numeric/vector/color types safely auto-coerce in GLSL!

static func register_connections(graph_edit: GraphEdit) -> void:
	if not graph_edit or not graph_edit.has_method("add_valid_connection_type"):
		return
	var numeric := [FLOAT, VEC2, VEC3, COLOR, ANY]
	for a in numeric:
		for b in numeric:
			graph_edit.add_valid_connection_type(slot_id(a), slot_id(b))
	graph_edit.add_valid_connection_type(slot_id(TEX2D), slot_id(TEX2D))

## Coerces a GLSL expression from `from_t` to `to_t` cleanly with zero syntax errors.
static func coerce_glsl(expr: String, from_t: String, to_t: String) -> String:
	if to_t == ANY or from_t == to_t:
		return expr
	if (from_t == COLOR and to_t == VEC3) or (from_t == VEC3 and to_t == COLOR):
		return expr
	match to_t:
		FLOAT:
			if from_t == VEC2: return "(%s).x" % expr
			if from_t == VEC3 or from_t == COLOR: return "dot(%s, vec3(0.299, 0.587, 0.114))" % expr
			return expr
		VEC2:
			if from_t == FLOAT: return "vec2(%s)" % expr
			if from_t == VEC3 or from_t == COLOR: return "(%s).xy" % expr
			return expr
		VEC3, COLOR:
			if from_t == FLOAT: return "vec3(%s)" % expr
			if from_t == VEC2: return "vec3(%s, 0.0)" % expr
			return expr
	return expr

static func glsl_uniform_decl(uname: String, utype: String, default_val: Variant) -> String:
	match utype:
		COLOR:
			var a := [1.0, 1.0, 1.0, 1.0]
			if default_val is Array and default_val.size() >= 3:
				a = [float(default_val[0]), float(default_val[1]), float(default_val[2]), float(default_val[3]) if default_val.size() >= 4 else 1.0]
			return "uniform vec4 %s : source_color = vec4(%.3f, %.3f, %.3f, %.3f);" % [uname, a[0], a[1], a[2], a[3]]
		FLOAT:
			return "uniform float %s = %.4f;" % [uname, float(default_val) if default_val != null else 0.5]
		VEC2:
			var a := [0.0, 0.0]
			if default_val is Array and default_val.size() >= 2:
				a = [float(default_val[0]), float(default_val[1])]
			return "uniform vec2 %s = vec2(%.3f, %.3f);" % [uname, a[0], a[1]]
		VEC3:
			var a := [0.0, 0.0, 0.0]
			if default_val is Array and default_val.size() >= 3:
				a = [float(default_val[0]), float(default_val[1]), float(default_val[2])]
			return "uniform vec3 %s = vec3(%.3f, %.3f, %.3f);" % [uname, a[0], a[1], a[2]]
		TEX2D:
			return "uniform sampler2D %s : source_color, filter_linear_mipmap, repeat_enable;" % uname
	return "uniform float %s = 0.0;" % uname

static func format_glsl_literal(val: Variant, t: String) -> String:
	match t:
		FLOAT:
			var s := str(snappedf(float(val) if val != null else 0.0, 0.0001))
			if not s.contains(".") and not s.contains("e"):
				s += ".0"
			return s
		VEC2:
			if val is Array and val.size() >= 2:
				return "vec2(%.4f, %.4f)" % [float(val[0]), float(val[1])]
			return "vec2(0.0, 0.0)"
		VEC3, COLOR:
			if val is Array and val.size() >= 3:
				return "vec3(%.4f, %.4f, %.4f)" % [float(val[0]), float(val[1]), float(val[2])]
			if val is Color:
				return "vec3(%.4f, %.4f, %.4f)" % [val.r, val.g, val.b]
			return "vec3(1.0, 1.0, 1.0)"
		_:
			return "0.0"

static func sanitize_ident(raw: String, fallback: String = "param") -> String:
	var out := ""
	for i in raw.length():
		var c := raw[i]
		if (c >= "a" and c <= "z") or (c >= "A" and c <= "Z") or (c >= "0" and c <= "9") or c == "_":
			out += c
		else:
			out += "_"
	if out.is_empty():
		return fallback
	if out[0] >= "0" and out[0] <= "9":
		out = "_" + out
	return out.to_lower()

@tool
extends RefCounted
## Unified type system, port colors, type compatibility rules, and language type mapping
## for GDScript 2.0 (strictly typed), C# (.NET), and C++ (GDExtension).

const EXEC := "exec"
const FLOAT := "float"
const INT := "int"
const BOOL := "bool"
const STRING := "String"
const VEC2 := "Vector2"
const VEC3 := "Vector3"
const COLOR := "Color"
const NODE := "Node"
const NODE_PATH := "NodePath"
const ARRAY := "Array"
const DICT := "Dictionary"
const RESOURCE := "Resource"
const PACKED_SCENE := "PackedScene"
const TEXTURE2D := "Texture2D"
const AUDIO_STREAM := "AudioStream"
const MATERIAL := "Material"
const VARIANT := "Variant"

const SLOT_ID := {
	EXEC: 0,
	FLOAT: 1,
	INT: 2,
	BOOL: 3,
	STRING: 4,
	VEC2: 5,
	VEC3: 6,
	COLOR: 7,
	NODE: 8,
	NODE_PATH: 9,
	VARIANT: 10,
	ARRAY: 11,
	DICT: 12,
	RESOURCE: 13,
	PACKED_SCENE: 14,
	TEXTURE2D: 15,
	AUDIO_STREAM: 16,
	MATERIAL: 17,
}

const PORT_COLOR := {
	EXEC: Color(0.96, 0.97, 1.00, 1.0),
	FLOAT: Color(0.30, 0.85, 0.98, 1.0),
	INT: Color(0.22, 0.72, 0.58, 1.0),
	BOOL: Color(0.95, 0.30, 0.36, 1.0),
	STRING: Color(0.96, 0.45, 0.82, 1.0),
	VEC2: Color(0.45, 0.92, 0.46, 1.0),
	VEC3: Color(0.98, 0.78, 0.24, 1.0),
	COLOR: Color(0.98, 0.56, 0.22, 1.0),
	NODE: Color(0.62, 0.50, 0.98, 1.0),
	NODE_PATH: Color(0.74, 0.58, 0.98, 1.0),
	ARRAY: Color(0.94, 0.66, 0.30, 1.0),
	DICT: Color(0.80, 0.48, 0.98, 1.0),
	RESOURCE: Color(0.20, 0.88, 0.68, 1.0),
	PACKED_SCENE: Color(1.00, 0.74, 0.26, 1.0),
	TEXTURE2D: Color(0.98, 0.44, 0.68, 1.0),
	AUDIO_STREAM: Color(0.42, 0.84, 1.00, 1.0),
	MATERIAL: Color(0.84, 0.46, 1.00, 1.0),
	VARIANT: Color(0.72, 0.75, 0.80, 1.0),
}

const FRIENDLY_TYPE_LABEL := {
	EXEC: "Flow (Execution)",
	FLOAT: "Number (Decimal)",
	INT: "Whole Number",
	BOOL: "Yes / No (Bool)",
	STRING: "Text",
	VEC2: "2D Vector (X, Y)",
	VEC3: "3D Position / Vector",
	COLOR: "Color",
	NODE: "Scene Object",
	NODE_PATH: "Object Path",
	ARRAY: "List (Array)",
	DICT: "Map (Dictionary)",
	RESOURCE: "Resource (.tres)",
	PACKED_SCENE: "Scene Prefab (.tscn)",
	TEXTURE2D: "Texture / Image",
	AUDIO_STREAM: "Audio Clip",
	MATERIAL: "Material (.tres)",
	VARIANT: "Any Value",
}

const VARIABLE_TYPES: Array[String] = [
	FLOAT, INT, BOOL, STRING, VEC2, VEC3, COLOR, NODE_PATH, ARRAY, DICT,
	RESOURCE, PACKED_SCENE, TEXTURE2D, AUDIO_STREAM, MATERIAL
]

const RESOURCE_TYPES: Array[String] = [
	RESOURCE, PACKED_SCENE, TEXTURE2D, AUDIO_STREAM, MATERIAL
]

const BASE_CLASSES: Array[String] = [
	"Node",
	"Node3D",
	"CharacterBody3D",
	"RigidBody3D",
	"Area3D",
	"Camera3D",
	"MeshInstance3D",
	"Light3D",
	"Node2D",
	"CharacterBody2D",
	"RigidBody2D",
	"Area2D",
	"Camera2D",
	"Control",
	"Button",
	"AnimationPlayer",
	"Resource",
]

const TARGET_LANGUAGES: Array[String] = [
	"gdscript",
	"csharp",
	"cpp",
]

static func slot_id(type_name: String) -> int:
	return int(SLOT_ID.get(type_name, SLOT_ID[VARIANT]))

static func port_color(type_name: String) -> Color:
	return PORT_COLOR.get(type_name, PORT_COLOR[VARIANT])

static func friendly_type(type_name: String) -> String:
	return str(FRIENDLY_TYPE_LABEL.get(type_name, type_name))

static func default_value(type_name: String) -> Variant:
	match type_name:
		FLOAT: return 0.0
		INT: return 0
		BOOL: return false
		STRING: return ""
		VEC2: return [0.0, 0.0]
		VEC3: return [0.0, 0.0, 0.0]
		COLOR: return [1.0, 1.0, 1.0, 1.0]
		NODE_PATH: return ""
		ARRAY: return []
		DICT: return {}
		_: return null

static func is_resource_type(t: String) -> bool:
	return t in RESOURCE_TYPES

static func are_types_compatible(from_type: String, to_type: String) -> bool:
	if from_type == EXEC or to_type == EXEC:
		return from_type == EXEC and to_type == EXEC
	if from_type == to_type:
		return true
	if from_type == VARIANT or to_type == VARIANT:
		return true
	if (from_type == INT and to_type == FLOAT) or (from_type == FLOAT and to_type == INT):
		return true
	if (from_type in RESOURCE_TYPES) and (to_type in RESOURCE_TYPES):
		return true
	if to_type == STRING:
		return true
	return false

static func register_graph_connections(graph_edit: GraphEdit) -> void:
	if not graph_edit or not graph_edit.has_method("add_valid_connection_type"):
		return
	var data_types := [FLOAT, INT, BOOL, STRING, VEC2, VEC3, COLOR, NODE, NODE_PATH, ARRAY, DICT, RESOURCE, PACKED_SCENE, TEXTURE2D, AUDIO_STREAM, MATERIAL, VARIANT]
	for t in data_types:
		var tid := slot_id(t)
		graph_edit.add_valid_connection_type(tid, slot_id(VARIANT))
		graph_edit.add_valid_connection_type(slot_id(VARIANT), tid)
	graph_edit.add_valid_connection_type(slot_id(INT), slot_id(FLOAT))
	graph_edit.add_valid_connection_type(slot_id(FLOAT), slot_id(INT))
	for rt1 in RESOURCE_TYPES:
		for rt2 in RESOURCE_TYPES:
			graph_edit.add_valid_connection_type(slot_id(rt1), slot_id(rt2))
	for t in [FLOAT, INT, BOOL, VEC2, VEC3, COLOR, NODE, NODE_PATH, ARRAY, DICT, RESOURCE, PACKED_SCENE, TEXTURE2D, AUDIO_STREAM, MATERIAL]:
		graph_edit.add_valid_connection_type(slot_id(t), slot_id(STRING))

static func godot_variant_type_to_nf(vtype: int) -> String:
	match vtype:
		TYPE_BOOL: return BOOL
		TYPE_INT: return INT
		TYPE_FLOAT: return FLOAT
		TYPE_STRING, TYPE_STRING_NAME: return STRING
		TYPE_VECTOR2, TYPE_VECTOR2I: return VEC2
		TYPE_VECTOR3, TYPE_VECTOR3I: return VEC3
		TYPE_COLOR: return COLOR
		TYPE_NODE_PATH: return NODE_PATH
		TYPE_ARRAY: return ARRAY
		TYPE_DICTIONARY: return DICT
		TYPE_OBJECT: return NODE
		_: return VARIANT

static func gd_type(type_name: String) -> String:
	match type_name:
		FLOAT: return "float"
		INT: return "int"
		BOOL: return "bool"
		STRING: return "String"
		VEC2: return "Vector2"
		VEC3: return "Vector3"
		COLOR: return "Color"
		NODE: return "Node"
		NODE_PATH: return "NodePath"
		ARRAY: return "Array"
		DICT: return "Dictionary"
		RESOURCE: return "Resource"
		PACKED_SCENE: return "PackedScene"
		TEXTURE2D: return "Texture2D"
		AUDIO_STREAM: return "AudioStream"
		MATERIAL: return "Material"
		_: return "Variant"

static func cs_type(type_name: String) -> String:
	match type_name:
		FLOAT: return "float"
		INT: return "int"
		BOOL: return "bool"
		STRING: return "string"
		VEC2: return "Vector2"
		VEC3: return "Vector3"
		COLOR: return "Color"
		NODE: return "Node"
		NODE_PATH: return "NodePath"
		ARRAY: return "Godot.Collections.Array"
		DICT: return "Godot.Collections.Dictionary"
		RESOURCE: return "Resource"
		PACKED_SCENE: return "PackedScene"
		TEXTURE2D: return "Texture2D"
		AUDIO_STREAM: return "AudioStream"
		MATERIAL: return "Material"
		_: return "Variant"

static func cpp_type(type_name: String) -> String:
	match type_name:
		FLOAT: return "double"
		INT: return "int64_t"
		BOOL: return "bool"
		STRING: return "godot::String"
		VEC2: return "godot::Vector2"
		VEC3: return "godot::Vector3"
		COLOR: return "godot::Color"
		NODE: return "godot::Node*"
		NODE_PATH: return "godot::NodePath"
		ARRAY: return "godot::Array"
		DICT: return "godot::Dictionary"
		RESOURCE: return "godot::Ref<godot::Resource>"
		PACKED_SCENE: return "godot::Ref<godot::PackedScene>"
		TEXTURE2D: return "godot::Ref<godot::Texture2D>"
		AUDIO_STREAM: return "godot::Ref<godot::AudioStream>"
		MATERIAL: return "godot::Ref<godot::Material>"
		_: return "godot::Variant"

static func sanitize_ident(raw: String, fallback: String = "unnamed") -> String:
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
	return out

static func to_pascal_case(raw: String) -> String:
	var parts := sanitize_ident(raw, "GraphScript").split("_", false)
	var out := ""
	for p in parts:
		if p.is_empty():
			continue
		out += p.substr(0, 1).to_upper() + p.substr(1)
	return out if not out.is_empty() else "GraphScript"

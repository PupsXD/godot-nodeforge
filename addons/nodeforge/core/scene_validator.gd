@tool
extends RefCounted
## Inspects the graph against an edited scene without attaching or running any scripts.

const Registry = preload("res://addons/nodeforge/core/node_registry.gd")
const T = preload("res://addons/nodeforge/core/graph_types.gd")

const NODE_PATHS := {
	"visible_path":["CanvasItem","Node3D"],
	"door_path": ["Node3D"], "audio_path": ["AudioStreamPlayer", "AudioStreamPlayer2D", "AudioStreamPlayer3D"],
	"area_path": ["Area3D", "Area2D"], "agent_path": ["NavigationAgent3D"],
	"anim_path": ["AnimationPlayer"], "button_path": ["BaseButton"],
	"collider_path": ["CollisionObject3D"], "bar_path": ["Range"],
	"label_path": ["Label"], "mesh_path": ["GeometryInstance3D"], "path": ["Node"],
}
const FILE_PATHS := {"scene_path": "PackedScene", "vfx_path": "PackedScene", "sound_path": "AudioStream"}

static func _issue(id: int, message: String, severity := "error", fix := "", data := {}) -> Dictionary:
	return {"node_id": id, "severity": severity, "message": message, "fix_kind": fix, "fix_data": data}

static func subgraph_problem(props: Dictionary, source_path: String) -> String:
	var path := str(props.get("graph_path", "")).strip_edges()
	if path.is_empty() or not FileAccess.file_exists(path):
		return "Выберите существующий файл подграфа .nfg.json. Файл «%s» не найден." % path
	if path.simplify_path() == source_path.simplify_path():
		return "Граф вызывает сам себя. Выберите другой подграф."
	var file := FileAccess.open(path, FileAccess.READ)
	var json := JSON.new()
	if not file or json.parse(file.get_as_text()) != OK or not json.data is Dictionary:
		return "Файл «%s» не читается как граф. Выберите исправный файл .nfg.json." % path
	var entry := str(props.get("entry_func", "")).strip_edges()
	var nodes: Variant = json.data.get("nodes", [])
	if nodes is Array:
		for node in nodes:
			if node is Dictionary and node.get("type") == "fn/define":
				if entry.is_empty() or node.get("props", {}).get("func_name") == entry:
					return ""
	return "В подграфе «%s» нет точки входа «%s». Выберите имя из блока Define Function." % [path, entry if entry else "Define Function"]

static func _props(node: Dictionary, base: String) -> Dictionary:
	var values := {}
	for prop in Registry.get_def(str(node.get("type", "")), base).get("props", []):
		values[prop.name] = prop.default
	values.merge(node.get("props", {}), true)
	return values

static func _group_index(root: Node) -> Dictionary:
	var groups := {}
	if root == null:
		return groups
	var pending: Array[Node] = [root]
	while not pending.is_empty():
		var node: Node = pending.pop_back()
		for group in node.get_groups():
			if not groups.has(group):
				groups[group] = []
			groups[group].append(node)
		pending.append_array(node.get_children())
	return groups

static func _file_problem(path: String, expected: String) -> String:
	if path.is_empty():
		return "Выберите файл ресурса%s." % (" типа " + expected if expected else "")
	if not ResourceLoader.exists(path):
		return "Ресурс «%s» не найден. Выберите существующий файл." % path
	if not expected.is_empty():
		var actual := str(ResourceLoader.call("get_resource_type", path)) if ResourceLoader.has_method("get_resource_type") else ""
		if not actual.is_empty() and not ClassDB.is_parent_class(actual, expected):
			return "Файл «%s» имеет тип %s. Выберите ресурс типа %s." % [path, actual, expected]
	return ""

static func _resolve(host: Node, path: String) -> Node:
	if host == null or path.is_empty() or (NodePath(path).is_absolute() and not host.is_inside_tree()):
		return null
	return host.get_node_or_null(NodePath(path))

static func _resolve_prop(host: Node, key: String, path: String) -> Node:
	if path.is_empty():
		if key == "mesh_path" and not host is GeometryInstance3D:
			var meshes := host.find_children("*", "GeometryInstance3D", true, false)
			return meshes[0] if not meshes.is_empty() else null
		if key in ["area_path", "anim_path", "button_path", "collider_path", "mesh_path"]:
			return host
	return _resolve(host, path)

static func _method_available(node: Node, method: String) -> bool:
	if method.is_empty():
		return false
	if node.has_method(method):
		return true
	# Non-tool scripts expose methods on the script resource in the editor.
	var script := node.get_script() as Script
	while script:
		if script.has_script_method(method):
			return true
		script = script.get_base_script()
	return false

static func _check_method(issues: Array, id: int, target: Node, method: String) -> void:
	if not _method_available(target, method):
		var help := "Добавьте этому объекту поведение здоровья с событием take_damage." if method == "take_damage" else "Добавьте одноимённое событие в поведение объекта или выберите другое имя."
		issues.append(_issue(id, "У объекта «%s» нет метода «%s». %s" % [target.name, method, help], "warning"))

static func _has_shape(object: Node) -> bool:
	# Shape owners also cover collision generated without a CollisionShape child.
	for owner_id in object.get_shape_owners():
		if not object.is_shape_owner_disabled(owner_id) and object.shape_owner_get_shape_count(owner_id) > 0:
			return true
	# Nodes outside SceneTree have not registered their shapes with the physics server yet.
	for child in object.get_children():
		if ((object is CollisionObject3D and child is CollisionShape3D) or (object is CollisionObject2D and child is CollisionShape2D)) and child.shape and not child.disabled:
			return true
		if ((object is CollisionObject3D and child is CollisionPolygon3D) or (object is CollisionObject2D and child is CollisionPolygon2D)) and child.polygon.size() >= 3 and not child.disabled:
			return true
	return false

static func _check_area(issues: Array, id: int, area: Node) -> void:
	if not area.monitoring:
		issues.append(_issue(id, "Включите Monitoring у «%s», чтобы зона замечала входящие объекты." % area.name))
	if not _has_shape(area):
		issues.append(_issue(id, "У зоны «%s» нет активной формы. Добавьте CollisionShape с заданной Shape и снимите Disabled." % area.name))
	if int(area.collision_mask) == 0:
		issues.append(_issue(id, "Collision Mask зоны «%s» пуста. Включите слой цели." % area.name))

static func _check_overlap(issues: Array, id: int, area: Node, target: Node, expects_area: bool) -> void:
	var type := "Area" if expects_area else "PhysicsBody"
	type += "3D" if area is Area3D else "2D"
	if not target.is_class(type):
		issues.append(_issue(id, "Объект «%s» не вызовет это событие. Добавьте в группу сам узел типа %s." % [target.name, type], "warning"))
		return
	if not _has_shape(target):
		issues.append(_issue(id, "У цели «%s» нет активной формы. Добавьте CollisionShape с заданной Shape и снимите Disabled." % target.name))
	if int(area.collision_mask) != 0 and not (int(area.collision_mask) & int(target.collision_layer)):
		issues.append(_issue(id, "Collision Layer цели «%s» не входит в Collision Mask зоны «%s». Выберите один общий слой." % [target.name, area.name]))
	if expects_area and not target.monitorable:
		issues.append(_issue(id, "У цели «%s» включите Monitorable, чтобы другие зоны могли её обнаружить." % target.name))

static func _source(inputs: Dictionary, id: int, port: String) -> Dictionary:
	return inputs.get("%d:%s" % [id, port], {})

## Only infer recipients from a true branch that checks the very same object.
static func _guard_group(inputs: Dictionary, nodes: Dictionary, id: int, target: Dictionary) -> String:
	var seen := {}
	while not seen.has(id):
		seen[id] = true
		var flow := _source(inputs, id, "in")
		if flow.is_empty() or nodes.get(int(flow.from_node), {}).is_empty():
			return ""
		id = int(flow.from_node)
		var parent: Dictionary = nodes[id]
		if parent.type == "flow/branch" and flow.from_port == "true":
			var cond := _source(inputs, id, "cond")
			var check: Dictionary = nodes.get(int(cond.get("from_node", -1)), {})
			if check.get("type") == "scene/is_in_group":
				var tested := _source(inputs, int(check.id), "target")
				if tested.get("from_node", -1) == target.from_node and tested.get("from_port", "") == target.from_port:
					return str(check.get("props", {}).get("group", "player"))
	return ""

static func validate(graph: RefCounted, host: Node, scene_root: Node) -> Array:
	var issues: Array = []
	if graph == null:
		return issues
	var base := str(graph.base_class)
	if host == null:
		issues.append(_issue(-1, "Выберите объект в сцене, чтобы проверить тип, пути и столкновения.", "warning"))
	elif ClassDB.class_exists(base) and not host.is_class(base):
		issues.append(_issue(-1, "У объекта «%s» тип %s. Для этого поведения выберите узел типа %s." % [host.name, host.get_class(), base]))
	var groups := _group_index(scene_root)
	var reported_groups := {}
	var checked_movement_shape := false
	var nodes := {}
	var inputs := {}
	for n in graph.nodes:
		if n is Dictionary and n.has("id"):
			nodes[int(n.id)] = n
	for c in graph.connections:
		if c is Dictionary and c.has_all(["to_node", "to_port", "from_node", "from_port"]):
			var key := "%d:%s" % [int(c.to_node), str(c.to_port)]
			# Multiple incoming flow edges mean there is no unique dominating guard.
			inputs[key] = {} if inputs.has(key) else c
	for n in nodes.values():
		var id := int(n.id)
		var kind := str(n.get("type", ""))
		var props := _props(n, base)
		var group := str(props.get("target_group", props.get("group", "")))
		if scene_root and group and kind != "scene/add_to_group" and not groups.has(group) and not reported_groups.has(group):
			reported_groups[group] = true
			var fix := "assign_player" if group == "player" else ""
			issues.append(_issue(id, "В этой сцене нет объектов группы «%s». Выберите объект и добавьте его в группу, если он не создаётся во время игры." % group, "warning", fix, {"group": group}))
		if kind == "game/register_sliding_door" and groups.has(group):
			if not groups[group].any(func(member): return member is Node3D):
				issues.append(_issue(id, "Для двери нужен игрок типа Node3D. Добавьте персонажа в группу «%s»." % group, "warning"))
		if kind == "designer/visitor" and (host is Area3D or host is Area2D):
			_check_area(issues,id,host)
			if not groups.has("player"):
				issues.append(_issue(id,"Для взаимодействия добавьте персонажа в группу player.","warning","assign_player"))
		if kind in ["move/wasd_character", "move/topdown_2d_wasd", "move/platformer_2d", "body2d/move_and_slide", "body3d/move_and_slide"]:
			if not checked_movement_shape and (host is CharacterBody3D or host is CharacterBody2D):
				checked_movement_shape = true
				if not _has_shape(host):
					issues.append(_issue(id, "У персонажа «%s» нет активной формы столкновения. Добавьте CollisionShape с заданной Shape и снимите Disabled." % host.name))
		for key in props:
			if key in FILE_PATHS:
				var problem := _file_problem(str(props[key]), FILE_PATHS[key])
				if problem:
					issues.append(_issue(id, problem, "warning"))
			elif host and key in NODE_PATHS and (key != "path" or kind == "scene/get_node"):
				var path := str(props[key]).strip_edges()
				var node := _resolve_prop(host, key, path)
				var types: Array = NODE_PATHS[key]
				if not node:
					issues.append(_issue(id, "Путь «%s» от «%s» не ведёт к узлу %s в этой сцене. Выберите нужный узел или проверьте его создание при запуске." % [path, host.name, " / ".join(types)], "warning"))
				elif not types.any(func(t): return node.is_class(t)):
					issues.append(_issue(id, "Для «%s» нужен узел типа %s. Сейчас выбран «%s» (%s)." % [key, " / ".join(types), node.name, node.get_class()]))
				elif key == "anim_path" and kind == "anim/play" and not node.has_animation(str(props.get("anim_name",""))):
					issues.append(_issue(id,"Выберите существующую анимацию в «%s»." % node.name))
				elif key == "area_path":
					_check_area(issues, id, node)
		if kind == "scene/call_group":
			for target in groups.get(group, []):
				_check_method(issues, id, target, str(props.get("method", "")))
		elif kind == "scene/call_node_method":
			_check_call(issues, n, props, inputs, nodes, groups, host)
		elif kind == "scene/is_in_group" and host:
			var target := _source(inputs, id, "target")
			var source: Dictionary = nodes.get(int(target.get("from_node", -1)), {})
			if source.get("type") in ["event/on_body_entered", "event/on_body_exited", "event/on_area_entered"]:
				var area := _resolve_prop(host, "area_path", str(source.get("props", {}).get("area_path", "")))
				if area is Area3D or area is Area2D:
					for member in groups.get(group, []):
						_check_overlap(issues, id, area, member, source.type == "event/on_area_entered")
		elif kind == "fn/subgraph":
			var problem := subgraph_problem(n.get("props", {}), str(graph.source_path))
			if problem:
				issues.append(_issue(id, problem))
		elif kind == "res/load" and _source(inputs, id, "path").is_empty():
			var path := str(n.get("inputs", {}).get("path", "res://resources/weapon.tres"))
			if path.begins_with("res://") or path.begins_with("uid://"):
				var problem := _file_problem(path, "")
				if problem:
					issues.append(_issue(id, problem, "warning"))
	issues.append_array(resource_defaults(graph))
	return issues

static func resource_defaults(graph: RefCounted) -> Array:
	var issues: Array = []
	for variable in graph.variables:
		var path: Variant = variable.get("default")
		if T.is_resource_type(str(variable.get("type", ""))) and path is String and path.begins_with("res://"):
			var problem := _file_problem(path, str(variable.type))
			if problem:
				issues.append(_issue(-1, "Переменная «%s». %s" % [variable.name, problem]))
	return issues

static func _check_call(issues: Array, node: Dictionary, props: Dictionary, inputs: Dictionary, nodes: Dictionary, groups: Dictionary, host: Node) -> void:
	var id := int(node.id)
	var method := str(props.get("method", "take_damage"))
	var target := _source(inputs, id, "target")
	if target.is_empty():
		return
	var source: Dictionary = nodes.get(int(target.from_node), {})
	var group := _guard_group(inputs, nodes, id, target)
	if source.get("type") == "arr/for_each" and target.from_port == "item":
		var list := _source(inputs, int(source.id), "list")
		var collection: Dictionary = nodes.get(int(list.get("from_node", -1)), {})
		if collection.get("type") == "scene/get_nodes_in_group":
			group = str(collection.get("props", {}).get("group", "enemies"))
	if not group.is_empty():
		for member in groups.get(group, []):
			_check_method(issues, id, member, method)
	elif source.get("type") == "scene/get_node":
		var receiver := _resolve(host, str(source.get("props", {}).get("path", "")))
		if receiver:
			_check_method(issues, id, receiver, method)
	else:
		issues.append(_issue(id, "Цель вызова «%s» определяется во время игры. Проверьте этот метод у объекта, который попадёт в событие." % method, "tip"))

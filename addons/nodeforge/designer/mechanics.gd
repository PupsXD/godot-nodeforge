@tool
extends RefCounted
## Each recipe produces ordinary editable graph nodes. Never replace a live graph to insert a recipe.
const Model = preload("res://addons/nodeforge/core/graph_model.gd")
const Templates = preload("res://addons/nodeforge/core/graph_templates.gd")
const Validator = preload("res://addons/nodeforge/core/graph_validator.gd")

const CATALOG := {
	"fps_walk": ["Ходьба от первого лица", "CharacterBody3D", "WASD и бег без поворота тела. Добавьте обзор на дочернюю Camera3D", "move/wasd_character"],
	"fps_look": ["Обзор от первого лица", "Camera3D", "Захват мыши и поворот родительского персонажа", "cam/first_person_look"],
	"movement": ["Движение", "CharacterBody3D", "WASD, бег и прыжок", "move/wasd_character"],
	"health": ["Здоровье", "Node", "Урон, реакция и смерть", "game/health_damage"],
	"trap": ["Зона урона", "Area3D", "Удар при входе игрока", "phys/apply_impulse"],
	"inventory": ["Инвентарь", "Node", "Предметы и ключи", "designer/inventory"],
	"stamina": ["Выносливость", "CharacterBody3D", "Запас сил для бега и рывков", "designer/stamina"],
	"dash": ["Рывок", "CharacterBody3D", "Q или действие dash", "designer/dash"],
	"shooting": ["Стрельба", "CharacterBody3D", "ЛКМ, луч из камеры и урон", "phys/raycast_camera"],
	"door": ["Раздвижная дверь", "Node3D", "E у ближайшей двери", "game/register_sliding_door"],
	"topdown": ["Движение 2D", "CharacterBody2D", "Вид сверху, WASD и бег", "move/topdown_2d_wasd"],
	"platformer": ["Платформер", "CharacterBody2D", "Прыжки с запасом времени", "move/platformer_2d"],
	"score": ["Запись счёта", "Button", "Сохранить результат и обновить HUD", "scene/save_value"],
}
const TEMPLATES := {"movement":"player_simple", "health":"health_system", "trap":"trigger_damage_zone", "door":"door_flipflop_tween", "topdown":"player_2d_topdown", "platformer":"platformer_2d_coyote", "score":"pause_save_hud"}
const SHARED := ["event/ready", "event/process", "event/physics_process", "event/on_tree_exiting"]

static func find(g: RefCounted, kind: String) -> Dictionary:
	for n in g.nodes:
		if n.type == kind:
			return n
	return {}

static func compatible(g: RefCounted, key: String) -> bool:
	if key == "door" and g.base_class in ["CharacterBody3D","Area3D","Camera3D","RigidBody3D"]:
		return false
	var required: String = CATALOG[key][1]
	return g.base_class == required or (ClassDB.class_exists(g.base_class) and ClassDB.is_parent_class(g.base_class, required))

static func fail(message: String) -> Dictionary:
	return {"ok": false, "error": message}

static func _expose(g: RefCounted, kind: String, pin: String, name: String, value: float, y: float) -> void:
	var target := find(g, kind)
	if target.is_empty():
		return
	g.add_variable(name, "float", value, true)
	var getter: Dictionary = g.add_node("var/get", Vector2(40, y), {"var_name":name})
	g.add_connection(getter.id, "value", target.id, pin)

static func add(g: RefCounted, key: String) -> Dictionary:
	if not CATALOG.has(key) or not compatible(g, key):
		return fail("Механика несовместима с типом объекта.")
	if not find(g, CATALOG[key][3]).is_empty():
		return fail("Механика уже есть в этом графе.")
	if key in ["topdown", "platformer"] and (not find(g, CATALOG.topdown[3]).is_empty() or not find(g, CATALOG.platformer[3]).is_empty()):
		return fail("Выберите один способ движения для персонажа.")
	var part = Model.new()
	part.base_class = g.base_class
	if TEMPLATES.has(key):
		part = Templates.create_from_template(TEMPLATES[key], "recipe", g.base_class)
	match key:
		"fps_walk":
			part = Templates.create_from_template("player_simple","recipe",g.base_class)
			var walk := find(part,"move/wasd_character")
			walk.props.face_move_dir = false
			walk.inputs.jump_force = 0.0
			_expose(part,"move/wasd_character","speed","speed",3.0,265)
			_expose(part,"move/wasd_character","sprint_speed","sprint_speed",5.5,435)
		"fps_look":
			var ready: Dictionary = part.add_node("event/ready",Vector2(40,70))
			var lock: Dictionary = part.add_node("input/set_mouse_mode",Vector2(380,70),{"mode":"captured"})
			var look: Dictionary = part.add_node("cam/first_person_look",Vector2(730,70),{"rmb_only":false},{"max_pitch":82.0})
			part.add_connection(ready.id,"out",lock.id,"in",true)
			part.add_connection(lock.id,"out",look.id,"in",true)
			_expose(part,"cam/first_person_look","sensitivity","sensitivity",0.0025,335)
		"movement":
			_expose(part, "move/wasd_character", "speed", "speed", 8, 245)
			_expose(part, "move/wasd_character", "sprint_speed", "sprint_speed", 13, 410)
			_expose(part, "move/wasd_character", "jump_force", "jump_force", 8.5, 575)
			_expose(part, "move/wasd_character", "gravity", "gravity", 22, 740)
		"health":
			_expose(part, "game/health_damage", "max_hp", "max_hp", 100, 300)
			_expose(part, "flow/wait", "seconds", "death_delay", 1.2, 475)
			find(part, "flow/wait").pos[1] = 330
			find(part, "scene/queue_free").pos[1] = 330
		"trap":
			_expose(part, "scene/call_node_method", "arg", "damage", 25, 490)
			# VFX are optional in a project that only installed the addon.
			var fx := find(part, "fx/spawn_vfx")
			if not ResourceLoader.exists(fx.props.vfx_path):
				part.remove_node(fx.id)
		"inventory":
			var ready: Dictionary = part.add_node("event/ready", Vector2(40, 100))
			var inv: Dictionary = part.add_node("designer/inventory", Vector2(370, 100))
			part.add_connection(ready.id, "out", inv.id, "in", true)
		"dash", "stamina", "shooting":
			preload("res://addons/nodeforge/designer/abilities.gd").add(part, key)
		"topdown", "platformer":
			_expose(part, CATALOG[key][3], "speed", "move_speed", 280 if key == "topdown" else 310, 285)
	return insert(g, part, key, CATALOG[key][0])

static func insert(g: RefCounted, part: RefCounted, key: String, title: String) -> Dictionary:
	if g.target_language != "gdscript":
		return fail("Для Designer выберите GDScript.")
	var candidate = Model.new()
	candidate.source_path = g.source_path
	candidate.apply_dict(g.to_dict())
	var variable_ids := []
	for v in part.variables:
		if not candidate.find_variable(v.name).is_empty():
			return fail("Переменная «%s» уже занята. Переименуйте её в Logic Graphs." % v.name)
		variable_ids.append(candidate.add_variable(v.name, v.type, v.default, v.exported).id)
	var y := 80.0
	for n in candidate.nodes:
		y = maxf(y, float(n.pos[1]) + 500.0)
	for frame in candidate.groups:
		y = maxf(y, float(frame.pos[1]) + float(frame.size[1]) + 90.0)
	var mapped := {}
	var shared := {}
	var added := []
	var size := Vector2(420, 230)
	for n in part.nodes:
		var old := find(candidate, n.type) if n.type in SHARED else {}
		if not old.is_empty():
			mapped[n.id] = old.id
			shared[n.id] = true
			continue
		var point := Vector2(n.pos[0], n.pos[1])
		var node: Dictionary = candidate.add_node(n.type, Vector2(40, y) + point, n.props, n.inputs)
		mapped[n.id] = node.id
		added.append(node.id)
		size = size.max(point + Vector2(370, 410))
	for wire in part.connections:
		var start: int = mapped[wire.from_node]
		var end: int = mapped[wire.to_node]
		var port: String = wire.from_port
		var exec: bool = wire.to_port == "in"
		if exec and shared.has(wire.from_node):
			var old: Dictionary = candidate.get_exec_target(start, port)
			if not old.is_empty():
				var seq: Dictionary = candidate.add_node("flow/sequence", Vector2(75, y+65))
				added.append(seq.id)
				candidate.add_connection(start, port, seq.id, "in", true)
				candidate.add_connection(seq.id, "then_1" if key == "stamina" else "then_0", old.to_node, old.to_port, true)
				start = seq.id
				port = "then_0" if key == "stamina" else "then_1"
		candidate.add_connection(start, port, end, wire.to_port, exec)
	var frame: Dictionary = candidate.add_group(title, Vector2(25, y-15), size, Color(0.13,0.42,0.56,0.36))
	for issue in Validator.validate(candidate):
		if issue.severity == "error":
			return fail(issue.message)
	if not candidate.designer.has("parts"):
		candidate.designer.parts = []
	var record := {"key": key, "title": title, "nodes": added, "frame":frame.id, "variables":variable_ids}
	record["signature"] = signature(candidate,record)
	candidate.designer.parts.append(record)
	g.apply_dict(candidate.to_dict())
	return {"ok":true, "nodes":added, "title":title, "frame":frame.id}

## Geometry can change freely. Only offer destructive edits on unmodified, isolated
## components. Cross-component links must be inspected in Logic Graphs.
static func signature(g: RefCounted, part: Dictionary) -> String:
	var keys := {}
	var contents := []
	for id in part.nodes:
		keys[int(id)] = true
		var node: Dictionary = g.find_node(int(id))
		if node.is_empty(): return ""
		contents.append([int(id),node.type,node.props,node.inputs])
	for wire in g.connections:
		if keys.has(int(wire.from_node)) != keys.has(int(wire.to_node)):
			return ""
		if keys.has(int(wire.from_node)):
			contents.append(wire)
	var normalized = JSON.parse_string(JSON.stringify(contents))
	return JSON.stringify(normalized).sha256_text()

static func remove(g: RefCounted, frame: int) -> Dictionary:
	for part in g.designer.get("parts",[]):
		if int(part.frame) != frame: continue
		var stamp := signature(g,part)
		if stamp.is_empty() or part.get("signature") != stamp:
			return fail("У механики есть общие связи или правки в графе. Откройте блоки в Logic Graphs.")
		var copy = Model.new()
		copy.source_path = g.source_path
		copy.apply_dict(g.to_dict())
		for id in part.nodes: copy.remove_node(int(id))
		copy.remove_group(frame)
		for id in part.get("variables",[]):
			for v in copy.variables:
				if int(v.id) == int(id):
					copy.remove_variable(v.name)
					break
		copy.designer.parts = copy.designer.parts.filter(func(p): return int(p.frame) != frame)
		for issue in Validator.validate(copy):
			if issue.severity == "error": return fail(issue.message)
		g.apply_dict(copy.to_dict())
		return {"ok":true, "removed":true, "title":part.title}
	return fail("Механика уже изменилась. Выберите её заново.")

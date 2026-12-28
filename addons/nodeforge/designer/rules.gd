@tool
extends RefCounted
const Model = preload("res://addons/nodeforge/core/graph_model.gd")
const Mechanics = preload("res://addons/nodeforge/designer/mechanics.gd")

const EVENTS := {
	"enter": ["Объект входит в зону", "event/on_body_entered"],
	"exit": ["Объект покидает зону", "event/on_body_exited"],
	"press": ["Нажата кнопка действия", "event/on_key_pressed"],
	"click": ["Нажата кнопка UI", "event/on_button_pressed"],
	"start": ["Начинается игра", "event/ready"]
}
const CONDITIONS := {"group": "Входит в группу", "item": "Есть предмет", "always": "Без условия"}
const ACTIONS := {
	"damage": "Нанести урон", "give": "Выдать предмет", "take": "Забрать предмет",
	"open": "Открыть дверь", "sound": "Проиграть звук", "text": "Показать текст",
	"wait": "Подождать, с", "free": "Удалить этот объект"
}
const TARGETS := {"open":["Node3D"], "sound":["AudioStreamPlayer","AudioStreamPlayer2D","AudioStreamPlayer3D"], "text":["Label"]}

static func build(g: RefCounted, spec: Dictionary) -> Dictionary:
	var when := str(spec.get("when",""))
	var condition := str(spec.get("condition","always"))
	if not EVENTS.has(when) or not CONDITIONS.has(condition):
		return Mechanics.fail("Выберите событие и условие.")
	if when in ["enter","exit"] and g.base_class not in ["Area2D","Area3D"]:
		return Mechanics.fail("Для входа и выхода выберите Area2D или Area3D.")
	if when == "click" and not ClassDB.is_parent_class(g.base_class,"BaseButton"):
		return Mechanics.fail("Для нажатия кнопки выберите BaseButton.")
	var what := str(spec.get("value","")).strip_edges()
	if condition != "always" and what.is_empty():
		return Mechanics.fail("Укажите группу или предмет.")
	if spec.get("yes",[]).is_empty():
		return Mechanics.fail("Добавьте действие в ветку «То».")
	var part = Model.new()
	part.base_class = g.base_class
	var area := when in ["enter","exit"]
	var props := {}
	if when == "press":
		var action := str(spec.get("action","")).strip_edges()
		if action.is_empty():
			return Mechanics.fail("Укажите действие Input Map.")
		props.action = action
	var event: Dictionary = part.add_node(EVENTS[when][1], Vector2(30,60), props)
	var actor := event
	if not area:
		actor = part.add_node("designer/self",Vector2(30,315))
	var actor_port := "body" if area else "value"
	var flow := event
	var title := str(EVENTS[when][0])
	if condition != "always":
		var check: Dictionary = part.add_node("scene/is_in_group" if condition == "group" else "designer/has_item",Vector2(375,325),{condition:what})
		flow = part.add_node("flow/branch",Vector2(730,65))
		part.add_connection(actor.id,actor_port,check.id,"target")
		part.add_connection(check.id,"value",flow.id,"cond")
		part.add_connection(event.id,"out",flow.id,"in",true)
		title += "  ·  " + what
	for side in ["yes","no"]:
		if side == "no" and condition == "always":
			continue
		var prev := flow
		var output := "out" if condition == "always" else ("true" if side == "yes" else "false")
		var pos := Vector2(1080 if condition != "always" else 400, 50 if side == "yes" else 405)
		for a in spec.get(side, []):
			var kind := str(a.get("kind",""))
			var value := str(a.get("value","")).strip_edges()
			var path := str(a.get("path",""))
			if TARGETS.has(kind) and path.is_empty():
				return Mechanics.fail("Выберите объект сцены для «%s»." % ACTIONS[kind])
			if kind in ["give","take","text"] and value.is_empty():
				return Mechanics.fail("Заполните поле «%s»." % ACTIONS[kind])
			if kind in ["wait","damage"] and (not value.is_valid_float() or not is_finite(float(value)) or float(value) < 0):
				return Mechanics.fail("Для «%s» нужно неотрицательное число." % ACTIONS[kind])
			var n: Dictionary
			match kind:
				"damage": n = part.add_node("scene/call_node_method",pos,{"method":"take_damage"},{"arg":float(value)})
				"give","take": n = part.add_node("designer/item",pos,{"item":value,"count":1 if kind == "give" else -1})
				"open": n = part.add_node("designer/open",pos,{"door_path":path})
				"sound": n = part.add_node("designer/play",pos,{"audio_path":path})
				"text": n = part.add_node("ui/set_label_text",pos,{"label_path":path},{"text":value})
				"wait": n = part.add_node("flow/wait",pos,{},{"seconds":float(value)})
				"free": n = part.add_node("scene/queue_free",pos)
				_: return Mechanics.fail("Неизвестный тип действия.")
			if kind in ["damage","give","take"]:
				part.add_connection(actor.id,actor_port,n.id,"target")
			part.add_connection(prev.id,output,n.id,"in",true)
			if side == "yes" and prev == flow:
				title += "  →  " + ACTIONS[kind]
			prev = n
			output = "out"
			pos.x += 355
	if not area and part.connections.all(func(c): return c.from_node != actor.id):
		part.remove_node(actor.id)
	var candidate = Model.new()
	candidate.source_path = g.source_path
	candidate.apply_dict(g.to_dict())
	var replacing := int(spec.get("replace",0))
	if replacing:
		var removed := Mechanics.remove(candidate,replacing)
		if not removed.ok: return removed
	var result := Mechanics.insert(candidate,part,"rule",title)
	if result.ok:
		var form := spec.duplicate(true)
		form.erase("replace")
		candidate.designer.parts.back()["form"] = form
		g.apply_dict(candidate.to_dict())
	return result

@tool
extends VBoxContainer
signal rule_requested(spec: Dictionary)

const Icons = preload("res://addons/nodeforge/designer/icons.gd")
const Rules = preload("res://addons/nodeforge/designer/rules.gd")
const NFTheme = preload("res://addons/nodeforge/editor/nf_theme.gd")
const VALUE_HINT := {"quantity":"Предмет", "animation":"Имя анимации", "damage": "Урон", "give": "Предмет", "take": "Предмет", "text": "Текст на экране", "wait": "Секунды"}
const VALUE_DEFAULT := {"damage": "10", "give": "red_key", "take": "red_key", "text": "", "wait": "1"}

var _graph: RefCounted
var _host: Node
var _when := OptionButton.new()
var _condition := OptionButton.new()
var _condition_value := LineEdit.new()
var _minimum := SpinBox.new()
var _input_action := OptionButton.new()
var _otherwise := VBoxContainer.new()
var _branches := {}
var _status := Label.new()
var _submit: Button
var _door: Button
var _editing := 0
var _cancel: Button
var _scene_hint := Label.new()

func bind_graph(graph: RefCounted, host: Node) -> void:
	var changed := graph != _graph
	_graph = graph
	_host = host
	if not is_node_ready():
		return
	if changed:
		_defaults()
	else:
		_refresh_targets()
	_sync()

func _ready() -> void:
	theme = NFTheme.build_studio_theme()
	add_theme_constant_override("separation", 6)
	var bar := HBoxContainer.new()
	add_child(bar)
	var title := _label(bar, "Правило")
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 15)
	_door = _button(bar, "Дверь с ключом", "Заполнить пример для зоны входа", _door_example)
	_cancel = _button(bar, "Новое правило", "Очистить форму", func(): _defaults(); _sync())
	_submit = _button(bar, "Добавить в граф", "Создать блоки правила в графе", _send)
	NFTheme.style_primary_button(_submit)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(scroll)
	var sheet := VBoxContainer.new()
	sheet.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sheet.add_theme_constant_override("separation", 7)
	scroll.add_child(sheet)
	var event_row := HBoxContainer.new()
	sheet.add_child(event_row)
	_label(event_row, "Когда").custom_minimum_size.x = 53
	_fill(_when, Rules.EVENTS)
	event_row.add_child(_when)
	_when.item_selected.connect(func(_i): _sync())
	_input_action.fit_to_longest_item = false
	_input_action.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_input_action.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	event_row.add_child(_input_action)
	var action_names := PackedStringArray()
	if Engine.is_editor_hint():
		for setting in ProjectSettings.get_property_list():
			var name_key := str(setting.name)
			if name_key.begins_with("input/"):
				action_names.append(name_key.trim_prefix("input/"))
	else:
		action_names = PackedStringArray(InputMap.get_actions())
	for fallback in ["interact", "dash", "fire", "jump"]:
		if not action_names.has(fallback): action_names.append(fallback)
	action_names.sort()
	for id in action_names:
		_input_action.add_item(str(id))
		_input_action.set_item_metadata(_input_action.item_count - 1, str(id))
	_choose(_input_action, "interact")
	var if_row := HBoxContainer.new()
	sheet.add_child(if_row)
	_label(if_row, "Если").custom_minimum_size.x = 53
	_fill(_condition, Rules.CONDITIONS)
	if_row.add_child(_condition)
	_condition.item_selected.connect(func(_i): _sync())
	_condition_value.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if_row.add_child(_condition_value)
	_minimum.min_value = 1
	_minimum.max_value = 9999
	_minimum.prefix = "≥"
	_minimum.tooltip_text = "Сколько предметов нужно для выполнения условия"
	if_row.add_child(_minimum)
	_branch(sheet, "yes", "То")
	sheet.add_child(_otherwise)
	_branch(_otherwise, "no", "Иначе")
	_scene_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_scene_hint.add_theme_color_override("font_color", NFTheme.TEXT_MUTED)
	sheet.add_child(_scene_hint)
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.add_theme_color_override("font_color", Color.SALMON)
	add_child(_status)
	_defaults()
	_sync()

func _label(parent: Control, caption: String) -> Label:
	var label := Label.new()
	label.text = caption
	parent.add_child(label)
	return label

func _button(parent: Control, caption: String, hint: String, callback: Callable) -> Button:
	var button := Button.new()
	button.text = caption
	button.tooltip_text = hint
	button.pressed.connect(callback)
	parent.add_child(button)
	return button

func _fill(picker: OptionButton, options: Dictionary) -> void:
	for key in options:
		var caption: Variant = options[key]
		picker.add_item(str(caption[0]) if caption is Array else str(caption))
		picker.set_item_metadata(picker.item_count - 1, key)

func _key(picker: OptionButton) -> String:
	return str(picker.get_item_metadata(picker.selected)) if picker.selected >= 0 else ""

func _choose(picker: OptionButton, key: String) -> void:
	for index in picker.item_count:
		if picker.get_item_metadata(index) == key:
			picker.select(index)
			return

func _branch(parent: Control, side: String, caption: String) -> void:
	var heading := HBoxContainer.new()
	parent.add_child(heading)
	var label := _label(heading, caption)
	label.add_theme_color_override("font_color", NFTheme.ACCENT_CYAN)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var add := _button(heading, "+ Действие", "Добавить шаг в ветку «%s»" % caption, _add_row.bind(side))
	NFTheme.style_ghost_button(add)
	var list := VBoxContainer.new()
	parent.add_child(list)
	_branches[side] = list

func _clear_rows() -> void:
	for list in _branches.values():
		for row in list.get_children():
			list.remove_child(row)
			row.queue_free()

func edit_rule(frame: int, spec: Dictionary) -> void:
	_clear_rows()
	_editing = frame
	_choose(_when,str(spec.get("when","start")))
	_choose(_condition,str(spec.get("condition","always")))
	_condition_value.text = str(spec.get("value",""))
	_minimum.value = int(spec.get("minimum",1))
	_choose(_input_action,str(spec.get("action","")))
	for side in ["yes","no"]:
		for action in spec.get(side,[]):
			_add_row(side, action.kind, str(action.get("value","")), str(action.get("path","")))
	_error("")
	_sync()

func _defaults() -> void:
	_editing = 0
	_clear_rows()
	_choose(_when, "enter" if _graph != null and _graph.base_class in ["Area2D","Area3D"] else "start")
	_choose(_condition, "always")
	_condition_value.clear()
	_minimum.value = 1
	_add_row("yes", "wait", "1")
	_error("")

func _sync() -> void:
	var condition := _key(_condition)
	_input_action.visible = _key(_when) in ["press","interact"]
	_minimum.visible = condition == "item"
	_condition_value.visible = condition != "always"
	_condition_value.placeholder_text = "Название группы, например player" if condition == "group" else "Идентификатор предмета"
	_otherwise.visible = condition != "always"
	_door.visible = _graph != null and _graph.base_class in ["Area2D","Area3D"]
	for i in _when.item_count:
		var event := str(_when.get_item_metadata(i))
		var available := true
		if event in ["enter","exit","interact"]:
			available = _door.visible
		elif event == "click":
			available = _graph != null and ClassDB.is_parent_class(_graph.base_class, "BaseButton")
		_when.set_item_disabled(i, not available)
	_submit.disabled = _graph == null
	_submit.text = "Обновить правило" if _editing else "Добавить в граф"
	_cancel.visible = _editing != 0
	_scene_hint.text = "Откройте граф, чтобы добавить правило." if _graph == null else "Выберите узел с этим графом в сцене, чтобы указать дверь, звук или надпись."
	_scene_hint.visible = _graph == null or not is_instance_valid(_host)

func _add_row(side: String, kind := "damage", value := "", preferred_path := "", optional := false) -> void:
	var row := HBoxContainer.new()
	_branches[side].add_child(row)
	var action := OptionButton.new()
	action.name = "Action"
	_fill(action, Rules.ACTIONS)
	_choose(action, kind)
	row.add_child(action)
	var search := LineEdit.new()
	search.name = "Filter"
	search.placeholder_text = "Поиск"
	search.custom_minimum_size.x = 98
	search.clear_button_enabled = true
	search.tooltip_text = "Фильтр по имени или пути к цели"
	search.hide()
	row.add_child(search)
	var target := OptionButton.new()
	target.name = "Target"
	target.fit_to_longest_item = false
	target.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	target.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	row.add_child(target)
	search.text_changed.connect(func(query: String):
		_fill_targets(target, _key(action), _key(target), row.get_meta("optional"), query))
	var input := LineEdit.new()
	input.name = "Value"
	input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(input)
	var spacer := Control.new()
	spacer.name = "Space"
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(spacer)
	for direction in [-1, 1]:
		var up: bool = direction < 0
		var move := _button(row, "", "Переместить выше" if up else "Переместить ниже", _move.bind(row,direction))
		move.name = "Up" if up else "Down"
		move.icon = Icons.get_icon("up" if up else "down")
		NFTheme.style_ghost_button(move,5,4)
	var remove := _button(row, "", "Удалить действие", func():
		var parent := row.get_parent()
		parent.remove_child(row)
		_sync_order(parent)
		row.queue_free())
	remove.icon = Icons.get_icon("close")
	NFTheme.style_ghost_button(remove,5,4)
	_sync_order(row.get_parent())
	row.set_meta("optional", optional)
	_configure(row, kind, value, preferred_path)
	action.item_selected.connect(func(_index):
		row.set_meta("optional", false)
		_configure(row, _key(action), "", ""))

func _move(row: Control, direction: int) -> void:
	var list := row.get_parent()
	var next := row.get_index() + direction
	if next >= 0 and next < list.get_child_count():
		list.move_child(row, next)
		_sync_order(list)

func _sync_order(list: Node) -> void:
	for row in list.get_children():
		for key in ["Up","Down"]:
			var move := row.get_node(key) as Button
			move.visible = list.get_child_count() > 1
			move.disabled = row.get_index() == (0 if key == "Up" else list.get_child_count() - 1)

func _configure(row: HBoxContainer, kind: String, value: String, path: String) -> void:
	var input := row.get_node("Value") as LineEdit
	var target := row.get_node("Target") as OptionButton
	input.visible = VALUE_HINT.has(kind)
	input.placeholder_text = VALUE_HINT.get(kind, "")
	input.text = value if not value.is_empty() else str(VALUE_DEFAULT.get(kind, ""))
	row.get_node("Filter").hide()
	target.visible = Rules.TARGETS.has(kind)
	row.get_node("Space").visible = not input.visible and not target.visible
	if target.visible:
		_target_options(target, kind, path, row.get_meta("optional"))

func _scene_root() -> Node:
	if not is_instance_valid(_host):
		return null
	if Engine.is_editor_hint():
		var edited := EditorInterface.get_edited_scene_root()
		if edited != null and (edited == _host or edited.is_ancestor_of(_host)):
			return edited
	var root := _host
	while root.get_parent() != null and not root.get_parent() is Viewport:
		root = root.get_parent()
	return root

func _scenes(path: String, result: Array) -> void:
	for file in DirAccess.get_files_at(path):
		if file.get_extension().to_lower() in ["tscn","scn"]:
			result.append(path.path_join(file))
	for folder in DirAccess.get_directories_at(path):
		if not folder.begins_with(".") and folder != "addons":
			var sub := path.path_join(folder)
			if not FileAccess.file_exists(sub.path_join(".gdignore")) and not FileAccess.file_exists(sub.path_join("project.godot")):
				var dir := DirAccess.open(path)
				if dir and not dir.is_link(folder): _scenes(sub,result)

func _candidates(kind: String) -> Array:
	if kind == "scene":
		var scenes := []
		_scenes("res://",scenes)
		scenes.sort()
		return scenes
	var root := _scene_root()
	var result: Array = []
	if root == null:
		return result
	var pending: Array[Node] = [root]
	while not pending.is_empty():
		var candidate: Node = pending.pop_back()
		for type in Rules.TARGETS[kind]:
			if candidate.is_class(type):
				result.append(str(_host.get_path_to(candidate)))
				break
		pending.append_array(candidate.get_children())
	result.sort()
	return result

func _target_options(picker: OptionButton, kind: String, path: String, optional: bool) -> void:
	var options := _candidates(kind)
	picker.set_meta("options",options)
	var search := picker.get_parent().get_node("Filter") as LineEdit
	search.clear()
	search.visible = options.size() > 24
	_fill_targets(picker,kind,path,optional,"")

func _fill_targets(picker: OptionButton, kind: String, path: String, optional: bool, query: String) -> void:
	var needle := query.strip_edges().to_lower()
	picker.clear()
	picker.add_item("Без звука" if optional else ("Выберите сцену…" if kind == "scene" else "Выберите узел…"))
	picker.set_item_metadata(0, "")
	for relative in picker.get_meta("options"):
		if not needle.is_empty() and not needle in str(relative).to_lower() and path != relative:
			continue
		picker.add_item(relative)
		picker.set_item_metadata(picker.item_count - 1, relative)
		picker.set_item_tooltip(picker.item_count - 1, relative)
	_choose(picker, path)

func _refresh_targets() -> void:
	for list in _branches.values():
		for row in list.get_children():
			var kind := _key(row.get_node("Action"))
			if Rules.TARGETS.has(kind):
				var target := row.get_node("Target") as OptionButton
				_target_options(target, kind, _key(target), row.get_meta("optional"))

func _suggest(kind: String, words: Array) -> String:
	var candidates := _candidates(kind)
	var matches: Array = []
	for relative in candidates:
		var node := _host.get_node_or_null(NodePath(relative))
		if kind == "open" and (node == _host or node is AudioStreamPlayer3D or node is CollisionShape3D):
			continue
		for word in words:
			if str(node.name).to_lower() == word:
				return relative
			if str(node.name).to_lower().contains(word):
				matches.append(relative)
				break
	if matches.size() == 1:
		return matches[0]
	if candidates.size() == 1 and (kind != "open" or candidates[0] != "."):
		return candidates[0]
	return ""

func _door_example() -> void:
	_editing = 0
	_clear_rows()
	_choose(_when, "enter")
	_choose(_condition, "item")
	_condition_value.text = "red_key"
	_minimum.value = 1
	_add_row("yes", "open", "", _suggest("open", ["door", "двер", "ворот"]))
	_add_row("yes", "sound", "", _suggest("sound", ["door", "двер"]), true)
	_add_row("yes", "take", "red_key")
	_add_row("no", "text", "Нужен красный ключ", _suggest("text", ["hint", "message", "подсказ"]))
	_error("")
	_sync()

func _send() -> void:
	if _graph == null:
		return
	var spec := {"when": _key(_when), "condition": _key(_condition), "value": _condition_value.text.strip_edges(), "action": _key(_input_action), "yes": [], "no": []}
	if spec.condition == "item": spec.minimum = int(_minimum.value)
	if spec.condition != "always" and spec.value.is_empty():
		_error("Укажите группу или предмет для условия.")
		return
	for side in ["yes","no"]:
		if side == "no" and spec.condition == "always":
			continue
		for row in _branches[side].get_children():
			var kind := _key(row.get_node("Action"))
			var path := _key(row.get_node("Target"))
			var value := str(row.get_node("Value").text).strip_edges()
			if Rules.TARGETS.has(kind) and path.is_empty():
				if row.get_meta("optional"):
					continue
				_error("Выберите узел для действия «%s»." % Rules.ACTIONS[kind])
				return
			if kind in ["damage","wait"]:
				value = value.replace(",", ".")
			spec[side].append({"kind": kind, "value": value, "path": path})
	if spec.yes.is_empty():
		_error("Добавьте действие в ветку «То».")
		return
	_error("")
	if _editing: spec["replace"] = _editing
	rule_requested.emit(spec)

func _error(text: String) -> void:
	_status.text = text
	_status.visible = not text.is_empty()

@tool
extends VBoxContainer
## Bind from the Designer workspace. The host owns undo, scene edits and the Play session.
signal apply_requested(values: Dictionary)
signal preview_requested(values: Dictionary)
signal instance_requested(values: Dictionary)

const Store = preload("res://addons/nodeforge/designer/balance_store.gd")
const NFTheme = preload("res://addons/nodeforge/editor/nf_theme.gd")
const LABELS := {
	"sensitivity": "Чувствительность мыши",
	"speed": "Скорость", "move_speed": "Скорость движения", "walk_speed": "Скорость ходьбы",
	"sprint_speed": "Скорость бега", "jump_force": "Сила прыжка", "gravity": "Гравитация",
	"max_hp": "Запас здоровья", "damage": "Урон", "dash_distance": "Дальность рывка",
	"stamina_max": "Запас выносливости", "stamina_regen": "Восстановление выносливости",
	"shot_damage": "Урон выстрела", "shot_cooldown": "Интервал выстрелов",
	"death_delay": "Задержка смерти, с",
	"interaction_radius": "Радиус взаимодействия", "pickup_radius": "Радиус подбора",
}

var library := Store.new()
var _graph: RefCounted
var _host: Node
var _fields := {}
var _selected_id := ""
var _name_edit := LineEdit.new()
var _category := OptionButton.new()
var _presets := Tree.new()
var _grid := GridContainer.new()
var _comparison := Tree.new()
var _fold := Button.new()
var _manual_fold := false
var _filter := OptionButton.new()
var _status := Label.new()
var _title := Label.new()
var _empty := Label.new()
var _graph_button: Button
var _instance_button: Button
var _preview_button: Button
var _save_button: Button

func bind_graph(graph: RefCounted, host: Node) -> void:
	var same := graph != null and graph == _graph
	_graph = graph
	_host = host
	if not is_node_ready():
		return
	if not same:
		_clear_preset()
		_notice("")
	_rebuild_fields(same)

func _ready() -> void:
	theme = NFTheme.build_studio_theme()
	add_theme_constant_override("separation", 8)
	var toolbar := HBoxContainer.new()
	add_child(toolbar)
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_title.add_theme_font_size_override("font_size", 15)
	toolbar.add_child(_title)
	_graph_button = _button(toolbar, "В граф", "Изменить значения по умолчанию в графе", _request.bind("graph"))
	NFTheme.style_primary_button(_graph_button)
	_instance_button = _button(toolbar, "На экземпляр", "Применить к выбранному узлу сцены", _request.bind("instance"))
	_preview_button = _button(toolbar, "В Play", "Передать значения в запущенную игру", _request.bind("play"))
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(scroll)
	var columns := HBoxContainer.new()
	columns.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	columns.add_theme_constant_override("separation", 14)
	scroll.add_child(columns)
	var left := VBoxContainer.new()
	left.custom_minimum_size.x = 235
	columns.add_child(left)
	var heading := HBoxContainer.new()
	left.add_child(heading)
	var label := _label(heading, "Пресеты")
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_button(heading, "Обновить", "Перечитать библиотеку проекта", _reload)
	_presets.columns = 2
	_presets.hide_root = true
	_presets.select_mode = Tree.SELECT_ROW
	_presets.column_titles_visible = true
	_presets.set_column_title(0, "Название")
	_presets.set_column_title(1, "Категория")
	_presets.set_column_expand_ratio(0, 3)
	_presets.set_column_expand_ratio(1, 2)
	_presets.custom_minimum_size.y = 132
	_presets.add_theme_stylebox_override("panel", NFTheme.flat(NFTheme.BG_INPUT, NFTheme.BORDER_SUBTLE))
	_presets.add_theme_stylebox_override("selected", NFTheme.flat(NFTheme.BG_BTN_HOVER, NFTheme.BORDER_FOCUS, 3, 3, 1))
	_presets.add_theme_stylebox_override("selected_focus", NFTheme.flat(NFTheme.BG_BTN_HOVER, NFTheme.BORDER_FOCUS, 3, 3, 1))
	_presets.item_selected.connect(_select_preset)
	left.add_child(_presets)
	_name_edit.placeholder_text = "Название пресета"
	left.add_child(_name_edit)
	for key in Store.CATEGORIES:
		_category.add_item(Store.CATEGORIES[key])
		_category.set_item_metadata(_category.item_count - 1, key)
	_category.select(Store.CATEGORIES.keys().find("custom"))
	left.add_child(_category)
	var actions := HBoxContainer.new()
	left.add_child(actions)
	_button(actions, "Добавить", "Создать пресет из отмеченных параметров", _write_preset.bind(true))
	_save_button = _button(actions, "Сохранить", "Сохранить выбранный пресет", _write_preset.bind(false))
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	columns.add_child(right)
	_label(right, "Параметры графа")
	_empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_empty.add_theme_color_override("font_color", NFTheme.TEXT_MUTED)
	right.add_child(_empty)
	_grid.columns = 2
	_grid.add_theme_constant_override("h_separation", 8)
	_grid.add_theme_constant_override("v_separation", 3)
	right.add_child(_grid)
	var heading_table := HBoxContainer.new()
	add_child(heading_table)
	_fold.toggle_mode = true
	_fold.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_fold.size_flags_horizontal = SIZE_EXPAND_FILL
	_fold.tooltip_text = "Развернуть или свернуть таблицу сравнения"
	NFTheme.style_ghost_button(_fold)
	heading_table.add_child(_fold)
	_fold.toggled.connect(func(expanded: bool):
		_manual_fold = true
		_show_table(expanded)
	)
	_filter.add_item("Все категории")
	for key in Store.CATEGORIES:
		_filter.add_item(Store.CATEGORIES[key])
		_filter.set_item_metadata(_filter.item_count - 1, key)
	_filter.item_selected.connect(func(_index): _compare())
	heading_table.add_child(_filter)
	_comparison.hide_root = true
	_comparison.select_mode = Tree.SELECT_ROW
	_comparison.column_titles_visible = true
	_comparison.custom_minimum_size.y = 112
	_comparison.tooltip_text = "Дважды нажмите на строку, чтобы загрузить значения в форму."
	_comparison.add_theme_stylebox_override("panel", NFTheme.flat(NFTheme.BG_INPUT, NFTheme.BORDER_SUBTLE))
	_comparison.item_activated.connect(_use_comparison)
	add_child(_comparison)
	resized.connect(_fit_table)
	_fit_table()
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(_status)
	_reload()
	_rebuild_fields(false)

func _fit_table() -> void:
	if not _manual_fold:
		_show_table(size.y >= 445)

func _show_table(expanded: bool) -> void:
	_fold.set_pressed_no_signal(expanded)
	_fold.text = "Сравнение параметров" if expanded else "Сравнить пресеты"
	_fold.icon = preload("res://addons/nodeforge/designer/icons.gd").get_icon("down" if expanded else "up")
	_filter.visible = expanded
	_comparison.visible = expanded

func _button(parent: Control, caption: String, hint: String, callback: Callable) -> Button:
	var button := Button.new()
	button.text = caption
	button.tooltip_text = hint
	button.pressed.connect(callback)
	parent.add_child(button)
	return button

func _label(parent: Control, caption: String) -> Label:
	var label := Label.new()
	label.text = caption
	parent.add_child(label)
	return label

func _reload() -> void:
	var error := library.read()
	if not error.is_empty():
		_notice(error, true)
		return
	_clear_preset()
	_list_presets()
	_notice("")

func _list_presets() -> void:
	_compare()
	_presets.clear()
	var root := _presets.create_item()
	for row in library.rows:
		var item := _presets.create_item(root)
		item.set_text(0, row.name)
		item.set_text(1, Store.CATEGORIES[row.category])
		item.set_tooltip_text(0, ", ".join(row.values.keys()))
		item.set_metadata(0, row.id)
		if row.id == _selected_id:
			item.select(0)

func _compare() -> void:
	_comparison.clear()
	var keys: Array[String] = []
	var rows := library.rows.filter(func(row): return _filter.selected <= 0 or row.category == _filter.get_selected_metadata())
	for row in rows:
		for key in row.values:
			if not keys.has(key):
				keys.append(key)
	_comparison.columns = 1 + keys.size()
	_comparison.set_column_title(0,"Пресет")
	_comparison.set_column_custom_minimum_width(0, 150)
	for i in keys.size():
		var title: String = LABELS.get(keys[i], keys[i])
		_comparison.set_column_title(i+1, title)
		_comparison.set_column_custom_minimum_width(i+1, maxi(115, title.length() * 8 + 22))
	var root := _comparison.create_item()
	for row in rows:
		var record := _comparison.create_item(root)
		record.set_text(0,row.name)
		record.set_metadata(0,row.id)
		for i in keys.size():
			var found: bool = row.values.has(keys[i])
			record.set_text(i+1,str(row.values[keys[i]]) if found else "—")
			record.set_text_alignment(i+1, HORIZONTAL_ALIGNMENT_CENTER)
			record.set_custom_color(i+1, NFTheme.ACCENT_CYAN if found else NFTheme.TEXT_SUBTLE)
			record.set_tooltip_text(i+1, keys[i])

func _use_comparison() -> void:
	var record := _comparison.get_selected()
	if record:
		for item in _presets.get_root().get_children():
			if item.get_metadata(0) == record.get_metadata(0):
				item.select(0)
				_presets.scroll_to_item(item)
				_select_preset()
				return

func _clear_preset() -> void:
	_selected_id = ""
	_presets.deselect_all()
	_name_edit.clear()
	_category.select(Store.CATEGORIES.keys().find("custom"))
	_save_button.disabled = true

func _rebuild_fields(keep_edits: bool) -> void:
	var previous := _fields
	_fields = {}
	_title.text = str(_graph.graph_name) if _graph != null else "Баланс"
	for child in _grid.get_children():
		_grid.remove_child(child)
		child.queue_free()
	if _graph != null:
		for variable in _graph.variables:
			if not variable.get("exported", true) or variable.get("type") not in ["int", "float"]:
				continue
			var key := str(variable.name)
			var original: Variant = variable.get("default", 0)
			var check_box := CheckBox.new()
			check_box.text = LABELS.get(key, key)
			check_box.tooltip_text = key
			check_box.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			check_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			_grid.add_child(check_box)
			var input := LineEdit.new()
			input.custom_minimum_size.x = 82
			input.alignment = HORIZONTAL_ALIGNMENT_RIGHT
			input.expand_to_text_length = false
			input.text = str(original)
			input.tooltip_text = key + " · " + str(variable.type)
			_grid.add_child(input)
			if keep_edits and previous.has(key) and previous[key].type == variable.type and previous[key].original == original:
				check_box.button_pressed = previous[key].check.button_pressed
				input.text = previous[key].input.text
			_fields[key] = {"check": check_box, "input": input, "type": variable.type, "original": original}
			input.text_changed.connect(func(_value: String): check_box.button_pressed = true)
			check_box.toggled.connect(func(_pressed: bool): _update_actions())
	_empty.text = "Откройте граф, чтобы настроить параметры." if _graph == null else "В графе нет экспортируемых переменных int или float."
	_empty.visible = _fields.is_empty()
	_update_actions()

func _update_actions() -> void:
	var count := 0
	for field in _fields.values():
		if field.check.button_pressed: count += 1
	var has_values := count > 0
	if _graph:
		_title.text = "Выбрано полей · %d" % count if has_values else "Выберите параметры"
		_title.tooltip_text = str(_graph.graph_name)
	_graph_button.disabled = not has_values
	_preview_button.disabled = not has_values
	_instance_button.disabled = not has_values or not is_instance_valid(_host)

func _read_values() -> Dictionary:
	var values := {}
	for key in _fields:
		var field: Dictionary = _fields[key]
		if not field.check.button_pressed:
			continue
		var text := str(field.input.text).strip_edges().replace(",", ".")
		if field.type == "int" and text.is_valid_int():
			values[key] = text.to_int()
		elif field.type == "float" and text.is_valid_float() and is_finite(text.to_float()):
			values[key] = text.to_float()
		else:
			_notice("Проверьте значение «%s» (%s)." % [field.check.text, field.type], true)
			field.input.grab_focus()
			return {}
	if values.is_empty():
		_notice("Отметьте параметры, которые нужно применить.", true)
	return values

func _request(target: String) -> void:
	var values := _read_values()
	if values.is_empty():
		return
	_notice("")
	match target:
		"graph": apply_requested.emit(values)
		"instance": instance_requested.emit(values)
		"play": preview_requested.emit(values)

func _select_preset() -> void:
	var item := _presets.get_selected()
	if item == null:
		return
	_selected_id = item.get_metadata(0)
	for row in library.rows:
		if row.id != _selected_id:
			continue
		_name_edit.text = row.name
		_category.select(Store.CATEGORIES.keys().find(row.category))
		_save_button.disabled = false
		var count := 0
		for key in _fields:
			var field: Dictionary = _fields[key]
			var matched: bool = row.values.has(key)
			if matched and field.type == "int":
				matched = float(row.values[key]) == floorf(row.values[key])
			field.check.button_pressed = matched
			field.input.text = str(row.values[key]) if matched else str(field.original)
			if matched:
				if field.type == "int":
					field.input.text = str(int(row.values[key]))
				count += 1
		_notice("Подходящие параметры: %d из %d." % [count, row.values.size()])
		break

func _write_preset(create: bool) -> void:
	var title := _name_edit.text.strip_edges()
	if title.is_empty():
		_notice("Введите название пресета.", true)
		_name_edit.grab_focus()
		return
	var candidate := library.rows.duplicate(true)
	var row: Dictionary
	if create:
		row = {"id": str(ResourceUID.create_id()), "values": {}}
		candidate.append(row)
	else:
		for existing in candidate:
			if existing.id == _selected_id:
				row = existing
				break
		if row.is_empty():
			return
	var values := {}
	for field in _fields.values():
		if field.check.button_pressed:
			values = _read_values()
			if values.is_empty():
				return
			break
	# Keep parameters belonging to other graph types when editing this preset.
	for key in _fields:
		row.values.erase(key)
	row.values.merge(values, true)
	row.name = title
	row.category = _category.get_item_metadata(_category.selected)
	var error := library.write(candidate)
	if not error.is_empty():
		_notice(error, true)
		return
	_selected_id = row.id
	_list_presets()
	_notice("Пресет «%s» сохранён." % title)

func _notice(message: String, failed := false) -> void:
	_status.text = message
	_status.visible = not message.is_empty()
	_status.add_theme_color_override("font_color", Color.SALMON if failed else NFTheme.TEXT_MUTED)

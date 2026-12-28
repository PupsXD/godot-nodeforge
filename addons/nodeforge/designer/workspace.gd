@tool
extends VBoxContainer
## One source of truth: the Logic editor owns the model, per-document undo and persistence.
signal open_graph(id: int)

const Icons = preload("res://addons/nodeforge/designer/icons.gd")
const UI = preload("res://addons/nodeforge/editor/nf_theme.gd")
const Compat = preload("res://addons/nodeforge/core/compat.gd")
const Validator = preload("res://addons/nodeforge/core/graph_validator.gd")
const Mechanics = preload("res://addons/nodeforge/designer/mechanics.gd")
const Rules = preload("res://addons/nodeforge/designer/rules.gd")
const Balance = preload("res://addons/nodeforge/designer/balance_panel.gd")
const RulePanel = preload("res://addons/nodeforge/designer/rule_panel.gd")

var editor: Control
var host: Node
var _links := {}
var _blocked := ""
var _debugger: EditorDebuggerPlugin
var _history: Array[Dictionary] = []
var _title := Label.new()
var _subtitle := Label.new()
var _status := Label.new()
var _save := Button.new()
var _tabs := TabContainer.new()
var _installed := VBoxContainer.new()
var _available := VBoxContainer.new()
var _issues := VBoxContainer.new()
var _log := ItemList.new()
var _instances := OptionButton.new()
var _undo := Button.new()
var _redo := Button.new()
var _balance := Balance.new()
var _rules := RulePanel.new()
var _player_button := Button.new()
var _graph_button := Button.new()
var _search := LineEdit.new()
var _catalog := VBoxContainer.new()
var _no_results: Label
var _options_scroll: ScrollContainer
var _graph_only := false
var _catalog_title: Label
var _on_object: Label
var _divider := VSeparator.new()

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_theme_constant_override("separation", 0)
	var top := _bar(UI.BG_SURFACE, 15, 11)
	var titles := VBoxContainer.new()
	titles.size_flags_horizontal = SIZE_EXPAND_FILL
	top.add_child(titles)
	for label in [_title, _subtitle]:
		titles.add_child(label)
		label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_title.add_theme_font_size_override("font_size", 19)
	_subtitle.add_theme_color_override("font_color", UI.TEXT_MUTED)
	_button(top, _player_button, "Назначить игроком", func(): assign_player(host))
	_button(top, _undo, "Отмена", _undo_pressed.bind(false))
	_button(top, _redo, "Повтор", _undo_pressed.bind(true))
	_button(top, _graph_button, "К графу", func(): open_graph.emit(-1))
	_undo.icon = Icons.get_icon("undo")
	_redo.icon = Icons.get_icon("redo")
	_undo.tooltip_text = "Отменить последнее изменение графа"
	_redo.tooltip_text = "Повторить изменение графа"
	_player_button.tooltip_text = "Добавить в группу player для дверей и ловушек"
	_graph_button.tooltip_text = "Открыть блоки в Logic Graphs"
	_button(top, _save, "Сохранить", save)
	UI.style_primary_button(_save)
	for button in [_save,_player_button,_graph_button,_undo,_redo]:
		button.size_flags_vertical = SIZE_SHRINK_CENTER
		button.custom_minimum_size.y = 34

	var margin := MarginContainer.new()
	for side in ["top", "bottom", "left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 14)
	margin.size_flags_vertical = SIZE_EXPAND_FILL
	add_child(margin)
	margin.add_child(_tabs)
	_tabs.add_theme_stylebox_override("panel", UI.flat(UI.BG_SURFACE, UI.BORDER_SUBTLE, 7, 16, 16))
	for state in ["selected", "unselected", "hovered"]:
		var active: bool = state == "selected"
		_tabs.add_theme_stylebox_override("tab_" + state, UI.flat(UI.BG_BTN_HOVER if active else UI.BG_SURFACE, UI.BORDER if active else UI.BORDER_SUBTLE, 5, 16, 9))
	_tabs.add_theme_color_override("font_selected_color", UI.ACCENT_CYAN)
	_tabs.add_theme_color_override("font_unselected_color", UI.TEXT_MUTED)

	var deck := HBoxContainer.new()
	deck.name = "Механики"
	_tabs.add_child(deck)
	deck.add_theme_constant_override("separation", 16)
	var active := VBoxContainer.new()
	active.size_flags_horizontal = SIZE_EXPAND_FILL
	active.size_flags_stretch_ratio = 0.88
	deck.add_child(active)
	_on_object = _label(active, "На объекте", UI.TEXT_PRIMARY, 16)
	_on_object.custom_minimum_size.y = 32
	_on_object.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_scroll(active, _installed)
	deck.add_child(_divider)
	_catalog.size_flags_horizontal = SIZE_EXPAND_FILL
	deck.add_child(_catalog)
	var heading := HBoxContainer.new()
	heading.custom_minimum_size.y = 32
	_catalog.add_child(heading)
	_catalog_title = _label(heading, "Добавить механику", UI.TEXT_PRIMARY, 16)
	_catalog_title.size_flags_horizontal = SIZE_EXPAND_FILL
	_search.placeholder_text = "Поиск"
	_search.tooltip_text = "Поиск по названию и описанию · Ctrl+F"
	_search.right_icon = Icons.get_icon("search")
	_search.clear_button_enabled = true
	_search.custom_minimum_size.x = 135
	_search.text_changed.connect(_filter_catalog)
	heading.add_child(_search)
	_no_results = _label(_catalog,"Ничего не найдено. Измените запрос.",UI.TEXT_MUTED)
	_no_results.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_no_results.hide()
	_options_scroll = _scroll(_catalog, _available)
	_rules.name = "Правила"
	_tabs.add_child(_rules)
	_rules.rule_requested.connect(add_rule)
	_balance.name = "Баланс"
	_tabs.add_child(_balance)
	_balance.apply_requested.connect(_set_defaults)
	_balance.instance_requested.connect(_set_instance)
	_balance.preview_requested.connect(_send_preview)

	var check := VBoxContainer.new()
	check.name = "Почему не работает?"
	_tabs.add_child(check)
	var row := HBoxContainer.new()
	check.add_child(row)
	_label(row, "Проверка сцены", UI.TEXT_PRIMARY, 16).size_flags_horizontal = SIZE_EXPAND_FILL
	_button(row, Button.new(), "Проверить ещё раз", diagnose)
	_scroll(check, _issues)
	var log_row := HBoxContainer.new()
	check.add_child(log_row)
	_label(log_row, "События в Play", UI.ACCENT_CYAN, 14).size_flags_horizontal = SIZE_EXPAND_FILL
	_button(log_row, Button.new(), "Очистить", func(): _history.clear(); _log.clear())
	_log.custom_minimum_size.y = 115
	_log.item_activated.connect(func(index: int): _jump(_log.get_item_metadata(index)))
	check.add_child(_log)
	_tabs.tab_changed.connect(func(tab: int):
		if not _save.disabled:
			notice(["Добавьте механику или откройте нужную часть графа.",
				"Соберите правило, добавьте его в граф и сохраните.",
				"Проверьте в Play. Сохраните в графе или на выбранном экземпляре.",
				"Дважды нажмите на событие в Play, чтобы открыть его блок."][tab])
			_status.add_theme_color_override("font_color", UI.TEXT_MUTED)
		if tab == 3:
			diagnose()
			_redraw_log()
	)
	var bottom := _bar(UI.BG_HEADER, 16, 9)
	bottom.add_child(_status)
	_status.size_flags_horizontal = SIZE_EXPAND_FILL
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.max_lines_visible = 3
	_status.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_instances.custom_minimum_size.x = 225
	_instances.fit_to_longest_item = false
	_instances.tooltip_text = "Куда отправлять изменения баланса в Play"
	bottom.add_child(_instances)
	resized.connect(_fit_toolbar)
	_fit_toolbar()

func _fit_toolbar() -> void:
	var compact := size.x < 930
	_undo.text = "" if compact else "Отмена"
	_redo.text = "" if compact else "Повтор"
	_catalog_title.text = "Добавить" if compact else "Добавить механику"
	_search.custom_minimum_size.x = 115 if compact else 180
	var attach := is_instance_valid(host) and host.get_script() == null
	_save.text = ("Привязать" if compact else "Сохранить и привязать") if attach else "Сохранить граф"
	_save.tooltip_text = "Сохранить граф и привязать скрипт к выбранному объекту" if attach else "Сохранить и скомпилировать граф"
	if is_instance_valid(host):
		_player_button.text = "Игрок  ✓" if host.is_in_group("player") else ("Игрок +" if compact else "Назначить игроком")
		_title.text = str(host.name) if compact else _title.tooltip_text

func _shortcut_input(event: InputEvent) -> void:
	if not is_visible_in_tree() or _tabs.current_tab != 0 or not _search.is_visible_in_tree():
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.ctrl_pressed and event.keycode == KEY_F:
			_search.grab_focus()
			_search.select_all()
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_ESCAPE and _search.has_focus():
			_search.clear()
			_filter_catalog("")
			_search.release_focus()
			get_viewport().set_input_as_handled()

func _filter_catalog(query: String) -> void:
	var needle := query.strip_edges().to_lower()
	var found := 0
	for card in _available.get_children():
		card.visible = needle.is_empty() or needle in str(card.get_meta("query",""))
		if card.visible: found += 1
	_no_results.visible = found == 0
	_options_scroll.scroll_vertical = 0

func _bar(color: Color, h: int, v: int) -> HBoxContainer:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UI.flat(color, UI.BORDER_SUBTLE, 0, h, v))
	add_child(panel)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	panel.add_child(row)
	return row

func _scroll(parent: Control, column: Control) -> ScrollContainer:
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.size_flags_horizontal = SIZE_EXPAND_FILL
	sc.size_flags_vertical = SIZE_EXPAND_FILL
	parent.add_child(sc)
	sc.add_child(column)
	column.size_flags_horizontal = SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", 8)
	return sc

func _label(parent: Control, text: String, color := UI.TEXT_MUTED, pixels := 13) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", pixels)
	label.add_theme_color_override("font_color", color)
	parent.add_child(label)
	return label

func _button(parent: Control, button: Button, caption: String, callback: Callable) -> Button:
	button.text = caption
	button.pressed.connect(callback)
	parent.add_child(button)
	return button

func _row(parent: Control, heading: String, detail: String, accent: Color, action: String = "", callback := Callable(), icon := "") -> Button:
	var card := PanelContainer.new()
	card.set_meta("query", (heading + " " + detail + " " + icon).to_lower())
	var surface := UI.flat(UI.BG_CARD, UI.BORDER_SUBTLE, 7, 11, 9)
	if parent == _available:
		surface = UI.flat(UI.BG_SURFACE, UI.BORDER_SUBTLE, 0, 5, 9, 0)
		surface.border_color = UI.BORDER
		surface.border_width_bottom = 1
	card.add_theme_stylebox_override("panel", surface)
	parent.add_child(card)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	card.add_child(row)
	if not icon.is_empty():
		var marker := TextureRect.new()
		marker.texture = Icons.get_icon(icon)
		marker.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		marker.mouse_filter = MOUSE_FILTER_IGNORE
		row.add_child(marker)
	var text := VBoxContainer.new()
	text.size_flags_horizontal = SIZE_EXPAND_FILL
	row.add_child(text)
	_label(text, heading, accent, 14).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if not detail.is_empty():
		_label(text, detail).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if action.is_empty():
		return null
	var button := _button(row, Button.new(), action, callback)
	button.size_flags_vertical = SIZE_SHRINK_CENTER
	return button

func _clear(parent: Control) -> void:
	for child in parent.get_children():
		parent.remove_child(child)
		child.queue_free()

func notice(text: String, error := false) -> void:
	_status.text = text
	_status.tooltip_text = text
	_status.add_theme_color_override("font_color", Color("ffac8c") if error else UI.ACCENT_GREEN)

func follow_selection() -> void:
	var selected := Compat.get_selected_nodes(editor.plugin)
	bind_host(selected[0] if selected.size() == 1 else null)

## Transliterate only new Designer filenames. Existing graph paths remain authoritative.
static func _behavior_name(target: Node) -> String:
	const LETTERS := "абвгдеёжзийклмнопрстуфхцчшщъыьэюя"
	const LATIN := ["a","b","v","g","d","e","yo","zh","z","i","y","k","l","m","n","o","p","r","s","t","u","f","kh","ts","ch","sh","shch","","y","","e","yu","ya"]
	var raw := str(target.name).to_snake_case()
	var stem := ""
	for letter in raw:
		var idx := LETTERS.find(letter)
		if idx >= 0:
			stem += LATIN[idx]
		elif (letter >= "a" and letter <= "z") or (letter >= "0" and letter <= "9"):
			stem += letter
		elif not stem.is_empty() and not stem.ends_with("_"):
			stem += "_"
	stem = stem.left(72).trim_suffix("_")
	return (stem if not stem.is_empty() else target.get_class().to_snake_case()) + "_behavior"

func bind_host(target: Node) -> void:
	if host != target:
		_search.clear()
		_graph_only = false
	host = target
	_blocked = ""
	if host != null:
		var script := host.get_script() as Script
		if script:
			var source := Compat.extract_nodeforge_source(script.resource_path)
			if not source.ends_with(".nfg.json") or not editor.open_graph_file(source):
				_blocked = "У объекта уже есть скрипт. Выберите другой объект или дочерний узел."
		else:
			var graph = _links.get(host.get_instance_id())
			if not graph or not editor._open_docs.any(func(doc): return doc.graph == graph):
				graph = editor.fresh_template("blank", _behavior_name(host), host.get_class())
				graph.nodes.clear()
				graph.next_id = 1
				_links[host.get_instance_id()] = graph
			editor._open_or_focus_graph_model(graph)
	if editor.current_graph and ClassDB.class_exists(editor.current_graph.base_class) and not ClassDB.is_parent_class(editor.current_graph.base_class,"Node"):
		_blocked = "Выберите объект сцены. Ресурсы редактируются в Logic Graphs."
	if editor.current_graph and editor.current_graph.target_language != "gdscript":
		_blocked = "Designer поддерживает GDScript. Смените язык в настройках графа."
	refresh()
	if _blocked:
		notice(_blocked, true)
	elif host:
		notice("Выберите механику или составьте правило для «%s»." % host.name)
	else:
		notice("Выберите один объект в дереве сцены." if not _graph_only else "Работа с графом без привязки к сцене.")
	if not _blocked: _status.add_theme_color_override("font_color", UI.TEXT_MUTED)

func refresh() -> void:
	var g = editor.current_graph
	if not g:
		return
	var attached := is_instance_valid(host)
	var welcome := not attached and not _graph_only
	_tabs.tabs_visible = not welcome and _blocked.is_empty()
	_title.tooltip_text = "%s   ·   %s" % [host.name if attached else g.graph_name, host.get_class() if attached else g.base_class]
	_title.text = "Выберите объект сцены" if welcome else _title.tooltip_text
	_subtitle.text = _blocked if _blocked else ("●  " if editor.is_active_doc_dirty() else "") + str(g.source_path)
	if welcome:
		_subtitle.text = "В дереве Godot слева выделите один узел."
	_subtitle.tooltip_text = _subtitle.text
	_save.disabled = welcome or not _blocked.is_empty()
	_undo.disabled = editor._undo_stack.is_empty() or _save.disabled
	_redo.disabled = editor._redo_stack.is_empty() or _save.disabled
	for button in [_undo, _redo, _save]:
		button.visible = not _save.disabled
	_player_button.visible = attached and (host is CharacterBody3D or host is CharacterBody2D)
	_player_button.disabled = attached and host.is_in_group("player")
	_fit_toolbar()
	_clear(_installed)
	_clear(_available)
	_on_object.text = "С чего начать" if welcome else ("На объекте" if attached else "В графе")
	_catalog.visible = not _save.disabled
	_divider.visible = _catalog.visible
	for idx in [1,2,3]:
		_tabs.set_tab_disabled(idx, _save.disabled)
	if _save.disabled:
		_instances.hide()
		_tabs.current_tab = 0
		if welcome:
			_row(_installed,"Персонаж","Выберите CharacterBody3D для движения и здоровья или CharacterBody2D для платформера.",UI.TEXT_PRIMARY,"",Callable(),"movement")
			_row(_installed,"Ловушка или дверь с ключом","Выберите Area3D с формой столкновения. Она заметит вход игрока.",UI.TEXT_PRIMARY,"",Callable(),"trap")
			_row(_installed,"Продолжить работу с графом",g.source_path,UI.TEXT_MUTED,"Открыть без привязки",_edit_without_host,"rule")
		else:
			_row(_installed,"Скрипт защищён",_blocked,Color("ffbf85"))
		return
	var records := {}
	for record in g.designer.get("parts",[]):
		records[record.key] = record
	for key in Mechanics.CATALOG:
		var entry: Array = Mechanics.CATALOG[key]
		var known := Mechanics.find(g, entry[3])
		if not known.is_empty():
			if key in ["movement","fps_walk"] and (key == "fps_walk") != records.has("fps_walk"):
				continue
			var go := _row(_installed,entry[0],entry[2],UI.TEXT_PRIMARY,"В граф",open_graph.emit.bind(known.id),key)
			if records.has(key):
				_part_actions(go,records[key])
		elif Mechanics.compatible(g,key):
			_row(_available,entry[0],entry[2],UI.TEXT_PRIMARY,"+  Добавить",add_mechanic.bind(key),key)
	for part in g.designer.get("parts",[]):
		if part.key == "rule" and not g.find_group(int(part.frame)).is_empty():
			var live: Array = part.nodes.filter(func(i): return not g.find_node(int(i)).is_empty())
			if not live.is_empty():
				var go := _row(_installed,part.title,"Правило",UI.ACCENT_CYAN,"В граф",open_graph.emit.bind(int(live[0])),"rule")
				_part_actions(go,part)
	if not _installed.get_child_count():
		if g.nodes.is_empty() and g.base_class == "CharacterBody3D":
			var start := _row(_installed,"Быстрый старт","Движение и здоровье одним действием. Скорость и HP можно изменить в «Балансе».",UI.ACCENT_CYAN,"Собрать",_start_player)
			UI.style_primary_button(start)
		else:
			_row(_installed,"Начните с механики" if g.nodes.is_empty() else "Свой граф · %s блоков" % g.nodes.size(),
				"Выберите поведение справа или откройте «Правила». Все изменения можно отменить.",UI.ACCENT_CYAN)
	else:
		_on_object.text += "  ·  %d" % _installed.get_child_count()
	_row(_available,"Своё правило","Событие, условие и действия для обеих веток",UI.TEXT_PRIMARY,"Собрать",func(): _tabs.current_tab = 1, "rule")
	_filter_catalog(_search.text)
	_balance.bind_graph(g,host if attached else null)
	_rules.bind_graph(g,host if attached else null)
	if _rules._editing != 0 and g.find_group(_rules._editing).is_empty():
		_rules._defaults()
		_rules._sync()
	_update_instances()
	_redraw_log()
	if _tabs.current_tab == 3:
		diagnose()

func _edit_without_host() -> void:
	_graph_only = true
	refresh()
	notice("Изменения попадут в текущий граф.")

func _start_player() -> void:
	_change(func(copy):
		for key in ["movement","health"]:
			var result := Mechanics.add(copy,key)
			if not result.ok: return result
		return {"ok":true, "title":"Движение и здоровье"}
	)

func _part_actions(go: Button, part: Dictionary) -> void:
	var stamp := Mechanics.signature(editor.current_graph,part)
	if stamp == "" or stamp != part.get("signature"):
		go.tooltip_text = "У этой механики общие связи или ручные правки. Измените её в графе."
		return
	var actions := go.get_parent() as HBoxContainer
	if part.key == "rule" and part.has("form"):
		var edit := _button(actions, Button.new(), "Изменить", func():
			_tabs.current_tab = 1
			_rules.edit_rule(part.frame,part.form)
		)
		edit.size_flags_vertical = SIZE_SHRINK_CENTER
	var remove := _button(actions, Button.new(), "", _change.bind(Mechanics.remove.bind(int(part.frame))))
	remove.icon = Icons.get_icon("close")
	UI.style_ghost_button(remove,4,4)
	remove.tooltip_text = "Убрать из графа. Доступна отмена."
	remove.size_flags_vertical = SIZE_SHRINK_CENTER

func _undo_pressed(forward: bool) -> void:
	if forward: editor.redo()
	else: editor.undo()
	refresh()
	notice("Изменение повторено." if forward else "Изменение отменено.")

func add_rule(spec: Dictionary) -> void:
	_change(Rules.build.bind(spec))

func add_mechanic(key: String) -> void:
	_change(Mechanics.add.bind(key))

func _change(operation: Callable) -> void:
	if _save.disabled and not _blocked: return
	if _blocked:
		notice(_blocked, true)
		return
	var g = editor.current_graph
	var copy = Mechanics.Model.new()
	copy.apply_dict(g.to_dict())
	copy.source_path = g.source_path
	var change: Dictionary = operation.call(copy)
	if not change.ok:
		notice(change.error,true)
		return
	_search.clear()
	editor._push_undo()
	g.apply_dict(copy.to_dict())
	editor._reload_ui_from_current_graph()
	refresh()
	if change.get("removed",false):
		notice("Убрано · %s. Нажмите «Отмена», чтобы вернуть." % change.title)
	elif change.has("frame") and g.designer.parts.back().key == "rule":
		var latest: Dictionary = g.designer.parts.back()
		if latest.signature != "":
			_rules.edit_rule(latest.frame, latest.form)
		notice("Правило в графе · " + change.title)
	else:
		notice("Добавлено · %s. Проверьте сцену и сохраните граф." % change.title)

func save() -> void:
	if _save.disabled or _blocked:
		return
	if editor.current_graph.designer.is_empty():
		editor.current_graph.designer = {"parts":[]}
		editor._mark_active_dirty(true)
	var ok: bool = editor.attach_graph(host) if is_instance_valid(host) else editor.save_and_compile_current()
	if ok:
		refresh()
		notice("Граф сохранён. Сохраните изменения сцены в Godot." if is_instance_valid(host) else "Граф сохранён и скомпилирован.")
	else:
		notice(editor.last_error,true)

func _root() -> Node:
	if not is_instance_valid(host): return null
	if editor.plugin and Engine.is_editor_hint():
		return EditorInterface.get_edited_scene_root()
	var node := host
	while node.get_parent() and not node.get_parent() is Window:
		node = node.get_parent()
	return node

func diagnose() -> void:
	_clear(_issues)
	var root := _root()
	var g = editor.current_graph
	if root == null:
		_row(_issues,"Сцена не выбрана","Выберите объект в дереве сцены, чтобы проверить связи и коллизии.",UI.ACCENT_CYAN)
	var findings := Validator.validate(g)
	findings.append_array(Validator.validate_scene(g,host if root else null,root))
	if findings.is_empty() and root:
		_row(_issues,"Ошибок в связях не найдено","Для проверки поведения запустите сцену в Play.",UI.ACCENT_GREEN)
	for finding in findings:
		var id := int(finding.node_id)
		var heading := "Проверить" if finding.severity != "error" else "Ошибка"
		var accent := Color("ffbe83") if finding.severity != "error" else Color("ff8888")
		_row(_issues,heading + ("  ·  #%d" % id if id > 0 else ""),finding.message,accent,"В граф" if id > 0 else "",open_graph.emit.bind(id))
		if finding.fix_kind == "assign_player" and root:
			var bodies: Array[Node] = [root]
			bodies.append_array(root.find_children("*","",true,false))
			for body in bodies:
				if body is CharacterBody3D or body is CharacterBody2D:
					_button(_issues, Button.new(), "Назначить игроком · " + str(root.get_path_to(body)), assign_player.bind(body))
		elif finding.fix_kind in ["wire_delta", "add_process_event", "remove_broken_link"]:
			_button(_issues, Button.new(), "Исправить в графе", _fix.bind(finding))

func _fix(finding: Dictionary) -> void:
	editor._push_undo()
	Validator.apply_fix(editor.current_graph, finding)
	editor._reload_ui_from_current_graph()
	refresh()

func assign_player(body: Node) -> void:
	if not is_instance_valid(body) or body.is_in_group("player"):
		return
	if editor.plugin:
		var history: EditorUndoRedoManager = editor.plugin.get_undo_redo()
		history.create_action("Назначить игрока",UndoRedo.MERGE_DISABLE,body)
		history.add_do_method(body,"add_to_group","player",true)
		history.add_undo_method(body,"remove_from_group","player")
		history.commit_action()
	else:
		body.add_to_group("player",true)
	refresh()
	notice("«%s» входит в группу player. Сохраните сцену." % body.name)

func _set_defaults(values: Dictionary) -> void:
	if _blocked: return
	var graph = editor.current_graph
	editor._push_undo()
	for key in values:
		graph.find_variable(key)["default"] = values[key]
	editor._reload_ui_from_current_graph()
	refresh()
	notice("Изменены значения графа. Сохраните их или отмените правку.")

func _set_instance(values: Dictionary) -> void:
	if not is_instance_valid(host) or not host.get_script() or host.get_script().resource_path != editor.current_graph.output_path:
		notice("Сначала сохраните и привяжите граф.",true)
		return
	for key in values:
		if not key in host:
			notice("Сохраните граф, чтобы обновить поля объекта.",true)
			return
	if editor.plugin:
		var history: EditorUndoRedoManager = editor.plugin.get_undo_redo()
		history.create_action("Изменить параметры NodeForge",UndoRedo.MERGE_DISABLE,host)
		for key in values:
			history.add_do_property(host,key,values[key])
			history.add_undo_property(host,key,host.get(key))
		history.commit_action()
	else:
		for key in values:
			host.set(key,values[key])
	notice("Изменён только «%s». Сохраните сцену." % host.name)

func bind_debugger(debugger_plugin: EditorDebuggerPlugin) -> void:
	_debugger = debugger_plugin
	_debugger.observed.connect(_observe)
	_debugger.instances_changed.connect(_update_instances)

func _update_instances() -> void:
	var previous: String = str(_instances.get_selected_metadata()) if _instances.selected >= 0 else ""
	_instances.clear()
	if is_instance_valid(_debugger) and editor.current_graph:
		for key in _debugger.instances:
			var entry: Dictionary = _debugger.instances[key]
			if entry.graph == editor.current_graph.source_path:
				_instances.add_item("Play · " + entry.path)
				_instances.set_item_metadata(_instances.item_count-1,key)
				if previous == key: _instances.select(_instances.item_count-1)
	_instances.visible = _instances.item_count > 0 and not _save.disabled

func _send_preview(values: Dictionary) -> void:
	if _instances.selected < 0 or not is_instance_valid(_debugger) or not _debugger.preview(_instances.get_selected_metadata(),values):
		notice("Сохраните граф Designer и запустите сцену в режиме отладки.",true)
	else:
		notice("Изменения отправлены в Play. Для сохранения нажмите «В граф» или «На экземпляр».")

func _observe(graph: String, block: int, path: String, text: String) -> void:
	_history.push_front({"graph":graph,"block":block,"text":"%s    %s    %s" % [Time.get_time_string_from_system(),path.get_file(),text]})
	if _history.size() > 160: _history.pop_back()
	if visible and _tabs.current_tab == 3:
		_redraw_log()
	if block == -1 and editor.current_graph and editor.current_graph.source_path == graph:
		notice(text)

func _jump(entry: Dictionary) -> void:
	if not entry.is_empty() and editor.open_graph_file(entry.graph):
		open_graph.emit(entry.block)

func _redraw_log() -> void:
	_log.clear()
	for entry in _history:
		var idx := _log.add_item(entry.text)
		_log.set_item_metadata(idx,entry)
		_log.set_item_tooltip(idx,"%s · #%s" % [entry.graph,entry.block])
	if not _log.item_count:
		_log.add_item("Запустите игру. Дважды нажмите на событие, чтобы найти блок.")
		_log.set_item_metadata(0,{})

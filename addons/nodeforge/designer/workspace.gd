@tool
extends VBoxContainer
## One source of truth: the Logic editor owns the model, per-document undo and persistence.
signal open_graph(id: int)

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
	_button(top, Button.new(), "К графу  ↗", func(): open_graph.emit(-1))
	_button(top, _save, "Сохранить", save)
	UI.style_primary_button(_save)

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
	var left := _scroll(deck, _installed)
	left.size_flags_stretch_ratio = 0.75
	deck.add_child(VSeparator.new())
	_scroll(deck, _available)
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
		if tab == 3:
			diagnose()
			_redraw_log()
	)
	var bottom := _bar(UI.BG_HEADER, 16, 9)
	bottom.add_child(_status)
	_status.size_flags_horizontal = SIZE_EXPAND_FILL
	_status.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_instances.custom_minimum_size.x = 225
	_instances.fit_to_longest_item = false
	_instances.tooltip_text = "Куда отправлять изменения баланса в Play"
	bottom.add_child(_instances)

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

func _row(parent: Control, heading: String, detail: String, accent: Color, action: String = "", callback := Callable()) -> Button:
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UI.flat(UI.BG_CARD, UI.BORDER_SUBTLE, 7, 13, 10))
	parent.add_child(card)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	card.add_child(row)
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

func bind_host(target: Node) -> void:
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
				graph = editor.fresh_template("blank", String(host.name) + "_behavior", host.get_class())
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
		notice("Открыт текущий граф. Чтобы привязать механику, выберите один объект в дереве сцены.")

func refresh() -> void:
	var g = editor.current_graph
	if not g:
		return
	var attached := is_instance_valid(host)
	_title.text = "%s   ·   %s" % [host.name if attached else g.graph_name, host.get_class() if attached else g.base_class]
	_subtitle.text = _blocked if _blocked else ("●  " if editor.is_active_doc_dirty() else "") + str(g.source_path)
	_subtitle.tooltip_text = _subtitle.text
	_save.text = "Сохранить и привязать" if attached and host.get_script() == null else "Сохранить граф"
	_save.disabled = not _blocked.is_empty()
	_undo.disabled = editor._undo_stack.is_empty() or _save.disabled
	_redo.disabled = editor._redo_stack.is_empty() or _save.disabled
	_player_button.visible = attached and (host is CharacterBody3D or host is CharacterBody2D)
	_player_button.disabled = attached and host.is_in_group("player")
	_player_button.text = "Игрок  ✓" if _player_button.disabled else "Назначить игроком"
	_clear(_installed)
	_clear(_available)
	_label(_installed,"На объекте",UI.TEXT_PRIMARY,16)
	_label(_available,"Добавить механику",UI.TEXT_PRIMARY,16)
	for idx in [1,2,3]:
		_tabs.set_tab_disabled(idx, _save.disabled)
	if _save.disabled:
		_tabs.current_tab = 0
		_row(_installed,"Скрипт защищён",_blocked,Color("ffbf85"))
		return
	var records := {}
	for record in g.designer.get("parts",[]):
		records[record.key] = record
	for key in Mechanics.CATALOG:
		var entry: Array = Mechanics.CATALOG[key]
		var known := Mechanics.find(g, entry[3])
		if not known.is_empty():
			var go := _row(_installed,entry[0],entry[2],UI.ACCENT_GREEN,"В граф",open_graph.emit.bind(known.id))
			if records.has(key):
				_part_actions(go,records[key])
		elif Mechanics.compatible(g,key):
			_row(_available,entry[0],entry[2],UI.TEXT_PRIMARY,"+  Добавить",add_mechanic.bind(key))
	for part in g.designer.get("parts",[]):
		if part.key == "rule" and not g.find_group(int(part.frame)).is_empty():
			var live: Array = part.nodes.filter(func(i): return not g.find_node(int(i)).is_empty())
			if not live.is_empty():
				var go := _row(_installed,part.title,"Правило",UI.ACCENT_CYAN,"В граф",open_graph.emit.bind(int(live[0])))
				_part_actions(go,part)
	if _installed.get_child_count() == 1:
		_row(_installed,"Начните с механики" if g.nodes.is_empty() else "Свой граф · %s блоков" % g.nodes.size(),
			"Выберите поведение справа или откройте «Правила». Все изменения можно отменить.",UI.ACCENT_CYAN)
	_row(_available,"Своё правило","Событие, условие и действия для обеих веток",UI.ACCENT_CYAN,"Собрать",func(): _tabs.current_tab = 1)
	_balance.bind_graph(g,host if attached else null)
	_rules.bind_graph(g,host if attached else null)
	if _rules._editing != 0 and g.find_group(_rules._editing).is_empty():
		_rules._defaults()
		_rules._sync()
	_update_instances()
	_redraw_log()
	if _tabs.current_tab == 3:
		diagnose()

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
	var remove := _button(actions, Button.new(), "×", _change.bind(Mechanics.remove.bind(int(part.frame))))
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
	if _blocked:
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
	_instances.visible = _instances.item_count > 0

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
		_log.add_item("Сохраните граф Designer и запустите игру. Двойной щелчок по событию откроет блок.")
		_log.set_item_metadata(0,{})

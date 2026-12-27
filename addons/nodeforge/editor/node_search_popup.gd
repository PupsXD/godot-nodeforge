@tool
extends PopupPanel
## Searchable, Context-Aware Node Creation Popup (Unreal Blueprints style!):
## - Supports Smart Context Drop (filters ONLY nodes compatible with dragged pin!)
## - Plain-English fuzzy keyword search ("camera", "shake", "jump", "wait", "chase", "destroy")
## - Simple / Pro mode toggle (hides 300+ raw ClassDB Engine API methods until needed)
## - Live 1-line Description Footer showing what the highlighted node does before you add it

const T = preload("res://addons/nodeforge/core/graph_types.gd")
const Registry = preload("res://addons/nodeforge/core/node_registry.gd")

signal node_chosen(node_type: String)

var _banner_lbl: Label
var _search: LineEdit
var _pro_check: CheckBox
var _tree: Tree
var _desc_title: Label
var _desc_body: Label

var _base_class: String = "Node3D"
var _include_pro: bool = false
var _filter_type: String = "" # Empty = show all; non-empty = Smart Context Drop filter!
var _filter_need_input: bool = true

func _init() -> void:
	size = Vector2i(420, 520)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 8)
	margin.add_theme_constant_override("margin_right", 8)
	margin.add_theme_constant_override("margin_top", 8)
	margin.add_theme_constant_override("margin_bottom", 8)
	add_child(margin)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	margin.add_child(vb)

	_banner_lbl = Label.new()
	_banner_lbl.visible = false
	_banner_lbl.add_theme_font_size_override("font_size", 12)
	_banner_lbl.add_theme_color_override("font_color", Color(0.45, 0.92, 1.0))
	vb.add_child(_banner_lbl)

	_search = LineEdit.new()
	_search.placeholder_text = "Type what you want (e.g. camera, shake, jump, wait, chase)..."
	_search.clear_button_enabled = true
	_search.text_changed.connect(_rebuild_tree)
	_search.text_submitted.connect(_on_search_submit)
	vb.add_child(_search)

	_pro_check = CheckBox.new()
	_pro_check.text = "Include Pro / Engine API (ClassDB 300+ methods)"
	_pro_check.add_theme_font_size_override("font_size", 11)
	_pro_check.toggled.connect(func(on: bool):
		_include_pro = on
		_rebuild_tree(_search.text)
	)
	vb.add_child(_pro_check)

	_tree = Tree.new()
	_tree.hide_root = true
	_tree.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_tree.item_selected.connect(_on_item_selected)
	_tree.item_activated.connect(_on_item_activated)
	vb.add_child(_tree)

	# Live beginner-friendly description footer card
	var footer_panel := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.09, 0.11, 0.15, 0.96)
	sb.border_color = Color(0.24, 0.34, 0.50, 0.85)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(5)
	sb.set_content_margin_all(8)
	footer_panel.add_theme_stylebox_override("panel", sb)
	vb.add_child(footer_panel)

	var fvb := VBoxContainer.new()
	fvb.add_theme_constant_override("separation", 2)
	footer_panel.add_child(fvb)

	_desc_title = Label.new()
	_desc_title.text = "Pick a node (double-click or Enter)"
	_desc_title.add_theme_font_size_override("font_size", 12)
	_desc_title.add_theme_color_override("font_color", Color(1.0, 0.88, 0.45))
	fvb.add_child(_desc_title)

	_desc_body = Label.new()
	_desc_body.text = "Smart Blocks (★) build whole systems like Cameras or NavMesh AI in one box."
	_desc_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_desc_body.add_theme_font_size_override("font_size", 11)
	_desc_body.modulate = Color(0.82, 0.88, 0.95)
	fvb.add_child(_desc_body)

func _clamp_to_screen(pt: Vector2i) -> Vector2i:
	var scr := DisplayServer.window_get_current_screen()
	var rect := DisplayServer.screen_get_usable_rect(scr)
	if rect.size.x > 0 and rect.size.y > 0:
		var cx := clampi(pt.x, rect.position.x + 12, rect.end.x - size.x - 12)
		var cy := clampi(pt.y, rect.position.y + 12, rect.end.y - size.y - 12)
		return Vector2i(cx, cy)
	return pt

func open_at(screen_pos: Vector2i, base_class: String, include_pro: bool = false) -> void:
	_base_class = base_class
	_include_pro = include_pro
	_filter_type = ""
	_pro_check.set_pressed_no_signal(include_pro)
	_banner_lbl.visible = false
	_search.text = ""
	_rebuild_tree("")
	position = _clamp_to_screen(screen_pos)
	popup()
	_search.grab_focus()

func open_filtered(screen_pos: Vector2i, base_class: String, dragged_type: String, need_input: bool, include_pro: bool = false) -> void:
	_base_class = base_class
	_include_pro = include_pro
	_filter_type = dragged_type
	_filter_need_input = need_input
	_pro_check.set_pressed_no_signal(include_pro)
	var dir_txt := "Connect output (%s) into..." if need_input else "Feed input (%s) from..."
	_banner_lbl.text = "⚡ Smart Connect — " + (dir_txt % T.friendly_type(dragged_type))
	_banner_lbl.visible = true
	_search.text = ""
	_rebuild_tree("")
	position = _clamp_to_screen(screen_pos)
	popup()
	_search.grab_focus()

func _category_rank(cat: String) -> int:
	var idx := Registry.CATEGORY_ORDER.find(cat)
	if idx >= 0:
		return idx
	if cat.begins_with("Engine API"):
		return 999
	return 500

func _rebuild_tree(filter_text: String) -> void:
	_tree.clear()
	var root := _tree.create_item()
	var q := filter_text.strip_edges().to_lower()
	var all_defs := Registry.get_all_defs(_base_class, _include_pro)

	var grouped: Dictionary = {}
	for id in all_defs:
		var def: Dictionary = all_defs[id]
		if not _filter_type.is_empty():
			if Registry.find_compatible_port(def, _filter_type, _filter_need_input).is_empty():
				continue
		var title := str(def.get("title", id))
		var cat := str(def.get("category", "Misc"))
		var desc := str(def.get("desc", ""))
		var kw := str(def.get("keywords", ""))
		if not q.is_empty():
			var hay := ("%s %s %s %s %s" % [title, cat, id, desc, kw]).to_lower()
			var matched := true
			for tok in q.split(" ", false):
				if not hay.contains(tok):
					matched = false
					break
			if not matched:
				continue
		if not grouped.has(cat):
			grouped[cat] = []
		grouped[cat].append(def)

	var cats := grouped.keys()
	cats.sort_custom(func(a, b):
		var ra := _category_rank(str(a))
		var rb := _category_rank(str(b))
		if ra != rb:
			return ra < rb
		return str(a) < str(b)
	)

	for cat in cats:
		var cat_item := _tree.create_item(root)
		cat_item.set_text(0, str(cat))
		cat_item.set_selectable(0, false)
		cat_item.set_custom_color(0, Color(0.55, 0.85, 1.0))
		cat_item.collapsed = q.is_empty() and str(cat).begins_with("Engine API")
		var items: Array = grouped[cat]
		items.sort_custom(func(a, b):
			var sa := 0 if str(a.get("badge", "")) == "SMART BLOCK" else 1
			var sb := 0 if str(b.get("badge", "")) == "SMART BLOCK" else 1
			if sa != sb:
				return sa < sb
			return str(a.title) < str(b.title)
		)
		for def in items:
			var it := _tree.create_item(cat_item)
			var label_txt := ("★ " + str(def.title)) if str(def.get("badge", "")) == "SMART BLOCK" else str(def.title)
			it.set_text(0, label_txt)
			it.set_metadata(0, str(def.id))
			it.set_tooltip_text(0, str(def.get("desc", def.id)))
			if str(def.get("badge", "")) == "SMART BLOCK":
				it.set_custom_color(0, Color(1.0, 0.92, 0.52))

func _on_item_selected() -> void:
	var sel := _tree.get_selected()
	if not sel:
		return
	var meta = sel.get_metadata(0)
	if meta is String and not meta.is_empty():
		var def := Registry.get_def(meta, _base_class)
		_desc_title.text = str(def.get("title", meta))
		var desc := str(def.get("desc", ""))
		_desc_body.text = desc if not desc.is_empty() else meta

func _on_item_activated() -> void:
	var sel := _tree.get_selected()
	if not sel:
		return
	var meta = sel.get_metadata(0)
	if meta is String and not meta.is_empty():
		hide()
		node_chosen.emit(meta)

func _on_search_submit(_text: String) -> void:
	var root := _tree.get_root()
	if not root:
		return
	var cat := root.get_first_child()
	while cat:
		var ch := cat.get_first_child()
		if ch:
			var meta = ch.get_metadata(0)
			if meta is String and not meta.is_empty():
				hide()
				node_chosen.emit(meta)
				return
		cat = cat.get_next()

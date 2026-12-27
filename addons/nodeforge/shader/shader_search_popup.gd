@tool
extends PopupPanel
## Searchable, Context-Aware Node Picker for NodeForge Shader Studio.

const ST = preload("res://addons/nodeforge/shader/shader_types.gd")
const Registry = preload("res://addons/nodeforge/shader/shader_registry.gd")

signal node_chosen(node_type: String)

var _banner_lbl: Label
var _search: LineEdit
var _tree: Tree
var _desc_title: Label
var _desc_body: Label

var _include_pro: bool = false
var _filter_type: String = ""
var _filter_need_input: bool = true

func _init() -> void:
	size = Vector2i(400, 490)
	var m := MarginContainer.new()
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	m.add_theme_constant_override("margin_left", 8)
	m.add_theme_constant_override("margin_right", 8)
	m.add_theme_constant_override("margin_top", 8)
	m.add_theme_constant_override("margin_bottom", 8)
	add_child(m)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	m.add_child(vb)

	_banner_lbl = Label.new()
	_banner_lbl.visible = false
	_banner_lbl.add_theme_font_size_override("font_size", 12)
	_banner_lbl.add_theme_color_override("font_color", Color(0.45, 0.92, 1.0))
	vb.add_child(_banner_lbl)

	_search = LineEdit.new()
	_search.placeholder_text = "Search shader nodes (fresnel, hologram, noise, water, dissolve)..."
	_search.clear_button_enabled = true
	_search.text_changed.connect(_rebuild_tree)
	_search.text_submitted.connect(_on_search_submit)
	vb.add_child(_search)

	_tree = Tree.new()
	_tree.hide_root = true
	_tree.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_tree.item_selected.connect(_on_item_selected)
	_tree.item_activated.connect(_on_item_activated)
	vb.add_child(_tree)

	var fp := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.09, 0.11, 0.15, 0.96)
	sb.border_color = Color(0.32, 0.28, 0.56, 0.9)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(5)
	sb.set_content_margin_all(8)
	fp.add_theme_stylebox_override("panel", sb)
	vb.add_child(fp)

	var fvb := VBoxContainer.new()
	fp.add_child(fvb)
	_desc_title = Label.new()
	_desc_title.text = "Pick a Shader Node"
	_desc_title.add_theme_font_size_override("font_size", 12)
	_desc_title.add_theme_color_override("font_color", Color(1.0, 0.88, 0.45))
	fvb.add_child(_desc_title)

	_desc_body = Label.new()
	_desc_body.text = "Smart FX (★) build full effects like Holograms, Shields & Water in 1 node!"
	_desc_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_desc_body.add_theme_font_size_override("font_size", 11)
	_desc_body.modulate = Color(0.84, 0.88, 0.95)
	fvb.add_child(_desc_body)

func _clamp_to_screen(pt: Vector2i) -> Vector2i:
	var scr := DisplayServer.window_get_current_screen()
	var rect := DisplayServer.screen_get_usable_rect(scr)
	if rect.size.x > 0 and rect.size.y > 0:
		var cx := clampi(pt.x, rect.position.x + 12, rect.end.x - size.x - 12)
		var cy := clampi(pt.y, rect.position.y + 12, rect.end.y - size.y - 12)
		return Vector2i(cx, cy)
	return pt

func open_at(screen_pos: Vector2i, include_pro: bool = false) -> void:
	_include_pro = include_pro
	_filter_type = ""
	_banner_lbl.visible = false
	_search.text = ""
	_rebuild_tree("")
	position = _clamp_to_screen(screen_pos)
	popup()
	_search.grab_focus()

func open_filtered(screen_pos: Vector2i, dragged_type: String, need_input: bool, include_pro: bool = false) -> void:
	_include_pro = include_pro
	_filter_type = dragged_type
	_filter_need_input = need_input
	var dir_txt := "Connect (%s) into..." if need_input else "Feed (%s) from..."
	_banner_lbl.text = "⚡ Smart Connect — " + (dir_txt % ST.friendly(dragged_type))
	_banner_lbl.visible = true
	_search.text = ""
	_rebuild_tree("")
	position = _clamp_to_screen(screen_pos)
	popup()
	_search.grab_focus()

func _rebuild_tree(filter_text: String) -> void:
	_tree.clear()
	var root := _tree.create_item()
	var q := filter_text.strip_edges().to_lower()
	var defs := Registry.get_all_defs(_include_pro)
	var grouped: Dictionary = {}

	for id in defs:
		if id == "out/spatial":
			continue
		var def: Dictionary = defs[id]
		if not _filter_type.is_empty():
			if Registry.find_compatible_port(def, _filter_type, _filter_need_input).is_empty():
				continue
		if not q.is_empty():
			var hay := ("%s %s %s %s %s" % [def.title, def.category, id, def.desc, def.keywords]).to_lower()
			var ok := true
			for tok in q.split(" ", false):
				if not hay.contains(tok):
					ok = false
					break
			if not ok:
				continue
		var cat := str(def.category)
		if not grouped.has(cat):
			grouped[cat] = []
		grouped[cat].append(def)

	var cats := grouped.keys()
	cats.sort_custom(func(a, b):
		var ra := Registry.CATEGORY_ORDER.find(str(a))
		var rb := Registry.CATEGORY_ORDER.find(str(b))
		if ra < 0: ra = 500
		if rb < 0: rb = 500
		return ra < rb if ra != rb else str(a) < str(b)
	)

	for cat in cats:
		var ci := _tree.create_item(root)
		ci.set_text(0, str(cat))
		ci.set_selectable(0, false)
		ci.set_custom_color(0, Color(0.60, 0.86, 1.0))
		var items: Array = grouped[cat]
		items.sort_custom(func(a, b): return str(a.title) < str(b.title))
		for def in items:
			var it := _tree.create_item(ci)
			var is_fx := str(def.get("badge", "")) == "SMART FX"
			it.set_text(0, ("★ " + str(def.title)) if is_fx else str(def.title))
			it.set_metadata(0, str(def.id))
			it.set_tooltip_text(0, str(def.get("desc", "")))
			if is_fx:
				it.set_custom_color(0, Color(1.0, 0.92, 0.52))

func _on_item_selected() -> void:
	var sel := _tree.get_selected()
	if not sel: return
	var meta = sel.get_metadata(0)
	if meta is String and not meta.is_empty():
		var def := Registry.get_def(meta)
		_desc_title.text = str(def.get("title", meta))
		_desc_body.text = str(def.get("desc", ""))

func _on_item_activated() -> void:
	var sel := _tree.get_selected()
	if not sel: return
	var meta = sel.get_metadata(0)
	if meta is String and not meta.is_empty():
		hide()
		node_chosen.emit(meta)

func _on_search_submit(_text: String) -> void:
	var root := _tree.get_root()
	if not root: return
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

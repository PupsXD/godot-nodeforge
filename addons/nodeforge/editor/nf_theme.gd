@tool
extends RefCounted
## Unified NodeForge Studio v7.0 Dark Slate Design System.
## Gives Logic Graphs, Shader Studio, and Particle VFX a cohesive, calm,
## uncluttered AAA-tool look (Linear / Blender 4.2 / Unreal 5 inspired).

const BG_APP := Color(0.055, 0.068, 0.095, 1.0)
const BG_HEADER := Color(0.070, 0.084, 0.118, 1.0)
const BG_SURFACE := Color(0.088, 0.104, 0.142, 1.0)
const BG_CARD := Color(0.118, 0.140, 0.192, 1.0)
const BG_INPUT := Color(0.066, 0.080, 0.112, 1.0)
const BG_CANVAS := Color(0.052, 0.064, 0.090, 1.0)
const BG_BTN := Color(0.132, 0.158, 0.218, 1.0)
const BG_BTN_HOVER := Color(0.175, 0.210, 0.288, 1.0)
const BG_BTN_PRESS := Color(0.210, 0.265, 0.375, 1.0)

const BORDER := Color(0.185, 0.228, 0.315, 0.90)
const BORDER_SUBTLE := Color(0.145, 0.180, 0.252, 0.78)
const BORDER_FOCUS := Color(0.26, 0.68, 0.98, 0.92)

const ACCENT_CYAN := Color(0.32, 0.84, 1.0, 1.0)
const ACCENT_GREEN := Color(0.18, 0.82, 0.58, 1.0)
const ACCENT_PRIMARY_BG := Color(0.095, 0.42, 0.33, 1.0)
const ACCENT_PRIMARY_HOVER := Color(0.12, 0.52, 0.41, 1.0)
const ACCENT_PRIMARY_BORDER := Color(0.22, 0.78, 0.60, 0.90)

const TEXT_PRIMARY := Color(0.90, 0.93, 0.98, 1.0)
const TEXT_MUTED := Color(0.56, 0.64, 0.77, 1.0)
const TEXT_SUBTLE := Color(0.42, 0.49, 0.62, 1.0)

static func flat(bg: Color, border: Color = Color(0, 0, 0, 0), radius: int = 6, pad_h: int = 10, pad_v: int = 5, border_w: int = 1) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	if border.a > 0.001 and border_w > 0:
		sb.border_color = border
		sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = pad_h
	sb.content_margin_right = pad_h
	sb.content_margin_top = pad_v
	sb.content_margin_bottom = pad_v
	return sb

static func build_studio_theme() -> Theme:
	var th := Theme.new()
	th.default_font_size = 12

	# Buttons (calm rounded slate)
	var btn_norm := flat(BG_BTN, BORDER_SUBTLE, 6, 10, 5, 1)
	var btn_hov := flat(BG_BTN_HOVER, BORDER, 6, 10, 5, 1)
	var btn_prs := flat(BG_BTN_PRESS, ACCENT_CYAN, 6, 10, 5, 1)
	var btn_dis := flat(Color(0.095, 0.112, 0.152, 0.72), Color(0.14, 0.17, 0.23, 0.45), 6, 10, 5, 1)
	var btn_foc := StyleBoxEmpty.new()

	for cls in ["Button", "OptionButton", "MenuButton"]:
		th.set_stylebox("normal", cls, btn_norm)
		th.set_stylebox("hover", cls, btn_hov)
		th.set_stylebox("pressed", cls, btn_prs)
		th.set_stylebox("disabled", cls, btn_dis)
		th.set_stylebox("focus", cls, btn_foc)
		th.set_color("font_color", cls, TEXT_PRIMARY)
		th.set_color("font_hover_color", cls, Color.WHITE)
		th.set_color("font_pressed_color", cls, Color.WHITE)
		th.set_color("font_disabled_color", cls, TEXT_SUBTLE)

	# CheckBox (clean flat toggle without heavy button borders!)
	var cb_empty := flat(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 4, 4, 2, 0)
	var cb_hov := flat(Color(0.14, 0.175, 0.245, 0.55), Color(0, 0, 0, 0), 4, 4, 2, 0)
	th.set_stylebox("normal", "CheckBox", cb_empty)
	th.set_stylebox("pressed", "CheckBox", cb_empty)
	th.set_stylebox("hover", "CheckBox", cb_hov)
	th.set_stylebox("hover_pressed", "CheckBox", cb_hov)
	th.set_stylebox("focus", "CheckBox", StyleBoxEmpty.new())
	th.set_color("font_color", "CheckBox", TEXT_MUTED)
	th.set_color("font_pressed_color", "CheckBox", TEXT_PRIMARY)
	th.set_color("font_hover_color", "CheckBox", Color.WHITE)
	th.set_color("font_hover_pressed_color", "CheckBox", Color.WHITE)

	# LineEdit & SpinBox inputs
	var le_norm := flat(BG_INPUT, BORDER_SUBTLE, 5, 8, 4, 1)
	var le_foc := flat(BG_INPUT.lightened(0.04), BORDER_FOCUS, 5, 8, 4, 1)
	th.set_stylebox("normal", "LineEdit", le_norm)
	th.set_stylebox("focus", "LineEdit", le_foc)
	th.set_stylebox("read_only", "LineEdit", le_norm)
	th.set_color("font_color", "LineEdit", TEXT_PRIMARY)
	th.set_color("font_placeholder_color", "LineEdit", TEXT_SUBTLE)
	th.set_color("caret_color", "LineEdit", ACCENT_CYAN)

	# ItemList
	var il_bg := flat(BG_INPUT, BORDER_SUBTLE, 6, 6, 6, 1)
	var il_sel := flat(Color(0.145, 0.255, 0.415, 0.92), Color(0.28, 0.62, 0.94, 0.75), 5, 8, 4, 1)
	var il_hov := flat(Color(0.135, 0.170, 0.240, 0.85), Color(0, 0, 0, 0), 5, 8, 4, 0)
	th.set_stylebox("panel", "ItemList", il_bg)
	th.set_stylebox("focus", "ItemList", StyleBoxEmpty.new())
	th.set_stylebox("selected", "ItemList", il_sel)
	th.set_stylebox("selected_focus", "ItemList", il_sel)
	th.set_stylebox("hovered", "ItemList", il_hov)
	th.set_color("font_color", "ItemList", TEXT_PRIMARY)
	th.set_color("font_selected_color", "ItemList", Color.WHITE)
	th.set_constant("v_separation", "ItemList", 4)

	# CodeEdit & TextEdit
	var ce_bg := flat(Color(0.058, 0.070, 0.100, 1.0), BORDER_SUBTLE, 6, 8, 6, 1)
	th.set_stylebox("normal", "CodeEdit", ce_bg)
	th.set_stylebox("focus", "CodeEdit", ce_bg)
	th.set_stylebox("read_only", "CodeEdit", ce_bg)
	th.set_color("font_color", "CodeEdit", Color(0.84, 0.90, 0.98))
	th.set_color("line_number_color", "CodeEdit", TEXT_SUBTLE)
	th.set_color("background_color", "CodeEdit", Color(0.058, 0.070, 0.100, 1.0))

	# TabContainer
	var tc_panel := flat(BG_SURFACE, BORDER_SUBTLE, 6, 6, 6, 1)
	var tab_sel := flat(BG_CARD, ACCENT_CYAN, 5, 12, 5, 1)
	tab_sel.border_width_left = 0; tab_sel.border_width_right = 0; tab_sel.border_width_top = 0; tab_sel.border_width_bottom = 2
	var tab_uns := flat(Color(0.075, 0.090, 0.125, 0.8), Color(0, 0, 0, 0), 5, 12, 5, 0)
	th.set_stylebox("panel", "TabContainer", tc_panel)
	th.set_stylebox("tab_selected", "TabContainer", tab_sel)
	th.set_stylebox("tab_unselected", "TabContainer", tab_uns)
	th.set_stylebox("tab_hovered", "TabContainer", flat(BG_BTN, Color(0, 0, 0, 0), 5, 12, 5, 0))
	th.set_color("font_selected_color", "TabContainer", Color.WHITE)
	th.set_color("font_unselected_color", "TabContainer", TEXT_MUTED)

	# TabBar (Multi-Document IDE tabs for Logic & Shader graphs)
	var tb_sel := flat(BG_CANVAS, ACCENT_CYAN, 5, 12, 5, 1)
	tb_sel.border_width_left = 1; tb_sel.border_width_right = 1; tb_sel.border_width_bottom = 0; tb_sel.border_width_top = 2
	tb_sel.corner_radius_bottom_left = 0; tb_sel.corner_radius_bottom_right = 0
	var tb_uns := flat(Color(0.075, 0.090, 0.125, 0.65), Color(0, 0, 0, 0), 5, 12, 5, 0)
	tb_uns.corner_radius_bottom_left = 0; tb_uns.corner_radius_bottom_right = 0
	var tb_hov := flat(Color(0.115, 0.140, 0.195, 0.85), Color(0, 0, 0, 0), 5, 12, 5, 0)
	tb_hov.corner_radius_bottom_left = 0; tb_hov.corner_radius_bottom_right = 0
	th.set_stylebox("tab_selected", "TabBar", tb_sel)
	th.set_stylebox("tab_unselected", "TabBar", tb_uns)
	th.set_stylebox("tab_hovered", "TabBar", tb_hov)
	th.set_stylebox("tab_focus", "TabBar", StyleBoxEmpty.new())
	th.set_stylebox("button_highlight", "TabBar", flat(Color(0.45, 0.14, 0.18, 0.85), Color(0, 0, 0, 0), 4, 3, 2, 0))
	th.set_stylebox("button_pressed", "TabBar", flat(Color(0.60, 0.16, 0.22, 0.95), Color(0, 0, 0, 0), 4, 3, 2, 0))
	th.set_color("font_selected_color", "TabBar", Color.WHITE)
	th.set_color("font_unselected_color", "TabBar", TEXT_MUTED)
	th.set_color("font_hovered_color", "TabBar", TEXT_PRIMARY)
	th.set_constant("h_separation", "TabBar", 6)

	# PopupMenu
	var pm_bg := flat(Color(0.095, 0.115, 0.160, 0.98), BORDER, 7, 6, 6, 1)
	pm_bg.shadow_size = 10
	pm_bg.shadow_color = Color(0, 0, 0, 0.45)
	th.set_stylebox("panel", "PopupMenu", pm_bg)
	th.set_stylebox("hover", "PopupMenu", flat(Color(0.17, 0.28, 0.45, 0.92), Color(0, 0, 0, 0), 4, 8, 4, 0))
	th.set_color("font_color", "PopupMenu", TEXT_PRIMARY)
	th.set_color("font_hover_color", "PopupMenu", Color.WHITE)

	# Labels & Separators
	th.set_color("font_color", "Label", TEXT_PRIMARY)
	var hsep := StyleBoxLine.new()
	hsep.color = BORDER_SUBTLE
	hsep.thickness = 1
	th.set_stylebox("separator", "HSeparator", hsep)
	var vsep := StyleBoxLine.new()
	vsep.color = BORDER_SUBTLE
	vsep.thickness = 1
	vsep.vertical = true
	th.set_stylebox("separator", "VSeparator", vsep)

	# Splitters
	th.set_constant("separation", "HSplitContainer", 6)
	th.set_constant("separation", "VSplitContainer", 6)

	# GraphEdit canvas polish
	var ge_bg := StyleBoxFlat.new()
	ge_bg.bg_color = BG_CANVAS
	th.set_stylebox("panel", "GraphEdit", ge_bg)
	th.set_color("grid_minor", "GraphEdit", Color(1.0, 1.0, 1.0, 0.032))
	th.set_color("grid_major", "GraphEdit", Color(1.0, 1.0, 1.0, 0.072))
	th.set_color("selection_fill", "GraphEdit", Color(0.24, 0.62, 1.0, 0.16))
	th.set_color("selection_stroke", "GraphEdit", Color(0.35, 0.78, 1.0, 0.85))
	th.set_color("activity", "GraphEdit", Color(0.28, 1.0, 0.62, 1.0))

	return th

static func style_primary_button(btn: BaseButton) -> void:
	btn.add_theme_stylebox_override("normal", flat(ACCENT_PRIMARY_BG, ACCENT_PRIMARY_BORDER, 6, 12, 5, 1))
	btn.add_theme_stylebox_override("hover", flat(ACCENT_PRIMARY_HOVER, ACCENT_GREEN, 6, 12, 5, 1))
	btn.add_theme_stylebox_override("pressed", flat(ACCENT_PRIMARY_BG.darkened(0.15), ACCENT_GREEN, 6, 12, 5, 1))
	btn.add_theme_color_override("font_color", Color(0.95, 1.0, 0.98))
	btn.add_theme_color_override("font_hover_color", Color.WHITE)

static func style_ghost_button(btn: BaseButton, pad_h: int = 8, pad_v: int = 4) -> void:
	btn.add_theme_stylebox_override("normal", flat(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 5, pad_h, pad_v, 0))
	btn.add_theme_stylebox_override("hover", flat(BG_BTN, BORDER_SUBTLE, 5, pad_h, pad_v, 1))
	btn.add_theme_stylebox_override("pressed", flat(BG_BTN_PRESS, BORDER, 5, pad_h, pad_v, 1))
	btn.add_theme_stylebox_override("disabled", flat(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 5, pad_h, pad_v, 0))
	btn.add_theme_color_override("font_color", Color(0.76, 0.83, 0.94))
	btn.add_theme_color_override("font_hover_color", Color.WHITE)

static func style_pill_toggle(btn: BaseButton, active_bg: Color, active_border: Color) -> void:
	btn.add_theme_stylebox_override("normal", flat(Color(0.105, 0.125, 0.172, 0.88), BORDER_SUBTLE, 6, 9, 5, 1))
	btn.add_theme_stylebox_override("hover", flat(BG_BTN_HOVER, BORDER, 6, 9, 5, 1))
	btn.add_theme_stylebox_override("pressed", flat(active_bg, active_border, 6, 9, 5, 1))
	btn.add_theme_color_override("font_color", Color(0.76, 0.83, 0.94))
	btn.add_theme_color_override("font_pressed_color", Color.WHITE)

static func style_segmented_tab(btn: BaseButton) -> void:
	btn.add_theme_stylebox_override("normal", flat(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 5, 12, 5, 0))
	btn.add_theme_stylebox_override("hover", flat(Color(0.14, 0.175, 0.245, 0.8), Color(0, 0, 0, 0), 5, 12, 5, 0))
	var act := flat(Color(0.145, 0.215, 0.340, 1.0), Color(0.32, 0.78, 1.0, 0.75), 5, 12, 5, 1)
	btn.add_theme_stylebox_override("pressed", act)
	btn.add_theme_color_override("font_color", TEXT_MUTED)
	btn.add_theme_color_override("font_hover_color", TEXT_PRIMARY)
	btn.add_theme_color_override("font_pressed_color", Color.WHITE)

static func style_mini_button(btn: BaseButton, danger: bool = false) -> void:
	btn.add_theme_font_size_override("font_size", 11)
	var hov_bg := Color(0.45, 0.14, 0.18, 0.92) if danger else BG_BTN_HOVER
	var hov_bd := Color(0.95, 0.36, 0.38, 0.8) if danger else BORDER
	btn.add_theme_stylebox_override("normal", flat(Color(0.15, 0.18, 0.25, 0.78), Color(0, 0, 0, 0), 4, 6, 2, 0))
	btn.add_theme_stylebox_override("hover", flat(hov_bg, hov_bd, 4, 6, 2, 1))
	btn.add_theme_stylebox_override("pressed", flat(hov_bg.lightened(0.1), hov_bd, 4, 6, 2, 1))
	btn.add_theme_color_override("font_color", Color(0.76, 0.83, 0.94))
	btn.add_theme_color_override("font_hover_color", Color.WHITE)

static func make_toolbar_panel() -> PanelContainer:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = BG_SURFACE
	sb.border_color = BORDER_SUBTLE
	sb.border_width_bottom = 1
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	p.add_theme_stylebox_override("panel", sb)
	return p

static func make_sidebar_panel(min_w: float = 264.0) -> PanelContainer:
	var p := PanelContainer.new()
	p.custom_minimum_size = Vector2(min_w, 0)
	var sb := StyleBoxFlat.new()
	sb.bg_color = BG_SURFACE
	sb.border_color = BORDER_SUBTLE
	sb.border_width_right = 1
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	p.add_theme_stylebox_override("panel", sb)
	return p

static func make_card_panel(pad_h: int = 8, pad_v: int = 7) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", flat(BG_CARD, BORDER_SUBTLE, 6, pad_h, pad_v, 1))
	return p

static func make_section_header(title: String, accent: Color = TEXT_MUTED) -> Label:
	var lbl := Label.new()
	lbl.text = title.to_upper()
	lbl.add_theme_font_size_override("font_size", 10)
	lbl.add_theme_color_override("font_color", accent)
	return lbl

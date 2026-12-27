@tool
extends RefCounted
## 1-Click Starter Templates for NodeForge Shader Studio (*.nfs.json -> native .gdshader).

const ST = preload("res://addons/nodeforge/shader/shader_types.gd")
const ShaderModel = preload("res://addons/nodeforge/shader/shader_model.gd")

static func list_templates() -> Array:
	return [
		{
			"id": "forcefield_shield",
			"title": "★ Sci-Fi Forcefield / Energy Shield",
			"default_name": "cyber_shield_fx",
			"desc": "Transparent glowing Voronoi energy cells + bright Fresnel silhouette rim. Looks incredible on domes, barriers, and portals!",
		},
		{
			"id": "energy_crystal_fx",
			"title": "★ Pulsing Energy Crystal (HDR Glow)",
			"default_name": "energy_crystal_fx",
			"desc": "Breathing gold-to-cyan HDR plasma glow + crisp Fresnel edge highlight — ideal for collectibles, power cores & magic gems.",
		},
		{
			"id": "cyber_grid_floor",
			"title": "★ Triplanar Cyber Neon Grid",
			"default_name": "cyber_floor_fx",
			"desc": "World-space neon grid over glossy obsidian tiles — zero UV stretching on any floor or wall size!",
		},
		{
			"id": "hologram",
			"title": "★ Sci-Fi Hologram Projection",
			"default_name": "hologram_fx",
			"desc": "Scrolling scanlines, Fresnel edge glow, and subtle glitch flicker in just 2 connected blocks.",
		},
		{
			"id": "dissolve_burn",
			"title": "★ Dissolve Burn Effect (Fire Edge)",
			"default_name": "dissolve_burn_fx",
			"desc": "Animate the 'dissolve_amount' Inspector slider from 0 -> 1 to burn any 3D mesh away with a molten glowing edge!",
		},
		{
			"id": "stylized_water",
			"title": "★ Stylized Water (3D Waves + Foam)",
			"default_name": "stylized_water_fx",
			"desc": "Live 3D vertex waves + Voronoi caustic shimmer + bright surface foam in 2 blocks.",
		},
		{
			"id": "portal_vortex",
			"title": "★ Swirling Portal Vortex (Dimensional Rift)",
			"default_name": "portal_vortex_fx",
			"desc": "Spinning polar FBM spiral arms + glowing singularity core + transparent circular cutout!",
		},
		{
			"id": "hex_forcefield",
			"title": "★ Honeycomb Hex Energy Shield",
			"default_name": "hex_shield_fx",
			"desc": "Crisp hexagonal honeycomb lattice + pulsing hex cells + Fresnel silhouette rim!",
		},
		{
			"id": "iridescent_armor",
			"title": "★ Iridescent Cyber Armor / Holo Foil",
			"default_name": "iridescent_armor_fx",
			"desc": "Thin-film rainbow metallic sheen shifting dynamically with view angle — cyber suits & cars!",
		},
		{
			"id": "stylized_fire",
			"title": "★ Stylized Fire / Plasma Flame",
			"default_name": "stylized_fire_fx",
			"desc": "Rising turbulent procedural flames with hot core and alpha flame cutout.",
		},
		{
			"id": "moss_snow_top",
			"title": "★ World-Space Snow / Moss Top Shader",
			"default_name": "snow_top_fx",
			"desc": "Automatically coats upward-facing 3D surfaces with bright snow/moss using World Normal!",
		},
		{
			"id": "molten_magma",
			"title": "★ Molten Magma / Cracked Lava (3D Bump!)",
			"default_name": "molten_magma_fx",
			"desc": "Volcanic obsidian crust with real procedural 3D Bump Relief and glowing flowing magma fissures!",
		},
		{
			"id": "wind_foliage",
			"title": "★ Stylized Wind-Sway Foliage / Banner",
			"default_name": "wind_foliage_fx",
			"desc": "Smooth 3-stop stylized height gradient + live GPU vertex wind sway anchored at the base.",
		},
		{
			"id": "cyber_glitch_screen",
			"title": "★ Cyber Glitch Terminal / Hit Flash",
			"default_name": "cyber_glitch_fx",
			"desc": "Horizontal scan-tear glitch bursts + moving CRT scanlines for sci-fi screens & damage states!",
		},
		{
			"id": "blank",
			"title": "Blank 3D Material",
			"default_name": "custom_material",
			"desc": "Clean material with a Color Constant wired into Material Output.",
		},
	]

static func create_from_template(template_id: String, name_str: String) -> RefCounted:
	var snake := ST.sanitize_ident(name_str, "custom_shader")
	var m = load("res://addons/nodeforge/shader/shader_model.gd").new()
	m.shader_name = name_str
	m.source_path = "res://shaders/%s.nfs.json" % snake
	m.output_path = "res://shaders/%s.gdshader" % snake

	match template_id:
		"forcefield_shield":
			m.render_mode = "transparent"
			m.cull_mode = "disabled"
			m.add_uniform("shield_color", ST.COLOR, [0.16, 0.90, 1.0, 1.0])
			var n_col: Dictionary = m.add_node("in/uniform", Vector2(50, 115), {"uniform_name": "shield_color"})
			var n_vor: Dictionary = m.add_node("pat/voronoi", Vector2(50, 325), {}, {"scale": 6.5, "speed": 1.0})
			var n_fres: Dictionary = m.add_node("fx/fresnel_rim", Vector2(375, 110), {}, {"power": 2.3, "intensity": 2.5})
			var n_mul: Dictionary = m.add_node("math/mul", Vector2(375, 375), {}, {"b": 2.2})
			var n_vcol: Dictionary = m.add_node("math/mul", Vector2(690, 260))
			var n_alp_add: Dictionary = m.add_node("math/add", Vector2(690, 445))
			var n_add: Dictionary = m.add_node("math/add", Vector2(970, 130))
			var n_out: Dictionary = m.add_node("out/spatial", Vector2(1245, 165), {}, {"roughness": 0.12, "metallic": 0.1})

			m.add_connection(int(n_col.id), "value", int(n_fres.id), "color")
			m.add_connection(int(n_vor.id), "edges", int(n_mul.id), "a")
			m.add_connection(int(n_col.id), "value", int(n_vcol.id), "a")
			m.add_connection(int(n_mul.id), "out", int(n_vcol.id), "b")
			m.add_connection(int(n_fres.id), "glow", int(n_add.id), "a")
			m.add_connection(int(n_vcol.id), "out", int(n_add.id), "b")
			m.add_connection(int(n_fres.id), "mask", int(n_alp_add.id), "a")
			m.add_connection(int(n_vor.id), "edges", int(n_alp_add.id), "b")

			m.add_connection(int(n_col.id), "value", int(n_out.id), "albedo")
			m.add_connection(int(n_add.id), "out", int(n_out.id), "emission")
			m.add_connection(int(n_alp_add.id), "out", int(n_out.id), "alpha")
			m.add_group("Forcefield Rim + Voronoi Energy Cells", Vector2(25, 68), Vector2(1185, 550), Color(0.14, 0.42, 0.62, 0.40))

		"energy_crystal_fx":
			m.render_mode = "opaque"
			m.cull_mode = "back"
			m.add_uniform("core_color_a", ST.COLOR, [1.0, 0.72, 0.12, 1.0])
			m.add_uniform("core_color_b", ST.COLOR, [0.18, 0.92, 1.0, 1.0])
			var n_ca: Dictionary = m.add_node("in/uniform", Vector2(50, 115), {"uniform_name": "core_color_a"})
			var n_cb: Dictionary = m.add_node("in/uniform", Vector2(50, 265), {"uniform_name": "core_color_b"})
			var n_pls: Dictionary = m.add_node("fx/pulse_glow", Vector2(325, 110), {}, {"speed": 2.6, "intensity": 1.35})
			var n_frs: Dictionary = m.add_node("fx/fresnel_rim", Vector2(325, 360), {}, {"power": 2.6, "intensity": 1.25})
			var n_add: Dictionary = m.add_node("math/add", Vector2(665, 210))
			var n_out: Dictionary = m.add_node("out/spatial", Vector2(925, 150), {}, {"roughness": 0.14, "metallic": 0.55})

			m.add_connection(int(n_ca.id), "value", int(n_pls.id), "color_a")
			m.add_connection(int(n_cb.id), "value", int(n_pls.id), "color_b")
			m.add_connection(int(n_cb.id), "value", int(n_frs.id), "color")
			m.add_connection(int(n_pls.id), "glow", int(n_add.id), "a")
			m.add_connection(int(n_frs.id), "glow", int(n_add.id), "b")
			m.add_connection(int(n_ca.id), "value", int(n_out.id), "albedo")
			m.add_connection(int(n_add.id), "out", int(n_out.id), "emission")
			m.add_group("Pulsing HDR Core + Fresnel Crystal Rim", Vector2(25, 68), Vector2(860, 520), Color(0.56, 0.36, 0.16, 0.40))

		"cyber_grid_floor":
			m.render_mode = "opaque"
			m.cull_mode = "back"
			m.add_uniform("grid_color", ST.COLOR, [0.16, 0.88, 1.0, 1.0])
			var n_gc: Dictionary = m.add_node("in/uniform", Vector2(60, 165), {"uniform_name": "grid_color"})
			var n_grd: Dictionary = m.add_node("fx/cyber_grid", Vector2(330, 115), {}, {
				"base_color": [0.045, 0.055, 0.09, 1.0],
				"scale": 0.25,
				"line_width": 0.022,
				"glow": 1.15,
			})
			var n_out: Dictionary = m.add_node("out/spatial", Vector2(710, 125), {}, {"roughness": 0.22, "metallic": 0.58})
			m.add_connection(int(n_gc.id), "value", int(n_grd.id), "line_color")
			m.add_connection(int(n_grd.id), "albedo", int(n_out.id), "albedo")
			m.add_connection(int(n_grd.id), "emission", int(n_out.id), "emission")
			m.add_group("World-Space Triplanar Cyber Grid (UV-Free!)", Vector2(25, 68), Vector2(640, 345), Color(0.16, 0.36, 0.58, 0.40))

		"hologram":
			m.render_mode = "transparent_unshaded"
			m.cull_mode = "disabled"
			m.add_uniform("holo_color", ST.COLOR, [0.18, 0.94, 1.0, 1.0])
			var n_c: Dictionary = m.add_node("in/uniform", Vector2(60, 110), {"uniform_name": "holo_color"})
			var n_h: Dictionary = m.add_node("fx/hologram", Vector2(320, 80), {}, {"lines": 38.0, "speed": 2.4, "flicker": 0.16})
			var n_out: Dictionary = m.add_node("out/spatial", Vector2(690, 90), {}, {"roughness": 0.1, "metallic": 0.0})
			m.add_connection(int(n_c.id), "value", int(n_h.id), "color")
			m.add_connection(int(n_h.id), "glow", int(n_out.id), "albedo")
			m.add_connection(int(n_h.id), "glow", int(n_out.id), "emission")
			m.add_connection(int(n_h.id), "alpha", int(n_out.id), "alpha")
			m.add_group("Hologram Scanlines + Rim + Flicker", Vector2(25, 30), Vector2(610, 310), Color(0.14, 0.48, 0.60, 0.40))

		"dissolve_burn":
			m.render_mode = "transparent"
			m.cull_mode = "disabled"
			m.add_uniform("dissolve_amount", ST.FLOAT, 0.35)
			var n_p: Dictionary = m.add_node("in/uniform", Vector2(60, 110), {"uniform_name": "dissolve_amount"})
			var n_dis: Dictionary = m.add_node("fx/dissolve", Vector2(310, 80), {}, {
				"scale": 7.0,
				"edge_color": [1.0, 0.42, 0.06, 1.0],
				"edge_width": 0.09,
			})
			var n_out: Dictionary = m.add_node("out/spatial", Vector2(690, 90), {}, {
				"albedo": [0.16, 0.18, 0.24, 1.0],
				"roughness": 0.38,
				"metallic": 0.45,
			})
			m.add_connection(int(n_p.id), "value", int(n_dis.id), "progress")
			m.add_connection(int(n_dis.id), "burn_glow", int(n_out.id), "emission")
			m.add_connection(int(n_dis.id), "alpha", int(n_out.id), "alpha")
			m.add_group("Procedural Fire Dissolve (Animate 'dissolve_amount' 0 -> 1)", Vector2(25, 30), Vector2(610, 320), Color(0.62, 0.26, 0.14, 0.40))

		"stylized_water":
			m.render_mode = "transparent"
			m.cull_mode = "back"
			var n_w: Dictionary = m.add_node("fx/stylized_water", Vector2(120, 90), {}, {
				"shallow": [0.14, 0.86, 0.96, 1.0],
				"deep": [0.03, 0.15, 0.38, 1.0],
				"speed": 1.8,
				"height": 0.12,
			})
			var n_out: Dictionary = m.add_node("out/spatial", Vector2(520, 90), {}, {"roughness": 0.08, "metallic": 0.1, "alpha": 0.88})
			m.add_connection(int(n_w.id), "color", int(n_out.id), "albedo")
			m.add_connection(int(n_w.id), "foam", int(n_out.id), "emission")
			m.add_connection(int(n_w.id), "vertex_wave", int(n_out.id), "vertex_offset")
			m.add_group("Animated Stylized Water (Color + Caustic Foam + 3D Waves)", Vector2(80, 68), Vector2(720, 340), Color(0.10, 0.44, 0.68, 0.40))

		"portal_vortex":
			m.render_mode = "transparent_unshaded"
			m.cull_mode = "disabled"
			m.add_uniform("core_color", ST.COLOR, [0.45, 0.96, 1.0, 1.0])
			m.add_uniform("swirl_color", ST.COLOR, [0.68, 0.16, 1.0, 1.0])
			var n_c1: Dictionary = m.add_node("in/uniform", Vector2(55, 115), {"uniform_name": "core_color"})
			var n_c2: Dictionary = m.add_node("in/uniform", Vector2(55, 255), {"uniform_name": "swirl_color"})
			var n_vtx: Dictionary = m.add_node("fx/portal_vortex", Vector2(360, 115), {}, {"swirl": 6.8, "speed": 2.4})
			var n_out: Dictionary = m.add_node("out/spatial", Vector2(740, 125), {}, {"roughness": 0.1, "metallic": 0.0})
			m.add_connection(int(n_c1.id), "value", int(n_vtx.id), "core_color")
			m.add_connection(int(n_c2.id), "value", int(n_vtx.id), "outer_color")
			m.add_connection(int(n_vtx.id), "glow", int(n_out.id), "albedo")
			m.add_connection(int(n_vtx.id), "glow", int(n_out.id), "emission")
			m.add_connection(int(n_vtx.id), "alpha", int(n_out.id), "alpha")
			m.add_group("Swirling Dimensional Portal Vortex", Vector2(25, 68), Vector2(685, 340), Color(0.42, 0.16, 0.68, 0.40))

		"hex_forcefield":
			m.render_mode = "transparent"
			m.cull_mode = "disabled"
			m.add_uniform("hex_color", ST.COLOR, [0.18, 0.95, 0.82, 1.0])
			var n_hc: Dictionary = m.add_node("in/uniform", Vector2(50, 115), {"uniform_name": "hex_color"})
			var n_hex: Dictionary = m.add_node("pat/hex_grid", Vector2(50, 320), {}, {"scale": 8.0, "line_width": 0.085})
			var n_frs: Dictionary = m.add_node("fx/fresnel_rim", Vector2(375, 110), {}, {"power": 2.3, "intensity": 2.4})
			var n_mul: Dictionary = m.add_node("math/mul", Vector2(375, 370), {}, {"b": 2.1})
			var n_hcol: Dictionary = m.add_node("math/mul", Vector2(690, 265))
			var n_alp: Dictionary = m.add_node("math/add", Vector2(690, 445))
			var n_add: Dictionary = m.add_node("math/add", Vector2(970, 130))
			var n_out: Dictionary = m.add_node("out/spatial", Vector2(1245, 165), {}, {"roughness": 0.12, "metallic": 0.15})
			m.add_connection(int(n_hc.id), "value", int(n_frs.id), "color")
			m.add_connection(int(n_hex.id), "edges", int(n_mul.id), "a")
			m.add_connection(int(n_hc.id), "value", int(n_hcol.id), "a")
			m.add_connection(int(n_mul.id), "out", int(n_hcol.id), "b")
			m.add_connection(int(n_frs.id), "glow", int(n_add.id), "a")
			m.add_connection(int(n_hcol.id), "out", int(n_add.id), "b")
			m.add_connection(int(n_frs.id), "mask", int(n_alp.id), "a")
			m.add_connection(int(n_hex.id), "edges", int(n_alp.id), "b")
			m.add_connection(int(n_hc.id), "value", int(n_out.id), "albedo")
			m.add_connection(int(n_add.id), "out", int(n_out.id), "emission")
			m.add_connection(int(n_alp.id), "out", int(n_out.id), "alpha")
			m.add_group("Honeycomb Hex Shield + Fresnel Rim", Vector2(25, 68), Vector2(1185, 550), Color(0.12, 0.50, 0.48, 0.40))

		"iridescent_armor":
			m.render_mode = "opaque"
			m.cull_mode = "back"
			m.add_uniform("armor_tint", ST.COLOR, [0.10, 0.14, 0.28, 1.0])
			var n_at: Dictionary = m.add_node("in/uniform", Vector2(55, 125), {"uniform_name": "armor_tint"})
			var n_ir: Dictionary = m.add_node("fx/iridescent_foil", Vector2(360, 110), {}, {"shift": 0.42, "strength": 1.35, "power": 1.7})
			var n_out: Dictionary = m.add_node("out/spatial", Vector2(740, 125), {}, {"roughness": 0.18, "metallic": 0.82})
			m.add_connection(int(n_at.id), "value", int(n_ir.id), "base_color")
			m.add_connection(int(n_ir.id), "albedo", int(n_out.id), "albedo")
			m.add_connection(int(n_ir.id), "sheen", int(n_out.id), "emission")
			m.add_group("Iridescent Metallic Foil (View-Angle Rainbow)", Vector2(25, 68), Vector2(680, 340), Color(0.46, 0.24, 0.56, 0.40))

		"stylized_fire":
			m.render_mode = "transparent_unshaded"
			m.cull_mode = "disabled"
			var n_f: Dictionary = m.add_node("fx/stylized_fire", Vector2(110, 115), {}, {
				"hot_color": [1.0, 0.94, 0.45, 1.0],
				"mid_color": [1.0, 0.34, 0.04, 1.0],
				"speed": 2.8,
				"scale": 5.5,
			})
			var n_out: Dictionary = m.add_node("out/spatial", Vector2(495, 120), {}, {"roughness": 0.2, "metallic": 0.0})
			m.add_connection(int(n_f.id), "glow", int(n_out.id), "albedo")
			m.add_connection(int(n_f.id), "glow", int(n_out.id), "emission")
			m.add_connection(int(n_f.id), "alpha", int(n_out.id), "alpha")
			m.add_group("Rising Stylized Fire / Plasma Flame", Vector2(70, 68), Vector2(720, 340), Color(0.68, 0.26, 0.12, 0.40))

		"moss_snow_top":
			m.render_mode = "opaque"
			m.cull_mode = "back"
			m.add_uniform("top_color", ST.COLOR, [0.88, 0.96, 1.0, 1.0])
			m.add_uniform("rock_color", ST.COLOR, [0.16, 0.18, 0.24, 1.0])
			var n_tc: Dictionary = m.add_node("in/uniform", Vector2(50, 110), {"uniform_name": "top_color"})
			var n_rc: Dictionary = m.add_node("in/uniform", Vector2(50, 240), {"uniform_name": "rock_color"})
			var n_wn: Dictionary = m.add_node("in/normal_world", Vector2(50, 385), {}, {"sharpness": 5.0, "offset": 0.25})
			var n_mx: Dictionary = m.add_node("col/mix", Vector2(395, 180))
			var n_out: Dictionary = m.add_node("out/spatial", Vector2(730, 165), {}, {"roughness": 0.55, "metallic": 0.1})
			m.add_connection(int(n_rc.id), "value", int(n_mx.id), "a")
			m.add_connection(int(n_tc.id), "value", int(n_mx.id), "b")
			m.add_connection(int(n_wn.id), "top_mask", int(n_mx.id), "t")
			m.add_connection(int(n_mx.id), "color", int(n_out.id), "albedo")
			m.add_group("World-Space Upward-Facing Snow / Moss Coat", Vector2(25, 68), Vector2(675, 480), Color(0.24, 0.42, 0.58, 0.40))

		"molten_magma":
			m.render_mode = "opaque"
			m.cull_mode = "back"
			m.add_uniform("lava_color", ST.COLOR, [1.0, 0.34, 0.04, 1.0])
			var n_lc: Dictionary = m.add_node("in/uniform", Vector2(55, 130), {"uniform_name": "lava_color"})
			var n_lv: Dictionary = m.add_node("fx/molten_lava", Vector2(360, 110), {}, {"scale": 5.5, "speed": 0.45})
			var n_out: Dictionary = m.add_node("out/spatial", Vector2(755, 110), {}, {"roughness": 0.62, "metallic": 0.12, "bump_strength": 0.55})
			m.add_connection(int(n_lc.id), "value", int(n_lv.id), "lava_color")
			m.add_connection(int(n_lv.id), "albedo", int(n_out.id), "albedo")
			m.add_connection(int(n_lv.id), "emission", int(n_out.id), "emission")
			m.add_connection(int(n_lv.id), "bump", int(n_out.id), "bump_height")
			m.add_group("Molten Magma Crust + Procedural 3D Bump Relief", Vector2(25, 68), Vector2(695, 360), Color(0.68, 0.22, 0.10, 0.42))

		"wind_foliage":
			m.render_mode = "opaque"
			m.cull_mode = "disabled"
			var n_lp: Dictionary = m.add_node("in/local_pos", Vector2(50, 115))
			var n_rmp: Dictionary = m.add_node("col/ramp3", Vector2(340, 105), {}, {
				"low": [0.06, 0.22, 0.14, 1.0],
				"mid": [0.18, 0.62, 0.24, 1.0],
				"high": [0.72, 0.94, 0.32, 1.0],
				"mid_pos": 0.55,
			})
			var n_wnd: Dictionary = m.add_node("fx/wind_sway", Vector2(340, 390), {}, {"strength": 0.22, "speed": 2.4, "gust": 1.6})
			var n_out: Dictionary = m.add_node("out/spatial", Vector2(730, 145), {}, {"roughness": 0.72, "metallic": 0.0})
			m.add_connection(int(n_lp.id), "height", int(n_rmp.id), "t")
			m.add_connection(int(n_rmp.id), "color", int(n_out.id), "albedo")
			m.add_connection(int(n_wnd.id), "vertex_offset", int(n_out.id), "vertex_offset")
			m.add_group("Stylized Foliage Gradient + Live Vertex Wind Sway", Vector2(25, 68), Vector2(675, 505), Color(0.16, 0.52, 0.26, 0.42))

		"cyber_glitch_screen":
			m.render_mode = "unshaded"
			m.cull_mode = "disabled"
			var n_gl: Dictionary = m.add_node("fx/glitch_fx", Vector2(70, 115), {}, {"intensity": 0.72, "speed": 6.5})
			var n_st: Dictionary = m.add_node("pat/stripes", Vector2(405, 290), {}, {"count": 26.0, "speed": 1.8})
			var n_ml: Dictionary = m.add_node("math/mul", Vector2(695, 160))
			var n_out: Dictionary = m.add_node("out/spatial", Vector2(960, 145), {}, {"roughness": 0.15, "metallic": 0.0})
			m.add_connection(int(n_gl.id), "uv_distort", int(n_st.id), "uv")
			m.add_connection(int(n_gl.id), "glow", int(n_ml.id), "a")
			m.add_connection(int(n_st.id), "mask", int(n_ml.id), "b")
			m.add_connection(int(n_ml.id), "out", int(n_out.id), "albedo")
			m.add_connection(int(n_ml.id), "out", int(n_out.id), "emission")
			m.add_group("Cyberpunk Glitch Tear + CRT Scanlines", Vector2(40, 68), Vector2(890, 415), Color(0.58, 0.14, 0.48, 0.42))

		_:
			var col_n: Dictionary = m.add_node("val/color", Vector2(100, 120), {"color": [0.22, 0.72, 1.0, 1.0]})
			var out_n: Dictionary = m.add_node("out/spatial", Vector2(460, 100), {}, {"roughness": 0.25, "metallic": 0.35})
			m.add_connection(int(col_n.id), "color", int(out_n.id), "albedo")

	return m

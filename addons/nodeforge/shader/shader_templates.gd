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
			"id": "refract_crystal",
			"title": "★ Refractive Prism Glass / Ice Crystal",
			"default_name": "refract_glass_fx",
			"desc": "True screen-space refraction + RGB chromatic aberration + ice bump relief! Distorts objects behind it.",
		},
		{
			"id": "depth_ocean_foam",
			"title": "★ Caustic Ocean (Depth Shore Foam + Waves)",
			"default_name": "caustic_ocean_fx",
			"desc": "Stylized water upgraded with real 3D Depth-Buffer shore intersection foam & 3D waves!",
		},
		{
			"id": "magic_potion",
			"title": "★ Magic Potion / Liquid Tank (Animated Fill)",
			"default_name": "magic_potion_fx",
			"desc": "Sloshing glowing liquid bottle with Inspector 'fill_level' slider (0..1), meniscus glow & rising bubbles!",
		},
		{
			"id": "anime_cel_toon",
			"title": "★ Anime / Stylized Cel-Shaded Toon (Real Light!)",
			"default_name": "anime_cel_fx",
			"desc": "True custom light() anime 3-band shading + crisp specular highlight + stylized cyan rim outline!",
		},
		{
			"id": "cosmic_nebula",
			"title": "★ Cosmic Nebula / Starfield Artifact",
			"default_name": "cosmic_nebula_fx",
			"desc": "Domain-warped deep-space aurora clouds + twinkling procedural stars + violet Fresnel halo!",
		},
		{
			"id": "sonar_pulse_barrier",
			"title": "★ Sci-Fi Sonar / Energy Pulse Barrier",
			"default_name": "sonar_barrier_fx",
			"desc": "Sweeping 3D energy shockwave rings combined with a translucent hexagonal shield lattice!",
		},
		{
			"id": "ancient_rune_stone",
			"title": "★ Ancient Glowing Rune Stone (3D Bump!)",
			"default_name": "rune_stone_fx",
			"desc": "Chiseled procedural temple stone with real 3D Bump depth and pulsing turquoise arcane runes!",
		},
		{
			"id": "sprite_outline_2d",
			"title": "★ 2D Sprite: Crisp Neon / Pixel Outline",
			"default_name": "sprite_outline_2d_fx",
			"desc": "2D CanvasItem shader: 8-direction silhouette outline with subtle glow pulse for Sprite2D & UI icons!",
		},
		{
			"id": "sprite_holo_2d",
			"title": "★ 2D Sprite: Rainbow Holo Card Foil",
			"default_name": "sprite_holo_2d_fx",
			"desc": "2D CanvasItem shader: Balatro/TCG-style shimmering rainbow holographic card sheen!",
		},
		{
			"id": "sprite_dissolve_2d",
			"title": "★ 2D Sprite: Fire Dissolve Burn",
			"default_name": "sprite_dissolve_2d_fx",
			"desc": "2D CanvasItem shader: animate 'dissolve_amount' 0 -> 1 to burn any 2D sprite away with a glowing fire edge!",
		},
		{
			"id": "postfx_crt_retro",
			"title": "★ Post-FX: Retro CRT Monitor + Chromatic",
			"default_name": "postfx_crt_retro_fx",
			"desc": "Full-screen Post-Process (drop on ColorRect): CRT curvature, RGB chromatic split, scanlines & vignette!",
		},
		{
			"id": "postfx_night_vision",
			"title": "★ Post-FX: Tactical Night Vision (NVG)",
			"default_name": "postfx_night_vision_fx",
			"desc": "Full-screen Post-Process: green luminance boost, dynamic film grain & tactical goggle vignette!",
		},
		{
			"id": "postfx_pixel_screen",
			"title": "★ Post-FX: Retro PS1 Pixel Art Screen",
			"default_name": "postfx_pixel_screen_fx",
			"desc": "Full-screen Post-Process: snaps any 3D/2D game to crisp retro pixel resolution & posterized colors!",
		},
		{
			"id": "sky_stylized_clouds",
			"title": "★ Sky (3D): Stylized Sunset Clouds + Sun Disk",
			"default_name": "sky_sunset_clouds_fx",
			"desc": "Native shader_type sky: 360° procedural sunset sky with glowing solar disk, Mie horizon & sunlit drifting FBM clouds!",
		},
		{
			"id": "sky_cosmic_aurora",
			"title": "★ Sky (3D): Starry Night + Aurora Borealis",
			"default_name": "sky_cosmic_aurora_fx",
			"desc": "Native shader_type sky: 360° twinkling arctic starfield & flowing emerald-to-violet Northern Lights ribbons!",
		},
		{
			"id": "particles_vortex_gpu",
			"title": "★ GPU Particles: Custom Orbital Vortex Shader",
			"default_name": "particles_vortex_fx",
			"desc": "Native shader_type particles compute shader: swirling double-helix energy tornado with lifetime color ramp!",
		},
		{
			"id": "brick_wall_pbr",
			"title": "★ Procedural Brick Wall (3D Bump + AO!)",
			"default_name": "brick_wall_pbr_fx",
			"desc": "Staggered running-bond brick wall with per-brick color variance, mortar AO darkening & real 3D Mikkelsen Bump Relief!",
		},
		{
			"id": "sculpt_matcap_clay",
			"title": "★ Sculpt / ZBrush Metallic MatCap",
			"default_name": "sculpt_matcap_fx",
			"desc": "Studio-lit ZBrush / Blender procedural MatCap shading — crisp bronze/crimson sculpt highlights with zero lights needed!",
		},
		{
			"id": "parallax_ice_gem",
			"title": "★ Parallax Interior Depth Crystal (3D Noise!)",
			"default_name": "parallax_ice_gem_fx",
			"desc": "Multi-layer optical parallax frozen gem interior using seamless 3D cellular Voronoi & 3D FBM — zero UV seams!",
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

		"refract_crystal":
			m.render_mode = "opaque"
			m.cull_mode = "back"
			m.add_uniform("glass_tint", ST.COLOR, [0.52, 0.92, 1.0, 1.0])
			var n_gt: Dictionary = m.add_node("in/uniform", Vector2(55, 130), {"uniform_name": "glass_tint"})
			var n_rf: Dictionary = m.add_node("fx/refract_glass", Vector2(360, 105), {}, {"refract_str": 0.065, "chroma": 0.42, "frost": 0.18})
			var n_out: Dictionary = m.add_node("out/spatial", Vector2(760, 115), {}, {"roughness": 0.06, "metallic": 0.08, "bump_strength": 0.25})
			m.add_connection(int(n_gt.id), "value", int(n_rf.id), "tint")
			m.add_connection(int(n_rf.id), "color", int(n_out.id), "albedo")
			m.add_connection(int(n_rf.id), "glare", int(n_out.id), "emission")
			m.add_connection(int(n_rf.id), "bump", int(n_out.id), "bump_height")
			m.add_group("Screen-Space Prism Refraction + RGB Chromatic Split", Vector2(25, 68), Vector2(700, 360), Color(0.18, 0.48, 0.68, 0.42))

		"depth_ocean_foam":
			m.render_mode = "transparent"
			m.cull_mode = "back"
			var n_w: Dictionary = m.add_node("fx/stylized_water", Vector2(55, 95), {}, {"shallow": [0.06, 0.56, 0.78, 1.0], "deep": [0.015, 0.08, 0.24, 1.0], "speed": 1.6, "height": 0.08})
			var n_df: Dictionary = m.add_node("fx/depth_foam", Vector2(55, 360), {}, {"foam_color": [0.85, 0.98, 1.0, 1.0], "depth_range": 0.42, "edge_noise": 0.45, "speed": 1.6})
			var n_add: Dictionary = m.add_node("math/add", Vector2(440, 210))
			var n_out: Dictionary = m.add_node("out/spatial", Vector2(755, 130), {}, {"roughness": 0.08, "metallic": 0.08, "alpha": 0.86})
			m.add_connection(int(n_w.id), "foam", int(n_add.id), "a")
			m.add_connection(int(n_df.id), "foam_glow", int(n_add.id), "b")
			m.add_connection(int(n_w.id), "color", int(n_out.id), "albedo")
			m.add_connection(int(n_add.id), "out", int(n_out.id), "emission")
			m.add_connection(int(n_w.id), "vertex_wave", int(n_out.id), "vertex_offset")
			m.add_group("Caustic Ocean + Real 3D Depth-Buffer Shore Foam", Vector2(25, 65), Vector2(695, 520), Color(0.08, 0.46, 0.66, 0.42))

		"magic_potion":
			m.render_mode = "transparent"
			m.cull_mode = "disabled"
			m.add_uniform("fill_level", ST.FLOAT, 0.48)
			m.add_uniform("potion_color", ST.COLOR, [0.05, 0.72, 0.34, 1.0])
			var n_fl: Dictionary = m.add_node("in/uniform", Vector2(50, 120), {"uniform_name": "fill_level"})
			var n_pc: Dictionary = m.add_node("in/uniform", Vector2(50, 255), {"uniform_name": "potion_color"})
			var n_lq: Dictionary = m.add_node("fx/liquid_potion", Vector2(360, 110), {}, {"surface_color": [0.48, 1.0, 0.72, 1.0], "wobble": 0.13})
			var n_out: Dictionary = m.add_node("out/spatial", Vector2(760, 115), {}, {"roughness": 0.12, "metallic": 0.05})
			m.add_connection(int(n_pc.id), "value", int(n_lq.id), "liquid_color")
			m.add_connection(int(n_fl.id), "value", int(n_lq.id), "fill")
			m.add_connection(int(n_lq.id), "color", int(n_out.id), "albedo")
			m.add_connection(int(n_lq.id), "emission", int(n_out.id), "emission")
			m.add_connection(int(n_lq.id), "alpha", int(n_out.id), "alpha")
			m.add_group("Animated RPG Potion Liquid (Slosh + Fill Slider + Bubbles)", Vector2(25, 68), Vector2(700, 360), Color(0.12, 0.54, 0.34, 0.42))

		"anime_cel_toon":
			m.render_mode = "opaque"
			m.cull_mode = "back"
			m.add_uniform("base_tint", ST.COLOR, [0.92, 0.34, 0.30, 1.0])
			m.add_uniform("shadow_tint", ST.COLOR, [0.18, 0.12, 0.36, 1.0])
			var n_bt: Dictionary = m.add_node("in/uniform", Vector2(50, 110), {"uniform_name": "base_tint"})
			var n_st: Dictionary = m.add_node("in/uniform", Vector2(50, 240), {"uniform_name": "shadow_tint"})
			var n_cel: Dictionary = m.add_node("fx/cel_toon", Vector2(360, 105), {}, {"rim_color": [0.35, 0.94, 1.0, 1.0], "softness": 0.03, "specular": 0.68})
			var n_out: Dictionary = m.add_node("out/spatial", Vector2(760, 115), {}, {"roughness": 0.50, "metallic": 0.0})
			m.add_connection(int(n_bt.id), "value", int(n_cel.id), "base_color")
			m.add_connection(int(n_st.id), "value", int(n_cel.id), "shadow_tint")
			m.add_connection(int(n_cel.id), "albedo", int(n_out.id), "albedo")
			m.add_connection(int(n_cel.id), "rim_glow", int(n_out.id), "emission")
			m.add_group("True Custom light() Anime Cel-Shading + Rim Pop", Vector2(25, 68), Vector2(700, 360), Color(0.68, 0.28, 0.32, 0.42))

		"cosmic_nebula":
			m.render_mode = "opaque"
			m.cull_mode = "back"
			var n_nb: Dictionary = m.add_node("fx/aurora_nebula", Vector2(60, 100), {}, {
				"color_a": [0.015, 0.01, 0.06, 1.0],
				"color_b": [0.08, 0.85, 0.96, 1.0],
				"color_c": [0.92, 0.14, 0.62, 1.0],
				"speed": 0.30,
				"stars": 1.4,
			})
			var n_fr: Dictionary = m.add_node("fx/fresnel_rim", Vector2(60, 390), {}, {"color": [0.46, 0.28, 0.98, 1.0], "power": 3.0, "intensity": 0.85})
			var n_add: Dictionary = m.add_node("math/add", Vector2(455, 225))
			var n_out: Dictionary = m.add_node("out/spatial", Vector2(755, 130), {}, {"roughness": 0.16, "metallic": 0.20})
			m.add_connection(int(n_nb.id), "emission", int(n_add.id), "a")
			m.add_connection(int(n_fr.id), "glow", int(n_add.id), "b")
			m.add_connection(int(n_nb.id), "albedo", int(n_out.id), "albedo")
			m.add_connection(int(n_add.id), "out", int(n_out.id), "emission")
			m.add_group("Domain-Warped Cosmic Nebula + Starfield + Fresnel Halo", Vector2(25, 65), Vector2(695, 535), Color(0.36, 0.14, 0.64, 0.42))

		"sonar_pulse_barrier":
			m.render_mode = "transparent"
			m.cull_mode = "disabled"
			m.add_uniform("pulse_color", ST.COLOR, [0.14, 0.92, 0.86, 1.0])
			var n_pc: Dictionary = m.add_node("in/uniform", Vector2(50, 110), {"uniform_name": "pulse_color"})
			var n_rp: Dictionary = m.add_node("fx/impact_ripple", Vector2(360, 95), {}, {"frequency": 6.5, "speed": 2.6, "sharpness": 7.5})
			var n_hx: Dictionary = m.add_node("pat/hex_grid", Vector2(50, 315), {}, {"scale": 9.0, "line_width": 0.08})
			var n_fr: Dictionary = m.add_node("fx/fresnel_rim", Vector2(360, 355), {}, {"power": 2.4, "intensity": 1.35})
			var n_ad1: Dictionary = m.add_node("math/add", Vector2(705, 155))
			var n_ad2: Dictionary = m.add_node("math/add", Vector2(705, 365))
			var n_out: Dictionary = m.add_node("out/spatial", Vector2(1010, 175), {}, {"roughness": 0.1, "metallic": 0.15})
			m.add_connection(int(n_pc.id), "value", int(n_rp.id), "ring_color")
			m.add_connection(int(n_pc.id), "value", int(n_fr.id), "color")
			m.add_connection(int(n_rp.id), "glow", int(n_ad1.id), "a")
			m.add_connection(int(n_fr.id), "glow", int(n_ad1.id), "b")
			m.add_connection(int(n_rp.id), "mask", int(n_ad2.id), "a")
			m.add_connection(int(n_hx.id), "edges", int(n_ad2.id), "b")
			m.add_connection(int(n_pc.id), "value", int(n_out.id), "albedo")
			m.add_connection(int(n_ad1.id), "out", int(n_out.id), "emission")
			m.add_connection(int(n_ad2.id), "out", int(n_out.id), "alpha")
			m.add_group("3D Sonar Shockwave Rings + Hex Lattice Barrier", Vector2(25, 65), Vector2(950, 520), Color(0.10, 0.50, 0.56, 0.42))

		"ancient_rune_stone":
			m.render_mode = "opaque"
			m.cull_mode = "back"
			m.add_uniform("rune_color", ST.COLOR, [0.12, 0.92, 0.88, 1.0])
			var n_rc: Dictionary = m.add_node("in/uniform", Vector2(55, 130), {"uniform_name": "rune_color"})
			var n_st: Dictionary = m.add_node("fx/carved_stone", Vector2(360, 105), {}, {"stone_color": [0.09, 0.11, 0.15, 1.0], "scale": 5.2, "glow_power": 1.65})
			var n_out: Dictionary = m.add_node("out/spatial", Vector2(760, 115), {}, {"roughness": 0.72, "metallic": 0.14, "bump_strength": 0.68})
			m.add_connection(int(n_rc.id), "value", int(n_st.id), "rune_color")
			m.add_connection(int(n_st.id), "albedo", int(n_out.id), "albedo")
			m.add_connection(int(n_st.id), "rune_glow", int(n_out.id), "emission")
			m.add_connection(int(n_st.id), "bump", int(n_out.id), "bump_height")
			m.add_group("Chiseled Ancient Rune Stone + Procedural 3D Bump Relief", Vector2(25, 68), Vector2(700, 360), Color(0.18, 0.42, 0.46, 0.42))

		"sprite_outline_2d":
			m.shader_type = "canvas_item"
			m.render_mode = "transparent"
			m.add_uniform("outline_color", ST.COLOR, [0.16, 0.96, 1.0, 1.0])
			var n_oc: Dictionary = m.add_node("in/uniform", Vector2(55, 130), {"uniform_name": "outline_color"})
			var n_ol: Dictionary = m.add_node("fx2d/outline", Vector2(360, 110), {}, {"thickness": 3.0, "pulse": 0.30})
			var n_out: Dictionary = m.add_node("out/canvas_item", Vector2(745, 125))
			m.add_connection(int(n_oc.id), "value", int(n_ol.id), "outline_color")
			m.add_connection(int(n_ol.id), "color", int(n_out.id), "color")
			m.add_connection(int(n_ol.id), "alpha", int(n_out.id), "alpha")
			m.add_group("2D Sprite Silhouette Outline (8-Direction)", Vector2(25, 68), Vector2(685, 340), Color(0.14, 0.48, 0.62, 0.42))

		"sprite_holo_2d":
			m.shader_type = "canvas_item"
			m.render_mode = "transparent"
			var n_hf: Dictionary = m.add_node("fx2d/holo_foil", Vector2(110, 115), {}, {"speed": 1.8, "strength": 0.68, "density": 3.8})
			var n_out: Dictionary = m.add_node("out/canvas_item", Vector2(510, 125))
			m.add_connection(int(n_hf.id), "color", int(n_out.id), "color")
			m.add_connection(int(n_hf.id), "alpha", int(n_out.id), "alpha")
			m.add_group("2D Collectible Holographic Rainbow Foil", Vector2(70, 68), Vector2(695, 330), Color(0.52, 0.24, 0.66, 0.42))

		"sprite_dissolve_2d":
			m.shader_type = "canvas_item"
			m.render_mode = "transparent"
			m.add_uniform("dissolve_amount", ST.FLOAT, 0.36)
			var n_da: Dictionary = m.add_node("in/uniform", Vector2(55, 130), {"uniform_name": "dissolve_amount"})
			var n_ds: Dictionary = m.add_node("fx2d/dissolve", Vector2(360, 105), {}, {"scale": 7.5, "edge_color": [1.0, 0.44, 0.06, 1.0], "edge_width": 0.11})
			var n_out: Dictionary = m.add_node("out/canvas_item", Vector2(755, 125))
			m.add_connection(int(n_da.id), "value", int(n_ds.id), "progress")
			m.add_connection(int(n_ds.id), "color", int(n_out.id), "color")
			m.add_connection(int(n_ds.id), "alpha", int(n_out.id), "alpha")
			m.add_group("2D Sprite Procedural Fire Dissolve", Vector2(25, 68), Vector2(695, 355), Color(0.68, 0.26, 0.12, 0.42))

		"postfx_crt_retro":
			m.shader_type = "post_fx"
			m.render_mode = "unshaded"
			var n_crt: Dictionary = m.add_node("post/crt_retro", Vector2(105, 110), {}, {"scanlines": 0.30, "chroma": 0.0055, "vignette": 0.48, "curvature": 0.16})
			var n_out: Dictionary = m.add_node("out/post_fx", Vector2(520, 125), {}, {"strength": 1.0})
			m.add_connection(int(n_crt.id), "color", int(n_out.id), "color")
			m.add_group("Full-Screen Retro CRT Monitor + RGB Split", Vector2(65, 68), Vector2(720, 350), Color(0.24, 0.36, 0.64, 0.42))

		"postfx_night_vision":
			m.shader_type = "post_fx"
			m.render_mode = "unshaded"
			var n_nv: Dictionary = m.add_node("post/night_vision", Vector2(105, 110), {}, {"tint": [0.16, 1.0, 0.36, 1.0], "gain": 1.85, "grain": 0.16, "vignette": 0.68})
			var n_out: Dictionary = m.add_node("out/post_fx", Vector2(520, 125), {}, {"strength": 1.0})
			m.add_connection(int(n_nv.id), "color", int(n_out.id), "color")
			m.add_group("Full-Screen Tactical Night Vision (NVG)", Vector2(65, 68), Vector2(720, 350), Color(0.14, 0.56, 0.26, 0.42))

		"postfx_pixel_screen":
			m.shader_type = "post_fx"
			m.render_mode = "unshaded"
			var n_px: Dictionary = m.add_node("post/pixel_mosaic", Vector2(115, 120), {}, {"pixel_res": 150.0, "color_steps": 7.0})
			var n_out: Dictionary = m.add_node("out/post_fx", Vector2(520, 125), {}, {"strength": 1.0})
			m.add_connection(int(n_px.id), "color", int(n_out.id), "color")
			m.add_group("Full-Screen Retro PS1 Pixel Art + Posterize", Vector2(75, 68), Vector2(710, 330), Color(0.46, 0.30, 0.66, 0.42))

		"sky_stylized_clouds":
			m.shader_type = "sky"
			m.render_mode = "opaque"
			m.add_uniform("zenith_color", ST.COLOR, [0.09, 0.22, 0.56, 1.0])
			m.add_uniform("horizon_color", ST.COLOR, [0.96, 0.50, 0.24, 1.0])
			var n_z: Dictionary = m.add_node("in/uniform", Vector2(55, 110), {"uniform_name": "zenith_color"})
			var n_h: Dictionary = m.add_node("in/uniform", Vector2(55, 240), {"uniform_name": "horizon_color"})
			var n_sk: Dictionary = m.add_node("sky/stylized_day", Vector2(360, 100), {}, {
				"ground": [0.08, 0.07, 0.14, 1.0],
				"sun_color": [1.0, 0.90, 0.62, 1.0],
				"cloud_speed": 0.045,
				"cloud_cover": 0.54,
			})
			var n_out: Dictionary = m.add_node("out/sky", Vector2(770, 130))
			m.add_connection(int(n_z.id), "value", int(n_sk.id), "zenith")
			m.add_connection(int(n_h.id), "value", int(n_sk.id), "horizon")
			m.add_connection(int(n_sk.id), "color", int(n_out.id), "color")
			m.add_group("360° Stylized Sunset Sky + Drifting Clouds (shader_type sky)", Vector2(25, 65), Vector2(710, 390), Color(0.58, 0.34, 0.18, 0.42))

		"sky_cosmic_aurora":
			m.shader_type = "sky"
			m.render_mode = "opaque"
			m.add_uniform("aurora_primary", ST.COLOR, [0.10, 0.96, 0.68, 1.0])
			m.add_uniform("aurora_secondary", ST.COLOR, [0.68, 0.20, 0.98, 1.0])
			var n_a: Dictionary = m.add_node("in/uniform", Vector2(55, 110), {"uniform_name": "aurora_primary"})
			var n_b: Dictionary = m.add_node("in/uniform", Vector2(55, 240), {"uniform_name": "aurora_secondary"})
			var n_au: Dictionary = m.add_node("sky/cosmic_aurora", Vector2(360, 100), {}, {
				"night_color": [0.014, 0.024, 0.078, 1.0],
				"speed": 0.48,
				"star_density": 1.45,
			})
			var n_out: Dictionary = m.add_node("out/sky", Vector2(770, 130))
			m.add_connection(int(n_a.id), "value", int(n_au.id), "aurora_a")
			m.add_connection(int(n_b.id), "value", int(n_au.id), "aurora_b")
			m.add_connection(int(n_au.id), "color", int(n_out.id), "color")
			m.add_group("360° Starry Night + Aurora Borealis (shader_type sky)", Vector2(25, 65), Vector2(710, 380), Color(0.14, 0.46, 0.56, 0.42))

		"particles_vortex_gpu":
			m.shader_type = "particles"
			m.render_mode = "additive"
			m.add_uniform("core_color", ST.COLOR, [0.16, 0.95, 1.0, 1.0])
			m.add_uniform("outer_color", ST.COLOR, [0.82, 0.22, 1.0, 1.0])
			var n_c: Dictionary = m.add_node("in/uniform", Vector2(55, 110), {"uniform_name": "core_color"})
			var n_o: Dictionary = m.add_node("in/uniform", Vector2(55, 240), {"uniform_name": "outer_color"})
			var n_vx: Dictionary = m.add_node("ptcl/vortex_field", Vector2(360, 100), {}, {
				"swirl_speed": 4.4,
				"lift_speed": 1.65,
				"radius": 1.05,
			})
			var n_out: Dictionary = m.add_node("out/particles", Vector2(770, 120), {}, {"swirl": 0.8})
			m.add_connection(int(n_c.id), "value", int(n_vx.id), "core_color")
			m.add_connection(int(n_o.id), "value", int(n_vx.id), "outer_color")
			m.add_connection(int(n_vx.id), "velocity", int(n_out.id), "velocity")
			m.add_connection(int(n_vx.id), "color", int(n_out.id), "color")
			m.add_connection(int(n_vx.id), "scale", int(n_out.id), "scale")
			m.add_group("GPU Particle Orbital Vortex Compute Shader (shader_type particles)", Vector2(25, 65), Vector2(710, 380), Color(0.42, 0.20, 0.68, 0.42))

		"brick_wall_pbr":
			m.render_mode = "opaque"
			m.cull_mode = "back"
			var n_bk: Dictionary = m.add_node("pat/brick", Vector2(85, 95), {}, {
				"cols": 5.0,
				"rows": 10.0,
				"mortar": 0.065,
				"brick_a": [0.62, 0.22, 0.14, 1.0],
				"brick_b": [0.36, 0.13, 0.09, 1.0],
				"mortar_color": [0.22, 0.22, 0.25, 1.0],
			})
			var n_rm: Dictionary = m.add_node("math/remap", Vector2(440, 290), {}, {"in_min": 0.0, "in_max": 1.0, "out_min": 0.35, "out_max": 1.0})
			var n_out: Dictionary = m.add_node("out/spatial", Vector2(760, 110), {}, {"roughness": 0.84, "metallic": 0.0, "bump_strength": 0.85})
			m.add_connection(int(n_bk.id), "color", int(n_out.id), "albedo")
			m.add_connection(int(n_bk.id), "bump", int(n_out.id), "bump_height")
			m.add_connection(int(n_bk.id), "mask", int(n_rm.id), "x")
			m.add_connection(int(n_rm.id), "out", int(n_out.id), "ao")
			m.add_group("Procedural Brick Wall PBR (3D Mikkelsen Bump + Mortar AO)", Vector2(45, 60), Vector2(680, 420), Color(0.62, 0.26, 0.16, 0.42))

		"sculpt_matcap_clay":
			m.render_mode = "opaque"
			m.cull_mode = "back"
			m.add_uniform("clay_color", ST.COLOR, [0.74, 0.26, 0.18, 1.0])
			var n_cc: Dictionary = m.add_node("in/uniform", Vector2(55, 130), {"uniform_name": "clay_color"})
			var n_mc: Dictionary = m.add_node("fx/matcap", Vector2(360, 100), {}, {
				"spec_color": [1.0, 0.94, 0.84, 1.0],
				"rim_color": [0.38, 0.78, 1.0, 1.0],
				"gloss": 0.76,
				"metalness": 0.58,
			})
			var n_out: Dictionary = m.add_node("out/spatial", Vector2(760, 120), {}, {"roughness": 0.35, "metallic": 0.25})
			m.add_connection(int(n_cc.id), "value", int(n_mc.id), "base_color")
			m.add_connection(int(n_mc.id), "albedo", int(n_out.id), "albedo")
			m.add_connection(int(n_mc.id), "emission", int(n_out.id), "emission")
			m.add_group("ZBrush / Blender Procedural Metallic MatCap Shading", Vector2(25, 65), Vector2(700, 360), Color(0.66, 0.28, 0.22, 0.42))

		"parallax_ice_gem":
			m.render_mode = "opaque"
			m.cull_mode = "back"
			m.add_uniform("gem_color", ST.COLOR, [0.24, 0.90, 1.0, 1.0])
			var n_gc: Dictionary = m.add_node("in/uniform", Vector2(55, 130), {"uniform_name": "gem_color"})
			var n_px: Dictionary = m.add_node("fx/parallax_depth", Vector2(360, 100), {}, {
				"deep_color": [0.02, 0.07, 0.28, 1.0],
				"depth": 0.32,
				"scale": 4.2,
				"layers": 4.0,
			})
			var n_out: Dictionary = m.add_node("out/spatial", Vector2(770, 115), {}, {"roughness": 0.14, "metallic": 0.12, "clearcoat": 0.88, "bump_strength": 0.28})
			m.add_connection(int(n_gc.id), "value", int(n_px.id), "surface_color")
			m.add_connection(int(n_px.id), "albedo", int(n_out.id), "albedo")
			m.add_connection(int(n_px.id), "emission", int(n_out.id), "emission")
			m.add_connection(int(n_px.id), "bump", int(n_out.id), "bump_height")
			m.add_group("Multi-Layer Interior Parallax Crystal (Seamless 3D Noise)", Vector2(25, 65), Vector2(710, 360), Color(0.14, 0.44, 0.68, 0.42))

		_:
			var col_n: Dictionary = m.add_node("val/color", Vector2(100, 120), {"color": [0.22, 0.72, 1.0, 1.0]})
			var out_n: Dictionary = m.add_node("out/spatial", Vector2(460, 100), {}, {"roughness": 0.25, "metallic": 0.35})
			m.add_connection(int(col_n.id), "color", int(out_n.id), "albedo")

	return m

@tool
extends RefCounted
## Plain-English Shader Node Catalog for NodeForge Shader Studio.
## Features high-level "Smart FX" blocks (Fresnel Rim, Hologram, Dissolve Burn, Pulse Glow,
## Stylized Water, Triplanar Cyber Grid, Toon Band) + procedural Noise/Voronoi + Math/UV/Color.

const ST = preload("res://addons/nodeforge/shader/shader_types.gd")

static var _defs: Dictionary = {}

const CATEGORY_ORDER: Array[String] = [
	"Smart FX",
	"2D & Post-FX",
	"Patterns & Noise",
	"Colors & Blending",
	"UV & Inputs",
	"Math",
	"Vectors",
	"Parameters",
	"Output & Routing",
]

static func _pin(p_name: String, p_label: String, p_type: String, p_default: Variant = null) -> Dictionary:
	return {
		"name": p_name,
		"label": p_label,
		"type": p_type,
		"default": p_default if p_default != null else ST.default_value(p_type),
	}

static func _prop(p_name: String, p_label: String, p_type: String, p_default: Variant, p_options: Array = []) -> Dictionary:
	return {
		"name": p_name,
		"label": p_label,
		"type": p_type,
		"default": p_default,
		"options": p_options,
	}

static func _reg(
	d: Dictionary,
	id: String,
	title: String,
	category: String,
	inputs: Array,
	outputs: Array,
	props: Array = [],
	color: Color = Color(0.24, 0.28, 0.36),
	desc: String = "",
	keywords: String = "",
	beginner: bool = true,
	badge: String = ""
) -> void:
	d[id] = {
		"id": id,
		"title": title,
		"category": category,
		"inputs": inputs,
		"outputs": outputs,
		"props": props,
		"color": color,
		"desc": desc,
		"keywords": keywords,
		"beginner": beginner,
		"badge": badge,
	}

static func get_all_defs(include_pro: bool = true) -> Dictionary:
	if _defs.is_empty():
		_build_defs()
	if include_pro:
		return _defs
	var filtered := {}
	for k in _defs:
		if bool(_defs[k].get("beginner", true)):
			filtered[k] = _defs[k]
	return filtered

static func get_def(node_type: String) -> Dictionary:
	if _defs.is_empty():
		_build_defs()
	return _defs.get(node_type, {})

static func find_compatible_port(def: Dictionary, dragged_type: String, need_input: bool) -> String:
	var pins: Array = def.get("inputs", []) if need_input else def.get("outputs", [])
	for p in pins:
		if str(p.type) == dragged_type:
			return str(p.name)
	for p in pins:
		var pt := str(p.type)
		var ok := ST.are_compatible(dragged_type, pt) if need_input else ST.are_compatible(pt, dragged_type)
		if ok:
			return str(p.name)
	return ""

static func _build_defs() -> void:
	var d := {}
	var C_OUT := Color(0.78, 0.22, 0.30)
	var C_FX := Color(0.46, 0.26, 0.78)
	var C_PAT := Color(0.14, 0.56, 0.64)
	var C_COL := Color(0.76, 0.52, 0.14)
	var C_UV := Color(0.20, 0.54, 0.34)
	var C_MATH := Color(0.22, 0.42, 0.68)
	var C_PAR := Color(0.20, 0.56, 0.48)
	var C_UTIL := Color(0.36, 0.38, 0.44)

	# --- MASTER OUTPUTS (3D Spatial, 2D CanvasItem, Screen Post-FX) ---
	_reg(d, "out/spatial", "Material Output (3D PBR)", "Output & Routing",
		[
			_pin("albedo", "Base Color", ST.COLOR, [0.18, 0.22, 0.30, 1.0]),
			_pin("emission", "Emission (Glow)", ST.COLOR, [0.0, 0.0, 0.0, 1.0]),
			_pin("roughness", "Roughness", ST.FLOAT, 0.35),
			_pin("metallic", "Metallic", ST.FLOAT, 0.15),
			_pin("alpha", "Opacity (Alpha)", ST.FLOAT, 1.0),
			_pin("bump_height", "3D Bump Height", ST.FLOAT, 0.0),
			_pin("bump_strength", "Bump Depth", ST.FLOAT, 0.35),
			_pin("normal_map", "Normal Map (Tex)", ST.COLOR, [0.5, 0.5, 1.0, 1.0]),
			_pin("normal_depth", "Normal Strength", ST.FLOAT, 1.0),
			_pin("ao", "Ambient Occlusion", ST.FLOAT, 1.0),
			_pin("specular", "Specular", ST.FLOAT, 0.5),
			_pin("clearcoat", "Clearcoat Gloss", ST.FLOAT, 0.0),
			_pin("backlight", "Subsurface / Backlight", ST.COLOR, [0.0, 0.0, 0.0, 1.0]),
			_pin("alpha_scissor", "Alpha Scissor Cutout", ST.FLOAT, 0.0),
			_pin("vertex_offset", "Vertex Wave / Offset", ST.VEC3, [0.0, 0.0, 0.0]),
		],
		[], [], C_OUT,
		"Full 3D PBR Master Surface: Color, Glow, Roughness, Metallic, Opacity, 3D Bump, Normal Map, AO, Clearcoat, Subsurface, Alpha Scissor & Vertex Wave!",
		"output master surface albedo emission material bump normal ao clearcoat pbr", true, "OUTPUT")

	_reg(d, "out/canvas_item", "Sprite / UI Output (2D)", "Output & Routing",
		[
			_pin("color", "Sprite Color (RGB)", ST.COLOR, [1.0, 1.0, 1.0, 1.0]),
			_pin("alpha", "Opacity (Alpha)", ST.FLOAT, 1.0),
			_pin("vertex_offset", "2D Vertex Offset", ST.VEC2, [0.0, 0.0]),
		],
		[], [], C_OUT,
		"Master 2D Output for Sprite2D, TextureRect, Control & UI (shader_type canvas_item).",
		"output 2d sprite ui canvas_item color alpha", true, "2D OUTPUT")

	_reg(d, "out/post_fx", "Screen Post-FX Output", "Output & Routing",
		[
			_pin("color", "Screen Color (RGB)", ST.COLOR, [1.0, 1.0, 1.0, 1.0]),
			_pin("strength", "Effect Blend (0..1)", ST.FLOAT, 1.0),
		],
		[], [], C_OUT,
		"Full-Screen Post-Processing Output for a ColorRect overlay (CRT, Night Vision, Pixelate, Vignette!).",
		"output postfx screen fullscreen filter colorrect", true, "POST-FX")

	# --- SMART FX (1-node AAA visual effects!) ---
	_reg(d, "fx/fresnel_rim", "FX: Fresnel Rim Glow", "Smart FX",
		[
			_pin("color", "Glow Color", ST.COLOR, [0.22, 0.92, 1.0, 1.0]),
			_pin("power", "Edge Tightness", ST.FLOAT, 3.0),
			_pin("intensity", "Brightness", ST.FLOAT, 2.8),
		],
		[_pin("glow", "Rim Glow", ST.COLOR), _pin("mask", "Edge Mask", ST.FLOAT)],
		[], C_FX,
		"Glowing edge silhouette around any 3D shape — instant forcefields, energy shields & highlights!",
		"fresnel rim edge glow outline shield forcefield neon", true, "SMART FX")

	_reg(d, "fx/hologram", "FX: Hologram Scanlines", "Smart FX",
		[
			_pin("color", "Holo Color", ST.COLOR, [0.18, 0.95, 1.0, 1.0]),
			_pin("lines", "Scanline Count", ST.FLOAT, 38.0),
			_pin("speed", "Scroll Speed", ST.FLOAT, 2.5),
			_pin("flicker", "Flicker Amount", ST.FLOAT, 0.18),
		],
		[_pin("glow", "Holo Glow", ST.COLOR), _pin("alpha", "Holo Opacity", ST.FLOAT)],
		[], C_FX,
		"Complete sci-fi hologram with scrolling scanlines, Fresnel rim glow, and subtle glitch flicker!",
		"hologram scanlines sci-fi cyber projection ghost transparent", true, "SMART FX")

	_reg(d, "fx/dissolve", "FX: Dissolve Burn Edge", "Smart FX",
		[
			_pin("progress", "Dissolve (0..1)", ST.FLOAT, 0.35),
			_pin("scale", "Pattern Scale", ST.FLOAT, 7.0),
			_pin("edge_color", "Burn Edge Color", ST.COLOR, [1.0, 0.42, 0.08, 1.0]),
			_pin("edge_width", "Burn Width", ST.FLOAT, 0.09),
		],
		[_pin("alpha", "Cutout Alpha", ST.FLOAT), _pin("burn_glow", "Burn Emission", ST.COLOR)],
		[], C_FX,
		"Procedural fire/plasma dissolve effect! Animate Dissolve 0 -> 1 to burn objects away cleanly.",
		"dissolve burn fire teleport fade ash edge cutout", true, "SMART FX")

	_reg(d, "fx/pulse_glow", "FX: Animated Pulse Glow", "Smart FX",
		[
			_pin("color_a", "Color A", ST.COLOR, [1.0, 0.72, 0.15, 1.0]),
			_pin("color_b", "Color B", ST.COLOR, [0.22, 0.96, 1.0, 1.0]),
			_pin("speed", "Pulse Speed", ST.FLOAT, 2.6),
			_pin("intensity", "Glow Power", ST.FLOAT, 3.0),
		],
		[_pin("glow", "Pulse Color", ST.COLOR), _pin("wave", "Pulse (0..1)", ST.FLOAT)],
		[], C_FX,
		"Smoothly breathes and cycles glow between two HDR colors — great for crystals, cores & pickups!",
		"pulse glow breathe crystal neon energy animate", true, "SMART FX")

	_reg(d, "fx/stylized_water", "FX: Stylized Water Waves", "Smart FX",
		[
			_pin("shallow", "Shallow Color", ST.COLOR, [0.14, 0.85, 0.95, 1.0]),
			_pin("deep", "Deep Color", ST.COLOR, [0.04, 0.16, 0.38, 1.0]),
			_pin("speed", "Wave Speed", ST.FLOAT, 1.8),
			_pin("height", "Wave Height", ST.FLOAT, 0.18),
		],
		[
			_pin("color", "Water Color", ST.COLOR),
			_pin("foam", "Foam Glow", ST.COLOR),
			_pin("vertex_wave", "Vertex Offset", ST.VEC3),
		],
		[], C_FX,
		"Animated stylized water with rolling 3D vertex waves, Voronoi caustic shimmer, and surface foam!",
		"water ocean waves liquid stylized foam caustic vertex", true, "SMART FX")

	_reg(d, "fx/cyber_grid", "FX: Triplanar Cyber Grid", "Smart FX",
		[
			_pin("base_color", "Tile Color", ST.COLOR, [0.06, 0.08, 0.13, 1.0]),
			_pin("line_color", "Grid Line Color", ST.COLOR, [0.18, 0.88, 1.0, 1.0]),
			_pin("scale", "Grid Scale", ST.FLOAT, 0.5),
			_pin("line_width", "Line Width", ST.FLOAT, 0.045),
			_pin("glow", "Line Glow", ST.FLOAT, 2.2),
		],
		[_pin("albedo", "Base Color", ST.COLOR), _pin("emission", "Grid Glow", ST.COLOR)],
		[], C_FX,
		"Crisp world-space neon cyber grid (never stretches on walls or floors regardless of UVs!).",
		"grid floor cyber tron neon triplanar tiles sci-fi", true, "SMART FX")

	_reg(d, "fx/toon_ramp", "FX: Toon / Cel Steps", "Smart FX",
		[
			_pin("value", "Input (0..1)", ST.FLOAT, 0.5),
			_pin("shadow", "Shadow Color", ST.COLOR, [0.14, 0.16, 0.30, 1.0]),
			_pin("lit", "Lit Color", ST.COLOR, [1.0, 0.86, 0.62, 1.0]),
			_pin("steps", "Color Bands", ST.FLOAT, 3.0),
		],
		[_pin("color", "Cel Color", ST.COLOR)],
		[], C_FX,
		"Quantizes any smooth gradient or noise into crisp anime / cel-shaded color bands!",
		"toon cel anime posterize bands stylized", true, "SMART FX")

	_reg(d, "fx/portal_vortex", "FX: Swirling Portal Vortex", "Smart FX",
		[
			_pin("core_color", "Core Color", ST.COLOR, [0.85, 0.98, 1.0, 1.0]),
			_pin("outer_color", "Swirl Color", ST.COLOR, [0.58, 0.16, 1.0, 1.0]),
			_pin("swirl", "Twist Strength", ST.FLOAT, 6.5),
			_pin("speed", "Spin Speed", ST.FLOAT, 2.2),
		],
		[_pin("glow", "Portal Glow", ST.COLOR), _pin("alpha", "Portal Alpha", ST.FLOAT)],
		[], C_FX,
		"Hypnotic swirling dimensional vortex with polar FBM plasma arms and bright glowing core!",
		"portal vortex swirl spiral blackhole magic rift", true, "SMART FX")

	_reg(d, "fx/stylized_fire", "FX: Stylized Fire / Plasma", "Smart FX",
		[
			_pin("hot_color", "Core Flame", ST.COLOR, [1.0, 0.94, 0.45, 1.0]),
			_pin("mid_color", "Mid Flame", ST.COLOR, [1.0, 0.36, 0.05, 1.0]),
			_pin("speed", "Rise Speed", ST.FLOAT, 2.8),
			_pin("scale", "Turbulence", ST.FLOAT, 5.5),
		],
		[_pin("glow", "Flame Glow", ST.COLOR), _pin("alpha", "Flame Cutout", ST.FLOAT)],
		[], C_FX,
		"Animated rising procedural flames with turbulent FBM tongues and hot-to-ember HDR glow!",
		"fire flame torch plasma burn lava stylized", true, "SMART FX")

	_reg(d, "fx/iridescent_foil", "FX: Iridescent Holo Foil", "Smart FX",
		[
			_pin("base_color", "Base Metal", ST.COLOR, [0.10, 0.14, 0.24, 1.0]),
			_pin("shift", "Rainbow Shift", ST.FLOAT, 0.35),
			_pin("strength", "Sheen Power", ST.FLOAT, 1.6),
			_pin("power", "Angle Curve", ST.FLOAT, 1.8),
		],
		[_pin("albedo", "Base Color", ST.COLOR), _pin("sheen", "Rainbow Sheen", ST.COLOR)],
		[], C_FX,
		"Thin-film rainbow iridescence shifting color with camera viewing angle — cyber armor, pearl & oil-slick!",
		"iridescent pearl rainbow holographic foil armor car paint sheen", true, "SMART FX")

	_reg(d, "fx/glitch_fx", "FX: Sci-Fi Glitch Pulse", "Smart FX",
		[
			_pin("color", "Base Color", ST.COLOR, [0.16, 0.90, 1.0, 1.0]),
			_pin("glitch_color", "Glitch Flash", ST.COLOR, [1.0, 0.14, 0.56, 1.0]),
			_pin("intensity", "Glitch Power", ST.FLOAT, 0.65),
			_pin("speed", "Glitch Speed", ST.FLOAT, 6.0),
		],
		[_pin("glow", "Glitched Glow", ST.COLOR), _pin("uv_distort", "Torn UV", ST.VEC2)],
		[], C_FX,
		"Cyberpunk horizontal scan-tear displacement + chromatic flash burst for hit effects and terminals!",
		"glitch cyberpunk damage hit flash tear chromatic", true, "SMART FX")

	_reg(d, "fx/molten_lava", "FX: Molten Lava / Magma", "Smart FX",
		[
			_pin("crust_color", "Rock Crust", ST.COLOR, [0.08, 0.07, 0.09, 1.0]),
			_pin("lava_color", "Magma Glow", ST.COLOR, [1.0, 0.36, 0.04, 1.0]),
			_pin("scale", "Crack Scale", ST.FLOAT, 5.5),
			_pin("speed", "Flow Speed", ST.FLOAT, 0.45),
		],
		[
			_pin("albedo", "Surface Color", ST.COLOR),
			_pin("emission", "Lava Glow", ST.COLOR),
			_pin("bump", "3D Crust Height", ST.FLOAT),
		],
		[], C_FX,
		"Cracked dark volcanic crust over flowing HDR molten magma — includes 3D Bump Height relief!",
		"lava magma volcano fire rock cracks molten bump", true, "SMART FX")

	_reg(d, "fx/wind_sway", "FX: Vertex Wind Sway", "Smart FX",
		[
			_pin("strength", "Sway Amount", ST.FLOAT, 0.22),
			_pin("speed", "Wind Speed", ST.FLOAT, 2.4),
			_pin("gust", "Gust Turbulence", ST.FLOAT, 1.5),
		],
		[_pin("vertex_offset", "Vertex Offset", ST.VEC3)],
		[], C_FX,
		"Plug into Vertex Wave / Offset for swaying grass, trees, flags, and cloaks (anchored at the bottom!).",
		"wind sway foliage grass tree flag cloth vertex wave", true, "SMART FX")

	_reg(d, "fx/refract_glass", "FX: Refractive Prism / Ice Glass", "Smart FX",
		[
			_pin("tint", "Glass Tint", ST.COLOR, [0.62, 0.92, 1.0, 1.0]),
			_pin("refract_str", "Refraction", ST.FLOAT, 0.055),
			_pin("chroma", "Rainbow Split", ST.FLOAT, 0.35),
			_pin("frost", "Frost Blur", ST.FLOAT, 0.22),
		],
		[
			_pin("color", "Refracted Color", ST.COLOR),
			_pin("glare", "Prism Glare", ST.COLOR),
			_pin("bump", "Ice Bump", ST.FLOAT),
		],
		[], C_FX,
		"True screen-space refraction with RGB chromatic aberration & frost blur — crystal, diamond, ice & force domes!",
		"glass crystal ice refraction prism chromatic distortion lens screen", true, "SMART FX")

	_reg(d, "fx/depth_foam", "FX: Depth Shore / Contact Foam", "Smart FX",
		[
			_pin("foam_color", "Foam / Rim Color", ST.COLOR, [0.88, 0.98, 1.0, 1.0]),
			_pin("depth_range", "Contact Width", ST.FLOAT, 1.1),
			_pin("edge_noise", "Edge Breakup", ST.FLOAT, 0.45),
			_pin("speed", "Ripple Speed", ST.FLOAT, 1.5),
		],
		[
			_pin("foam_glow", "Contact Glow", ST.COLOR),
			_pin("foam_mask", "Contact Mask", ST.FLOAT),
			_pin("depth_fade", "Depth (0..1)", ST.FLOAT),
		],
		[], C_FX,
		"Reads the real 3D Depth Buffer to highlight where water meets shore or a forcefield touches walls/floors!",
		"depth foam shore intersection contact water shield edge fade", true, "SMART FX")

	_reg(d, "fx/liquid_potion", "FX: Liquid Potion / Fill Tank", "Smart FX",
		[
			_pin("liquid_color", "Liquid Color", ST.COLOR, [0.16, 0.95, 0.48, 1.0]),
			_pin("surface_color", "Meniscus Glow", ST.COLOR, [0.75, 1.0, 0.88, 1.0]),
			_pin("fill", "Fill Level (0..1)", ST.FLOAT, 0.56),
			_pin("wobble", "Slosh Wobble", ST.FLOAT, 0.12),
		],
		[
			_pin("color", "Liquid Albedo", ST.COLOR),
			_pin("emission", "Liquid Glow", ST.COLOR),
			_pin("alpha", "Fill Cutout", ST.FLOAT),
		],
		[], C_FX,
		"Animated RPG potion / fuel / mana tank with adjustable Fill Level, sloshing top surface, meniscus & bubbles!",
		"potion liquid bottle tank fill mana health fluid wobble bubbles", true, "SMART FX")

	_reg(d, "fx/cel_toon", "FX: Anime Cel / Toon Shading", "Smart FX",
		[
			_pin("base_color", "Base Color", ST.COLOR, [0.96, 0.42, 0.34, 1.0]),
			_pin("shadow_tint", "Shadow Tint", ST.COLOR, [0.22, 0.16, 0.38, 1.0]),
			_pin("rim_color", "Rim Accent", ST.COLOR, [0.42, 0.94, 1.0, 1.0]),
			_pin("softness", "Edge Softness", ST.FLOAT, 0.04),
			_pin("specular", "Anime Highlight", ST.FLOAT, 0.65),
		],
		[
			_pin("albedo", "Cel Albedo", ST.COLOR),
			_pin("rim_glow", "Rim Glow", ST.COLOR),
		],
		[], C_FX,
		"True custom light() anime / cel shading! Reacts to real 3D scene lights with crisp 3-band shadows & specular pop.",
		"cel toon anime comic stylized light shading band rim", true, "SMART FX")

	_reg(d, "fx/aurora_nebula", "FX: Cosmic Nebula / Aurora", "Smart FX",
		[
			_pin("color_a", "Deep Space", ST.COLOR, [0.06, 0.03, 0.22, 1.0]),
			_pin("color_b", "Aurora Cyan", ST.COLOR, [0.14, 0.92, 0.96, 1.0]),
			_pin("color_c", "Nebula Pink", ST.COLOR, [0.98, 0.20, 0.66, 1.0]),
			_pin("speed", "Drift Speed", ST.FLOAT, 0.32),
			_pin("stars", "Star Brightness", ST.FLOAT, 1.4),
		],
		[
			_pin("albedo", "Space Base", ST.COLOR),
			_pin("emission", "Cosmic Glow", ST.COLOR),
			_pin("mask", "Cloud Density", ST.FLOAT),
		],
		[], C_FX,
		"Domain-warped cosmic nebula clouds + twinkling starfield — magical artifacts, sky orbs & galaxy weapons!",
		"nebula galaxy cosmos space stars aurora borealis magic artifact", true, "SMART FX")

	_reg(d, "fx/impact_ripple", "FX: Sonar / Pulse Shockwaves", "Smart FX",
		[
			_pin("ring_color", "Pulse Color", ST.COLOR, [0.18, 0.95, 1.0, 1.0]),
			_pin("frequency", "Wave Density", ST.FLOAT, 5.5),
			_pin("speed", "Pulse Speed", ST.FLOAT, 2.8),
			_pin("sharpness", "Ring Sharpness", ST.FLOAT, 7.0),
		],
		[
			_pin("glow", "Wave Glow", ST.COLOR),
			_pin("mask", "Wave Mask", ST.FLOAT),
		],
		[], C_FX,
		"Seamless 3D energy sonar rings sweeping across any mesh — radar pings, shield hits & cyber pulses!",
		"sonar ripple pulse wave shockwave ring scan radar impact", true, "SMART FX")

	_reg(d, "fx/carved_stone", "FX: Carved Rune Stone (3D Bump)", "Smart FX",
		[
			_pin("stone_color", "Stone Color", ST.COLOR, [0.15, 0.17, 0.21, 1.0]),
			_pin("rune_color", "Rune / Crack Glow", ST.COLOR, [0.18, 0.92, 0.88, 1.0]),
			_pin("scale", "Block Scale", ST.FLOAT, 5.0),
			_pin("glow_power", "Rune Pulse", ST.FLOAT, 1.85),
		],
		[
			_pin("albedo", "Stone Albedo", ST.COLOR),
			_pin("rune_glow", "Rune Glow", ST.COLOR),
			_pin("bump", "3D Chisel Bump", ST.FLOAT),
		],
		[], C_FX,
		"Procedural chiseled temple stone with weathered micro-grain, 3D Bump relief, and pulsing arcane fissure glow!",
		"stone rock brick rune temple dungeon wall ancient bump relief", true, "SMART FX")

	# --- 2D SPRITE & SCREEN POST-FX SMART BLOCKS ---
	_reg(d, "fx2d/outline", "2D FX: Crisp Sprite Outline", "2D & Post-FX",
		[
			_pin("outline_color", "Outline Color", ST.COLOR, [0.18, 0.96, 1.0, 1.0]),
			_pin("thickness", "Width (px)", ST.FLOAT, 2.5),
			_pin("pulse", "Glow Pulse", ST.FLOAT, 0.25),
		],
		[_pin("color", "Outlined RGB", ST.COLOR), _pin("alpha", "Outlined Alpha", ST.FLOAT)],
		[], C_FX,
		"8-direction crisp silhouette outline around any 2D Sprite2D or UI icon!",
		"2d sprite outline stroke border highlight selection glow", true, "2D FX")

	_reg(d, "fx2d/holo_foil", "2D FX: Rainbow Holo Card Foil", "2D & Post-FX",
		[
			_pin("speed", "Shimmer Speed", ST.FLOAT, 1.6),
			_pin("strength", "Foil Power", ST.FLOAT, 0.65),
			_pin("density", "Rainbow Bands", ST.FLOAT, 3.5),
		],
		[_pin("color", "Foil RGB", ST.COLOR), _pin("alpha", "Sprite Alpha", ST.FLOAT)],
		[], C_FX,
		"Collectible card game holographic rainbow foil shimmer over any 2D sprite!",
		"2d sprite foil card holo rainbow balatro pokemon sheen", true, "2D FX")

	_reg(d, "fx2d/dissolve", "2D FX: Sprite Fire Dissolve", "2D & Post-FX",
		[
			_pin("progress", "Dissolve (0..1)", ST.FLOAT, 0.38),
			_pin("scale", "Noise Scale", ST.FLOAT, 7.0),
			_pin("edge_color", "Burn Edge", ST.COLOR, [1.0, 0.44, 0.08, 1.0]),
			_pin("edge_width", "Edge Width", ST.FLOAT, 0.10),
		],
		[_pin("color", "Burned RGB", ST.COLOR), _pin("alpha", "Cutout Alpha", ST.FLOAT)],
		[], C_FX,
		"Burns away any 2D Sprite2D cleanly while preserving its original silhouette & texture!",
		"2d sprite dissolve burn fire fade death cutout", true, "2D FX")

	_reg(d, "post/crt_retro", "Post-FX: Retro CRT + Chromatic", "2D & Post-FX",
		[
			_pin("scanlines", "Scanline Power", ST.FLOAT, 0.28),
			_pin("chroma", "RGB Split", ST.FLOAT, 0.004),
			_pin("vignette", "Corner Darken", ST.FLOAT, 0.42),
			_pin("curvature", "Screen Curve", ST.FLOAT, 0.14),
		],
		[_pin("color", "CRT Screen", ST.COLOR)],
		[], C_FX,
		"Full-screen arcade CRT monitor effect: barrel curvature, RGB chromatic aberration, scanlines & vignette!",
		"postfx crt retro tv monitor scanlines chromatic aberration screen", true, "POST-FX")

	_reg(d, "post/night_vision", "Post-FX: Tactical Night Vision", "2D & Post-FX",
		[
			_pin("tint", "NVG Color", ST.COLOR, [0.16, 1.0, 0.34, 1.0]),
			_pin("gain", "Brightness Boost", ST.FLOAT, 1.75),
			_pin("grain", "Film Grain", ST.FLOAT, 0.14),
			_pin("vignette", "Goggle Vignette", ST.FLOAT, 0.65),
		],
		[_pin("color", "NVG Screen", ST.COLOR)],
		[], C_FX,
		"Tactical night-vision goggles post-process with luminance amplification, moving film noise & goggle vignette!",
		"postfx night vision nvg military thermal grain vignette green", true, "POST-FX")

	_reg(d, "post/pixel_mosaic", "Post-FX: Retro Pixel Art Screen", "2D & Post-FX",
		[
			_pin("pixel_res", "Virtual Height (px)", ST.FLOAT, 180.0),
			_pin("color_steps", "Color Levels", ST.FLOAT, 8.0),
		],
		[_pin("color", "Pixelated Screen", ST.COLOR)],
		[], C_FX,
		"Turns any 3D game into crisp PS1 / GameBoy retro pixel art with quantized color bands!",
		"postfx pixel art mosaic ps1 retro posterize dither screen", true, "POST-FX")

	# --- PROCEDURAL PATTERNS & NOISE ---
	_reg(d, "pat/noise", "Pattern: Smooth Noise", "Patterns & Noise",
		[
			_pin("uv", "UV", ST.VEC2, [0.0, 0.0]),
			_pin("scale", "Scale", ST.FLOAT, 6.0),
			_pin("speed", "Animate Speed", ST.FLOAT, 0.4),
		],
		[_pin("value", "Noise (0..1)", ST.FLOAT)], [], C_PAT,
		"Smooth organic cloud/fog noise (0..1) — zero textures needed!",
		"noise clouds perlin organic procedural pattern")

	_reg(d, "pat/voronoi", "Pattern: Voronoi Energy Cells", "Patterns & Noise",
		[
			_pin("uv", "UV", ST.VEC2, [0.0, 0.0]),
			_pin("scale", "Cell Scale", ST.FLOAT, 6.0),
			_pin("speed", "Flow Speed", ST.FLOAT, 0.6),
		],
		[_pin("edges", "Cell Edges", ST.FLOAT), _pin("cells", "Cell Centers", ST.FLOAT)], [], C_PAT,
		"Cellular Voronoi pattern — ideal for energy shields, water caustics, and alien scales!",
		"voronoi cells shield caustics hex plasma pattern")

	_reg(d, "pat/checker", "Pattern: Checkerboard", "Patterns & Noise",
		[_pin("uv", "UV", ST.VEC2, [0.0, 0.0]), _pin("scale", "Tiles", ST.FLOAT, 8.0)],
		[_pin("mask", "Checker (0/1)", ST.FLOAT)], [], C_PAT,
		"Crisp black & white checkerboard pattern for prototyping floors and walls.",
		"checker tiles prototype pattern")

	_reg(d, "pat/stripes", "Pattern: Moving Stripes", "Patterns & Noise",
		[_pin("uv", "UV", ST.VEC2, [0.0, 0.0]), _pin("count", "Stripe Count", ST.FLOAT, 14.0), _pin("speed", "Scroll Speed", ST.FLOAT, 1.5)],
		[_pin("mask", "Stripes (0..1)", ST.FLOAT)], [], C_PAT,
		"Animated glowing stripes / scanlines moving across UV.y.",
		"stripes bars scanlines lines scroll")

	_reg(d, "pat/fbm", "Pattern: FBM Cloud / Plasma", "Patterns & Noise",
		[
			_pin("uv", "UV", ST.VEC2, [0.0, 0.0]),
			_pin("scale", "Scale", ST.FLOAT, 5.0),
			_pin("speed", "Flow Speed", ST.FLOAT, 0.5),
		],
		[_pin("value", "FBM (0..1)", ST.FLOAT)], [], C_PAT,
		"Rich 4-octave fractal noise (clouds, smoke, marble, lava, fire) — zero textures needed!",
		"fbm fractal clouds smoke plasma marble noise procedural")

	_reg(d, "pat/hex_grid", "Pattern: Honeycomb Hex Grid", "Patterns & Noise",
		[
			_pin("uv", "UV", ST.VEC2, [0.0, 0.0]),
			_pin("scale", "Hex Scale", ST.FLOAT, 8.0),
			_pin("line_width", "Border Width", ST.FLOAT, 0.08),
		],
		[_pin("edges", "Hex Borders", ST.FLOAT), _pin("cells", "Hex Pulse", ST.FLOAT)], [], C_PAT,
		"Crisp procedural hexagonal honeycomb grid — iconic for sci-fi energy shields, visors & cyber panels!",
		"hex hexagon honeycomb grid shield sci-fi cells pattern")

	_reg(d, "pat/radial_grad", "Pattern: Radial Circle Glow", "Patterns & Noise",
		[
			_pin("uv", "UV", ST.VEC2, [0.0, 0.0]),
			_pin("radius", "Radius", ST.FLOAT, 0.45),
			_pin("softness", "Soft Edge", ST.FLOAT, 0.25),
		],
		[_pin("mask", "Circle (0..1)", ST.FLOAT)], [], C_PAT,
		"Smooth circular falloff from UV center (0.5, 0.5) — great for portals, halos & decals!",
		"radial circle gradient orb mask vignette center")

	_reg(d, "pat/gradient_linear", "Pattern: Linear Gradient", "Patterns & Noise",
		[
			_pin("uv", "UV", ST.VEC2, [0.0, 0.0]),
			_pin("angle", "Angle (Deg)", ST.FLOAT, 90.0),
		],
		[_pin("value", "Gradient (0..1)", ST.FLOAT)], [], C_PAT,
		"Clean directional 0..1 ramp rotated by any angle.",
		"gradient linear ramp vertical horizontal fade")

	# --- COLORS & BLENDING ---
	_reg(d, "val/color", "Color Constant", "Colors & Blending",
		[], [_pin("color", "Color", ST.COLOR)],
		[_prop("color", "Pick Color", "color", [0.22, 0.88, 1.0, 1.0])], C_COL,
		"A single color picked with the visual color picker.", "color rgb constant tint")

	_reg(d, "col/mix", "Blend 2 Colors (Mix)", "Colors & Blending",
		[
			_pin("a", "Color A", ST.COLOR, [0.08, 0.14, 0.30, 1.0]),
			_pin("b", "Color B", ST.COLOR, [0.22, 0.94, 1.0, 1.0]),
			_pin("t", "Blend (0..1)", ST.FLOAT, 0.5),
		],
		[_pin("color", "Blended", ST.COLOR)], [], C_COL,
		"Blends smoothly between Color A and Color B using a 0..1 mask (like Noise or Fresnel!).",
		"mix blend lerp gradient two colors")

	_reg(d, "col/brightness", "Boost Glow (Multiply)", "Colors & Blending",
		[_pin("color", "Color", ST.COLOR, [0.22, 0.92, 1.0, 1.0]), _pin("amount", "Multiplier", ST.FLOAT, 2.5)],
		[_pin("color", "HDR Color", ST.COLOR)], [], C_COL,
		"Multiplies a color above 1.0 to make it bloom brightly when plugged into Emission!",
		"brightness glow hdr multiply intensity bloom")

	_reg(d, "col/ramp3", "Color Ramp (3-Stop Gradient)", "Colors & Blending",
		[
			_pin("t", "Factor (0..1)", ST.FLOAT, 0.5),
			_pin("low", "Low (0.0)", ST.COLOR, [0.06, 0.04, 0.16, 1.0]),
			_pin("mid", "Mid", ST.COLOR, [0.95, 0.30, 0.12, 1.0]),
			_pin("high", "High (1.0)", ST.COLOR, [1.0, 0.95, 0.55, 1.0]),
			_pin("mid_pos", "Mid Pos", ST.FLOAT, 0.5),
		],
		[_pin("color", "Ramp Color", ST.COLOR)], [], C_COL,
		"Blender-style 3-stop Color Ramp: turns any grayscale noise or mask into rich stylized color gradients!",
		"color ramp gradient 3 stop palette fire plasma stylized")

	_reg(d, "col/hsv_shift", "Hue / Saturation Shift", "Colors & Blending",
		[
			_pin("color", "Color", ST.COLOR, [0.22, 0.88, 1.0, 1.0]),
			_pin("hue", "Hue Shift", ST.FLOAT, 0.25),
			_pin("sat", "Saturation", ST.FLOAT, 1.0),
		],
		[_pin("color", "Shifted Color", ST.COLOR)], [], C_COL,
		"Rotates a color around the rainbow wheel (animate Hue with Time for instant RGB gaming glow!).",
		"hue saturation hsv rainbow color shift rgb")

	_reg(d, "tex/sample", "Sample Texture 2D", "Colors & Blending",
		[
			_pin("tex", "Texture Param", ST.TEX2D),
			_pin("uv", "UV", ST.VEC2, [0.0, 0.0]),
		],
		[_pin("color", "RGB Color", ST.COLOR), _pin("alpha", "Alpha", ST.FLOAT)], [], C_COL,
		"Samples a sampler2D Shader Parameter (add a sampler2D in the left Parameters panel!) at any UV.",
		"texture sample image sprite albedo map sampler2d")

	_reg(d, "tex/triplanar", "Triplanar Texture (No UV Stretch!)", "Colors & Blending",
		[
			_pin("tex", "Texture Param", ST.TEX2D),
			_pin("scale", "World Scale", ST.FLOAT, 0.5),
			_pin("sharpness", "Blend Sharpness", ST.FLOAT, 4.0),
		],
		[_pin("color", "RGB Color", ST.COLOR)], [], C_COL,
		"Projects any 2D texture seamlessly onto 3D walls, cliffs & floors from X/Y/Z with zero UV stretching!",
		"triplanar texture world terrain rock cliff wall uv free", true, "SMART FX")

	_reg(d, "tex/sprite_sample", "Sample 2D Sprite (TEXTURE)", "2D & Post-FX",
		[_pin("uv", "UV", ST.VEC2, [0.0, 0.0])],
		[_pin("color", "Sprite RGB", ST.COLOR), _pin("alpha", "Sprite Alpha", ST.FLOAT)], [], C_COL,
		"Reads the native Sprite2D / TextureRect TEXTURE in 2D CanvasItem shaders!",
		"2d sprite texture sample canvas_item icon")

	_reg(d, "tex/screen_sample", "Sample Screen Behind (SCREEN_TEXTURE)", "2D & Post-FX",
		[_pin("uv", "Screen UV", ST.VEC2, [0.0, 0.0]), _pin("blur_lod", "Blur Mip (0..4)", ST.FLOAT, 0.0)],
		[_pin("color", "Screen RGB", ST.COLOR)], [], C_COL,
		"Samples the rendered screen behind this material/overlay (for custom glass, heat haze & post-FX!).",
		"screen texture background blur refract postfx sample")

	# --- UV & INPUTS ---
	_reg(d, "in/uv", "UV Coordinates", "UV & Inputs",
		[], [_pin("uv", "UV", ST.VEC2)], [], C_UV,
		"Default mesh texture coordinates (0..1 across the surface).", "uv coordinates texture")
	_reg(d, "in/uv_scroll", "UV: Scroll / Pan", "UV & Inputs",
		[_pin("uv", "UV", ST.VEC2, [0.0, 0.0]), _pin("speed_x", "Speed X", ST.FLOAT, 0.3), _pin("speed_y", "Speed Y", ST.FLOAT, 0.5)],
		[_pin("uv", "Scrolled UV", ST.VEC2)], [], C_UV,
		"Continuously scrolls UV coordinates over TIME for moving water, lava, or shields.", "uv scroll pan animate move")
	_reg(d, "in/uv_tile", "UV: Tile & Scale", "UV & Inputs",
		[_pin("uv", "UV", ST.VEC2, [0.0, 0.0]), _pin("tile_x", "Repeat X", ST.FLOAT, 3.0), _pin("tile_y", "Repeat Y", ST.FLOAT, 3.0)],
		[_pin("uv", "Tiled UV", ST.VEC2)], [], C_UV,
		"Repeats a pattern or texture N times across the mesh.", "uv tile repeat scale")
	_reg(d, "in/time", "Time (Seconds)", "UV & Inputs",
		[_pin("speed", "Speed", ST.FLOAT, 1.0)], [_pin("time", "Time", ST.FLOAT)], [], C_UV,
		"Elapsed seconds multiplied by Speed — drives animations and waves.", "time clock animate seconds")
	_reg(d, "in/fresnel", "Edge Angle (Fresnel)", "UV & Inputs",
		[_pin("power", "Sharpness", ST.FLOAT, 3.0)], [_pin("mask", "Edge (0..1)", ST.FLOAT)], [], C_UV,
		"Outputs 1.0 at silhouette edges and 0.0 facing the camera.", "fresnel rim edge angle view")
	_reg(d, "in/world_pos", "World Position (3D)", "UV & Inputs",
		[], [_pin("pos", "World XYZ", ST.VEC3)], [], C_UV,
		"Pixel position in 3D world space — great for height gradients and triplanar effects.", "world position 3d height")

	_reg(d, "in/local_pos", "Local Mesh Position", "UV & Inputs",
		[], [_pin("pos", "Local XYZ", ST.VEC3), _pin("height", "Height (Y 0..1)", ST.FLOAT)], [], C_UV,
		"Position relative to the mesh center — great for bottom-to-top color gradients & anchors!",
		"local position vertex height y gradient mesh")

	_reg(d, "in/normal_world", "World Normal / Top-Up Mask", "UV & Inputs",
		[_pin("sharpness", "Top Sharpness", ST.FLOAT, 4.0), _pin("offset", "Coverage", ST.FLOAT, 0.35)],
		[_pin("top_mask", "Facing Up (0..1)", ST.FLOAT), _pin("normal", "World Normal", ST.VEC3)], [], C_UV,
		"Outputs 1.0 on upward-facing surfaces — instant Snow, Moss, Sand or Dust on any rock or building!",
		"normal world up top snow moss dust slope mask")

	_reg(d, "uv/polar", "UV: Polar / Radial Coords", "UV & Inputs",
		[_pin("uv", "UV", ST.VEC2, [0.0, 0.0]), _pin("zoom", "Radial Scale", ST.FLOAT, 1.0), _pin("repeat", "Angle Repeat", ST.FLOAT, 1.0)],
		[_pin("polar_uv", "Polar UV", ST.VEC2)], [], C_UV,
		"Converts flat UV into circular Polar (radius, angle) coordinates for portals, shockwaves & rings!",
		"uv polar radial spiral portal shockwave")

	_reg(d, "uv/twirl", "UV: Spiral Twirl", "UV & Inputs",
		[_pin("uv", "UV", ST.VEC2, [0.0, 0.0]), _pin("strength", "Twist", ST.FLOAT, 4.0), _pin("speed", "Spin Speed", ST.FLOAT, 1.0)],
		[_pin("uv", "Twirled UV", ST.VEC2)], [], C_UV,
		"Swirls UV coordinates into a spinning vortex around the center!",
		"uv twirl swirl twist vortex rotate spin")

	_reg(d, "uv/pixelate", "UV: Pixelate / Mosaic", "UV & Inputs",
		[_pin("uv", "UV", ST.VEC2, [0.0, 0.0]), _pin("pixels", "Pixel Grid", ST.FLOAT, 24.0)],
		[_pin("uv", "Pixel UV", ST.VEC2)], [], C_UV,
		"Snaps UV coordinates to a chunky retro pixel grid!",
		"uv pixelate retro mosaic 8bit pixel")

	_reg(d, "uv/rotate", "UV: Rotate (Degrees)", "UV & Inputs",
		[_pin("uv", "UV", ST.VEC2, [0.0, 0.0]), _pin("angle", "Angle (Deg)", ST.FLOAT, 45.0), _pin("speed", "Spin Speed", ST.FLOAT, 0.0)],
		[_pin("uv", "Rotated UV", ST.VEC2)], [], C_UV,
		"Rotates UV coordinates around the center (0.5, 0.5) by Angle + animated Spin Speed.",
		"uv rotate spin angle degrees turn")

	_reg(d, "in/vertex_color", "Vertex Color (Mesh / 2D Tint)", "UV & Inputs",
		[], [_pin("color", "Vertex RGB", ST.COLOR), _pin("alpha", "Vertex Alpha", ST.FLOAT)], [], C_UV,
		"Reads painted Vertex Colors from Blender (great for blending grass/mud/damage masks!) or 2D modulate.",
		"vertex color paint mask blender terrain tint modulate")

	_reg(d, "in/view_dir", "View Direction (Camera Ray)", "UV & Inputs",
		[], [_pin("dir", "View XYZ", ST.VEC3)], [], C_UV,
		"Normalized direction from the pixel toward the camera (VIEW).",
		"view camera direction ray vector")

	_reg(d, "in/screen_uv", "Screen UV (0..1)", "UV & Inputs",
		[], [_pin("uv", "Screen UV", ST.VEC2)], [], C_UV,
		"Pixel position across the game screen (0..1) — essential for Post-FX & screen-space masks!",
		"screen uv viewport postfx coordinates")

	# --- PARAMETERS (Shader Uniforms -> Godot Inspector!) ---
	_reg(d, "in/uniform", "Get Shader Parameter", "Parameters",
		[], [_pin("value", "Value", ST.ANY)],
		[_prop("uniform_name", "Parameter", "uniform_ref", "")], C_PAR,
		"Reads a Shader Parameter (uniform) so you can tweak it live in Godot's Material Inspector!",
		"uniform parameter slider inspector property")

	# --- MATH ---
	_reg(d, "val/float", "Number (Float)", "Math",
		[], [_pin("value", "Value", ST.FLOAT)], [_prop("value", "Value", "float", 0.5)], C_MATH,
		"Constant decimal number.", "float number value constant")
	_reg(d, "val/vec3", "Make 3D Vector", "Math",
		[_pin("x", "X", ST.FLOAT, 0.0), _pin("y", "Y", ST.FLOAT, 0.0), _pin("z", "Z", ST.FLOAT, 0.0)],
		[_pin("vec", "Vec3", ST.VEC3)], [], C_MATH,
		"Builds a 3D Vector (great for Vertex Offset!).", "vec3 vector xyz make")
	_reg(d, "math/add", "Add (+)", "Math",
		[_pin("a", "A", ST.ANY, 0.0), _pin("b", "B", ST.ANY, 0.0)], [_pin("out", "Result", ST.ANY)], [], C_MATH,
		"Adds two numbers, vectors, or colors together (great for stacking glow effects!).", "add plus combine sum +")
	_reg(d, "math/sub", "Subtract (-)", "Math",
		[_pin("a", "A", ST.ANY, 0.0), _pin("b", "B", ST.ANY, 0.0)], [_pin("out", "Result", ST.ANY)], [], C_MATH,
		"Subtracts A - B.", "subtract minus -")
	_reg(d, "math/mul", "Multiply (*)", "Math",
		[_pin("a", "A", ST.ANY, 1.0), _pin("b", "B", ST.ANY, 1.0)], [_pin("out", "Result", ST.ANY)], [], C_MATH,
		"Multiplies two values (great for masking colors with Noise or Fresnel!).", "multiply mask scale *")
	_reg(d, "math/sin", "Smooth Wave (Sin 0..1)", "Math",
		[_pin("x", "Input", ST.FLOAT, 0.0)], [_pin("out", "Wave (0..1)", ST.FLOAT)], [], C_MATH,
		"Outputs a friendly 0..1 sine wave (already remapped from -1..1 for easy pulsing!).", "sin wave oscillate pulse")
	_reg(d, "math/smoothstep", "Contrast / Edge (Smoothstep)", "Math",
		[_pin("x", "Value", ST.FLOAT, 0.5), _pin("edge0", "Low", ST.FLOAT, 0.2), _pin("edge1", "High", ST.FLOAT, 0.8)],
		[_pin("out", "Result", ST.FLOAT)], [], C_MATH,
		"Sharpens or softens a 0..1 mask between Low and High thresholds.", "smoothstep contrast sharpen mask threshold")
	_reg(d, "math/power", "Contrast Curve (Power)", "Math",
		[_pin("base", "Value", ST.FLOAT, 0.5), _pin("exp", "Power", ST.FLOAT, 2.0)],
		[_pin("out", "Result", ST.FLOAT)], [], C_MATH,
		"Curves a 0..1 value (higher Power makes highlights tighter).", "power pow exponent curve")
	_reg(d, "math/one_minus", "Invert (1 - X)", "Math",
		[_pin("x", "Value", ST.FLOAT, 0.5)], [_pin("out", "1 - X", ST.FLOAT)], [], C_MATH,
		"Flips a 0..1 mask (white becomes black, black becomes white).", "invert one minus flip mask")
	_reg(d, "math/clamp", "Keep In 0..1 (Clamp)", "Math",
		[_pin("x", "Value", ST.FLOAT, 0.5), _pin("lo", "Min", ST.FLOAT, 0.0), _pin("hi", "Max", ST.FLOAT, 1.0)],
		[_pin("out", "Clamped", ST.FLOAT)], [], C_MATH,
		"Clamps a number safely between Min and Max.", "clamp saturate limit range")

	_reg(d, "math/remap", "Remap Range (Map Range)", "Math",
		[
			_pin("x", "Value", ST.FLOAT, 0.5),
			_pin("in_min", "In Min", ST.FLOAT, 0.0),
			_pin("in_max", "In Max", ST.FLOAT, 1.0),
			_pin("out_min", "Out Min", ST.FLOAT, 0.0),
			_pin("out_max", "Out Max", ST.FLOAT, 2.0),
		],
		[_pin("out", "Remapped", ST.FLOAT)], [], C_MATH,
		"Blender-style Map Range: converts a value smoothly from one numeric range to another!",
		"remap map range rescale convert fit")

	_reg(d, "math/step", "Hard Cutout (Step)", "Math",
		[_pin("edge", "Threshold", ST.FLOAT, 0.5), _pin("x", "Value", ST.FLOAT, 0.5)],
		[_pin("out", "0 or 1", ST.FLOAT)], [], C_MATH,
		"Returns sharp 0.0 below Threshold and 1.0 above — crisp toon/stencil masks!",
		"step threshold cutoff hard edge binary mask")

	_reg(d, "math/abs", "Mirror / Positive (Abs)", "Math",
		[_pin("x", "Value", ST.FLOAT, 0.0)],
		[_pin("out", "|X|", ST.FLOAT)], [], C_MATH,
		"Turns negative numbers positive (great for symmetric waves & center bands).",
		"abs absolute positive mirror")

	_reg(d, "math/div", "Divide (/)", "Math",
		[_pin("a", "A", ST.ANY, 1.0), _pin("b", "B", ST.ANY, 2.0)], [_pin("out", "Result", ST.ANY)], [], C_MATH,
		"Safely divides A / B (protected from division by zero).", "divide ratio /")
	_reg(d, "math/fract", "Repeat Decimal (Fract)", "Math",
		[_pin("x", "Value", ST.ANY, 0.5)], [_pin("out", "Fract (0..1)", ST.ANY)], [], C_MATH,
		"Keeps only the fractional 0..1 part — ideal for repeating sawtooth waves & tiling!", "fract repeat tile wrap decimal")
	_reg(d, "math/floor", "Step Down (Floor)", "Math",
		[_pin("x", "Value", ST.ANY, 0.5)], [_pin("out", "Floor", ST.ANY)], [], C_MATH,
		"Rounds down to the nearest whole number (posterize / grid cells!).", "floor quantize step grid")
	_reg(d, "math/ceil", "Step Up (Ceil)", "Math",
		[_pin("x", "Value", ST.ANY, 0.5)], [_pin("out", "Ceil", ST.ANY)], [], C_MATH,
		"Rounds up to the nearest whole number.", "ceil round up")
	_reg(d, "math/mod", "Modulo / Wrap (Mod)", "Math",
		[_pin("a", "Value", ST.FLOAT, 1.5), _pin("b", "Period", ST.FLOAT, 1.0)], [_pin("out", "Mod", ST.FLOAT)], [], C_MATH,
		"Wraps a number repeatedly between 0 and Period.", "mod modulo wrap repeat")
	_reg(d, "math/min", "Minimum (Min)", "Math",
		[_pin("a", "A", ST.ANY, 0.0), _pin("b", "B", ST.ANY, 1.0)], [_pin("out", "Min", ST.ANY)], [], C_MATH,
		"Outputs the smaller of A and B.", "min minimum lower")
	_reg(d, "math/max", "Maximum (Max)", "Math",
		[_pin("a", "A", ST.ANY, 0.0), _pin("b", "B", ST.ANY, 1.0)], [_pin("out", "Max", ST.ANY)], [], C_MATH,
		"Outputs the larger of A and B.", "max maximum higher")
	_reg(d, "math/cos", "Smooth Wave (Cos 0..1)", "Math",
		[_pin("x", "Input", ST.FLOAT, 0.0)], [_pin("out", "Wave (0..1)", ST.FLOAT)], [], C_MATH,
		"Outputs a friendly 0..1 cosine wave (90 degrees offset from Sin).", "cos cosine wave oscillate")
	_reg(d, "math/sqrt", "Square Root (Sqrt)", "Math",
		[_pin("x", "Value", ST.FLOAT, 1.0)], [_pin("out", "Sqrt", ST.FLOAT)], [], C_MATH,
		"Safe square root of max(0, X).", "sqrt root curve")
	_reg(d, "math/atan2", "Angle (Atan2)", "Math",
		[_pin("y", "Y", ST.FLOAT, 0.0), _pin("x", "X", ST.FLOAT, 1.0)], [_pin("out", "Radians", ST.FLOAT)], [], C_MATH,
		"Computes radial angle in radians from Y and X.", "atan2 angle radial spiral")
	_reg(d, "math/mix_num", "Blend Numbers (Lerp)", "Math",
		[_pin("a", "From", ST.ANY, 0.0), _pin("b", "To", ST.ANY, 1.0), _pin("t", "Factor (0..1)", ST.FLOAT, 0.5)],
		[_pin("out", "Blended", ST.ANY)], [], C_MATH,
		"Blends smoothly between any two numbers or vectors by Factor (0..1).", "lerp mix blend interpolate")

	# --- VECTORS (Complete GLSL Vector Toolkit!) ---
	_reg(d, "vec/dot", "Dot Product", "Vectors",
		[_pin("a", "A", ST.VEC3, [0.0, 1.0, 0.0]), _pin("b", "B", ST.VEC3, [0.0, 1.0, 0.0])],
		[_pin("out", "Dot", ST.FLOAT)], [], C_MATH,
		"Dot product of two 3D vectors (classic lighting & angle alignment!).", "dot product angle normal light")
	_reg(d, "vec/cross", "Cross Product", "Vectors",
		[_pin("a", "A", ST.VEC3, [1.0, 0.0, 0.0]), _pin("b", "B", ST.VEC3, [0.0, 1.0, 0.0])],
		[_pin("out", "Cross", ST.VEC3)], [], C_MATH,
		"Perpendicular 3D vector to both A and B.", "cross product perpendicular normal")
	_reg(d, "vec/normalize", "Normalize Vector", "Vectors",
		[_pin("v", "Vector", ST.VEC3, [0.0, 1.0, 0.0])], [_pin("out", "Unit Vec", ST.VEC3)], [], C_MATH,
		"Scales a 3D vector to exact length 1.0.", "normalize unit direction vector")
	_reg(d, "vec/length", "Vector Length", "Vectors",
		[_pin("v", "Vector", ST.VEC3, [1.0, 0.0, 0.0])], [_pin("out", "Length", ST.FLOAT)], [], C_MATH,
		"Measures the length / distance from origin of a vector.", "length magnitude radius distance")
	_reg(d, "vec/distance", "Distance Between 2 Points", "Vectors",
		[_pin("a", "Point A", ST.VEC3, [0.0, 0.0, 0.0]), _pin("b", "Point B", ST.VEC3, [1.0, 0.0, 0.0])],
		[_pin("out", "Distance", ST.FLOAT)], [], C_MATH,
		"Measures Euclidean distance between A and B.", "distance range radius sphere")
	_reg(d, "vec/split3", "Split Vec3 / RGB (X, Y, Z)", "Vectors",
		[_pin("v", "Vec3 / Color", ST.VEC3, [1.0, 0.5, 0.2])],
		[_pin("x", "X / R", ST.FLOAT), _pin("y", "Y / G", ST.FLOAT), _pin("z", "Z / B", ST.FLOAT)], [], C_MATH,
		"Splits a 3D Vector or Color into individual R/G/B or X/Y/Z channels!", "split break separate rgb xyz channel")
	_reg(d, "vec/make2", "Make UV / Vec2 (X, Y)", "Vectors",
		[_pin("x", "X / U", ST.FLOAT, 0.0), _pin("y", "Y / V", ST.FLOAT, 0.0)],
		[_pin("vec", "Vec2", ST.VEC2)], [], C_MATH,
		"Combines X and Y floats into a 2D UV coordinate.", "make vec2 uv combine")
	_reg(d, "vec/split2", "Split UV / Vec2 (X, Y)", "Vectors",
		[_pin("v", "Vec2 / UV", ST.VEC2, [0.0, 0.0])],
		[_pin("x", "X / U", ST.FLOAT), _pin("y", "Y / V", ST.FLOAT)], [], C_MATH,
		"Splits a UV or Vec2 into separate X and Y floats.", "split break separate uv xy")

	# --- ROUTING & PRO ---
	_reg(d, "util/reroute", "• Reroute", "Output & Routing",
		[_pin("in", "", ST.ANY, 0.0)], [_pin("out", "", ST.ANY)], [], C_UTIL,
		"Clean pass-through dot to bend and organize long wires without spaghetti!", "reroute dot bend wire clean")
	_reg(d, "util/glsl_expr", "Pro: Custom GLSL Expression", "Output & Routing",
		[_pin("a", "a", ST.ANY, 0.0), _pin("b", "b", ST.ANY, 0.0)], [_pin("out", "Result", ST.ANY)],
		[_prop("code", "GLSL Expr", "string", "a + b")], C_UTIL,
		"Pro escape hatch: write any inline Godot GLSL expression using {a} and {b}.", "glsl code raw custom expression", false)

	_defs = d

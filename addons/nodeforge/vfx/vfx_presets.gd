@tool
extends RefCounted
## 10 Instant 1-Click AAA 3D Particle VFX Presets for NodeForge Particle VFX Studio.

const VfxModel = preload("res://addons/nodeforge/vfx/vfx_model.gd")

static func list_presets() -> Array:
	return [
		{"id": "portal_sparks",    "title": "★ Cyber Portal Vortex Sparks",    "default_name": "portal_sparks_vfx"},
		{"id": "energy_explosion", "title": "★ Sci-Fi Energy Explosion (Burst)", "default_name": "energy_explosion_vfx"},
		{"id": "campfire_embers",  "title": "★ Campfire / Torch Embers",       "default_name": "campfire_embers_vfx"},
		{"id": "level_up_pillar",  "title": "★ Level-Up Golden Ring Pillar",   "default_name": "level_up_vfx"},
		{"id": "loot_pop_burst",   "title": "★ Loot Pickup Pop (Burst)",       "default_name": "loot_pop_vfx"},
		{"id": "hit_sparks",       "title": "★ Hit Impact / Metal Sparks",     "default_name": "hit_sparks_vfx"},
		{"id": "mystic_aura",      "title": "★ Mystic Floating Crystals",      "default_name": "mystic_aura_vfx"},
		{"id": "toxic_bubbles",    "title": "★ Poison / Acid Bubbles",         "default_name": "toxic_bubbles_vfx"},
		{"id": "snow_ash",         "title": "★ Snowfall / Floating Ash",       "default_name": "snow_ash_vfx"},
		{"id": "dash_trail",       "title": "★ Cyber Dash / Speed Trail",      "default_name": "dash_trail_vfx"},
	]

static func create_preset(preset_id: String, custom_name: String = "") -> RefCounted:
	var m = load("res://addons/nodeforge/vfx/vfx_model.gd").new()
	var nm := custom_name if not custom_name.is_empty() else (preset_id + "_vfx")
	var snake := VfxModel.sanitize_name(nm)
	m.vfx_name = snake
	m.source_path = "res://vfx/%s.nfv.json" % snake
	m.output_path = "res://vfx/%s.tscn" % snake

	match preset_id:
		"portal_sparks":
			m.apply_dict({
				"vfx_name": snake, "output_path": m.output_path,
				"amount": 110, "lifetime": 1.6, "one_shot": false, "explosiveness": 0.0,
				"emission_shape": "ring", "emission_radius": 1.25,
				"direction": [0.0, 1.0, 0.0], "spread": 28.0, "speed_min": 0.9, "speed_max": 2.4,
				"gravity_y": 0.35, "damping": 0.25, "orbit_vel": 3.4,
				"size_start": 0.16, "size_end": 0.01, "particle_shape": "spark",
				"color_start": [0.35, 0.96, 1.0, 1.0],
				"color_mid":   [0.62, 0.22, 1.0, 0.95],
				"color_end":   [0.98, 0.20, 0.72, 0.0],
				"glow_energy": 3.8, "additive_blend": true,
			})
		"energy_explosion":
			m.apply_dict({
				"vfx_name": snake, "output_path": m.output_path,
				"amount": 140, "lifetime": 0.95, "one_shot": true, "explosiveness": 0.94,
				"emission_shape": "sphere", "emission_radius": 0.25,
				"direction": [0.0, 1.0, 0.0], "spread": 180.0, "speed_min": 3.2, "speed_max": 7.5,
				"gravity_y": -3.2, "damping": 2.6, "orbit_vel": 0.0,
				"size_start": 0.26, "size_end": 0.01, "particle_shape": "spark",
				"color_start": [1.0, 0.98, 0.72, 1.0],
				"color_mid":   [0.20, 0.92, 1.0, 0.95],
				"color_end":   [0.35, 0.14, 1.0, 0.0],
				"glow_energy": 4.4, "additive_blend": true,
			})
		"campfire_embers":
			m.apply_dict({
				"vfx_name": snake, "output_path": m.output_path,
				"amount": 95, "lifetime": 1.85, "one_shot": false, "explosiveness": 0.0,
				"emission_shape": "sphere", "emission_radius": 0.45,
				"direction": [0.0, 1.0, 0.0], "spread": 24.0, "speed_min": 1.4, "speed_max": 3.2,
				"gravity_y": 0.6, "damping": 0.4, "orbit_vel": 0.8,
				"size_start": 0.24, "size_end": 0.02, "particle_shape": "orb",
				"color_start": [1.0, 0.94, 0.42, 1.0],
				"color_mid":   [1.0, 0.36, 0.04, 0.90],
				"color_end":   [0.35, 0.06, 0.02, 0.0],
				"glow_energy": 3.6, "additive_blend": true,
			})
		"level_up_pillar":
			m.apply_dict({
				"vfx_name": snake, "output_path": m.output_path,
				"amount": 120, "lifetime": 1.5, "one_shot": false, "explosiveness": 0.08,
				"emission_shape": "ring", "emission_radius": 1.0,
				"direction": [0.0, 1.0, 0.0], "spread": 10.0, "speed_min": 2.2, "speed_max": 4.2,
				"gravity_y": 0.5, "damping": 0.2, "orbit_vel": 2.8,
				"size_start": 0.18, "size_end": 0.02, "particle_shape": "diamond",
				"color_start": [1.0, 0.96, 0.50, 1.0],
				"color_mid":   [1.0, 0.72, 0.14, 0.95],
				"color_end":   [0.30, 0.96, 0.78, 0.0],
				"glow_energy": 4.0, "additive_blend": true,
			})
		"loot_pop_burst":
			m.apply_dict({
				"vfx_name": snake, "output_path": m.output_path,
				"amount": 65, "lifetime": 0.75, "one_shot": true, "explosiveness": 0.92,
				"emission_shape": "sphere", "emission_radius": 0.22,
				"direction": [0.0, 1.0, 0.0], "spread": 145.0, "speed_min": 2.4, "speed_max": 5.4,
				"gravity_y": -6.5, "damping": 1.2, "orbit_vel": 0.0,
				"size_start": 0.20, "size_end": 0.01, "particle_shape": "diamond",
				"color_start": [1.0, 0.94, 0.38, 1.0],
				"color_mid":   [0.24, 0.96, 1.0, 0.95],
				"color_end":   [0.95, 0.28, 0.85, 0.0],
				"glow_energy": 4.0, "additive_blend": true,
			})
		"hit_sparks":
			m.apply_dict({
				"vfx_name": snake, "output_path": m.output_path,
				"amount": 55, "lifetime": 0.55, "one_shot": true, "explosiveness": 0.95,
				"emission_shape": "point", "emission_radius": 0.1,
				"direction": [0.0, 1.0, 0.0], "spread": 65.0, "speed_min": 4.0, "speed_max": 8.5,
				"gravity_y": -14.0, "damping": 0.8, "orbit_vel": 0.0,
				"size_start": 0.14, "size_end": 0.02, "particle_shape": "spark",
				"color_start": [1.0, 0.98, 0.80, 1.0],
				"color_mid":   [1.0, 0.62, 0.14, 0.95],
				"color_end":   [1.0, 0.18, 0.04, 0.0],
				"glow_energy": 4.2, "additive_blend": true,
			})
		"mystic_aura":
			m.apply_dict({
				"vfx_name": snake, "output_path": m.output_path,
				"amount": 75, "lifetime": 2.4, "one_shot": false, "explosiveness": 0.0,
				"emission_shape": "sphere", "emission_radius": 1.15,
				"direction": [0.0, 1.0, 0.0], "spread": 60.0, "speed_min": 0.4, "speed_max": 1.1,
				"gravity_y": 0.25, "damping": 0.2, "orbit_vel": 1.6,
				"size_start": 0.16, "size_end": 0.02, "particle_shape": "diamond",
				"color_start": [0.76, 0.42, 1.0, 0.95],
				"color_mid":   [0.24, 0.88, 1.0, 0.85],
				"color_end":   [0.14, 0.22, 0.65, 0.0],
				"glow_energy": 3.4, "additive_blend": true,
			})
		"toxic_bubbles":
			m.apply_dict({
				"vfx_name": snake, "output_path": m.output_path,
				"amount": 60, "lifetime": 1.9, "one_shot": false, "explosiveness": 0.0,
				"emission_shape": "ring", "emission_radius": 0.8,
				"direction": [0.0, 1.0, 0.0], "spread": 22.0, "speed_min": 0.8, "speed_max": 2.0,
				"gravity_y": 0.6, "damping": 0.25, "orbit_vel": 0.5,
				"size_start": 0.12, "size_end": 0.28, "particle_shape": "orb",
				"color_start": [0.52, 1.0, 0.24, 0.95],
				"color_mid":   [0.18, 0.88, 0.36, 0.85],
				"color_end":   [0.08, 0.35, 0.14, 0.0],
				"glow_energy": 2.6, "additive_blend": true,
			})
		"snow_ash":
			m.apply_dict({
				"vfx_name": snake, "output_path": m.output_path,
				"amount": 160, "lifetime": 3.2, "one_shot": false, "explosiveness": 0.0,
				"emission_shape": "box", "emission_radius": 1.5,
				"direction": [0.2, -1.0, 0.0], "spread": 25.0, "speed_min": 0.6, "speed_max": 1.5,
				"gravity_y": -0.4, "damping": 0.15, "orbit_vel": 0.4,
				"size_start": 0.09, "size_end": 0.04, "particle_shape": "orb",
				"color_start": [0.92, 0.97, 1.0, 0.88],
				"color_mid":   [0.78, 0.90, 1.0, 0.72],
				"color_end":   [0.65, 0.82, 1.0, 0.0],
				"glow_energy": 1.4, "additive_blend": false,
			})
		"dash_trail":
			m.apply_dict({
				"vfx_name": snake, "output_path": m.output_path,
				"amount": 90, "lifetime": 0.55, "one_shot": false, "explosiveness": 0.0,
				"emission_shape": "sphere", "emission_radius": 0.35,
				"direction": [0.0, 0.0, 1.0], "spread": 18.0, "speed_min": 4.2, "speed_max": 6.8,
				"gravity_y": 0.0, "damping": 1.5, "orbit_vel": 0.0,
				"size_start": 0.18, "size_end": 0.01, "particle_shape": "spark",
				"color_start": [0.92, 1.0, 1.0, 1.0],
				"color_mid":   [0.16, 0.88, 1.0, 0.95],
				"color_end":   [0.10, 0.26, 0.95, 0.0],
				"glow_energy": 4.0, "additive_blend": true,
			})
	return m

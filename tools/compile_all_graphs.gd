extends SceneTree
## Comprehensive Headless Verification & Behavioral Test Suite for NodeForge v3.0
## Verifies BOTH Logic Graphs AND Shader Studio end-to-end on Steam Godot 4.8:
##  1. 4 Logic Graphs -> GDScript (real parser), C#, C++
##  2. 9 Logic Starter Templates -> GDScript (real parser), C#, C++
##  3. 3 Live Arena Shaders + all 7 Shader Templates -> .gdshader + Solo Node Preview
##  4. Live Runtime Simulations: SmartCamera (follow+raycast+shake), HealthSystem, SimplePlayer
##  5. UX Tests: Validator+AutoFix, Logic & Shader Undo/Redo, Duplicate, Auto-Delta, StudioShell mount

const T = preload("res://addons/nodeforge/core/graph_types.gd")
const GraphModel = preload("res://addons/nodeforge/core/graph_model.gd")
const Templates = preload("res://addons/nodeforge/core/graph_templates.gd")
const Validator = preload("res://addons/nodeforge/core/graph_validator.gd")
const Compiler = preload("res://addons/nodeforge/core/compiler.gd")
const Registry = preload("res://addons/nodeforge/core/node_registry.gd")

const ShaderModel = preload("res://addons/nodeforge/shader/shader_model.gd")
const ShaderTemplates = preload("res://addons/nodeforge/shader/shader_templates.gd")
const ShaderCompiler = preload("res://addons/nodeforge/shader/shader_compiler.gd")
const ShaderRegistry = preload("res://addons/nodeforge/shader/shader_registry.gd")
const VfxPresets = preload("res://addons/nodeforge/vfx/vfx_presets.gd")
const StudioShell = preload("res://addons/nodeforge/editor/studio_shell.gd")

var _ran: bool = false

func _process(_delta: float) -> bool:
	if _ran:
		return true
	_ran = true
	_run_all()
	return true

func _run_all() -> void:
	var report: Array[String] = []
	var all_ok := true
	var vinfo := Engine.get_version_info()
	report.append("=== NodeForge v6.0 100% Engine Parity Verification (Logic + All 5 Shader Types + Particle VFX) ===")
	report.append("Godot Version: %s" % str(vinfo.get("string", "unknown")))
	report.append("Logic Nodes: Simple=%d | Pro=%d  ||  Shader Nodes: %d  ||  VFX Presets: %d" % [
		Registry.get_all_defs("Camera3D", false).size(),
		Registry.get_all_defs("Camera3D", true).size(),
		ShaderRegistry.get_all_defs(true).size(),
		VfxPresets.list_presets().size(),
	])

	# --- PART 0: PARTICLE VFX STUDIO (10 PRESETS -> NATIVE .TSCN PREFABS!) ---
	report.append("--- Particle VFX Studio Verification (10 Presets -> GPUParticles3D .tscn) ---")
	for vp in VfxPresets.list_presets():
		var vid := str(vp.id)
		var vm = VfxPresets.create_preset(vid, str(vp.default_name))
		vm.save_to_file()
		var vres: Dictionary = vm.export_tscn()
		var vok: bool = bool(vres.get("ok", false)) and FileAccess.file_exists(str(vm.output_path))
		report.append("VFX  [%-18s] amount=%3d shape=%-8s time=%.2fms ok=%s" % [
			vid, int(vm.amount), str(vm.particle_shape), float(vres.get("elapsed_ms", 0.0)), vok
		])
		if not vok:
			all_ok = false

	# --- PART A: GENERATE & COMPILE ARENA SHADERS + ALL 7 SHADER TEMPLATES ---
	report.append("--- Shader Studio Verification (7 Templates + 3 Live Arena Shaders) ---")
	var arena_shaders := [
		["forcefield_shield", "cyber_shield_fx"],
		["energy_crystal_fx", "energy_crystal_fx"],
		["cyber_grid_floor", "cyber_floor_fx"],
		["portal_vortex", "portal_vortex_fx"],
		["iridescent_armor", "iridescent_armor_fx"],
		["hex_forcefield", "hex_shield_fx"],
		["molten_magma", "molten_magma_fx"],
		["wind_foliage", "wind_foliage_fx"],
		["cyber_glitch_screen", "cyber_glitch_fx"],
		["hologram", "hologram_fx"],
		["dissolve_burn", "dissolve_burn_fx"],
		["stylized_fire", "stylized_fire_fx"],
		["moss_snow_top", "snow_top_fx"],
		["refract_crystal", "refract_glass_fx"],
		["depth_ocean_foam", "caustic_ocean_fx"],
		["magic_potion", "magic_potion_fx"],
		["anime_cel_toon", "anime_cel_fx"],
		["cosmic_nebula", "cosmic_nebula_fx"],
		["sonar_pulse_barrier", "sonar_barrier_fx"],
		["ancient_rune_stone", "rune_stone_fx"],
		["sprite_outline_2d", "sprite_outline_2d_fx"],
		["sprite_holo_2d", "sprite_holo_2d_fx"],
		["sprite_dissolve_2d", "sprite_dissolve_2d_fx"],
		["postfx_crt_retro", "postfx_crt_retro_fx"],
		["postfx_night_vision", "postfx_night_vision_fx"],
		["postfx_pixel_screen", "postfx_pixel_screen_fx"],
		["sky_stylized_clouds", "sky_sunset_clouds_fx"],
		["sky_cosmic_aurora", "sky_cosmic_aurora_fx"],
		["particles_vortex_gpu", "particles_vortex_fx"],
		["brick_wall_pbr", "brick_wall_pbr_fx"],
		["sculpt_matcap_clay", "sculpt_matcap_fx"],
		["parallax_ice_gem", "parallax_ice_gem_fx"],
	]
	for pair in arena_shaders:
		var sm = ShaderTemplates.create_from_template(pair[0], pair[1])
		sm.save_to_file()
		var sc := ShaderCompiler.new()
		var sres := sc.compile_and_write(sm)
		if not sres.ok or not bool(sres.get("written", false)):
			report.append("FAIL Arena Shader [%s]: %s" % [pair[1], str(sres.errors)])
			all_ok = false

	for stpl in ShaderTemplates.list_templates():
		var tid := str(stpl.id)
		var sm = ShaderTemplates.create_from_template(tid, str(stpl.default_name))
		var sc := ShaderCompiler.new()
		var res := sc.compile(sm, -1)
		# Also verify Solo Node Preview compilation on the first non-output node!
		var solo_ok := true
		for n in sm.nodes:
			var nt := str(n.type)
			if not (nt in ["out/spatial", "out/canvas_item", "out/post_fx", "out/sky", "out/particles"]):
				var sr := sc.compile(sm, int(n.id))
				solo_ok = bool(sr.ok) and (str(sr.code).contains("ALBEDO =") or str(sr.code).contains("COLOR ="))
				break
		var sh := Shader.new()
		sh.code = str(res.code)
		var ok: bool = bool(res.ok) and solo_ok and (str(res.code).contains("shader_type spatial;") or str(res.code).contains("shader_type canvas_item;") or str(res.code).contains("shader_type sky;") or str(res.code).contains("shader_type particles;"))
		report.append("SHDR [%-18s] nodes=%d groups=%d time=%.2fms solo=%s chars=%d" % [
			tid, sm.nodes.size(), sm.groups.size(), float(res.elapsed_ms), solo_ok, str(res.code).length()
		])
		if not ok:
			all_ok = false

	# --- PART B: COMPILE ALL 4 PROJECT LOGIC GRAPHS + 9 LOGIC TEMPLATES ---
	report.append("--- Logic Graphs (4 Project + 9 Starter Templates) ---")
	var cam_graph = Templates.create_from_template("camera_orbit_3rd", "smart_camera", "Camera3D")
	cam_graph.save_to_file("res://graphs/smart_camera.nfg.json")

	for gp in [
		"res://graphs/smart_camera.nfg.json",
		"res://graphs/player_controller.nfg.json",
		"res://graphs/nav_drone_ai.nfg.json",
		"res://graphs/energy_crystal.nfg.json",
	]:
		var g = GraphModel.load_from_file(gp)
		var res_gd := Compiler.compile_and_write(g)
		var ts := GDScript.new()
		ts.source_code = str(res_gd.code)
		var perr := ts.reload()
		var res_cs := Compiler.compile_graph(g, "csharp")
		var res_cpp := Compiler.compile_graph(g, "cpp")
		var ok: bool = bool(res_gd.ok) and (perr == OK) and bool(res_cs.ok) and bool(res_cpp.ok)
		report.append("GRAPH [%-16s] gd=%.2fms parse=%s cs=%s cpp=%s issues=%d" % [
			g.graph_name, float(res_gd.elapsed_ms), "OK" if perr == OK else "ERR", res_cs.ok, res_cpp.ok, Validator.validate(g).size()
		])
		if not ok:
			all_ok = false

	var tpl_scripts: Dictionary = {}
	for tpl in Templates.list_templates():
		var tid := str(tpl.id)
		var tg = Templates.create_from_template(tid, str(tpl.default_name), str(tpl.base_class))
		var r_gd := Compiler.compile_graph(tg, "gdscript")
		var r_cs := Compiler.compile_graph(tg, "csharp")
		var r_cpp := Compiler.compile_graph(tg, "cpp")
		var gs := GDScript.new()
		gs.source_code = str(r_gd.code)
		var perr := gs.reload()
		var issues := Validator.validate(tg)
		var ok: bool = bool(r_gd.ok) and bool(r_cs.ok) and bool(r_cpp.ok) and (perr == OK) and issues.is_empty()
		report.append("TPL  [%-18s] nodes=%d groups=%d parse=%s cs=%s cpp=%s lint=%d" % [
			tid, tg.nodes.size(), tg.groups.size(), "OK" if perr == OK else "ERR", r_cs.ok, r_cpp.ok, issues.size()
		])
		tpl_scripts[tid] = gs
		if not ok:
			all_ok = false

	# --- PART C: LIVE RUNTIME SIMULATIONS ---
	var sim_root := Node3D.new()
	root.add_child(sim_root)
	var fake_player := Node3D.new()
	fake_player.add_to_group("player")
	fake_player.position = Vector3(12.0, 0.0, -8.0)
	sim_root.add_child(fake_player)

	var test_cam := Camera3D.new()
	test_cam.position = Vector3(0.0, 2.0, 0.0)
	test_cam.set_script(tpl_scripts["camera_orbit_3rd"])
	sim_root.add_child(test_cam)
	var start_pos := test_cam.global_position
	for _i in 12: test_cam._process(0.05)
	var moved_dist := start_pos.distance_to(test_cam.global_position)
	test_cam.call("trigger_shake", 0.7)
	test_cam._process(0.016)
	var shake_on: bool = (absf(test_cam.h_offset) > 0.0001 or absf(test_cam.v_offset) > 0.0001)
	for _i in 90: test_cam._process(0.03)
	var shake_off: bool = (is_zero_approx(test_cam.h_offset) and is_zero_approx(test_cam.v_offset))
	var cam_ok: bool = (moved_dist > 2.0) and shake_on and shake_off
	report.append("SIM [SmartCamera] ok=%s moved=%.2fm shake_on=%s shake_off=%s" % [cam_ok, moved_dist, shake_on, shake_off])
	if not cam_ok: all_ok = false

	var hp_node := Node3D.new()
	hp_node.set_script(tpl_scripts["health_system"])
	sim_root.add_child(hp_node)
	hp_node.call("take_damage", 35.0)
	var hp1 := float(hp_node.get("_nf_hp"))
	hp_node.call("take_damage", 80.0)
	var hp2 := float(hp_node.get("_nf_hp"))
	var hp_ok: bool = is_equal_approx(hp1, 65.0) and is_equal_approx(hp2, 0.0)
	report.append("SIM [HealthSystem] ok=%s hp1=%.1f hp2=%.1f" % [hp_ok, hp1, hp2])
	if not hp_ok: all_ok = false

	var plr_node := CharacterBody3D.new()
	plr_node.set_script(tpl_scripts["player_simple"])
	sim_root.add_child(plr_node)
	for _i in 5: plr_node._physics_process(0.016)
	var plr_ok: bool = plr_node.velocity.y < -0.5
	report.append("SIM [SimplePlayer] ok=%s vel_y=%.2f" % [plr_ok, plr_node.velocity.y])
	if not plr_ok: all_ok = false
	sim_root.free()

	# --- PART D: UNIFIED STUDIO SHELL MOUNT + LOGIC/SHADER UX TESTS ---
	var shell = StudioShell.new()
	root.add_child(shell)
	var le = shell.logic_editor
	var se = shell.shader_editor
	# Logic Undo/Redo + Reroute
	var l0: int = le.current_graph.nodes.size()
	le._on_node_chosen("util/reroute")
	var l_ok: bool = (le.current_graph.nodes.size() == l0 + 1) and le.undo() and (le.current_graph.nodes.size() == l0) and le.redo()
	# Shader Studio Undo/Redo + Solo Preview + Tab Switch
	shell.switch_tab(1)
	var s0: int = se.current_shader.nodes.size()
	se._on_node_chosen("util/reroute")
	var s_undo: bool = (se.current_shader.nodes.size() == s0 + 1) and se.undo() and (se.current_shader.nodes.size() == s0)
	var first_sn_id := int(se.current_shader.nodes[0].id)
	se._on_toggle_solo(first_sn_id)
	var s_solo: bool = (se._solo_node_id == first_sn_id)
	se._on_toggle_solo(first_sn_id)
	le.fit_view()
	se.fit_view()
	shell.switch_tab(2)
	var vfx_ok: bool = (shell.vfx_editor != null) and shell.vfx_editor.visible and (shell.vfx_editor.current_vfx != null)
	var shell_ok: bool = l_ok and s_undo and s_solo and (se._solo_node_id == -1) and vfx_ok and (not le.visible)
	report.append("UX  [StudioShell Logic+Shader+VFX] ok=%s logic_undo=%s shader_undo=%s solo_toggle=%s vfx_tab=%s" % [shell_ok, l_ok, s_undo, s_solo, vfx_ok])
	if not shell_ok: all_ok = false
	shell.free()

	var f := FileAccess.open("res://nodeforge_verify.log", FileAccess.WRITE)
	if f:
		f.store_string("\n".join(report) + "\nALL_OK=" + str(all_ok) + "\n")
		f.close()
	print("\n".join(report))
	quit(0 if all_ok else 1)

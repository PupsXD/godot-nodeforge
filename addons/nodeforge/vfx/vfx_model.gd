@tool
extends RefCounted
## Versioned JSON model + Native GPUParticles3D / .tscn Exporter for NodeForge Particle VFX Studio.
## Exports 100% pure native Godot GPUParticles3D + ParticleProcessMaterial prefabs (zero runtime overhead!).

const FORMAT_VERSION := 1

var vfx_name: String = "cyber_sparks"
var source_path: String = "res://vfx/cyber_sparks.nfv.json"
var output_path: String = "res://vfx/cyber_sparks.tscn"

# Core particle parameters (plain English, beginner-friendly!)
var amount: int = 80
var lifetime: float = 1.4
var one_shot: bool = false
var explosiveness: float = 0.0
var emission_shape: String = "sphere" # point | sphere | ring | box
var emission_radius: float = 0.65
var direction: Array = [0.0, 1.0, 0.0]
var spread: float = 38.0
var speed_min: float = 1.8
var speed_max: float = 3.8
var gravity_y: float = -1.5
var damping: float = 0.4
var orbit_vel: float = 0.0
var size_start: float = 0.22
var size_end: float = 0.02
var particle_shape: String = "orb" # orb | diamond | spark | cube | ring_mesh
var color_start: Array = [1.0, 0.92, 0.45, 1.0]
var color_mid: Array = [0.22, 0.90, 1.0, 0.92]
var color_end: Array = [0.42, 0.14, 1.0, 0.0]
var glow_energy: float = 3.2
var additive_blend: bool = true

static func sanitize_name(raw: String) -> String:
	var out := ""
	for i in raw.length():
		var c := raw[i]
		if (c >= "a" and c <= "z") or (c >= "A" and c <= "Z") or (c >= "0" and c <= "9") or c == "_":
			out += c
		else:
			out += "_"
	return out.to_lower() if not out.is_empty() else "custom_vfx"

func to_dict() -> Dictionary:
	return {
		"format_version": FORMAT_VERSION,
		"vfx_name": vfx_name,
		"output_path": output_path,
		"amount": amount,
		"lifetime": lifetime,
		"one_shot": one_shot,
		"explosiveness": explosiveness,
		"emission_shape": emission_shape,
		"emission_radius": emission_radius,
		"direction": direction.duplicate(),
		"spread": spread,
		"speed_min": speed_min,
		"speed_max": speed_max,
		"gravity_y": gravity_y,
		"damping": damping,
		"orbit_vel": orbit_vel,
		"size_start": size_start,
		"size_end": size_end,
		"particle_shape": particle_shape,
		"color_start": color_start.duplicate(),
		"color_mid": color_mid.duplicate(),
		"color_end": color_end.duplicate(),
		"glow_energy": glow_energy,
		"additive_blend": additive_blend,
	}

func apply_dict(d: Dictionary) -> void:
	vfx_name = str(d.get("vfx_name", vfx_name))
	output_path = str(d.get("output_path", "res://vfx/%s.tscn" % sanitize_name(vfx_name)))
	amount = clampi(int(d.get("amount", 80)), 4, 600)
	lifetime = clampf(float(d.get("lifetime", 1.4)), 0.1, 12.0)
	one_shot = bool(d.get("one_shot", false))
	explosiveness = clampf(float(d.get("explosiveness", 0.0)), 0.0, 1.0)
	emission_shape = str(d.get("emission_shape", "sphere"))
	emission_radius = maxf(0.05, float(d.get("emission_radius", 0.65)))
	var dir_v = d.get("direction", [0.0, 1.0, 0.0])
	if dir_v is Array and dir_v.size() >= 3:
		direction = [float(dir_v[0]), float(dir_v[1]), float(dir_v[2])]
	spread = clampf(float(d.get("spread", 38.0)), 0.0, 180.0)
	speed_min = float(d.get("speed_min", 1.8))
	speed_max = float(d.get("speed_max", 3.8))
	gravity_y = float(d.get("gravity_y", -1.5))
	damping = maxf(0.0, float(d.get("damping", 0.4)))
	orbit_vel = float(d.get("orbit_vel", 0.0))
	size_start = maxf(0.01, float(d.get("size_start", 0.22)))
	size_end = maxf(0.0, float(d.get("size_end", 0.02)))
	particle_shape = str(d.get("particle_shape", "orb"))
	color_start = _as_rgba(d.get("color_start", color_start))
	color_mid = _as_rgba(d.get("color_mid", color_mid))
	color_end = _as_rgba(d.get("color_end", color_end))
	glow_energy = maxf(0.0, float(d.get("glow_energy", 3.2)))
	additive_blend = bool(d.get("additive_blend", true))

static func _as_rgba(v: Variant) -> Array:
	if v is Color:
		return [v.r, v.g, v.b, v.a]
	if v is Array and v.size() >= 4:
		return [float(v[0]), float(v[1]), float(v[2]), float(v[3])]
	if v is Array and v.size() >= 3:
		return [float(v[0]), float(v[1]), float(v[2]), 1.0]
	return [1.0, 1.0, 1.0, 1.0]

static func _to_col(a: Array) -> Color:
	return Color(float(a[0]), float(a[1]), float(a[2]), float(a[3]) if a.size() >= 4 else 1.0)

func apply_to_gpu_particles(gp: GPUParticles3D) -> void:
	gp.name = sanitize_name(vfx_name).to_pascal_case()
	gp.amount = amount
	gp.lifetime = lifetime
	gp.one_shot = one_shot
	gp.explosiveness = explosiveness
	gp.fixed_fps = 60

	var pm := ParticleProcessMaterial.new()
	match emission_shape:
		"sphere":
			pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
			pm.emission_sphere_radius = emission_radius
		"ring":
			pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
			pm.emission_ring_radius = emission_radius
			pm.emission_ring_inner_radius = emission_radius * 0.72
			pm.emission_ring_height = 0.15
			pm.emission_ring_axis = Vector3(0.0, 1.0, 0.0)
		"box":
			pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
			pm.emission_box_extents = Vector3(emission_radius * 2.2, 0.25, emission_radius * 2.2)
		_:
			pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_POINT

	pm.direction = Vector3(float(direction[0]), float(direction[1]), float(direction[2]))
	pm.spread = spread
	pm.initial_velocity_min = speed_min
	pm.initial_velocity_max = maxf(speed_min, speed_max)
	pm.gravity = Vector3(0.0, gravity_y, 0.0)
	pm.damping_min = damping
	pm.damping_max = damping * 1.4
	if absf(orbit_vel) > 0.001:
		pm.tangential_accel_min = orbit_vel
		pm.tangential_accel_max = orbit_vel * 1.35

	# Smooth 3-stop Color Ramp
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	grad.colors = PackedColorArray([_to_col(color_start), _to_col(color_mid), _to_col(color_end)])
	var grad_tex := GradientTexture1D.new()
	grad_tex.gradient = grad
	pm.color_ramp = grad_tex

	# Smooth Scale Curve
	var curve := Curve.new()
	curve.add_point(Vector2(0.0, 1.0))
	curve.add_point(Vector2(0.6, maxf(0.02, lerpf(1.0, size_end / maxf(0.01, size_start), 0.55))))
	curve.add_point(Vector2(1.0, maxf(0.0, size_end / maxf(0.01, size_start))))
	var curve_tex := CurveTexture.new()
	curve_tex.curve = curve
	pm.scale_curve = curve_tex
	pm.scale_min = size_start
	pm.scale_max = size_start * 1.25

	if particle_shape == "spark":
		pm.particle_flag_align_y = true

	gp.process_material = pm

	# Draw Pass 1 Mesh + Calibrated HDR Emissive Particle Material (rich saturated colors, never clipped white!)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	var hdr := 1.0 + glow_energy * 0.28
	mat.albedo_color = Color(hdr, hdr, hdr, 0.95)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD if additive_blend else BaseMaterial3D.BLEND_MODE_MIX
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	var mesh: Mesh
	match particle_shape:
		"diamond":
			var m := PrismMesh.new()
			m.size = Vector3(0.52, 1.05, 0.52)
			mesh = m
		"spark":
			var m := BoxMesh.new()
			m.size = Vector3(0.08, 1.75, 0.08)
			mesh = m
		"cube":
			var m := BoxMesh.new()
			m.size = Vector3(0.60, 0.60, 0.60)
			mesh = m
		"ring_mesh":
			var m := TorusMesh.new()
			m.inner_radius = 0.30
			m.outer_radius = 0.50
			m.rings = 16
			m.ring_segments = 10
			mesh = m
		_:
			var m := SphereMesh.new()
			m.radius = 0.32
			m.height = 0.64
			m.radial_segments = 12
			m.rings = 6
			mesh = m

	mesh.surface_set_material(0, mat)
	gp.draw_pass_1 = mesh
	gp.emitting = true

func build_gpu_particles() -> GPUParticles3D:
	var gp := GPUParticles3D.new()
	apply_to_gpu_particles(gp)
	return gp

func save_to_file(path: String = "") -> Error:
	var target := path if not path.is_empty() else source_path
	if target.is_empty():
		return ERR_INVALID_PARAMETER
	source_path = target
	var d := target.get_base_dir()
	if not d.is_empty():
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(d))
	var f := FileAccess.open(target, FileAccess.WRITE)
	if not f:
		return FileAccess.get_open_error()
	f.store_string(JSON.stringify(to_dict(), "\t"))
	f.close()
	return OK

func export_tscn() -> Dictionary:
	var t0 := Time.get_ticks_usec()
	var gp := build_gpu_particles()
	var ps := PackedScene.new()
	var perr := ps.pack(gp)
	gp.free()
	if perr != OK:
		return {"ok": false, "error": "PackedScene.pack failed (err=%d)" % perr, "elapsed_ms": 0.0}
	var out_p := output_path
	var dir_p := out_p.get_base_dir()
	if not dir_p.is_empty():
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir_p))
	var serr := ResourceSaver.save(ps, out_p)
	var ms := float(Time.get_ticks_usec() - t0) / 1000.0
	return {
		"ok": (serr == OK),
		"output_path": out_p,
		"elapsed_ms": ms,
		"error": "" if serr == OK else ("ResourceSaver failed (err=%d)" % serr),
	}

static func load_from_file(path: String) -> RefCounted:
	var f := FileAccess.open(path, FileAccess.READ)
	if not f:
		return null
	var parsed = JSON.parse_string(f.get_as_text())
	f.close()
	if not (parsed is Dictionary):
		return null
	var m = load("res://addons/nodeforge/vfx/vfx_model.gd").new()
	m.source_path = path
	m.apply_dict(parsed)
	return m

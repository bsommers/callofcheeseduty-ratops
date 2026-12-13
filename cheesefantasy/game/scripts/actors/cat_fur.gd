class_name CatFur
extends RefCounted
## Multi-pass shell-texture fur for Cheese Fantasy cat models (Fennel + 4 Nine-Lives spirits).
## Preserves Blender-baked albedo/emission textures while adding volumetric shell fur and rim/backlight.

const FUR_SHADER_PATH: String = "res://assets/vfx/fur.gdshader"
const LOD_SHADER_PATH: String = "res://assets/vfx/fur_lod.gdshader"
const SHELLS_BY_QUALITY: Array[int] = [0, 6, 12, 16]

const PROFILES: Dictionary = {
	"hero_fennel": {
		"fur_length": 0.022,
		"density": 185.0,
		"thickness": 0.72,
		"clump": 0.30,
		"clump_scale": 24.0,
		"length_variation": 0.40,
		"gravity_strength": 0.18,
		"wind_strength": 0.08,
		"root_color": Color(0.74, 0.66, 0.58),
		"tip_color": Color(1.0, 0.97, 0.92),
		"self_shadow": 0.35,
		"color_variation": 0.18,
		"roughness": 0.68,
		"rim_strength": 0.60,
		"rim_tint": 0.70,
		"backlight_amount": 0.30,
	},
	"summon_jesse": {
		"fur_length": 0.036,
		"density": 220.0,
		"thickness": 0.70,
		"clump": 0.35,
		"clump_scale": 28.0,
		"length_variation": 0.45,
		"gravity_strength": 0.14,
		"wind_strength": 0.22,
		"root_color": Color(0.72, 0.76, 0.84),
		"tip_color": Color(1.0, 1.0, 1.0),
		"self_shadow": 0.32,
		"color_variation": 0.16,
		"roughness": 0.62,
		"rim_strength": 0.75,
		"rim_tint": 0.80,
		"backlight_amount": 0.38,
	},
	"summon_tripper": {
		"fur_length": 0.042,
		"density": 230.0,
		"thickness": 0.72,
		"clump": 0.32,
		"clump_scale": 28.0,
		"length_variation": 0.42,
		"gravity_strength": 0.20,
		"wind_strength": 0.14,
		"root_color": Color(0.84, 0.78, 0.68),
		"tip_color": Color(1.0, 0.97, 0.92),
		"self_shadow": 0.22,
		"color_variation": 0.18,
		"roughness": 0.65,
		"rim_strength": 0.78,
		"rim_tint": 0.78,
		"backlight_amount": 0.42,
	},
	"summon_samantha": {
		"fur_length": 0.044,
		"density": 210.0,
		"thickness": 0.74,
		"clump": 0.38,
		"clump_scale": 24.0,
		"length_variation": 0.45,
		"gravity_strength": 0.12,
		"wind_strength": 0.20,
		"root_color": Color(0.84, 0.88, 0.95),
		"tip_color": Color(1.0, 1.0, 1.0),
		"self_shadow": 0.24,
		"color_variation": 0.12,
		"roughness": 0.58,
		"rim_strength": 0.85,
		"rim_tint": 0.85,
		"backlight_amount": 0.45,
	},
	"summon_spooky": {
		"fur_length": 0.036,
		"density": 235.0,
		"thickness": 0.70,
		"clump": 0.30,
		"clump_scale": 30.0,
		"length_variation": 0.38,
		"gravity_strength": 0.16,
		"wind_strength": 0.18,
		"root_color": Color(0.68, 0.64, 0.78),
		"tip_color": Color(0.96, 0.92, 1.0),
		"self_shadow": 0.28,
		"color_variation": 0.16,
		"roughness": 0.55,
		"rim_strength": 0.88,
		"rim_tint": 0.65,
		"backlight_amount": 0.40,
	},
}

const SHELL_ONLY_KEYS: Array[String] = [
	"fur_length",
	"thickness",
	"clump",
	"clump_scale",
	"length_variation",
	"gravity_strength",
	"wind_strength",
	"self_shadow",
]


static func is_cat(model_id: String) -> bool:
	return PROFILES.has(model_id)


static func shells_for_quality(q: int) -> int:
	return SHELLS_BY_QUALITY[clampi(q, 0, SHELLS_BY_QUALITY.size() - 1)]


static func current_shell_count() -> int:
	var q: int = 2
	var ml: MainLoop = Engine.get_main_loop()
	if ml is SceneTree:
		var st: Node = (ml as SceneTree).root.get_node_or_null("Settings")
		if st != null and st.has_method("get_value"):
			q = int(st.call("get_value", "quality"))
	return shells_for_quality(q)


static func build_material(profile: Dictionary, orig: Material, shells: int) -> ShaderMaterial:
	var mat: ShaderMaterial = ShaderMaterial.new()
	var path: String = LOD_SHADER_PATH if shells <= 0 else FUR_SHADER_PATH
	mat.shader = load(path) as Shader
	mat.set_shader_parameter("stripe_amount", 0.0)
	for k: String in profile:
		if shells <= 0 and k in SHELL_ONLY_KEYS:
			continue
		mat.set_shader_parameter(k, profile[k])
	if orig is StandardMaterial3D:
		var sm: StandardMaterial3D = orig as StandardMaterial3D
		if sm.albedo_texture != null:
			mat.set_shader_parameter("color_map", sm.albedo_texture)
		if sm.emission_enabled:
			if sm.emission_texture != null:
				mat.set_shader_parameter("emission_map", sm.emission_texture)
			mat.set_shader_parameter("emission_color", sm.emission)
			mat.set_shader_parameter("emission_energy", sm.emission_energy_multiplier)
	if shells <= 0:
		return mat
	mat.set_shader_parameter("shell_count", shells)
	mat.set_shader_parameter("shell_index", 0)
	var prev: ShaderMaterial = mat
	for i: int in range(1, shells + 1):
		var s: ShaderMaterial = mat.duplicate() as ShaderMaterial
		s.next_pass = null
		s.set_shader_parameter("shell_index", i)
		s.render_priority = clampi(i, -128, 127)
		prev.next_pass = s
		prev = s
	return mat


static func apply(model_id: String, root: Node3D, shells: int = -1) -> int:
	if not PROFILES.has(model_id) or root == null:
		return 0
	var count: int = current_shell_count() if shells < 0 else shells
	var profile: Dictionary = PROFILES[model_id]
	var applied: int = 0
	for n: Node in root.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = n as MeshInstance3D
		if mi.mesh == null:
			continue
		for s: int in range(mi.mesh.get_surface_count()):
			var orig: Material = mi.get_active_material(s)
			var is_fur: bool = (orig != null and orig.resource_name == "fur") or mi.name.ends_with("_fur")
			if not is_fur:
				continue
			mi.set_surface_override_material(s, build_material(profile, orig, count))
			applied += 1
	return applied

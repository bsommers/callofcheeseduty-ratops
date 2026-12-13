extends RefCounted
## Tests for multi-pass shell fur and LOD fallback on cat models.

const CatFurScript: GDScript = preload("res://scripts/actors/cat_fur.gd")
const CATS: Array[String] = ["hero_fennel", "summon_jesse", "summon_tripper", "summon_samantha", "summon_spooky"]

var failures: Array = []


func check(cond: bool, msg: String) -> void:
	if not cond:
		failures.append(msg)


func test_all_five_cats_get_fur_shells() -> void:
	var expected_shells: int = int(CatFurScript.call("current_shell_count"))
	check(expected_shells > 0, "default quality shell count > 0 (%d)" % expected_shells)
	for id: String in CATS:
		var rig: ActorRig = ActorFactory.spawn(id) as ActorRig
		check(rig != null and not rig.placeholder, "loaded " + id)
		var fur_found: bool = false
		for n: Node in rig.model.find_children("*", "MeshInstance3D", true, false):
			var mi: MeshInstance3D = n as MeshInstance3D
			var mat: Material = mi.get_active_material(0)
			if mi.name.ends_with("_fur"):
				fur_found = true
				check(mat is ShaderMaterial, "%s fur is ShaderMaterial" % id)
				if mat is ShaderMaterial:
					var sm: ShaderMaterial = mat as ShaderMaterial
					check(sm.shader != null and sm.shader.resource_path.ends_with("fur.gdshader"), "%s uses fur.gdshader" % id)
					check(int(sm.get_shader_parameter("shell_count")) == expected_shells, "%s shell_count == %d" % [id, expected_shells])
					check(sm.get_shader_parameter("color_map") != null, "%s preserves color_map" % id)
					if id.begins_with("summon_"):
						check(float(sm.get_shader_parameter("emission_energy")) > 0.0, "%s preserves emission_energy" % id)
						check(sm.get_shader_parameter("emission_map") != null, "%s preserves emission_map" % id)
					var count: int = 0
					var cur: Material = sm
					while cur != null:
						check(int((cur as ShaderMaterial).get_shader_parameter("shell_index")) == count, "%s shell_index %d" % [id, count])
						cur = cur.next_pass
						count += 1
					check(count == expected_shells + 1, "%s total passes == %d (got %d)" % [id, expected_shells + 1, count])
			else:
				if mat is ShaderMaterial:
					var non_sm: ShaderMaterial = mat as ShaderMaterial
					check(non_sm.shader == null or not non_sm.shader.resource_path.ends_with("fur.gdshader"), "%s non-fur %s untouched" % [id, mi.name])
		check(fur_found, "%s has _fur mesh" % id)
		rig.free()


func test_lod_fallback_at_zero_shells() -> void:
	var rig: ActorRig = ActorFactory.spawn("hero_fennel") as ActorRig
	var applied: int = int(CatFurScript.call("apply", "hero_fennel", rig.model, 0))
	check(applied == 1, "re-applied LOD fur to 1 surface (got %d)" % applied)
	var fur_mi: MeshInstance3D = rig.model.find_child("*_fur", true, false) as MeshInstance3D
	check(fur_mi != null, "hero_fennel _fur node exists")
	if fur_mi != null:
		var mat: Material = fur_mi.get_active_material(0)
		check(mat is ShaderMaterial, "LOD fur is ShaderMaterial")
		if mat is ShaderMaterial:
			var sm: ShaderMaterial = mat as ShaderMaterial
			check(sm.shader != null and sm.shader.resource_path.ends_with("fur_lod.gdshader"), "uses fur_lod.gdshader")
			check(sm.next_pass == null, "LOD fur has no next_pass")
	rig.free()


func test_non_cat_untouched() -> void:
	var rig: ActorRig = ActorFactory.spawn("hero_brie") as ActorRig
	check(rig != null and not rig.placeholder, "loaded hero_brie")
	var applied: int = int(CatFurScript.call("apply", "hero_brie", rig.model))
	check(applied == 0, "non-cat returns 0 applied")
	for n: Node in rig.model.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = n as MeshInstance3D
		var mat: Material = mi.get_active_material(0)
		check(not (mat is ShaderMaterial and (mat as ShaderMaterial).shader != null and (mat as ShaderMaterial).shader.resource_path.ends_with("fur.gdshader")), "hero_brie has no fur shader")
	rig.free()

class_name PropSetup
extends RefCounted
## Replaces the level builder's decor and pickup placeholders with real 3D models (owner: integ-lead).

const MAP: Dictionary = {
	"pillar": "prop_pillar", "candelabra": "prop_candelabra", "floor_lamp": "prop_lamp",
	"chandelier": "prop_chandelier", "crate": "prop_crate", "barrel": "prop_barrel",
	"flag_stand": "prop_banner", "cauldron": "prop_cauldron", "table_cheese": "prop_table",
	"cheese_stack": "prop_cheese_stack", "mousetrap": "prop_mousetrap", "bunk": "prop_shelf",
	"rat_armor": "prop_statue", "radio_desk": "prop_table", "glow_cheese": "prop_cheese_wedge",
	"fish_bones": "prop_fish_treat", "plant": "prop_catnip",
}
const PICKUP_MAP: Dictionary = {
	"ammo_box": "prop_ammo_box", "ammo_clip": "prop_ammo_clip",
	"battery": "prop_battery", "brie_wheel": "prop_brie_wheel",
	"catnip": "prop_catnip", "cheddar_wedge": "prop_cheese_wedge",
	"cheese_crown": "prop_cheese_crown", "extra_life": "prop_cheese_wheel",
	"fish_treat": "prop_fish_treat", "gatling": "weapon_gatling",
	"key_gold": "prop_key_gold", "key_silver": "prop_key_silver",
	"laser": "weapon_laser", "tuna": "prop_tuna",
	"yarn_ammo": "prop_yarn_ammo", "yarn_launcher": "weapon_yarn",
}
const DIR: String = "res://assets/models/"


## Returns the number of placeholders replaced (decor + pickups).
static func apply(level: Node) -> int:
	var n: int = 0
	for node: Node in level.find_children("Decor_*", "Node3D", true, false):
		var d: Node3D = node as Node3D
		if d.has_meta("prop_done"):
			continue
		var id: String = d.name.trim_prefix("Decor_")
		id = id.substr(0, id.rfind("_", id.rfind("_") - 1)) if id.count("_") >= 2 else id
		var ph: MeshInstance3D = null
		for c: Node in d.get_children():
			if c is MeshInstance3D:
				ph = c as MeshInstance3D
				break
		if ph == null:
			continue
		var top: float = ph.position.y + 0.8
		var hang: bool = ph.position.y > 1.5
		if id == "puddle_milk":
			d.add_child(_make_milk_puddle())
			ph.queue_free()
			d.set_meta("prop_done", true)
			n += 1
			continue
		if id == "alarm_light":
			var alarm := _make_alarm_sconce()
			alarm.position.y = top - 0.35
			d.add_child(alarm)
			ph.queue_free()
			d.set_meta("prop_done", true)
			n += 1
			continue
		var path: String = DIR + str(MAP.get(id, "")) + ".glb"
		if not MAP.has(id) or not ResourceLoader.exists(path):
			continue
		var ps: PackedScene = load(path) as PackedScene
		if ps == null:
			continue
		var prop: Node3D = ps.instantiate() as Node3D
		prop.name = "Prop"
		if id == "plant":
			prop.scale = Vector3.ONE * 1.6
			_disable_emission(prop)
		d.add_child(prop)
		var bb: AABB = _aabb(prop)
		prop.position.y = (top - bb.end.y) if hang else 0.0
		prop.rotation.y = float((int(d.position.x * 7.0) + int(d.position.z * 13.0)) % 4) * PI * 0.5 if not hang else 0.0
		ph.queue_free()
		d.set_meta("prop_done", true)
		n += 1
	for pnode: Node in level.find_children("Pickup_*", "RatPickup", true, false):
		var p: RatPickup = pnode as RatPickup
		if p == null or p.has_meta("prop_done"):
			continue
		var pid: String = p.item_id
		var mname: String = str(PICKUP_MAP.get(pid, ""))
		var mpath: String = DIR + mname + ".glb"
		if mname == "" or not ResourceLoader.exists(mpath):
			continue
		var mps: PackedScene = load(mpath) as PackedScene
		if mps == null:
			continue
		var model: Node3D = mps.instantiate() as Node3D
		model.name = "Model"
		var pivot := Node3D.new()
		pivot.name = "PickupVisual"
		pivot.add_child(model)
		var bb: AABB = _aabb(model)
		var max_dim: float = maxf(bb.size.x, maxf(bb.size.y, bb.size.z))
		var target_size: float = 0.55
		if pid in ["gatling", "laser", "yarn_launcher"]:
			target_size = 0.85
		elif pid in ["key_gold", "key_silver"]:
			target_size = 0.48
		var s: float = (target_size / max_dim) if max_dim > 0.001 else 1.0
		model.scale = Vector3.ONE * s
		model.position = -bb.get_center() * s
		p.set_visual(pivot, 0.55)
		p.set_meta("prop_done", true)
		n += 1
	return n


static func _disable_emission(root: Node) -> void:
	for node: Node in root.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = node as MeshInstance3D
		if mi.material_override is StandardMaterial3D and (mi.material_override as StandardMaterial3D).emission_enabled:
			var sm: StandardMaterial3D = (mi.material_override as StandardMaterial3D).duplicate() as StandardMaterial3D
			sm.emission_enabled = false
			mi.material_override = sm
		if mi.mesh != null:
			for s: int in mi.mesh.get_surface_count():
				var m: Material = mi.get_surface_override_material(s)
				if m == null:
					m = mi.mesh.surface_get_material(s)
				if m is StandardMaterial3D and (m as StandardMaterial3D).emission_enabled:
					var sm2: StandardMaterial3D = (m as StandardMaterial3D).duplicate() as StandardMaterial3D
					sm2.emission_enabled = false
					mi.set_surface_override_material(s, sm2)


static func _make_milk_puddle() -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = "Prop"
	var cm := CylinderMesh.new()
	cm.top_radius = 0.78
	cm.bottom_radius = 0.85
	cm.height = 0.015
	cm.radial_segments = 24
	mi.mesh = cm
	mi.position.y = 0.008
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.92, 0.90, 0.84)
	mat.roughness = 0.12
	mat.metallic = 0.0
	mat.specular = 0.6
	mi.material_override = mat
	return mi


static func _make_alarm_sconce() -> Node3D:
	var root := Node3D.new()
	root.name = "Prop"
	var metal := StandardMaterial3D.new()
	metal.albedo_color = Color(0.18, 0.19, 0.21)
	metal.metallic = 0.75
	metal.roughness = 0.42
	var lens := StandardMaterial3D.new()
	lens.albedo_color = Color(0.85, 0.08, 0.06)
	lens.roughness = 0.2
	lens.emission_enabled = true
	lens.emission = Color(1.0, 0.12, 0.08)
	lens.emission_energy_multiplier = 1.6
	var base := MeshInstance3D.new()
	var base_m := CylinderMesh.new()
	base_m.top_radius = 0.22
	base_m.bottom_radius = 0.20
	base_m.height = 0.08
	base.mesh = base_m
	base.position.y = 0.31
	base.material_override = metal
	root.add_child(base)
	var dome := MeshInstance3D.new()
	var dome_m := CylinderMesh.new()
	dome_m.top_radius = 0.11
	dome_m.bottom_radius = 0.13
	dome_m.height = 0.22
	dome.mesh = dome_m
	dome.position.y = 0.16
	dome.material_override = lens
	root.add_child(dome)
	var cap := MeshInstance3D.new()
	var cap_m := CylinderMesh.new()
	cap_m.top_radius = 0.15
	cap_m.bottom_radius = 0.15
	cap_m.height = 0.04
	cap.mesh = cap_m
	cap.position.y = 0.04
	cap.material_override = metal
	root.add_child(cap)
	return root


static func _aabb(root: Node3D) -> AABB:
	var out: AABB = AABB()
	var first: bool = true
	for mi: Node in root.find_children("*", "MeshInstance3D", true, false):
		var m: MeshInstance3D = mi as MeshInstance3D
		var b: AABB = m.mesh.get_aabb() if m.mesh != null else AABB()
		var t: Transform3D = m.transform
		var p: Node = m.get_parent()
		while p != null and p != root:
			t = (p as Node3D).transform * t
			p = p.get_parent()
		b = t * b
		out = b if first else out.merge(b)
		first = false
	return out

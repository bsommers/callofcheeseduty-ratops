extends Node
## Screenshot harness used by tools/shot.sh (owner: godot-core; play mode added by look-dev-2).
## User args (after `--`): --target=<res://scene.tscn | level-id> --out=<abs.png>
##   [--cam=x,y,z,yaw,pitch] (metres, degrees; yaw 0 looks -Z) [--frames=N] [--fov=deg]
##   [--play=1]            level-id mode: spawn the hero and the level's enemies exactly like main.gd
##                         (HeroSetup, RatModelSetup, PropSetup); without --cam the hero's own
##                         over-the-shoulder camera is used, so the frame matches the game.
##   [--at=x,z,yaw]        hero position (metres) and yaw (degrees, 0 looks -Z); default = level start
##   [--spawn=kind:x:z:yaw[,kind:x:z:yaw...]]  extra posed enemies (mouse trooper officer sewer panzer boss)
##   [--ai=1]              let enemies think/move/shoot (default: frozen in their idle clip)
##   [--anim=clip]         hero clip to hold (e.g. aim_idle); default: whatever the controller plays
##   [--quality=0..3]      Settings quality preset for this run (not persisted)
## Loads the target, optionally places a camera, waits N rendered frames (SDFGI/fog/TAA settle),
## then saves the viewport to PNG and quits with 0 (or 1 on failure). Prints
## `SHOT_TIME gpu_ms_median=.. cpu_ms_median=..` measured over the last (up to) 60 frames.

var _args: Dictionary = {}
var _cam: Camera3D = null
var _hero_anim: String = ""
var _hero: RatPlayer = null


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--") and "=" in a:
			var kv: PackedStringArray = a.substr(2).split("=", true, 1)
			_args[kv[0]] = kv[1]
	var target: String = String(_args.get("target", ""))
	var out: String = String(_args.get("out", ""))
	if target == "" or out == "":
		_fail("usage: --target=<scene|level-id> --out=<png>")
		return
	if _args.has("quality"):
		Settings.persist = false
		Settings.quality = int(_args["quality"])
	if target.ends_with(".tscn") or target.ends_with(".scn"):
		if not target.begins_with("res://"):
			target = "res://" + target.trim_prefix("game/")
		var ps: PackedScene = load(target) as PackedScene
		if ps == null:
			_fail("cannot load scene " + target)
			return
		add_child(ps.instantiate())
	else:
		if Defs.level_index(target) < 0:
			_fail("unknown level id " + target)
			return
		Game.set_level_parent(self)
		var rig_ps: PackedScene = load("res://scenes/look_rig.tscn") as PackedScene
		if rig_ps != null:
			add_child(rig_ps.instantiate())
		Game.new_game(target)
		for k: int in 6:
			await RenderingServer.frame_post_draw
		var lvl: Node = Game.current_level()
		if lvl != null:
			PropSetup.apply(lvl)
			if String(_args.get("play", "0")) == "1" or _args.has("spawn") or _args.has("at"):
				_spawn_actors(lvl)
	if _args.has("cam"):
		_place_camera(String(_args["cam"]))
	var frames: int = int(_args.get("frames", "90"))
	var vp_rid: RID = get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp_rid, true)
	var gpu: Array[float] = []
	var cpu: Array[float] = []
	for i: int in frames:
		if _cam != null:
			_cam.make_current()
		if _hero_anim != "" and is_instance_valid(_hero) and _hero.model != null:
			var ap: AnimationPlayer = _hero.model.find_child("AnimationPlayer", true, false) as AnimationPlayer
			if ap != null:
				for a: String in ap.get_animation_list():
					if a.to_lower().ends_with(_hero_anim) and ap.current_animation != a:
						ap.play(a)
		await RenderingServer.frame_post_draw
		if i >= frames - 60:
			gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(vp_rid))
			cpu.append(RenderingServer.viewport_get_measured_render_time_cpu(vp_rid))
	var img: Image = get_viewport().get_texture().get_image()
	if img == null or img.is_empty():
		_fail("empty viewport image")
		return
	var err: Error = img.save_png(out)
	if err != OK:
		_fail("save_png failed: %d" % err)
		return
	if not gpu.is_empty():
		gpu.sort()
		cpu.sort()
		print("SHOT_TIME gpu_ms_median=%.2f cpu_ms_median=%.2f quality=%d samples=%d" % [gpu[gpu.size() / 2], cpu[cpu.size() / 2], Settings.quality, gpu.size()])
	print("SHOT_OK %s %dx%d" % [out, img.get_width(), img.get_height()])
	get_tree().quit(0)


## Hero + enemies, wired the way RatMain._spawn_player does it (keep in sync with main.gd).
func _spawn_actors(lvl: Node) -> void:
	var ai: bool = String(_args.get("ai", "0")) == "1"
	if String(_args.get("play", "0")) == "1" or _args.has("at"):
		var xf: Variant = null
		if _args.has("at"):
			var p: PackedFloat64Array = _floats(String(_args["at"]), 3)
			xf = Transform3D(Basis(Vector3.UP, deg_to_rad(p[2])), Vector3(p[0], 0.1, p[1]))
		_hero = RatPlayer.spawn_in_level(lvl, xf)
		if _hero != null:
			_hero.use_device_input = false
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			HeroSetup.apply(_hero)
			var wid: String = str(_hero.weapons.def().get("id", "pistol")) if _hero.weapons != null else "pistol"
			if _hero.model != null:
				HeroSetup.equip_weapon(_hero.model, wid)
			_hero_anim = String(_args.get("anim", "")).to_lower()
	if String(_args.get("play", "0")) == "1":
		for e: RatEnemy in RatEnemySpawner.spawn_in_level(lvl, {"auto_tick": ai}):
			RatModelSetup.hook(e)
	for spec: String in String(_args.get("spawn", "")).split(",", false):
		var f: PackedStringArray = spec.split(":")
		if f.size() < 3:
			continue
		var e2: RatEnemy = RatEnemySpawner.spawn(lvl, f[0], Vector3(float(f[1]), 0.05, float(f[2])), {"auto_tick": ai})
		if e2 == null:
			continue
		RatModelSetup.hook(e2)
		_face.call_deferred(e2, deg_to_rad(float(f[3]) if f.size() > 3 else 0.0))


func _face(e: Node3D, yaw: float) -> void:
	await get_tree().process_frame
	if is_instance_valid(e):
		e.rotation.y = yaw


func _floats(spec: String, n: int) -> PackedFloat64Array:
	var p: PackedFloat64Array = []
	for s: String in spec.split(","):
		p.append(float(s))
	while p.size() < n:
		p.append(0.0)
	return p


func _place_camera(spec: String) -> void:
	var p: PackedFloat64Array = _floats(spec, 5)
	var cam: Camera3D = Camera3D.new()
	cam.name = "ShotCamera"
	cam.fov = float(_args.get("fov", "70"))
	cam.far = 500.0
	add_child(cam)
	cam.global_position = Vector3(p[0], p[1], p[2])
	cam.rotation = Vector3(deg_to_rad(p[4]), deg_to_rad(p[3]), 0.0)
	cam.make_current()
	_cam = cam


func _fail(msg: String) -> void:
	printerr("SHOT_FAIL " + msg)
	get_tree().quit(1)

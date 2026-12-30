extends Node3D
class_name EffectsPool

const MAX_SMOKE := 220
const MAX_SPARK := 140
const MAX_DEBRIS := 160
const MAX_TRACKS := 240
const MAX_BLOOD := 120
const MAX_FIRES := 160
const MAX_BLOBS := 64

var _smoke_mmi: MultiMeshInstance3D
var _spark_mmi: MultiMeshInstance3D
var _debris_mmi: MultiMeshInstance3D
var _track_mmi: MultiMeshInstance3D
var _blood_mmi: MultiMeshInstance3D
var _blood_pools: Array = []
var _blood_rings: Array[int] = []
var _fire_mmi: MultiMeshInstance3D
var _blob_mmi: MultiMeshInstance3D

var _smokes: Array[Dictionary] = []
var _sparks: Array[Dictionary] = []
var _debris: Array[Dictionary] = []
var _smoke_cursor: int = 0
var _spark_cursor: int = 0
var _debris_cursor: int = 0
var _tracks_ring: int = 0
var _blood_ring: int = 0

var _ambient_fires: Array[Dictionary] = []
var _burst_fires: Array[Dictionary] = []
var _smokestacks: Array[Dictionary] = []
var _fire_tex: Texture2D = null
var _use_batched_fire: bool = false
var _fire_mat: ShaderMaterial = null
var wind_vector: Vector3 = Vector3(2.2, 0.0, 0.9)

# Single reusable dynamic light for muzzle/explosion flashes (avoids light churn on mobile).
var _flash_light: OmniLight3D = null
var _flash_energy: float = 0.0
var _flash_enabled: bool = true
var _particle_scale: float = 1.0

var _corpses: Array[Dictionary] = []
var _corpse_cursor: int = 0
var player_pos: Vector3 = Vector3(99999, 0, 99999)
var _hide_xf := Transform3D(Basis().scaled(Vector3(0.0001, 0.0001, 0.0001)), Vector3(0, -100, 0))

func _ready() -> void:
	# Low-triangle billboard smoke quads (2 tris per puff vs 120 tris per sphere).
	var smoke_qm := QuadMesh.new()
	smoke_qm.size = Vector2(0.72, 0.72)
	var smoke_shader := load("res://shaders/smoke_billboard.gdshader") as Shader
	var smoke_mat: Material
	if smoke_shader != null:
		var shm := ShaderMaterial.new()
		shm.shader = smoke_shader
		smoke_mat = shm
	else:
		var sm := StandardMaterial3D.new()
		sm.vertex_color_use_as_albedo = true
		sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		sm.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		sm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		smoke_mat = sm
	_smoke_mmi = _create_pool(smoke_qm, MAX_SMOKE, false, true, smoke_mat)

	# Round additive billboards, not emissive cubes: the old BoxMesh
	# sparks read as square flashes, worst on muzzle/explosion bursts.
	var spark_qm := QuadMesh.new()
	spark_qm.size = Vector2(0.34, 0.34)
	var spark_shader := load("res://shaders/spark_billboard.gdshader") as Shader
	var spark_mat: Material
	if spark_shader != null:
		var shm := ShaderMaterial.new()
		shm.shader = spark_shader
		spark_mat = shm
	else:
		var sm := StandardMaterial3D.new()
		sm.vertex_color_use_as_albedo = true
		sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		sm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		sm.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		sm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		sm.albedo_texture = ProceduralTextures.get_texture("blob_shadow")
		spark_mat = sm
	_spark_mmi = _create_pool(spark_qm, MAX_SPARK, true, true, spark_mat)

	var deb_bm := BoxMesh.new()
	deb_bm.size = Vector3(0.42, 0.42, 0.42)
	_debris_mmi = _create_pool(deb_bm, MAX_DEBRIS, false, true)

	# Flat textured prints, not thin boxes: the old 2 cm alpha boxes sat at
	# y=0.04, intersecting road/apron slabs (tops ~0.03-0.05) and each other,
	# which read as flicker. A plane 9 cm up with depth-write off and a
	# render priority draws stably above ground decals at this camera angle.
	var track_qm := PlaneMesh.new()
	track_qm.size = Vector2(0.46, 0.58)
	var track_mat := StandardMaterial3D.new()
	track_mat.albedo_texture = ProceduralTextures.get_texture("track_mark")
	track_mat.albedo_color = Color(1.0, 1.0, 1.0, 0.62)
	track_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	track_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	track_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	track_mat.render_priority = 1
	_track_mmi = _create_pool(track_qm, MAX_TRACKS, false, false, track_mat)

	var blood_qm := PlaneMesh.new()
	blood_qm.size = Vector2(2.3, 2.3)
	for bi in 8:
		var blood_mat := StandardMaterial3D.new()
		blood_mat.albedo_texture = load("res://textures/blood_%d.png" % bi)
		blood_mat.albedo_color = Color(1.0, 1.0, 1.0, 0.92)
		blood_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		blood_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		blood_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		blood_mat.render_priority = 1
		_blood_pools.append(_create_pool(blood_qm, 24, false, false, blood_mat))
		_blood_rings.append(0)
	_blood_mmi = _blood_pools[0]

	# Contact blob shadows pool (cheap grounding under player/allies/vehicles).
	var blob_qm := PlaneMesh.new()
	blob_qm.size = Vector2(1.0, 1.0)
	var blob_mat := StandardMaterial3D.new()
	blob_mat.albedo_texture = ProceduralTextures.get_texture("blob_shadow")
	blob_mat.albedo_color = Color(1.0, 1.0, 1.0, 0.38)
	blob_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	blob_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	blob_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	blob_mat.render_priority = 2
	_blob_mmi = _create_pool(blob_qm, MAX_BLOBS, false, false, blob_mat)

	# Batched MultiMesh animated fire billboards (replaces 56 separate Sprite3D draw calls).
	var fire_shader := load("res://shaders/fire_billboard.gdshader") as Shader
	if fire_shader != null:
		_use_batched_fire = true
		var fire_qm := QuadMesh.new()
		fire_qm.size = Vector2(1.85, 2.25)
		_fire_mat = ShaderMaterial.new()
		_fire_mat.shader = fire_shader
		_fire_mmi = _create_pool(fire_qm, MAX_FIRES, false, true, _fire_mat, true)
	else:
		var fire_bm := BoxMesh.new()
		fire_bm.size = Vector3(0.95, 1.45, 0.95)
		var fallback_mat := StandardMaterial3D.new()
		fallback_mat.albedo_color = Color(1.0, 0.55, 0.12)
		fallback_mat.emission_enabled = true
		fallback_mat.emission = Color(1.0, 0.42, 0.08)
		fallback_mat.emission_energy_multiplier = 2.6
		_fire_mmi = _create_pool(fire_bm, MAX_FIRES, true, false, fallback_mat)

	# Reusable flash light for cannon shots / explosions
	_flash_light = OmniLight3D.new()
	_flash_light.light_color = Color(1.0, 0.68, 0.28)
	_flash_light.light_energy = 0.0
	_flash_light.omni_range = 18.0
	_flash_light.shadow_enabled = false
	_flash_light.visible = true # pre-warm: first explosion must not compile/enable cold
	_flash_light.light_energy = 0.01
	_flash_light.position = Vector3(0.0, -50.0, 0.0)
	add_child(_flash_light)

	for i in MAX_SMOKE: _smokes.append({"life": 0.0})
	for i in MAX_SPARK: _sparks.append({"life": 0.0})
	for i in MAX_DEBRIS: _debris.append({"life": 0.0})

func _create_pool(mesh: Mesh, count: int, emissive: bool, vertex_col: bool, custom_mat: Material = null, use_custom: bool = false) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = vertex_col
	mm.use_custom_data = use_custom
	mm.mesh = mesh
	mm.instance_count = count
	for i in count:
		mm.set_instance_transform(i, _hide_xf)
		if use_custom:
			mm.set_instance_custom_data(i, Color(0.0, 10.5, 1.0, 0.0))

	var mat: Material = custom_mat
	if mat == null:
		var sm := StandardMaterial3D.new()
		sm.vertex_color_use_as_albedo = vertex_col
		if emissive:
			sm.albedo_color = Color(1.0, 0.72, 0.25)
			sm.emission_enabled = true
			sm.emission = Color(1.0, 0.58, 0.14)
			sm.emission_energy_multiplier = 2.8
		else:
			sm.roughness = 0.92
		mat = sm

	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	# Instances live all over the map while the pool node sits at the
	# origin; without an explicit AABB the whole pool can be frustum-culled
	# when the camera is far from (0,0,0) — e.g. at the base, x=-1406.0.
	mmi.custom_aabb = AABB(Vector3(-1550.0, -5.0, -250.0), Vector3(1800.0, 60.0, 500.0))
	mmi.material_override = mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)
	return mmi

func set_quality(flash_enabled: bool, particle_scale: float) -> void:
	_flash_enabled = flash_enabled
	_particle_scale = clampf(particle_scale, 0.4, 1.5)
	if not _flash_enabled and _flash_light != null:
		_flash_energy = 0.0
		_flash_light.visible = false

func trigger_flash(pos: Vector3, energy: float = 3.2, radius: float = 18.0, col: Color = Color(1.0, 0.68, 0.28)) -> void:
	if not _flash_enabled or _flash_light == null:
		return
	if energy >= _flash_energy * 0.75:
		_flash_light.position = pos
		_flash_light.light_color = col
		_flash_light.omni_range = radius
		_flash_energy = energy
		_flash_light.light_energy = energy
		_flash_light.visible = true

func update_blob_shadow(slot: int, pos: Vector3, yaw: float, width: float, length: float) -> void:
	if _blob_mmi == null or slot < 0 or slot >= MAX_BLOBS:
		return
	var xf := Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3(width, 1.0, length)), Vector3(pos.x, 0.085, pos.z))
	_blob_mmi.multimesh.set_instance_transform(slot, xf)

func clear_blob_shadow(slot: int) -> void:
	if _blob_mmi == null or slot < 0 or slot >= MAX_BLOBS:
		return
	_blob_mmi.multimesh.set_instance_transform(slot, _hide_xf)

func set_wind(wind: Vector3) -> void:
	wind_vector = wind
	if _fire_mat != null:
		_fire_mat.set_shader_parameter("wind_lean", Vector2(clampf(wind.x * 0.045, -0.45, 0.45), clampf(wind.z * 0.045, -0.45, 0.45)))

func add_ambient_fire(pos: Vector3, fire_scale: float = 1.0) -> void:
	if _ambient_fires.size() >= 44:
		return
	_ambient_fires.append({"pos": pos, "scale": fire_scale, "emit": randf() * 0.3, "phase": randf() * 9.0})

func add_smokestack(pos: Vector3) -> void:
	_smokestacks.append({"pos": pos, "emit": randf() * 0.25})

func spawn_smoke(pos: Vector3, vel: Vector3, col: Color = Color(0.32, 0.33, 0.35), sz: float = 0.65, ttl: float = 0.95, alpha_scale: float = 1.0) -> void:
	var idx := _smoke_cursor
	_smoke_cursor = (_smoke_cursor + 1) % MAX_SMOKE
	_smokes[idx] = {"pos": pos, "vel": vel, "col": col, "size": sz * _particle_scale, "life": ttl, "max_life": ttl, "alpha": clampf(alpha_scale, 0.1, 2.0)}

func spawn_dust(pos: Vector3, vel: Vector3, sz: float = 1.0) -> void:
	spawn_smoke(pos, vel + Vector3(wind_vector.x * 0.35, 0.7, wind_vector.z * 0.35),
		Color(0.55, 0.50, 0.42), 1.15 * sz, 1.25, 0.75)

func spawn_muzzle_flash(pos: Vector3, dir: Vector3, sz: float = 1.0) -> void:
	var cnt := maxi(2, int(round(5.0 * _particle_scale)))
	for k in cnt:
		var spread := Vector3(randf_range(-0.35, 0.35), randf_range(-0.2, 0.35), randf_range(-0.35, 0.35))
		_spawn_spark(pos, (dir + spread).normalized() * randf_range(12.0, 26.0) * sz, sz * 0.22, 0.11)
	if sz >= 1.1:
		trigger_flash(pos + dir * 0.5, 2.8 if sz < 1.8 else 4.2, 16.0 if sz < 1.8 else 24.0)
		# Fireball at the muzzle + smoke ring + ground dust blast.
		if _burst_fires.size() < 12:
			_burst_fires.append({"pos": pos + dir * 0.9, "scale": sz * 0.85, "life": 0.22, "max_life": 0.22, "phase": randf() * 9.0})
		for k in 3:
			var side := Vector3(randf_range(-1, 1), randf_range(-0.25, 0.6), randf_range(-1, 1))
			spawn_smoke(pos + dir * 0.6, dir * randf_range(5.0, 9.0) * sz + side * 1.6, Color(0.62, 0.60, 0.56), 0.85 * sz, 1.15)
		spawn_dust(Vector3(pos.x, 0.35, pos.z) + dir * 2.2, dir * 4.5, sz * 1.1)

func spawn_muzzle_smoke(pos: Vector3, dir: Vector3, scale_v: float = 1.0) -> void:
	spawn_smoke(pos + dir * 0.2, dir * (3.5 * scale_v) + Vector3(0.0, 1.4, 0.0), Color(0.56, 0.56, 0.54), 0.52 * scale_v, 0.62)

func spawn_explosion(pos: Vector3, radius: float = 3.0) -> void:
	var spark_cnt := maxi(4, int(round(8.0 * _particle_scale)))
	for k in spark_cnt:
		var dir := Vector3(randf_range(-1.0, 1.0), randf_range(0.3, 1.4), randf_range(-1.0, 1.0)).normalized()
		_spawn_spark(pos + Vector3(0, 0.4, 0), dir * randf_range(10.0, 24.0), 0.32, 0.32)
	var smoke_cnt := maxi(2, int(round(4.0 * _particle_scale)))
	for k in smoke_cnt:
		var off := Vector3(randf_range(-1.1, 1.1), 0.3 + randf() * 0.6, randf_range(-1.1, 1.1))
		spawn_smoke(pos + off, Vector3(off.x * 1.4, 3.2 + randf() * 2.0, off.z * 1.4), Color(0.18, 0.18, 0.20), 1.15 * (radius / 2.8), 1.35)
	if _burst_fires.size() < 12:
		_burst_fires.append({
			"pos": pos + Vector3(0.0, 0.75 * clampf(radius / 2.8, 0.8, 1.8), 0.0),
			"scale": clampf(radius / 2.1, 0.9, 2.5),
			"life": 0.55,
			"max_life": 0.55,
			"phase": randf() * 9.0
		})
	trigger_flash(pos + Vector3(0.0, 1.2, 0.0), 4.6, clampf(radius * 6.5, 16.0, 32.0))

func spawn_fire(pos: Vector3, scale_v: float = 1.4) -> void:
	# Sustained flame for burning buildings: fireball + dark rising smoke.
	if _burst_fires.size() < 16:
		_burst_fires.append({"pos": pos, "scale": scale_v, "life": 0.85, "max_life": 0.85, "phase": randf() * 9.0})
	spawn_smoke(pos + Vector3(0, 1.6, 0), Vector3(randf_range(-0.4, 0.4), 3.4, randf_range(-0.4, 0.4)), Color(0.13, 0.13, 0.14), 1.25, 1.6)

func spawn_debris(pos: Vector3, col: Color, count: int = 5, size_mul: float = 1.0) -> void:
	var n := maxi(1, int(round(float(count) * _particle_scale)))
	for k in n:
		var idx := _debris_cursor
		_debris_cursor = (_debris_cursor + 1) % MAX_DEBRIS
		var vel := Vector3(randf_range(-6.5, 6.5), randf_range(4.5, 11.5), randf_range(-6.5, 6.5))
		_debris[idx] = {"pos": pos, "vel": vel, "col": col, "size": randf_range(0.22, 0.46) * size_mul, "life": 1.25}

func spawn_tire_track(pos: Vector3, yaw: float) -> void:
	var xf := Transform3D(Basis(Vector3.UP, yaw), Vector3(pos.x, 0.09, pos.z))
	_track_mmi.multimesh.set_instance_transform(_tracks_ring, xf)
	_tracks_ring = (_tracks_ring + 1) % MAX_TRACKS

func spawn_blood(pos: Vector3) -> void:
	# Random splatter variant, rotation, stretch and shade every time.
	var vi := randi() % _blood_pools.size()
	var sc := randf_range(0.8, 1.6)
	var xf := Transform3D(Basis(Vector3.UP, randf() * TAU).scaled(Vector3(sc, 1.0, sc * randf_range(0.75, 1.25))), Vector3(pos.x + randf_range(-0.4, 0.4), 0.045 + randf() * 0.01, pos.z + randf_range(-0.4, 0.4)))
	var mmi: MultiMeshInstance3D = _blood_pools[vi]
	mmi.multimesh.set_instance_transform(_blood_rings[vi], xf)
	_blood_rings[vi] = (_blood_rings[vi] + 1) % 24

func spawn_blood_burst(pos: Vector3, dir: Vector3, big: bool = false) -> void:
	# Spray of droplets + dark red mist + ground pool, instead of one decal.
	var n := int(round((26.0 if big else 14.0) * _particle_scale))
	for k in n:
		var vel := dir * randf_range(2.0, 7.0) + Vector3(randf_range(-2.4, 2.4), randf_range(1.0, 4.2), randf_range(-2.4, 2.4))
		_spawn_spark(pos + Vector3(0, 0.9, 0), vel, randf_range(0.10, 0.22), randf_range(0.35, 0.7), Color(0.62, 0.04, 0.04))
	spawn_smoke(pos + Vector3(0, 0.9, 0), dir * 1.2 + Vector3(0, 0.8, 0), Color(0.42, 0.05, 0.05), 1.15 if big else 0.8, 0.85, 0.85)
	spawn_blood(pos)
	spawn_blood(pos + dir * 0.8)

func spawn_corpse(pos: Vector3, yaw: float, variant: int, vel: Vector3) -> void:
	if _corpses.size() >= 36:
		var old: Dictionary = _corpses[_corpse_cursor % _corpses.size()]
		(old["node"] as Node).queue_free()
		_corpses.remove_at(_corpse_cursor % _corpses.size())
	var scene: PackedScene = load("res://models/zombies/lod_%d.glb" % (variant % 12))
	var inst: Node3D = scene.instantiate()
	var holder := Node3D.new()
	holder.position = pos + Vector3(0, 0.25, 0)
	holder.rotation.y = yaw
	inst.rotation.x = -PI * 0.5
	inst.scale = Vector3(0.84, 0.84, 0.84)
	for mi in inst.find_children("*", "MeshInstance3D", true, false):
		var m := (mi as MeshInstance3D).mesh.surface_get_material(0) if (mi as MeshInstance3D).mesh != null else null
		if m is StandardMaterial3D:
			var dup := (m as StandardMaterial3D).duplicate() as StandardMaterial3D
			dup.cull_mode = BaseMaterial3D.CULL_DISABLED
			(mi as MeshInstance3D).set_surface_override_material(0, dup)
	holder.add_child(inst)
	add_child(holder)
	_corpses.append({"node": holder, "vel": vel, "spin": randf_range(-4.0, 4.0), "life": 14.0, "rest": vel.length() < 1.0})
	_corpse_cursor += 1

func _tick_corpses(dt: float) -> void:
	var i := _corpses.size() - 1
	while i >= 0:
		var c: Dictionary = _corpses[i]
		var node: Node3D = c["node"]
		var vel: Vector3 = c["vel"]
		c["life"] = float(c["life"]) - dt
		if float(c["life"]) <= 0.0:
			node.queue_free()
			_corpses.remove_at(i)
			i -= 1
			continue
		# BTR pushes / runs over corpses
		var dx := node.position.x - player_pos.x
		var dz := node.position.z - player_pos.z
		var d2 := dx * dx + dz * dz
		if d2 < 7.3 and d2 > 0.01:
			var d := sqrt(d2)
			vel += Vector3(dx / d, 0.35, dz / d) * dt * 26.0
			c["rest"] = false
		if not bool(c["rest"]):
			vel.y -= 14.0 * dt
			node.position += vel * dt
			node.rotation.y += float(c["spin"]) * dt
			if node.position.y <= 0.25:
				node.position.y = 0.25
				if absf(vel.y) > 2.2:
					vel.y = -vel.y * 0.32
					vel.x *= 0.62
					vel.z *= 0.62
					spawn_blood(node.position)
				else:
					vel.y = 0.0
					vel.x = move_toward(vel.x, 0.0, dt * 9.0)
					vel.z = move_toward(vel.z, 0.0, dt * 9.0)
					if vel.length() < 0.4:
						c["rest"] = true
		c["vel"] = vel
		i -= 1

func _spawn_spark(pos: Vector3, vel: Vector3, sz: float, ttl: float, col: Color = Color(1.0, 0.72, 0.30)) -> void:
	var idx := _spark_cursor
	_spark_cursor = (_spark_cursor + 1) % MAX_SPARK
	_sparks[idx] = {"pos": pos, "vel": vel, "size": sz, "life": ttl, "max_life": ttl, "col": col}

func tick(dt: float, t: float, cam_pos: Vector3) -> void:
	_tick_corpses(dt)
	if _flash_energy > 0.0 and _flash_light != null:
		_flash_energy = maxf(0.0, _flash_energy - dt * 18.0)
		_flash_light.light_energy = _flash_energy
		if _flash_energy <= 0.01:
			_flash_light.visible = false

	var f_mm := _fire_mmi.multimesh
	var f_idx := 0
	for fi in _ambient_fires.size():
		var f: Dictionary = _ambient_fires[fi]
		var fp: Vector3 = f["pos"]
		var sc: float = f["scale"]
		var pulse := sc * (0.86 + 0.24 * sin(t * 10.0 + float(fi) * 1.9))
		if _use_batched_fire:
			# Three layered tongues: bright core, main body, outer lick
			var layers := [[0.62, 0.95, 0.0, 0.0], [1.0, 1.18, 0.45, 0.35], [1.28, 0.92, 0.85, -0.4]] if _particle_scale > 0.9 else [[0.8, 1.05, 0.2, 0.0], [1.25, 0.95, 0.8, -0.3]]
			for li in layers.size():
				if f_idx >= MAX_FIRES:
					break
				var lay: Array = layers[li]
				var ls := pulse * float(lay[0])
				var off := Vector3(float(lay[3]) * pulse * 0.35, 0.58 * pulse * float(lay[1]), float(lay[3]) * pulse * 0.2)
				f_mm.set_instance_transform(f_idx, Transform3D(Basis().scaled(Vector3(ls, ls * float(lay[1]), ls)), fp + off))
				if f_mm.use_colors: f_mm.set_instance_color(f_idx, Color(1.2, 1.0, 0.9, 0.94))
				f_mm.set_instance_custom_data(f_idx, Color(float(f.get("phase", 0.0)) + float(li) * 1.7, 11.0, 0.94, float(lay[2])))
				f_idx += 1
		elif f_idx < MAX_FIRES:
			f_mm.set_instance_transform(f_idx, Transform3D(Basis(Vector3.UP, t * 2.5 + float(fi)).scaled(Vector3(pulse * 0.7, pulse, pulse * 0.7)), fp))
			f_idx += 1
		f["emit"] = float(f["emit"]) - dt
		if float(f["emit"]) <= 0.0:
			f["emit"] = 0.24
			if fp.distance_squared_to(cam_pos) < 16000.0:
				spawn_smoke(
					fp + Vector3(randf_range(-0.25, 0.25), 0.7, randf_range(-0.25, 0.25)),
					Vector3(wind_vector.x * 0.55 + randf_range(-0.5, 0.5), 2.5 + randf_range(-0.3, 0.6), wind_vector.z * 0.55 + randf_range(-0.4, 0.4)),
					Color(0.38, 0.37, 0.35),
					1.05 * sc,
					1.45
				)

	var bi := _burst_fires.size() - 1
	while bi >= 0:
		var bf: Dictionary = _burst_fires[bi]
		var blife := float(bf["life"]) - dt
		bf["life"] = blife
		if blife <= 0.0:
			_burst_fires.remove_at(bi)
		elif f_idx < MAX_FIRES:
			var ratio := clampf(blife / float(bf["max_life"]), 0.0, 1.0)
			var bsc := float(bf["scale"]) * (0.75 + (1.0 - ratio) * 0.9)
			var bpos := (bf["pos"] as Vector3) + Vector3(0.0, (1.0 - ratio) * 1.1, 0.0)
			f_mm.set_instance_transform(f_idx, Transform3D(Basis().scaled(Vector3(bsc, bsc * 1.1, bsc)), bpos))
			if _use_batched_fire:
				if f_mm.use_colors: f_mm.set_instance_color(f_idx, Color(1.35, 1.05, 0.85, ratio))
				f_mm.set_instance_custom_data(f_idx, Color(float(bf["phase"]), 16.0, ratio, 0.0))
			f_idx += 1
		bi -= 1
	while f_idx < MAX_FIRES:
		f_mm.set_instance_transform(f_idx, _hide_xf)
		f_idx += 1

	for st in _smokestacks:
		st["emit"] = float(st["emit"]) - dt
		if float(st["emit"]) <= 0.0:
			st["emit"] = 0.28
			var sp: Vector3 = st["pos"]
			if sp.distance_squared_to(cam_pos) < 25000.0:
				spawn_smoke(sp, Vector3(2.2, 4.2, 0.8), Color(0.34, 0.35, 0.37), 2.1, 2.4)

	var smm := _smoke_mmi.multimesh
	for i in MAX_SMOKE:
		var s: Dictionary = _smokes[i]
		var life := float(s["life"])
		if life <= 0.0:
			continue
		life -= dt
		s["life"] = life
		if life <= 0.0:
			smm.set_instance_transform(i, _hide_xf)
			continue
		var p: Vector3 = s["pos"] + (s["vel"] as Vector3) * dt
		s["pos"] = p
		var age_t := 1.0 - (life / float(s["max_life"]))
		var sc := float(s["size"]) * (0.90 + age_t * 1.10)
		var base_col: Color = s["col"]
		var alpha := clampf((1.0 - age_t) * 0.42 * float(s.get("alpha", 1.0)), 0.0, 0.72)
		smm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ONE * sc), p))
		if smm.use_colors: smm.set_instance_color(i, Color(base_col.r, base_col.g, base_col.b, alpha))

	var kmm := _spark_mmi.multimesh
	for i in MAX_SPARK:
		var k: Dictionary = _sparks[i]
		var life := float(k["life"])
		if life <= 0.0:
			continue
		life -= dt
		k["life"] = life
		if life <= 0.0:
			kmm.set_instance_transform(i, _hide_xf)
			continue
		var p: Vector3 = k["pos"] + (k["vel"] as Vector3) * dt
		k["pos"] = p
		# Shrink + alpha-fade over life so flashes never pop as squares.
		var ratio := clampf(life / maxf(0.01, float(k.get("max_life", life))), 0.0, 1.0)
		var sc := float(k["size"]) * (0.45 + 0.55 * ratio)
		kmm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3(sc, sc, sc)), p))
		if kmm.use_colors:
			var kc: Color = k.get("col", Color(1.0, 0.72, 0.30))
			kmm.set_instance_color(i, Color(kc.r, kc.g, kc.b, ratio))

	var dmm := _debris_mmi.multimesh
	for i in MAX_DEBRIS:
		var d: Dictionary = _debris[i]
		var life := float(d["life"])
		if life <= 0.0:
			continue
		life -= dt
		d["life"] = life
		if life <= 0.0:
			dmm.set_instance_transform(i, _hide_xf)
			continue
		var v: Vector3 = d["vel"]
		v.y -= 24.0 * dt
		var p: Vector3 = d["pos"] + v * dt
		if p.y < 0.15:
			p.y = 0.15
			v.y = -v.y * 0.35
			v.x *= 0.65
			v.z *= 0.65
		d["vel"] = v
		d["pos"] = p
		dmm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, life * 4.0).scaled(Vector3.ONE * float(d["size"])), p))
		if dmm.use_colors: dmm.set_instance_color(i, d.get("col", Color(0.5, 0.5, 0.5)))

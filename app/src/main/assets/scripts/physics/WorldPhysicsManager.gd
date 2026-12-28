extends Node
class_name WorldPhysicsManager

const GridCls := preload("res://scripts/core/SpatialHashGrid.gd")
const Cfg := preload("res://scripts/core/GameConfig.gd")

var boxes: Array[Dictionary] = []
var wrecks: Array[Dictionary] = []
var props: Array[Dictionary] = []
var crates: Array[Dictionary] = []
var voxel_sys: Node = null
var _ram_fx_cd: float = 0.0

var _box_grid: SpatialHashGrid = GridCls.new(Cfg.PHYSICS_CELL_SIZE)
var _wreck_grid: SpatialHashGrid = GridCls.new(Cfg.PHYSICS_CELL_SIZE)
var _prop_grid: SpatialHashGrid = GridCls.new(Cfg.PHYSICS_CELL_SIZE)
var _crate_grid: SpatialHashGrid = GridCls.new(Cfg.PHYSICS_CELL_SIZE)
var _tmp_ids: Array[int] = []

func clear_all() -> void:
	boxes.clear()
	wrecks.clear()
	props.clear()
	crates.clear()
	_box_grid.clear()
	_wreck_grid.clear()
	_prop_grid.clear()
	_crate_grid.clear()

func register_box(cx: float, cz: float, hw: float, hd: float, height: float = 6.0) -> void:
	var id := boxes.size()
	boxes.append({"cx": cx, "cz": cz, "hw": hw, "hd": hd, "height": height})
	_box_grid.insert_aabb(id, cx, cz, hw, hd)

func register_breakable_box(cx: float, cz: float, hw: float, hd: float, height: float = 1.0) -> int:
	var id := boxes.size()
	boxes.append({"cx": cx, "cz": cz, "hw": hw, "hd": hd, "height": height, "breakable": true, "broken": false})
	_box_grid.insert_aabb(id, cx, cz, hw, hd)
	return id

func break_box(id: int) -> void:
	if id >= 0 and id < boxes.size():
		boxes[id]["broken"] = true
		boxes[id]["hw"] = 0.0
		boxes[id]["hd"] = 0.0
		boxes[id]["height"] = 0.0

# Segment vs static AABBs (base walls, buildings). Returns the nearest hit
# as {"hit": true, "pos": Vector3, "t": float} or {"hit": false}. A box the
# segment starts inside is skipped so a muzzle near a wall can still fire
# outward; height is honoured so shells can arc over a fence.
func hit_static_segment(p0: Vector3, p1: Vector3, hit_r: float = 0.0) -> Dictionary:
	var seg := p1 - p0
	var best_t := 2.0
	var seg_ids: Array[int] = []
	_box_grid.query_segment(p0, p1, hit_r + 0.5, seg_ids)
	for bid in seg_ids:
		var b: Dictionary = boxes[bid]
		var min_x := float(b["cx"]) - float(b["hw"]) - hit_r
		var max_x := float(b["cx"]) + float(b["hw"]) + hit_r
		var min_z := float(b["cz"]) - float(b["hd"]) - hit_r
		var max_z := float(b["cz"]) + float(b["hd"]) + hit_r
		if p0.x >= min_x and p0.x <= max_x and p0.z >= min_z and p0.z <= max_z:
			continue
		var t_lo := 0.0
		var t_hi := 1.0
		var ok := true
		# Slab test in XZ.
		for axis in 2:
			var o := p0.x if axis == 0 else p0.z
			var d := seg.x if axis == 0 else seg.z
			var mn := min_x if axis == 0 else min_z
			var mx := max_x if axis == 0 else max_z
			if absf(d) < 0.000001:
				if o < mn or o > mx:
					ok = false
					break
			else:
				var ta := (mn - o) / d
				var tb := (mx - o) / d
				if ta > tb:
					var tmp := ta
					ta = tb
					tb = tmp
				t_lo = maxf(t_lo, ta)
				t_hi = minf(t_hi, tb)
				if t_lo > t_hi:
					ok = false
					break
		if not ok or t_lo > 1.0 or t_lo >= best_t:
			continue
		var hit_y := p0.y + seg.y * t_lo
		if hit_y > float(b.get("height", 6.0)):
			continue
		best_t = t_lo
	if best_t > 1.0:
		return {"hit": false}
	return {"hit": true, "pos": p0 + seg * best_t, "t": best_t}

func register_prop_circle(x: float, z: float, r: float) -> void:
	var id := props.size()
	props.append({"x": x, "z": z, "r": r})
	_prop_grid.insert_circle(id, x, z, r)

func register_wreck_circle(x: float, z: float, r: float, node_ref: Node3D = null, burning: bool = false) -> void:
	var id := wrecks.size()
	wrecks.append({
		"id": id,
		"x": x, "z": z, "r": r, "node": node_ref,
		"vx": 0.0, "vz": 0.0, "hp": 110.0, "max_hp": 110.0,
		"destroyed": false, "burning": burning, "crushed": 0.0, "spin": 0.0
	})
	_wreck_grid.insert_circle(id, x, z, r)

func register_crate(x: float, z: float, r: float, node_ref: Node3D, kind: String = "wood", hp: float = 28.0) -> void:
	var id := crates.size()
	crates.append({
		"id": id,
		"x": x, "z": z, "r": r, "node": node_ref, "kind": kind,
		"hp": hp, "max_hp": hp, "alive": true, "vx": 0.0, "vz": 0.0, "spin": 0.0
	})
	_crate_grid.insert_circle(id, x, z, r)

func tick(dt: float, effects: Node, audio: Node, zombie_sys: Node) -> void:
	if _ram_fx_cd > 0.0:
		_ram_fx_cd = maxf(0.0, _ram_fx_cd - dt)

	for w in wrecks:
		var vx := float(w["vx"])
		var vz := float(w["vz"])
		if absf(vx) > 0.08 or absf(vz) > 0.08:
			var nx := float(w["x"]) + vx * dt
			var nz := float(w["z"]) + vz * dt
			var wr_col := float(w["r"]) * 0.85
			# Keep pushed wrecks inside map bounds and outside buildings (broadphase queried)
			var blocked := false
			_box_grid.query_radius(nx, nz, wr_col, _tmp_ids)
			for bid in _tmp_ids:
				var b: Dictionary = boxes[bid]
				var res := _push_circle_out_of_box(nx, nz, wr_col, b["cx"], b["cz"], b["hw"], b["hd"])
				if bool(res["hit"]):
					nx = float(res["x"])
					nz = float(res["z"])
					blocked = true
			if voxel_sys != null and voxel_sys.has_method("resolve_circle_against_buildings"):
				var vres: Dictionary = voxel_sys.resolve_circle_against_buildings(Vector3(nx, 0.0, nz), wr_col)
				if bool(vres.get("hit", false)):
					var vp: Vector3 = vres["pos"]
					nx = vp.x; nz = vp.z
					blocked = true
			w["x"] = Cfg.clamp_wreck_x(nx)
			w["z"] = Cfg.clamp_wreck_z(nz)
			_wreck_grid.update_circle(int(w["id"]), float(w["x"]), float(w["z"]), float(w["r"]))
			var drag := exp(-(6.5 if blocked else 3.8) * dt)
			w["vx"] = vx * drag * (-0.35 if blocked else 1.0)
			w["vz"] = vz * drag * (-0.35 if blocked else 1.0)

			# Shoved cars also crush zombies in their path!
			if zombie_sys != null and (vx * vx + vz * vz) > 12.0:
				zombie_sys.apply_splash(Vector3(float(w["x"]), 0.0, float(w["z"])), float(w["r"]) + 0.8, 120.0, effects, audio)

			var wn: Node3D = w.get("node", null)
			if wn != null and is_instance_valid(wn):
				wn.position.x = float(w["x"])
				wn.position.z = float(w["z"])
				wn.rotation.y += float(w["spin"]) * dt
			w["spin"] = float(w["spin"]) * exp(-4.2 * dt)

	for c in crates:
		if not bool(c["alive"]):
			continue
		var vx := float(c["vx"])
		var vz := float(c["vz"])
		if absf(vx) > 0.05 or absf(vz) > 0.05:
			c["x"] = Cfg.clamp_wreck_x(float(c["x"]) + vx * dt)
			c["z"] = Cfg.clamp_wreck_z(float(c["z"]) + vz * dt)
			_crate_grid.update_circle(int(c["id"]), float(c["x"]), float(c["z"]), float(c["r"]))
			var drag := exp(-5.0 * dt)
			c["vx"] = vx * drag
			c["vz"] = vz * drag
			var cn: Node3D = c.get("node", null)
			if cn != null and is_instance_valid(cn):
				cn.position.x = float(c["x"])
				cn.position.z = float(c["z"])
				cn.rotation.y += float(c["spin"]) * dt
			c["spin"] = float(c["spin"]) * exp(-4.0 * dt)

func resolve_circle(pos: Vector3, radius: float, speed_mag: float = 0.0, push_wrecks: bool = false, player: Node = null, effects: Node = null, audio: Node = null, zombie_sys: Node = null) -> Dictionary:
	var p := Vector3(pos.x, pos.y, pos.z)
	var hit := false
	var speed_mult := 1.0

	var hit_box_ids: Array[int] = []
	_box_grid.query_radius(p.x, p.z, radius, hit_box_ids)
	for bid in hit_box_ids:
		var b: Dictionary = boxes[bid]
		if bool(b.get("broken", false)):
			continue
		var res := _push_circle_out_of_box(p.x, p.z, radius, b["cx"], b["cz"], b["hw"], b["hd"])
		if res["hit"]:
			p.x = res["x"]
			p.z = res["z"]
			hit = true

	if voxel_sys != null and voxel_sys.has_method("resolve_circle_against_buildings"):
		var vres: Dictionary = voxel_sys.resolve_circle_against_buildings(p, radius)
		if bool(vres.get("hit", false)):
			p = vres["pos"]
			hit = true

	# Destructible crates / barrels / ammo pickups (broadphase queried)
	var hit_crate_ids: Array[int] = []
	_crate_grid.query_radius(p.x, p.z, radius + 1.5, hit_crate_ids)
	for cid in hit_crate_ids:
		var c: Dictionary = crates[cid]
		if not bool(c["alive"]):
			continue
		var dx := p.x - float(c["x"])
		var dz := p.z - float(c["z"])
		var min_d := radius + float(c["r"])
		var d2 := dx * dx + dz * dz
		if d2 < min_d * min_d:
			var kind := String(c["kind"])
			if push_wrecks:
				if kind == "ammo":
					if player != null and player.has_method("add_ammo"):
						player.add_ammo(Cfg.AMMO_CRATE_AMOUNT)
					_destroy_crate(c, effects, audio, zombie_sys, false)
					continue
				if speed_mag >= 3.2:
					_destroy_crate(c, effects, audio, zombie_sys, true)
					speed_mult = minf(speed_mult, 0.92 if kind == "wood" else 0.78)
					continue
				else:
					var d := maxf(0.001, sqrt(d2))
					c["vx"] = -(dx / d) * 4.5
					c["vz"] = -(dz / d) * 4.5
					c["spin"] = randf_range(-4.0, 4.0)
			else:
				var d := maxf(0.001, sqrt(d2))
				var ov := min_d - d
				p.x += (dx / d) * ov
				p.z += (dz / d) * ov
				hit = true

	# Parked/wrecked sedans: push, crush, and destroy! (broadphase queried)
	var hit_wreck_ids: Array[int] = []
	_wreck_grid.query_radius(p.x, p.z, radius + 2.5, hit_wreck_ids)
	for wid in hit_wreck_ids:
		var w: Dictionary = wrecks[wid]
		var dx := p.x - float(w["x"])
		var dz := p.z - float(w["z"])
		var wr := float(w["r"]) * (0.76 if bool(w["destroyed"]) else 1.0)
		var min_d := radius + wr
		var d2 := dx * dx + dz * dz
		if d2 < min_d * min_d:
			var d := maxf(0.001, sqrt(d2))
			var overlap := min_d - d
			var nx := dx / d
			var nz := dz / d
			if push_wrecks:
				var mass_ratio := 1.0
				var ram_pow := 1.0
				if player != null:
					mass_ratio = clampf(float(player.spec.get("mass", 13.6)) / 13.6, 0.7, 5.0)
					ram_pow = clampf(float(player.spec.get("ram_power", 1.0)), 0.7, 2.8)
				var is_dead := bool(w["destroyed"])
				if is_dead:
					var dead_push := clampf(0.45 * sqrt(mass_ratio), 0.35, 0.85)
					w["x"] = float(w["x"]) - nx * (overlap * dead_push)
					w["z"] = float(w["z"]) - nz * (overlap * dead_push)
					w["vx"] = float(w["vx"]) - nx * maxf(3.0, speed_mag * 0.65 * sqrt(mass_ratio))
					w["vz"] = float(w["vz"]) - nz * maxf(3.0, speed_mag * 0.65 * sqrt(mass_ratio))
					w["spin"] = randf_range(-2.2, 2.2)
					_wreck_grid.update_circle(int(w["id"]), float(w["x"]), float(w["z"]), float(w["r"]))
					p.x += nx * (overlap * maxf(0.08, 0.28 / sqrt(mass_ratio)))
					p.z += nz * (overlap * maxf(0.08, 0.28 / sqrt(mass_ratio)))
					speed_mult = minf(speed_mult, clampf(0.84 + (ram_pow - 1.0) * 0.08, 0.80, 0.96))
					var wn_d: Node3D = w.get("node", null)
					if wn_d != null and is_instance_valid(wn_d):
						wn_d.position.x = float(w["x"])
						wn_d.position.z = float(w["z"])
				elif speed_mag > 3.6:
					var push_k := clampf((speed_mag / 14.0) * (0.7 + 0.3 * ram_pow), 0.35, 0.94)
					w["x"] = float(w["x"]) - nx * (overlap * push_k)
					w["z"] = float(w["z"]) - nz * (overlap * push_k)
					w["vx"] = float(w["vx"]) - nx * (speed_mag * (0.95 + 0.28 * ram_pow))
					w["vz"] = float(w["vz"]) - nz * (speed_mag * (0.95 + 0.28 * ram_pow))
					w["spin"] = randf_range(-3.6, 3.6) * clampf(speed_mag / 12.0, 0.4, 1.35)
					_wreck_grid.update_circle(int(w["id"]), float(w["x"]), float(w["z"]), float(w["r"]))
					p.x += nx * (overlap * maxf(0.06, (1.0 - push_k * 0.72) / sqrt(mass_ratio)))
					p.z += nz * (overlap * maxf(0.06, (1.0 - push_k * 0.72) / sqrt(mass_ratio)))
					w["crushed"] = clampf(float(w["crushed"]) + speed_mag * 0.045, 0.0, 0.55)
					var wn: Node3D = w.get("node", null)
					if wn != null and is_instance_valid(wn):
						wn.scale.y = 1.0 - float(w["crushed"])
						wn.position.x = float(w["x"])
						wn.position.z = float(w["z"])
					_damage_wreck(w, (20.0 + speed_mag * 5.8) * ram_pow, effects, audio, zombie_sys)
					var base_mult := 0.76 if speed_mag > 9.0 else 0.58
					speed_mult = minf(speed_mult, clampf(base_mult + (ram_pow - 1.0) * 0.14, 0.55, 0.94))
					if _ram_fx_cd <= 0.0 and effects != null:
						_ram_fx_cd = 0.15
						effects.spawn_debris(Vector3(float(w["x"]), 0.95, float(w["z"])), Color(0.75, 0.65, 0.42), 5)
						effects.spawn_explosion(Vector3(float(w["x"]), 0.75, float(w["z"])), 1.3)
				else:
					p.x += nx * overlap
					p.z += nz * overlap
					hit = true
			else:
				p.x += nx * overlap
				p.z += nz * overlap
				hit = true

	var hit_prop_ids: Array[int] = []
	_prop_grid.query_radius(p.x, p.z, radius + 2.0, hit_prop_ids)
	for pid in hit_prop_ids:
		var pr: Dictionary = props[pid]
		var dx := p.x - float(pr["x"])
		var dz := p.z - float(pr["z"])
		var min_d := radius + float(pr["r"])
		var d2 := dx * dx + dz * dz
		if d2 < min_d * min_d:
			var d := maxf(0.001, sqrt(d2))
			var overlap := min_d - d
			p.x += (dx / d) * overlap
			p.z += (dz / d) * overlap
			hit = true

	return {"pos": p, "hit": hit, "speed_mult": speed_mult}

func hit_destructible_segment(p0: Vector3, p1: Vector3, hit_r: float, dmg: float, effects: Node, audio: Node, zombie_sys: Node) -> bool:
	var seg := p1 - p0
	var seg_len2 := maxf(0.0001, seg.length_squared())

	var seg_crate_ids: Array[int] = []
	_crate_grid.query_segment(p0, p1, hit_r + 1.5, seg_crate_ids)
	for cid in seg_crate_ids:
		var c: Dictionary = crates[cid]
		if not bool(c["alive"]):
			continue
		var cp := Vector3(float(c["x"]), 0.65, float(c["z"]))
		var t := clampf((cp - p0).dot(seg) / seg_len2, 0.0, 1.0)
		var closest := p0 + seg * t
		var rr := hit_r + float(c["r"])
		if closest.distance_squared_to(cp) <= rr * rr:
			c["hp"] = float(c["hp"]) - dmg
			if float(c["hp"]) <= 0.0:
				_destroy_crate(c, effects, audio, zombie_sys, true)
			return true

	var seg_wreck_ids: Array[int] = []
	_wreck_grid.query_segment(p0, p1, hit_r + 2.5, seg_wreck_ids)
	for wid in seg_wreck_ids:
		var w: Dictionary = wrecks[wid]
		if bool(w["destroyed"]):
			continue
		var wp := Vector3(float(w["x"]), 0.9, float(w["z"]))
		var t := clampf((wp - p0).dot(seg) / seg_len2, 0.0, 1.0)
		var closest := p0 + seg * t
		var rr := hit_r + float(w["r"]) * 0.92
		if closest.distance_squared_to(wp) <= rr * rr:
			_damage_wreck(w, dmg, effects, audio, zombie_sys)
			return true

	return false

func apply_explosion(center: Vector3, radius: float, max_dmg: float, effects: Node, audio: Node, zombie_sys: Node) -> void:
	var r2 := radius * radius
	var exp_crate_ids: Array[int] = []
	_crate_grid.query_radius(center.x, center.z, radius + 1.5, exp_crate_ids)
	for cid in exp_crate_ids:
		var c: Dictionary = crates[cid]
		if not bool(c["alive"]):
			continue
		var dx := float(c["x"]) - center.x
		var dz := float(c["z"]) - center.z
		var d2 := dx * dx + dz * dz
		if d2 <= r2:
			c["hp"] = float(c["hp"]) - max_dmg
			if float(c["hp"]) <= 0.0:
				_destroy_crate(c, effects, audio, zombie_sys, true)
	var exp_wreck_ids: Array[int] = []
	_wreck_grid.query_radius(center.x, center.z, radius * 1.15 + 2.5, exp_wreck_ids)
	for wid in exp_wreck_ids:
		var w: Dictionary = wrecks[wid]
		if bool(w["destroyed"]):
			continue
		var dx := float(w["x"]) - center.x
		var dz := float(w["z"]) - center.z
		var d2 := dx * dx + dz * dz
		if d2 <= r2 * 1.15:
			var falloff := clampf(1.0 - sqrt(d2) / maxf(0.1, radius * 1.1), 0.3, 1.0)
			_damage_wreck(w, max_dmg * falloff, effects, audio, zombie_sys)

func _damage_wreck(w: Dictionary, dmg: float, effects: Node, audio: Node, zombie_sys: Node) -> void:
	if bool(w["destroyed"]):
		return
	var prev_stage := int(w.get("stage", 0))
	w["hp"] = float(w["hp"]) - dmg
	var hp_ratio := clampf(float(w["hp"]) / maxf(1.0, float(w["max_hp"])), 0.0, 1.0)
	var new_stage := 0 if hp_ratio > 0.66 else (1 if hp_ratio > 0.33 else 2)
	var wn: Node3D = w.get("node", null)
	if wn != null and is_instance_valid(wn) and new_stage > prev_stage:
		w["stage"] = new_stage
		# Stepped realistic sag/tilt deformation WITHOUT flattening wheels into a pancake!
		var sag_y := 0.92 if new_stage == 1 else 0.82
		wn.scale = Vector3(1.03 if new_stage == 2 else 1.01, sag_y, 0.98 if new_stage == 2 else 0.99)
		wn.rotation.z = (0.06 if (int(w["id"]) % 2 == 0) else -0.06) * float(new_stage)
		wn.rotation.x = 0.04 * float(new_stage)
		ExternalAssetLoader.tint_meshes(wn, Color(0.58, 0.54, 0.50), 0.18 if new_stage == 1 else 0.34)
		if effects != null:
			effects.spawn_debris(Vector3(float(w["x"]), 0.85, float(w["z"])), Color(0.32, 0.30, 0.28), 6)
	if float(w["hp"]) <= 0.0:
		w["destroyed"] = true
		w["stage"] = 3
		var wp := Vector3(float(w["x"]), 0.7, float(w["z"]))
		if wn != null and is_instance_valid(wn):
			wn.scale = Vector3(1.04, 0.78, 0.96)
			wn.rotation.z = (0.14 if (int(w["id"]) % 2 == 0) else -0.14)
			wn.rotation.x = 0.09
			ExternalAssetLoader.tint_meshes(wn, Color(0.24, 0.21, 0.20), 0.58)
		if effects != null:
			effects.spawn_explosion(wp, 4.2)
			effects.spawn_debris(wp + Vector3(0.0, 0.45, 0.0), Color(0.22, 0.20, 0.19), 12)
			if not bool(w["burning"]):
				w["burning"] = true
				effects.add_ambient_fire(wp + Vector3(0.0, 0.15, 0.0), 1.35)
		if audio != null:
			audio.play_explosion(true)
		if zombie_sys != null:
			zombie_sys.apply_splash(wp, 6.0, 130.0, effects, audio)
		var bus := get_node_or_null("/root/EventBus")
		if bus != null:
			bus.emit_signal("wreck_destroyed", wp, bool(w["burning"]))

func _destroy_crate(c: Dictionary, effects: Node, audio: Node, zombie_sys: Node, explode_barrel: bool) -> void:
	if not bool(c["alive"]):
		return
	c["alive"] = false
	_crate_grid.remove(int(c["id"]))
	var pos := Vector3(float(c["x"]), 0.55, float(c["z"]))
	var kind := String(c["kind"])
	var cn: Node3D = c.get("node", null)
	if cn != null and is_instance_valid(cn):
		cn.queue_free()
		c["node"] = null
	var bus := get_node_or_null("/root/EventBus")
	if bus != null:
		bus.emit_signal("crate_destroyed", kind, pos)
	if effects != null:
		if kind == "ammo":
			effects.spawn_debris(pos, Color(0.32, 0.78, 0.34), 6)
			effects.spawn_muzzle_flash(pos, Vector3.UP, 0.9)
		elif kind == "barrel" and explode_barrel:
			effects.spawn_explosion(pos, 5.0)
			effects.spawn_debris(pos, Color(0.68, 0.16, 0.12), 10)
			effects.add_ambient_fire(Vector3(pos.x, 0.2, pos.z), 1.15)
		else:
			effects.spawn_debris(pos, Color(0.58, 0.40, 0.20), 8)
	if audio != null:
		if kind == "barrel" and explode_barrel:
			audio.play_explosion(true)
		elif kind == "ammo":
			audio.play_reload()
		elif audio.has_method("play_zombie_hit"):
			audio.play_zombie_hit()
	if kind == "barrel" and explode_barrel and zombie_sys != null:
		zombie_sys.apply_splash(pos, 6.5, 160.0, effects, audio)
		apply_explosion(pos, 5.5, 95.0, effects, audio, zombie_sys)

func resolve_obb(center: Vector3, yaw: float, half_w: float, half_l: float, player_pos: Vector3 = Vector3(9999, 0, 9999), player_r: float = 0.0) -> Dictionary:
	var fwd := Vector3(-sin(yaw), 0.0, -cos(yaw))
	var offsets: Array[float] = [0.0, half_l * 0.55, -half_l * 0.55]
	var cur := Vector3(center.x, center.y, center.z)
	var any_hit := false
	for off in offsets:
		var sp: Vector3 = cur + fwd * off
		var res := resolve_circle(sp, half_w, 4.0, false)
		if bool(res["hit"]):
			var corr: Vector3 = res["pos"] - sp
			cur.x += corr.x
			cur.z += corr.z
			any_hit = true
		if player_r > 0.0:
			var dx: float = sp.x - player_pos.x
			var dz: float = sp.z - player_pos.z
			var min_d: float = half_w + player_r
			var d2: float = dx * dx + dz * dz
			if d2 < min_d * min_d:
				var d: float = maxf(0.001, sqrt(d2))
				var ov: float = min_d - d
				cur.x += (dx / d) * ov
				cur.z += (dz / d) * ov
				any_hit = true
	return {"pos": cur, "hit": any_hit}

func is_point_blocked(x: float, z: float, margin: float = 0.6) -> bool:
	_box_grid.query_radius(x, z, margin, _tmp_ids)
	for bid in _tmp_ids:
		var b: Dictionary = boxes[bid]
		if absf(x - float(b["cx"])) < float(b["hw"]) + margin and absf(z - float(b["cz"])) < float(b["hd"]) + margin:
			return true
	if voxel_sys != null and voxel_sys.has_method("is_point_inside_building"):
		if voxel_sys.is_point_inside_building(x, z, margin):
			return true
	_wreck_grid.query_radius(x, z, margin + 2.5, _tmp_ids)
	for wid in _tmp_ids:
		var w: Dictionary = wrecks[wid]
		var dx := x - float(w["x"])
		var dz := z - float(w["z"])
		var rr := float(w["r"]) + margin
		if dx * dx + dz * dz < rr * rr:
			return true
	return false

static func _push_circle_out_of_box(px: float, pz: float, r: float, cx: float, cz: float, hw: float, hd: float) -> Dictionary:
	var near_x := clampf(px, cx - hw, cx + hw)
	var near_z := clampf(pz, cz - hd, cz + hd)
	var dx := px - near_x
	var dz := pz - near_z
	var d2 := dx * dx + dz * dz
	if d2 >= r * r:
		return {"x": px, "z": pz, "hit": false}
	if d2 > 0.00001:
		var d := sqrt(d2)
		var ov := r - d
		return {"x": px + (dx / d) * ov, "z": pz + (dz / d) * ov, "hit": true}
	var ox := (hw + r) - absf(px - cx)
	var oz := (hd + r) - absf(pz - cz)
	if ox < oz:
		return {"x": cx + (hw + r) * (1.0 if px >= cx else -1.0), "z": pz, "hit": true}
	return {"x": px, "z": cz + (hd + r) * (1.0 if pz >= cz else -1.0), "hit": true}

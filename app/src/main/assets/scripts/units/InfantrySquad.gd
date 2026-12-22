extends Node3D
class_name InfantrySquad

const SQUAD_COUNT := 6

var soldiers: Array[Dictionary] = []
var disembarked: bool = false
var alive_count: int = 0
var _revive_cd: float = 0.0

func spawn_squad(start_pos: Vector3) -> void:
	clear_squad()
	var m_uni := StandardMaterial3D.new(); m_uni.albedo_color = Color(0.24, 0.30, 0.18)
	var m_vest := StandardMaterial3D.new(); m_vest.albedo_color = Color(0.18, 0.22, 0.15)
	var m_skin := StandardMaterial3D.new(); m_skin.albedo_color = Color(0.84, 0.68, 0.55)
	var m_helmet := StandardMaterial3D.new(); m_helmet.albedo_color = Color(0.20, 0.26, 0.16)
	var m_gun := StandardMaterial3D.new(); m_gun.albedo_color = Color(0.14, 0.14, 0.15)

	var offsets := [
		Vector3(-3.5, 0, -2.5), Vector3(-4.5, 0, 0.0), Vector3(-3.5, 0, 2.5),
		Vector3(3.5, 0, -2.5), Vector3(4.5, 0, 0.0), Vector3(3.5, 0, 2.5),
	]

	for i in SQUAD_COUNT:
		var root := Node3D.new()
		root.position = start_pos + offsets[i]
		add_child(root)

		for lx in [-0.11, 0.11]:
			var leg := _box(Vector3(0.14, 0.72, 0.15), m_uni)
			leg.position = Vector3(lx, 0.36, 0.0)
			root.add_child(leg)
		var torso := _box(Vector3(0.42, 0.58, 0.26), m_vest)
		torso.position = Vector3(0.0, 1.01, 0.0)
		root.add_child(torso)
		var head := _box(Vector3(0.22, 0.24, 0.22), m_skin)
		head.position = Vector3(0.0, 1.44, 0.0)
		root.add_child(head)
		var helm := _box(Vector3(0.28, 0.14, 0.28), m_helmet)
		helm.position = Vector3(0.0, 1.56, 0.0)
		root.add_child(helm)
		var rifle := _box(Vector3(0.07, 0.10, 0.78), m_gun)
		rifle.position = Vector3(0.22, 1.06, -0.35)
		root.add_child(rifle)
		var muzzle := Node3D.new()
		muzzle.position = Vector3(0.22, 1.08, -0.76)
		root.add_child(muzzle)

		soldiers.append({
			"idx": i,
			"alive": true,
			"hp": 72.0,
			"max_hp": 72.0,
			"node": root,
			"muzzle": muzzle,
			"offset": offsets[i],
			"fire_cd": randf() * 0.2,
			"phase": float(i) * 1.1,
		})
	alive_count = SQUAD_COUNT
	disembarked = false
	visible = false

func clear_squad() -> void:
	for s in soldiers:
		var n: Node3D = s.get("node", null)
		if n != null and is_instance_valid(n):
			n.queue_free()
	soldiers.clear()
	alive_count = 0

func toggle_embark(player_pos: Vector3) -> bool:
	disembarked = not disembarked
	if disembarked:
		visible = true
		for i in soldiers.size():
			var s: Dictionary = soldiers[i]
			if bool(s["alive"]):
				var n: Node3D = s["node"]
				n.position = player_pos + (s["offset"] as Vector3)
	else:
		visible = false
	return disembarked

func get_alive_positions() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not disembarked:
		return out
	for s in soldiers:
		if bool(s["alive"]):
			out.append({"idx": int(s["idx"]), "pos": (s["node"] as Node3D).position})
	return out

func damage_soldier(idx: int, dmg: float, effects: Node) -> void:
	if idx < 0 or idx >= soldiers.size():
		return
	var s: Dictionary = soldiers[idx]
	if not bool(s["alive"]):
		return
	var nhp := float(s["hp"]) - dmg
	s["hp"] = nhp
	if nhp <= 0.0:
		s["alive"] = false
		alive_count = maxi(0, alive_count - 1)
		var n: Node3D = s["node"]
		n.visible = false
		if effects != null:
			effects.spawn_blood(n.position)
			effects.spawn_debris(n.position + Vector3(0.0, 0.8, 0.0), Color(0.35, 0.1, 0.1), 4)

func reinforce_from_tigr(drop_pos: Vector3) -> void:
	for i in soldiers.size():
		var s: Dictionary = soldiers[i]
		s["alive"] = true
		s["hp"] = float(s["max_hp"])
		var n: Node3D = s["node"]
		n.position = drop_pos + (s["offset"] as Vector3) * 0.7
		n.visible = true
	alive_count = soldiers.size()
	disembarked = true
	visible = true

func tick(dt: float, t: float, player: Node, zombie_sys: Node, proj_sys: Node, world_physics: Node, effects: Node, audio: Node) -> void:
	if player == null:
		return
	if _revive_cd > 0.0:
		_revive_cd = maxf(0.0, _revive_cd - dt)
	if not disembarked or alive_count <= 0:
		return

	var p_pos: Vector3 = player.position
	var btr_spd: float = absf(float(player.speed))

	for s in soldiers:
		if not bool(s["alive"]):
			continue
		var n: Node3D = s["node"]
		var pos: Vector3 = n.position
		var slot: Vector3 = p_pos + (s["offset"] as Vector3) * (1.2 if btr_spd > 4.0 else 1.0)
		var nearest: Dictionary = {}
		if zombie_sys != null and zombie_sys.has_method("find_nearest"):
			nearest = zombie_sys.find_nearest(pos, 26.0)

		var move_tgt := slot
		if not nearest.is_empty():
			var zp: Vector3 = nearest["pos"]
			var dist_z := pos.distance_to(zp)
			if dist_z < 6.0:
				var away := (pos - zp).normalized()
				move_tgt = pos + away * 3.5

		var delta := move_tgt - pos
		delta.y = 0.0
		var d_len := delta.length()
		var move_spd := 7.2 if d_len > 14.0 else 4.8
		if d_len > 0.6:
			var step := (delta / d_len) * minf(d_len, move_spd * dt)
			var np := pos + step
			if world_physics != null and world_physics.has_method("resolve_circle"):
				var cres: Dictionary = world_physics.resolve_circle(np, 0.45, 0.0, false)
				np = cres["pos"]
			n.position = np
			n.position.y = absf(sin(t * 9.0 + float(s["phase"]))) * 0.06
		else:
			n.position.y = 0.0

		if not nearest.is_empty():
			var zp: Vector3 = nearest["pos"]
			var aim_d := Vector3(zp.x - n.position.x, 0.0, zp.z - n.position.z)
			if aim_d.length_squared() > 0.1:
				n.rotation.y = atan2(-aim_d.x, -aim_d.z)
			var fcd := float(s["fire_cd"]) - dt
			if fcd <= 0.0:
				s["fire_cd"] = 0.16 + randf() * 0.08
				var m_node: Node3D = s["muzzle"]
				var mp := m_node.global_position
				var dir := ((zp + Vector3(0.0, 0.95, 0.0)) - mp).normalized()
				if effects != null:
					effects.spawn_muzzle_flash(mp, dir, 0.42)
					effects.spawn_muzzle_smoke(mp, dir, 0.28)
				if audio != null and audio.has_method("play_mg"):
					audio.play_mg(true)
				if proj_sys != null and proj_sys.has_method("spawn"):
					proj_sys.spawn(mp, dir, 90.0, 12.0, 0.0, "ak74")
			else:
				s["fire_cd"] = fcd
		elif d_len > 0.5:
			n.rotation.y = atan2(-delta.x, -delta.z)

static func _box(sz: Vector3, mat: Material) -> MeshInstance3D:
	var bm := BoxMesh.new()
	bm.size = sz
	var mi := MeshInstance3D.new()
	mi.mesh = bm
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	return mi

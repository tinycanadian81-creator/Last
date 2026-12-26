extends RefCounted
class_name T72Builder

## T-72 Ural from the supplied GLB (Z-up model space: X forward,
## Y width, Z up). Inner node converts to Godot forward -Z.
## Turret/gun nodes keep model axes; PlayerVehicle rotates them
## around local Z (up) / Y (pitch) for this vehicle.

static func build() -> Dictionary:
	var root := Node3D.new()
	root.name = "T72Ural_Model"
	var body_pivot := Node3D.new()
	body_pivot.name = "BodyPivot"
	var heading := Node3D.new()
	heading.rotation.y = PI # gun +Z -> forward -Z
	root.add_child(heading)
	heading.add_child(body_pivot)
	var inner := Node3D.new()
	# Model axes X fwd / Y width / Z up -> Godot -Z fwd / X width / Y up.
	inner.transform.basis = Basis(Vector3(0, -1, 0), Vector3(0, 0, 1), Vector3(-1, 0, 0))
	var yaw_node := Node3D.new()
	yaw_node.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	yaw_node.add_child(inner)
	yaw_node.scale = Vector3(0.74, 0.62, 0.74)
	body_pivot.add_child(yaw_node)
	var scene: PackedScene = load("res://models/vehicles/t72.glb")
	var inst: Node3D = scene.instantiate()
	inner.add_child(inst)
	var track_mats: Array = []
	for mi in inst.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		# Supplied GLB materials import with alpha blend -> ghost tank.
		# Force every surface opaque.
		var mesh := (mi as MeshInstance3D).mesh
		if mesh != null:
			for si in mesh.get_surface_count():
				var m := mesh.surface_get_material(si)
				if m is StandardMaterial3D:
					var dup := (m as StandardMaterial3D).duplicate() as StandardMaterial3D
					dup.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
					dup.albedo_color.a = 1.0
					dup.cull_mode = BaseMaterial3D.CULL_DISABLED
					dup.alpha_scissor_threshold = 0.0
					dup.flags_transparent = false
					(mi as MeshInstance3D).set_surface_override_material(si, dup)
					if dup.resource_name.contains("track") or dup.resource_name.contains("wheel"):
						dup.texture_repeat = BaseMaterial3D.TEXTURE_REPEAT_ENABLED
						track_mats.append(dup)
	var turret := inst.find_child("turret", true, false) as Node3D
	var weapon := inst.find_child("weapon", true, false) as Node3D
	var muzzle := Node3D.new()
	muzzle.position = Vector3(6.1, -0.1, 1.72)
	if weapon != null:
		weapon.add_child(muzzle)
	var mg_muzzle := Node3D.new()
	mg_muzzle.position = Vector3(1.2, 0.8, 3.1)
	if turret != null:
		turret.add_child(mg_muzzle)
	var wheels: Array = []
	for n in inst.find_children("wheel*", "Node3D", true, false):
		if (n as Node).get_child_count() > 0 and not (n as Node).name.contains("_t72"):
			wheels.append(n)
	var exhaust := Node3D.new()
	exhaust.position = Vector3(-2.2, 1.85, 1.35)
	inst.add_child(exhaust)
	return {
		"root": root,
		"body_pivot": body_pivot,
		"turret": turret,
		"gun_pivot": weapon,
		"barrel_recoil": weapon,
		"muzzle": muzzle,
		"mg_muzzle": mg_muzzle,
		"wheels": [], # wheel nodes share origin 0: spinning flings tracks
		"steer_pivots": [],
		"exhausts": [exhaust],
		"track_mats": track_mats,
		"seats": [],
	}

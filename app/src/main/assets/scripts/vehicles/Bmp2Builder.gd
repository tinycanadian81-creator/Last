extends RefCounted
class_name Bmp2Builder

static func build() -> Dictionary:
	var root := Node3D.new()
	root.name = "BMP2_Model"
	var body_pivot := Node3D.new()
	root.add_child(body_pivot)
	var track_mats: Array = []
	var scene: PackedScene = load("res://models/vehicles/bmp2_new.glb")
	if scene != null:
		var hull := scene.instantiate() as Node3D
		hull.scale = Vector3.ONE
		hull.rotation.y = PI * 0.5
		body_pivot.add_child(hull)
		for mi in hull.find_children("*", "MeshInstance3D", true, false):
			var mesh_inst := mi as MeshInstance3D
			mesh_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			var m := mesh_inst.mesh
			if m == null:
				continue
			for si in m.get_surface_count():
				var sm := m.surface_get_material(si)
				if sm is StandardMaterial3D:
					var mn := (sm as StandardMaterial3D).resource_name.to_lower()
					if "track" in mn or "wheel" in mn:
						var dup := (sm as StandardMaterial3D).duplicate() as StandardMaterial3D
						dup.texture_repeat = true
						mesh_inst.set_surface_override_material(si, dup)
						track_mats.append(dup)
		var turret_node := hull.find_child("turret.002", true, false) as Node3D
		if turret_node != null:
			turret_node.name = "BmpTurret"
	var turret := body_pivot.find_child("BmpTurret", true, false) as Node3D
	if turret == null:
		turret = Node3D.new()
		turret.position = Vector3(0.0, 1.55, -0.3)
		body_pivot.add_child(turret)
	var gun_pivot := Node3D.new()
	gun_pivot.position = Vector3(0.0, 0.15, -0.4)
	turret.add_child(gun_pivot)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.25, 0.27, 0.22)
	mat.metallic = 0.5
	var barrel := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.035
	cyl.bottom_radius = 0.05
	cyl.height = 2.4
	barrel.mesh = cyl
	barrel.material_override = mat
	barrel.rotation_degrees.x = 90.0
	barrel.position = Vector3(0.0, 0.0, -1.2)
	barrel.visible = false
	gun_pivot.add_child(barrel)
	var muzzle := Node3D.new()
	muzzle.position = Vector3(0.0, 0.0, -2.45)
	gun_pivot.add_child(muzzle)
	var exhaust := Node3D.new()
	exhaust.position = Vector3(-0.85, 1.15, 2.35)
	body_pivot.add_child(exhaust)
	return {
		"root": root,
		"body_pivot": body_pivot,
		"turret": turret,
		"gun_pivot": gun_pivot,
		"muzzle": muzzle,
		"mg_muzzle": muzzle,
		"wheels": [],
		"steer_pivots": [],
		"exhaust": exhaust,
		"exhausts": [exhaust],
		"track_mats": track_mats,
	}

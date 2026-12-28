extends RefCounted
class_name Bmp2Builder
static func build() -> Dictionary:
	var root := Node3D.new(); root.name = "BMP2_Model"
	var body_pivot := Node3D.new(); root.add_child(body_pivot)
	var scene: PackedScene = load("res://models/vehicles/bmp2_new.glb")
	if scene != null:
		var hull := scene.instantiate() as Node3D
		hull.scale = Vector3.ONE * 1.0
		hull.rotation.y = PI/2
		body_pivot.add_child(hull)
		var turret_node := hull.find_child("turret.002", true, false) as Node3D
		if turret_node != null:
			turret_node.name = "BmpTurret"
	var turret := body_pivot.find_child("BmpTurret", true, false) as Node3D
	if turret == null:
		turret = Node3D.new(); turret.position = Vector3(0, 1.55, -0.3); body_pivot.add_child(turret)
	var gun_pivot := Node3D.new(); gun_pivot.position = Vector3(0, 0.15, -0.4); turret.add_child(gun_pivot)
	var mat := StandardMaterial3D.new(); mat.albedo_color = Color(0.25,0.27,0.22); mat.metallic = 0.5
	var barrel := MeshInstance3D.new(); var cyl := CylinderMesh.new()
	cyl.top_radius = 0.035; cyl.bottom_radius = 0.05; cyl.height = 2.4
	barrel.mesh = cyl; barrel.material_override = mat
	barrel.rotation_degrees.x = 90; barrel.position = Vector3(0,0,-1.2); barrel.visible = false; gun_pivot.add_child(barrel)
	var muzzle := Node3D.new(); muzzle.position = Vector3(0,0,-2.45); gun_pivot.add_child(muzzle)
	var wheels: Array = []; var steer: Array = []
	for i in 6:
		for side in [-1.0, 1.0]:
			var w := Node3D.new(); w.position = Vector3(side*1.25, 0.38, -2.2 + i*0.88); root.add_child(w)
			var mi := MeshInstance3D.new(); var cm := CylinderMesh.new()
			cm.top_radius = 0.34; cm.bottom_radius = 0.34; cm.height = 0.18; cm.radial_segments = 12
			mi.mesh = cm; mi.material_override = mat; mi.rotation_degrees.z = 90; mi.visible = false; w.add_child(mi)
			wheels.append(w)
	var exhaust := Node3D.new(); exhaust.position = Vector3(-0.85, 1.15, 2.35); body_pivot.add_child(exhaust)
	return {"root": root, "body_pivot": body_pivot, "turret": turret, "gun_pivot": gun_pivot, "muzzle": muzzle, "mg_muzzle": muzzle, "wheels": wheels, "steer_pivots": steer, "exhaust": exhaust, "exhausts": [exhaust]}

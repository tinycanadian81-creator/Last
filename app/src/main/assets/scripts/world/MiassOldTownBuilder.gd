extends RefCounted
class_name MiassOldTownBuilder

## Stary Gorod (old town) of Miass, real OSM layout (MiassOldTownData),
## placed north of the highway right after the military base: district
## west edge x=-700 (~700 m from the base spawn), Stary Sobor village
## stays untouched on the opposite side of the highway (z<0).
## Entrance: turnoff at x=-720 -> connector road -> ul. Sverdlova ->
## Proletarskaya / Lenina. Same approach as the GIS district across the
## river: buildings and roads are MultiMeshes with world-triplanar
## facades, visibility_range_end 340, roads cast no shadows.
## House kinds 0..3 are separate MultiMeshes so Sasha's house .glb
## models can later replace a whole kind without touching the layout,
## roads or collisions (data stays the single source of truth).

const ENTRY_X := -720.0
const PROLETARSKAYA_POINT := Vector2(-568.0, 140.0)
const DISTRICT_RECT := Rect2(-730.0, 0.0, 320.0, 310.0)

static func build(world_root: Node3D, physics: Node) -> Dictionary:
	var group := Node3D.new()
	group.name = "MiassOldTownDistrict"
	world_root.add_child(group)

	var grass_mat := ExternalAssetLoader.make_road_material("grass_real", "grass", Vector2(10.0, 10.0), 0.92)
	var asphalt_mat := ExternalAssetLoader.make_road_material("road_yard", "asphalt", Vector2(16.0, 10.0), 0.84)
	# District ground, pond to the south (as on the map), far bank.
	_add_box(group, Vector3(-570.0, 0.02, 138.0), Vector3(300.0, 0.08, 268.0), grass_mat, false)
	_add_box(group, Vector3(-570.0, 0.0, 312.0), Vector3(320.0, 0.1, 18.0), grass_mat, false)
	_add_water(group, Vector3(-570.0, 0.04, 287.0), Vector2(320.0, 36.0))
	# Miass river fragment east of Proletarskaya (from the GeoJSON).
	_add_water(group, Vector3(-509.0, 0.05, 99.5), Vector2(11.0, 24.0))
	# Entrance connector: highway turnoff -> Sverdlova, flush with the
	# highway deck (y~0.1) and the district roads, no step.
	_add_box(group, Vector3(ENTRY_X, 0.09, 84.0), Vector3(10.0, 0.12, 172.0), asphalt_mat, false)
	_add_box(group, Vector3(-704.0, 0.09, 168.0), Vector3(42.0, 0.12, 9.0), asphalt_mat, false)

	_build_roads(group)
	_build_buildings(group, physics)
	return {
		"group": group,
		"oldtown_entry": Vector3(ENTRY_X, 0.0, 0.0),
		"oldtown_proletarskaya": Vector3(PROLETARSKAYA_POINT.x, 0.0, PROLETARSKAYA_POINT.y),
		"oldtown_buildings": MiassOldTownData.BUILDINGS.size(),
		"oldtown_roads": MiassOldTownData.ROADS.size(),
	}

static func _build_roads(group: Node3D) -> void:
	# Dirt shoulders under the asphalt (wider, lower) + asphalt on top,
	# both single MultiMeshes along the real OSM centrelines.
	var shoulder_xf: Array[Transform3D] = []
	var road_xf: Array[Transform3D] = []
	for r in MiassOldTownData.ROADS:
		var a := Vector2(float(r[0]), float(r[1]))
		var c := Vector2(float(r[2]), float(r[3]))
		var mid := (a + c) * 0.5
		var length := a.distance_to(c)
		if length <= 0.8:
			continue
		var yaw := -atan2(c.y - a.y, c.x - a.x)
		var width := float(r[4])
		shoulder_xf.append(Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3(length + width * 0.35, 0.08, width + 1.6)), Vector3(mid.x, 0.08, mid.y)))
		road_xf.append(Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3(length + width * 0.35, 0.12, width)), Vector3(mid.x, 0.13, mid.y)))
	var dirt_mat := ProceduralTextures.make_material("dirt", Color(0.42, 0.36, 0.28), 0.95)
	_make_mm(shoulder_xf, dirt_mat, group, false)
	var road_mat := StandardMaterial3D.new()
	road_mat.albedo_texture = load("res://textures/road_asphalt.png")
	road_mat.uv1_triplanar = true
	road_mat.uv1_world_triplanar = true
	road_mat.uv1_scale = Vector3(0.25, 0.25, 0.25)
	road_mat.roughness = 0.92
	road_mat.albedo_color = Color(1.3, 1.3, 1.3)
	_make_mm(road_xf, road_mat, group, false)

static func _build_buildings(group: Node3D, physics: Node) -> void:
	# kind -> [texture or procedural key, triplanar scale]
	var kind_tex := {
		0: ["wood_log", 0.30],
		1: ["brick_red", 0.30],
		4: ["brick_ochre", 0.30],
		2: ["res://textures/facade_khrush.jpg", 0.08],
		3: ["res://textures/industrial_wall.png", 0.06],
	}
	var buckets := {}
	var roof_buckets := {0: [], 1: [], 2: []}
	var idx := 0
	for b in MiassOldTownData.BUILDINGS:
		var cx := float(b[0]); var cz := float(b[1])
		var w := float(b[2]); var dep := float(b[3])
		var yaw := -deg_to_rad(float(b[4]))
		var floors := int(b[5])
		var kind := int(b[6]) % 10
		var h := float(floors) * 3.0
		if kind <= 1:
			w *= 1.3
			dep *= 1.3
		var bucket_key := kind
		if kind == 1 and idx % 2 == 1:
			bucket_key = 4 # alternate red/ochre brick
		if not buckets.has(bucket_key):
			buckets[bucket_key] = []
		buckets[bucket_key].append(Transform3D(
			Basis(Vector3.UP, yaw).scaled(Vector3(w, h, dep)),
			Vector3(cx, h * 0.5, cz)))
		var roof_key := idx % 3 if kind <= 1 else 1
		roof_buckets[roof_key].append(Transform3D(
			Basis(Vector3.UP, yaw).scaled(Vector3(w + 0.35, 0.3, dep + 0.35)),
			Vector3(cx, h + 0.15, cz)))
		if physics != null and int(b[6]) < 10:
			# AABB of the oriented footprint, shrunk a little so narrow
			# old-town streets stay passable for BTR/T-72/BMP-2.
			var ca := absf(cos(yaw)); var sa := absf(sin(yaw))
			var hw := (float(b[2]) * ca + float(b[3]) * sa) * 0.5 * 0.92
			var hd := (float(b[2]) * sa + float(b[3]) * ca) * 0.5 * 0.92
			physics.register_box(cx, cz, hw, hd, h)
		idx += 1
	for key in buckets:
		var spec: Array = kind_tex[key]
		var mat := StandardMaterial3D.new()
		if String(spec[0]).begins_with("res://"):
			mat.albedo_texture = load(spec[0])
		else:
			mat.albedo_texture = ProceduralTextures.get_texture(spec[0])
		mat.uv1_triplanar = true
		mat.uv1_world_triplanar = true
		var s := float(spec[1])
		mat.uv1_scale = Vector3(s, s, s)
		mat.roughness = 0.88
		_make_mm(buckets[key], mat, group, true)
	var roof_keys := ["roof_rust", "roof_slate", "roof_green"]
	for key in roof_buckets:
		var mat := ProceduralTextures.make_material(roof_keys[key], Color.WHITE, 0.85)
		_make_mm(roof_buckets[key], mat, group, true)

static func _make_mm(xforms: Array, mat: Material, parent: Node3D, shadow: bool) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var unit := BoxMesh.new()
	unit.size = Vector3.ONE
	mm.mesh = unit
	mm.instance_count = xforms.size()
	for i in xforms.size():
		mm.set_instance_transform(i, xforms[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.visibility_range_end = 340.0
	mmi.custom_aabb = AABB(Vector3(-740.0, -2.0, -10.0), Vector3(340.0, 40.0, 330.0))
	parent.add_child(mmi)
	return mmi

static func _add_box(parent: Node3D, pos: Vector3, size: Vector3, mat: Material, shadow: bool) -> MeshInstance3D:
	var bm := BoxMesh.new()
	bm.size = size
	var mi := MeshInstance3D.new()
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 420.0
	parent.add_child(mi)
	return mi

static func _add_water(parent: Node3D, pos: Vector3, size: Vector2) -> void:
	var water := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = size
	water.mesh = plane
	var sh := Shader.new()
	sh.code = "shader_type spatial; render_mode blend_mix, depth_prepass_alpha; void fragment(){ float w = sin(UV.x*90.0 + TIME*1.6)*0.5 + sin(UV.y*160.0 - TIME*2.2)*0.5; ALBEDO = mix(vec3(0.05,0.16,0.22), vec3(0.16,0.34,0.42), w*0.5+0.5); ALPHA = 0.88; ROUGHNESS = 0.15; SPECULAR = 0.7; }"
	var sm := ShaderMaterial.new()
	sm.shader = sh
	water.material_override = sm
	water.position = pos
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	water.visibility_range_end = 420.0
	parent.add_child(water)

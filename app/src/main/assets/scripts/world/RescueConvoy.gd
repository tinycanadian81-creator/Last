extends Node3D
class_name RescueConvoy

## Survivor enclosures behind chain-link fence + gates. When the
## player approaches, gates open, survivors run to the Ural-4320,
## guard soldiers cover them with AK fire, then the truck leaves.

var _sites: Array = []
var _time: float = 0.0

func _ready() -> void:
	_make_site(Vector3(-700, 0, -84), Vector3(-700, 0, -70))
	_make_site(Vector3(-272, 0, -20), Vector3(-272, 0, -6))

func _make_site(center: Vector3, truck_pos: Vector3) -> void:
	# Checkpoint ring + marker: drive here to start the evacuation.
	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 5.6
	torus.outer_radius = 6.2
	ring.mesh = torus
	var rm := StandardMaterial3D.new()
	rm.albedo_color = Color(0.25, 0.95, 0.45, 0.85)
	rm.emission_enabled = true
	rm.emission = Color(0.2, 0.9, 0.4)
	rm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ring.material_override = rm
	ring.position = center + Vector3(0, 0.25, 14)
	add_child(ring)
	var marker := Label3D.new()
	marker.text = "ЭВАКУАЦИЯ\nвыжившие здесь"
	marker.font_size = 96
	marker.pixel_size = 0.008
	marker.modulate = Color(0.55, 1.0, 0.65)
	marker.outline_size = 10
	marker.position = center + Vector3(0, 5.2, 14)
	marker.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	add_child(marker)
	var site := {"center": center, "state": "waiting", "survivors": [], "guards": [], "boarded": 0, "truck": null, "gate_l": null, "gate_r": null, "shoot_cd": 0.0, "flap": null, "wheels": [], "phase_t": 0.0, "guard_posts": [], "flap_strips": [], "gate_open": 0.0, "truck_speed": 0.0}
	# chain-link perimeter 16x12 with gate gap on +z side
	var fence_mat := StandardMaterial3D.new()
	fence_mat.albedo_texture = load("res://textures/chainlink.png")
	fence_mat.uv1_scale = Vector3(10, 1.6, 1)
	fence_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	fence_mat.alpha_scissor_threshold = 0.3
	fence_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var post_mat := StandardMaterial3D.new()
	post_mat.albedo_color = Color(0.45, 0.47, 0.5)
	post_mat.metallic = 0.6
	for spec in [[Vector3(center.x, 1.1, center.z - 6), Vector3(16, 2.2, 0.05)],
			[Vector3(center.x - 8, 1.1, center.z), Vector3(0.05, 2.2, 12)],
			[Vector3(center.x + 8, 1.1, center.z), Vector3(0.05, 2.2, 12)],
			[Vector3(center.x - 5.5, 1.1, center.z + 6), Vector3(5, 2.2, 0.05)],
			[Vector3(center.x + 5.5, 1.1, center.z + 6), Vector3(5, 2.2, 0.05)]]:
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = spec[1]
		bm.material = fence_mat
		mi.mesh = bm
		mi.position = spec[0]
		add_child(mi)
	for gx in [-3.0, 3.0]:
		var gate := MeshInstance3D.new()
		var gm := BoxMesh.new()
		gm.size = Vector3(3, 2.2, 0.05)
		gm.material = fence_mat
		gate.mesh = gm
		gate.position = Vector3(center.x + gx * 0.5, 1.1, center.z + 6)
		add_child(gate)
		if gx < 0:
			site["gate_l"] = gate
		else:
			site["gate_r"] = gate
	# Ural-4320 waiting outside the gate
	var truck := Node3D.new()
	var tscene: PackedScene = load("res://models/vehicles/ural4320.glb")
	var tinst: Node3D = tscene.instantiate()
	truck.add_child(tinst)
	truck.position = truck_pos
	truck.rotation.y = PI * 0.5
	add_child(truck)
	site["truck"] = truck
	# Detailed running gear: spinning wheels + canvas flap over the bed.
	var tire_mat := StandardMaterial3D.new()
	tire_mat.albedo_color = Color(0.08, 0.08, 0.09)
	tire_mat.roughness = 0.95
	var hub_mat := StandardMaterial3D.new()
	hub_mat.albedo_color = Color(0.30, 0.34, 0.24)
	for wz in [-2.65, 1.15, 2.65]:
		for wx in [-1.18, 1.18]:
			var wheel := MeshInstance3D.new()
			var cyl := CylinderMesh.new()
			cyl.top_radius = 0.55
			cyl.bottom_radius = 0.55
			cyl.height = 0.38
			cyl.radial_segments = 18
			wheel.mesh = cyl
			wheel.material_override = tire_mat
			wheel.position = Vector3(wx, 0.55, wz)
			wheel.rotation.z = PI * 0.5
			truck.add_child(wheel)
			site["wheels"].append(wheel)
	# Canvas tent as a chain of cloth strips: rolls back over the
	# roof strip by strip with a travelling wave, like real tarpaulin.
	var flap_pivot := Node3D.new()
	flap_pivot.position = Vector3(0, 2.95, 0.7)
	truck.add_child(flap_pivot)
	var canvas_mat := StandardMaterial3D.new()
	canvas_mat.albedo_color = Color(0.32, 0.36, 0.26)
	canvas_mat.roughness = 0.95
	canvas_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var parent: Node3D = flap_pivot
	var strips: Array = []
	for i in 7:
		var seg := Node3D.new()
		seg.position = Vector3(0, 0, 0.47) if i > 0 else Vector3.ZERO
		parent.add_child(seg)
		var strip := MeshInstance3D.new()
		var sb := BoxMesh.new()
		sb.size = Vector3(2.45, 0.05, 0.48)
		strip.mesh = sb
		strip.material_override = canvas_mat
		strip.position = Vector3(0, 0, 0.235)
		seg.add_child(strip)
		strips.append(seg)
		parent = seg
	site["flap"] = flap_pivot
	site["flap_strips"] = strips
	# survivors: civilian pack variants, healthy tint, animated
	for i in 6:
		var holder := ZombieAnimation.make_pack_zombie(5 + (i % 5))
		holder.position = center + Vector3(-4.5 + float(i % 3) * 4.5, 0, -2.5 + float(i / 3) * 4.0)
		holder.rotation.y = randf() * TAU
		add_child(holder)
		var ap := ZombieAnimation.pack_animation_player(holder)
		if ap != null and ap.has_animation("Take 001"):
			ap.play("Take 001")
			ap.seek(randf() * 5.0, true)
			ap.speed_scale = 0.45
		site["survivors"].append({"node": holder, "ap": ap, "done": false, "phase": randf() * TAU})
	# guard soldiers by the gate
	for i in 4:
		var sv = SoldierVisual.new()
		sv.position = truck_pos + Vector3(0, 0.4, 0)
		sv.visible = false
		site["guard_posts"].append(center + Vector3(-6.0 + float(i) * 4.0, 0, 8.5))
		sv.rotation.y = PI
		add_child(sv)
		site["guards"].append(sv)
	_sites.append(site)

func tick(dt: float, player_pos: Vector3, zombies: Node, effects: Node, audio: Node) -> void:
	_time += dt
	for site in _sites:
		var center: Vector3 = site["center"]
		var state: String = site["state"]
		if state == "waiting":
			# idle sway
			for s in site["survivors"]:
				(s["node"] as Node3D).rotation.y += sin(_time * 0.7 + float(s["phase"])) * dt * 0.25
			if player_pos.distance_to(center) < 30.0:
				site["state"] = "boarding"
				for s in site["survivors"]:
					if s["ap"] != null:
						(s["ap"] as AnimationPlayer).speed_scale = 1.7
		elif state == "boarding":
			var truck: Node3D = site["truck"]
			site["phase_t"] = float(site["phase_t"]) + dt
			pass # tent static
			# Gates swing open over ~1.2 s instead of snapping.
			var go := clampf(float(site["gate_open"]) + dt / 1.2, 0.0, 1.0)
			site["gate_open"] = go
			var ge := go * go * (3.0 - 2.0 * go)
			(site["gate_l"] as Node3D).rotation.y = -1.9 * ge
			(site["gate_r"] as Node3D).rotation.y = 1.9 * ge
			for gi in site["guards"].size():
				var gsv = site["guards"][gi]
				gsv.visible = true
				var post: Vector3 = site["guard_posts"][gi]
				var gto: Vector3 = post - gsv.position
				gto.y = 0
				if gto.length() > 0.4:
					var gspd := minf(4.2, gto.length() * 2.2)
					gsv.position += gto.normalized() * dt * gspd
					gsv.rotation.y = lerp_angle(gsv.rotation.y,
						atan2(gto.x, gto.z), 1.0 - exp(-dt * 5.0))
					gsv.set_pose("run")
			var target := truck.position + Vector3(0, 0, 2.5)
			var all_done := true
			for s in site["survivors"]:
				if bool(s["done"]):
					continue
				all_done = false
				var node: Node3D = s["node"]
				var to := target - node.position
				to.y = 0
				if to.length() < 1.6:
					s["done"] = true
					node.visible = false
					site["boarded"] = int(site["boarded"]) + 1
				else:
					var dir := to.normalized()
					node.position += dir * dt * minf(4.6, to.length() * 2.4)
					node.rotation.y = lerp_angle(node.rotation.y,
						atan2(dir.x, dir.z), 1.0 - exp(-dt * 5.0))
			# guards cover: kneel and shoot nearest zombies
			site["shoot_cd"] = float(site["shoot_cd"]) - dt
			for gi in site["guards"].size():
				var sv = site["guards"][gi]
				sv.set_pose("kneel")
			if float(site["shoot_cd"]) <= 0.0 and zombies != null:
				site["shoot_cd"] = 0.55
				var hz: Dictionary = zombies.find_first_hit(center + Vector3(0, 1.2, 8), center + Vector3(randf_range(-30, 30), 1.0, 34), 9.0)
				if not hz.is_empty():
					zombies.damage_zombie(hz, 26.0, effects, audio, false, Vector3(0, 0, 1), "ak")
					if audio != null:
						audio.play_sfx("ak") if audio.has_method("play_sfx") else null
			if all_done:
				site["state"] = "closing"
				site["phase_t"] = 0.0
		elif state == "closing":
			site["phase_t"] = float(site["phase_t"]) + dt
			pass # tent static
			if float(site["phase_t"]) >= 0.6:
				site["state"] = "leaving"
		elif state == "leaving":
			var truck: Node3D = site["truck"]
			# Pull away with an accel ramp, not an instant 9 m/s.
			var tspd := lerpf(float(site["truck_speed"]), 9.0,
				1.0 - exp(-dt * 0.9))
			site["truck_speed"] = tspd
			truck.position.x += dt * tspd
			truck.rotation.y = PI * 0.5
			truck.position.y = absf(sin(_time * 9.0)) * 0.05 * clampf(tspd / 9.0, 0.0, 1.0)
			truck.rotation.z = sin(_time * 7.0) * 0.012 * clampf(tspd / 9.0, 0.0, 1.0)
			for wheel in site["wheels"]:
				(wheel as Node3D).rotate_object_local(Vector3.UP, dt * tspd * 1.8)
			if truck.position.x > center.x + 260.0:
				site["state"] = "gone"
				truck.visible = false


func _animate_flap(site: Dictionary, open_k: float) -> void:
	# Each strip curls with a phase lag -> travelling cloth wave.
	var strips: Array = site["flap_strips"]
	for i in strips.size():
		var local := clampf(open_k * 1.7 - float(i) * 0.11, 0.0, 1.0)
		var eased := local * local * (3.0 - 2.0 * local)
		(strips[i] as Node3D).rotation.x = -eased * 0.62 - sin(_time * 6.0 + float(i) * 1.3) * 0.03 * open_k

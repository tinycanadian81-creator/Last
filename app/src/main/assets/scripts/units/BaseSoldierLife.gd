extends Node3D
class_name BaseSoldierLife

## Living garrison for the generated military base.
## Existing SoldierVisual models patrol, stand guard, carry crates,
## inspect vehicles and repair equipment on MilitaryBaseGenerator
## zones. Routes are world coordinates glued to checkpoint, HQ,
## parade ground, tents, repair park and fuel compound.

var _actors: Array[Dictionary] = []

func setup() -> void:
	clear()
	name = "BaseSoldierLife"
	# Routes on MilitaryBaseGenerator zones (world coords): checkpoint,
	# HQ/barracks west, parade centre, tents south, repair/fuel north.
	_add_actor("Часовой КПП", 1.35, [
		_ww(-1376.0, -6.0, 5.0, "guard", "walk", Vector2(1.0, 0.0)),
		_ww(-1376.0, 7.0, 4.0, "guard", "walk", Vector2(1.0, 0.0)),
	])
	_add_actor("Дежурный у будки КПП", 1.25, [
		_ww(-1381.0, -7.0, 6.0, "guard", "walk", Vector2(1.0, 0.0)),
		_ww(-1381.0, -14.0, 5.0, "guard", "walk", Vector2(0.0, -1.0)),
	])
	_add_actor("Часовой штаба", 1.3, [
		_ww(-1426.0, -16.0, 6.0, "guard", "walk", Vector2(1.0, 0.0)),
		_ww(-1426.0, -28.0, 4.5, "guard", "walk", Vector2(0.0, -1.0)),
	])
	_add_actor("Связной казармы", 1.65, [
		_ww(-1422.0, -36.0, 3.5, "inspect", "walk", Vector2(-1.0, 0.0)),
		_ww(-1422.0, -14.0, 2.0, "guard", "walk", Vector2(1.0, 0.0)),
		_ww(-1412.0, -4.0, 3.0, "inspect", "walk", Vector2(0.0, 1.0)),
	])
	_add_actor("Патруль плаца А", 1.5, [
		_ww(-1426.0, -24.0, 3.0, "guard", "walk"),
		_ww(-1396.0, -24.0, 3.0, "guard", "walk"),
		_ww(-1396.0, -5.0, 3.0, "guard", "walk"),
		_ww(-1426.0, -5.0, 3.0, "guard", "walk"),
	])
	_add_actor("Патруль плаца Б", 1.42, [
		_ww(-1394.0, -3.0, 2.5, "guard", "walk"),
		_ww(-1428.0, -3.0, 2.5, "guard", "walk"),
		_ww(-1428.0, -26.0, 2.5, "guard", "walk"),
		_ww(-1394.0, -26.0, 2.5, "guard", "walk"),
	])
	_add_actor("Носильщик боезапаса", 1.55, [
		_ww(-1396.0, 10.0, 3.0, "inspect", "walk", Vector2(0.0, 1.0)),
		_ww(-1406.0, 10.0, 0.4, "carry", "carry"),
		_ww(-1418.0, 16.0, 0.4, "carry", "carry"),
		_ww(-1406.0, 10.0, 0.4, "walk", "walk"),
	])
	_add_actor("Механик Ми-24", 1.35, [
		_ww(-1424.0, 12.0, 5.0, "repair", "walk", Vector2(-1.0, -1.0)),
		_ww(-1436.0, 13.0, 4.0, "kneel", "walk", Vector2(0.0, -1.0)),
		_ww(-1424.0, 2.0, 4.5, "inspect", "walk", Vector2(-1.0, 0.0)),
	])
	_add_actor("Ремонтник «Урала»", 1.3, [
		_ww(-1412.0, -30.0, 5.0, "kneel", "walk", Vector2(0.0, -1.0)),
		_ww(-1404.0, -31.0, 4.0, "repair", "walk", Vector2(-1.0, 0.0)),
	])
	_add_actor("Осмотрщик техники", 1.4, [
		_ww(-1388.0, -20.0, 4.0, "inspect", "walk", Vector2(-1.0, 0.0)),
		_ww(-1388.0, -11.0, 3.0, "kneel", "walk", Vector2(-1.0, 0.0)),
		_ww(-1396.0, -11.0, 4.0, "inspect", "walk", Vector2(0.0, -1.0)),
	])
	_add_actor("Часовой ГСМ", 1.38, [
		_ww(-1442.0, -64.0, 5.0, "guard", "walk", Vector2(0.0, -1.0)),
		_ww(-1422.0, -64.0, 5.0, "guard", "walk", Vector2(0.0, -1.0)),
	])
	_add_actor("Техник ангаров", 1.48, [
		_ww(-1412.0, -38.0, 4.0, "inspect", "walk", Vector2(0.0, -1.0)),
		_ww(-1392.0, -38.0, 3.0, "repair", "walk", Vector2(0.0, -1.0)),
		_ww(-1402.0, -36.0, 4.0, "inspect", "walk", Vector2(0.0, 1.0)),
	])
	_add_actor("Часовой палаток", 1.45, [
		_ww(-1428.0, 29.0, 4.0, "guard", "walk", Vector2(1.0, 0.0)),
		_ww(-1392.0, 29.0, 3.0, "guard", "walk", Vector2(1.0, 0.0)),
		_ww(-1410.0, 18.0, 3.0, "inspect", "walk", Vector2(0.0, 1.0)),
	])

func clear() -> void:
	for actor in _actors:
		var visual := actor.get("visual", null) as Node3D
		if visual != null and is_instance_valid(visual):
			visual.queue_free()
	_actors.clear()

func get_actor_count() -> int:
	return _actors.size()

func get_task_names() -> Array[String]:
	var out: Array[String] = []
	for actor in _actors:
		out.append(String(actor.get("task", "")))
	return out

func tick(dt: float, player_pos: Vector3 = Vector3(99999.0, 0.0, 99999.0)) -> void:
	for actor in _actors:
		var visual := actor["visual"] as SoldierVisual
		if visual == null or not is_instance_valid(visual):
			continue
		var route: Array = actor["route"]
		var wait := float(actor["wait"])
		var speed := 0.0
		var anim_mode := "idle"

		if wait > 0.0:
			wait = maxf(0.0, wait - dt)
			actor["wait"] = wait
			var pose := String(actor["wait_pose"])
			anim_mode = _anim_mode_for_pose(pose)
			if actor.has("face_yaw"):
				visual.rotation.y = lerp_angle(visual.rotation.y, float(actor["face_yaw"]), clampf(dt * 3.5, 0.0, 1.0))
			if wait <= 0.0:
				actor["idx"] = (int(actor["idx"]) + 1) % route.size()
				var next_wp: Dictionary = route[int(actor["idx"])]
				var move_pose := String(next_wp.get("move_pose", "walk"))
				visual.set_pose(move_pose)
				visual.set_rifle_mode("slung")
		else:
			var wp: Dictionary = route[int(actor["idx"])]
			var target: Vector3 = wp["pos"]
			# Step out of the player's way instead of walking through the hull.
			var to_player := visual.position - player_pos
			to_player.y = 0.0
			if to_player.length() < 4.3 and to_player.length_squared() > 0.001:
				target = player_pos + to_player.normalized() * 4.3
			var delta := target - visual.position
			delta.y = 0.0
			var dist := delta.length()
			if dist < 0.28:
				actor["wait"] = float(wp.get("wait", 3.0))
				actor["wait_pose"] = String(wp.get("pose", "guard"))
				if wp.has("face_yaw"):
					actor["face_yaw"] = float(wp["face_yaw"])
				else:
					actor.erase("face_yaw")
				visual.set_pose(String(actor["wait_pose"]))
				visual.set_rifle_mode("ready" if String(actor["wait_pose"]) == "guard" else "slung")
				anim_mode = _anim_mode_for_pose(String(actor["wait_pose"]))
			else:
				speed = float(actor["speed"])
				var dir := delta / dist
				visual.position += dir * minf(dist, speed * dt)
				visual.position.y = 0.0
				var target_yaw := atan2(-dir.x, -dir.z)
				visual.rotation.y = lerp_angle(visual.rotation.y, target_yaw, clampf(dt * 6.0, 0.0, 1.0))
				anim_mode = "carry" if visual.current_pose == "carry" else "walk"

		visual.animate(dt, speed, anim_mode, float(actor["phase"]))

func _anim_mode_for_pose(pose: String) -> String:
	match pose:
		"guard", "stop":
			return "guard"
		"kneel":
			return "kneel"
		"repair", "inspect":
			return "work"
		"carry":
			return "idle"
		_:
			return "idle"

func _add_actor(task: String, speed: float, route: Array) -> void:
	if route.is_empty():
		return
	var visual := SoldierVisual.new()
	visual.name = "BaseSoldier_" + str(_actors.size() + 1)
	visual.scale = Vector3.ONE * SoldierVisual.SCALE
	var first: Dictionary = route[0]
	visual.position = first["pos"]
	if first.has("face_yaw"):
		visual.rotation.y = float(first["face_yaw"])
	visual.set_pose(String(first.get("pose", "guard")), true)
	visual.set_rifle_mode("ready" if String(first.get("pose", "guard")) == "guard" else "slung")
	add_child(visual)
	_actors.append({
		"task": task,
		"visual": visual,
		"route": route,
		"idx": 0,
		"wait": 1.5 + float(_actors.size()) * 0.73,
		"wait_pose": String(first.get("pose", "guard")),
		"face_yaw": float(first.get("face_yaw", visual.rotation.y)),
		"speed": speed,
		"phase": float(_actors.size()) * 1.37,
	})

static func _wp(local_x: float, local_z: float, wait: float, pose: String, move_pose: String = "walk", face_local_dir: Vector2 = Vector2.ZERO) -> Dictionary:
	var w := MilitaryBaseModel.local_to_world(local_x, local_z)
	var out := {
		"pos": Vector3(w.x, 0.0, w.y),
		"wait": wait,
		"pose": pose,
		"move_pose": move_pose,
	}
	if face_local_dir.length_squared() > 0.001:
		# Model-local (dx, dz) -> world (dz, -dx).
		var world_dir := Vector2(face_local_dir.y, -face_local_dir.x).normalized()
		out["face_yaw"] = atan2(-world_dir.x, -world_dir.y)
	return out

static func _ww(x: float, z: float, wait: float, pose: String,
		move_pose: String = "walk", face_dir: Vector2 = Vector2.ZERO) -> Dictionary:
	var out := {"pos": Vector3(x, 0.0, z), "wait": wait, "pose": pose,
		"move_pose": move_pose}
	if face_dir.length_squared() > 0.001:
		var d := face_dir.normalized()
		out["face_yaw"] = atan2(-d.x, -d.y)
	return out

extends RefCounted
class_name ZombieNavigation

# Local active Flow-Field centered around the player (25x25 cells, 4.0m resolution -> 100x100m)
# plus fast SpatialHashGrid Boids separation so zombie hordes wrap around buildings instead of sticking.

const GRID_SIZE := 25
const HALF := 12
const CELL_SIZE := 4.0
const REBUILD_MIN_INTERVAL := 0.28
const REBUILD_MAX_AGE := 0.70

var _origin_cx: int = 999999
var _origin_cz: int = 999999
var _rebuild_timer: float = 0.0
var _dirty: bool = true
var _valid: bool = false

var _blocked: PackedByteArray = PackedByteArray()
var _dist: PackedInt32Array = PackedInt32Array()
var _dir_x: PackedFloat32Array = PackedFloat32Array()
var _dir_z: PackedFloat32Array = PackedFloat32Array()

func _init() -> void:
	var total := GRID_SIZE * GRID_SIZE
	_blocked.resize(total)
	_dist.resize(total)
	_dir_x.resize(total)
	_dir_z.resize(total)

func invalidate() -> void:
	_dirty = true

func update_field(dt: float, player_pos: Vector3, world_physics: Node) -> void:
	_rebuild_timer += dt
	var pcx := int(floor(player_pos.x / CELL_SIZE))
	var pcz := int(floor(player_pos.z / CELL_SIZE))
	var moved := (pcx != _origin_cx or pcz != _origin_cz)
	if not _dirty and not moved and _rebuild_timer < REBUILD_MAX_AGE:
		return
	if _rebuild_timer < REBUILD_MIN_INTERVAL and _valid:
		return

	_rebuild_timer = 0.0
	_dirty = false
	_origin_cx = pcx
	_origin_cz = pcz
	_valid = true

	var total := GRID_SIZE * GRID_SIZE
	for i in total:
		_dist[i] = 999999
		_dir_x[i] = 0.0
		_dir_z[i] = 0.0
		var gx := i % GRID_SIZE
		var gz := i / GRID_SIZE
		var wx := (float(pcx + gx - HALF) + 0.5) * CELL_SIZE
		var wz := (float(pcz + gz - HALF) + 0.5) * CELL_SIZE
		var blk := false
		if world_physics != null and world_physics.has_method("is_point_blocked"):
			blk = bool(world_physics.is_point_blocked(wx, wz, 0.58))
		_blocked[i] = 1 if blk else 0

	# Center cell (player) is always passable goal
	var center_idx := HALF * GRID_SIZE + HALF
	_blocked[center_idx] = 0
	_dist[center_idx] = 0

	# Fast BFS queue using pre-sized integer array
	var q: Array[int] = [center_idx]
	var head := 0
	var dx4: Array[int] = [-1, 1, 0, 0]
	var dz4: Array[int] = [0, 0, -1, 1]
	while head < q.size():
		var cur := q[head]
		head += 1
		var cx := cur % GRID_SIZE
		var cz := cur / GRID_SIZE
		var nd := _dist[cur] + 1
		for k in 4:
			var nx: int = cx + dx4[k]
			var nz: int = cz + dz4[k]
			if nx < 0 or nx >= GRID_SIZE or nz < 0 or nz >= GRID_SIZE:
				continue
			var nidx: int = nz * GRID_SIZE + nx
			if _blocked[nidx] != 0 or _dist[nidx] <= nd:
				continue
			_dist[nidx] = nd
			q.append(nidx)

	# Compute gradient flow vector pointing toward lower distance cell
	for gz in GRID_SIZE:
		for gx in GRID_SIZE:
			var idx := gz * GRID_SIZE + gx
			var d_cur := _dist[idx]
			if d_cur >= 999999 or d_cur == 0:
				continue
			var best_d := d_cur
			var bx := 0.0
			var bz := 0.0
			for dz in range(-1, 2):
				for dx in range(-1, 2):
					if dx == 0 and dz == 0:
						continue
					var nx := gx + dx
					var nz := gz + dz
					if nx < 0 or nx >= GRID_SIZE or nz < 0 or nz >= GRID_SIZE:
						continue
					var nidx := nz * GRID_SIZE + nx
					var nd := _dist[nidx]
					if nd < best_d and _blocked[nidx] == 0:
						# Avoid cutting diagonally across solid corners
						if dx != 0 and dz != 0:
							if _blocked[gz * GRID_SIZE + nx] != 0 or _blocked[nz * GRID_SIZE + gx] != 0:
								continue
						best_d = nd
						bx = float(dx)
						bz = float(dz)
			if bx != 0.0 or bz != 0.0:
				var inv := 1.0 / sqrt(bx * bx + bz * bz)
				_dir_x[idx] = bx * inv
				_dir_z[idx] = bz * inv

func sample_flow_dir(world_pos: Vector3, fallback_goal: Vector3, use_flow: bool) -> Vector3:
	if use_flow and _valid:
		var gx := int(floor(world_pos.x / CELL_SIZE)) - _origin_cx + HALF
		var gz := int(floor(world_pos.z / CELL_SIZE)) - _origin_cz + HALF
		if gx >= 0 and gx < GRID_SIZE and gz >= 0 and gz < GRID_SIZE:
			var idx := gz * GRID_SIZE + gx
			var fx := _dir_x[idx]
			var fz := _dir_z[idx]
			if fx != 0.0 or fz != 0.0:
				return Vector3(fx, 0.0, fz)
	var d := fallback_goal - world_pos
	d.y = 0.0
	var len_sq := d.length_squared()
	if len_sq > 0.0001:
		return d / sqrt(len_sq)
	return Vector3.ZERO

func compute_separation(z: Dictionary, zombies: Array[Dictionary], grid: SpatialHashGrid) -> Vector3:
	var pos: Vector3 = z["pos"]
	var my_idx := int(z["idx"])
	var my_r := float(z["r"])
	var sep_r := my_r * 2.6 + 0.55
	var sep_r2 := sep_r * sep_r
	var push := Vector3.ZERO
	var neighbors: Array[int] = []
	grid.query_radius(pos.x, pos.z, sep_r, neighbors)
	var checked := 0
	for nid in neighbors:
		if nid == my_idx:
			continue
		var other: Dictionary = zombies[nid]
		if not bool(other["alive"]):
			continue
		var op: Vector3 = other["pos"]
		var dx := pos.x - op.x
		var dz := pos.z - op.z
		var d2 := dx * dx + dz * dz
		if d2 > 0.0001 and d2 < sep_r2:
			var d := sqrt(d2)
			var w := (sep_r - d) / sep_r
			push.x += (dx / d) * w
			push.z += (dz / d) * w
			checked += 1
			if checked >= 6:
				break
	if push.length_squared() > 1.0:
		push = push.normalized()
	return push

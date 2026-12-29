extends RefCounted
class_name GameConfig

# Single source of truth for world bounds, spatial grids, and simulation budgets.
const MAP_MIN_X: float = -1444.0
const MAP_MAX_X: float = 144.0
const MAP_MIN_Z: float = -190.0
const MAP_MAX_Z: float = 320.0 # Stary Gorod district + pond south of it

const WRECK_MIN_X: float = -1440.0
const WRECK_MAX_X: float = 142.0
const WRECK_MIN_Z: float = -142.0
const WRECK_MAX_Z: float = 300.0

# Spatial hash cell sizes (meters)
const PHYSICS_CELL_SIZE: float = 12.0
const BUILDING_CELL_SIZE: float = 24.0
const ZOMBIE_CELL_SIZE: float = 8.0

# Simulation limits
const MAX_ZOMBIES: int = 1600 # RESTAND-density crowds
const DEFAULT_ANIM_POOL_SIZE: int = 16
const AMMO_CRATE_AMOUNT: int = 20
const AMMO_RESERVE_BONUS: int = 30

static func clamp_player_pos(p: Vector3) -> Vector3:
	return Vector3(
		clampf(p.x, MAP_MIN_X, MAP_MAX_X),
		p.y,
		clampf(p.z, MAP_MIN_Z, MAP_MAX_Z)
	)

static func clamp_wreck_x(x: float) -> float:
	return clampf(x, WRECK_MIN_X, WRECK_MAX_X)

static func clamp_wreck_z(z: float) -> float:
	return clampf(z, WRECK_MIN_Z, WRECK_MAX_Z)

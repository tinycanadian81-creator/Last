extends Resource
class_name MissionData

# Campaign mission definitions mapped onto the continuous Base -> Beregovoe -> Miass world.

const MISSION_ORDER: Array[String] = [
	"base_breakout",
	"village_evac",
	"factory_raid",
	"outpost_hold",
	"boss_assault",
]

const MISSIONS := {
	"base_breakout": {
		"index": 1,
		"title": "Прорыв с базы",
		"subtitle": "КПП №1 → Подступы к Береговому",
		"desc": "Выведите бронемашину со двора военной базы, пройдите шлагбаум КПП №1 и пробейте завалы на трассе до села Береговое.",
		"start_phase": "base_briefing",
		"end_phase": "travel_to_village",
		"spawn_pos": Vector3(-506.0, 0.0, 1.0),
		"spawn_yaw": -1.570796,
		"par_time_sec": 75.0,
		"reward_credits": 110,
		"reward_scrap": 18,
		"reward_xp": 120,
		"default_unlocked": true,
	},
	"village_evac": {
		"index": 2,
		"title": "Эвакуация Берегового",
		"subtitle": "Оборона площади и конвой Урал-4320",
		"desc": "Отразите натиск зомби в центре села Береговое и прикройте погрузку мирных жителей в эвакуационный Урал-4320.",
		"start_phase": "village_defense",
		"end_phase": "village_evac",
		"spawn_pos": Vector3(-318.0, 0.0, 0.0),
		"spawn_yaw": -1.570796,
		"par_time_sec": 120.0,
		"reward_credits": 180,
		"reward_scrap": 28,
		"reward_xp": 190,
		"default_unlocked": false,
	},
	"factory_raid": {
		"index": 3,
		"title": "Рейд на завод «УРАЛ»",
		"subtitle": "Зачистка квартала и спасение дирекции",
		"desc": "Прорвитесь по проспекту Автозаводцев к Предзаводской площади, зачистите Автозаводский квартал и обеспечьте эвакуацию руководства завода колонной КамАЗ.",
		"start_phase": "city_sweep",
		"end_phase": "factory_rescue",
		"spawn_pos": Vector3(-134.0, 0.0, 0.0),
		"spawn_yaw": -1.570796,
		"par_time_sec": 165.0,
		"reward_credits": 250,
		"reward_scrap": 42,
		"reward_xp": 260,
		"default_unlocked": false,
	},
	"outpost_hold": {
		"index": 4,
		"title": "Укрепрайон у Дворца автомобилестроителей",
		"subtitle": "Стройка блокпоста и большая орда",
		"desc": "Удерживайте площадь Дворца культуры автомобилестроителей до завершения 4 этапов укрепления и отразите массированный штурм орды.",
		"start_phase": "outpost_build",
		"end_phase": "city_horde",
		"spawn_pos": Vector3(70.0, 0.0, 6.0),
		"spawn_yaw": -1.570796,
		"par_time_sec": 190.0,
		"reward_credits": 320,
		"reward_scrap": 55,
		"reward_xp": 340,
		"default_unlocked": false,
	},
	"boss_assault": {
		"index": 5,
		"title": "Титан Миасса",
		"subtitle": "Финальный штурм и альфа-мутант",
		"desc": "Встретьте командирский ГАЗ-2330 «Тигр», вызовите поддержку Ми-24 и ликвидируйте гигантского альфа-заражённого на площади Дворца автомобилестроителей.",
		"start_phase": "boss_fight",
		"end_phase": "boss_fight",
		"spawn_pos": Vector3(70.0, 0.0, 4.0),
		"spawn_yaw": -1.570796,
		"par_time_sec": 150.0,
		"reward_credits": 420,
		"reward_scrap": 75,
		"reward_xp": 480,
		"default_unlocked": false,
	},
}

static func get_mission(mission_id: String) -> Dictionary:
	if MISSIONS.has(mission_id):
		return MISSIONS[mission_id] as Dictionary
	return MISSIONS["base_breakout"] as Dictionary

static func get_index(mission_id: String) -> int:
	return MISSION_ORDER.find(mission_id)

static func get_next_mission_id(mission_id: String) -> String:
	var idx := get_index(mission_id)
	if idx >= 0 and idx + 1 < MISSION_ORDER.size():
		return MISSION_ORDER[idx + 1]
	return ""

static func rank_value(rank: String) -> int:
	match rank:
		"S":
			return 4
		"A":
			return 3
		"B":
			return 2
		"C":
			return 1
		_:
			return 0

static func compute_rank(mission_id: String, elapsed_sec: float, hp_ratio: float, kills: int) -> String:
	var m := get_mission(mission_id)
	var par := maxf(30.0, float(m.get("par_time_sec", 120.0)))
	var score := 0
	if elapsed_sec <= par * 0.85:
		score += 2
	elif elapsed_sec <= par * 1.25:
		score += 1
	if hp_ratio >= 0.72:
		score += 2
	elif hp_ratio >= 0.42:
		score += 1
	if kills >= 20:
		score += 1
	if score >= 4:
		return "S"
	elif score == 3:
		return "A"
	elif score == 2:
		return "B"
	return "C"

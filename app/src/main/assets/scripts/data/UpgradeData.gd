extends Resource
class_name UpgradeData

# Economy catalog: unlockable vehicles, 6 vehicle upgrade tracks, and 4 base facilities.

const VEHICLE_ORDER: Array[String] = ["btr80a", "abrams", "bmp2", "tigr", "ural"]

const VEHICLES := {
	"btr80a": {
		"name": "БТР-80А (№300)",
		"role": "Колёсная БМП 8×8 • 30мм 2А72",
		"desc": "30-мм автоматическая пушка 2А72, спаренный ПКТ и десант. Сбалансированная боевая машина с высокой скорострельностью.",
		"cost_credits": 0,
		"cost_scrap": 0,
		"default_unlocked": true,
	},
	"abrams": {
		"name": "Т-72 «Урал»",
		"role": "Тяжёлый ОБТ • 120мм M256",
		"desc": "Тяжёлая броня, мощный таран и фугасный залп большого радиуса (5.4м).",
		"cost_credits": 0,
		"cost_scrap": 0,
		"default_unlocked": true,
	},
	"bmp2": {
		"name": "БМП-2",
		"role": "Гусеничная БМП • 30мм 2А42",
		"desc": "30-мм пушка 2А42, гусеницы и десант. Быстрая и злая.",
		"cost_credits": 0,
		"cost_scrap": 0,
		"default_unlocked": true,
	},
	"tigr": {
		"name": "ГАЗ «Тигр»",
		"role": "Быстрый бронеавтомобиль • Корд 12.7мм",
		"desc": "Максимальная манёвренность и скорость. Крупнокалиберный пулемёт «Корд» отлично косит орду.",
		"cost_credits": 220,
		"cost_scrap": 25,
		"default_unlocked": false,
	},
	"ural": {
		"name": "Урал-4320 «Броня»",
		"role": "Тяжёлый таранный грузовик 6×6",
		"desc": "Огромная масса для прорыва завалов, усиленный кузов и большой боезапас.",
		"cost_credits": 320,
		"cost_scrap": 45,
		"default_unlocked": false,
	},
}

const VEHICLE_UPGRADE_ORDER: Array[String] = ["armor", "engine", "cannon", "ammo", "ram_blade", "mg"]

const VEHICLE_UPGRADES := {
	"armor": {
		"name": "Бронелисты",
		"desc": "+12% HP и +4% защиты корпуса за уровень",
		"max_level": 4,
		"base_credits": 65,
		"base_scrap": 8,
		"cost_step": 1.65,
	},
	"engine": {
		"name": "Двигатель",
		"desc": "+9% разгон и +7% макс. скорость за уровень",
		"max_level": 4,
		"base_credits": 60,
		"base_scrap": 7,
		"cost_step": 1.60,
	},
	"cannon": {
		"name": "Орудие",
		"desc": "+14% урон снаряда и -7% задержка выстрела",
		"max_level": 4,
		"base_credits": 80,
		"base_scrap": 10,
		"cost_step": 1.72,
	},
	"ammo": {
		"name": "Боеукладка",
		"desc": "+15% боекомплект и +10 к резерву снарядов",
		"max_level": 4,
		"base_credits": 55,
		"base_scrap": 6,
		"cost_step": 1.55,
	},
	"ram_blade": {
		"name": "Отвал / таран",
		"desc": "+22% сила тарана по машинам и зомби",
		"max_level": 4,
		"base_credits": 60,
		"base_scrap": 12,
		"cost_step": 1.62,
	},
	"mg": {
		"name": "Спаренный пулемёт",
		"desc": "+18% урон и +8% темп авто-стрельбы",
		"max_level": 4,
		"base_credits": 55,
		"base_scrap": 6,
		"cost_step": 1.58,
	},
}

const BASE_UPGRADE_ORDER: Array[String] = ["armory", "repair_bay", "comms_hq", "barracks"]

const BASE_UPGRADES := {
	"armory": {
		"name": "Арсенал",
		"desc": "+10% стартового БК и +20% снарядов из ящиков за ур.",
		"max_level": 3,
		"base_credits": 110,
		"base_scrap": 14,
		"cost_step": 1.80,
	},
	"repair_bay": {
		"name": "Рембокс",
		"desc": "-15% перезарядка ремкомплекта и быстрый ремонт на базе",
		"max_level": 3,
		"base_credits": 100,
		"base_scrap": 16,
		"cost_step": 1.75,
	},
	"comms_hq": {
		"name": "Штаб связи",
		"desc": "+12% кредитов за бой и уничтожение целей за ур.",
		"max_level": 3,
		"base_credits": 120,
		"base_scrap": 12,
		"cost_step": 1.85,
	},
	"barracks": {
		"name": "Казарма",
		"desc": "+15% металлолома и усиление отряда поддержки за ур.",
		"max_level": 3,
		"base_credits": 95,
		"base_scrap": 14,
		"cost_step": 1.75,
	},
}

static func get_vehicle_upgrade_cost(track_id: String, current_level: int) -> Dictionary:
	if not VEHICLE_UPGRADES.has(track_id):
		return {"credits": 0, "scrap": 0, "maxed": true}
	var cfg: Dictionary = VEHICLE_UPGRADES[track_id]
	var max_l := int(cfg["max_level"])
	if current_level >= max_l:
		return {"credits": 0, "scrap": 0, "maxed": true}
	var mult := pow(float(cfg["cost_step"]), float(current_level))
	return {
		"credits": int(round(float(cfg["base_credits"]) * mult / 5.0)) * 5,
		"scrap": int(round(float(cfg["base_scrap"]) * mult)),
		"maxed": false,
	}

static func get_base_upgrade_cost(base_id: String, current_level: int) -> Dictionary:
	if not BASE_UPGRADES.has(base_id):
		return {"credits": 0, "scrap": 0, "maxed": true}
	var cfg: Dictionary = BASE_UPGRADES[base_id]
	var max_l := int(cfg["max_level"])
	if current_level >= max_l:
		return {"credits": 0, "scrap": 0, "maxed": true}
	var mult := pow(float(cfg["cost_step"]), float(current_level))
	return {
		"credits": int(round(float(cfg["base_credits"]) * mult / 5.0)) * 5,
		"scrap": int(round(float(cfg["base_scrap"]) * mult)),
		"maxed": false,
	}

static func apply_upgrades_to_spec(base_spec: Dictionary, levels: Dictionary, armory_level: int = 0) -> Dictionary:
	var s := base_spec.duplicate(true)
	var lv_armor := clampi(int(levels.get("armor", 0)), 0, 4)
	var lv_engine := clampi(int(levels.get("engine", 0)), 0, 4)
	var lv_cannon := clampi(int(levels.get("cannon", 0)), 0, 4)
	var lv_ammo := clampi(int(levels.get("ammo", 0)), 0, 4)
	var lv_ram := clampi(int(levels.get("ram_blade", 0)), 0, 4)
	var lv_mg := clampi(int(levels.get("mg", 0)), 0, 4)

	s["max_hp"] = roundf(float(s["max_hp"]) * (1.0 + float(lv_armor) * 0.12))
	s["armor"] = clampf(float(s["armor"]) + float(lv_armor) * 0.04, 0.0, 0.80)

	s["accel"] = float(s["accel"]) * (1.0 + float(lv_engine) * 0.09)
	s["max_fwd"] = float(s["max_fwd"]) * (1.0 + float(lv_engine) * 0.07)
	s["max_rev"] = float(s["max_rev"]) * (1.0 + float(lv_engine) * 0.05)

	s["shell_dmg"] = roundf(float(s["shell_dmg"]) * (1.0 + float(lv_cannon) * 0.14))
	s["fire_rate"] = maxf(0.10, float(s["fire_rate"]) * pow(0.93, float(lv_cannon)))

	var base_ammo := int(s["max_ammo"])
	var ammo_bonus := maxi(lv_ammo * 4, int(round(float(base_ammo) * float(lv_ammo) * 0.15)))
	var armory_ammo := int(round(float(base_ammo) * float(armory_level) * 0.10))
	s["max_ammo"] = base_ammo + ammo_bonus + armory_ammo
	s["reserve_extra"] = lv_ammo * 10 + armory_level * 8

	s["ram_power"] = float(s.get("ram_power", 1.0)) * (1.0 + float(lv_ram) * 0.22)
	s["mg_dmg"] = float(s["mg_dmg"]) * (1.0 + float(lv_mg) * 0.18)
	s["mg_rate"] = maxf(0.05, float(s["mg_rate"]) * pow(0.92, float(lv_mg)))
	return s

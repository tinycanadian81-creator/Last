extends Resource
class_name VehicleData

# Balanced vehicle specification resource. Fixes Abrams acceleration anomaly (29.0 -> 7.6)
# and introduces distinct mass/ram_power attributes for WorldPhysicsManager impulse scaling.

@export var vehicle_id: String = "btr80a"
@export var display_name: String = "БТР-80А"
@export var weapon_name: String = "30-мм пушка 2А72"
@export var mass_tons: float = 13.6
@export var ram_power: float = 1.0
@export var max_hp: float = 135.0
@export var armor: float = 0.38
@export var max_ammo: int = 60
@export var reload_sec: float = 2.8
@export var fire_rate: float = 0.24
@export var shell_speed: float = 88.0
@export var shell_dmg: float = 64.0
@export var blast_r: float = 2.8
@export var shell_kind: String = "shell_30mm"
@export var max_fwd: float = 16.5
@export var max_rev: float = 7.4
@export var accel: float = 9.4
@export var decel: float = 5.4
@export var brake: float = 16.8
@export var turn_rate: float = 2.40
@export var radius: float = 2.15
@export var mg_range: float = 36.0
@export var mg_rate: float = 0.105
@export var mg_dmg: float = 11.0
@export var track_width: float = 1.25

func to_spec_dict() -> Dictionary:
	return {
		"name": display_name,
		"weapon_name": weapon_name,
		"mass": mass_tons,
		"ram_power": ram_power,
		"max_hp": max_hp,
		"armor": armor,
		"max_ammo": max_ammo,
		"reload_sec": reload_sec,
		"fire_rate": fire_rate,
		"shell_speed": shell_speed,
		"shell_dmg": shell_dmg,
		"blast_r": blast_r,
		"shell_kind": shell_kind,
		"max_fwd": max_fwd,
		"max_rev": max_rev,
		"accel": accel,
		"decel": decel,
		"brake": brake,
		"turn_rate": turn_rate,
		"radius": radius,
		"mg_range": mg_range,
		"mg_rate": mg_rate,
		"mg_dmg": mg_dmg,
		"track_width": track_width,
	}

static func create_for(id: String) -> VehicleData:
	var v := VehicleData.new()
	if id == "abrams":
		v.vehicle_id = "abrams"
		v.display_name = "Т-72 «Урал»"
		v.weapon_name = "125-мм пушка 2А46"
		v.mass_tons = 41.0
		v.ram_power = 2.15
		v.max_hp = 185.0
		v.armor = 0.56
		v.max_ammo = 32
		v.reload_sec = 7.0 # real T-72 autoloader cycle ~6.5-8 s
		v.fire_rate = 7.0
		v.shell_speed = 70.0
		v.shell_dmg = 105.0
		v.blast_r = 5.4
		v.shell_kind = "shell_120mm"
		v.max_fwd = 15.2
		v.max_rev = 6.8
		v.accel = 7.6
		v.decel = 4.2
		v.brake = 14.5
		v.turn_rate = 1.92
		v.radius = 2.55
		v.mg_range = 40.0
		v.mg_rate = 0.10
		v.mg_dmg = 14.0
		v.track_width = 1.56
	elif id == "bmp2":
		v.vehicle_id = "bmp2"; v.display_name = "БМП-2"; v.weapon_name = "30-мм пушка 2А42"
		v.mass_tons = 14.3; v.ram_power = 1.1; v.max_hp = 140.0; v.armor = 0.40
		v.max_ammo = 80; v.reload_sec = 2.4; v.fire_rate = 0.18; v.shell_speed = 92.0
		v.shell_dmg = 58.0; v.blast_r = 2.6; v.shell_kind = "shell_30mm"
		v.max_fwd = 18.0; v.max_rev = 7.0; v.accel = 10.0; v.decel = 5.5; v.brake = 17.0
		v.turn_rate = 2.2; v.radius = 2.2; v.mg_range = 38.0; v.mg_rate = 0.09; v.mg_dmg = 12.0; v.track_width = 1.25
	elif id == "tigr":
		v.vehicle_id = "tigr"
		v.display_name = "ГАЗ «Тигр»"
		v.weapon_name = "12,7-мм пулемёт «Корд»"
		v.mass_tons = 7.6
		v.ram_power = 0.78
		v.max_hp = 105.0
		v.armor = 0.24
		v.max_ammo = 80
		v.reload_sec = 2.0
		v.fire_rate = 0.14
		v.shell_speed = 98.0
		v.shell_dmg = 34.0
		v.blast_r = 1.4
		v.shell_kind = "shell_30mm"
		v.max_fwd = 22.0
		v.max_rev = 9.5
		v.accel = 13.5
		v.decel = 6.8
		v.brake = 20.0
		v.turn_rate = 2.85
		v.radius = 1.78
		v.mg_range = 38.0
		v.mg_rate = 0.085
		v.mg_dmg = 12.0
		v.track_width = 1.04
	elif id == "ural":
		v.vehicle_id = "ural"
		v.display_name = "Урал-4320 «Броня»"
		v.weapon_name = "30-мм пушка"
		v.mass_tons = 22.0
		v.ram_power = 1.75
		v.max_hp = 170.0
		v.armor = 0.42
		v.max_ammo = 90
		v.reload_sec = 2.6
		v.fire_rate = 0.22
		v.shell_speed = 82.0
		v.shell_dmg = 56.0
		v.blast_r = 2.9
		v.shell_kind = "shell_30mm"
		v.max_fwd = 15.8
		v.max_rev = 6.8
		v.accel = 8.4
		v.decel = 4.6
		v.brake = 15.2
		v.turn_rate = 2.05
		v.radius = 2.35
		v.mg_range = 35.0
		v.mg_rate = 0.10
		v.mg_dmg = 11.5
		v.track_width = 1.15
	else:
		v.vehicle_id = "btr80a"
		v.display_name = "БТР-80А"
		v.weapon_name = "30-мм пушка 2А72"
		v.mass_tons = 13.6
		v.ram_power = 1.0
		v.max_hp = 135.0
		v.armor = 0.38
		v.max_ammo = 60
		v.reload_sec = 2.8
		v.fire_rate = 0.24
		v.shell_speed = 88.0
		v.shell_dmg = 64.0
		v.blast_r = 2.8
		v.shell_kind = "shell_30mm"
		v.max_fwd = 16.5
		v.max_rev = 7.4
		v.accel = 9.4
		v.decel = 5.4
		v.brake = 16.8
		v.turn_rate = 2.40
		v.radius = 2.15
		v.mg_range = 36.0
		v.mg_rate = 0.105
		v.mg_dmg = 11.0
		v.track_width = 1.25
	return v

static func get_spec(id: String) -> Dictionary:
	return create_for(id).to_spec_dict()

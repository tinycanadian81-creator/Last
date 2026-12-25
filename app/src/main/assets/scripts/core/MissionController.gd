extends Node
class_name MissionController

signal mission_message(title: String, body: String)
signal objective_changed(text: String)
signal mission_completed(mission_id: String)
signal mission_failed(mission_id: String, reason: String)
signal victory_reached()

var active_mission_id: String = "base_breakout"
var phase: String = "base_briefing"
var phase_timer: float = 0.0
var mission_elapsed: float = 0.0
var outpost_stage: int = 0
var outpost_progress: float = 0.0
var horde_total: int = 0

var boom_pivot: Node3D = null
var cmd_npc: Node3D = null
var outpost_stages: Array = []

var _boom_open: bool = false
var _village_start_kills: int = 0
var _city_start_kills: int = 0
var _last_fac_state: String = ""
var _mission_done: bool = false
var _boss_spawn_pending: bool = false
var _boss_spawn_retry_timer: float = 0.0
var _boss_spawn_elapsed: float = 0.0

func reset(world_data: Dictionary) -> void:
	start_mission("base_breakout", world_data, null, null, null, null)

func start_mission(mission_id: String, world_data: Dictionary, zombie_sys: Node = null, civ_group: Node = null, fac_group: Node = null, world_physics: Node = null) -> void:
	active_mission_id = mission_id if MissionData.MISSIONS.has(mission_id) else "base_breakout"
	var m := MissionData.get_mission(active_mission_id)
	phase = String(m.get("start_phase", "base_briefing"))
	phase_timer = 0.0
	mission_elapsed = 0.0
	outpost_stage = 0
	outpost_progress = 0.0
	horde_total = 0
	_boom_open = (phase != "base_briefing")
	_village_start_kills = int(zombie_sys.kill_count) if zombie_sys != null else 0
	_city_start_kills = int(zombie_sys.kill_count) if zombie_sys != null else 0
	_last_fac_state = ""
	_mission_done = false
	_boss_spawn_pending = false
	_boss_spawn_retry_timer = 0.0
	_boss_spawn_elapsed = 0.0

	boom_pivot = world_data.get("boom_pivot", null)
	cmd_npc = world_data.get("cmd_npc", null)
	outpost_stages = world_data.get("outpost_stages", [])
	for st in outpost_stages:
		if st != null and is_instance_valid(st):
			(st as Node3D).visible = (phase == "boss_fight")
	if boom_pivot != null:
		boom_pivot.rotation.x = deg_to_rad(-82.0) if _boom_open else 0.0

	var title := "МИССИЯ %d // %s" % [int(m["index"]), String(m["title"]).to_upper()]
	mission_message.emit(title, String(m["desc"]))

	match active_mission_id:
		"base_breakout":
			objective_changed.emit("Выезжайте через КПП №1 и пробейтесь до села Береговое")
		"village_evac":
			var added_v := 0
			if zombie_sys != null:
				added_v = int(zombie_sys.spawn_village_wave(42, Vector3(-278.0, 0.0, 0.0), world_physics))
			print("[DIAG][M2] mission_start village_evac phase=%s wave_added=%d total_zombies=%d" % [phase, added_v, int(zombie_sys.active_count) if zombie_sys != null else -1])
			objective_changed.emit("Отразите волну зомби у магазина «Продукты» и прикройте Урал-4320")
		"factory_raid":
			objective_changed.emit("Зачистите Автозаводский квартал Миасса (цель: 55 зомби) и спасите руководство «УРАЛ»")
		"outpost_hold":
			objective_changed.emit("Постройте укрепрайон на площади Дворца автомобилестроителей: этап 0/4")
		"boss_assault":
			_ensure_boss_spawned(zombie_sys)
			objective_changed.emit("Уничтожьте Мутанта-Титан на площади Дворца автомобилестроителей!")

	var bus := get_node_or_null("/root/EventBus")
	if bus != null:
		bus.emit_signal("mission_stage_changed", active_mission_id)

# Returns true when a live boss exists. If the zombie pool is full the
# spawn is retried from tick() for a bounded time (slots free up as the
# horde dies); after that the mission fails instead of soft-locking on a
# boss_killed flag that can never become true.
func _ensure_boss_spawned(zombie_sys: Node) -> bool:
	if zombie_sys == null:
		_boss_spawn_pending = true
		return false
	if zombie_sys.has_method("has_alive_boss") and bool(zombie_sys.has_alive_boss()):
		_boss_spawn_pending = false
		return true
	var idx := int(zombie_sys.spawn_boss(Vector3(106.0, 0.0, 0.0)))
	if idx >= 0:
		_boss_spawn_pending = false
		_boss_spawn_elapsed = 0.0
		return true
	push_warning("[Mission] spawn_boss failed (pool full?), will retry")
	_boss_spawn_pending = true
	_boss_spawn_retry_timer = 0.0
	return false

func _fail_active_mission(reason: String) -> void:
	if _mission_done:
		return
	_mission_done = true
	phase = "failed"
	phase_timer = 0.0
	objective_changed.emit(reason)
	mission_message.emit("МИССИЯ ПРОВАЛЕНА", reason)
	mission_failed.emit(active_mission_id, reason)

func _finish_active_mission() -> void:
	if _mission_done:
		return
	_mission_done = true
	phase = "victory"
	phase_timer = 0.0
	mission_completed.emit(active_mission_id)
	if active_mission_id == "boss_assault":
		victory_reached.emit()

func tick(dt: float, t: float, player: Node, zombie_sys: Node, civ_group: Node, fac_group: Node, cmd_tigr: Node, world_physics: Node) -> void:
	if player == null or _mission_done:
		return
	phase_timer += dt
	mission_elapsed += dt
	var p_pos: Vector3 = player.position

	if cmd_npc != null and is_instance_valid(cmd_npc):
		var arm: Node3D = cmd_npc.get_node_or_null("WaveArm")
		if arm != null:
			arm.rotation_degrees.z = -135.0 + sin(t * 6.5) * 22.0

	if boom_pivot != null and _boom_open:
		boom_pivot.rotation.x = lerpf(boom_pivot.rotation.x, deg_to_rad(-82.0), clampf(dt * 4.5, 0.0, 1.0))

	match phase:
		"base_briefing":
			if p_pos.x > -486.0:
				_boom_open = true
				phase = "travel_to_village"
				phase_timer = 0.0
				objective_changed.emit("Двигайтесь по трассе к селу Береговое")
				mission_message.emit("ШЛАГБАУМ ОТКРЫТ", "На трассе впереди блокпосты заражённых. Направляйтесь в Береговое.")
		"travel_to_village":
			if p_pos.x > -346.0:
				if active_mission_id == "base_breakout":
					objective_changed.emit("Прорыв к селу Береговое выполнен!")
					mission_message.emit("ЗАДАЧА ВЫПОЛНЕНА", "Блокпосты прорваны! Село Береговое впереди.")
					_finish_active_mission()
					return
				phase = "village_defense"
				phase_timer = 0.0
				_village_start_kills = int(zombie_sys.kill_count) if zombie_sys != null else 0
				if zombie_sys != null:
					zombie_sys.spawn_village_wave(42, Vector3(-278.0, 0.0, 0.0), world_physics)
				objective_changed.emit("Отразите волну зомби у магазина «Продукты» и защитите жителей")
				mission_message.emit("СЕЛО БЕРЕГОВОЕ", "Село окружено! Зачистите центр Берегового — к эвакуации готовится Урал-4320.")
		"village_defense":
			var near_v := int(zombie_sys.count_in_radius(Vector3(-278.0, 0.0, 0.0), 68.0)) if zombie_sys != null else 0
			var gained := (int(zombie_sys.kill_count) - _village_start_kills) if zombie_sys != null else 0
			if near_v <= 8 or (gained >= 48 and near_v <= 16) or phase_timer > 75.0:
				phase = "village_evac"
				phase_timer = 0.0
				print("[DIAG][M2] phase_transition village_defense->village_evac near_v=%d gained=%d" % [near_v, gained])
				if civ_group != null and civ_group.has_method("call_ural_evac"):
					civ_group.call_ural_evac()
				objective_changed.emit("Прикрывайте погрузку гражданских в армейский Урал-4320")
				mission_message.emit("ЭВАКУАЦИЯ НА УРАЛЕ", "Урал-4320 прибыл! Прикройте посадку жителей у сельской площади.")
		"village_evac":
			if civ_group == null or not is_instance_valid(civ_group) or String(civ_group.state) == "failed":
				_fail_active_mission("Эвакуация жителей Берегового сорвана: Урал-4320 не смог вывезти людей")
				return
			if String(civ_group.state) == "done":
				print("[DIAG][M2] village_evac_done active_mission=%s" % active_mission_id)
				if active_mission_id == "village_evac":
					objective_changed.emit("Жители Берегового спасены!")
					mission_message.emit("ЖИТЕЛИ СПАСЕНЫ", "Урал-4320 успешно эвакуировал село!")
					_finish_active_mission()
					return
				phase = "travel_to_city"
				phase_timer = 0.0
				objective_changed.emit("Следуйте на восток в Миасс (проспект Автозаводцев)")
				mission_message.emit("ЖИТЕЛИ СПАСЕНЫ", "Урал-4320 вывез людей на базу. Выдвигайтесь к промзоне Миасса!")
		"travel_to_city":
			if p_pos.x > -142.0:
				phase = "city_sweep"
				phase_timer = 0.0
				_city_start_kills = int(zombie_sys.kill_count) if zombie_sys != null else 0
				objective_changed.emit("Прорвитесь по проспекту Автозаводцев к Предзаводской площади и зачистите квартал (цель: 55 зомби)")
				mission_message.emit("ГОРОД МИАСС", "Автозаводский район: заводоуправление «УРАЛ», памятник ЗиС-5В и Дворец автомобилестроителей впереди. Зачистите квартал!")
		"city_sweep":
			var gained := (int(zombie_sys.kill_count) - _city_start_kills) if zombie_sys != null else 0
			objective_changed.emit("Зачистка кварталов Миасса: %d / 55" % mini(55, gained))
			if gained >= 55:
				phase = "factory_rescue"
				phase_timer = 0.0
				_last_fac_state = ""
				print("[DIAG][M3] phase_transition city_sweep->factory_rescue gained=%d" % gained)
				if fac_group != null and is_instance_valid(fac_group) and fac_group.has_method("call_kamaz_convoy"):
					fac_group.call_kamaz_convoy()
				else:
					push_error("[DIAG][M3] fac_group missing or invalid on factory_rescue start")
				objective_changed.emit("Сопроводите колонну КамАЗ к Предзаводской площади у памятника ЗиС-5В")
				mission_message.emit("СПАСЕНИЕ РУКОВОДСТВА ЗАВОДА", "КамАЗы выехали на заводской двор! Защитите эвакуацию дирекции «УралАЗ».")
		"factory_rescue":
			if fac_group == null or not is_instance_valid(fac_group):
				push_error("[DIAG][M3] fac_group became invalid during factory_rescue")
				_fail_active_mission("Эвакуация руководства завода сорвана: колонна недоступна")
				return
			var fac_state := String(fac_group.state)
			if fac_state != _last_fac_state:
				var prev_fac_state := _last_fac_state
				_last_fac_state = fac_state
				var boarded := int(fac_group.get_boarded_count()) if fac_group.has_method("get_boarded_count") else 0
				var total_v := int(fac_group.get_total_vips()) if fac_group.has_method("get_total_vips") else 4
				match fac_state:
					"convoy_arriving":
						if prev_fac_state == "blocked":
							objective_changed.emit("Сопроводите колонну КамАЗ к Предзаводской площади у памятника ЗиС-5В")
					"boarding":
						objective_changed.emit("КамАЗ прибыл! Прикройте посадку руководства завода «УРАЛ»")
					"departing":
						objective_changed.emit("Руководство на борту (%d/%d)! Прикройте отход КамАЗа к выезду" % [boarded, total_v])
					"blocked":
						objective_changed.emit("Путь колонне КамАЗ перекрыт — освободите проезд!")
					"failed":
						push_error("[DIAG][M3] factory_rescue failed (boarded=%d/%d)" % [boarded, total_v])
						objective_changed.emit("Эвакуация руководства сорвана")
					"done":
						print("[DIAG][M3] factory_rescue_done active_mission=%s boarded=%d/%d" % [active_mission_id, boarded, total_v])
			if fac_state == "failed":
				_fail_active_mission("Эвакуация руководства завода «УРАЛ» сорвана: колонна КамАЗ не смогла вывезти людей")
				return
			if fac_state == "done":
				var saved_vips := int(fac_group.get_boarded_count()) if fac_group.has_method("get_boarded_count") else 0
				if saved_vips <= 0:
					push_error("[DIAG][M3] factory_rescue done with 0 boarded VIPs")
					_fail_active_mission("Эвакуация руководства завода сорвана: никто не сел в КамАЗ")
					return
				if active_mission_id == "factory_raid":
					objective_changed.emit("Руководство завода «УРАЛ» спасено!")
					mission_message.emit("КОЛОННА ВЫШЛА", "Дирекция завода успешно эвакуирована!")
					_finish_active_mission()
					return
				phase = "outpost_build"
				phase_timer = 0.0
				outpost_stage = 0
				outpost_progress = 0.0
				objective_changed.emit("Постройте укрепрайон на площади Дворца автомобилестроителей: этап 0/4")
				mission_message.emit("ПОСТРОЙКА УКРЕПРАЙОНА", "Руководство спасено! Двигайтесь на восток по проспекту Автозаводцев к Дворцу автомобилестроителей и займите его площадь (4 этапа).")
		"outpost_build":
			var site := Vector3(88.0, 0.0, 3.0)
			var dist := Vector2(p_pos.x - site.x, p_pos.z - site.z).length()
			if dist <= 18.0:
				outpost_progress += dt
				if outpost_progress >= 1.8 and outpost_stage < 4:
					outpost_progress = 0.0
					if outpost_stage < outpost_stages.size() and is_instance_valid(outpost_stages[outpost_stage]):
						(outpost_stages[outpost_stage] as Node3D).visible = true
					outpost_stage += 1
					if outpost_stage >= 4:
						phase = "city_horde"
						phase_timer = 0.0
						horde_total = int(zombie_sys.spawn_city_horde(180, p_pos, world_physics)) if zombie_sys != null else 0
						objective_changed.emit("Отразите гигантскую орду Миасса со всех улиц!")
						mission_message.emit("МАССИРОВАННАЯ ОРДА!", "180 заражённых рвутся к укрепрайону со всех направлений! Держите оборону!")
						return
			objective_changed.emit("Укрепрайон у ДК автомобилестроителей: этап %d/4 %s" % [outpost_stage, "(строим...)" if dist <= 18.0 else "(подъедьте)"])
		"city_horde":
			var rem := int(zombie_sys.count_zone("horde")) if zombie_sys != null else 0
			objective_changed.emit("Отразите орду Миасса! Осталось: %d" % rem)
			if rem <= 22:
				if active_mission_id == "outpost_hold":
					objective_changed.emit("Укрепрайон выстоял против орды!")
					mission_message.emit("ОРДА РАЗБИТА", "Блокпост удержан! Город готов к финальному штурму.")
					_finish_active_mission()
					return
				phase = "boss_fight"
				phase_timer = 0.0
				_ensure_boss_spawned(zombie_sys)
				if cmd_tigr != null and cmd_tigr.has_method("dispatch_commander"):
					cmd_tigr.dispatch_commander(Vector3(40.0, 0.0, 0.0), Vector3(82.0, 0.0, 7.0))
				objective_changed.emit("Уничтожьте Мутанта-Титан на площади Дворца автомобилестроителей!")
				mission_message.emit("БОСС МИАССА!", "Появился гигантский альфа-заражённый! Командирский «Тигр» с длинными антеннами выдвинулся на точку!")
		"boss_fight":
			if _boss_spawn_pending and not (zombie_sys != null and bool(zombie_sys.boss_killed)):
				_boss_spawn_elapsed += dt
				_boss_spawn_retry_timer += dt
				if _boss_spawn_retry_timer >= 1.0:
					_boss_spawn_retry_timer = 0.0
					_ensure_boss_spawned(zombie_sys)
				if _boss_spawn_pending and _boss_spawn_elapsed > 20.0:
					_fail_active_mission("Мутант-Титан не появился на площади: операция сорвана")
					return
			if cmd_tigr != null and phase_timer < 1.0 and String(cmd_tigr.state) == "hidden" and cmd_tigr.has_method("dispatch_commander"):
				cmd_tigr.dispatch_commander(Vector3(58.0, 0.0, 6.0), Vector3(82.0, 0.0, 7.0))
			if zombie_sys != null and bool(zombie_sys.boss_killed):
				objective_changed.emit("Миасс освобождён! Победа!")
				mission_message.emit("ПОБЕДА!", "Город зачищен, укрепрайон построен, командирский ГАЗ-2330 «Тигр» на точке!")
				_finish_active_mission()

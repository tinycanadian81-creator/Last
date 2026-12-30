extends Node3D
class_name GameMain

var _sun: DirectionalLight3D
var _fill: DirectionalLight3D
var _env: WorldEnvironment
var _world_root: Node3D
var _geo_debug: MeshInstance3D
var _cam: IsometricCamera

var _physics: WorldPhysicsManager
var _voxels: VoxelBuildingSystem
var _effects: EffectsPool
var _projectiles: ProjectileSystem
var _foliage: WindFoliageSystem
var _weather: WeatherSystem
var _audio: GameAudio

var _player: PlayerVehicle
var _zombies: ZombieSystem
var _infantry: InfantrySquad
var _heli: Mi24Helicopter
var _base_life: BaseSoldierLife
var _tigr_sup: TigrSupportUnit
var _cmd_tigr: TigrSupportUnit
var _civ_group: CivilianRescueGroup
var _fac_group: FactoryRescueGroup
var _mission: MissionController
var _rts_core: RtsCoreBootstrap

var _menu_layer: CanvasLayer
var _touch_layer: CanvasLayer
var _main_menu: MainMenuUI
var _garage_ui: GarageUI
var _base_ui: BaseUpgradeUI
var _mission_select_ui: MissionSelectUI
var _mission_result_ui: MissionResultUI
var _loading_overlay: LoadingOverlay
var _touch_ui: TouchControlsUI
var _hud: GameHud
var _briefing: BriefingModal
var _pause_modal: PauseSettingsModal

var _playing: bool = false
var _paused: bool = false
var _loading_mission: bool = false
var _time: float = 0.0
var _want_fire: bool = false
var _aim_sens: float = 1.0
var _selected_vehicle: String = "btr80a"
var _active_mission_id: String = "base_breakout"
var _mission_start_kills: int = 0
var _mission_start_rams: int = 0
var _quality_preset: String = "medium"
var _render_scale: float = 0.85
var _dyn_scale: float = 0.85
var _fps_acc: float = 0.0
var _fps_n: int = 0
var _shadow_dist: float = 80.0
var _brightness: float = 1.0
var _view_dist: float = 380.0
var _button_scale: float = 1.0
var _button_mirror: bool = false
var _pixel_size: float = 0.0
var _grade_mat: ShaderMaterial = null
var _rescue: Node = null
var _cutscene: Node = null
var _control_scheme: String = "arrows"
var _haptics_enabled: bool = true
var _hud_opacity: float = 0.94
var _occlusion: OcclusionFader = OcclusionFader.new()
# Destruction leftovers (rubble/craters): capped ring with TTL fade
# so artillery cannot bury the highway or leak draw calls forever.
const MAX_RUBBLE_PILES := 20
const RUBBLE_TTL := 45.0
var _rubble_nodes: Array[Dictionary] = []
var _tactical_ui_timer: float = 0.0
var _dust_timer: float = 0.0
var _splash_active: bool = false
var _splash_layer: CanvasLayer
var _splash_hint: Label
var _splash_zombies: Array = []
var _splash_fire_timer: float = 1.2
var _splash_shot: int = 0
var _repair_pad_timer: float = 0.0
var _repair_pad_banner_cd: float = 0.0

func _ready() -> void:
	Engine.max_fps = 60 # frame pacing: less heat on Adreno
	var t0_ms := Time.get_ticks_msec()
	var asset_reg := preload("res://scripts/core/AssetRegistry.gd")
	asset_reg.reset_stats()

	_setup_lighting_and_env()

	_world_root = Node3D.new()
	_world_root.name = "WorldRoot"
	add_child(_world_root)

	_cam = IsometricCamera.new()
	add_child(_cam)

	_physics = WorldPhysicsManager.new()
	_physics.name = "WorldPhysicsManager"
	add_child(_physics)

	_voxels = VoxelBuildingSystem.new()
	_voxels.name = "VoxelBuildingSystem"
	_world_root.add_child(_voxels)
	_physics.voxel_sys = _voxels

	_effects = EffectsPool.new()
	_world_root.add_child(_effects)

	_foliage = WindFoliageSystem.new()
	_world_root.add_child(_foliage)

	var base_data := MilitaryBaseBuilder.build(_world_root, _physics, _effects, _foliage, _voxels)
	var oldtown_data := MiassOldTownBuilder.build(_world_root, _physics, _foliage)
	var village_data := MashgorodokBuilder.build(_world_root, _physics, _foliage, _effects)
	var city_data := MiassCityBuilder.build(_world_root, _voxels, _physics, _foliage, _effects)
	# Ural foothill belt + forest + TV tower + LEP/private detail,
	# after districts so their layout/collisions stay untouched.
	UralLandscapeBuilder.build(_world_root)
	# District visual detail (markings/curbs/lamps/signs, private
	# sector, commerce/garages) over the same baked GeoJSON data.
	DistrictDetailBuilder.build(_world_root)
	AtmosphereBuilder.build(_world_root)
	# GeoJSON alignment debug overlay (F9): footprints, road
	# centrelines, flat-rect bbox, height probes. Off by default.
	_geo_debug = GeoAlign.build_debug_overlay(_world_root)
	_voxels.finalize_mesh()
	VehicleWreckSystem.spawn_all(_world_root, _physics, _effects)
	PhysicalProps.populate(_world_root, _physics)

	var all_roads: Array = []
	for d in [base_data, village_data, city_data]:
		if d.has("road_meshes") and d["road_meshes"] is Array:
			for rm in (d["road_meshes"] as Array):
				all_roads.append(rm)

	_weather = WeatherSystem.new()
	_world_root.add_child(_weather)
	_weather.setup(_sun, _fill, _env, all_roads)

	_projectiles = ProjectileSystem.new()
	_world_root.add_child(_projectiles)

	_zombies = ZombieSystem.new()
	_zombies.name = "ZombieSystem"
	_world_root.add_child(_zombies)

	_player = PlayerVehicle.new()
	_cutscene = IntroCutscene.new()
	add_child(_cutscene)
	_rescue = RescueConvoy.new()
	_world_root.add_child(_rescue)
	_world_root.add_child(_player)
	_player.fired_main.connect(_on_player_fired_main)
	_player.fired_mg.connect(_on_player_fired_mg)
	_player.ammo_picked_up.connect(func(amt: int, cur: int, mx: int):
		_hud.show_banner("+%d СНАРЯДОВ! Боекомплект: %d/%d" % [amt, cur, mx], 2.8)
	)
	_player.ammo_empty.connect(func():
		_hud.show_banner("СНАРЯДЫ ПУШКИ ЗАКОНЧИЛИСЬ! Ищите зелёные ящики с боекомплектом!", 3.2)
	)

	_infantry = InfantrySquad.new()
	_world_root.add_child(_infantry)

	_heli = Mi24Helicopter.new()
	_world_root.add_child(_heli)
	_heli.set_parked_pos(base_data.get("helipad_pos", MilitaryBaseModel.PARKED_HELI_POS))

	_base_life = BaseSoldierLife.new()
	_world_root.add_child(_base_life)
	_base_life.setup() # existing soldier models, routes on new base zones

	_tigr_sup = TigrSupportUnit.new()
	_tigr_sup.configure("gun_support")
	_world_root.add_child(_tigr_sup)

	_cmd_tigr = TigrSupportUnit.new()
	_cmd_tigr.configure("commander")
	_world_root.add_child(_cmd_tigr)

	_civ_group = CivilianRescueGroup.new()
	_world_root.add_child(_civ_group)

	_fac_group = FactoryRescueGroup.new()
	_world_root.add_child(_fac_group)

	_audio = GameAudio.new()
	add_child(_audio)

	_mission = MissionController.new()
	add_child(_mission)

	# Phase 1 RTS foundation node (keeps existing camera & mission flow untouched).
	_rts_core = RtsCoreBootstrap.new()
	_rts_core.name = "RtsCoreBootstrap"
	add_child(_rts_core)

	var world_data := {}
	world_data.merge(base_data)
	world_data.merge(oldtown_data)
	world_data.merge(village_data)
	world_data.merge(city_data)
	world_data["road_meshes"] = all_roads

	_setup_ui(world_data)
	_apply_saved_settings()
	_start_preview_mode(world_data)
	_start_splash()

	var load_ms := Time.get_ticks_msec() - t0_ms
	print("LAST_TANK startup: %d ms | assets=%s" % [load_ms, str(asset_reg.get_stats())])

func _apply_saved_settings() -> void:
	var save_mgr := get_node_or_null("/root/SaveManager")
	var v_sfx := 0.85
	var v_amb := 0.65
	var v_ui := 0.80
	if save_mgr != null:
		_audio.set_muted(bool(save_mgr.get_setting("muted", false)))
		v_sfx = clampf(float(save_mgr.get_setting("vol_sfx", 0.85)), 0.0, 1.0)
		v_amb = clampf(float(save_mgr.get_setting("vol_ambient", 0.65)), 0.0, 1.0)
		v_ui = clampf(float(save_mgr.get_setting("vol_ui", 0.80)), 0.0, 1.0)
		_aim_sens = clampf(float(save_mgr.get_setting("aim_sens", 1.0)), 0.4, 2.0)
		_cam.zoom_dist = clampf(float(save_mgr.get_setting("zoom_dist", 34.0)), 20.0, 54.0)
		var q_mode := String(save_mgr.get_setting("graphics_quality", "medium"))
		if q_mode in GraphicsQualityManager.PRESETS:
			_quality_preset = q_mode
		var cs := String(save_mgr.get_setting("control_scheme", "arrows"))
		_control_scheme = "joystick" if cs == "joystick" else "arrows"
		_haptics_enabled = bool(save_mgr.get_setting("haptics_enabled", true))
		_hud_opacity = clampf(float(save_mgr.get_setting("hud_opacity", 0.94)), 0.45, 1.0)
		_render_scale = clampf(float(save_mgr.get_setting("render_scale", 0.9)), 0.5, 1.0)
		_shadow_dist = clampf(float(save_mgr.get_setting("shadow_dist", 80.0)), 0.0, 140.0)
		_brightness = clampf(float(save_mgr.get_setting("brightness", 1.0)), 0.6, 1.5)
		_view_dist = clampf(float(save_mgr.get_setting("view_dist", 380.0)), 160.0, 420.0)
		_button_scale = clampf(float(save_mgr.get_setting("button_scale", 1.0)), 0.75, 1.35)
		_button_mirror = bool(save_mgr.get_setting("button_mirror", false))
		_pixel_size = clampf(float(save_mgr.get_setting("pixel_size", 0.0)), 0.0, 6.0)
	_audio.set_bus_volume("SFX", v_sfx)
	_audio.set_bus_volume("Ambient", v_amb)
	_audio.set_bus_volume("UI", v_ui)
	_audio.set_weather_ambient(_weather.mode)
	_apply_quality_and_headlights()
	if _touch_ui != null:
		_touch_ui.set_control_prefs(_control_scheme, _hud_opacity, _haptics_enabled)
	if _pause_modal != null:
		_pause_modal.set_weather_label(_weather.mode)
		_pause_modal.set_quality_label(_quality_preset)
		_pause_modal.set_control_scheme_label(_control_scheme)
		_pause_modal.set_haptics_label(_haptics_enabled)
		_pause_modal.set_hud_opacity_value(_hud_opacity)
		_pause_modal.set_zoom_value(_cam.zoom_dist)
		if _pause_modal.has_method("set_bus_volume_values"):
			_pause_modal.set_bus_volume_values(v_sfx, v_amb, v_ui)
		if _pause_modal.has_method("set_sensitivity_value"):
			_pause_modal.set_sensitivity_value(_aim_sens)
		_pause_modal.set_graphics_values(_render_scale, _shadow_dist, _brightness, _view_dist)
		_pause_modal.set_button_scale_value(_button_scale)
		_pause_modal.set_layout_label(_button_mirror)
		_pause_modal.set_pixel_size_value(_pixel_size)

func _apply_quality_and_headlights() -> void:
	GraphicsQualityManager.apply(_quality_preset, get_viewport(), _sun, _weather, _foliage, _effects, _player)
	# User graphics overrides (settings tabs) win over the preset.
	get_viewport().scaling_3d_scale = _render_scale
	if _sun != null:
		_sun.shadow_enabled = _shadow_dist > 1.0
		_sun.directional_shadow_max_distance = maxf(_shadow_dist, 10.0)
		_sun.light_energy = 1.05 * _brightness
	if _cam != null:
		_cam.far = _view_dist
	if _grade_mat != null:
		_grade_mat.set_shader_parameter("pixel_size", _pixel_size)
	if _touch_ui != null and _touch_ui.has_method("set_button_prefs"):
		_touch_ui.set_button_prefs(_button_scale, _button_mirror)
	if _player != null and _weather != null:
		_player.set_headlight_factor(_weather.get_headlight_factor())
	if _zombies != null and _zombies.has_method("set_anim_pool_limit"):
		var pool_sz := 16 if _quality_preset == "low" else (32 if _quality_preset == "high" else 24)
		_zombies.set_anim_pool_limit(pool_sz)

func _setup_lighting_and_env() -> void:
	_sun = DirectionalLight3D.new()
	_sun.rotation_degrees = Vector3(-34.0, 38.0, 0.0) # low sun: long RESTAND-style shadows
	_sun.shadow_enabled = true
	# Shadow texel budget: mobile map is 2048 (project.godot) over a 95 m
	# medium-preset range instead of 1024 over 135 m — roughly 2.8x denser
	# texels where the camera actually looks (zoom 20-54 m), which removes
	# the blocky zombie/vehicle shadow edges without a bigger map.
	_sun.shadow_bias = 0.05
	_sun.shadow_normal_bias = 1.5
	_sun.shadow_blur = 1.6
	_sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	_sun.directional_shadow_split_1 = 0.14
	_sun.directional_shadow_blend_splits = true
	_sun.directional_shadow_max_distance = 135.0
	_sun.light_energy = 1.05
	_sun.light_color = Color(1.0, 0.94, 0.84)
	add_child(_sun)

	_fill = DirectionalLight3D.new()
	_fill.rotation_degrees = Vector3(-35.0, -135.0, 0.0)
	_fill.shadow_enabled = false
	_fill.light_energy = 0.30
	_fill.light_color = Color(0.68, 0.78, 0.92)
	add_child(_fill)

	var sky := Sky.new()
	var proc := ProceduralSkyMaterial.new()
	proc.sky_top_color = Color(0.30, 0.36, 0.42)
	proc.sky_horizon_color = Color(0.55, 0.56, 0.56)
	proc.ground_bottom_color = Color(0.16, 0.19, 0.16)
	sky.sky_material = proc

	var e := Environment.new()
	e.background_mode = Environment.BG_SKY
	e.sky = sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	e.ambient_light_energy = 0.62
	e.fog_enabled = true
	e.fog_light_color = Color(0.46, 0.52, 0.58)
	e.fog_density = 0.0014
	e.fog_depth_begin = 170.0
	e.fog_depth_end = 420.0
	e.tonemap_mode = Environment.TONE_MAPPER_ACES
	e.tonemap_exposure = 0.92
	# RESTAND grade: desaturated, contrasty, slightly dark
	e.adjustment_enabled = true
	e.adjustment_brightness = 1.08
	e.adjustment_contrast = 1.18
	e.adjustment_saturation = 0.50

	_env = WorldEnvironment.new()
	_env.environment = e
	add_child(_env)

func _setup_ui(world_data: Dictionary) -> void:
	_hud = GameHud.new()
	var hud_layer := CanvasLayer.new()
	hud_layer.layer = 12 # above RESTAND grade: UI stays sharp
	add_child(hud_layer)
	hud_layer.add_child(_hud)
	_hud.visible = false
	_hud.toggle_sound_pressed.connect(func():
		_audio.set_muted(not _audio.muted)
		var sm := get_node_or_null("/root/SaveManager")
		if sm != null:
			sm.set_setting("muted", _audio.muted)
	)
	_hud.pause_pressed.connect(func(): _set_paused(true))
	_hud.repair_pressed.connect(func():
		if _player.try_repair():
			_hud.show_banner("Броня частично восстановлена ремкомплектом!")
	)
	_hud.disembark_pressed.connect(func():
		var out := _infantry.toggle_embark(_player.position, _player.hull_yaw)
		_hud.show_banner("Десант высаживается в боевой порядок" if out else "Десант возвращается в десантное отделение")
	)
	_hud.airstrike_pressed.connect(func():
		if _heli.call_airstrike(_player.position):
			_hud.show_banner("Ми-24 вылетел в квадрат атаки!")
	)
	_hud.artillery_pressed.connect(func():
		# Artillery support from base: barrage ahead of the vehicle.
		var fwd := -_player.global_transform.basis.z
		var target: Vector3 = _player.position + fwd * 45.0
		for i in 8:
			_arty_queue.append(target + Vector3(randf_range(-14.0, 14.0), 0, randf_range(-14.0, 14.0)))
		_hud.show_banner("АРТИЛЛЕРИЯ: батарея с базы, огонь по квадрату!", 3.5)
	)
	_hud.tigr_support_pressed.connect(func():
		_tigr_sup.dispatch_reinforcement(Vector3(-1365.0, 0.0, 0.0), _player.position + Vector3(-12.0, 0.0, 6.0))
		_infantry.reinforce_from_tigr(_player.position + Vector3(-8.0, 0.0, 6.0))
		_hud.show_banner("Бронеавтомобиль ГАЗ «Тигр» с пулемётом и свежим десантом выдвинулся к вам!")
	)
	_hud.zoom_delta_pressed.connect(func(d: float):
		_cam.zoom_dist = clampf(_cam.zoom_dist + d, 20.0, 54.0)
		_pause_modal.set_zoom_value(_cam.zoom_dist)
		var sm := get_node_or_null("/root/SaveManager")
		if sm != null:
			sm.set_setting("zoom_dist", _cam.zoom_dist)
	)

	var grade_layer := CanvasLayer.new()
	grade_layer.layer = 5
	add_child(grade_layer)
	var grade_rect := ColorRect.new()
	grade_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	grade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var grade_shader := load("res://shaders/grade_overlay.gdshader") as Shader
	if grade_shader != null:
		var gm := ShaderMaterial.new()
		gm.shader = grade_shader
		_grade_mat = gm
		grade_rect.material = gm
	grade_layer.add_child(grade_rect)

	_menu_layer = CanvasLayer.new()
	_menu_layer.layer = 10
	add_child(_menu_layer)

	_touch_layer = CanvasLayer.new()
	_touch_layer.layer = 15
	add_child(_touch_layer)

	_touch_ui = TouchControlsUI.new()
	_touch_layer.add_child(_touch_ui)
	_touch_ui.visible = false
	_touch_ui.turret_nudge.connect(func(d: float): _player.turret_yaw = wrapf(_player.turret_yaw + d * _aim_sens, -PI, PI))
	_touch_ui.fire_changed.connect(func(a: bool): _want_fire = a)
	_touch_ui.toggle_auto_mg.connect(func():
		_player.auto_mg_enabled = not _player.auto_mg_enabled
		_touch_ui.set_auto_mg_state(_player.auto_mg_enabled)
	)

	_main_menu = MainMenuUI.new()
	_menu_layer.add_child(_main_menu)
	_main_menu.start_campaign.connect(func(v_id: String):
		_audio.play_ui_click()
		_main_menu.visible = false
		_cutscene.play(_cam)
		_cutscene.finished.connect(func(): _begin_game(v_id, world_data), CONNECT_ONE_SHOT)
	)
	_main_menu.open_settings.connect(func():
		_audio.play_ui_click()
		_pause_modal.visible = true
	)
	_main_menu.open_garage.connect(func():
		_audio.play_ui_click()
		_garage_ui.open(_selected_vehicle)
	)
	_main_menu.open_base.connect(func():
		_audio.play_ui_click()
		_base_ui.open()
	)

	_garage_ui = GarageUI.new()
	_menu_layer.add_child(_garage_ui)
	_garage_ui.purchase_sfx.connect(func(ok: bool): _audio.play_purchase(ok))
	_garage_ui.vehicle_selected.connect(func(v_id: String):
		_selected_vehicle = v_id
		if not _playing:
			_player.configure(v_id, Vector3(-1406.0, 0.0, 1.0), -PI * 0.5)
			_apply_quality_and_headlights()
		_main_menu.refresh_from_progression()
	)
	_garage_ui.closed.connect(func():
		_audio.play_ui_click()
		_main_menu.refresh_from_progression()
	)

	_base_ui = BaseUpgradeUI.new()
	_menu_layer.add_child(_base_ui)
	_base_ui.purchase_sfx.connect(func(ok: bool): _audio.play_purchase(ok))
	_base_ui.base_upgraded.connect(func(_bid: String, _lv: int):
		_sync_base_upgrade_visuals()
		_main_menu.refresh_from_progression()
	)
	_base_ui.closed.connect(func():
		_audio.play_ui_click()
		_main_menu.refresh_from_progression()
	)

	_mission_select_ui = MissionSelectUI.new()
	_menu_layer.add_child(_mission_select_ui)
	_mission_select_ui.ui_click.connect(func(): _audio.play_ui_click())
	_mission_select_ui.closed.connect(func(): _audio.play_ui_click())
	_mission_select_ui.mission_selected.connect(func(mid: String):
		_active_mission_id = mid
		_main_menu.visible = false
		_cutscene.play_chapter(_cam, mid)
		_cutscene.finished.connect(func(): _begin_game(_selected_vehicle, world_data, mid), CONNECT_ONE_SHOT)
	)
	_main_menu.open_missions.connect(func():
		_audio.play_ui_click()
		_mission_select_ui.open()
	)

	_mission_result_ui = MissionResultUI.new()
	_menu_layer.add_child(_mission_result_ui)
	_mission_result_ui.retry_requested.connect(func():
		_audio.play_ui_click()
		_begin_game(_selected_vehicle, world_data, _active_mission_id)
	)
	_mission_result_ui.next_mission_requested.connect(func(next_id: String):
		_audio.play_ui_click()
		_active_mission_id = next_id
		_begin_game(_selected_vehicle, world_data, next_id)
	)
	_mission_result_ui.garage_requested.connect(func():
		_audio.play_ui_click()
		_start_preview_mode(world_data)
		_garage_ui.open(_selected_vehicle)
	)
	_mission_result_ui.menu_requested.connect(func():
		_audio.play_ui_click()
		_start_preview_mode(world_data)
	)

	_loading_overlay = LoadingOverlay.new()
	_menu_layer.add_child(_loading_overlay)

	_briefing = BriefingModal.new()
	_menu_layer.add_child(_briefing)

	_pause_modal = PauseSettingsModal.new()
	_menu_layer.add_child(_pause_modal)
	_pause_modal.resumed.connect(func(): _set_paused(false))
	_pause_modal.restart_requested.connect(func():
		_set_paused(false)
		_begin_game(_selected_vehicle, world_data, _active_mission_id)
	)
	_pause_modal.main_menu_requested.connect(func():
		_set_paused(false)
		_start_preview_mode(world_data)
	)
	_pause_modal.bus_volume_changed.connect(func(bus_name: String, val: float):
		_audio.set_bus_volume(bus_name, val)
		var sm := get_node_or_null("/root/SaveManager")
		if sm != null:
			var key := "vol_sfx" if bus_name == "SFX" else ("vol_ambient" if bus_name == "Ambient" else "vol_ui")
			sm.set_setting(key, val, true)
	)
	_pause_modal.quality_cycled.connect(func():
		_quality_preset = GraphicsQualityManager.next_preset(_quality_preset)
		_apply_quality_and_headlights()
		_pause_modal.set_quality_label(_quality_preset)
		var sm := get_node_or_null("/root/SaveManager")
		if sm != null:
			sm.set_setting("graphics_quality", _quality_preset)
	)
	_pause_modal.control_scheme_cycled.connect(func():
		_control_scheme = "joystick" if _control_scheme == "arrows" else "arrows"
		_touch_ui.set_control_prefs(_control_scheme, _hud_opacity, _haptics_enabled)
		_pause_modal.set_control_scheme_label(_control_scheme)
		var sm := get_node_or_null("/root/SaveManager")
		if sm != null:
			sm.set_setting("control_scheme", _control_scheme)
	)
	_pause_modal.haptics_toggled.connect(func():
		_haptics_enabled = not _haptics_enabled
		_touch_ui.set_control_prefs(_control_scheme, _hud_opacity, _haptics_enabled)
		_pause_modal.set_haptics_label(_haptics_enabled)
		var sm := get_node_or_null("/root/SaveManager")
		if sm != null:
			sm.set_setting("haptics_enabled", _haptics_enabled)
	)
	_pause_modal.hud_opacity_changed.connect(func(v: float):
		_hud_opacity = v
		_touch_ui.set_control_prefs(_control_scheme, _hud_opacity, _haptics_enabled)
		var sm := get_node_or_null("/root/SaveManager")
		if sm != null:
			sm.set_setting("hud_opacity", v)
	)
	_cam.pinch_zoom_changed.connect(func(new_z: float):
		_pause_modal.set_zoom_value(new_z)
		var sm := get_node_or_null("/root/SaveManager")
		if sm != null:
			sm.set_setting("zoom_dist", new_z)
	)
	_pause_modal.sensitivity_changed.connect(func(v: float):
		_aim_sens = v
		var sm := get_node_or_null("/root/SaveManager")
		if sm != null:
			sm.set_setting("aim_sens", v)
	)
	_pause_modal.zoom_changed.connect(func(v: float):
		_cam.zoom_dist = v
		var sm := get_node_or_null("/root/SaveManager")
		if sm != null:
			sm.set_setting("zoom_dist", v)
	)

	_pause_modal.render_scale_changed.connect(func(v: float):
		_render_scale = v
		_apply_quality_and_headlights()
		var sm := get_node_or_null("/root/SaveManager")
		if sm != null: sm.set_setting("render_scale", v)
	)
	_pause_modal.shadow_dist_changed.connect(func(v: float):
		_shadow_dist = v
		_apply_quality_and_headlights()
		var sm := get_node_or_null("/root/SaveManager")
		if sm != null: sm.set_setting("shadow_dist", v)
	)
	_pause_modal.brightness_changed.connect(func(v: float):
		_brightness = v
		_apply_quality_and_headlights()
		var sm := get_node_or_null("/root/SaveManager")
		if sm != null: sm.set_setting("brightness", v)
	)
	_pause_modal.view_dist_changed.connect(func(v: float):
		_view_dist = v
		_apply_quality_and_headlights()
		var sm := get_node_or_null("/root/SaveManager")
		if sm != null: sm.set_setting("view_dist", v)
	)
	_pause_modal.button_scale_changed.connect(func(v: float):
		_button_scale = v
		_apply_quality_and_headlights()
		var sm := get_node_or_null("/root/SaveManager")
		if sm != null: sm.set_setting("button_scale", v)
	)
	_pause_modal.button_layout_cycled.connect(func():
		_button_mirror = not _button_mirror
		_pause_modal.set_layout_label(_button_mirror)
		_pause_modal.set_pixel_size_value(_pixel_size)
		_apply_quality_and_headlights()
		var sm := get_node_or_null("/root/SaveManager")
		if sm != null: sm.set_setting("button_mirror", _button_mirror)
	)
	_pause_modal.pixel_size_changed.connect(func(v: float):
		_pixel_size = v
		_apply_quality_and_headlights()
		var sm := get_node_or_null("/root/SaveManager")
		if sm != null: sm.set_setting("pixel_size", v)
	)
	_mission.objective_changed.connect(func(txt: String): _hud.set_objective(txt))
	_mission.mission_message.connect(func(title: String, body: String):
		_hud.show_banner(title + " — " + body, 5.2)
	)
	_mission.mission_completed.connect(func(mid: String):
		_show_mission_result(mid, true)
	)
	_mission.mission_failed.connect(func(mid: String, reason: String):
		_show_mission_result(mid, false, reason)
	)

	_world_data_cache = world_data
	_sync_base_upgrade_visuals()

var _world_data_cache: Dictionary = {}

func _sync_base_upgrade_visuals() -> void:
	var prog := get_node_or_null("/root/ProgressionManager")
	var nodes: Dictionary = _world_data_cache.get("base_upgrade_nodes", {})
	for k in nodes.keys():
		var n: Node3D = nodes[k] as Node3D
		if n != null and is_instance_valid(n):
			var lv := int(prog.get_base_level(String(k))) if (prog != null and prog.has_method("get_base_level")) else 0
			n.visible = lv > 0


# ---------------------------------------------------------------- splash
func _start_splash() -> void:
	# Static title art splash after the Godot boot logo, with an outlined
	# continue button at the bottom. Tap anywhere / button to enter.
	_splash_active = true
	_main_menu.visible = false
	_splash_layer = CanvasLayer.new()
	_splash_layer.layer = 30
	add_child(_splash_layer)
	var art := TextureRect.new()
	art.texture = load("res://textures/splash_art.jpg") as Texture2D
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_splash_layer.add_child(art)
	var btn := Button.new()
	btn.text = "НАЖМИТЕ НА ЭКРАН, ЧТОБЫ ПРОДОЛЖИТЬ"
	btn.add_theme_font_size_override("font_size", 30)
	btn.add_theme_color_override("font_color", Color(0.96, 0.93, 0.86))
	btn.add_theme_color_override("font_hover_color", Color(1.0, 0.85, 0.55))
	btn.add_theme_color_override("font_pressed_color", Color(1.0, 0.75, 0.40))
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.05, 0.05, 0.55)
	sb.border_color = Color(0.92, 0.88, 0.78, 0.95)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(10)
	sb.content_margin_left = 28.0
	sb.content_margin_right = 28.0
	sb.content_margin_top = 14.0
	sb.content_margin_bottom = 14.0
	btn.add_theme_stylebox_override("normal", sb)
	var sb_hover := sb.duplicate() as StyleBoxFlat
	sb_hover.bg_color = Color(0.20, 0.12, 0.05, 0.70)
	sb_hover.border_color = Color(1.0, 0.78, 0.42)
	btn.add_theme_stylebox_override("hover", sb_hover)
	btn.add_theme_stylebox_override("pressed", sb_hover)
	btn.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	btn.offset_left = -430.0
	btn.offset_right = 430.0
	btn.offset_top = -92.0
	btn.offset_bottom = -24.0
	btn.pressed.connect(_end_splash)
	_splash_layer.add_child(btn)
	_splash_hint = null
	_warmup_shaders()

func _warmup_shaders() -> void:
	# Pre-compile effect/projectile shaders behind the splash so the
	# first shot/explosion in game does not stutter (Adreno compile hitch).
	var at := Vector3(-1345.0, 2.0, 62.0)
	if _effects != null:
		_effects.spawn_explosion(at, 5.0)
		_effects.spawn_dust(at, Vector3.UP, 2.0)
		_effects.spawn_debris(at, Color(0.6, 0.55, 0.5), 8)
		_effects.spawn_muzzle_flash(at, Vector3.FORWARD)
		_effects.spawn_blood(at)
	if _projectiles != null:
		_projectiles.spawn(at, Vector3.FORWARD, 10.0, 1.0, 2.0, "shell_30mm")
		_projectiles.spawn(at, Vector3.FORWARD, 10.0, 1.0, 0.0, "pkt")

func _end_splash() -> void:
	if not _splash_active:
		return
	_splash_active = false
	for z in _splash_zombies:
		(z["node"] as Node).queue_free()
	_splash_zombies.clear()
	if _splash_layer != null:
		_splash_layer.queue_free()
		_splash_layer = null
	_audio.play_ui_click()
	_start_preview_mode(_world_data_cache)

func _tick_splash(dt: float) -> void:
	if _effects != null:
		_effects.tick(dt, _time, _cam.position)
	_weather.tick(dt, _cam.position)
	_effects.set_wind(_weather.wind_vector)
	_foliage.set_wind_strength(_weather.wind_strength)
	MilitaryBaseBuilder.update_wind(_weather.wind_vector, _weather.wind_strength, _player.position)
	_foliage.tick(_time)

func _start_preview_mode(world_data: Dictionary) -> void:
	_playing = false
	_audio.update_engine(0.0, 0.0, false, false)
	var prog := get_node_or_null("/root/ProgressionManager")
	if prog != null:
		prog.flush_save()
		_selected_vehicle = String(prog.get_selected_vehicle())
	_main_menu.visible = true
	_main_menu.refresh_from_progression()
	_garage_ui.visible = false
	_base_ui.visible = false
	if _mission_select_ui != null:
		_mission_select_ui.visible = false
	if _mission_result_ui != null:
		_mission_result_ui.visible = false
	if _loading_overlay != null:
		_loading_overlay.visible = false
	_hud.visible = false
	_touch_ui.visible = false
	_briefing.visible = false
	# Living menu backdrop: BTR at a forest camp, campfire, tent, birds.
	_player.configure(_selected_vehicle, Vector3(-1345.0, 0.0, 62.0), PI * 0.5)
	_build_menu_camp()
	_occlusion.reset(_voxels)
	_apply_quality_and_headlights()
	_sync_base_upgrade_visuals()
	_infantry.spawn_squad(Vector3(-1345.0, 0.0, 62.0))
	_weather.set_weather("clear")
	_civ_group.setup(world_data.get("evac_pos", Vector3(-272.0, 0.0, -12.5)))
	_fac_group.setup(world_data.get("factory_pickup", Vector3(-72.0, 0.0, 0.0)))
	_cam.zoom_dist = 21.0
	_cam.orbit_yaw = 1.85
	_cam.orbit_pitch = 0.42
	_cam.snap_to(Vector3(-1345.0, 0.0, 62.0))

func _begin_game(v_id: String, world_data: Dictionary, mission_id: String = "") -> void:
	if _loading_mission:
		return
	var target_mid := mission_id if not mission_id.is_empty() else _active_mission_id
	if target_mid.is_empty() or not MissionData.MISSIONS.has(target_mid):
		target_mid = "base_breakout"
	_active_mission_id = target_mid
	_selected_vehicle = v_id
	_loading_mission = true
	_playing = false
	_want_fire = false
	_main_menu.visible = false
	_garage_ui.visible = false
	_base_ui.visible = false
	if _mission_select_ui != null:
		_mission_select_ui.visible = false
	if _mission_result_ui != null:
		_mission_result_ui.visible = false
	_hud.visible = false
	_touch_ui.visible = false
	_audio.update_engine(0.0, 0.0, false, false)

	var m := MissionData.get_mission(target_mid)
	print("[DIAG][M2] begin_game start mission=%s vehicle=%s prev_zombies=%d" % [target_mid, v_id, int(_zombies.active_count) if _zombies != null else -1])
	if _loading_overlay != null:
		_loading_overlay.show_loading("МИССИЯ %d // %s" % [int(m["index"]), String(m["title"]).to_upper()], "Подготовка техники и боекомплекта...", 22.0)
	await get_tree().process_frame

	_repair_pad_timer = 0.0
	_repair_pad_banner_cd = 0.0
	var sp: Vector3 = m.get("spawn_pos", Vector3(-1406.0, 0.0, 1.0))
	var sy: float = float(m.get("spawn_yaw", -PI * 0.5))
	_player.configure(v_id, sp, sy)
	_occlusion.reset(_voxels)
	_apply_quality_and_headlights()
	_sync_base_upgrade_visuals()
	_infantry.spawn_squad(sp)
	print("[DIAG][M2] begin_game stage=player_ready mission=%s spawn=%s quality=%s" % [target_mid, str(sp), _quality_preset])
	if _loading_overlay != null:
		_loading_overlay.set_progress("Расстановка сил и целей операции...", 62.0)
	await get_tree().process_frame

	_civ_group.setup(world_data.get("evac_pos", Vector3(-272.0, 0.0, -12.5)))
	_fac_group.setup(world_data.get("factory_pickup", Vector3(-72.0, 0.0, 0.0)))
	_zombies.populate_initial_world(_physics)
	print("[DIAG][M2] begin_game stage=world_ready mission=%s zombies=%d civ_state=%s fac_state=%s" % [target_mid, int(_zombies.active_count), String(_civ_group.state), String(_fac_group.state)])
	var prog := get_node_or_null("/root/ProgressionManager")
	_mission_start_kills = int(_zombies.kill_count)
	_mission_start_rams = int(prog.get_total_rams()) if (prog != null and prog.has_method("get_total_rams")) else 0
	_mission.start_mission(target_mid, world_data, _zombies, _civ_group, _fac_group, _physics)
	_cam.snap_to(_player.position)

	if _loading_overlay != null:
		_loading_overlay.set_progress("Готово!", 100.0)
		_loading_overlay.hide_loading()
	_hud.visible = true
	_touch_ui.visible = true
	_loading_mission = false
	_playing = true
	# Convoy: Tigr leads from mission start.
	_tigr_sup.dispatch_reinforcement(_player.position + Vector3(18.0, 0.0, 0.0), _player.position + Vector3(14.0, 0.0, 0.0))
	var chapters := {"base_breakout": "ГЛАВА 1. Трасса молчит с трёх ночи.", "village_defense": "ГЛАВА 2. Старый собор. Выжившие за сеткой.", "mashgorodok": "ГЛАВА 3. Машгородок. Аня в «Медео».", "factory": "ГЛАВА 4. Завод. Там собирали не грузовики.", "dk_final": "ГЛАВА 5. Дворец автомобилестроителей. Финал."}
	_hud.show_banner(String(chapters.get(_active_mission_id, "Миасс ждёт.")), 5.0)
	print("[DIAG][M2] begin_game stage=playing mission=%s zombies=%d rts_stats=%s" % [target_mid, int(_zombies.active_count), str(_rts_core.get_stats()) if _rts_core != null else "null"])

func _show_mission_result(mission_id: String, victory: bool, failure_reason: String = "") -> void:
	_playing = false
	_want_fire = false
	_hud.visible = false
	_touch_ui.visible = false
	_audio.update_engine(0.0, 0.0, false, false)

	var m := MissionData.get_mission(mission_id)
	var prog := get_node_or_null("/root/ProgressionManager")
	var elapsed := float(_mission.mission_elapsed)
	var kills := maxi(0, int(_zombies.kill_count) - _mission_start_kills)
	var rams_now := int(prog.get_total_rams()) if (prog != null and prog.has_method("get_total_rams")) else 0
	var rams := maxi(0, rams_now - _mission_start_rams)
	var hp_ratio := clampf(_player.hp / maxf(1.0, _player.max_hp), 0.0, 1.0)
	var hp_pct := int(round(hp_ratio * 100.0))
	var fac_saved := 0
	if _fac_group != null and is_instance_valid(_fac_group) and String(_fac_group.state) == "done":
		fac_saved = int(_fac_group.get_boarded_count()) if _fac_group.has_method("get_boarded_count") else 4
	var civ_saved := 0
	if _civ_group != null and is_instance_valid(_civ_group) and String(_civ_group.state) == "done":
		civ_saved = int(_civ_group.get_boarded_count()) if _civ_group.has_method("get_boarded_count") else 6
	var saved := civ_saved + fac_saved

	var rank := "C"
	var rc := 0
	var rs := 0
	var rx := 0
	var next_id := ""
	if victory:
		rank = MissionData.compute_rank(mission_id, elapsed, hp_ratio, kills)
		rc = int(m["reward_credits"])
		rs = int(m["reward_scrap"])
		rx = int(m["reward_xp"])
		next_id = MissionData.get_next_mission_id(mission_id)
		if prog != null and prog.has_method("record_mission_result"):
			prog.record_mission_result(mission_id, rank, rc, rs, rx)
		_audio.play_purchase(true)
	else:
		if prog != null:
			prog.flush_save()
		_audio.play_purchase(false)

	if _mission_result_ui != null:
		_mission_result_ui.show_result(victory, "Миссия %d: %s" % [int(m["index"]), String(m["title"])], rank, elapsed, kills, rams, hp_pct, saved, rc, rs, rx, next_id, failure_reason)

func _set_paused(p: bool) -> void:
	_paused = p
	_pause_modal.visible = p
	if p:
		_audio.update_engine(0.0, 0.0, false, false)
		var prog := get_node_or_null("/root/ProgressionManager")
		if prog != null:
			prog.flush_save()

func _on_player_fired_main(origin: Vector3, dir: Vector3, speed: float, dmg: float, radius: float, kind: String) -> void:
	_projectiles.spawn(origin, dir, speed, dmg, radius, kind)
	_cam.add_shake(0.32 if radius < 3.5 else 0.72)

func _on_player_fired_mg(origin: Vector3, dir: Vector3, speed: float, dmg: float) -> void:
	_projectiles.spawn(origin, dir, speed, dmg, 0.0, "pkt")

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if _garage_ui != null and _garage_ui.visible:
			_garage_ui.visible = false
		elif _base_ui != null and _base_ui.visible:
			_base_ui.visible = false
		elif _mission_select_ui != null and _mission_select_ui.visible:
			_mission_select_ui.visible = false
		elif _mission_result_ui != null and _mission_result_ui.visible:
			_mission_result_ui.visible = false
			_start_preview_mode(_world_data_cache)
		elif _playing:
			_set_paused(not _paused)
	elif what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_CLOSE_REQUEST:
		var prog := get_node_or_null("/root/ProgressionManager")
		if prog != null:
			prog.flush_save()

func _process(delta: float) -> void:
	# Adaptive resolution for Snapdragon/Adreno: hold 30+ FPS.
	if delta > 0.0:
		_fps_acc += delta
		_fps_n += 1
		if _fps_n >= 45:
			var avg: float = _fps_acc / float(_fps_n)
			_fps_acc = 0.0
			_fps_n = 0
			if avg > 0.040 and _dyn_scale > 0.55:
				_dyn_scale = maxf(0.55, _dyn_scale - 0.07)
				get_viewport().scaling_3d_scale = minf(_render_scale, _dyn_scale)
			elif avg < 0.020 and _dyn_scale < _render_scale:
				_dyn_scale = minf(_render_scale, _dyn_scale + 0.04)
				get_viewport().scaling_3d_scale = _dyn_scale
	var dt := minf(delta, 0.05)
	_time += dt
	_tick_rubble(dt)

	if not _playing:
		if _splash_active:
			_tick_splash(dt)
			return
		if _base_life != null:
			_base_life.tick(dt, _player.position if _player != null else Vector3(99999.0, 0.0, 99999.0))
		if _cutscene == null or not _cutscene.visible:
			_cam.orbit_yaw = 1.85 + sin(_time * 0.07) * 0.35
			_cam.tick(dt, Vector3(-1345.0, 0.0, 62.0))
		_effects.player_pos = _player.position
		_effects.tick(dt, _time, _cam.position)
		_weather.tick(dt, _cam.position)
		_effects.set_wind(_weather.wind_vector)
		_foliage.set_wind_strength(_weather.wind_strength)
		MilitaryBaseBuilder.update_wind(_weather.wind_vector, _weather.wind_strength, _player.position)
		_foliage.tick(_time)
		return

	if not _arty_queue.is_empty():
		_arty_timer -= dt
		if _arty_timer <= 0.0:
			_arty_timer = 0.55
			var hit: Vector3 = _arty_queue.pop_front()
			_effects.spawn_explosion(hit, 6.0)
			# Building destruction: falling concrete debris, dust, rubble pile.
			_effects.spawn_debris(hit + Vector3(0, 4.0, 0), Color(0.62, 0.58, 0.52), 14)
			_effects.spawn_debris(hit + Vector3(0, 7.0, 0), Color(0.55, 0.42, 0.34), 10)
			for d in 5:
				_effects.spawn_dust(hit + Vector3(randf_range(-3.0, 3.0), 1.0 + float(d), randf_range(-3.0, 3.0)), Vector3.UP * 1.5, 2.6)
			_spawn_rubble(hit)
			_spawn_ground_crater(hit)
			if _voxels != null:
				_voxels.carve_crater(hit + Vector3(0, 3.0, 0), 5.5, _effects, 6.5)
			_effects.spawn_dust(hit + Vector3(0, 2.0, 0), Vector3.UP * 2.0, 3.0)
			for z in _zombies.zombies:
				if bool(z.get("alive", false)) and (z["pos"] as Vector3).distance_squared_to(hit) < 100.0:
					_zombies.damage_zombie(z, 220.0, _effects, _audio, false, Vector3.UP, "shell_120mm")
	_radio_timer -= dt
	if _radio_timer <= 0.0:
		_radio_timer = 55.0
		var lines := ["ВОЛКОВ: Держите трассу, город ждёт.", "АНЯ: В «Медео» тихо… пока тихо. Я на связи.", "СЕРЁГА: Дизель поёт, пушка заряжена. Работаем!", "ВОЛКОВ: Без героизма. Машина у нас одна.", "АНЯ: Вижу движение у проспекта. Будьте осторожны."]
		_hud.show_banner(lines[_radio_idx % lines.size()], 4.0)
		_radio_idx += 1
	if _paused:
		return

	if Input.is_action_just_pressed("ui_cancel"):
		_set_paused(true)
		return

	var k_fwd := Input.get_axis("move_backward", "move_forward")
	var k_turn := Input.get_axis("turn_right", "turn_left")
	var k_turret := Input.get_axis("turret_right", "turret_left") + _touch_ui.turret_hold
	var throttle := clampf(k_fwd + _touch_ui.drive_throttle, -1.0, 1.0)
	var steer := clampf(-k_turn + _touch_ui.drive_steer, -1.0, 1.0)
	var fire_now := _want_fire or Input.is_action_pressed("fire_main")

	_player.tick(dt, throttle, steer, k_turret * _aim_sens, fire_now, _physics, _zombies.zombies, _effects, _audio, _zombies)
	if fire_now:
		_zombies.notify_noise(_player.position, 140.0, 1.0, "cannon")
	if absf(float(_player.speed)) > 3.0:
		_zombies.notify_noise(_player.position, 70.0, 0.6, "engine")
	_audio.set_listener_pos(_player.position)
	var max_spd := maxf(1.0, float(_player.spec.get("max_fwd", 16.5)))
	var is_heavy := (_selected_vehicle == "abrams" or _selected_vehicle == "ural")
	_audio.update_engine(absf(_player.speed) / max_spd, throttle, is_heavy, true)
	_tick_repair_pad(dt)
	_update_vehicle_blob_shadows()
	_physics.tick(dt, _effects, _audio, _zombies)
	# RESTAND dust kicked up by the wheels/tracks at speed
	_dust_timer -= dt
	if absf(float(_player.speed)) > 4.5 and _dust_timer <= 0.0:
		_dust_timer = 0.07
		var back := -_player.get_forward_dir()
		var side := Vector3(-back.z, 0.0, back.x)
		for sx in [-1.15, 1.15]:
			_effects.spawn_dust(_player.position + back * 3.1 + side * sx + Vector3(0, 0.35, 0),
				back * absf(float(_player.speed)) * 0.28 + Vector3(randf_range(-0.6, 0.6), 0.0, randf_range(-0.6, 0.6)),
				clampf(absf(float(_player.speed)) / 12.0, 0.6, 1.5))
	_foliage.crush_trees_near(_player.position, _player.get_hull_radius() + 0.5, _effects)
	# Ram destruction: heavy vehicle ploughs through voxel walls.
	_ram_timer -= dt
	if absf(float(_player.speed)) > 6.0 and _ram_timer <= 0.0 and _voxels != null:
		_ram_timer = 0.25
		var nose: Vector3 = _player.position + _player.get_forward_dir() * 3.2 + Vector3(0, 1.6, 0)
		if _voxels.hit_test_point(nose):
			_voxels.carve_crater(nose, 3.4, _effects, 3.2)
			_effects.spawn_dust(nose, Vector3.UP * 1.5, 2.2)
			_cam.add_shake(0.35)
	if _base_life != null:
		_base_life.tick(dt, _player.position)
	_infantry.tick(dt, _time, _player, _zombies, _projectiles, _physics, _effects, _audio)
	_tigr_sup.tick(dt, _player, _zombies, _projectiles, _physics, _effects, _audio)
	_cmd_tigr.tick(dt, _player, _zombies, _projectiles, _physics, _effects, _audio)
	_heli.tick(dt, _zombies, _projectiles, _effects, _audio)
	_civ_group.tick(dt, _time, _player, _physics)
	_fac_group.tick(dt, _time, _player, _physics)
	_zombies.tick(dt, _time, _player, _infantry, _physics, _effects, _audio)
	_projectiles.tick(dt, _zombies, _voxels, _effects, _audio, _physics)
	_effects.player_pos = _player.position
	MilitaryBaseBuilder.break_guardrails_near(_player.position, _player.speed)
	if _rescue != null:
		_rescue.tick(dt, _player.position, _zombies, _effects, _audio)
	_effects.tick(dt, _time, _cam.position)
	_weather.tick(dt, _player.position)
	_effects.set_wind(_weather.wind_vector)
	_foliage.set_wind_strength(_weather.wind_strength)
	MilitaryBaseBuilder.update_wind(_weather.wind_vector, _weather.wind_strength, _player.position)
	if _pause_modal != null:
		_pause_modal.set_weather_label(_weather.mode)
	_foliage.tick(_time)
	var vel_vec := _player.get_forward_dir() * float(_player.speed)
	var aim_dir := Vector3(-sin(_player.turret_yaw), 0.0, -cos(_player.turret_yaw))
	_cam.tick(dt, _player.position, vel_vec, aim_dir, absf(float(_player.speed)))
	_occlusion.tick(dt, _cam.position, _player.position, _voxels)

	_mission.tick(dt, _time, _player, _zombies, _civ_group, _fac_group, _cmd_tigr, _physics)
	_hud_timer -= dt
	if _hud_timer <= 0.0:
		_hud_timer = 0.1
		_hud.update_hud(_player, _zombies, _infantry, _heli, _tigr_sup, _cam.zoom_dist, _audio.muted)
	_tactical_ui_timer -= dt
	if _tactical_ui_timer <= 0.0:
		_tactical_ui_timer = 0.08
		var obj_info := _get_current_objective_pos()
		_hud.update_tactical_overlay(_cam, _player, _zombies, _infantry, _tigr_sup, _cmd_tigr, _physics, obj_info["pos"], bool(obj_info["show"]))
	_touch_ui.set_ammo_state(_player.ammo, _player.max_ammo, _player.reload_timer)

	if _player.hp <= 0.0:
		_show_mission_result(_active_mission_id, false)

func _tick_repair_pad(dt: float) -> void:
	if _repair_pad_banner_cd > 0.0:
		_repair_pad_banner_cd = maxf(0.0, _repair_pad_banner_cd - dt)
	var pads: Array = [_world_data_cache.get("repair_pad_pos", Vector3(-1386.0, 0.0, 12.0)), Vector3(260.0, 0.0, -20.0), Vector3(300.0, 0.0, 28.0), Vector3(88.0, 0.0, 8.0)]
	var d := 9999.0
	for pad_pos in pads:
		d = minf(d, Vector2(_player.position.x - pad_pos.x, _player.position.z - pad_pos.z).length())
	if d > 9.0:
		_repair_pad_timer = 0.0
		return
	if _player.hp >= _player.max_hp and _player.ammo >= _player.max_ammo:
		return
	var prog := get_node_or_null("/root/ProgressionManager")
	var rb_lv := int(prog.get_base_level("repair_bay")) if (prog != null and prog.has_method("get_base_level")) else 0
	var tick_interval := maxf(0.35, 0.85 - float(rb_lv) * 0.14)
	_repair_pad_timer += dt
	if _repair_pad_timer >= tick_interval:
		_repair_pad_timer = 0.0
		var repaired := false
		if _player.hp < _player.max_hp:
			_player.hp = minf(_player.max_hp, _player.hp + _player.max_hp * (0.09 + float(rb_lv) * 0.03))
			repaired = true
		if _player.ammo < _player.max_ammo:
			_player.ammo = mini(_player.max_ammo, _player.ammo + 6 + rb_lv * 2)
			repaired = true
		if repaired and _repair_pad_banner_cd <= 0.0:
			_repair_pad_banner_cd = 4.5
			_hud.show_banner("Полевой ремонт и пополнение БК на базе...", 2.4)

func _get_current_objective_pos() -> Dictionary:
	match String(_mission.phase):
		"base_briefing":
			return {"pos": Vector3(-1380.0, 0.0, 0.0), "show": true}
		"travel_to_village", "village_defense", "village_evac":
			return {"pos": _world_data_cache.get("evac_pos", Vector3(-272.0, 0.0, -12.5)), "show": true}
		"travel_to_city", "city_sweep":
			return {"pos": Vector3(-72.0, 0.0, 0.0), "show": true}
		"factory_rescue":
			return {"pos": _world_data_cache.get("factory_pickup", Vector3(-72.0, 0.0, 0.0)), "show": true}
		"outpost_build", "city_horde":
			return {"pos": _world_data_cache.get("skver_outpost_pos", Vector3(88.0, 0.0, 3.0)), "show": true}
		"boss_fight":
			for z in _zombies.zombies:
				if bool(z["alive"]) and String(z["kind"]) == "boss":
					return {"pos": z["pos"], "show": true}
			return {"pos": Vector3(106.0, 0.0, 0.0), "show": true}
		_:
			return {"pos": Vector3.ZERO, "show": false}

func _update_vehicle_blob_shadows() -> void:
	if _effects == null:
		return
	var tw := float(_player.spec.get("track_width", 1.25))
	var plen := 8.2 if _player.vehicle_id == "abrams" else 7.6
	_effects.update_blob_shadow(0, _player.position, _player.hull_yaw, tw * 2.30, plen * 0.92)
	if _tigr_sup != null and _tigr_sup.visible and _tigr_sup.state != "hidden":
		_effects.update_blob_shadow(1, _tigr_sup.position, _tigr_sup.yaw, 2.4, 5.0)
	else:
		_effects.clear_blob_shadow(1)
	if _cmd_tigr != null and _cmd_tigr.visible and _cmd_tigr.state != "hidden":
		_effects.update_blob_shadow(2, _cmd_tigr.position, _cmd_tigr.yaw, 2.4, 5.0)
	else:
		_effects.clear_blob_shadow(2)


var _menu_camp_built: bool = false
var _hud_timer := 0.0
var _ram_timer := 0.0
var _radio_timer: float = 35.0
var _radio_idx: int = 0
var _arty_queue: Array = []
var _arty_timer: float = 0.0
func _build_menu_camp() -> void:
	if _menu_camp_built:
		return
	_menu_camp_built = true
	var camp := Node3D.new()
	camp.position = Vector3(-1345.0, 0.0, 62.0)
	add_child(camp)
	var tent_mat := StandardMaterial3D.new()
	tent_mat.albedo_color = Color(0.32, 0.38, 0.26)
	tent_mat.roughness = 0.95
	var tent := MeshInstance3D.new()
	var prism := PrismMesh.new()
	prism.size = Vector3(4.2, 2.2, 3.4)
	tent.mesh = prism
	tent.material_override = tent_mat
	tent.position = Vector3(6.5, 1.1, -4.0)
	tent.rotation.y = 0.5
	camp.add_child(tent)
	var log_mat := StandardMaterial3D.new()
	log_mat.albedo_color = Color(0.36, 0.26, 0.18)
	for i in 5:
		var logm := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.14
		cyl.bottom_radius = 0.14
		cyl.height = 1.3
		logm.mesh = cyl
		logm.material_override = log_mat
		var a := float(i) / 5.0 * TAU
		logm.position = Vector3(4.2 + cos(a) * 0.4, 0.16, 2.8 + sin(a) * 0.4)
		logm.rotation = Vector3(PI * 0.5, 0, a)
		camp.add_child(logm)
	if _effects != null:
		_effects.add_ambient_fire(Vector3(-1340.8, 0.25, 64.8), 1.6)
	var fire_light := OmniLight3D.new()
	fire_light.position = Vector3(4.2, 1.2, 2.8)
	fire_light.light_color = Color(1.0, 0.55, 0.22)
	fire_light.light_energy = 2.2
	fire_light.omni_range = 14.0
	camp.add_child(fire_light)
	var birds := AudioStreamPlayer.new()
	var stream: AudioStream = load("res://audio/birds.ogg")
	if stream is AudioStreamOggVorbis:
		(stream as AudioStreamOggVorbis).loop = true
	birds.stream = stream
	birds.volume_db = -14.0
	add_child(birds)
	birds.play()


func _register_rubble(node: Node3D, mats: Array) -> void:
	# Ring cap: oldest pile is recycled when the cap is hit, so the
	# count (and its draw calls) can never grow past MAX_RUBBLE_PILES.
	while _rubble_nodes.size() >= MAX_RUBBLE_PILES:
		var old: Dictionary = _rubble_nodes.pop_front()
		if is_instance_valid(old["node"]):
			(old["node"] as Node).queue_free()
	_rubble_nodes.append({"node": node, "life": RUBBLE_TTL, "mats": mats})

func _tick_rubble(dt: float) -> void:
	var i := _rubble_nodes.size() - 1
	while i >= 0:
		var r: Dictionary = _rubble_nodes[i]
		r["life"] = float(r["life"]) - dt
		var node: Node3D = r["node"]
		if float(r["life"]) <= 0.0 or not is_instance_valid(node):
			if is_instance_valid(node):
				node.queue_free()
			_rubble_nodes.remove_at(i)
		elif float(r["life"]) < 6.0:
			# Fade + sink over the last seconds, then free.
			var k := clampf(float(r["life"]) / 6.0, 0.0, 1.0)
			for m in r["mats"]:
				var sm := m as StandardMaterial3D
				sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				sm.albedo_color.a = k
			node.position.y = -0.35 * (1.0 - k)
		i -= 1

func _spawn_rubble(pos: Vector3) -> void:
	var rubble := Node3D.new()
	rubble.position = Vector3(pos.x, 0.0, pos.z)
	add_child(rubble)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.50, 0.47, 0.43)
	mat.roughness = 1.0
	# Smaller, fewer chunks in a tighter pile (was 9 x up to 2.2 m
	# spread over 8 m -- artillery buried the whole highway).
	for i in 7:
		var chunk := MeshInstance3D.new()
		var bm := BoxMesh.new()
		var sz := randf_range(0.35, 1.05)
		bm.size = Vector3(sz, sz * 0.45, sz * randf_range(0.6, 1.2))
		chunk.mesh = bm
		chunk.material_override = mat
		chunk.position = Vector3(randf_range(-2.4, 2.4), 0.16, randf_range(-2.4, 2.4))
		chunk.rotation = Vector3(randf_range(-0.4, 0.4), randf() * TAU, randf_range(-0.4, 0.4))
		chunk.visibility_range_end = 170.0
		rubble.add_child(chunk)
	_register_rubble(rubble, [mat])


func _spawn_crater(pos: Vector3) -> void:
	# Voxel-style facade crater: dark broken hole with jagged chunks.
	var crater := Node3D.new()
	crater.position = Vector3(pos.x, randf_range(2.5, 6.5), pos.z)
	add_child(crater)
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.08, 0.07, 0.06)
	dark.roughness = 1.0
	var hole := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = randf_range(2.2, 3.4)
	cyl.bottom_radius = cyl.top_radius
	cyl.height = 0.6
	cyl.radial_segments = 9
	hole.mesh = cyl
	hole.material_override = dark
	hole.rotation.x = PI * 0.5
	crater.add_child(hole)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.58, 0.52, 0.45)
	for i in 8:
		var chunk := MeshInstance3D.new()
		var bm := BoxMesh.new()
		var sz := randf_range(0.3, 0.8)
		bm.size = Vector3(sz, sz, sz * 0.6)
		chunk.mesh = bm
		chunk.material_override = mat
		var a := float(i) / 8.0 * TAU
		chunk.position = Vector3(cos(a) * cyl.top_radius, sin(a) * cyl.top_radius, 0.2)
		chunk.rotation.z = a
		chunk.visibility_range_end = 170.0
		crater.add_child(chunk)
	_register_rubble(crater, [mat, dark])

func _spawn_ground_crater(pos: Vector3) -> void:
	var disc := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 3.4
	cyl.bottom_radius = 3.8
	cyl.height = 0.12
	disc.mesh = cyl
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.16, 0.14, 0.12)
	m.roughness = 1.0
	disc.material_override = m
	disc.position = Vector3(pos.x, 0.06, pos.z)
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	disc.visibility_range_end = 190.0
	_world_root.add_child(disc)
	var holder := Node3D.new()
	holder.position = disc.position
	# Register the disc itself for cap/fade via a wrapper entry:
	# reparent under a holder so sink/fade moves it as one piece.
	_world_root.remove_child(disc)
	disc.position = Vector3.ZERO
	holder.add_child(disc)
	_world_root.add_child(holder)
	_register_rubble(holder, [m])


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo \
			and event.keycode == KEY_F9 and _geo_debug != null:
		_geo_debug.visible = not _geo_debug.visible

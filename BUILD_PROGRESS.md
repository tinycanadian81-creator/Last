# BUILD_PROGRESS — LAST TANK: ZOMBIE APOCALYPSE

- **Текущая версия проекта на диске:** `v1.4` (`versionCode = 5`, `versionName = "1.4"`, `applicationId = "com.aistudio.deaddrift.xkmpqz"`)
- **Последняя завершённая рабочая сессия:** **`SESSION 07 — КАМПАНИЯ ИЗ 5 МИССИЙ, ИТОГИ, СБОРКА APK v1.4 И ФИНАЛЬНЫЙ QA-ПАКЕТ` (`PHASE 12 + PHASE 13`)**
- **Текущий статус:** **ROADMAP `SESSION 01 – SESSION 07` ПОЛНОСТЬЮ ЗАВЕРШЁН** (`62` `.gd` скрипта, `3` `.gdshader`, `58` классов в `global_script_class_cache.cfg`, `0` ошибок / `0` предупреждений; подписанный `arm64-v8a` APK `v1.4` собран и разрезан на `3` тома в `apk/`). Авторантайм-QA на эмуляторе: `BLOCKED` (нет эмулятора / ADB / `godot` CLI).
- **Дата обновления:** `2026-12-21`

---

## Актуальный статус `SESSION 07` (`PHASE 12 + PHASE 13`)

### Новые файлы
- `scripts/data/MissionData.gd` (`Resource`) — 5 операций кампании (`base_breakout`, `village_evac`, `factory_raid`, `outpost_hold`, `boss_assault`), точки спавна, цели, награды и расчёт ранга `C/B/A/S`.
- `scripts/ui/MissionSelectUI.gd` — адаптивное меню выбора миссий с отображением открытых операций, лучших рангов и наград.
- `scripts/ui/MissionResultUI.gd` — экран итогов (победа / поражение, ранг `C/B/A/S`, время, убийства, тараны, HP, спасённые, награды, кнопки `ДАЛЕЕ` / `ПОВТОРИТЬ` / `В ГАРАЖ` / `В МЕНЮ`).
- `scripts/ui/LoadingOverlay.gd` — компактный экран загрузки с прогрессом при переключении миссий.
- `/QA_GAMEPLAY_REPORT.md` — итоговый QA-отчёт (статическая проверка, проверка APK, честный статус `BLOCKED` для авторантайма и чек-лист для Samsung Galaxy Z Fold4).

### Изменённые файлы
- `scripts/core/MissionController.gd` — поддержка `start_mission()`, трекинга `mission_elapsed`, сигнала `mission_completed(mission_id)` и финала каждой из 5 миссий.
- `scripts/core/ProgressionManager.gd` — методы `get_mission_rank()`, `is_mission_unlocked()`, `record_mission_result()`.
- `scripts/ui/MainMenuUI.gd` — кнопка **`МИССИИ`** и обновлённая метка версии **`• v1.4`**.
- `scripts/core/GameMain.gd` — связка `MissionSelectUI`, `MissionResultUI`, `LoadingOverlay`, асинхронный запуск миссий (`await get_tree().process_frame`), сохранение рангов и чистая навигация «Назад».
- `.godot/global_script_class_cache.cfg` — добавлены `LoadingOverlay`, `MissionData`, `MissionResultUI`, `MissionSelectUI` (итого `58` классов).
- `app/build.gradle.kts` — `versionCode = 5`, `versionName = "1.4"` (конфиги подписи, ABI и зависимости сохранены без изменений).
- `apk/README.txt` — обновлены контрольные суммы SHA-256 и инструкция для **`v1.4`**.

### Сборка APK `v1.4` (`arm64-v8a`)
- Файл: `app/build/outputs/apk/debug/app-debug.apk` (`46 893 850` байт / `44.72 МБ`, SHA-256 `8883e75f3287d8fd94201e03175cf2e1efc811539993a8f2d4407830ad310ada`).
- Проверки: `ZIP CRC OK`, `apksigner` v2 `true` (`1 signer`), `targetSdk = 36`, `native-code = arm64-v8a`, все `62` `.gd` и `3` `.gdshader` внутри.
- Тома: `apk/LastTank-v1.4-arm64.apk.001–.003` (старые `v1.3` удалены; контрольная склейка SHA-256 пройдена).

---

## Актуальный статус `SESSION 06` (`PHASE 10 + PHASE 11`)

### Новые файлы
- `default_bus_layout.tres` — шины `Master`, `SFX`, `Music`, `UI`, `Ambient` (подключено в `project.godot`).
- `scripts/audio/AudioManager.gd` — менеджер аудиошин с сохранением громкости, процедурным синтезом многослойных PCM-эффектов и циклов (двигатель RPM, погода `clear`/`rain`/`ash_storm`, UI-клики/покупки/ошибки), пулом голосов, антиспам-кулдаунами, дистанционным затуханием и авто-перекрытием файлами `res://audio/<key>.ogg|.wav` при их добавлении.
- `scripts/data/UpgradeData.gd` (`Resource`) — каталог 4 единиц техники (`btr80a`, `abrams`, `tigr`, `ural`), 6 веток прокачки техники (`armor`, `engine`, `cannon`, `ammo`, `ram_blade`, `mg`, уровни `0..4`) и 4 построек базы (`armory`, `repair_bay`, `comms_hq`, `barracks`, уровни `0..3`).
- `scripts/core/ProgressionManager.gd` *(autoload в `project.godot`)* — экономика (`credits`/`scrap`/`xp`), награды с `EventBus` (`zombie_killed`, `wreck_destroyed`, `crate_destroyed`, `building_collapsed`) и бонус за победу, покупка/выбор техники, прокачка и сохранение через `SaveManager` с отложенным `flush_save()`.
- `scripts/ui/GarageUI.gd` — адаптивное прокручиваемое окно гаража (покупка/выбор 4 машин, статы с учётом апгрейдов, 6 веток прокачки, кнопки `≥ 48px`).
- `scripts/ui/BaseUpgradeUI.gd` — адаптивное окно развития базы (4 сооружения, шкалы уровней, стоимость, эффекты).

### Изменённые файлы
- `project.godot` — подключён `buses/default_bus_layout="res://default_bus_layout.tres"` и автозагрузка `ProgressionManager`.
- `scripts/audio/GameAudio.gd` — переведён в фасад над `AudioManager` с сохранением API и новыми методами (`play_ram`, `play_ui_click`, `play_purchase`, `update_engine`, `set_weather_ambient`, `set_bus_volume`).
- `scripts/core/SaveManager.gd` — добавлены ключи по умолчанию `haptics_enabled`, `hud_opacity`, `vol_sfx`, `vol_ambient`, `vol_ui`.
- `scripts/ui/PauseSettingsModal.gd` — прокручиваемая карточка и слайдеры громкости шин **`SFX`**, **`Эмбиент`**, **`UI`**.
- `scripts/data/VehicleData.gd` — добавлены сбалансированные характеристики **`tigr`** и **`ural`**.
- `scripts/vehicles/PlayerVehicle.gd` — загрузка модифицированных статов из `ProgressionManager`, поддержка моделей `TigrBuilder` и `Ural4320Builder` (с надстройкой турели для Урала), бонусы `armory`/`repair_bay`, фары и выхлоп для всех 4 машин.
- `scripts/world/MilitaryBaseBuilder.gd` — 4 переключаемые 3D-группы построек базы (`base_upgrade_nodes`) и размеченная **площадка полевого ремонта и пополнения БК** (`repair_pad_pos`).
- `scripts/ui/MainMenuUI.gd` — кнопки **`ГАРАЖ`** и **`БАЗА`**, индикатор кредитов/лома, сетка всех 4 машин с блокировкой и обновлением статов.
- `scripts/core/GameMain.gd` — связка `GarageUI`, `BaseUpgradeUI`, слайдеров шин аудио, динамического RPM-мотора и эмбиента погоды, синхронизация 3D-построек базы, логика площадки ремонта/БК, бонус за победу и сохранение прогресса при паузе/сворачивании/выходе.
- `.godot/global_script_class_cache.cfg` — добавлены `AudioManager`, `BaseUpgradeUI`, `GarageUI`, `UpgradeData` (итого `54` класса).

### Следующий шаг
- **Ожидание команды пользователя** на старт **`SESSION 07` (`Phase 12 + Phase 13`)**: полировка UX/кампании/босса, финальный QA-аудит и сборка нового `arm64-v8a` APK (`v1.4`).

---

## Актуальный статус `SESSION 05` (`PHASE 8 + PHASE 9`)

### Новые файлы
- `scripts/data/VehicleData.gd` (`Resource`) — централизованные характеристики техники с массой (`mass_tons`) и силой тарана (`ram_power`), исправлен аномальный разгон `M1A2 Abrams` (`29.0 → 7.6`).
- `scripts/camera/OcclusionFader.gd` — автоматическое скрытие верхних этажей высоких зданий, перекрывающих линию обзора от камеры к машине.
- `scripts/ui/MinimapWidget.gd` — процедурная тактическая мини-карта без лишних текстур (дороги, база/село/Миасс, союзники, орда, босс, ящики БК при `≤ 25%`, маркер цели).
- `scripts/ui/ObjectiveArrow.gd` — краевая стрелка направления к текущей цели миссии с дистанцией в метрах.

### Изменённые файлы
- `scripts/vehicles/PlayerVehicle.gd` — загрузка характеристик из `VehicleData.get_spec()`.
- `scripts/physics/WorldPhysicsManager.gd` — учёт массы и `ram_power` техники при таране машин; ступенчатая деформация остовов (просадка/крен/обгорание и обломки) **без сплющивания колёс в блин** (`scale.y >= 0.78`).
- `scripts/camera/IsometricCamera.gd` — `look-ahead` по вектору скорости и прицела башни, динамический отлёт камеры на скорости (`+0..6.5м`) и `pinch-to-zoom` двумя пальцами.
- `scripts/physics/VoxelBuildingSystem.gd` — `get_occluding_buildings()` и `set_building_cutaway()` для `OcclusionFader`.
- `scripts/ui/TouchControlsUI.gd` — переключаемая схема **`СТРЕЛКИ / ДЖОЙСТИК`**, виртуальный стик с отрисовкой, прозрачность кнопок и опциональная тактильная вибрация (`Input.vibrate_handheld`).
- `scripts/ui/GameHud.gd` — встроены `MinimapWidget` (адаптивный размер `124×92` / `164×116`), `ObjectiveArrow` и индикаторы кулдауна на кнопках `РЕМКОМПЛ.` и `МИ-8`.
- `scripts/ui/PauseSettingsModal.gd` — добавлены переключатели схемы управления, вибрации и ползунок прозрачности кнопок.
- `scripts/core/GameMain.gd` — подключены `OcclusionFader`, `pinch_zoom_changed`, расчёт координат цели по фазе миссии (`_get_current_objective_pos()`), сохранение `control_scheme` / `haptics_enabled` / `hud_opacity` в `SaveManager`.
- `.godot/global_script_class_cache.cfg` — добавлены `MinimapWidget`, `ObjectiveArrow`, `OcclusionFader`, `VehicleData` (итого `50` классов).

### Следующий шаг
- **Ожидание команды пользователя** на старт **`SESSION 06` (`Phase 10 + Phase 11`)**: аудиошины и звуковая подсистема (`default_bus_layout.tres`, `AudioManager`), экономика, гараж, прокачка техники и визуальное развитие военной базы.

---

## Актуальный статус `SESSION 04` (`PHASE 6 + PHASE 7`)

### Новые файлы (`scripts/zombies/`)
- `ZombieCrowdManager.gd` — управление пулом слотов, синхронизация с `SpatialHashGrid`, тайм-слайсинг восприятия (3 кадра для среднего радиуса), распределение спавна архетипов.
- `ZombiePerception.gd` — зрение, выбор цели (игрок vs пехота) и буфер шумовых стимулов (выстрелы 30мм/120мм/ПКТ, взрывы, мотор техники).
- `ZombieNavigation.gd` — локальный BFS `Flow-Field` (`25×25`, ячейка `4×4м`) вокруг игрока с пересчётом по смене клетки / обрушению зданий + Boids `separation` по `SpatialHashGrid`.
- `ZombieStateMachine.gd` — конечный автомат (`IDLE`, `WANDER`, `ALERT`, `INVESTIGATE`, `CHASE`, `ATTACK` с замахом, `STAGGER`, `KNOCKBACK`, `DEAD`).
- `ZombieCombat.gd` — 4 обычных архетипа (`slow`, `fast`, `brute`, `exploder`) + `boss`, фаза замаха и ограничитель частоты звуков попаданий (`75 мс`).
- `ZombieDamage.gd` — раздельные реакции на `pkt`/`shell_30mm`/`shell_120mm`/`explosion`/`ram`/`exploder`, сопротивление отбрасыванию по массе, вспышка попадания, детонация `exploder` и счётчики серий убийств/таранов.
- `ZombieAnimation.gd` — Tier 0 пул `ghoul_animation.glb` с гистерезисом (`36м`/`44м`) и масштабированием по качеству (`16`/`24`/`32`) + контактные blob-тени; Tier 1 процедурный низкополигональный гуманоидный силуэт `ArrayMesh` вместо кубов `BoxMesh`; Tier 2 заморозка дальше `160м`.

### Изменённые файлы
- `scripts/zombies/ZombieSystem.gd` — переписан в фасад-координатор всех 7 модулей с полной обратной совместимостью API и подпиской на `EventBus.building_collapsed(building_id, center)`.
- `scripts/vehicles/PlayerVehicle.gd` — передача шумовых стимулов от пушки и ПКТ в `ZombieSystem.notify_noise`.
- `scripts/combat/ProjectileSystem.gd` — передача типа оружия/направления попадания и шума взрыва.
- `scripts/core/GameMain.gd` — связка лимита Tier 0 анимированных зомби с пресетом графики (`Low=16`, `Medium=24`, `High=32`).
- `.godot/global_script_class_cache.cfg` — добавлены все 7 модулей ИИ (итого `46` классов).

### Следующий шаг
- **Ожидание команды пользователя** на старт **`SESSION 05` (`Phase 8 + Phase 9`)**: физика массы/столкновений, баланс `Abrams`, умная камера (`look-ahead`/pinch-zoom/occlusion), мини-карта, стрелка цели и полировка touch-управления под Fold4.

---

## Актуальный статус `SESSION 03` (`PHASE 4 + PHASE 5`)

### Новые файлы
- `shaders/grass_wind.gdshader` — GPU vertex-шейдер ветра для травы под `GL Compatibility` (без ежекадрового CPU-цикла).
- `shaders/smoke_billboard.gdshader` — camera-facing биллбордный мягкий дым (`blend_mix`, `depth_draw_never`, `cull_disabled`).
- `shaders/fire_billboard.gdshader` — Y-axis биллбордный `MultiMesh`-шейдер анимации атласа `fire_sheet_3x3.png` через `INSTANCE_CUSTOM`.
- `scripts/core/GraphicsQualityManager.gd` — менеджер пресетов качества `Low / Medium / High` под Samsung Galaxy Z Fold4 (`shadows`, `shadow_dist`, `wet_roads`, `render_scale`, `headlight_enabled`, `flash_light_enabled`, `foliage_wind`, `particle_scale`).

### Изменённые файлы
- `scripts/world/WindFoliageSystem.gd` — трава переведена на `grass_wind.gdshader`, общий кэш мешей/материалов деревьев, `visibility_range_end` (`155.0` / `90.0`), метод `set_wind_strength()`.
- `scripts/combat/EffectsPool.gd` — биллбордный дым, батченный `MultiMesh` огня (вместо `Sprite3D`), `O(1)` кольцевые курсоры (`smoke`/`spark`/`debris`), контактные `blob`-тени (`MultiMesh`, `MAX_BLOBS = 64`, `update_blob_shadow`/`clear_blob_shadow`), единый переиспользуемый `OmniLight3D` вспышек (`trigger_flash`), `set_quality()`.
- `scripts/physics/VoxelBuildingSystem.gd` — трипланарная мировая проекция бетонного фасада (`panel_concrete`, `uv1_world_triplanar = true`) поверх цветов вершин.
- `scripts/world/MiassCityBuilder.gd` — батченные детали крыш (вентшахты/надстройки) через `MultiMesh` (1 дополнительный draw call).
- `scripts/world/WeatherSystem.gd` — управление влажностью дорог (`set_wet_roads_enabled`), коэффициент фар (`get_headlight_factor`), удалён неиспользуемый дубликат `_apply_weather_to_roads_and_bus()`.
- `scripts/vehicles/PlayerVehicle.gd` — экономичная передняя фара (`SpotLight3D` без теней + светящиеся линзы), `set_headlights_enabled()`, `set_headlight_factor()`.
- `scripts/physics/PhysicalProps.gd` — `visibility_range_end` (`120.0–135.0`) для мелких ламп, трупов и пятен крови.
- `scripts/ui/PauseSettingsModal.gd` — кнопка переключения пресета графики (`КАЧЕСТВО: НИЗКОЕ / СРЕДНЕЕ / ВЫСОКОЕ`), сигнал `quality_cycled`.
- `scripts/core/GameMain.gd` — подключение `GraphicsQualityManager`, сохранение `"graphics_quality"` в `SaveManager`, синхронизация фар с погодой и перезапуском техники, обновление контактных blob-теней игрока и «Тигров».
- `.godot/global_script_class_cache.cfg` — добавлен `GraphicsQualityManager` (итого `39` классов).

### Следующий шаг
- **Ожидание команды пользователя** на старт **`SESSION 04` (`Phase 6 + Phase 7`)**: модульный рефакторинг ИИ зомби (состояния, навигация, типы заражённых, волны/режиссёр орды).

---

## Актуальный статус `SESSION 02` (`PHASE 2 + PHASE 3`)

### Новые файлы (`scripts/core/`)
- `GameConfig.gd` — единый источник границ карты (`MAP_MIN_X/MAX_X/Z`), размеров ячеек `SpatialHashGrid`, бюджетов симуляции и хелперов `clamp_*`.
- `EventBus.gd` *(autoload в `project.godot`)* — глобальная шина событий (`ammo_changed`, `ammo_depleted`, `zombie_killed`, `wreck_destroyed`, `crate_destroyed`, `building_collapsed`, `weather_changed`, `settings_changed`).
- `SaveManager.gd` *(autoload в `project.godot`)* — сохранение настроек и каркаса прогрессии в `user://save_v1.json` (`schema_version = 1`, атомарная запись через `.tmp` и откат на `.bak`).
- `SpatialHashGrid.gd` — целочисленный 2D XZ spatial hash grid (`insert_aabb`, `insert_circle`, `insert_point`, `update_circle`, `remove`, `query_aabb`, `query_radius`, `query_segment`).
- `AssetRegistry.gd` — `ResourceLoader`-first кэш (приоритет `.import` / ETC2-ASTC / `.scn` при наличии редакторного импорта) + однократный парсинг GLB и статистика загрузки.

### Изменённые файлы
- `project.godot` — зарегистрированы автозагрузки `EventBus` и `SaveManager`.
- `.godot/global_script_class_cache.cfg` — добавлены `AssetRegistry`, `GameConfig`, `SpatialHashGrid` (итого `38` классов).
- `scripts/core/ExternalAssetLoader.gd` — переведён на `AssetRegistry`, добавлен `instantiate_rigged_cached()` (возврат `Texture2D`, устранение 16× парсинга GLB).
- `scripts/core/GameMain.gd` — сбор `road_meshes` из всех 3 строителей и передача в `WeatherSystem`, прямая передача `_zombies` в `_player.tick`, загрузка/сохранение настроек через `SaveManager`, лог времени старта и статистики ассетов.
- `scripts/vehicles/PlayerVehicle.gd` — исправлен баг раздутия `max_ammo` в `add_ammo()` (`ammo_cap` хранится отдельно), убран ежекадровый `get_node_or_null("ZombieSystem")`, убран мёртвый сброс `reload_timer`, границы вынесены в `GameConfig`.
- `scripts/ui/TouchControlsUI.gd` — исправлен баг сброса всех кнопок при отпускании ЛКМ (`_mouse_active_btn`).
- `scripts/ui/PauseSettingsModal.gd` — добавлен `set_sensitivity_value()` и `set_value_no_signal()`.
- `scripts/world/WeatherSystem.gd` — сохранение реальных текстур/normal-карт дорог (`road_2x2`, `road_main`, `road_yard`) вместо подмены на процедурный `asphalt_prospekt`, переключение влажности на всех дорожных мешах.
- `scripts/world/MilitaryBaseBuilder.gd`, `scripts/world/VillageBuilder.gd` — экспорт `road_meshes`.
- `scripts/world/MiassCityBuilder.gd` — убрана избыточная перезапись `st.mesh.size` после поворота на `90°`.
- `scripts/physics/WorldPhysicsManager.gd` — 4 `SpatialHashGrid` (`boxes`, `props`, `wrecks`, `crates`), обновление ячеек при сдвиге, удаление при разрушении, локальные массивы выборок против реэнтерабельных багов, границы из `GameConfig`.
- `scripts/physics/VoxelBuildingSystem.gd` — `SpatialHashGrid` зданий: `carve_crater` перебирает воксели только задетых зданий.
- `scripts/zombies/ZombieSystem.gd` — `ghoul_animation.glb` парсится **1 раз** вместо 16; `SpatialHashGrid` для `find_nearest`, `find_first_hit`, `apply_splash`, `count_in_radius`; передача флага `by_ram` в `EventBus`.

### Ограничение по ETC2/ASTC импорту
- В контейнере отсутствует бинарник `godot`, поэтому сгенерировать бинарные `.godot/imported/*.ctex` на сервере нельзя. Код `AssetRegistry` готов: при открытии проекта в Godot 4.8 Editor импортированные ETC2/ASTC текстуры и `.scn` подключатся автоматически без правок кода.

### Следующий шаг
- **Ожидание команды пользователя** на старт **`SESSION 03` (`Phase 4 + Phase 5`)**: GPU-оптимизация окружения и эффектов (шейдер травы, биллбордные дым и огонь, blob-тени), фасады зданий, свет и пресеты качества под Fold4.

---

## Актуальный статус `SESSION 01` (`PHASE 0 + PHASE 1` — архив)

### Созданные и обновлённые документы
1. `/ZOMBIE_DRIVER_REFERENCE_ANALYSIS.md` — аудит референсной папки Google Drive (`1sywOHyVmQXKHLEMRkbPYW4AVjrq84TvM`), фактическая структура `com.exor.ZombieDriver/files/` (`31` ZIP-пакет `Tegra_*.zip` + разбор `initial_config_android.cfg`), разбор систем и сравнительная таблица (7 направлений).
2. `/LAST_TANK_ARCHITECTURE_AUDIT.md` — read-only аудит всех `36` `.gd` скриптов (`7 967` строк), `project.godot`, `Main.tscn`, внешних GLB/текстур, список подтверждённых багов P0/P1/P2, `GRAPHICS_UPGRADE_PLAN`, модульный план Zombie AI (7 модулей) и план прогрессии/гаража/базы.
3. `/LAST_TANK_DEVELOPMENT_ROADMAP.md` — последовательный план `SESSION 02 – SESSION 07` строго по **2 фазы на сессию** (цель, системы, файлы, зависимости, риски, DoD, способы проверки).
4. `/BUILD_PROGRESS.md` — текущий файл (синхронизирована версия `v1.3` / `versionCode = 4` и добавлен статус `SESSION 01`).

### Подтверждённые ограничения `SESSION 01`
- Изменений в исходниках, сценах, ассетах, Gradle и `apk/` не было; сборка APK не запускалась.
- Защищённый код/модели/текстуры/аудио Zombie Driver HD не извлекались и не копировались; DRM не обходился.
- Запуск APK в рантайме недоступен в контейнере (нет `/dev/kvm`, Android Emulator, ADB-устройств, дисплея и бинарника `godot`).

---

## Предыдущее состояние проекта (история до `SESSION 01`)

### Текущий билд на диске (`v1.3`, `versionCode = 4`)
- В `app/src/main/assets/` интегрированы внешние ассеты из `1mfJTA_fPWwzscWxu1NYYZIEA12LrivaT`:
  - **6 GLB-моделей:** `ghoul_animation.glb` (`736K`), `little_shop.glb` (`1.6M`), `russian_city_fence.glb` (`84K`), `sedan1.glb` (`710K`), `sedan2.glb` (`1.5M`), `shopping_mall.glb` (`64K`).
  - **8 текстур:** `curb_real.jpg` (`4.5K`), `fire_sheet_3x3.png` (`318K`), `grass_real.jpg` (`114K`), `road_2x2.jpg` (`32K`), `road_2x2_normal.jpg` (`12K`), `road_main.jpg` (`37K`), `road_main_normal.jpg` (`23K`), `road_yard.jpg` (`46K`).
- Тома дистрибутива в `apk/`: `LastTank-v1.3-arm64.apk.001` (`15M`), `.002` (`15M`), `.003` (`15M`), `README.txt` (`3.0K`).
- Примечание: файл `apk/last-tank-debug.apk` (`32M`) — устаревшая синхронизируемая копия платформы, **не устанавливать**.
- Примечание: в предыдущей ревизии `BUILD_PROGRESS.md` оставалась старая запись про `v1.2` (`versionCode = 3`) — актуализировано до `v1.3` (`versionCode = 4`) по факту `app/build.gradle.kts` и `MainMenuUI.gd:55`.

### История более раннего цикла восстановления (`v1.2`, `PHASE 0–9`)
- `PHASE 0`: резервная копия `backups/pre_recovery_20261220.tar.gz` (`14 MB`, SHA-256 `f74035e377c887bc062a2e5638d0c6dfe9898e7eb11b05db7396f40a30e0c09b`).
- `PHASE 1`: базовый аудит 36 `.gd` скриптов, `btr80a.glb`, `.scn`, 4 шрифтов.
- `PHASE 2`: проверка импорта `btr80a.glb.import` и обновление `metadata.json`.
- `PHASE 3`: адаптивная вёрстка и safe-area для `TouchControlsUI.gd`, `MainMenuUI.gd`, `BriefingModal.gd`, `PauseSettingsModal.gd`, `GameHud.gd`.
- `PHASE 4`: статическая валидация всех 36 `.gd` файлов (`0` ошибок).
- `PHASE 5–7`: сборка `arm64-v8a` `v1.2` (`43 887 357 Б`, `apksigner` v2 OK, `ZIP CRC OK`).
- `PHASE 8–9`: зафиксировано отсутствие ADB-устройства/эмулятора в контейнере; подготовлен чек-лист ручной проверки на Samsung Galaxy Z Fold4 (Android 16).

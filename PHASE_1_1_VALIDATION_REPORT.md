# LAST TANK — PHASE 1.1: ОТЧЁТ О ВАЛИДАЦИИ И АУДИТЕ ИНТЕГРАЦИИ RTS-ФУНДАМЕНТА

**Дата:** 2026-12-23  
**Целевая платформа:** Godot `4.8.0.stable` | `GL Compatibility` (OpenGL ES 3) | Android ARM64  
**Тестовое устройство:** Samsung Galaxy Z Fold4 (`Snapdragon 8+ Gen 1`, `Adreno 730`, `12 GB RAM`, Android 16)  
**Проверенный объём:** 14 файлов Phase 1 (9 новых RTS/UI GDScript + 5 изменённых существующих), а также смежные системы миссии 2 (`village_evac`).  
**Граница этапа:** Phase 2 **не начиналась**. `UralMrapUnit` / `PassengerBayComponent` / заглушки Урал-МРАП **не создавались**. CI/CD (`.github/workflows/android-ci.yml`), модели техники и боевая логика старых миссий **не изменялись**. `commit`/`push` **не выполнялись**.

---

## 1. Все обнаруженные ошибки

Ниже перечислены только подтверждённые статическим аудитом дефекты в новых RTS/UI-файлах Phase 1.

1. **Затенение встроенного свойства `Node3D.scale` и нестрогая проверка бесконечности** (`app/src/main/assets/scripts/rts/camera/RtsCameraController.gd`):
   - Локальная переменная `scale` затеняла свойство `Node3D.scale` (источник предупреждений/ошибок в строгом режиме GDScript 4.x).
   - Проверка `yaw_override != INF` не отсеивала `-INF` и `NAN`.
   - Отсутствовал `_exit_tree()` для отписки от `vp.size_changed`.
2. **Нетипизированное копирование `Array[int]`** (`app/src/main/assets/scripts/rts/selection/SelectionManager.gd`):
   - Вызовы `selected_ids.duplicate()` и тернарные присваивания в `Array[int]` в Godot 4.x могут приводить к ошибкам типизации/конверсии (`Array` vs `Array[int]`).
3. **Нетипизированное копирование `Array[int]` при отправке команды** (`app/src/main/assets/scripts/rts/commands/CommandSystem.gd`):
   - Передача `valid_ids.duplicate()` в `command_dispatched.emit(...)` и `EventBus.emit_signal(...)` вместо явного типизированного копирования через `assign()`.
4. **Устаревшие ссылки на удалённый/пустой `Node3D` в реестре** (`app/src/main/assets/scripts/rts/units/RtsUnitRegistry.gd`):
   - При повторной регистрации юнита с `node == null` или при освобождении ранее привязанного `Node3D` в `sync_unit_transform()` старая запись могла оставаться в `_units_node`.
5. **Незащищённая десериализация/сериализация полей** (`app/src/main/assets/scripts/rts/units/RtsUnitData.gd`):
   - В `to_dict()` отсутствовала проверка `raw_tp is Vector3` при чтении `target_pos` из словаря команды.
   - В `from_dict()` поле `passenger_count` не ограничивалось значением `passenger_capacity` (при `passenger_capacity > 0`).
6. **Отсутствие отписки от глобального `EventBus` при выходе из дерева сцены** (`app/src/main/assets/scripts/rts/core/RtsCoreBootstrap.gd`):
   - Отсутствовал `_exit_tree()` для отписки от `EventBus.rts_unit_unregistered`.
7. **Отсутствие отписки и риск наложения панели выбора на узких экранах** (`app/src/main/assets/scripts/ui/rts/RtsHudShell.gd`):
   - Отсутствовал `_exit_tree()` для отписки от `vp.size_changed` и `EventBus.rts_selection_changed`.
   - При `avail_sel_w < 140.0` (очень узкий экран) форсировалась минимальная ширина панели выбора `maxf(140.0, ...)`, что могло вызывать перекрытие с `minimap_slot` / `command_slot`.

**Примечание по ложноположительному срабатыванию сканера:** локальная переменная `offset` в `RtsCameraController.gd` не является затенением свойства (`Camera3D` в Godot 4 не имеет свойства `offset`, оно есть только у `Camera2D`).

---

## 2. Какие ошибки исправлены

Все 7 подтверждённых дефектов Phase 1 исправлены минимальными точечными правками:

1. **`RtsCameraController.gd`:** локальная переменная `scale` переименована в `pan_scale`; `yaw_override != INF` заменено на `is_finite(yaw_override)` с нормализацией `wrapf`; добавлен `_exit_tree()` с `vp.size_changed.disconnect(...)`.
2. **`SelectionManager.gd`:** добавлен вспомогательный метод `_copy_ids(src: Array[int]) -> Array[int]` на базе `out.assign(src)`; все копирования в `get_selected_ids()`, `select_in_screen_rect()` и `_emit_selection()` переведены на него.
3. **`CommandSystem.gd`:** заменено `valid_ids.duplicate()` на явное `var copy: Array[int] = []; copy.assign(valid_ids)` при эмиссии сигналов.
4. **`RtsUnitRegistry.gd`:** добавлено удаление устаревших ключей из `_units_node` при перерегистрации с `node == null` и при обнаружении освобождённого `Node3D` в `sync_unit_transform()`.
5. **`RtsUnitData.gd`:** в `to_dict()` добавлена проверка `var tp := raw_tp as Vector3 if raw_tp is Vector3 else Vector3.ZERO`; в `from_dict()` добавлено ограничение `if u.passenger_capacity > 0: u.passenger_count = mini(u.passenger_count, u.passenger_capacity)`.
6. **`RtsCoreBootstrap.gd`:** добавлен `_exit_tree()` с безопасным `bus.disconnect("rts_unit_unregistered", _on_unit_unregistered)`.
7. **`RtsHudShell.gd`:** добавлен `_exit_tree()` с отпиской от `vp.size_changed` и `EventBus.rts_selection_changed`; в `apply_responsive_layout()` при `avail_sel_w < 140.0` панель `selection_slot` переносится выше нижних панелей (`stack_y`) вместо перекрытия по горизонтали.

---

## 3. Какие файлы изменены

### Изменённые в рамках PHASE 1.1 (7 файлов из 9 новых RTS/UI)
| Файл | Строк | Внесённые изменения |
|---|---:|---|
| `app/src/main/assets/scripts/rts/camera/RtsCameraController.gd` | 241 | `pan_scale`, `is_finite(yaw_override)` + `wrapf`, `_exit_tree()` |
| `app/src/main/assets/scripts/rts/selection/SelectionManager.gd` | 98 | `_copy_ids()` через `out.assign(src)` |
| `app/src/main/assets/scripts/rts/commands/CommandSystem.gd` | 95 | Типизированная копия `copy.assign(valid_ids)` |
| `app/src/main/assets/scripts/rts/units/RtsUnitRegistry.gd` | 163 | Очистка устаревших записей в `_units_node` |
| `app/src/main/assets/scripts/rts/units/RtsUnitData.gd` | 142 | Guard `raw_tp is Vector3`, clamp `passenger_count` |
| `app/src/main/assets/scripts/rts/core/RtsCoreBootstrap.gd` | 85 | `_exit_tree()` отписка от `rts_unit_unregistered` |
| `app/src/main/assets/scripts/ui/rts/RtsHudShell.gd` | 114 | `_exit_tree()` отписка + stack-раскладка при `avail_sel_w < 140.0` |

*(Без изменений из 9 новых остались `RtsTypes.gd` — 46 строк и `RtsResponsiveLayout.gd` — 57 строк.)*

### Проверенные без правок в PHASE 1.1 (5 ранее изменённых в Phase 1 файлов)
- `app/src/main/assets/scripts/core/EventBus.gd` (21 строка; 16 сигналов: 10 старых + 6 RTS)
- `app/src/main/assets/scripts/core/GameMain.gd` (801 строка; `_rts_core = RtsCoreBootstrap.new()` создаётся **один раз** в `_ready()`, 4 метки `[DIAG][M2]`)
- `app/src/main/assets/scripts/core/MissionController.gd` (218 строк; `[DIAG][M2]` логи этапов миссии 2)
- `app/src/main/assets/scripts/zombies/ZombieSystem.gd` (362 строки; `[DIAG][M2]` лог `spawn_village_wave()` и однократный лог `tier0`)
- `app/src/main/assets/scripts/units/CivilianRescueGroup.gd` (145 строк; guard `push_error("[DIAG][M2] ...")` для `truck_node` в `call_ural_evac()`)

---

## 4. Результаты реальной проверки Godot 4.8

- **Бинарник Godot 4.8 / эмулятор / ADB:** **НЕДОСТУПНЫ** в текущей среде (`which godot godot4` → отсутствует, `tools/godot/` пуст, `.git` отсутствует в `/app/applet`).
- **Реальный запуск парсера Godot 4.8 (`--headless --check-only` / импорт проекта):** **НЕ ВЫПОЛНЯЛСЯ** (из-за отсутствия движка в контейнере).
- **Выполненная повторная статическая проверка (Python-аудит после всех 7 правок):**
  - Всего GDScript-файлов в `app/src/main/assets/scripts`: **72**
  - Уникальных `class_name`: **68** (дубликатов: **0**)
  - Отсутствующих `preload(...)`: **0**
  - Циклических зависимостей `preload(...)`: **0**
  - Сигналов в `EventBus.gd`: **16** (ошибок арности/имени в 14 файлах: **0**)
  - Пробельных отступов в 9 новых RTS/UI-файлах: **0** (100% табуляция)
  - Несбалансированных скобок `()[]{}`, затенений `var scale`, вызовов `selected_ids.duplicate()` / `valid_ids.duplicate()`: **0**
  - Кодовых ссылок на `Abrams` / `UralMrap` / `PassengerBay` в `scripts/rts/` и `scripts/ui/rts/`: **0** (встречается только пояснительный комментарий в `RtsTypes.gd:5`)
  - `RtsCoreBootstrap.new()` в `GameMain.gd`: ровно **1** экземпляр
  - `UiThemeHelper.get_theme()` (используется в `RtsHudShell.gd:19`): подтверждено в `app/src/main/assets/scripts/core/UiThemeHelper.gd:24`
  - Все 7 правок повторно подтверждены непосредственно на диске.

---

## 5. Непроверенные функции

Из-за отсутствия Godot 4.8, ADB и физического Samsung Galaxy Z Fold4 **не проверялись в рантайме**:

1. Компиляция и строгий парсинг GDScript 4.8 (включая кэш `global_script_class_cache.cfg` для `UiThemeHelper` и всех 68 `class_name`).
2. Работа `RtsCameraController`, `SelectionManager`, `CommandSystem` и `RtsHudShell` на живой сцене.
3. Поведение `RtsResponsiveLayout` и `RtsHudShell` при реальном складывании/раскладывании Fold4 (переход `COMPACT` ↔ `EXPANDED`, безопасные отступы, вырезы экрана).
4. Интеграция и производительность `GL Compatibility` (Adreno 730) при включении новых RTS-компонентов (сейчас они не переведены в активный цикл геймплея).
5. Воспроизведение и локализация вылета второй миссии (`village_evac`) на устройстве.
6. Проверка CI Run #3 (исправление чёрного экрана из Run #2 через headless-импорт, лежащее локально в `.github/workflows/android-ci.yml`).

---

## 6. Состояние совместимости старых миссий

- **Старые системы не затронуты:** `IsometricCamera`, `TouchControlsUI`, `PlayerVehicle`, `VehicleData`, `UpgradeData`, `ZombieSystem`, `CivilianRescueGroup`, `MissionController` и все 5 существующих миссий сохраняют прежнее поведение.
- **Подключение `RtsCoreBootstrap` в `GameMain.gd`:** создаётся один раз в `_ready()`, не пересоздаётся при `_start_preview_mode()` / `_begin_game()`, не перехватывает камеру, ввод и игровой цикл; при удалении узла корректно отписывается от `EventBus`.
- **Legacy `M1A2 Abrams` (без изменений по правилам Phase 1.1):** по-прежнему присутствует ровно в **9 старых кодовых файлах** (`GameMain.gd`, `ProgressionManager.gd`, `SaveManager.gd`, `UpgradeData.gd`, `VehicleData.gd`, `ProceduralTextures.gd`, `AbramsBuilder.gd`, `PlayerVehicle.gd`, `MilitaryBaseBuilder.gd`). В новом RTS-слое ссылок в коде нет (только комментарий-ограничение в `RtsTypes.gd:5`).

---

## 7. Оставшиеся риски

1. **Вылет второй миссии (`village_evac`) НЕ подтверждён и НЕ исправлен:**
   - Статический аудит `EffectsPool.gd`, `AssetRegistry.gd`, `ExternalAssetLoader.gd`, `ZombiePerception.gd`, `ZombieStateMachine.gd`, `ZombieCombat.gd`, `ZombieDamage.gd`, `ZombieCrowdManager.gd`, `ZombieAnimation.gd`, `ZombieSystem.gd`, `WorldPhysicsManager.gd`, `CivilianRescueGroup.gd`, `SaveManager.gd`, `ProgressionManager.gd`, `MissionController.gd` и `GameMain.gd` **не выявил гарантированного бага переполнения/индексации в GDScript**.
   - Рабочие (неподтверждённые) гипотезы для проверки на Fold4:
     1. Одновременная активация до 24–32 скелетных `ghoul_animation.glb` (клонированных через `proto.duplicate(...)` в `ExternalAssetLoader.gd:67`) при спавне в `(-318, 0, 0)` прямо внутри скопления деревенских зомби.
     2. Гонки/тайминги асинхронной пересборки через `await get_tree().process_frame` в `GameMain._begin_game()`.
     3. Поведение `SaveManager.save_data()` (`DirAccess.rename`) на Android `user://` при переходе миссия 1 → миссия 2.
     4. Рекурсивная цепочка взрывов `exploder` (`damage_zombie` → `_trigger_exploder_blast` → `apply_splash`).
   - Боевой код не менялся. Для подтверждения требуется лог с Fold4, например:
     ```bash
     adb logcat -v time | grep -E "DIAG\]\[M2|godot|Godot|DEBUG|FATAL|AndroidRuntime|Adreno"
     ```
2. **Отсутствует оригинальная модель `Ural_MRAP_Last_Tank_v2.glb`:** в этой сессии нет подключённого коннектора Google Drive (доступен только `set_up_oauth` для OAuth внутри Android-приложения), а локальные файлы в `Assets_Original/drive/` (`Техника__63bf527a2a834d99b0a1f29994be2f9d.glb`, `Техника__gaz_tigr_free.glb`) подменять запрещено. Интеграция Урал-МРАП заблокирована до предоставления оригинального GLB.
3. **Непроверенный CI Run #3 (чёрный экран Run #2 на Fold4):** правка headless-импорта в `.github/workflows/android-ci.yml` остаётся неподтверждённой на устройстве; CI/CD в Phase 1.1 не изменялся.
4. **Отсутствие компиляции Godot 4.8 в контейнере:** до первого прогона `godot --headless --import` / `--check-only` в CI или локально остаётся минимальный риск синтаксических или строгих типизационных предупреждений движка 4.8.
5. **9 legacy-файлов с `Abrams`:** подлежат аккуратному удалению/очистке только на отдельном согласованном этапе с проверкой зависимостей.
6. **Ожидание согласования:** работа остановлена по завершении отчёта Phase 1.1. Переход к **Phase 2** требует отдельного подтверждения пользователя.

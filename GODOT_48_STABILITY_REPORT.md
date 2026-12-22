# GODOT 4.8 STABILITY REPORT — DEAD DRIFT / LAST TANK

**Движок проверки:** `Godot Engine v4.8.stable.official.6b1d9928d` (`tools/godot/Godot_v4.8-stable_linux.x86_64`)  
**Рендерер проекта:** `gl_compatibility` (`opengl3`), `textures/vram_compression/import_etc2_astc=true`  
**Режим проверки:** Headless CLI (Debian 12 `x86_64`, без X11/Wayland/GPU)  
**Статус APK и оригинальных ресурсов:** `app-debug.apk` (`289M`, не пересобирался), `app/src/main/assets/models/`, `app/src/main/assets/textures/`, `Assets_Original/` и `Assets_Optimized/` **не изменялись и не удалялись**.

---

## 1. Краткий итог

| Проверка | Результат | Ошибки компиляции / импорта | Предупреждения |
|---|---|---|---|
| Исправление `ZombieNavigation.gd` (PHASE 1) | ✅ PASS | **0** (было 6 каскадных ошибок) | **0** |
| Полная компиляция `.gd` скриптов (`64` шт.) | ✅ PASS | **0** (`fail=0`) | **0** |
| Шейдеры (`3` шт.) | ✅ PASS | **0** (`fail=0`) | **0** |
| Autoloads (`3` шт.) и сигналы `EventBus` (`10` шт.) | ✅ PASS | **0** (`fail=0`, `26` call sites проверены) | **0** |
| Статические ссылки `res://` (`49` шт.) | ✅ PASS | **0** отсутствующих | 1 динамический шаблон (`AudioManager.gd`) |
| Runtime smoke test (`tests/RunSmokeTests.gd`) | ✅ PASS | **0** ошибок выполнения | 1 UI-anchor notice (`GameHud.gd:265`) + exit teardown leaks |
| Импорт **исходного** проекта (`app/src/main/assets/`) | ✅ PASS | **0** скрипт-ошибок | 13 (`little_shop.glb` SpecGloss) + exit leaks |
| Повторный импорт **18 GLB + 72 LOD + 9 текстур** (с `Assets_Optimized_UVFixed/`) | ✅ PASS | **0** | **0** |
| Контрольный импорт **неисправленных** `traffic_light.glb` и `zombie.glb` | ℹ️ Воспроизведено | **0** | **4** (ожидаемые UV-предупреждения) |
| Загрузка `ASSET_QA_SCENE.tscn` и `AssetQAController.gd` | ✅ PASS | **0** | **0** при пустом `override` (и 4×2 UV при загрузке unfixed пар) |

---

## 2. PHASE 1 — Исправленные ошибки компиляции GDScript

### Проблема (до исправления)
В `res://scripts/zombies/ZombieNavigation.gd` (строки 81, 82, 85) Godot 4.8 выдавал ошибки вывода типов:
- `Cannot infer the type of "nx" variable because the value doesn't have a set type.`
- `Cannot infer the type of "nz" variable because the value doesn't have a set type.`
- `Cannot infer the type of "nidx" variable because the value doesn't have a set type.`

Это вызывало каскадные ошибки загрузки `ZombieSystem.gd` и `GameMain.gd` (всего 6 ошибок при импорте).

### Причина
На строках 72–73 массивы смещений были объявлены как нетипизированные `Array`:
```gdscript
var dx4 := [-1, 1, 0, 0]
var dz4 := [0, 0, -1, 1]
```

### Выполненное исправление
Файл: `app/src/main/assets/scripts/zombies/ZombieNavigation.gd` (строки 72–85):
```gdscript
var dx4: Array[int] = [-1, 1, 0, 0]
var dz4: Array[int] = [0, 0, -1, 1]
...
for k in 4:
	var nx: int = cx + dx4[k]
	var nz: int = cz + dz4[k]
	if nx < 0 or nx >= GRID_SIZE or nz < 0 or nz >= GRID_SIZE:
		continue
	var nidx: int = nz * GRID_SIZE + nx
```
- Алгоритм BFS и навигационная логика **не изменены**.
- Настройки проекта, предупреждения и уровни ошибок **не изменялись и не подавлялись**.

---

## 3. PHASE 2 — Результаты полной компиляции проекта

Проверка выполнялась на изолированной копии `app/src/main/assets/` в `/tmp/godot_proj_verify/` через реальный `Godot_v4.8-stable_linux.x86_64 --headless`.

### 3.1. Скрипты (`.gd`)
Проверены все **64** файла (62 игровых/системных/UI скрипта + `scripts/qa/AssetQAController.gd` + `tests/RunSmokeTests.gd`):
- Результат: **`total=64 fail=0`**
- Ключевые файлы отдельно подтверждены:
  - `res://scripts/zombies/ZombieNavigation.gd` → **OK**
  - `res://scripts/zombies/ZombieSystem.gd` → **OK**
  - `res://scripts/core/GameMain.gd` → **OK**
  - `res://scripts/qa/AssetQAController.gd` → **OK**

### 3.2. Шейдеры (`.gdshader`)
Все **3** шейдера загружены и проверены (`total=3 fail=0`):
- `res://shaders/fire_billboard.gdshader` (`len=1430`, `spatial`, `unshaded, blend_mix, depth_draw_never, cull_disabled`)
- `res://shaders/grass_wind.gdshader` (`len=967`, `spatial`, `cull_disabled, diffuse_burley, specular_disabled`)
- `res://shaders/smoke_billboard.gdshader` (`len=753`, `spatial`, `unshaded, blend_mix, depth_draw_never, cull_disabled`)

> Примечание: в headless dummy-рендерере выполняется проверка загрузки/парсинга кода шейдера, но реальная компиляция GLSL ES 3.0 на GPU невозможна без драйвера/экрана.

### 3.3. Autoloads и сигналы `EventBus`
Все **3** autoload-скрипта загружены и инстанцированы (`fail=0`):
- `EventBus` (`res://scripts/core/EventBus.gd`) — объявлено **10** пользовательских сигналов (`23` включая базовые сигналы `Node`):
  - `ammo_changed`, `ammo_depleted`, `building_collapsed`, `crate_destroyed`, `mission_stage_changed`, `player_damaged`, `settings_changed`, `weather_changed`, `wreck_destroyed`, `zombie_killed`
- `SaveManager` (`res://scripts/core/SaveManager.gd`) → **OK**
- `ProgressionManager` (`res://scripts/core/ProgressionManager.gd`) → **OK**

Статический аудит всех **26** точек вызова/подписки на `bus` / `event_bus` в `scripts/` подтвердил, что **неизвестных или сломанных сигналов нет**. (4 строковых совпадения в regex являлись ключами словаря `"cx"`, `"cz"`, `"burning"` и типом урона `"ram"`, а не именами сигналов.)

### 3.4. Зависимости `res://` и сцены
- Статические `res://` ссылки: проверено **49**, отсутствующих — **0**.
- Динамический шаблон (1 шт.): `res://audio/%s%s` в `scripts/audio/AudioManager.gd` (папка `app/src/main/assets/audio/` в проекте отсутствует — штатное поведение fallback).
- Сцены (`.tscn`):
  - `res://scenes/Main.tscn` → **OK**
  - `res://scenes/ASSET_QA_SCENE.tscn` → **OK**

### 3.5. Runtime Smoke Test (`res://tests/RunSmokeTests.gd`)
Выполнен реальный запуск `Main.tscn` в Godot 4.8 headless (`EXIT_CODE=0`):
- `BTR-80A GLB OK: hull_surfaces=6 turret_surfaces=4 wheels=8 steer=4`
- `LAST_TANK startup: 2089 ms | assets={ "tex_imported_hits": 7, "tex_runtime_decodes": 0, "glb_imported_hits": 6, "glb_parses": 0, "glb_instances": 90 }`
- `Registered zombies: 867`
- `City horde spawned: 180 | total active: 1047`
- **`[SMOKE] ALL CHECKS PASSED SUCCESSFULLY!`**

---

## 4. PHASE 3 — Анализ и исправление 4 UV-предупреждений импорта

### 4.1. Источник предупреждений
Аудит **всех 18** `Assets_Optimized/*.glb` и **всех 72** `Assets_LOD/*/*.glb` выявил ненулевые индексы `texCoord` ровно у **2 моделей** (и их 8 LOD-файлов):

| Модель | Материал | `baseColor` UV | `metallicRoughness` UV | `normal` UV | Затронутые файлы |
|---|---|---|---|---|---|
| `traffic_light.glb` | `big_things` | `0` | `1` | `2` | `Assets_Optimized/traffic_light.glb` + `LOD0..LOD3` |
| `zombie.glb` | `deadman` | `0` | `1` | `2` | `Assets_Optimized/zombie.glb` + `LOD0..LOD3` |

Во всех остальных 16 оптимизированных GLB и 64 LOD-файлах все текстурные слоты уже используют `TEXCOORD_0`.

### 4.2. Форензик-проверка реальных UV-координат
Выполнено по-вершинное сравнение `TEXCOORD_0`, `TEXCOORD_1` и `TEXCOORD_2` на всех примитивах (включая все LOD0–LOD3):
- `traffic_light.glb` + `LOD0..LOD3` (`mat=big_things`, `prims=1`): **`maxDiff1 = 0.000000`**, **`maxDiff2 = 0.000000`**
- `zombie.glb` + `LOD0..LOD3` (`mat=deadman`, `prims=5`): **`maxDiff1 = 0.000000`**, **`maxDiff2 = 0.000000`**

**Вывод:** дополнительные UV-каналы являются побайтово идентичными копиями `TEXCOORD_0`. Использование канала `0` для `metallicRoughness` и `normal` на **100% без потерь**.

### 4.3. Изолированные исправленные копии (`Assets_Optimized_UVFixed/`)
Исходные папки `Assets_Original/`, `Assets_Optimized/` и `Assets_LOD/` **не изменялись**. В отдельную папку записаны 10 исправленных копий (изменилось только свойство `texCoord` с `1`/`2` на `0` — уменьшение JSON на 24–28 байт на файл; вершины, UV-массивы, скелеты, анимации и текстуры не затронуты):
- `Assets_Optimized_UVFixed/traffic_light.glb` (`2,222,044 → 2,222,016 B`)
- `Assets_Optimized_UVFixed/zombie.glb` (`2,573,624 → 2,573,600 B`)
- `Assets_Optimized_UVFixed/lods/traffic_light/traffic_light_LOD{0..3}.glb` (`-24..-28 B`)
- `Assets_Optimized_UVFixed/lods/zombie/zombie_LOD{0..3}.glb` (`-24..-28 B`)

### 4.4. Результаты полного повторного импорта в Godot 4.8
Изолированный проект `/tmp/godot_full_asset_import/` (`gl_compatibility`, `import_etc2_astc=true`):
- Загружено: **18** оптимизированных GLB (с подстановкой `Assets_Optimized_UVFixed/` для `traffic_light.glb` и `zombie.glb`) + **72** LOD GLB (с подстановкой `Assets_Optimized_UVFixed/lods/` для `traffic_light` и `zombie`) + **9** POT-текстур (`Assets_Textures/`).
- Создано файлов: **`904` `.import`**, **`1808` кэш-файлов в `.godot/imported/`**.
- **Ошибки (`ERROR:` / `SCRIPT ERROR:`): `0`**
- **Предупреждения (`WARNING:`): `0`**
- Повторная проверка инстанцирования всех ресурсов через GDScript:
  - `glb=18 (fail=0)`, `mesh_nodes=348`, `skeletons=12`, `animations=8`
  - `unique_mats=167`, `doubleSided=34` (`CULL_DISABLED` сохранён на 100%), `null_mats=0`
  - `lod_ok=72 (fail=0)`
  - `tex_ok=9 (fail=0)`: `curb_real.jpg` (256²), `fire_sheet_3x3.png` (512²), `fire_sheet_3x3_1024.png` (1024²), `grass_real.jpg` (512²), `road_2x2.jpg` (512²), `road_2x2_normal.png` (512²), `road_main.jpg` (512²), `road_main_normal.png` (512²), `road_yard.jpg` (512²).

Для сравнения, контрольный импорт **неисправленных** `Assets_Optimized/traffic_light.glb` и `Assets_Optimized/zombie.glb` в `/tmp/godot_uv_control/` воспроизвёл ровно **4** предупреждения `glTF: File uses different UV maps for metallic/roughness (and normal) and base color textures...`.

---

## 5. PHASE 4 — Проверка `ASSET_QA_SCENE.tscn` и `AssetQAController.gd`

- Все **36/36** конкретных путей (`18 orig` + `18 opt`) в `AssetQAController.gd` существуют на диске.
- Все **72/72** LOD-путей (`Assets_LOD/%s/%s_LOD%d.glb`) существуют на диске (`missing=0`).
- Запуск `res://scenes/ASSET_QA_SCENE.tscn --quit-after 3` в headless-режиме: **`EXIT_CODE=0`**, **0 ошибок**, **0 предупреждений**.
- Тест переключения пар в `AssetQAController.gd` с `workspace_root_override="/app/applet"` (`btr80a` idx=0, `zombie` idx=6, `traffic_light` idx=16): **`EXIT_CODE=0`**, **0 ошибок** (для `btr80a` — 0 предупреждений; для `zombie` и `traffic_light` — ожидаемые UV-предупреждения на `Assets_Original/` и неисправленных `Assets_Optimized/`, т.к. `AssetQAController.gd` намеренно не переключался на `Assets_Optimized_UVFixed/`).

---

## 6. Оставшиеся предупреждения и заметки

1. **Исходный `app/src/main/assets/models/external/little_shop.glb` (13 предупреждений при `--import`):**
   - `WARNING: Material uses a specular and glossiness workflow. Textures will be converted to roughness and metallic workflow, which may not be 100% accurate.`
   - Это старое предупреждение **оригинальной** модели (не тронута по условиям задачи). В `Assets_Optimized/little_shop.glb` оно **полностью устранено** (`0` предупреждений).
2. **`Assets_Optimized/{traffic_light,zombie}.glb` (4 предупреждения, если использовать НЕисправленную папку):**
   - При интеграции в игру следует брать копии из **`Assets_Optimized_UVFixed/`** (включая `Assets_Optimized_UVFixed/lods/`), дающие **0** предупреждений.
3. **`res://scripts/ui/GameHud.gd:265` (1 runtime warning при запуске `Main.tscn`):**
   - `Nodes with non-equal opposite anchors will have their size overridden after _ready()` в `_sync_layout`. На компиляцию и игровой процесс не влияет; рекомендуется поправить на `set_deferred()` или скорректировать якоря при следующем UI-патче.
4. **Headless teardown leaks при выходе (`Pages in use exist at exit`, `Leaked instance dependency`, `RID allocations leaked`):**
   - Проявляются только в dummy-рендерере Godot 4.8 headless при `--import` и `RunSmokeTests.gd` `quit(0)`. Не являются ошибками компиляции GDScript.

---

## 7. Что изменено / создано

- **Изменён (минимальная правка типизации):**
  - `app/src/main/assets/scripts/zombies/ZombieNavigation.gd` (строки 72–85)
- **Созданы (изолированные исправленные копии, вне `app/`):**
  - `Assets_Optimized_UVFixed/traffic_light.glb`
  - `Assets_Optimized_UVFixed/zombie.glb`
  - `Assets_Optimized_UVFixed/lods/traffic_light/traffic_light_LOD{0..3}.glb`
  - `Assets_Optimized_UVFixed/lods/zombie/zombie_LOD{0..3}.glb`
- **Создан отчёт:**
  - `GODOT_48_STABILITY_REPORT.md`

---

## 8. Ограничения headless-проверки и что нужно проверить визуально на ПК / устройстве

В контейнере **нет X11/Wayland/GPU/ADB**, поэтому **визуальный рендеринг не выполнялся**. Перед заменой оригинальных ассетов и сборкой нового APK на ПК с Godot 4.8 Editor (GUI) и/или на **Samsung Galaxy Z Fold4** необходимо вручную проверить:

1. Открыть `res://scenes/ASSET_QA_SCENE.tscn` в Godot 4.8 Editor (с `GL Compatibility`), пролистать все 18 пар (`Tab`/`P`), уровни `LOD0–LOD3` (`L`), режим наложения (`Space`) и `Cull Mode` (`C`).
2. Визуально сравнить **БТР-80А** (антенны, башня, колёса), **зомби** (`zombie`, `ghoul_animation`, `polyart_zombies_pack` — деформации скелета и анимации), **`traffic_light`** и **`little_shop`** (после конвертации SpecGloss → MetallicRoughness).
3. Проверить корректность двусторонних материалов (`doubleSided=34`: заборы, провода, листва, стёкла, крыши, дороги) и отсутствие z-fighting/артефактов альфа-теста.
4. Проверить компиляцию всех 3 шейдеров (`fire_billboard`, `grass_wind`, `smoke_billboard`) на реальном GPU (OpenGL ES 3.0 / Adreno).
5. Проверить отображение `GameHud.gd` (якоря на разных соотношениях сторон Galaxy Z Fold4: сложенный / раскрытый экран).

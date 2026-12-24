# LAST TANK: ZOMBIE APOCALYPSE — PHASE 1.4.1.4
## Исправление лимита циклов блокировки и ограничение границ карты для КамАЗа

**Основание:**
- `Reports/PHASE_1_4_1_1_INDEPENDENT_REVIEW.md`
- `Reports/PHASE_1_4_1_2_EDGE_CASE_FIX_REPORT.md`
- `Reports/PHASE_1_4_1_3_FINAL_REVIEW.md`

**Изменённый файл:**
- `app/src/main/assets/scripts/units/FactoryRescueGroup.gd` (`508` строк, `ends_nl=True`)

**Не затрагивались:** `MissionController.gd` (изменения не потребовались — обработка `blocked` / `failed` / `done` и защита `saved_vips <= 0` уже корректны), `MiassCityBuilder.gd`, `GameMain.gd`, остальные миссии, AI, LOD, здания, освещение, UI, ресурсы, `project.godot` и CI/CD. Commit, push, сборка и `PHASE 1.4.2` не выполнялись.

---

## 1. Точная причина блокирующего дефекта

В `FactoryRescueGroup.gd:330` условие возобновления движения имело вид:
```gdscript
if can_move or _blocked_cycles <= MAX_BLOCKED_CYCLES:
```
Так как `can_move` вычислялось через `_find_clear_yaw()` (допускающее разворот до `±120°` на `SHORT_LOOKAHEAD_DIST = 3.0 м` без проверки продвижения к цели) и связывалось оператором **`or`**, лимит `MAX_BLOCKED_CYCLES = 2` **полностью обходился** всегда, когда рядом оставалось `>= 3.0 м` свободного места. В результате:
- в просторной ловушке (`25×20 м`, `27×24 м`) и при активном перекрытии проспекта игроком цикл `blocked ↔ convoy_arriving / departing` был **бесконечным**;
- ветка `state = "failed"` достигалась только в тесной ловушке (`can_move == false`);
- из-за отсутствия ограничения координат в `FactoryRescueGroup.gd` и `WorldPhysicsManager.resolve_obb()` КамАЗ при активном уводе игроком мог уехать далеко за пределы карты Миасса (до `x = 2150.4 м` в модели `PHASE 1.4.1.3`).

---

## 2. Реальные границы карты (без произвольных чисел)

Проверка всего проекта (`grep` по `app/src/main/assets/scripts/`) подтвердила единый источник правды — **`app/src/main/assets/scripts/core/GameConfig.gd:4-8`**:
```gdscript
const MAP_MIN_X: float = -544.0
const MAP_MAX_X: float = 144.0
const MAP_MIN_Z: float = -144.0
const MAP_MAX_Z: float = 144.0
```
Эти же константы уже используют `PlayerVehicle.gd:332` (`GameConfig.clamp_player_pos`) и `RtsCameraController.gd:22-25`. В `MiassCityBuilder.gd` городская застройка и завод «УРАЛ» расположены в пределах `x ∈ [-142, +142]` (дороги до `±148`), `z ∈ [-145, +134]`; `SPAWN_POS`/`EXIT_POS` = `(-135, 0, 0)`, `pickup_pos` = `(58, 0, -40)`.

Чтобы не вводить произвольные границы, `FactoryRescueGroup.gd` переиспользует `GameConfig` с учётом полуширины грузовика `KAMAZ_HALF_W = 1.35 м` (для позиции) и `radius` (для лучей обхода):
- `x ∈ [Cfg.MAP_MIN_X + KAMAZ_HALF_W, Cfg.MAP_MAX_X - KAMAZ_HALF_W]` (`[-542.65, 142.65]`)
- `z ∈ [Cfg.MAP_MIN_Z + KAMAZ_HALF_W, Cfg.MAP_MAX_Z - KAMAZ_HALF_W]` (`[-142.65, 142.65]`)

---

## 3. Внесённые изменения (`FactoryRescueGroup.gd`)

1. **Подключён `GameConfig`** (`const Cfg := preload("res://scripts/core/GameConfig.gd")`, строка `6`).
2. **Жёсткий лимит циклов в `_tick_blocked()` (`:330-346`):**
   - Первым проверяется `if _blocked_cycles >= MAX_BLOCKED_CYCLES:` → логируется `push_error("[DIAG][M3] ...")`, сбрасываются `_blocked_prev_state` и `is_route_blocked`, выставляется `state = "failed"` и выполняется `return`. **`can_move` больше не может обойти лимит.**
   - При `_blocked_cycles < MAX_BLOCKED_CYCLES` и `can_move == true` — увеличивается `_blocked_cycles` и выполняется возобновление движения (`convoy_arriving` или `departing`) с нормальным объездом препятствий.
   - При `_blocked_cycles < MAX_BLOCKED_CYCLES` и `can_move == false` — увеличивается `_blocked_cycles` и ждётся ещё один `BLOCKED_COOLDOWN_SEC` (`2.5 с`) без холостого возобновления прямо в стену.
3. **Ограничение координат в `_drive_kamaz_step()` (`:403-404`):** `next_p.x` и `next_p.z` ограничиваются `Cfg.MAP_MIN_X/MAX_X` и `Cfg.MAP_MIN_Z/MAX_Z` с отступом `KAMAZ_HALF_W` сразу после `resolve_obb()`.
4. **Учёт границ карты в `_is_path_clear()` (`:435-436`):** пробы за пределами границ `GameConfig` (с отступом `radius`) возвращают `false`, чтобы алгоритм обхода не пытался рулить наружу карты.

Логика посадки, частичной эвакуации (`1–3` VIP), 1 повтора при `0/4`, запрета ложной победы с `0` VIP и обхода препятствий не изменялась.

---

## 4. Результаты проверок

### Статическая проверка (Python)
- `FactoryRescueGroup.gd`: `508` строк, `ends_nl=True`, `parens=0`, `brackets=0`, `braces=0`, `space_indent=[]`, устаревших конструкций Godot 3 нет.

### Численное моделирование (60 Гц, геометрия Миасса, `resolve_obb` и границы `GameConfig`)

| № | Сценарий | Результат | `boarded` | Видимые несевшие VIP | `max_cyc` | Время | Диапазон `X` | В границах | Ключевые события |
|---|---|---|---|---|---|---|---|---|---|
| 1 | Свободный маршрут (`1_free_route`) | **`done`** | `4/4` | `0` | `0` | `35.8 с` | `[-135.0, 68.2]` | `True` | `boarding@17.52 → dep(4/4)@19.1 → done@35.80` |
| 2 | Игрок полностью перекрывает маршрут (`2_player_full_block_front`) | **`failed`** | `4/4` | `0` | `2` | `91.6 с` | `[57.2, 142.7]` | `True` | `blk(0) → res(1) → blk(1) → res(2) → blk(2) → FAIL(cyc=2,cm=True)@91.6` |
| 3a | Игрок временно перекрывает и освобождает (`3a_player_temp_block_then_clear`) | **`done`** | `4/4` | `0` | `1` | `50.6 с` | `[-125.2, 142.7]` | `True` | `blk(0) → res(1)@30.5 → done@50.60` |
| 3b | Игрок периодически перекрывает 3 раза (`3b_player_repeat_block_3x`) | **`failed`** | `4/4` | `0` | `2` | `91.6 с` | `[57.2, 142.7]` | `True` | `blk(0) → res(1) → blk(1) → res(2) → blk(2) → FAIL(cyc=2,cm=True)@91.6` |
| 4a | Просторная ловушка `25×20 м`, подъезд (`4a_roomy_trap_arrive_25x20`) | **`failed`** | `0/4` | `4` | `2` | `100.7 с` | `[-136.8, -123.8]` | `True` | `blk(0) → res(1) → blk(1) → res(2) → blk(2) → FAIL(cyc=2,cm=True)@100.7` |
| 4b | Просторная ловушка `27×24 м`, отход (`4b_roomy_trap_depart_27x24`) | **`failed`** | `4/4` | `0` | `2` | `91.6 с` | `[48.7, 58.7]` | `True` | `blk(0) → res(1) → blk(1) → res(2) → blk(2) → FAIL(cyc=2,cm=True)@91.6` |
| 5 | Полностью заблокированный КамАЗ (`5_tight_trap_fully_blocked`) | **`failed`** | `0/4` | `4` | `2` | `20.7 с` | `[-137.0, -132.7]` | `True` | `blk(0) → wait(1) → wait(2) → FAIL(cyc=2,cm=False)@20.7` |
| 6 | Блокировка возле восточной границы карты (`6_block_near_east_border`) | **`failed`** | `4/4` | `0` | `2` | `91.6 с` | `[137.0, 142.7]` | `True` | `blk(0) → res(1) → blk(1) → res(2) → blk(2) → FAIL(cyc=2,cm=True)@91.6` |
| 7a | Частичная эвакуация `2/4` VIP (`7a_partial_2_of_4`) | **`done`** | `2/4` | `2` | `0` | `42.7 с` | `[-135.0, 68.2]` | `True` | `boarding@17.52 → dep(2/4)@26.0 → done@42.70` |
| 7b | Частичная эвакуация `1/4` VIP (`7b_partial_1_of_4`) | **`done`** | `1/4` | `3` | `0` | `42.7 с` | `[-135.0, 68.2]` | `True` | `boarding@17.52 → dep(1/4)@26.0 → done@42.70` |
| 8 | Нулевая эвакуация `0/4` VIP (`8_zero_0_of_4_timeout`) | **`failed`** | `0/4` | `4` | `0` | `34.5 с` | `[-135.0, 57.0]` | `True` | `boarding@17.52 → bretry@26.0 → bfail@34.5` |
| 9 | Полная эвакуация `4/4` VIP (`9_full_4_of_4`) | **`done`** | `4/4` | `0` | `0` | `35.8 с` | `[-135.0, 68.2]` | `True` | `boarding@17.52 → dep(4/4)@19.1 → done@35.80` |

*(Примечание: `142.7` в таблице — округление `142.65 = 144.0 - 1.35`, строго внутри `GameConfig.MAP_MAX_X = 144.0`.)*

---

## 5. Оставшиеся ограничения и технический долг

1. **Среда проверки:** в контейнере отсутствуют `.git`, Godot `4.8.0.stable`, ADB и Samsung Galaxy Z Fold4. Статический разбор и численная модель Python **не заменяют** реальную компиляцию, запуск в Godot 4.8 и живой тест на устройстве.
2. **Западная граница `GameConfig.MAP_MIN_X = -544.0`:** общая карта включает военную базу (`-544`), шоссе и Миасс (`[-148, +148]`). На `departing` КамАЗ завершает миссию при `x <= -125.0`, поэтому уход к `-544` возможен только если игрок намеренно гонит грузовик на запад на этапе `convoy_arriving`. Отдельный под-прямоугольник только для Миасса не вводился, чтобы строго следовать `GameConfig`.
3. **Ранее отложенный технический долг (не затрагивался):** отсутствие автоматического экрана поражения / сигнала `mission_failed` при `state == "failed"`, сброс `_stuck_retries` только на waypoint, лишние вызовы `resolve_circle()` в `_tick_blocked()`, приведение `(player as Node3D)` без `is Node3D`, декоративные столбы на `z = ±7.6`.

---

*`PHASE 1.4.1.4` завершена. Остановка — commit, push, сборка и `PHASE 1.4.2` не выполнялись.*

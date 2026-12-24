# LAST TANK: ZOMBIE APOCALYPSE — PHASE 1.4.1.2
## Устранение 2 блокирующих граничных дефектов КамАЗа

**Основание:**
- `Reports/PHASE_1_4_1_KAMAZ_FIX_REPORT.md`
- `Reports/PHASE_1_4_1_1_INDEPENDENT_REVIEW.md`

**Изменённые файлы:**
1. `app/src/main/assets/scripts/units/FactoryRescueGroup.gd` (`498` строк, `ends_nl=True`)
2. `app/src/main/assets/scripts/core/MissionController.gd` (`256` строк, `ends_nl=True`)

**Не затрагивались:** `MiassCityBuilder.gd`, `GameMain.gd`, остальные миссии, транспорт, общая физика, ИИ зомби, LOD, здания/материалы, освещение/тени, UI, ресурсы, `project.godot`, CI/CD. Commit/push и сборка не выполнялись.

---

## 1. Внесённые исправления

### FIX 1 — Waypoint deadlock при перекрытии промежуточной точки (`FactoryRescueGroup.gd`)
1. Добавлена константа `INTERMEDIATE_WP_REACH_DIST := 6.0` (строка `19`) — **только для промежуточных waypoint** (`_wp_idx < _waypoints.size() - 1`); обязательная финальная точка посадки и точка выхода сохраняют `WP_REACH_DIST := 2.6`.
   - При сумме радиусов `KAMAZ_HALF_W (1.35) + player_r (2.15) = 3.50 м` (с lookahead `3.65 м`) КамАЗ теперь корректно засчитывает прохождение поворота `(56.0, 0.0)` при объезде перекрывающего перекрёсток игрока без зацикливания.
2. В обработке лимита попыток / таймаута (`FactoryRescueGroup.gd:244-255`) убрано условие `not wp_timed_out` для **промежуточных** точек в радиусе `< 16.0 м`: теперь при срабатывании таймаута `28 с` или `MAX_STUCK_RETRIES` промежуточный угол безопасно пропускается (переход к следующему waypoint), тогда как финальная точка посадки остаётся обязательной.
3. В `_tick_blocked()` (`FactoryRescueGroup.gd:326-336`): после исчерпания `MAX_BLOCKED_CYCLES` при по-прежнему перекрытом пути (`not can_move`) вместо бесконечного опроса `0.5 с` машина логирует `push_error("[DIAG][M3] ...")`, сбрасывает `is_route_blocked = false` и переходит в `state = "failed"`.
   - Коллизии не отключались, телепорт не добавлялся, обязательная посадка не пропускалась.

### FIX 2 — Ложная победа при таймауте посадки с `0/4` VIP (`FactoryRescueGroup.gd`, `MissionController.gd`)
1. В `FactoryRescueGroup.gd:287-299`:
   - Добавлен счётчик повторов посадки `MAX_BOARDING_RETRIES := 1` (`_boarding_retries`, сбрасывается в `clear_group()`, `call_kamaz_convoy()`, `_start_boarding()`).
   - Условие проверки заменено с `if boarded_count == 0 and all_resolved:` на `if boarded_count == 0:`:
     - при `not all_resolved` и `_boarding_retries < MAX_BOARDING_RETRIES` выполняется **1 повторное окно посадки** (`8.5 с`) с предупреждением `[DIAG][M3]`;
     - если после повтора (или при `all_resolved`) `boarded_count == 0`, машина **не скрывает несевших VIP**, **не уезжает** и переходит в `state = "failed"`.
   - Удалён блок принудительного скрытия несевших VIP (`n.visible = false`) перед `departing` — скрываются только те VIP, у которых реально сработало `v["boarded"] = true` (`boarded_count += 1`). Частичная эвакуация `1–3` VIP продолжает работать без искажений.
2. В `_complete_evacuation()` (`FactoryRescueGroup.gd:358-368`) добавлен финальный инвариант: при `boarded_count <= 0` выставляется `state = "failed"`, `factory_rescued` не испускается.
3. В `MissionController.gd:199-203` добавлена защитная проверка: если `fac_state == "done"` и `get_boarded_count() <= 0`, победа не засчитывается и выводится `[DIAG][M3]` ошибка.

---

## 2. Результаты проверок (8 обязательных сценариев + синтаксис)

### Синтаксическая проверка (Python)
- `FactoryRescueGroup.gd`: `498` строк, `parens=0`, `brackets=0`, `braces=0`, `space_indent=[]`, устаревших конструкций Godot 3 нет.
- `MissionController.gd`: `256` строк, `parens=0`, `brackets=0`, `braces=0`, `space_indent=[]`, устаревших конструкций Godot 3 нет.

### Численное моделирование (60 Гц, точная геометрия Миасса и `resolve_obb`)

| № | Сценарий | Результат | `boarded` | Видимые несевшие VIP | Время | Переходы состояний |
|---|---|---|---|---|---|---|
| 1 | Игрок не мешает КамАЗу (`S1_PLAYER_CLEAR`) | **`done`** | `4/4` | `0` | `35.77 с` | `convoy_arriving → boarding (17.5 с) → departing (19.08 с) → done` |
| 2 | Игрок перекрывает промежуточный waypoint `(56.0, 0.0)` (`S2`) | **`done`** | `4/4` | `0` | `35.60 с` | `convoy_arriving → boarding (17.35 с) → departing (18.92 с) → done` |
| 3 | Игрок перекрывает точку посадки `(58.0, -35.0)` (`S3`) | **`done`** | `4/4` | `0` | `37.33 с` | `convoy_arriving → boarding (17.63 с) → departing (19.2 с) → done` |
| 4 | Все 4 VIP успешно садятся (`S4`) | **`done`** | `4/4` | `0` | `35.77 с` | `convoy_arriving → boarding → departing → done` |
| 5a | Садятся только 2 из 4 VIP (`S5A`) | **`done`** | `2/4` | **`2`** | `42.67 с` | `convoy_arriving → boarding (17.5 с) → departing (25.98 с) → done` |
| 5b | Садится только 1 из 4 VIP (`S5B`) | **`done`** | `1/4` | **`3`** | `42.67 с` | `convoy_arriving → boarding (17.5 с) → departing (25.98 с) → done` |
| 6 | Ни один VIP не успевает сесть (`S6`) | **`failed`** | `0/4` | **`4`** | `34.47 с` | `convoy_arriving → boarding (17.5 с) → boarding_retry_1 (25.98 с) → failed` |
| 7a | Отход частично перекрыт на `(56, -15)` (`S7A`) | **`done`** | `4/4` | `0` | `35.77 с` | `convoy_arriving → boarding (17.67 с) → departing (19.22 с) → done` |
| 7b | Отход частично перекрыт на `(-60, 0)` (`S7B`) | **`done`** | `4/4` | `0` | `35.77 с` | `convoy_arriving → boarding (17.5 с) → departing (19.08 с) → done` |
| 8 | КамАЗ физически заперт в ловушке (`S8`) | **`failed`** | `0/4` | `4` | `59.13 с` | 4 ограниченных цикла `blocked ↔ convoy_arriving → failed` |

---

## 3. Зафиксированный технический долг (намеренно НЕ исправлялось на этом этапе)

1. `_stuck_retries` сбрасывается только при достижении waypoint (не сбрасывается при долгом чистом прогрессе на сегменте `191 м`).
2. Лишние вызовы `resolve_circle()` в `_tick_blocked()` и принудительное возобновление движения при `can_move == false` пока `_blocked_cycles <= MAX_BLOCKED_CYCLES` (пик до `54` вызовов при полном окружении).
3. Отсутствие автоматического экрана поражения / сигнала `mission_failed` в `MissionController.gd` при `state == "failed"`.
4. Приведение типа `(player as Node3D).position` в `_get_player_pos()` без проверки `if player is Node3D`.
5. Близкий визуальный проезд рядом с декоративными фонарными столбами на `z = ±7.6` (коллизий нет).
6. Общая оптимизация AI и физики (запланировано на `PHASE 1.4.2` и `1.4.5`).
7. Примечание по прошлому отчёту `PHASE_1_4_1_KAMAZ_FIX_REPORT.md`: число строк `MissionController.gd` на тот момент было `251` (в отчёте значилось `247/250`); после текущего фикса — `256`.

---

## 4. Оставшиеся риски и ограничения проверки

- В контейнере отсутствуют `.git`, бинарник Godot `4.8`, ADB и Samsung Galaxy Z Fold4.
- Статические проверки и Python-модель подтверждают логику переходов, инварианты `boarded_count > 0` и устранение обоих блокирующих дефектов, но **не заменяют** компиляцию/запуск в Godot `4.8` и живой тест на Fold4.
- При частичной эвакуации (`1–3` VIP) несевшие VIP остаются видимыми в точке посадки, но логика завершения миссии честно засчитывает только фактически севших (`get_boarded_count()`).
- При `state == "failed"` миссия не завершается ложной победой, но до отдельного добавления экрана поражения требует перезапуска/выхода игроком (как зафиксировано в техническом долге п. 3).

---

*`PHASE 1.4.1.2` завершена. Остановка — commit/push не выполнялись, `PHASE 1.4.2` не начата.*

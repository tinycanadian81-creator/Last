# LAST TANK: ZOMBIE APOCALYPSE — PHASE 1.4.2.2
## M-1: Исправление Zombie Perception (отделение шума от визуального обнаружения)

**База:** Godot `4.8.0.stable` | Android ARM64 | Samsung Galaxy Z Fold4  
**Предыдущий отчёт:** `Reports/PHASE_1_4_2_ZOMBIE_AI_INDEPENDENT_AUDIT.md`  
**Режим:** минимальное точечное исправление **только `M-1`**. Commit и push не выполнялись.

---

## 1. Первопричина ошибки

Полноценная трассировка пути данных (`ZombiePerception.evaluate()` → `ZombieSystem.tick()` → `ZombieStateMachine.step()`) показала, что **`ZombiePerception.gd` сам по себе уже разделял** флаги `sees_target` и `hears_noise`/`noise_pos`, однако в связке с `ZombieSystem.gd` и `ZombieStateMachine.gd` существовали четыре сцепленные причины дефекта `M-1`:

1. **Главная причина (`ZombieSystem.gd:299`, до правок):** на двух из трёх кадров (при `_crowd.should_eval_perception(i, d2_p, slice) == false`, т.е. для всех зомби на дистанции `>= 26 м`) `sees_target` вычислялся заново по формуле:
   ```gdscript
   "sees_target": td2 < 3600.0 or is_horde
   ```
   где `td2` — квадрат расстояния до кэшированного `z["tgt_pos"]`. Поскольку при слухе `ZombieStateMachine.gd:68, 77, 89, 101` записывает `z["tgt_pos"] = perc["noise_pos"]`, уже на следующем пропущенном кадре любой шум ближе `60 м` (`3600.0`) **ложно выставлял `sees_target = true`**. Далее `ZombieStateMachine.gd:86-87` переводил зомби из `STATE_INVESTIGATE` в `STATE_CHASE` с `use_flow = true` (`:106`), а `sample_flow_dir()` использует Flow Field, построенный вокруг **игрока**. Кроме того, `or is_horde` принудительно выставлял `sees_target = true` даже дальше `sight_r = 130 м`.
2. **Утечка позиции невидимого игрока в `tgt_pos` (`ZombiePerception.gd:56` и `ZombieSystem.gd:292`, до правок):** `evaluate()` инициализировал `tgt_pos := p_pos` даже при `sees_target == false`, а `ZombieSystem.tick()` безусловно перезаписывал `z["tgt_pos"] = perc["tgt_pos"]` на кадре оценки. Из-за этого после истечения TTL шума (пока `STATE_INVESTIGATE` ещё шёл) зомби перенаправлялся на реальные координаты невидимого игрока.
3. **Отсутствие кэша визуального контакта (`ZombieCrowdManager.gd`):** в словаре зомби не было поля `sees_target`, поэтому пропущенные кадры пытались восстанавливать видимость эвристикой по `z["tgt_pos"]`.
4. **Однокадровая утечка в `STATE_CHASE` (`ZombieStateMachine.gd:97-107`, до правок):** на кадре потери видимости `STATE_CHASE` уже вызывал `transition(z, STATE_INVESTIGATE/STATE_WANDER)`, но продолжал возвращать `move_mode = "chase"` и `use_flow = true` до следующего кадра.

*(Примечание: текущая модель зрения в `ZombiePerception.gd` проверяет дистанцию `sight_r = 54/72/130 м` (`+10 м` для `fast`) и солдат `< 960.0`, но **не содержит raycast/LOS-проверки через препятствия** — это отдельный пункт `L-4` из аудита, который намеренно не добавлялся в `M-1`, чтобы не менять баланс, радиусы обнаружения и CPU-бюджет.)*

---

## 2. Изменённые файлы

Изменены **4** взаимосвязанных файла в `app/src/main/assets/scripts/zombies/` с минимальным diff:

1. `ZombieCrowdManager.gd` (`+4` строки, `wc -l`: `207`) — жизненный цикл поля `"sees_target"`.
2. `ZombiePerception.gd` (`1` переставленная строка + условие, `wc -l`: `96`) — не возвращает координаты невидимого игрока в `"tgt_pos"`.
3. `ZombieSystem.gd` (`+6` чистых строк, `wc -l`: `430`) — кэширование реального `z["sees_target"]`, условное обновление `z["tgt_pos"]` и сброс флагов цели-солдата при потере контакта.
4. `ZombieStateMachine.gd` (`+9` чистых строк, `wc -l`: `125`) — немедленное переключение `move_mode`/`speed_mult`/`use_flow`/`anim` при потере видимости в `STATE_CHASE`.

**Не изменялись:** `ZombieNavigation.gd`, `ZombieCombat.gd`, `ZombieAnimation.gd`, `ZombieDamage.gd`, `EventBus.gd`, `MissionController.gd`, `FactoryRescueGroup.gd`, `GameMain.gd`, транспорт, карта, спавн, пулы, радиусы обнаружения, скорости, баланс, Android CI и Rendering Method.

---

## 3. Конкретные исправления

- **`ZombieCrowdManager.gd` (`:53, :64, :114, :128`):** добавлен ключ `"sees_target": false` в `init_pool()`, сброс в `clear_all()`, `alloc_and_spawn()` и `mark_dead()`.
- **`ZombiePerception.gd` (`:56-57`):**
  ```gdscript
  var sees_target := (d2_p <= sight_r2)
  var tgt_pos := p_pos if sees_target else Vector3.ZERO
  ```
  При отсутствии визуального контакта (и если не обнаружен солдат ближе `960.0`) функция возвращает `"tgt_pos": Vector3.ZERO` вместо реальной позиции игрока.
- **`ZombieSystem.gd` (`:290-313`):**
  ```gdscript
  if _crowd.should_eval_perception(i, d2_p, slice):
  	perc = _perception.evaluate(z, p_pos, p_speed, soldier_list)
  	var eval_sees := bool(perc["sees_target"])
  	z["sees_target"] = eval_sees
  	if eval_sees:
  		z["tgt_pos"] = perc["tgt_pos"]
  		z["tgt_is_soldier"] = perc["tgt_is_soldier"]
  		z["tgt_soldier_idx"] = perc["tgt_soldier_idx"]
  	else:
  		z["tgt_is_soldier"] = false
  		z["tgt_soldier_idx"] = -1
  else:
  	var tp: Vector3 = z["tgt_pos"]
  	var td2 := (tp.x - pos.x) * (tp.x - pos.x) + (tp.z - pos.z) * (tp.z - pos.z)
  	perc = {
  		"sees_target": bool(z.get("sees_target", false)),
  		"tgt_pos": tp,
  		"tgt_d2": td2,
  		"tgt_is_soldier": bool(z["tgt_is_soldier"]),
  		"tgt_soldier_idx": int(z["tgt_soldier_idx"]),
  		"hears_noise": false,
  		"noise_pos": Vector3.ZERO,
  		"is_horde": is_horde,
  	}
  ```
- **`ZombieStateMachine.gd` (`:97-116`):** при `STATE_CHASE` и `not sees`:
  - если `hears`: `transition(z, STATE_INVESTIGATE, 4.5)`, `z["tgt_pos"] = perc["noise_pos"]`, `move_mode = "investigate"`, `speed_mult = 0.72`, `use_flow = false`, `anim = "walk"`;
  - иначе: `transition(z, STATE_WANDER, randf_range(1.5, 3.2))`, `move_mode = "wander"`, `speed_mult = 0.36`, `use_flow = false`, `anim = "walk"`;
  - ветка `else` (когда `sees == true`) оставляет прежнее поведение `chase` и `use_flow = not bool(perc["tgt_is_soldier"])`.

---

## 4. Проверочные сценарии (детерминированная Python-модель)

| Сценарий | Результат | Доказательство |
|---|---|---|
| **T1 — Игрок виден** (`40 м <= 54 м`) | **PASS** | `sees_target=True`, `z["tgt_pos"]=(40, 0)`, переход `WANDER → ALERT → CHASE`, `move_mode="chase"`, `use_flow=True` стабильны на оценочном и пропущенных кадрах. |
| **T2 — Шум без видимости** (взрыв `25 м`, игрок `100 м`) | **PASS** | На кадре оценки и на обоих пропущенных кадрах (`slice=2, 0`): `sees_target=False`, `state=STATE_INVESTIGATE`, `move_mode="investigate"`, `use_flow=False`, `z["tgt_pos"]=(25, 0)` (ложный `CHASE` устранён). |
| **T3 — Шум и игрок в разных точках** (включая истечение TTL шума) | **PASS** | После `tick_noises(10.0)` и нового кадра оценки при `sees_target=False, hears_noise=False` значение `z["tgt_pos"]` остаётся `(30, 10)` и **не перезаписывается** позицией невидимого игрока `(110, -40)`. |
| **T4 — Потеря визуального контакта** (игрок и солдат ушли за `sight_r`) | **PASS** | `z["sees_target"]` сразу сбрасывается в `False`, `tgt_is_soldier=False`, `tgt_soldier_idx=-1`, `STATE_CHASE` немедленно выходит в `STATE_WANDER` (`use_flow=False`) без однокадровой утечки и остаётся `False` на пропущенных кадрах. |
| **T4b — Потеря контакта при слышимом шуме** | **PASS** | `STATE_CHASE` при `not sees and hears` немедленно возвращает `STATE_INVESTIGATE`, `speed_mult=0.72`, `use_flow=False`, `z["tgt_pos"]=noise_pos`. |
| **T5 — Повторное обнаружение** (возврат игрока на `30 м`) | **PASS** | `sees_target=True`, `z["tgt_pos"]=(30, 0)`, чистый переход `WANDER → ALERT → CHASE`. |
| **T6 — Несколько источников шума** (`engine`, `explosion`, `gunshot`) | **PASS** | Выбирается сильнейший взвешенный шум `(20, 15)`, `sees_target=False`, `STATE_INVESTIGATE` сохраняется на всех 3 кадрах без ложного обнаружения. |
| **T7 (доп.) — Орда дальше `130 м`** | **PASS** | На дистанции `150 м` зомби `zone="horde"` не получает ложный `sees_target=True` на пропущенных кадрах (`STATE_WANDER`). |

---

## 5. Реально выполненные проверки

1. **Полное чтение исходников:** `ZombiePerception.gd`, `ZombieStateMachine.gd`, `ZombieSystem.gd`, `ZombieCrowdManager.gd`.
2. **Полный аудит всех мест чтения/записи `sees_target` (`grep`):** подтверждены только 13 ожидаемых строк в 4 указанных файлах (без внешних ссылок).
3. **Статическая проверка GDScript (Python):** во всех 4 файлах `bad_indent=0` (только табуляции), точный баланс `()`/`[]`/`{}`, `dup=[]` (нет дублирующихся функций), типы `:=` и сигнатуры совместимы с Godot `4.8`.
4. **Детерминированные автотесты логики:** `T1–T6`, `T4b`, `T7` — все `PASS`.
5. **Проверка Godot 4.8 CLI:** `which godot godot4` вернул `NO_GODOT` — headless-проверка и запуск игры **не выполнялись**.

---

## 6. Что не удалось проверить

- Компиляция и парсинг GDScript непосредственно движком **Godot `4.8.0.stable` headless** (`godot`/`godot4` отсутствуют в контейнере).
- Живое поведение и субъективное ощущение стелса/отвлечения орды взрывами на **Samsung Galaxy Z Fold4** (Android runtime недоступен).
- Блокировка зрения препятствиями/зданиями (raycast LOS): в проекте её сейчас нет — это отдельный пункт `L-4`, вне объёма `M-1`.

---

## 7. Возможные побочные эффекты

- **Орда на спавне дальше `26 м`:** `alloc_and_spawn()` ставит `state = STATE_CHASE` и `sees_target = false`; если первый кадр зомби приходится на пропущенный срез восприятия, он на 1–2 кадра перейдёт в `STATE_WANDER`, а на своём оценочном кадре (при дистанции `<= 130 м`) вернётся в `ALERT (0.20 с) → CHASE`. Поведение корректно и полностью соответствует реальному `sight_r`.
- **Память о последней позиции цели:** при потере игрока без шума `STATE_CHASE` переходит в `STATE_WANDER` (как и раньше), а при `STATE_ALERT` после истечения таймера зомби идёт в `STATE_INVESTIGATE` к **последней визуально увиденной точке**, а не к новой позиции игрока.
- **Производительность:** нулевая дополнительная нагрузка (убрана лишняя проверка `td2 < 3600.0 or is_horde`, добавлена одна булева запись в словарь).
- **Риск регрессий для миссий (включая миссию №3):** минимальный — затронуты только 4 файла восприятия/состояний зомби, API `ZombieSystem` и смежные системы не менялись.

---

## 8. Итоговый статус

**PARTIAL** *(код и логика `T1–T6` + статические проверки — **PASS**, но итоговый статус `PARTIAL`, так как Godot `4.8` CLI headless и Android runtime / Fold4 недоступны в текущей среде и требуют подтверждения после сборки)*.

*Commit и push не выполнялись. Работы остановлены на `PHASE 1.4.2.2`; переход к `M-2`, `M-3` и другим задачам не начинался.*

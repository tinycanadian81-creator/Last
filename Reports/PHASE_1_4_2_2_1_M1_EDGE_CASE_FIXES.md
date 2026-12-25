# LAST TANK: ZOMBIE APOCALYPSE — PHASE 1.4.2.2.1
## M-1.1: Исправление краевых случаев Perception (`C1`, `C2` и устаревшая цель-солдат)

**База:** Godot `4.8.0.stable` | Android ARM64 | Samsung Galaxy Z Fold4  
**Основание:** независимый READ-ONLY аудит `M-1`  
**Режим:** минимальная точечная реализация. Git commit и push не выполнялись.

---

## 1. Первопричины

1. **C1 — Tier 2 Unfreeze (`ZombieSystem.gd:277-279`, до правок):** при `d2_p > 25600.0 and not is_horde` цикл делал `continue` без сброса `z["sees_target"]` (и `tgt_is_soldier` / `tgt_soldier_idx`). Если зомби видел игрока до заморозки, то при разморозке на дистанции `100 м` (вне `sight_r`) на пропущенных срезах (`idx % 3 != slice`) сохранялся устаревший `sees_target = true` на 1–2 кадра.
2. **C2 — Horde/Boss Spawn (`ZombieCrowdManager.gd:99`, до правок):** `alloc_and_spawn()` выставлял `z["state"] = StateCls.STATE_CHASE` для `zone == "horde"` и `kind == "boss"`, одновременно инициализируя `z["sees_target"] = false`. На первом `tick()` для `~2/3` новых зомби орды (`>= 26 м`, пропущенный срез восприятия) это вызывало лишний цикл `CHASE → WANDER → ALERT (0.20 с) → CHASE`.
3. **Устаревшие `tgt_is_soldier` / `tgt_soldier_idx` между срезами (`ZombieSystem.gd:302-313`, до правок):** `soldier_list = infantry.get_alive_positions()` уже вычислялся каждый кадр (`SQUAD_COUNT = 6`), но на пропущенных срезах `ZombieSystem` продолжал передавать в `perc` ссылки на погибшего (или севшего обратно в БТР) солдата. При этом `ZombieStateMachine` продолжал преследование пустой точки и мог начать `STATE_ATTACK` (а `exploder` — сдетонировать о мёртвую цель, а при очистке флага в `windup` — перевести удар на игрока вдалеке).

---

## 2. Изменённые файлы

Изменены ровно **2** файла:
1. `app/src/main/assets/scripts/zombies/ZombieCrowdManager.gd` (`wc -l`: `207`, изменённая строка `:99`)
2. `app/src/main/assets/scripts/zombies/ZombieSystem.gd` (`wc -l`: `451`, добавлено `20` строк)

**Не изменялись:** `EventBus.gd`, `ZombiePerception.gd`, `ZombieStateMachine.gd`, `ZombieNavigation.gd`, `ZombieCombat.gd`, `ZombieAnimation.gd`, `ZombieDamage.gd`, `MissionController.gd`, `InfantrySquad.gd`, транспорт, миссии, баланс, радиусы, скорости, Android CI и рендеринг. `M-2`, `M-3` и `L-4` не затрагивались.

---

## 3. Конкретные исправления

### C1 — Сброс визуального контакта при заморозке Tier 2 (`ZombieSystem.gd:282-289`)
```gdscript
		# Tier 2 far LOD: freeze distant non-horde zombies beyond 160m
		var is_horde := String(z["zone"]) == "horde" or String(z["kind"]) == "boss"
		if d2_p > 25600.0 and not is_horde:
			if bool(z["sees_target"]) or bool(z["tgt_is_soldier"]):
				z["sees_target"] = false
				z["tgt_is_soldier"] = false
				z["tgt_soldier_idx"] = -1
			continue
```
- Нет дополнительных вызовов `_perception.evaluate()`, сохранён штатный staggered slicing (`< 26 м` каждый кадр, далее 1 раз в 3 кадра).
- При разморозке вне `sight_r` старого контакта нет; при разморозке внутри `sight_r` контакт восстанавливается на штатном slice.

### C2 — Корректное начальное состояние орды и босса (`ZombieCrowdManager.gd:99`)
```gdscript
			z["state"] = StateCls.STATE_WANDER
```
- Искусственный `sees_target = true` не подставляется; радиусы (`130 м` для орды/босса), скорость, урон и агрессия не меняются.
- Убран лишний отскок `CHASE → WANDER → ALERT → CHASE` на пропущенном первом кадре.
- Внешних ссылок на `STATE_CHASE` при спавне в проекте нет (проверено `grep` по `app/src/main/assets/scripts/`).

### Дополнительное исправление — инвалидация погибшего солдата-цели (`ZombieSystem.gd:259-266, 297-331`)
- Один раз за кадр без аллокаций строится битовая маска `alive_soldier_mask: int` по `soldier_list` (`SQUAD_COUNT = 6`, индексы `0..62` безопасны для 64-битного `int`).
- На пропущенном срезе проверка выполняется **только если `had_soldier_tgt == true`** (для остальных зомби цена — одно чтение `bool`): если бит `prev_soldier_idx` сброшен, немедленно очищаются `tgt_is_soldier = false`, `tgt_soldier_idx = -1`, `sees_target = false`.
- Если целевой солдат погиб (или отряд погрузился в БТР) во время `STATE_ATTACK`, выполняется `StateCls.transition(z, StateCls.STATE_WANDER, 1.0)` — отменяется `windup` по мёртвой цели (без траты `atk_cd`, без самоподрыва `exploder` и без переноса удара на далёкого игрока). Если игрок при этом видим, `STATE_WANDER` в том же кадре штатно переходит в `STATE_ALERT` к игроку.

---

## 4. Результаты проверок

### Статическая проверка GDScript (Python)
- `ZombieCrowdManager.gd`: `207` строк (`wc -l`), `bad_indent=0`, `parens=68:68`, `brackets=69:69`, `braces=3:3`, `dup=[]`.
- `ZombieSystem.gd`: `451` строка (`wc -l`), `bad_indent=0`, `parens=289:289`, `brackets=97:97`, `braces=2:2`, `dup=[]`.
- Все новые `:=` и типы статически согласованы с GDScript `4.8`.

### Тесты `T8–T13` (детерминированная Python-модель)
| Тест | Результат | Подтверждённое поведение |
|---|---|---|
| **T8 — Tier 2 freeze (`170 м`) → unfreeze (`100 м`, пропущенный срез)** | **PASS** | `sees_target=False`, `tgt_is_soldier=False`, выход из `STATE_CHASE` в `STATE_WANDER`, `use_flow=False` на первом же кадре разморозки. |
| **T9 — Tier 2 freeze (`170 м`) → unfreeze (`40 м`, внутри `sight_r`)** | **PASS** | На пропущенном кадре нет ложного контакта; на штатном slice `sees_target=True`, чистый переход `ALERT → CHASE`. |
| **T10 — Орда спавнится вне `sight_r` (`150 м > 130 м`)** | **PASS** | Начально `STATE_WANDER`, `sees_target=False`; остаётся в `STATE_WANDER` на всех 5 проверенных срезах без искусственного контакта и цикла состояний. |
| **T11 — Спавн босса (`50 м <= 130 м`)** | **PASS** | Чистая цепочка состояний `[WANDER, ALERT, CHASE]` без отскока `CHASE → WANDER`; поведение босса сохранено. |
| **T12 — Спавн орды при видимом игроке (`90 м <= 130 м`)** | **PASS** | Чистая цепочка состояний `[WANDER, ALERT, CHASE]` без отскока и без поддельного `sees_target = true`. |
| **T13 — Солдат-цель погибает между perception slices (`exploder`, игрок `35 м`)** | **PASS** | На пропущенном срезе мгновенно сброшены `tgt_is_soldier=False`, `tgt_soldier_idx=-1`, `sees_target=False`; `STATE_WANDER`, `attack_release=False` (нет атаки/детонации по трупу). |
| **T13b (доп.) — Солдат погибает в `STATE_ATTACK` windup при видимом игроке (`40 м`)** | **PASS** | Удар по мёртвой цели отменён (`attack_release=False`), переход в `STATE_ALERT` к живому игроку. |
| **T13c (доп.) — Живой солдат в `STATE_ATTACK` windup** | **PASS** | Атака штатно завершается (`attack_release=True`), ссылка сохранена. |

---

## 5. Реальные ограничения среды

- **Godot `4.8` CLI:** **`NO_GODOT`** (`which godot godot4` не находит бинарник). Headless-парсинг и запуск проекта не выполнялись.
- **Android Runtime / Samsung Galaxy Z Fold4:** недоступны в контейнере — работа в реальном бою не подтверждена.
- **Тесты `T8–T13`:** детерминированная Python-модель проверенного алгоритма, а не интеграционный запуск `.gd` внутри движка.
- **`.git`:** отсутствует в контейнере; commit и push не выполнялись.

---

## 6. Итоговый статус

**PARTIAL** *(код, статика GDScript и логические тесты `T8–T13` + `T13b/T13c` — **PASS**, но итоговый статус `PARTIAL` из-за `NO_GODOT` и отсутствия Android runtime / Fold4 проверки)*.

*Commit и push не выполнялись. APK, keystore и временные артефакты не добавлялись.*

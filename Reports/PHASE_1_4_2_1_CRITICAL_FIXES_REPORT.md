# LAST TANK: ZOMBIE APOCALYPSE — PHASE 1.4.2.1
## Критические исправления Zombie AI (`C-1` и `C-2`)

**База:** Godot `4.8.0.stable` | Android ARM64 | Samsung Galaxy Z Fold4  
**Исходный commit:** `fc3a93f99417f8b63f7bbdfce8c92b5a248c4463`  
**Предыдущий отчёт:** `Reports/PHASE_1_4_2_ZOMBIE_AI_INDEPENDENT_AUDIT.md`  
**Режим:** точечные исправления только `C-1` и `C-2`. Git commit и push не выполнялись.

---

## 1. Подтверждённые причины (по исходному коду)

### C-1 — Tier 0 Pool Invalidation (невидимые «призрачные» зомби)
- **Механизм изменения `pool_limit`:** `GameMain.gd:213-215` (`_apply_quality_and_headlights()`) вычисляет `pool_sz` (`16` для `low`, `24` для `medium`, `32` для `high`) и вызывает `ZombieSystem.set_anim_pool_limit(pool_sz)` → `ZombieAnimation.set_pool_limit(limit)` (`clampi(limit, 8, MAX_POOL_SLOTS)`).
- **Подтверждённая причина:** в `ZombieAnimation.gd:185-190` (`update_tier0_pool()`) при `s >= active_slots` выполнялось `_slot_to_zidx[s] = -1`, скрывался узел `gn.visible = false` и очищалась тень `clear_blob_shadow(BLOB_SLOT_START + s)`, **но флаг `zombies[old_zi]["in_tier0"]` не сбрасывался в `false`**.
- **Дополнительные краевые случаи, найденные при перепроверке:**
  - `set_pool_limit()` только обновлял число `pool_limit` без немедленного освобождения лишних слотов — при переключении пресета в меню паузы освобождённые модели исчезали до следующего `tick()`.
  - При `active_slots <= 0` функция делала ранний `return`, оставляя потенциально старые слоты занятыми.
  - В цикле проверки `_slot_to_zidx` не было защиты от `zi >= zombies.size()` и от дублирования одного и того же `zi` в двух разных слотах.
  - При освобождении слота по `s >= active_slots` не сбрасывался `item["cur_anim"] = ""`, что могло оставить устаревшее имя анимации при обратном включении слота (`Low/Medium → High`).
- **Следствие:** до `8–16` живых зомби оставались с `in_tier0 == true`, поэтому `ZombieSystem.gd:357` навсегда пропускал `update_multimesh_instance()`, оставляя их `MultiMesh` в `_hide_xf` (`y = -100`).

### C-2 — `handle_ram()` Collision Safety (проталкивание сквозь стены и за границы карты)
- **Текущая последовательность (до исправления):** в `ZombieSystem.gd:334-349` сначала вызывался `world_physics.resolve_circle(next_pos, z["r"], 0.0, false)`, результат записывался в `z["pos"]`, и **после этого** вызывался `_damage.handle_ram(...)` (`ZombieDamage.gd:123-155`).
- **Подтверждённая причина:** при медленном контакте (`p_speed < ram_threshold` или `kind == "boss"`) `handle_ram()` возвращал `pushed = Vector3(p_pos.x + nx * reach, 0.0, p_pos.z + nz * reach)`, после чего `ZombieSystem.gd:347-349` напрямую записывал `ram_res["pos"]` в `z["pos"]` и `SpatialHashGrid.insert_point()` **без повторного `resolve_circle()` и без ограничения границами карты `GameConfig.MAP_*`**.
- **Следствие:** техника могла протолкнуть зомби (включая `brute` и `boss`) внутрь стен/зданий/препятствий или за границы карты `[-544..144] × [-144..144]`.

---

## 2. Изменённые файлы

Изменены ровно **2** файла:
1. `app/src/main/assets/scripts/zombies/ZombieAnimation.gd` (`260 → 289` строк)
2. `app/src/main/assets/scripts/zombies/ZombieSystem.gd` (`365 → 424` строки)

Не изменялись: `ZombieDamage.gd`, `ZombieCrowdManager.gd`, `ZombieStateMachine.gd`, `ZombiePerception.gd`, `ZombieNavigation.gd`, `ZombieCombat.gd`, `SpatialHashGrid.gd`, `GameConfig.gd`, `GameMain.gd`, `EventBus`, `MissionController`, транспорт, миссии, баланс, Zombie LOD и визуальные системы. Проблемы `M-1..M-7` и `L-1..L-7` намеренно не затрагивались.

---

## 3. Конкретные исправления

### C-1 (`ZombieAnimation.gd` и `ZombieSystem.gd`)
1. В `ZombieAnimation.gd` добавлен единый внутренний метод **`_release_slot(s, zombies, effects, clear_flag)`**:
   - сохраняет `zi := _slot_to_zidx[s]` и ставит `_slot_to_zidx[s] = -1`;
   - при `clear_flag == true` и `0 <= zi < zombies.size()` сбрасывает **`zombies[zi]["in_tier0"] = false`**;
   - скрывает `gn.visible = false` и сбрасывает `item["cur_anim"] = ""` (чтобы при обратном `Low/Medium → High` анимация чисто запустилась заново);
   - очищает `effects.clear_blob_shadow(BLOB_SLOT_START + s)`.
2. В `ZombieAnimation.gd` добавлен метод **`release_excess_slots(zombies, effects) -> Array[int]`**, немедленно освобождающий все слоты `s >= mini(pool_limit, _ghoul_pool.size())` и возвращающий список освобождённых индексов зомби. Сигнатура `set_pool_limit(limit: int)` сохранена без изменений.
3. В `ZombieAnimation.gd` обновлён **`update_tier0_pool()`**:
   - при `active_slots <= 0` безопасно освобождает все слоты через `_release_slot(..., true)`;
   - при `s >= active_slots` освобождает слот и сбрасывает `in_tier0 = false` (защита даже при прямом 1-аргументном вызове `set_pool_limit()`);
   - защищён от невалидного индекса (`zi >= zombies.size()`) и от дублирования (`claimed.has(zi)` освобождает лишний слот с `clear_flag = false`, сохраняя владение у первого слота и не создавая дубликатов);
   - для валидных активных слотов явно поддерживает `z["in_tier0"] = true`.
   - При этом состояние ИИ, `hp`, `state`, `tgt_pos`, `tgt_is_soldier`, `tgt_soldier_idx` и координаты зомби **не изменяются**.
4. В `ZombieSystem.gd`:
   - добавлено поле `_last_t: float = 0.0` (обновляется в `tick()`, сбрасывается в `clear_all()`);
   - `set_anim_pool_limit(limit)` сразу вызывает `_anim.release_excess_slots(zombies, _last_effects)` и для каждого освобождённого живого не-босс зомби немедленно вызывает `_anim.update_multimesh_instance(mm, zi, zombies[zi], _last_t)` (с проверкой `_mmi != null and _mmi.multimesh != null`). Это исключает даже однокадровое исчезновение (включая переключение графики в меню паузы).

### C-2 (`ZombieSystem.gd`)
1. Вычисление `zr := float(z["r"])` и ограничение координат границами карты `Cfg.MAP_MIN_X + zr .. Cfg.MAP_MAX_X - zr`, `Cfg.MAP_MIN_Z + zr .. Cfg.MAP_MAX_Z - zr` сразу после основного `world_physics.resolve_circle()` (порог `d2_p < 10000.0` не изменён).
2. Сохранение `pre_ram_pos := next_pos` до вызова `_damage.handle_ram(...)`.
3. **Только при `bool(ram_res["collided"])`** (нулевая дополнительная нагрузка на остальных ~1,140 зомби):
   - выполняется субшаговое продвижение от `pre_ram_pos` к `ram_res["pos"]` с шагом `max_step = maxf(0.25, zr * 1.25)` (до `4` шагов) и вызовом `world_physics.resolve_circle(target_p, zr, 0.0, false)` на каждом шаге — предотвращает пробивание как толстых стен зданий, так и тонких заборов (`hd = 0.4 м`) без изменения архитектуры `resolve_circle()`;
   - при контакте со стеной нормальная составляющая `z["kb_vel"]`, направленная внутрь препятствия, обнуляется, а касательная сохраняется — зомби плавно скользит вдоль стены вместо дрожания или залипания;
   - координаты ограничиваются границами `GameConfig.MAP_MIN/MAX ± zr`; если граница реально сработала, обнуляется исходящая компонента `z["kb_vel"]` и выполняется финальный `resolve_circle()` + повторный `clampf` (для безопасности в углах карты).
4. На открытой местности и при обычном медленном контакте (1 шаг) сохраняется прежнее естественное отталкивание от техники.
5. Запись `z["pos"] = next_pos` и `_crowd.grid.insert_point(i, next_pos.x, next_pos.z)` выполняется **после** всех проверок, поэтому `SpatialHashGrid` всегда синхронизирован с безопасной позицией. Убитые тараном зомби по-прежнему уходят в `continue` и не возвращаются в сетку.

---

## 4. Результаты проверок

| Проверка | Статус | Подробности |
|---|---|---|
| 1. Статический синтаксис GDScript | **PASS (офлайн)** | В обоих изменённых файлах: `bad_indent=0`, баланс `()` / `[]` / `{}` точный (`ZombieAnimation.gd`: `205:205`, `87:87`, `2:2`; `ZombieSystem.gd`: `271:271`, `81:81`, `2:2`), дублирующихся функций нет, все `:=` статически типизированы. |
| 2. Ссылки на методы и переменные | **PASS** | Проверены grep-поиском по `zombies/` и `GameMain.gd`; все вызовы `_release_slot`, `release_excess_slots`, `set_pool_limit`, `set_anim_pool_limit`, `update_tier0_pool`, `update_multimesh_instance`, `handle_ram`, `Cfg.MAP_*` согласованы. |
| 3. Все места вызова изменённых функций | **PASS** | `set_anim_pool_limit` вызывается только из `GameMain.gd:215`; `set_pool_limit` и `update_tier0_pool` — только из `ZombieSystem.gd`; `handle_ram` — только из `ZombieSystem.gd:354`. Сигнатура `set_pool_limit` сохранена. |
| 4. Логика `High → Medium → Low → High` | **PASS (Python-модель)** | Проверены 40 зомби: переходы `32 → 24 → 16 → 32` освобождают ровно `8` / `8` / `0` слотов, `in_tier0` строго совпадает со слотами, невидимых/дублей `0`, `hp`/`state`/`tgt_pos` не затронуты. Проверен прямой 1-арг вызов `set_pool_limit(16)` (флаги сбрасываются на 1-м тике, полная видимость ко 2-му), самоисцеление дубликата слота и случай `active_slots == 0`. |
| 5. `handle_ram()` у стены, забора и границ | **PASS (Python-модель)** | Проверены: прижатие к стене (`x=12.6`), тонкий забор (`hd=0.4 м`, delta `2.0 м`, без туннелирования), босс (`r=1.65`) у `MAP_MAX_X=144.0`, диагональное скольжение вдоль стены, открытая земля, стабильность 5 кадров подряд (нулевое дрожание) и угол на границе карты. |
| 6. Синхронизация `SpatialHashGrid` | **PASS (по коду)** | `insert_point(i, next_pos.x, next_pos.z)` вызывается строго после post-ram `resolve_circle()` и `clampf`; для убитых зомби ветка `continue` не перевставляет их в сетку. |
| 7. Смежные системы | **PASS (по коду)** | `EventBus`, `MissionController`, транспорт, `ZombieDamage.gd`, `GameConfig.gd` и `GameMain.gd` не изменялись; сигнатуры фасада `ZombieSystem` сохранены. |
| 8. Автоматические тесты Godot | **НЕДОСТУПНО В СРЕДЕ** | Бинарник `godot` / `godot4` в окружении отсутствует (`NO_GODOT`); в `app/src/test/` присутствуют только шаблонные Kotlin-тесты без GDScript-раннера. Android runtime и Fold4 недоступны. |

---

## 5. Оставшиеся ограничения и риски регрессий

- **Не запускался Godot headless / Android runtime:** реальная компиляция GDScript в Godot `4.8.0.stable` и работа на **Samsung Galaxy Z Fold4** в этой среде **не подтверждены** — обязательна проверка в CI/CD сборке и на устройстве.
- **Прямой вызов `ZombieAnimation.set_pool_limit()` в обход `ZombieSystem.set_anim_pool_limit()`:** сейчас таких вызовов в проекте нет, но если появятся, будет 1 кадр задержки переключения в `MultiMesh` до следующего `tick()` (при вызове через `ZombieSystem.set_anim_pool_limit()` задержки нет).
- **Остающиеся проблемы из аудита (`M-1..M-7`, `L-1..L-7`)** намеренно не исправлялись в рамках этой фазы (например, `C-2` не меняет дальний порог коллизий `d2_p < 10000.0` из `M-3` и не включает `ap.active = false` из `M-6`).
- **Риск регрессий:** **низкий**. Изменения локализованы в 2 файлах; единственная потенциальная точка внимания — зажатие зомби вплотную между корпусом БТР и стеной (теперь зомби остаётся вне стены, но может слегка перекрываться с бортом техники до отъезда, что физически ожидаемо для жёсткого контакта).

---

## 6. Что необходимо проверить на Samsung Galaxy Z Fold4

1. В бою с `> 32` зомби рядом несколько раз переключить пресет графики в меню паузы: **`High → Medium → Low → High`** и обратно — убедиться, что ни один зомби не пропадает (не становится невидимым «призраком»), не дублируется, не меняет цель и плавно переключается между `ghoul`-моделью и силуэтом `MultiMesh`.
2. Медленно прижать обычных зомби, `brute` и `boss` к стене здания, к тонкому забору и к обломкам в Миассе — убедиться, что зомби не заходят внутрь коллайдера, не проходят сквозь забор, не дёргаются и скользят вдоль стены.
3. Попробовать вытолкнуть зомби / `boss` техникой к краю карты (в районе восточной/северной границы Миасса или конца трассы) — убедиться, что зомби остаются в пределах карты.
4. Проверить быстрый таран (`p_speed >= ram_threshold`) по группе зомби, включая `exploder`: убийства, детонация, счётчики `kill_count` / `ram_kill_count` и `SpatialHashGrid` (попадания пуль по соседним зомби) работают штатно.
5. Коротко перепроверить отсутствие регрессий в миссии №3 (эвакуация на КамАЗе).
6. Убедиться по логам сборки / Godot, что в `ZombieAnimation.gd` и `ZombieSystem.gd` нет предупреждений или ошибок парсинга.

---

*Работы по `PHASE 1.4.2.1` завершены. Переход к следующей фазе и Git commit/push не выполнялись.*

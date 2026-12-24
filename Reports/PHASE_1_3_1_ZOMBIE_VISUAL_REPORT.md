# LAST TANK — PHASE 1.3.1: ДИАГНОСТИКА И ИСПРАВЛЕНИЕ ВИЗУАЛА И АНИМАЦИИ ЗОМБИ

**Дата:** 2026-12-24  
**Репозиторий:** `tinycanadian81-creator/Last` (`main`)  
**Движок / Рендерер:** Godot `4.8.0.stable` | `GL Compatibility` (OpenGL ES 3)  
**Целевое устройство:** Samsung Galaxy Z Fold4 (`Adreno 730`)  
**Граница этапа:** `MissionController.gd`, `CivilianRescueGroup.gd`, `PlayerVehicle.gd`, `.github/workflows/android-ci.yml`, системы миссий/базы/техники и сама модель `ghoul_animation.glb` **не изменялись**. `commit`/`push` **не выполнялись**. `PHASE 1.3.2` **не начиналась**.

---

## 1. Найденные причины (подтверждённые vs гипотезы)

### 1.1. Подтверждённая причина №1 — «Зомби отображаются только тенями» / смещение и уход модели под землю
- **Где:** `app/src/main/assets/scripts/core/ExternalAssetLoader.gd` (`_accum_aabb`, `_wrap_normalized`) + иерархия `app/src/main/assets/models/external/ghoul_animation.glb`.
- **Доказательство (бинарный разбор GLB + расчёт матриц):**
  - В `app/src/main/assets/models/external/ghoul_animation.glb` (`753588` байт, SHA-256 `d351ad04ed5c58c2b2af0040c150e3bfb1cf7c7cc9524d36ae5a0c3107c3e921`, идентичен `Assets_Original/drive/ghoul_animation.glb`):
    - `Node[4] Enemy2`: `t = [-36.240, 6.281, -14.083]`
    - `Node[5] GhoulNPC`: `t = [2.305, -1.178, 3.781]`, `r = [0, -0.7549, 0, 0.6559]` (`~-98°` по Y)
    - `Node[6] Object_6`: глобальная позиция `[-33.935, 5.103, -10.302]`
    - `Node[7] _rootJoint` (корень `Skeleton3D`, `94` кости, `54` используемых кости, `0` вершин с нулевым весом) и `Node[9] Object_9` (`mesh=0, skin=0`).
    - Сырые вершины `POSITION` (`3138` вершин) уже находятся в пространстве `bind pose`: `[-34.372, 5.102, -10.903] -> [-33.736, 7.254, -9.784]` (высота `2.152 м`).
    - Фактический `bind pose` со скиннингом в пространстве `Object_6`: `[-0.37, -0.01, -0.20] -> [0.34, 2.09, 0.29]` (в глобальном пространстве `inst`: `[-34.21, 5.09, -10.69] -> [-33.71, 7.19, -9.98]`, высота `2.10 м`).
  - Старый `ExternalAssetLoader._accum_aabb()` умножал `mi.mesh.get_aabb()` на `cur_xf = N[4] * N[5]` **даже для скиннинговых мешей (`mi.skin != null`)**, получая **дважды трансформированный и повёрнутый AABB**: `[-19.54, 10.21, -42.97] -> [-18.34, 12.36, -42.18]`.
  - `_wrap_normalized()` затем сдвигал `inst.position` на `[+16.28, -8.78, +36.61]` (при `sc = 1.85 / 2.1519 = 0.8597`), из-за чего ступни модели оказывались в точке **`[-12.91, -4.40, +27.72]`** относительно пивота: **~30.6 м в стороне и 4.4 м ПОД ЗЕМЛЁЙ**.
  - При этом контактная овальная тень (`EffectsPool.update_blob_shadow`, `ZombieAnimation.gd:240`) рисовалась в реальной точке `(zpos.x, 0.055, zpos.z)` — отсюда видимые тени без модели (и/или отдельные модели, появляющиеся далеко от своей тени).
- **Минимальное исправление:** рассчитывать реальный AABB скиннинговых мешей по `Skeleton3D.get_bone_global_rest()` + `Skin.get_bind_pose()` и вершинам меша (выполняется **один раз** при старте, результат кэшируется в `AssetRegistry`); для скиннинговых `MeshInstance3D` также добавлен безопасный `extra_cull_margin = maxf(mi.extra_cull_margin, 2.5)` против ложного frustum-culling при анимации.

### 1.2. Подтверждённая причина №2 — небезопасное `Node.duplicate()` для скиннингового прототипа (риск T-позы и потери привязок)
- **Где:** `app/src/main/assets/scripts/core/AssetRegistry.gd` (`get_glb_entry`) и `app/src/main/assets/scripts/core/ExternalAssetLoader.gd` (`instantiate_rigged_cached`).
- **Доказательство:** `AssetRegistry.get_glb_entry()` загружал `PackedScene`, один раз вызывал `instantiate()` в отвязанный от дерева `root`, **отбрасывал ссылку на `PackedScene`**, а `ExternalAssetLoader.instantiate_rigged_cached()` создавал `32+` копий через `proto.duplicate(Node.DUPLICATE_SIGNALS | Node.DUPLICATE_GROUPS | Node.DUPLICATE_SCRIPTS)` на узле вне дерева сцены.
- **Проявление на Android:** в Godot 4.x `Node.duplicate()` для иерархии вне дерева (`Skeleton3D` + скиннинговый `MeshInstance3D` + `AnimationPlayer`) может ломать или рассинхронизировать `MeshInstance3D.skeleton`, `Skin` и `AnimationPlayer.root_node`, приводя к T-позе / неработающей анимации у части экземпляров.
- **Минимальное исправление:** кэшировать загруженный `PackedScene` в `AssetRegistry._glb_packed_cache` и предпочитать `packed.instantiate()` в `instantiate_rigged_cached()` (с fallback на `proto.duplicate()` только для неимпортированного runtime GLTF), плюс проверка/восстановление `mi.skeleton` через `_ensure_rigged_bindings()`.

### 1.3. Подтверждённая причина №3 — нестабильный запуск анимаций и отсутствие клипа `attack`
- **Где:** `app/src/main/assets/scripts/zombies/ZombieAnimation.gd` (`init_pool`, `ensure_boss_visual`, `update_tier0_pool`).
- **Доказательство:**
  - В `ghoul_animation.glb` реально присутствуют **4 анимации**:
    - `idle` (`2.967 с`, `84` канала, `17` движущихся ротационных треков)
    - `walk` (`1.367 с`, `84` канала, `19` движущихся ротационных треков)
    - `run` (`1.033 с`, `84` канала, `19` движущихся ротационных треков)
    - `shoot` (`0.933 с`, `84` канала, `48` движущихся ротационных треков)
  - Клипа **`attack`** в модели **НЕТ**, хотя `ZombieAnimation.gd:77,232` проверял именно `"attack"`.
  - Все `50` целевых узлов во всех `4` анимациях на `100%` входят в `Skin[0]` (нет «битых» путей, дубликатов имён костей или спецсимволов `:/.@%`).
  - В `update_tier0_pool()` (бывшие строки `234–236`) проверялось только `cur_anim != want_anim` — **без** проверки `not ap.is_playing()` и `String(ap.current_animation) != want_anim`. Если `AnimationPlayer` останавливался или слот переназначался с тем же `want_anim`, анимация оставалась на паузе/последнем кадре.
  - В `init_pool()` не выставлялись явно `ap.active = true` и `ap.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_IDLE`, а `"cur_anim": "walk"` записывался даже если `ap == null`.
- **Минимальное исправление:** выставлены `ap.active = true` и `callback_mode_process`, `seek` ограничен по `w_anim.length`, добавлена проверка `(not ap.is_playing()) or (String(ap.current_animation) != want_anim)`, `cur_anim` сбрасывается при очистке слота, а для `anim_intent == "attack"` при отсутствии `"attack"` используется реальный клип модели `"shoot"` (без создания фиктивных анимаций).

### 1.4. Подтверждённая причина №4 — тени остаются после очистки сцены / миссии
- **Где:** `app/src/main/assets/scripts/zombies/ZombieAnimation.gd` (`clear_boss`) и `app/src/main/assets/scripts/zombies/ZombieSystem.gd` (`clear_all`, `tick`).
- **Доказательство:** `clear_boss()` скрывал ноды `_ghoul_pool[s]["node"]` и сбрасывал `_slot_to_zidx[s] = -1`, но **не вызывал** `clear_blob_shadow(BOSS_BLOB_SLOT)` и `clear_blob_shadow(BLOB_SLOT_START + s)`. После `clear_all()` (смена/перезапуск миссии, выход в меню) старые овальные контактные тени оставались лежать в `EffectsPool._blob_mmi` до перезаписи слотов.
- **Минимальное исправление:** в `clear_boss(effects: Node = null)` добавлена очистка теней босса и всех слотов пула (с сохранением обратной совместимости); `ZombieSystem` запоминает `_last_effects` в `tick()` и передаёт его в `clear_boss(_last_effects)`. *(Примечание: при обычном убийстве или выходе за `EXIT_DIST2` очистка тени уже выполняется в `update_tier0_pool()`.)*

### 1.5. Что выяснено по текстурам и материалам (причина №2 НЕ подтверждена в исходном GLB)
- В `app/src/main/assets/models/external/ghoul_animation.glb`:
  - `extensionsUsed = None`, `extensionsRequired = None`.
  - Материал `ghoulD`: `doubleSided: true`, `metallicFactor: 0.0`, `roughnessFactor: 0.958`, `baseColorTexture: index 0`.
  - Встроенная текстура `Img[0]`: `image/png`, `bufferView: 9`, `33822` байт, **`256×256` RGB 8-bit (`color_type=2`)**, **все CRC валидны** (`BAD_CRC: []`, `EXACT_END: True`), средние значения цвета `(113.8, 90.8, 91.6)`.
  - `TEXCOORD_0`: `3138` значений, валидный диапазон `[0.004..0.996]`.
- **Важное наблюдение:**
  1. У `app/src/main/assets/models/external/ghoul_animation.glb` **нет сохранённого `.import`-файла** в репозитории (в `models/` он есть только у `btr80a.glb`), поэтому CI импортирует его со стандартными настройками Godot 4.8 (`ETC2/ASTC`).
  2. Зомиби **Tier 1** (`> 36 м` или сверх лимита пула `16/24/32`) в `ZombieSystem.gd:45–60` **намеренно** рисуются процедурным низкополигональным силуэтом без текстуры (только vertex color). Поскольку из-за дефекта №1 модели **Tier 0** уезжали под землю на `-4.4 м` и на `30+ м` вбок, в кадре могли оставаться преимущественно бестекстурные силуэты Tier 1 и одиночные тени.
- **Предупреждение по `Assets_Optimized/ghoul_animation.glb`:** эта оптимизированная копия **повреждена** (`Node[1]` масштабирован на `0.01`, но `inverseBindMatrices` не обновлены — расхождение `err_rel_n6 = 3.0`). В игре сейчас используется **исправный оригинал** (`app/src/main/assets/models/external/ghoul_animation.glb`, `753588` Б). Не заменяйте его файлом из `Assets_Optimized/`!

---

## 2. Изменённые файлы

| Файл | Строк | Назначение правки |
|---|---:|---|
| `app/src/main/assets/scripts/core/AssetRegistry.gd` | 130 | Кэш `PackedScene` (`_glb_packed_cache`) для безопасного повторного инстанцирования |
| `app/src/main/assets/scripts/core/ExternalAssetLoader.gd` | 287 | `PackedScene.instantiate()` вместо `Node.duplicate()`, `_ensure_rigged_bindings()`, `extra_cull_margin = 2.5`, точный `_accum_skinned_aabb()` |
| `app/src/main/assets/scripts/zombies/ZombieAnimation.gd` | 259 | `ap.active`, `callback_mode_process`, рестарт при остановке, маппинг `attack -> shoot`, очистка теней в `clear_boss(effects)` |
| `app/src/main/assets/scripts/zombies/ZombieSystem.gd` | 364 | Передача `_last_effects` в `_anim.clear_boss(_last_effects)` при `clear_all()` |

Неизменённые запрещённые файлы: `MissionController.gd`, `CivilianRescueGroup.gd`, `PlayerVehicle.gd`, `.github/workflows/android-ci.yml`, `app/src/main/assets/models/external/ghoul_animation.glb`.

---

## 3. Исправления (краткая сводка)

1. **`ExternalAssetLoader.gd`:**
   - Устранено двойное преобразование `AABB` скиннинговых мешей (`_accum_skinned_aabb`), из-за которого `ghoul_animation.glb` сдвигался на `(-12.91, -4.40, +27.72)` относительно своей тени.
   - Для скиннинговых `MeshInstance3D` добавлена проверка/восстановление `NodePath` к `Skeleton3D` и `extra_cull_margin = maxf(mi.extra_cull_margin, 2.5)`.
   - `instantiate_rigged_cached()` теперь вызывает `packed.instantiate()` из кэшированного `PackedScene`, используя `proto.duplicate()` лишь как fallback при отсутствии `.import`.
2. **`AssetRegistry.gd`:**
   - Кэшируется исходный `PackedScene` (`meta["packed"]`), корректно очищается в `clear_caches()`.
3. **`ZombieAnimation.gd`:**
   - Явно включаются `ap.active = true` и `AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_IDLE` (в `init_pool` и `ensure_boss_visual`).
   - `seek` ограничен реальной длиной клипа (`clampf(w_len * 0.9, 0.1, 0.8)`).
   - `update_tier0_pool` перезапускает анимацию не только при смене `cur_anim`, но и если `not ap.is_playing()` или `String(ap.current_animation) != want_anim`.
   - При отсутствии `"attack"` используется существующий клип `"shoot"`.
   - `clear_boss(effects: Node = null)` очищает тени `BOSS_BLOB_SLOT` и `BLOB_SLOT_START + s` и сбрасывает `cur_anim = ""`.
4. **`ZombieSystem.gd`:**
   - Сохраняет `_last_effects` в `tick()` и передаёт его в `_anim.clear_boss(_last_effects)` в `clear_all()`.

---

## 4. Результаты проверок

- **Статическая проверка GDScript (Python-аудит после правок):**
  - Всего файлов `.gd`: **72**
  - Дубликатов `class_name`: **0**
  - Отсутствующих `preload(...)` и циклов: **0**
  - Пробельных отступов и несбалансированных скобок в 4 изменённых файлах: **0**
  - Несуществующих `res://` путей в 4 изменённых файлах: **0**
  - Совместимость вызовов `clear_boss()`: **OK** (`ZombieAnimation.gd:97`, `ZombieSystem.gd:87`)
- **Проверка исходного GLB (`app/src/main/assets/models/external/ghoul_animation.glb`):**
  - Целостность подтверждена: `753588` байт, SHA-256 `d351ad04ed5c58c2b2af0040c150e3bfb1cf7c7cc9524d36ae5a0c3107c3e921` (**не изменён**).
  - Скин: `94` кости (`54` с весами, `0` нулевых весов, `max_joint_idx = 68 < 94`), все `50` анимированных узлов входят в скин.
  - Материал и PNG: `256×256` RGB, CRC валидны, UV в `[0.004..0.996]`.
  - Анимации: `idle` (`2.967s`), `walk` (`1.367s`), `run` (`1.033s`), `shoot` (`0.933s`).
- **Godot 4.8 headless import:** **НЕДОСТУПЕН** в этой среде (`NO_GODOT_IN_PATH`, каталог `tools/godot/` отсутствует).
- **Проверка Android export / APK:** локально не запускалась (проверяется через CI после отдельной синхронизации); в `app/build.gradle.kts` `ignoreAssetsPattern` не исключает `.glb` или `.godot/imported/`.
- **Запуск на Samsung Galaxy Z Fold4:** **НЕ ВЫПОЛНЯЛСЯ** (устройство и ADB недоступны).

---

## 5. Непроверенные гипотезы

1. **Декодирование встроенного PNG / `ETC2/ASTC` текстуры `ghoul_animation.glb` на `Adreno 730` под `GL Compatibility`:** из-за отсутствия локального Godot 4.8 и файла `ghoul_animation.glb.import` нельзя подтвердить без реального CI-импорта и теста на Fold4, не возникает ли проблема с текстурированием при стандартном импорте glTF в Godot 4.8.
2. **Визуальная уместность клипа `shoot` в роли ближней атаки (`attack`):** клип проверен структурно (48 анимированных костей рук/корпуса/ног), но не просматривался визуально в редакторе или на устройстве.
3. **Фактическое поведение `Skeleton3D.get_bone_global_rest()` и `surface_get_arrays()` на `PackedScene` вне дерева в Godot 4.8:** ожидаемо работает по API Godot 4, но требует подтверждения первым запуском в Godot 4.8 (при неожиданном возврате сработает безопасный fallback на `mi.mesh.get_aabb()` без двойной трансформации).
4. **Возможный вылет миссии 2 (`village_evac`) при одновременной активации 24–32 `ghoul_animation.glb`:** данный этап не менял лимит пула и не подтверждает исправление вылета `village_evac`.

---

## 6. Что требует реального теста на Galaxy Z Fold4

После публикации изменений и сборки новой ARM64 APK через CI:
1. Убедиться, что ближние зомби (`< 36 м`) стоят **точно над своими контактными тенями**, на уровне земли (`y = 0`), без ухода под землю и без смещения на десятки метров.
2. Проверить наличие текстуры (красновато-серая плоть) у **Tier 0** зомби и босса.
3. Проверить отсутствие **T-позы** при спавне, при входе/выходе зомби из радиуса `36–44 м` и после перезапуска миссии.
4. Проверить плавное воспроизведение `idle`, `walk`, `run` и визуальный вид клипа `shoot` при атаке.
5. Проверить отсутствие «остаточных» теней после перезапуска миссии / возврата в меню / смерти босса.
6. Зафиксировать FPS, стабильность и отсутствие ошибок шейдеров/текстур в `logcat`:
   ```bash
   adb logcat -v time | grep -E "godot|Godot|AssetRegistry|DIAG\]\[M2|GLES|Adreno|FATAL"
   ```

**Работа остановлена после создания отчёта PHASE 1.3.1. `commit`/`push` не выполнялись. Ожидаю следующего задания перед PHASE 1.3.2.**

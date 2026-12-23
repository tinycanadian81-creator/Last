# План устранения дублирования ассетов и staging для GitHub Actions (LAST TANK)

**Статус:** только проектирование и dry-run проверка.  
**Ограничения соблюдены:** ни один существующий ассет, скрипт, сцена, `.gitignore` или Gradle-файл не удалён, не перемещён и не изменён; APK не пересобирался; GitHub / коммиты / push не выполнялись.  
**Исходная база:** `ASSET_DUPLICATE_AUDIT.md` + прямая проверка зависимостей в GDScript, `qa_manifest.json` и расчёт текущего объёма Git с учётом `.gitignore` и `core.quotepath=false`.

---

## 1. Краткий итог и статус проверки

- **Фактический каталог QA Lab:** `qa_android_lab/app/src/main/assets/qa_assets/` (пути `qa_android_lab/qa_assets/` в проекте нет).
- **Текущий размер будущего Git-репозитория** (с текущим `.gitignore`): **`577` файлов / `923,628,094 B` (`880.84 MiB`)**. Файлов `>= 95 MiB` (риск лимита GitHub 100 MB) — **`0`**.
- **Dry-run тест staging (выполнен в `/tmp/qa_staging_dryrun`, затем удалён):** **`staged=98 missing=0 sha_mismatches=0`**. Все `98` GLB-ресурсов QA Lab побайтно воспроизведены из канонических источников без единого расхождения SHA-256.
- **Рекомендуемый вариант (полная воспроизводимость основной игры и QA Lab прямо из Git, без внешних скачиваний):**
  - **Вариант 1A (с сохранением 3 файлов `PURE_3` для нулевой файловой связи QA Lab ↔ `app/` и работы PC-вьюера без правок):** **`443` файла / `430.50 MiB`** (экономия **`450.34 MiB` / `-51.1%`**).
  - **Вариант 1B (минимум без внешних загрузок, 3 оригинала читаются staging-скриптом из `app/src/main/assets/models/`):** **`440` файлов / `415.88 MiB`** (экономия **`464.96 MiB` / `-52.8%`**).
  - **Вариант 2 (максимальное облегчение Git — с выносом 15 оригинальных Drive GLB в Git LFS или внешнее хранилище):** **`425` файлов / `228.85 MiB`** (экономия **`651.99 MiB` / `-74.0%`**).

### Границы текущей проверки (что НЕ проверялось)
- Физическая пересборка APK основной игры и QA Lab **не запускалась**.
- Workflow GitHub Actions **не создан и не выполнялся**.
- Предложенный скрипт `tools/qa_staging/stage_qa_assets.py` **ещё не добавлен** в репозиторий (на этом этапе выполнено только проектирование и dry-run в `/tmp/`).
- Полноценный повторный SHA-256 аудит не проводился; использованы данные `ASSET_DUPLICATE_AUDIT.md` и точечная сверка SHA-256 в dry-run.

---

## 2. Реальные зависимости всех проверенных каталогов

| Каталог | Файлов | Размер | Кто реально читает | Роль в сборке |
|---|---:|---:|---|---|
| `app/src/main/assets/` | 126* | 20.90 MiB* | Основная игра (`Main.tscn`, `WorldBuilder.gd`, игровые сцены/скрипты; `15` активных `res://models\|textures/` ссылок). `AssetRegistry.gd` — универсальный загрузчик без захардкоженных путей | **Полностью автономная основная игра.** Не зависит от `qa_android_lab/` и `Assets_*` |
| `qa_android_lab/app/src/main/assets/qa_assets/` | 99 (98 GLB + `qa_manifest.json`) | 390.33 MiB | `VisualQALab.gd:9` читает `res://qa_assets/qa_manifest.json` (`fallback: user://qa_assets/qa_manifest.json`, строка 146) | **Целевой каталог staging.** `98` GLB — 100% копии файлов из других папок |
| `Assets_Original/` | 34 | **212.32 MiB** (`222,633,823 B`) | PC-скрипт `app/src/main/assets/scripts/qa/AssetQAController.gd:16–33` (`orig` для 18 моделей) + источник `orig/` для QA Lab | `drive/`: `19` файлов (`193.43 MiB`); `local_models/`: `7` файлов (`18.32 MiB`); `local_textures/`: `8` файлов (`0.57 MiB`) |
| `Assets_Optimized/` | 18 | 44.78 MiB | `AssetQAController.gd:16–33, 240` (`_lod == 0`) + источник `opt/` и `lods[0]` для QA Lab | **Канонический источник `opt/*.glb` и `LOD0`** для обеих QA-утилит |
| `Assets_LOD/` | 72 | 171.28 MiB | `AssetQAController.gd:239` (только **`_lod > 0`**, т.е. `LOD1–LOD3`) + источник `lod/*_lod{1..3}.glb` для QA Lab | **`*_LOD0.glb` (18 шт., `44.78 MiB`) не читаются ни одной сценой** |
| `Assets_Optimized_UVFixed/` | 10 | 21.96 MiB | Источник `uvfixed/` для QA Lab (`traffic_light`, `zombie` + `LOD1–LOD3`) | **`lods/*/*_LOD0.glb` (2 шт., `4.57 MiB`) не читаются** — в `qa_manifest.json` `uvfixed_lods[0]` уже указывает на `uvfixed/<id>.glb` |
| `Assets_Textures/` | 9 | 1.87 MiB | Источник POT-текстур для Android | Совпадения по SHA-256 с активными текстурами основной игры следует сохранить отдельно как эталон оптимизированных текстур (объём минимальный — `1.87 MiB`) |

*\*В составе всего каталога `app/` в Git попадают `163` файла (`22.82 MiB`, включая Gradle/Kotlin обёртку).*

> **Примечание к расхождению цифр при раннем подсчёте:** в `ASSET_DUPLICATE_AUDIT.md` объём `Assets_Original/` указан верно (`212.32 MiB`, `34` файла). При использовании `git ls-files` без `-c core.quotepath=false` 5 файлов с кириллическими именами в `Assets_Original/drive/` (`Дома поселок__*.glb` и `Техника__*.glb`, суммарно `31.31 MiB`) экранируются в кавычках, что визуально занижало оценку до `181.01 MiB`. Ниже все расчёты выполнены с `-c core.quotepath=false -z` (`MISSING_PATHS=0`).

---

## 3. Оценка безопасности исключения по категориям

### 3.1. `qa_android_lab/app/src/main/assets/qa_assets/**/*.glb` (`98` файлов, **`390.32 MiB`**)
- **Вердикт: БЕЗОПАСНО исключить из Git** при наличии staging-скрипта.
- **Обязательно оставить в Git:** `qa_android_lab/app/src/main/assets/qa_assets/qa_manifest.json` и `.gdignore` (если есть в каталоге), а также все скрипты/сцены/Gradle-файлы `qa_android_lab/`.
- **Обоснование:** каждый из 98 GLB побайтно воспроизведён в dry-run (`sha_mismatches=0`) с сохранением ASCII-имён, требуемых Godot и Android AAPT.

### 3.2. `Assets_LOD/*/*_LOD0.glb` (`18` файлов, **`44.78 MiB`**) и `Assets_Optimized_UVFixed/lods/*/*_LOD0.glb` (`2` файла, **`4.57 MiB`**)
- **Вердикт: БЕЗОПАСНО исключить из Git** (правило «не исключать `LOD0`, если он нужен для переключения LOD» **проверено по коду**).
- **Доказательства по коду:**
  1. **Android QA Lab (`VisualQALab.gd:228–234`):** берёт путь строго из `qa_manifest.json`. Во всех 18 записях `lods[0]` равен `res://qa_assets/opt/<id>.glb`, а для `zombie` и `traffic_light` `uvfixed_lods[0]` равен `res://qa_assets/uvfixed/<id>.glb`. Отдельных `*_lod0.glb` в `qa_assets/` нет.
  2. **PC QA-вьюер (`AssetQAController.gd:239–242`):**
     ```gdscript
     var lod_rel := "Assets_LOD/%s/%s_LOD%d.glb" % [item["id"], item["id"], _lod]
     var opt_path := _resolve_path(lod_rel if _lod > 0 else String(item["opt"]))
     ```
     При `_lod == 0` скрипт **всегда** загружает `Assets_Optimized/<id>.glb`, а не `Assets_LOD/<id>/<id>_LOD0.glb`.
  3. **Совпадение содержимого:** в `ASSET_DUPLICATE_AUDIT.md` все 18 `Assets_LOD/*/*_LOD0.glb` имеют идентичный SHA-256 с соответствующими `Assets_Optimized/<id>.glb`, а 2 `Assets_Optimized_UVFixed/lods/*/*_LOD0.glb` — с `Assets_Optimized_UVFixed/<id>.glb`.
- **Вывод:** `LOD0` для переключения уровней полностью сохраняется за счёт `Assets_Optimized/` и `Assets_Optimized_UVFixed/` (`LOD1–LOD3` остаются нетронутыми).

### 3.3. Пересечения `Assets_Original/` ↔ `app/src/main/assets/` (`19.69 MiB`)
- `Assets_Original/local_models/` (`7` файлов, `18.32 MiB`) и `Assets_Original/local_textures/` (`8` файлов, `0.57 MiB`) = **`18.89 MiB`**.
- `Assets_Original/drive/ghoul_animation.glb` (`0.72 MiB`) + `Assets_Original/drive/russian_city_fence.glb` (`0.08 MiB`) = **`0.80 MiB`**.
- **Вердикт: УСЛОВНО безопасно (зависит от PC `AssetQAController.gd` и требования строгой файловой независимости QA Lab).**
  - Для **основной игры** все активные файлы лежат внутри `app/src/main/assets/` — она не зависит от `Assets_Original/`.
  - Для **Android QA Lab** `ghoul_animation.glb`, `russian_city_fence.glb` и `btr80a.glb` побайтно совпадают с файлами в `app/src/main/assets/models/`.
  - **ВАЖНЫЙ НЮАНС (PC `AssetQAController.gd`):**
    - Строка `16` указывает на `Assets_Original/local_models/btr80a.glb`.
    - Строка `21` указывает на `Assets_Original/drive/ghoul_animation.glb`.
    - Строка `33` указывает на `Assets_Original/drive/russian_city_fence.glb`.
    - Если удалить эти 3 файла из Git без правки `AssetQAController.gd` (на этом этапе правка запрещена), PC-вьюер потеряет 3 `orig`-пути (Android QA Lab и основная игра не пострадают).
- **Два чистых решения:**
  - **Вариант 1A (рекомендуемый):** оставить эти **3 файла** (`PURE_3`, всего **`14.62 MiB`**) в Git (`Assets_Original/local_models/btr80a.glb`, `Assets_Original/drive/ghoul_animation.glb`, `Assets_Original/drive/russian_city_fence.glb`). Тогда QA Lab вообще не читает каталог `app/`, а PC `AssetQAController.gd` работает без единой правки.
  - **Вариант 1B (максимум без внешних загрузок):** исключить все `17` файлов (`19.69 MiB`), а в будущем обновить 3 пути в `AssetQAController.gd` и позволить `stage_qa_assets.py` копировать эти 3 оригинала из `app/src/main/assets/models/` (связь только на уровне файлового копирования, без Gradle-зависимостей).

### 3.4. Неиспользуемые файлы в `Assets_Original/drive/` (`2` файла, **`5.59 MiB`**)
- `realistic-fire-flames-checkered-transparent-background-burn-hot-heat-flame-wildfire-energy-vector-il.zip` (`5.17 MiB`).
- `shopping_mall (1).glb` (`0.42 MiB`).
- **Вердикт: БЕЗОПАСНО исключить безусловно.** Не упоминаются ни в одном скрипте, сцене, `qa_manifest.json` или конфигурации сборки.

### 3.5. `15` уникальных оригиналов в `Assets_Original/drive/` (**`187.04 MiB`**)
- **Вердикт: НЕ исключать из Git без внешнего источника (Git LFS / release asset / Drive mirror).**
- Нужны для сборки `orig/` в QA Lab (сравнение «до/после оптимизации») и для PC `AssetQAController.gd`.
- По отдельности все файлы `< 31 MiB` (крупнейший — `little_shop.glb`, `30.53 MiB`), поэтому обычный GitHub принимает их без ошибок, но для ускорения клонов в будущем можно перенести `Assets_Original/drive/*.glb` в **Git LFS** (вариант 2).

---

## 4. Архитектура staging-механизма для QA Lab

### 4.1. Принцип
- Каждая модель хранится **ровно в одном каноническом месте** в Git.
- Перед сборкой QA Lab (локально или в GitHub Actions) запускается один детерминированный скрипт: **`tools/qa_staging/stage_qa_assets.py`**.
- Скрипт **не трогает** `app/` (в варианте 1A) и не изменяет исходники; он создаёт сгенерированные копии внутри `qa_android_lab/app/src/main/assets/qa_assets/{orig,opt,lod,uvfixed}/` с ASCII-именами и проверяет соответствие `qa_manifest.json` (ровно `98` GLB).
- Для **основной игры** staging-шаг **не нужен**: `app/` собирается напрямую из чистого клона GitHub.

### 4.2. Предлагаемая структура и режимы `tools/qa_staging/stage_qa_assets.py`
- Читает `qa_android_lab/app/src/main/assets/qa_assets/qa_manifest.json` + явный словарь `ORIG_MAP` (18 моделей — см. раздел 5).
- Режимы работы:
  - `python3 tools/qa_staging/stage_qa_assets.py` — копирует все 98 GLB в `qa_android_lab/app/src/main/assets/qa_assets/` (только если файл отсутствует или отличается по размеру/SHA-256), создаёт недостающие подпапки и сохраняет `qa_manifest.json` и `.gdignore`.
  - `python3 tools/qa_staging/stage_qa_assets.py --check` — только чтение: проверяет наличие всех 98 файлов, отсутствие лишних GLB и совпадение SHA-256 с каноническими источниками.
  - `python3 tools/qa_staging/stage_qa_assets.py --clean` — удаляет только сгенерированные `*.glb` в `qa_assets/{orig,opt,lod,uvfixed}/`, не затрагивая `qa_manifest.json` и `.gdignore`.
- Сохраняет точные `res://qa_assets/...` пути для Godot и не меняет `.gd` / `.tscn` / `project.godot`.
- Опциональный режим `--fallback-app-models` (для варианта 1B): если `PURE_3` исключены из `Assets_Original/`, берёт `btr80a.glb`, `ghoul_animation.glb`, `russian_city_fence.glb` из `app/src/main/assets/models/`.

### 4.3. Проверка автономности
| Сборка | Зависит от `qa_android_lab/`? | Зависит от `app/`? | Нужен staging? | Работает из чистого клона GitHub? |
|---|---|---|---|---|
| Основная игра (`:app:assembleDebug`) | **Нет** | — | **Нет** | **Да** |
| QA Lab (`-p qa_android_lab :app:assembleDebug`) — Вариант 1A | — | **Нет** (ни Gradle, ни файлы) | **Да** (1 команда) | **Да** |
| QA Lab (`-p qa_android_lab :app:assembleDebug`) — Вариант 1B | — | Только 3 `orig`-файла при staging (Gradle-зависимости нет) | **Да** (1 команда) | **Да** |

---

## 5. Полная таблица маппинга (все 18 моделей)

Общие правила для всех 18 моделей:
- `opt/<id>.glb` ← `Assets_Optimized/<id>.glb` (потребители: `VisualQALab.gd` через `lods[0]`, `AssetQAController.gd:240` при `_lod == 0`).
- `lod/<id>_lod{1..3}.glb` ← `Assets_LOD/<id>/<id>_LOD{1..3}.glb` (потребители: `VisualQALab.gd` через `lods[1..3]`, `AssetQAController.gd:239` при `_lod > 0`).
- `uvfixed/<id>.glb` и `uvfixed/<id>_lod{1..3}.glb` (только для `zombie` и `traffic_light`) ← `Assets_Optimized_UVFixed/<id>.glb` и `Assets_Optimized_UVFixed/lods/<id>/<id>_LOD{1..3}.glb` (потребитель: `VisualQALab.gd` через `uvfixed_lods[0..3]`).

| # | `id` | Канонический `orig` источник (Вариант 1A) | Целевой путь staging в `qa_assets/` | UVFixed | Статус `orig` для Git |
|---:|---|---|---|---|---|
| 1 | `btr80a` | `Assets_Original/local_models/btr80a.glb` *(1B: `app/src/main/assets/models/vehicles/btr80a/btr80a.glb`)* | `orig/btr80a.glb`, `opt/`, `lod/…_lod1..3` | Нет | Оставить в 1A (`PURE_3`) / исключить в 1B |
| 2 | `gaz_tigr_free` | `Assets_Original/drive/Техника__gaz_tigr_free.glb` | `orig/gaz_tigr_free.glb`, `opt/`, `lod/…_lod1..3` | Нет | Хранить (или Git LFS в вар. 2) |
| 3 | `vehicle_63bf527a` | `Assets_Original/drive/Техника__63bf527a2a834d99b0a1f29994be2f9d.glb` | `orig/vehicle_63bf527a.glb`, `opt/`, `lod/…_lod1..3` | Нет | Хранить (или Git LFS в вар. 2) |
| 4 | `sedan1` | `Assets_Original/drive/abandoned_generic_sedan_1_-_game_ready.glb` | `orig/sedan1.glb`, `opt/`, `lod/…_lod1..3` | Нет | Хранить (или Git LFS в вар. 2) |
| 5 | `sedan2` | `Assets_Original/drive/abandoned_generic_sedan_2_-_game_ready.glb` | `orig/sedan2.glb`, `opt/`, `lod/…_lod1..3` | Нет | Хранить (или Git LFS в вар. 2) |
| 6 | `ghoul_animation` | `Assets_Original/drive/ghoul_animation.glb` *(1B: `app/src/main/assets/models/external/ghoul_animation.glb`)* | `orig/ghoul_animation.glb`, `opt/`, `lod/…_lod1..3` | Нет | Оставить в 1A (`PURE_3`) / исключить в 1B |
| 7 | `zombie` | `Assets_Original/drive/zombie.glb` | `orig/zombie.glb`, `opt/`, `lod/…_lod1..3` | **Да** (4 GLB) | Хранить (или Git LFS в вар. 2) |
| 8 | `polyart_zombies_pack` | `Assets_Original/drive/polyart_zombies_with_animations_free_pack.glb` | `orig/polyart_zombies_pack.glb`, `opt/`, `lod/…_lod1..3` | Нет | Хранить (или Git LFS в вар. 2) |
| 9 | `country_house` | `Assets_Original/drive/Дома поселок__country_house.glb` | `orig/country_house.glb`, `opt/`, `lod/…_lod1..3` | Нет | Хранить (или Git LFS в вар. 2) |
| 10 | `house` | `Assets_Original/drive/Дома поселок__house.glb` | `orig/house.glb`, `opt/`, `lod/…_lod1..3` | Нет | Хранить (или Git LFS в вар. 2) |
| 11 | `russian_village_house` | `Assets_Original/drive/Дома поселок__russian_village_house.glb` | `orig/russian_village_house.glb`, `opt/`, `lod/…_lod1..3` | Нет | Хранить (или Git LFS в вар. 2) |
| 12 | `little_shop` | `Assets_Original/drive/little_shop.glb` | `orig/little_shop.glb`, `opt/`, `lod/…_lod1..3` | Нет | Хранить (или Git LFS в вар. 2) |
| 13 | `shopping_mall` | `Assets_Original/drive/shopping_mall.glb` | `orig/shopping_mall.glb`, `opt/`, `lod/…_lod1..3` | Нет | Хранить (или Git LFS в вар. 2) |
| 14 | `the_gray_house` | `Assets_Original/drive/the_house_in_which..._the_gray_house.glb` | `orig/the_gray_house.glb`, `opt/`, `lod/…_lod1..3` | Нет | Хранить (или Git LFS в вар. 2) |
| 15 | `military_base_2` | `Assets_Original/drive/military_base_2_-_truck_masters_india_simulator.glb` | `orig/military_base_2.glb`, `opt/`, `lod/…_lod1..3` | Нет | Хранить (или Git LFS в вар. 2) |
| 16 | `russian_roads_pack` | `Assets_Original/drive/large_modular_pack_of_russian_roads.glb` | `orig/russian_roads_pack.glb`, `opt/`, `lod/…_lod1..3` | Нет | Хранить (или Git LFS в вар. 2) |
| 17 | `traffic_light` | `Assets_Original/drive/traffic_light.glb` | `orig/traffic_light.glb`, `opt/`, `lod/…_lod1..3` | **Да** (4 GLB) | Хранить (или Git LFS в вар. 2) |
| 18 | `russian_city_fence` | `Assets_Original/drive/russian_city_fence.glb` *(1B: `app/src/main/assets/models/external/russian_city_fence.glb`)* | `orig/russian_city_fence.glb`, `opt/`, `lod/…_lod1..3` | Нет | Оставить в 1A (`PURE_3`) / исключить в 1B |

*Проверка количества файлов QA Lab:* `18 (orig) + 18 (opt) + 54 (lod1–3) + 8 (uvfixed + uvfixed lod1–3) = 98 GLB`.

---

## 6. Точный расчёт размера Git-репозитория

Замер выполнен через `git -c core.quotepath=false ls-files -z --others --exclude-standard` с текущим `.gitignore` (`MISSING_PATHS=0`).

### 6.1. Текущее состояние (без оптимизации ассетов)
- Всего в Git: **`577` файлов / `923,628,094 B` (`880.84 MiB`)**, файлов `>= 95 MiB`: **`0`**.
- Основные каталоги:
  - `qa_android_lab/`: `129` файлов, `391.90 MiB` (`qa_assets/*.glb` = `390.32 MiB`)
  - `Assets_Original/`: `34` файла, `212.32 MiB`
  - `Assets_LOD/`: `72` файла, `171.28 MiB`
  - `Assets_Optimized/`: `18` файлов, `44.78 MiB`
  - `app/`: `163` файла, `22.82 MiB`
  - `Assets_Optimized_UVFixed/`: `10` файлов, `21.96 MiB`
  - `public/`: `27` файлов, `12.34 MiB`
  - `Assets_Textures/`: `9` файлов, `1.87 MiB`
  - `src/`, корень, `Reports/`, `tools/`, `gradle/`, `apk/` (метаданные): `115` файлов, `1.56 MiB`

### 6.2. Категории экономии
| Уровень | Что исключается из Git | Файлов | Экономия (байты) | Экономия (MiB) |
|---|---|---:|---:|---:|
| **A** | `qa_android_lab/app/src/main/assets/qa_assets/**/*.glb` | 98 | 409,278,776 | **390.32 MiB** |
| **B** | `Assets_LOD/*/*_LOD0.glb` | 18 | 46,954,464 | **44.78 MiB** |
| **B_UV** | `Assets_Optimized_UVFixed/lods/*/*_LOD0.glb` | 2 | 4,795,616 | **4.57 MiB** |
| **C_LOCAL** | `Assets_Original/local_models/*` + `local_textures/*` | 15 | 19,807,909 | **18.89 MiB** |
| **C_DRIVE2** | `Assets_Original/drive/{ghoul_animation,russian_city_fence}.glb` | 2 | 839,048 | **0.80 MiB** |
| **D** | `Assets_Original/drive/*.zip` + `shopping_mall (1).glb` | 2 | 5,865,710 | **5.59 MiB** |
| **E** | `Assets_Original/drive/` — 15 уникальных оригинальных GLB | 15 | 196,121,156 | **187.04 MiB** |
| *PURE_3 (подмножество C)* | `local_models/btr80a.glb`, `drive/ghoul_animation.glb`, `drive/russian_city_fence.glb` | *3* | *15,327,068* | ***14.62 MiB*** |

### 6.3. Итоговый размер репозитория по сценариям
| Сценарий | Файлов в Git | Размер (MiB) | Экономия | Внешние хранилища |
|---|---:|---:|---:|---|
| Текущий (без staging) | 577 | **880.84 MiB** | 0% | Не нужны |
| **Вариант 1A (рекомендуемый):** `A+B+B_UV+C+D`, но оставить `PURE_3` | **443** | **430.50 MiB** | **-450.34 MiB (-51.1%)** | Не нужны |
| **Вариант 1B:** `A+B+B_UV+C+D` (3 оригинала берутся из `app/src/main/assets/models/`) | **440** | **415.88 MiB** | **-464.96 MiB (-52.8%)** | Не нужны |
| **Вариант 2:** `A+B+B_UV+C+D+E` (15 оригиналов в Git LFS / Drive) | **425** | **228.85 MiB** | **-651.99 MiB (-74.0%)** | Git LFS или зеркало |

---

## 7. Что потребуется для GitHub Actions (следующий этап, сейчас НЕ выполнено)

1. **Добавить скрипт** `tools/qa_staging/stage_qa_assets.py` (с тестом `--check` на чистом каталоге).
2. **Обновить `.gitignore`** (только после одобрения этого плана):
   - Добавить правила для сгенерированных `qa_android_lab/app/src/main/assets/qa_assets/**/*.glb` (сохраняя `qa_manifest.json` и `.gdignore` через отрицание `!`), `Assets_LOD/**/*_LOD0.glb`, `Assets_Optimized_UVFixed/lods/**/*_LOD0.glb`, неиспользуемых `drive/*.zip` и `drive/shopping_mall (1).glb`, а также (по выбранному варианту 1A или 1B) исключений `Assets_Original/local_*`.
   - *Примечание:* существующие правила защиты секретов (`.env`, `debug.keystore`, `debug.keystore.base64`, `.aistudio/`, `backups/`, `*.apk`, `*.aab`, `*.001–*.031`, `google-services.json`, `*.pem`, `*.key`) сохраняются без изменений.
3. **Раздельные workflow (по требованию автономности):**
   - **Main Game (`build-main.yml`):** checkout → JDK 17/21 → Android SDK (targetSdk 36) → Gradle cache → `./gradlew :app:assembleDebug -PtargetAbi=arm64-v8a` → upload APK artifact. **Без staging-скрипта.**
   - **QA Lab (`build-qa-lab.yml`):** checkout → JDK 17/21 → Android SDK (targetSdk 36) → Gradle cache → `python3 tools/qa_staging/stage_qa_assets.py && python3 tools/qa_staging/stage_qa_assets.py --check` → `./gradlew -p qa_android_lab :app:assembleDebug` → проверка подписи/APK/98 GLB → upload APK artifact.
4. **Подпись APK в CI:** хранить `debug.keystore` в base64 внутри **GitHub Secrets** (никогда не коммитить в репозиторий) и декодировать в шаг перед сборкой.
5. **Git LFS (опционально для Варианта 2):** если нужно снизить размер основного Git-хранилища до **`228.85 MiB`**, перенести `Assets_Original/drive/*.glb` в Git LFS и включить `lfs: true` в `actions/checkout` (учитывать лимит трафика/места бесплатного тарифа GitHub LFS).

---

## 8. Итоговый вердикт

**ДА — дубликаты безопасно исключить из будущего Git-репозитория**, не теряя автономности основной игры и QA Lab и без единого ручного копирования при сборке из чистого клона GitHub, **при условии** предварительного добавления staging-скрипта `tools/qa_staging/stage_qa_assets.py`, обновления `.gitignore` и сохранения `qa_manifest.json`.

- **Рекомендуемый выбор:** **Вариант 1A (`430.50 MiB`, экономия `450.34 MiB` / `-51.1%`)** — минимальный риск, нулевая файловая связь QA Lab с `app/`, совместимость с PC `AssetQAController.gd` без его правки и полная работа GitHub Actions без Git LFS и внешних загрузок.
- **Следующий шаг (по вашей команде):** создать `tools/qa_staging/stage_qa_assets.py`, проверить его через `--check`, внести согласованные исключения в `.gitignore` и подготовить два workflow для GitHub Actions.

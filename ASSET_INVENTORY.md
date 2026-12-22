# ASSET_INVENTORY.md — Аудит 3D-ресурсов LAST TANK: ZOMBIE APOCALYPSE (PHASE 0 + PHASE 1)

**Дата аудита:** 2026-12-22  
**Статус:** PHASE 0 и PHASE 1 завершены. Изменения оригинальных файлов, пакетная оптимизация и сборка APK **НЕ выполнялись** (ожидание подтверждения пользователя перед `PHASE 2–8`).

---

## 1. Контекст проекта и среды

| Параметр | Фактическое значение (проверено по файлам) |
|---|---|
| Движок | Godot `4.8` Stable (`config/features=PackedStringArray("4.8", "GL Compatibility")`) |
| Графический рендерер | `gl_compatibility` (`renderer/rendering_method` и `.mobile`), драйвер Android `opengl3` |
| VRAM-сжатие текстур | `textures/vram_compression/import_etc2_astc=true` |
| Целевое устройство | Samsung Galaxy Z Fold4, ARM64 (`arm64-v8a`), Android 16 (`targetSdk=36`) |
| Главная сцена | `res://scenes/Main.tscn` |
| Корневой каталог ассетов | `app/src/main/assets/` |
| Источник Drive | `https://drive.google.com/drive/folders/1mfJTA_fPWwzscWxu1NYYZIEA12LrivaT` (`Разработка`) |

### Доступность инструментов в контейнере (фактическая проверка)

- **Есть в наличии:** `python3` (`3.11.2`, только стандартная библиотека), `curl`, `wget`, `node`/`npm`/`npx`, ImageMagick `convert` и `identify`, `ffmpeg`, `unzip`.
- **Отсутствуют:** `blender` (и `bpy`), `godot` / `godot4`, `gdown`, `rclone`, `toktx` / `ktx` / `ktx2check`, `gltf-transform`, `gltfpack`, `draco_encoder` / `draco_decoder`, `assimp`, `fbx2gltf`, `7z`, `jq`.
- **Python-пакеты:** `PIL` (`Pillow`), `numpy`, `scipy`, `trimesh`, `pygltflib`, `gltf`, `open3d`, `cv2`, `requests`, `bs4`, `gdown`, `usd`/`pxr` — **отсутствуют**.
- **Вывод для PHASE 2–3:** Бинарный аудит `.glb` (glTF 2.0) и заголовков PNG/JPEG/WEBP/ZIP выполнен собственным парсером на стандартном `python3`. Для автоматической децимации мешей, перепекания PBR, конвертации `KHR_materials_pbrSpecularGlossiness` → metallic-roughness, удаления лишних узлов, генерации LOD1–3 и упаковки атласов в `PHASE 3` потребуется либо установка CLI-инструментов (например, `gltf-transform` через `npm`, `blender` headless), либо комбинированный пайплайн (`Python` + `gltf-transform` + `ImageMagick` + `Godot .import`).

---

## 2. Доступ к Google Drive (PHASE 0)

- **URL папки:** `https://drive.google.com/drive/folders/1mfJTA_fPWwzscWxu1NYYZIEA12LrivaT`
- **Статус доступа:** **УСПЕШНО** (`HTTP/2 200`, открытый доступ по ссылке).
- **Метод инвентаризации:** рекурсивный обход `embeddedfolderview?id=<ID>#list` + контрольная загрузка во временный изолированный каталог `/tmp/drive_audit/` (оригиналы в проекте не затронуты).
- **Всего найдено в Drive:** **2 подпапки**, **19 файлов** (**18 валидных `.glb` v2** + **1 `.zip` архив**).
- **Суммарный объём скачанных файлов Drive:** `197 403 136` байт (`188.26 MiB`) в 18 GLB + `5 422 778` байт (`5.17 MiB`) в 1 ZIP = **`202 825 914` байт (`193.43 MiB`)**.
- **Ошибки чтения/загрузки:** **0**.
- **Форматы `.gltf`, `.fbx`, `.obj`, `.blend`, `.dae`, `.tga`, `.webp`, `.tiff`, `.hdr`, `.exr`, `.dds`, `.ktx`, `.ktx2` в Drive:** не обнаружены (внутри `.zip` находятся `.eps` и `.jpg`).

### Совпадения Drive ↔ локальные файлы проекта (по SHA-256)

| Файл в Drive | Локальный файл | SHA-256 | Статус |
|---|---|---|---|
| `ghoul_animation.glb` (`753 588` B) | `app/src/main/assets/models/external/ghoul_animation.glb` | `d351ad04ed5c…` | **Байт-в-байт идентичен** |
| `russian_city_fence.glb` (`85 460` B) | `app/src/main/assets/models/external/russian_city_fence.glb` | `642ddbd265a3…` | **Байт-в-байт идентичен** |
| `little_shop.glb` (`32 009 804` B) | `app/src/main/assets/models/external/little_shop.glb` (`1 623 068` B) | разный | Локальная версия уже сжималась (34× `384×384` JPEG, non-POT) |
| `abandoned_generic_sedan_1_-_game_ready.glb` (`3 933 060` B) | `app/src/main/assets/models/external/sedan1.glb` (`726 460` B) | разный | Локальная версия — текстуры `512×512` (в Drive `1024×1024`) |
| `abandoned_generic_sedan_2_-_game_ready.glb` (`5 055 480` B) | `app/src/main/assets/models/external/sedan2.glb` (`1 470 412` B) | разный | Локальная версия — текстуры `512×512` (в Drive `1024×1024`) |
| `shopping_mall.glb` (`4 945 324` B) и `shopping_mall (1).glb` (`442 932` B) | `app/src/main/assets/models/external/shopping_mall.glb` (`65 320` B) | разный | Одна и та же геометрия (`654` верш., `369` тр.), разные разрешения текстур (`2048×4096`, `512×1024`, `256×512`) |

---

## 3. Полный 15-пунктный аудит 3D-моделей Google Drive (PHASE 1)

> Обозначения: **M** = меши (= примитивы во всех проверенных файлах), **uV/uT** = уникальные вершины / треугольники (во всех файлах совпадают с scene-instanced, т.к. `instanced_meshes=0`), **UV0/N/T** = наличие `TEXCOORD_0` / `NORMAL` / `TANGENT` по примитивам, **DS** = `doubleSided` материалов, **VRAM RGBA** = оценка несжатого RGBA8 + мипмапы (`×1.3333`) в MiB.  
> **Про дубли геометрии и неиспользуемые меши:** по проверке MD5-хэшей буферов `POSITION`/`INDICES` и индексации мешей в узлах — **0 дублирующей геометрии** и **0 неиспользуемых мешей** во всех 18 GLB.

| # | Путь в Drive / Назначение | Формат / Размер | M | Верш. | Треуг. | Мат. (DS / Прозр.) | Текст. (макс. разр., VRAM RGBA) | UV0 / N / T | Скелет / Анимации | Расширения / Особые узлы |
|---|---|---|---|---|---|---|---|---|---|---|
| 1 | `Дома поселок/country_house.glb` — **Здания (посёлок)** | GLB 2.0, `6.53 MiB` (`6 851 508` B) | 1361 | 143 132 | **87 294** | 20 (DS: 20 / OPAQUE: 20) | 0 (`0.00 MiB`) | 1361/1361 / 1361/1361 / **0/1361** | Нет / 0 | 2150 узлов (огромный draw-call count), имена `pCube*` (683) |
| 2 | `Дома поселок/house.glb` — **Здания (посёлок)** | GLB 2.0, `14.36 MiB` (`15 059 576` B) | 23 | 7 935 | 5 359 | 5 (DS: 4 / OPAQUE: 5) | 12 (`1024×1024`, **`63.96 MiB`**) | 23/23 / 23/23 / 22/23 (UV1: 22/23) | Нет / 0 | `KHR_materials_specular`, 10×PNG RGB + 2×PNG P |
| 3 | `Дома поселок/russian_village_house.glb` — **Здания (посёлок)** | GLB 2.0, `0.26 MiB` (`271 868` B) | 1 | 537 | 275 | 1 (DS: 1 / OPAQUE: 1) | 1 (`1024×256`, `1.33 MiB`) | 1/1 / 1/1 / 0/1 | Нет / 0 | Огромный raw bbox `22085×13058×6105` (мм/см) |
| 4 | `Техника/63bf527a2a834d99b0a1f29994be2f9d.glb` — **Техника (точное название требует визуальной проверки)** | GLB 2.0, `3.89 MiB` (`4 077 696` B) | 96 | 101 685 | **60 561** | 16 (DS: 16 / OPAQUE: 14, **BLEND: 2**) | 0 (`0.00 MiB`) | 96/96 / 96/96 / **0/96** | Нет / 0 | `KHR_materials_emissive_strength`, 173 узла (`Cube*`, `Cylinder*`), bbox `106.7×22.1×6.7` |
| 5 | `Техника/gaz_tigr_free.glb` — **Военная техника (ГАЗ Тигр)** | GLB 2.0, `6.26 MiB` (`6 566 500` B) | 32 | 91 813 | **89 413** | 28 (DS: 28 / OPAQUE: 28) | 2 (`1024×1024`, `10.66 MiB`) | 32/32 / 32/32 / 4/32 (UV1: 32/32) | Нет / **2** (`Action` 24.0s, `…Action` 23.6s) | 9 emissive-материалов, 28 материалов на одну машину |
| 6 | `abandoned_generic_sedan_1_-_game_ready.glb` — **Гражданский транспорт** | GLB 2.0, `3.75 MiB` (`3 933 060` B) | 16 | 9 500 | 9 591 | 1 (DS: 1 / OPAQUE: 1) | 3 (`1024×1024`, `15.99 MiB`) | 16/16 / 16/16 / 16/16 | Нет / 0 | `KHR_materials_specular`, normal+MR+AO |
| 7 | `abandoned_generic_sedan_2_-_game_ready.glb` — **Гражданский транспорт** | GLB 2.0, `4.82 MiB` (`5 055 480` B) | 15 | 18 660 | 16 463 | 1 (DS: 1 / OPAQUE: 1) | 3 (`1024×1024`, `15.99 MiB`) | 15/15 / 15/15 / 15/15 | Нет / 0 | `KHR_materials_specular`, normal+MR+AO, vertex color 8/15 |
| 8 | `ghoul_animation.glb` — **Зомби (основной риг игры)** | GLB 2.0, `0.72 MiB` (`753 588` B) | 1 | 3 138 | 5 036 | 1 (DS: 1 / OPAQUE: 1) | 1 (`256×256`, `0.33 MiB`) | 1/1 / 1/1 / 0/1 | **1 скин [94 кости]** / **4** (`idle`, `walk`, `run`, `shoot`) | 35 empty-узлов (кости/энд-эффекторы), 104 узла всего |
| 9 | `large_modular_pack_of_russian_roads.glb` — **Дороги (модульный пакет)** | GLB 2.0, `26.20 MiB` (`27 470 764` B) | 119 | 5 216 | 3 405 | 12 (DS: 12 / OPAQUE: 10, **BLEND: 2**) | 19 (`2048×1024`, **`85.47 MiB`**) | 119/119 / 119/119 / 103/119 | Нет / 0 | 2×PNG RGBA (альфа), 3×`2048×1024`, 139 узлов `Plane*` |
| 10 | `little_shop.glb` — **Здания (магазин)** | GLB 2.0, `30.53 MiB` (`32 009 804` B) | 14 | 19 316 | 17 758 | 13 (DS: 13 / OPAQUE: 12, **BLEND: 1**) | **38** (`1024×1024`, **`202.54 MiB`**) | 14/14 / 14/14 / 12/14 | Нет / 0 | **Устаревшее `KHR_materials_pbrSpecularGlossiness` (13 мат.)**, **3 дубликата изображений** |
| 11 | `military_base_2_-_truck_masters_india_simulator.glb` — **Здания / Военная база (окружение)** | GLB 2.0, `14.80 MiB` (`15 514 432` B) | **429** | 81 882 | **58 152** | 28 (DS: 28 / OPAQUE: 28) | 25 (`1024×1024`, **`69.93 MiB`**) | 429/429 / 429/429 / **0/429** (UV1: 56/429) | Нет / 0 | 889 узлов, bbox `11174×16909×10405`, есть мат. `barbwire`, `Chopper`, `Tree_Base` |
| 12 | `polyart_zombies_with_animations_free_pack.glb` — **Зомби (пак)** | GLB 2.0, `6.86 MiB` (`7 194 056` B) | 15 | 38 819 | 18 840 | 1 (DS: 1 / OPAQUE: 1) | 1 (`256×256`, `0.33 MiB`) | 15/15 / 15/15 / 0/15 | **10 скинов [40–42 кости]** / **1** (`Take 001`, 1185 кан., 7.37s) | 483 узла (123 empty), единая палитра `peopleColors` |
| 13 | `russian_city_fence.glb` — **Ограждения / Объекты окружения** | GLB 2.0, `0.08 MiB` (`85 460` B) | 22 | 1 700 | 1 486 | **22** (DS: 22 / OPAQUE: 22) | 1 (`2×1`, `0.00 MiB`) | **1/22** / 22/22 / 0/22 | Нет / 0 | **21 из 22 примитивов без UV0!** 22 материала на 1.5k тр. |
| 14 | `shopping_mall (1).glb` — **Здания (ТЦ, дубль низкого разрешения)** | GLB 2.0, `0.42 MiB` (`442 932` B) | 13 | 654 | 369 | 4 (DS: 4 / OPAQUE: 4) | 2 (`512×1024`, `2.75 MiB`) | 13/13 / 13/13 / 0/13 | Нет / 0 | Та же геометрия, что и `shopping_mall.glb` |
| 15 | `shopping_mall.glb` — **Здания (ТЦ)** | GLB 2.0, `4.72 MiB` (`4 945 324` B) | 13 | 654 | 369 | 4 (DS: 4 / OPAQUE: 4) | 2 (**`2048×4096`**, **`42.75 MiB`**) | 13/13 / 13/13 / 0/13 | Нет / 0 | Чрезмерное разрешение текстуры для 369-тр. здания |
| 16 | `the_house_in_which..._the_gray_house.glb` — **Здания (многоэтажный жилой дом)** | GLB 2.0, `15.58 MiB` (`16 341 388` B) | **296** | 57 911 | **31 790** | **31** (DS: 31 / OPAQUE: 31) | 21 (`2048×2048`, **`115.99 MiB`**) | **290/296** / 296/296 / **0/296** | Нет / 0 | Служебные узлы из 3ds Max: **`VRaySun001`**, **`PhysCamera001`** (+Targets); bbox `45733×48431×2014` |
| 17 | `traffic_light.glb` — **Объекты окружения (светофор)** | GLB 2.0, `24.83 MiB` (`26 038 796` B) | 16 | 38 615 | **43 153** | 10 (DS: 10 / OPAQUE: 10) | **32** (`1024×1024`, **`170.56 MiB`**) | 16/16 / 16/16 / 15/16 (UV1: 16/16) | Нет / 0 | `KHR_materials_specular`, `KHR_materials_emissive_strength`, **2 PNG LA (альфа)**, крайний перерасход для мелкого пропа |
| 18 | `zombie.glb` — **Зомби (высокодетализированный)** | GLB 2.0, `23.64 MiB` (`24 790 904` B) | 5 | 58 103 | **109 396** | 1 (DS: 1 / OPAQUE: 1) | 5 (**`2048×2048`**, **`106.65 MiB`**) | 5/5 / 5/5 / 5/5 (UV1: 5/5) | **1 скин [66 костей]** / **1** (`Armature\|mixamo.com\|Layer0`, 11.67s) | `KHR_materials_specular`, 1 PNG LA (альфа), 18 empty-узлов |

**Итого по 18 GLB в Google Drive:** `197.40 MB` (`188.26 MiB`) на диске | **`558 710` уникальных треугольников** | **`679 270` уникальных вершин** | **`905.23 MiB`** оценочного несжатого RGBA VRAM (+мипмапы).

### Архив в Google Drive

| Файл | Размер | Содержимое | Назначение / Замечания |
|---|---|---|---|
| `realistic-fire-flames-checkered-transparent-background-burn-hot-heat-flame-wildfire-energy-vector-il.zip` | `5.17 MiB` (`5 422 778` B) | `42715.eps` (`5 499 056` B, вектор) и `42715.jpg` (`2 393 328` B, **`4500×4500` JPEG RGB 8-bit, без альфы, non-POT, ~`102.99 MiB` VRAM RGBA**) | Декорации/эффекты (огонь). В текущем виде непригоден для движка: шахматный фон вместо альфы, `4500×4500`! (В проекте уже используется `fire_sheet_3x3.png`). |

---

## 4. Аудит локальных 3D-моделей и текстур (`app/src/main/assets/`)

### Локальные GLB-модели (7 файлов)

| Локальный путь | Использование в коде | Размер | M | Верш. | Треуг. | Мат. (DS / Прозр.) | Текст. (макс., VRAM RGBA) | UV0 / N / T | Скелет / Анимации | `.import` / Примечания |
|---|---|---|---|---|---|---|---|---|---|---|
| `models/vehicles/btr80a/btr80a.glb` | `Btr80Builder.gd` (**техника игрока**) | **`13.82 MiB`** (`14 488 020` B) | 48 | **391 796** | **159 319** | 7 (DS: 7 / OPAQUE: 7) | 0 (`0.00 MiB`) | 48/48 / 48/48 / 0/48 | Нет / 0 | **Единственный GLB с `.import`** → `.scn` `5.3 MiB`, `generate_lods=true`, `Btr80PostImport.gd` принудительно ставит `CULL_DISABLED` |
| `models/external/ghoul_animation.glb` | `ZombieAnimation.gd` (пул 16–32) | `0.72 MiB` (`753 588` B) | 1 | 3 138 | 5 036 | 1 (DS: 1 / OPAQUE: 1) | 1 (`256×256`, `0.33 MiB`) | 1/1 / 1/1 / 0/1 | 1 [94] / 4 (`idle`, `walk`, `run`, `shoot`) | **Нет `.import`** (парсится в рантайме `GLTFDocument`) |
| `models/external/little_shop.glb` | `MiassCityBuilder.gd` | `1.55 MiB` (`1 623 068` B) | 14 | 19 316 | 17 758 | 13 (DS: 13 / BLEND: 1) | 38 (`1024×1024`, `46.82 MiB`) | 14/14 / 14/14 / 12/14 | Нет / 0 | **Нет `.import`**. **34× `384×384` JPEG (non-POT!)**, 3 дубля img, `pbrSpecularGlossiness` |
| `models/external/russian_city_fence.glb` | `MiassCityBuilder.gd` | `0.08 MiB` (`85 460` B) | 22 | 1 700 | 1 486 | 22 (DS: 22 / OPAQUE: 22) | 1 (`2×1`, `0.00 MiB`) | **1/22** / 22/22 / 0/22 | Нет / 0 | **Нет `.import`**, 21/22 без UV0 |
| `models/external/sedan1.glb` | `VehicleWreckSystem.gd` | `0.69 MiB` (`726 460` B) | 16 | 9 500 | 9 591 | 1 (DS: 1 / OPAQUE: 1) | 3 (`512×512`, `3.99 MiB`) | 16/16 / 16/16 / 16/16 | Нет / 0 | **Нет `.import`**, `KHR_materials_specular` |
| `models/external/sedan2.glb` | `VehicleWreckSystem.gd` | `1.40 MiB` (`1 470 412` B) | 15 | 18 660 | 16 463 | 1 (DS: 1 / OPAQUE: 1) | 3 (`512×512`, `3.99 MiB`) | 15/15 / 15/15 / 15/15 | Нет / 0 | **Нет `.import`**, `KHR_materials_specular`, vcolor 8/15 |
| `models/external/shopping_mall.glb` | `MiassCityBuilder.gd` | `0.06 MiB` (`65 320` B) | 13 | 654 | 369 | 4 (DS: 4 / OPAQUE: 4) | 2 (`256×512`, `0.75 MiB`) | 13/13 / 13/13 / 0/13 | Нет / 0 | **Нет `.import`** |

**Итого по 7 локальным GLB:** `18.32 MiB` (`19 212 328` B) | **`210 022` треугольников** | **`444 764` вершины** | **`55.88 MiB` VRAM RGBA**.

### Локальные текстуры (`app/src/main/assets/textures/external/`, 8 файлов)

| Путь | Назначение / Код | Формат / Размер файла | Разрешение | Альфа / POT | RGBA VRAM | Оценка ASTC 6×6 | Оценка ETC2 | `.import` |
|---|---|---|---|---|---|---|---|---|
| `curb_real.jpg` | Бордюр (`ExternalAssetLoader.gd`) | JPEG RGB 8b, `4.2 KiB` | `256×256` | Нет / Да | `0.33 MiB` | `0.04 MiB` | `0.04 MiB` | **Нет** |
| `fire_sheet_3x3.png` | Эффекты огня (`EffectsPool.gd`) | PNG RGBA 8b, `317.1 KiB` | **`768×768`** | **Да / Нет (non-POT)** | `3.00 MiB` | `0.33 MiB` | `0.75 MiB` | **Нет** |
| `grass_real.jpg` | Трава (`ExternalAssetLoader.gd`) | JPEG RGB 8b, `113.0 KiB` | `512×512` | Нет / Да | `1.33 MiB` | `0.15 MiB` | `0.17 MiB` | **Нет** |
| `road_2x2.jpg` | Дорога 2×2 (`ExternalAssetLoader.gd`) | JPEG RGB 8b, `31.8 KiB` | `512×512` | Нет / Да | `1.33 MiB` | `0.15 MiB` | `0.17 MiB` | **Нет** |
| `road_2x2_normal.jpg` | Карта нормалей 2×2 | JPEG RGB 8b, `11.5 KiB` | `512×512` | Нет / Да | `1.33 MiB` | `0.15 MiB` | `0.17 MiB` | **Нет** |
| `road_main.jpg` | Главная дорога | JPEG RGB 8b, `36.7 KiB` | `512×512` | Нет / Да | `1.33 MiB` | `0.15 MiB` | `0.17 MiB` | **Нет** |
| `road_main_normal.jpg` | Карта нормалей гл. дороги | JPEG RGB 8b, `22.3 KiB` | `512×512` | Нет / Да | `1.33 MiB` | `0.15 MiB` | `0.17 MiB` | **Нет** |
| `road_yard.jpg` | Дворовый асфальт | JPEG RGB 8b, `45.1 KiB` | `512×512` | Нет / Да | `1.33 MiB` | `0.15 MiB` | `0.17 MiB` | **Нет** |

**Итого по 8 локальным текстурам:** `581.6 KiB` (`595 581` B) | **`11.31 MiB` несжатого RGBA VRAM** (в рантайме через `ImageTexture.create_from_image`) против ~`1.27 MiB` в ASTC 6×6 при наличии `.import`!

---

## 5. Ключевые проблемы и узкие места (для мобильного GPU Galaxy Z Fold4 / OpenGL ES 3)

1. **Критический архитектурный риск (`AssetRegistry.gd`):** 6 из 7 локальных `.glb` и все 8 локальных текстур **не имеют `.import` файлов**, поэтому грузятся в рантайме через `GLTFDocument` и `ImageTexture.create_from_image` — **без аппаратного сжатия ETC2/ASTC**, без предвычисленных мипов на этапе импорта и без автогенерируемых LOD.
2. **Экстремальные полигонажные бюджеты:** `btr80a.glb` (`159 319` тр. / `391 796` верш.), `zombie.glb` (`109 396` тр.), `gaz_tigr_free.glb` (`89 413` тр.), `country_house.glb` (`87 294` тр.), `63bf527a...glb` (`60 561` тр.), `military_base_2...glb` (`58 152` тр.), `traffic_light.glb` (`43 153` тр.!).
3. **Катастрофический draw-call overhead:** `country_house.glb` (**1361 меш**), `military_base_2...glb` (**429 мешей**), `the_house_in_which...glb` (**296 мешей**), `large_modular_pack_of_russian_roads.glb` (**119 мешей**), `63bf527a...glb` (**96 мешей**).
4. **Чрезмерный расход VRAM на текстурах (Drive = `905 MiB` RGBA):**
   - `little_shop.glb` (Drive): `38× 1024×1024` (`202.5 MiB` RGBA, 3 дубля img).
   - `traffic_light.glb`: `32× 1024×1024` (`170.6 MiB` RGBA) для простого светофора!
   - `the_house_in_which...glb`: `21` текстура до `2048×2048` (`116.0 MiB` RGBA).
   - `zombie.glb`: `5× 2048×2048` (`106.7 MiB` RGBA).
   - `large_modular_pack_of_russian_roads.glb`: `19` текстур до `2048×1024` (`85.5 MiB` RGBA).
   - `shopping_mall.glb`: `2048×4096` (`42.8 MiB` RGBA) при `369` тр.
   - `realistic-fire-flames-...zip`: `4500×4500` JPEG без альфы (`103.0 MiB` RGBA).
5. **Повсеместный `doubleSided=true`:** почти 100% материалов во всех 18 Drive и 7 локальных GLB (плюс принудительный `CULL_DISABLED` в `Btr80PostImport.gd`) — удваивает overdraw на мобильном TBDR GPU (Adreno 730).
6. **Совместимость материалов и геометрии:**
   - Устаревшее расширение `KHR_materials_pbrSpecularGlossiness` в `little_shop.glb` (13 материалов).
   - Отсутствие `TANGENT` при наличии карт нормалей (например, `gaz_tigr_free.glb`: 4/32, `btr80a.glb`: 0/48, `country_house.glb`: 0/1361).
   - Отсутствие `TEXCOORD_0` у `21/22` примитивов в `russian_city_fence.glb` и `6/296` в `the_house_in_which...glb`.
   - Не-POT текстуры: `34/38` (`384×384`) в локальном `little_shop.glb` и `768×768` в `fire_sheet_3x3.png`.
   - Служебные узлы V-Ray/Camera в `the_house_in_which...glb` (`VRaySun001`, `PhysCamera001`).
   - Разрозненный масштаб осей/единиц: `russian_village_house.glb` (`22085×13058×6105`), `the_house_in_which...glb` (`45733×48431×2014`), `btr80a.glb` (`2718×7127×4297`), `military_base_2...glb` (`11173×16909×10404`).
   - Карты нормалей `road_main_normal.jpg` и `road_2x2_normal.jpg` сохранены в JPEG (с потерями/артефактами сжатия на нормалях).
   - Дубликат `shopping_mall.glb` и `shopping_mall (1).glb`.
   - `polyart_zombies_with_animations_free_pack.glb` объединяет **10 скелетов/персонажей** в одном файле — перед использованием в игре его целесообразно разделить на отдельные модели.

---

## 6. Предварительный план оптимизации (для согласования перед PHASE 2–8)

1. **Профили по категориям (`PHASE 2`):**
   - *Военная техника (игрок — `btr80a`, поддержка — `gaz_tigr_free`, `63bf527a...`)*: LOD0 ≤ `25–35k` тр. (BTR-80A с сохранением раздельных `Hull`/`Turret`/`Wheels` в `Btr80PostImport.gd`), текстуры `1024×1024` (макс.) / `512×512` (второстепенная), `ASTC/ETC2`, выключить лишний `doubleSided`.
   - *Гражданский транспорт (`sedan1`, `sedan2`)*: LOD0 ≤ `4–8k` тр., текстуры `512×512`, сведение материалов.
   - *Зомби (`ghoul_animation`, `zombie`, `polyart_zombies`)*: `ghoul` — эталон (≤ `3.5–5k` тр., `256–512`), `zombie.glb` — жёсткая децимация со `109k` до `4–6k` (при сохранении skin/rig), текстуры `512×512`; `polyart` — разделить 10 скинов в отдельные GLB на общей `256×256` палитре.
   - *Здания (`country_house`, `house`, `russian_village_house`, `little_shop`, `shopping_mall`, `the_house_in_which`, `military_base_2`)*: объединение мешей по материалу (снижение `1361 → ≤20`, `429 → ≤30`, `296 → ≤35` draw calls), удаление `VRaySun001`/`PhysCamera001`, нормализация `pbrSpecularGlossiness` → `metallicRoughness`, текстуры `512–1024` POT, дедупликация 3 дублей изображений в `little_shop.glb`, удаление дубля `shopping_mall (1)`.
   - *Дороги (`large_modular_pack_of_russian_roads`)*: разделение на модули, текстуры `512–1024` POT, проверка 2 `BLEND`-материалов (перевод в `MASK` где возможно).
   - *Мелкие пропы (`traffic_light`, `russian_city_fence`)*: `traffic_light` — со `43k → ≤2–3k` тр. и `32×1024 → ≤1–2` атласа `512×512`; `russian_city_fence` — сведение `22 → 1–2` материалов и генерация/починка UV при необходимости.
   - *Эффекты (`fire_sheet_3x3.png`, ZIP)*: `fire_sheet_3x3.png` — сохранить альфу и привести к POT (`512×512` или `1024×1024`); архив `42715.jpg` исключить из авто-конвейера (непригоден из-за шахматного фона).
2. **Инструментарий и структура вывода (`PHASE 3–5`):**
   - Создать изолированные каталоги `Assets_Original/`, `Assets_Optimized/`, `Assets_LOD/`, `Assets_Textures/`, `Reports/` (не перезаписывая `app/src/main/assets/`!).
   - Уточнить доступность установки `gltf-transform` (`npm`) / `blender` для полноценной децимации с сохранением UV/скинов и генерации `LOD0/LOD1/LOD2/LOD3` (`100% / 70% / 40% / 15–20%`, дистанции `0–20 / 20–45 / 45–80 / 80+m`).
   - Включить корректную стратегию импорта Godot 4.8 (`.import` с `import_etc2_astc=true` и `ASTC/ETC2` VRAM compression) — отдельно согласовать перенос в проект в `PHASE 7`.
3. **Ограничения для честной проверки (`PHASE 6`):**
   - Поскольку в контейнере нет `godot` и `blender`, финальный визуальный рендер-сравнение «до/после» может быть выполнен только на стороне пользователя (или через программную геометрическую валидацию + проверку в Godot 4.8 на ПК/эмуляторе).

---

*Ожидание подтверждения пользователя для перехода к `PHASE 2`.*

# PHASE 14.0 — PROJECT AUDIT: ANDROID VISUAL QA LABORATORY

**Проект:** LAST TANK / DEAD DRIFT (`com.aistudio.deaddrift.xkmpqz`, v1.4, `versionCode=5`)  
**Целевое устройство:** Samsung Galaxy Z Fold4 (`arm64-v8a`, Android 16)  
**Графический API:** `GL Compatibility` (`opengl3`) + `import_etc2_astc=true`  
**Режим выполнения:** Аудит **только на чтение** (игровые файлы, Gradle, `AndroidManifest.xml`, `project.godot`, ассеты и APK **не изменялись**).

---

## 1. Проверка наличия ключевых файлов и каталогов

| Объект | Статус | Путь / фактический размер | Примечание |
|---|---|---|---|
| `ASSET_QA_SCENE.tscn` | ✅ Существует | `app/src/main/assets/scenes/ASSET_QA_SCENE.tscn` (`191 B`) | Node3D со скриптом `res://scripts/qa/AssetQAController.gd` |
| `AssetQAController.gd` | ✅ Существует | `app/src/main/assets/scripts/qa/AssetQAController.gd` (`13,799 B`, 297 строк) | Сейчас рассчитан на ПК (клавиатура/мышь и пути на диске) |
| `Assets_Original/` | ✅ Существует | `213M` (`34` файла) | `drive/` `194M`, `local_models/` `19M`, `local_textures/` `584K` |
| `Assets_Optimized/` | ✅ Существует | `45M` (`18` GLB) | Неисправленные `traffic_light.glb` и `zombie.glb` остаются здесь |
| `Assets_Optimized_UVFixed/` | ✅ Существует | `22M` (`10` GLB) | Исправленные `traffic_light.glb`, `zombie.glb` + их `LOD0–LOD3` |
| `Assets_LOD/` | ✅ Существует | `172M` (`72` GLB) | По 4 уровня (`LOD0–LOD3`) на каждую из 18 моделей |
| `Assets_Textures/` | ✅ Существует | `1.9M` (`9` файлов) | POT-текстуры |
| Android Gradle project | ✅ Существует | `settings.gradle.kts`, `build.gradle.kts`, `app/build.gradle.kts`, `gradle/libs.versions.toml`, `gradle.properties`, `gradlew` | AGP `9.1.1`, Kotlin `2.4.21`, `compileSdk=36.1`, `minSdk=24`, `targetSdk=36` |
| Артефакты PHASE 14 | ❌ Отсутствуют | Поиск `*phase14*`, `*visual_qa*`, `*qa_lab*` пуст | Новых QA APK / QA-проекта / Android HUD пока нет |

Существующий игровой APK (`app/build/outputs/apk/debug/app-debug.apk`): `302,828,180 B` (~289 MiB), содержит 4 ABI (`arm64-v8a`, `armeabi-v7a`, `x86`, `x86_64`). В нём уже присутствуют `assets/scenes/ASSET_QA_SCENE.tscn` и `assets/scripts/qa/AssetQAController.gd`, но **отсутствуют** папки `Assets_Original/`, `Assets_Optimized/`, `Assets_Optimized_UVFixed/`, `Assets_LOD/`.

---

## 2. Проверка доступности Google Drive

**Статус: Google Drive недоступен из текущего контейнера.**

Фактически проверено:
- CLI-инструменты `rclone`, `gdrive`, `gdown` не установлены.
- Конфигурация `~/.config/rclone/` отсутствует (`/root/.config/` содержит только `godot/`).
- Переменные окружения и файлы OAuth/токенов Google Drive отсутствуют (обнаружены только системные переменные контейнера `GOOGLE_RUNTIME`, `CSP_HEADER_VALUE`, `CNB_STACK_ID`).

**Действие по сохранению:** файл `PHASE14_PROJECT_AUDIT.md` создан локально в корне репозитория (`/PHASE14_PROJECT_AUDIT.md`). Автоматическая выгрузка на Google Drive из этой среды невозможна — требуется ручная загрузка пользователем (либо предоставление подключения/инструмента Drive).

---

## 3. Архитектура запуска Godot в Android APK

Проверены `app/build.gradle.kts`, `gradle/libs.versions.toml`, `app/src/main/AndroidManifest.xml`, `app/src/main/java/com/example/MainActivity.kt`, `app/src/main/assets/project.godot`, `app/src/main/res/values/strings.xml`:

1. **Движок:** официальный Maven AAR `org.godotengine:godot:4.8.0.stable` (`implementation(libs.godot)`).
2. **Точка входа Android:** `com.example.MainActivity : GodotActivity()` (`launchMode="singleInstancePerTask"`, `screenOrientation="sensorLandscape"`, `FLAG_KEEP_SCREEN_ON`, immersive mode).
3. **Командная строка Godot:** жёстко задаётся в `MainActivity.getCommandLine()`:
   ```kotlin
   return mutableListOf("--rendering-driver", "opengl3")
   ```
4. **Стартовая сцена:** читается из `app/src/main/assets/project.godot`:
   ```ini
   run/main_scene="res://scenes/Main.tscn"
   ```
5. **Идентификация пакета:**
   - `applicationId = "com.aistudio.deaddrift.xkmpqz"`
   - `namespace = "com.example"`
   - `app_name = "Last Tank"`
   - `versionCode = 5`, `versionName = "1.4"`
   - `signingConfigs`: `release` (`my-upload-key.jks`) и `debugConfig` (`debug.keystore`, который нельзя изменять).
6. **Параметры рендеринга:**
   - `renderer/rendering_method="gl_compatibility"`
   - `renderer/rendering_method.mobile="gl_compatibility"`
   - `gl_compatibility/driver.android="opengl3"`
   - `textures/vram_compression/import_etc2_astc=true`
   - `lights_and_shadows/directional_shadow/size.mobile=1024`
7. **Опции сборки:**
   - Поддерживаются Gradle-свойства `-PtargetAbi=arm64-v8a` (фильтрация ABI) и `-PcompressJni=true` (`useLegacyPackaging = true`).
   - В `app/build.gradle.kts` присутствуют явные запреты/ограничения среды: **не добавлять `productFlavors`, не менять `signingConfigs` и не менять пути вывода APK/AAB**.

---

## 4. Что уже существует для PHASE 14 и чего не хватает

### Уже готово
- Базовая сцена `ASSET_QA_SCENE.tscn` (191 B) и контроллер `AssetQAController.gd` (297 строк) со списком всех 18 моделей, режимами Side-by-Side / Overlap, `LOD0–LOD3`, переключением `Cull Mode`, воспроизведением анимаций и нормализацией масштаба по AABB.
- Полные наборы ассетов на диске: `Assets_Original/` (213M), `Assets_Optimized/` (45M), `Assets_Optimized_UVFixed/` (22M), `Assets_LOD/` (172M), `Assets_Textures/` (1.9M).
- Рабочая Android-интеграция `GodotActivity` + `org.godotengine:godot:4.8.0.stable` + `opengl3`.

### Отсутствует / мешает запуску на Android прямо сейчас
1. **Нет touch-управления в `AssetQAController.gd`:** сейчас обрабатываются только клавиши (`Tab/P/L/Space/C/A/R`) и мышь (ПКМ-драг, колесо). На Samsung Galaxy Z Fold4 понадобятся экранные кнопки (`Next/Prev`, `LOD0–3`, `Overlap`, `Cull`, `Anim`, `Reset Cam`, `Orig/Opt/UVFixed`) и жесты (1-палец вращение, 2-пальца zoom/pinch).
2. **Пути `_resolve_path()` не рассчитаны на Android APK:** используются `res://../../../../` и `OS.get_executable_path()`, которые работают только в рабочей папке ПК. На Android модели должны загружаться либо из `res://qa_assets/...` (через `FileAccess` внутри APK), либо из `user://` / `Android/data/<pkg>/files/qa_assets/`.
3. **Не подключена папка `Assets_Optimized_UVFixed/`:** контроллер пока ссылается на `Assets_Optimized/traffic_light.glb`, `Assets_Optimized/zombie.glb` и `Assets_LOD/{traffic_light,zombie}/`.
4. **Рискованные имена файлов в `Assets_Original/drive/`:** кириллица, пробелы, скобки и многоточие (`Дома поселок__country_house.glb`, `Техника__gaz_tigr_free.glb`, `the_house_in_which..._the_gray_house.glb`, `shopping_mall (1).glb`) + лишний `.zip` (`5.2M`). При упаковке в QA APK копии следует складывать под чистыми ASCII-именами (оригиналы не переименовывать!).
5. **Отсутствует мобильный HUD телеметрии:** нет отображения FPS / frame time, количества мешей/треугольников/материалов/doubleSided, текущего источника (`Original` / `Optimized` / `UVFixed` / `LOD0–3`) и адаптивной разметки под сложенный/раскрытый экран Z Fold4.
6. **Отсутствует изолированный QA Gradle-проект и скрипт подготовки ассетов.**

---

## 5. Безопасная архитектура отдельной QA-сборки и установка рядом с основной игрой

### Можно ли установить QA APK рядом с основной игрой?
**Да.** В Android уникальность приложения определяется значением `applicationId`. При использовании другого `applicationId` QA-лаборатория устанавливается **рядом** с основной игрой `Last Tank` (`com.aistudio.deaddrift.xkmpqz`) и имеет полностью изолированные данные/`user://`.

### Рекомендуемый безопасный способ (без правок основного проекта)
Поскольку в основном `app/build.gradle.kts` **нельзя добавлять `productFlavors`, менять `signingConfigs` и пути вывода**, оптимально использовать **полностью отдельный изолированный Android Gradle-проект QA-лаборатории** (например, каталог `qa_android_lab/` в корне или во временном staging-каталоге, не включённый в корневой `settings.gradle.kts`):

| Параметр | Основная игра (НЕ ТРОГАТЬ) | Отдельная QA-лаборатория |
|---|---|---|
| `applicationId` | `com.aistudio.deaddrift.xkmpqz` | `com.aistudio.deaddrift.xkmpqz.qalab` |
| `app_name` | `Last Tank` | `Last Tank QA Lab` |
| `run/main_scene` | `res://scenes/Main.tscn` | `res://scenes/ASSET_QA_SCENE.tscn` |
| ABI | 4 ABI в старом debug APK | только **`arm64-v8a`** (Galaxy Z Fold4) |
| Зависимость Godot | `org.godotengine:godot:4.8.0.stable` | та же (`4.8.0.stable`) |
| `rendering-driver` | `opengl3` (`gl_compatibility`) | `opengl3` (`gl_compatibility`) |
| Подпись | `debug.keystore` (не изменять) | копия/ссылка на `debug.keystore` (read-only) |
| Игровые модели | `app/src/main/assets/models/` (19M) | не трогаются; копии QA-наборов с ASCII-именами |

### Оценка размера QA APK и стратегия упаковки ассетов
Сырые размеры папок:
- `Assets_Original/` без `.zip` и дубликата `shopping_mall (1).glb` ≈ **`207 MiB`**
- `Assets_Optimized/` (18 GLB) = **`45 MiB`**
- `Assets_Optimized_UVFixed/` (10 GLB) = **`22 MiB`**
- `Assets_LOD/` (72 GLB, причём `LOD0` дублирует `Assets_Optimized`) = **`172 MiB`**
- Итого все GLB разом ≈ **`446 MiB`**.

Варианты:
- **Вариант A (рекомендуемый — «всё внутри одного `arm64-v8a` QA APK» без дублей):** дедуплицировать `LOD0` (= использовать `Optimized`/`UVFixed` как `LOD0`), исключить `.zip` и дубликат `shopping_mall (1).glb`, собирать только под `arm64-v8a` и `noCompress` для `.glb`. Ожидаемый объём: ~`350–400 MiB` — устанавливается одним файлом без ручного копирования через ADB.
- **Вариант B (лёгкий QA APK + внешняя папка `Android/data/.../files/qa_assets/`):** сам APK ~`30–40 MiB` (движок + UI + сцена), а наборы GLB кладутся на устройство один раз. Удобнее при частых пересборках кода QA HUD, но требует копирования папки на телефон.

> Окончательный выбор (Вариант A или B) рекомендуется согласовать перед сборкой QA APK в следующей подзадаче.

---

## 6. Обнаруженные ограничения

1. **Google Drive недоступен** из контейнера (нет CLI/OAuth/токенов) — отчёт сохранён локально, не загружен на Drive.
2. **Нет GUI / эмулятора / ADB** — визуальную проверку сцены и FPS нельзя выполнить в контейнере, только на реальном устройстве (Samsung Galaxy Z Fold4) или ПК с Godot 4.8.
3. **Запрещено менять основной `app/build.gradle.kts` (`productFlavors`, `signingConfigs`, пути вывода)** и `debug.keystore`.
4. **Небезопасные имена файлов** (кириллица, пробелы, скобки, многоточие) в `Assets_Original/drive/` требуют ASCII-копий в QA staging перед упаковкой в Android `assets/`.
5. **Текущий `AssetQAController.gd`** не имеет touch-управления и Android-загрузки из `res://` / `user://`.

---

## 7. Следующая конкретная задача

**PHASE 14.1 — Мобильная адаптация `AssetQAController.gd` (touch + Android-пути + `UVFixed` + телеметрия)** — в **отдельном** QA-скрипте (например, `AssetQAControllerMobile.gd` или в `qa_android_lab/`, не ломая существующий ПК-скрипт):
1. Добавить touch-управление (1-палец орбита, 2-пальца pinch zoom) и крупные адаптивные кнопки (`>= 48.dp`) под сложенный и раскрытый экраны Samsung Galaxy Z Fold4.
2. Добавить поддержку загрузки по манифесту с чистыми ASCII-именами из `res://qa_assets/` (с fallback на `user://qa_assets/` и ПК-путь).
3. Подключить переключение **Original / Optimized / UVFixed / LOD0–LOD3**, `Cull Mode`, анимаций и отображение базовых метрик (FPS, tris, mesh count, doubleSided).
4. После завершения PHASE 14.1 — перейти к **PHASE 14.2** (сборка изолированного `qa_android_lab` APK под `arm64-v8a` с `applicationId = com.aistudio.deaddrift.xkmpqz.qalab`).

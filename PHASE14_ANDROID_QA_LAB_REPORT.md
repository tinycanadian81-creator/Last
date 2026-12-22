# PHASE 14 — ANDROID VISUAL QA LABORATORY REPORT

**Статус:** ✅ **QA APK успешно собран и верифицирован (устанавливается рядом с основной игрой)**  
**Основная игра:** `com.aistudio.deaddrift.xkmpqz` (`app/build/outputs/apk/debug/app-debug.apk`, `288.80 MiB`) — **не изменялась и не пересобиралась**  
**Исходные наборы:** `Assets_Original/`, `Assets_Optimized/`, `Assets_Optimized_UVFixed/`, `Assets_LOD/`, `Assets_Textures/`, `app/src/main/assets/models/` — **не изменялись**

---

## 1. Итоговые параметры собранного QA APK

| Параметр | Значение |
|---|---|
| Путь к APK | `qa_android_lab/app/build/outputs/apk/debug/app-debug.apk` |
| Размер | **`480,520,944 B` (`458.26 MiB`)** |
| `applicationId` | **`com.aistudio.deaddrift.xkmpqz.qalab`** |
| `application-label` | **`Last Tank QA Lab`** |
| Версия | `versionName='1.0-qa'`, `versionCode='1'` |
| SDK | `minSdk=24`, `compileSdk=36.1`, `targetSdk=36` (Android 16) |
| ABI | **`arm64-v8a`** (Samsung Galaxy Z Fold4) |
| Рендерер | `gl_compatibility` / `--rendering-driver opengl3` + `import_etc2_astc=true` |
| Движок | `org.godotengine:godot:4.8.0.stable` |
| Точка входа | `com.aistudio.deaddrift.qalab.QALabActivity` (`sensorLandscape`, immersive) |
| Подпись (`apksigner`) | ✅ VALID (`CN=Android Debug`, SHA-256 `3aecf45365d0831c330c5a9a847f67794c83844c79525cbb5722f247bd5cd8ab`) |
| Внутренние записи ZIP | `256` (не-ASCII имён: **`0`**) |
| Упакованные `.glb` | **`98` шт.** (`ZIP_STORED / noCompress`: **`98/98`**, сжатых: `0`) |
| Совместимость с основной игрой | ✅ Устанавливается **параллельно** (отдельный `applicationId`, отдельные `user://` данные, своя иконка) |

---

## 2. Изолированная архитектура (`qa_android_lab/`)

Проект полностью отделён от основного Gradle-проекта (не добавлен в корневой `settings.gradle.kts`, `app/build.gradle.kts` и `debug.keystore` не изменялись):

- **Gradle / Android shell:**
  - `qa_android_lab/settings.gradle.kts`, `build.gradle.kts`, `gradle.properties`, `app/build.gradle.kts`
  - `qa_android_lab/app/src/main/AndroidManifest.xml`
  - `qa_android_lab/app/src/main/java/com/aistudio/deaddrift/qalab/QALabActivity.kt`
  - Отдельная адаптивная иконка (зелёный/голубой split-куб на тёмном фоне): `res/drawable/ic_qa_foreground.xml`, `res/mipmap-anydpi-v26/ic_launcher*.xml`
- **Godot 4.8 QA-приложение:**
  - `qa_android_lab/app/src/main/assets/project.godot` → `run/main_scene="res://scenes/VISUAL_QA_LAB.tscn"`
  - `qa_android_lab/app/src/main/assets/scenes/VISUAL_QA_LAB.tscn`
  - `qa_android_lab/app/src/main/assets/scripts/VisualQALab.gd` — загрузка GLB через `FileAccess.get_file_as_bytes()` + `GLTFDocument.append_from_buffer()`, нормализация по AABB, 3 пресета света, турнтейбл, touch/pinch/mouse/keyboard управление, очистка памяти при смене пары
  - `qa_android_lab/app/src/main/assets/scripts/QAHud.gd` — адаптивный HUD под сложенный и раскрытый экран **Samsung Galaxy Z Fold4** (`HFlowContainer`, кнопки `>= 48px`, кириллический шрифт `DejaVuSans`), выдвижной список 18 моделей + локальные оценки
  - `qa_android_lab/app/src/main/assets/scripts/QAMetrics.gd` — реальный подсчёт `tris`, `meshes`, `surfaces`, `mats`, `doubleSided`, `skeletons`, `animations` + сохранение вердиктов в `user://qa_verdicts.json`
- **Дедуплицированные ASCII-ассеты (`390.32 MiB`, `0` не-ASCII имён):**
  - `qa_assets/qa_manifest.json` (`18` моделей)
  - `qa_assets/orig/*.glb` (`18` оригиналов, исключены `.zip` и дубликат `shopping_mall (1).glb`)
  - `qa_assets/opt/*.glb` (`18` оптимизированных; используются также как `LOD0` — экономия **`44.78 MiB`** за счёт 18/18 побайтового совпадения с `Assets_LOD/*/*_LOD0.glb`)
  - `qa_assets/lod/*_lod{1..3}.glb` (`54` файла `LOD1–LOD3`)
  - `qa_assets/uvfixed/*.glb` (`8` файлов: `traffic_light` + `zombie` и их `LOD1–LOD3` из `Assets_Optimized_UVFixed/`)
  - `.gdignore` в `qa_assets/` предотвратил дублирование 390 MiB в `.godot/imported/`.

---

## 3. Проверенное поведение в Godot 4.8 Headless и Gradle

1. **Godot 4.8 `--import` (`qa_android_lab/app/src/main/assets`):** **`0` ошибок, `0` предупреждений**.
2. **Runtime-загрузка всех моделей через `VisualQALab.gd` (`Godot_v4.8-stable_linux.x86_64 --headless`):**
   - `MANIFEST_MODELS: 18`
   - `pairs=18/18 (fail=0)`
   - `lod1-3=54 (fail=0)`
   - `uvfixed=8 (fail=0)`
   - Итого: **`98/98` GLB успешно загружены и измерены (`0` отказов)**.
   - Ожидаемые 4+ UV-предупреждения появляются **только** при загрузке `orig` и неисправленных `opt` для `zombie` и `traffic_light`; режим `UVFixed` загружает их без UV-конфликтов.
3. **Сборка Android APK (`./gradlew -p qa_android_lab :app:assembleDebug --no-daemon`):**
   - **`BUILD SUCCESSFUL in 1m 39s`**, `35 actionable tasks: 35 executed`.
4. **Проверка APK (`apksigner`, `aapt2 dump badging`, `zipfile`):**
   - Подпись валидна, ABI строго `arm64-v8a`, все 98 GLB лежат `ZIP_STORED` (без сжатия), все скрипты/сцены/манифест/шрифты на месте, `0` не-ASCII имён.

---

## 4. Управление в `Last Tank QA Lab` на Android / ПК

- **Жесты на экране (Samsung Galaxy Z Fold4):**
  - 1 палец: вращение камеры вокруг пары моделей
  - 2 пальца (pinch): масштабирование (`3.0–65.0`)
  - 2 пальца (вертикальный сдвиг): высота точки фокуса
  - Двойной тап: сброс камеры
- **Кнопки нижней панели:**
  - `◀ Пред` / `След ▶` — переключение моделей `1..18`
  - `Рядом` / `Наложение` — Side-by-Side (зелёный пьедестал = `ORIG`, синий = `OPT`/`UVFixed`) или Overlay
  - `OPT` / `UVFixed` — активно для `traffic_light` и `zombie` (проверка исправленных UV)
  - `LOD0` → `LOD1` → `LOD2` → `LOD3`
  - `Cull: Авто / Back / 2S` — диагностика двусторонних материалов
  - `Аним: Вкл / Выкл` — анимации (`gaz_tigr_free`, `ghoul_animation`, `zombie`, `polyart_zombies_pack`)
  - `Свет: Студия / День / Контраст` — проверка бликов, normal/roughness карт и силуэтов
  - `Поворот / Стоп` — автовращение
  - `Сброс` — возврат камеры
  - `Список 18` — выдвижная панель со всеми моделями, кнопками оценки (`OK`, `?`, `БРАК`) и выгрузкой таблицы оценок в `logcat` (`[QA_LAB] === VERDICT REPORT ===`).
- **Клавиатура/мышь (ПК):** `Tab`/`P`, `L`, `U`, `Space`, `C`, `A`, `G`, `T`, `R`, перетаскивание мышью, колесо.

---

## 5. Установка на Samsung Galaxy Z Fold4 (рядом с основной игрой)

```bash
adb install -r qa_android_lab/app/build/outputs/apk/debug/app-debug.apk
```
Или скопируйте файл `qa_android_lab/app/build/outputs/apk/debug/app-debug.apk` на телефон и откройте его напрямую. Приложение появится как **`Last Tank QA Lab`** рядом с **`Last Tank`** и не затронет игру или её сохранения.

---

## 6. Ограничения и чек-лист ручной проверки на устройстве

В контейнере **нет GUI, GPU, эмулятора, ADB и доступа к Google Drive**:
- Визуальный рендер на реальном Adreno GPU (`OpenGL ES 3.0`) в контейнере **не выполнялся**.
- Отчёт сохранён локально (`/PHASE14_ANDROID_QA_LAB_REPORT.md`); автоматическая выгрузка на Google Drive из этой среды невозможна.

**Что проверить на Samsung Galaxy Z Fold4:**
1. Запуск `Last Tank QA Lab` параллельно с `Last Tank`, читаемость HUD на сложенном и раскрытом экранах.
2. Визуальное сравнение **БТР-80А** (`1/18`: антенны, башня, колёса), **зомби** (`6–8`: скелет, анимации, `OPT` vs `UVFixed`), **`little_shop`** (`12/18`: SpecGloss→MR), **`traffic_light`** (`17/18`: `OPT` vs `UVFixed`).
3. Двусторонние материалы (`doubleSided`): заборы (`18/18`), дороги (`16/18`), военная база (`15/18`), дома (`9–14`) в режимах света `Студия / День / Контраст`.
4. Деградация геометрии на `LOD1–LOD3` и стабильность FPS / отсутствие вылетов по памяти при переключении всех 18 пар подряд.
5. Отметить проблемные модели кнопками `OK / ? / БРАК` и прислать `[QA_LAB]`-вывод из `logcat` для финальной полировки перед заменой ассетов в основной игре.

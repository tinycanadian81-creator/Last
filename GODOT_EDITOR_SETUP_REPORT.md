# GODOT_EDITOR_SETUP_REPORT.md — Установка и проверка Godot 4.8 Stable Editor

**Дата:** 2026-12-22  
**Безопасность проекта:** оригинальные игровые ресурсы (`app/src/main/assets/models/`, `textures/`), `Main.tscn`, `project.godot` и резервные копии `Assets_Original/` **не изменялись**. Оптимизированные модели в основную игру **не подменялись**. **APK не пересобирался.**

---

## 1. Аудит окружения (PHASE 1)

| Параметр | Фактический результат |
|---|---|
| ОС и ядро | Debian GNU/Linux 12 (`bookworm`), `4.19.0-gvisor` |
| Архитектура / ресурсы | `x86_64`, `4` vCPU, `12 GiB` RAM, `376 GiB` свободно |
| Исходники Godot (`SConstruct` / C++) в контейнере | **Отсутствуют.** Проект использует Maven-зависимость Android runtime `org.godotengine:godot:4.8.0.stable` (`gradle/libs.versions.toml:43,99`) |
| Инструменты сборки C++ (`scons`, `gcc`, `g++`, `clang`, `pkg-config`) | **Отсутствуют** |
| Утилиты (`python3`, `git`, `curl`, `wget`, `unzip`) | **Есть** |
| Ранее установленный бинарник Godot | **Отсутствовал** |
| Графический дисплей (`DISPLAY` / `WAYLAND_DISPLAY` / `/tmp/.X11-unix` / `/dev/dri`) | **Отсутствует** (`UNSET`, `xvfb-run` нет) |
| Доступ к GitHub Releases | **HTTP/2 200** |

---

## 2. Установка бинарника (PHASE 2)

- **Способ установки:** загрузка **официального** релиза **`4.8-stable`** (опубликован `2026-12-10T19:16:23Z`) с GitHub Releases (`Godot_v4.8-stable_linux.x86_64.zip`, `66 987 858` B).
- **Путь к бинарнику:** `tools/godot/Godot_v4.8-stable_linux.x86_64` (`133 MiB`, вне каталога Android-приложения `app/`).
- **Проверка контрольной суммы:** **SHA-512 совпал** с официальным `SHA512-SUMS.txt` (`3b56f9fe8f0ea24c9af9ed820d6f7897664aef4aa0fba5fa8cfc2ed6022782bba1a7a1ca69b940e680b0e942b3e154c651db1609c9eb9c96f31f2fad8352193b`).
- **Проверка системных библиотек (`ldd`):** `ALL_REQUIRED_LIBS_OK` (отсутствующих `.so` нет).
- **Точная версия (`--version`):** **`4.8.stable.official.6b1d9928d`**.

---

## 3. Фактические проверки в Godot 4.8 Stable (PHASE 3)

### 3.1. Headless-запуск
- `tools/godot/Godot_v4.8-stable_linux.x86_64 --headless --version` → **`4.8.stable.official.6b1d9928d`** (код выхода `0`).

### 3.2. Реальный импорт всех **18 `Assets_Optimized/*.glb` + 9 `Assets_Textures/*`** (изолированный стенд `/tmp/godot_opt_import/`)
- Конфигурация стенда: точные настройки рендеринга проекта (`GL Compatibility`, `opengl3`, `import_etc2_astc=true`).
- Результат команды `--headless --path /tmp/godot_opt_import --import`:
  - **`ERRORS: 0`**
  - **`WARNINGS: 4`** (исчезли все **13** предупреждений `pbrSpecularGlossiness` из оригинального `little_shop.glb`!)
  - Создано **`188` `.import`** файлов и **`376` `.godot/imported/*`** кэш-файлов (все 18 GLB и 9 текстур успешно импортированы).
  - Точный источник **4 предупреждений**:
    - `zombie.glb` (`mat=deadman`): `baseUV=0`, `mrUV=1`, `normUV=2` — Godot не поддерживает разные UV-каналы для `metallicRoughness`/`normal` и использует `baseColor` UV0.
    - `traffic_light.glb` (`mat=big_things`): `baseUV=0`, `mrUV=1`, `normUV=2` — аналогично, используется UV0.

### 3.3. Реальный импорт копии основного проекта (`/tmp/godot_proj_import/`, без изменения `app/src/main/assets/`)
- Результат `--headless --path /tmp/godot_proj_import --import`:
  - Импортировано **`67` `.import`** файлов (все исходные `.glb` и текстуры проекта).
  - **`WARNINGS: 13`** — все 13 относятся к устаревшему `KHR_materials_pbrSpecularGlossiness` в **оригинальном** `little_shop.glb` (в оптимизированном `Assets_Optimized/little_shop.glb` эти предупреждения полностью устранены!).
  - **`ERRORS: 6`** (критическая находка в **существующем** GDScript-коде проекта, выявлена реальным парсером Godot 4.8!):
    - `res://scripts/zombies/ZombieNavigation.gd:81` — `Parse Error: Cannot infer the type of "nx" variable because the value doesn't have a set type.`
    - `res://scripts/zombies/ZombieNavigation.gd:82` — `Parse Error: Cannot infer the type of "nz" variable because the value doesn't have a set type.`
    - `res://scripts/zombies/ZombieNavigation.gd:85` — `Parse Error: Cannot infer the type of "nidx" variable because the value doesn't have a set type.`
    - Каскад: `ZombieSystem.gd:0` → `GameMain.gd:0` (`Failed to load script "res://scripts/core/GameMain.gd" with error "Parse error"`).
    - Причина: `dx4` / `dz4` не типизированы (`Array` вместо `Array[int]` или `var nx: int = ...`). *Исправление не вносилось, т.к. задача запрещает изменять основную игру; зафиксировано для следующего исправления.*

### 3.4. Проверка загрузки `ASSET_QA_SCENE.tscn`
- **Находка перед тестом:** при аудите файлы `app/src/main/assets/scenes/ASSET_QA_SCENE.tscn` и `app/src/main/assets/scripts/qa/AssetQAController.gd` оказались пустыми (`0` байт, после внешней сессии — см. snapshot). Они были восстановлены в исходном полном виде перед тестом.
- Команда `--headless --path /tmp/godot_proj_import --scene res://scenes/ASSET_QA_SCENE.tscn --quit-after 3`:
  - **`Godot Engine v4.8.stable.official.6b1d9928d`**
  - **`QA SCENE ERRORS: 0`** (сцена и скрипт успешно парсятся и инициализируются в Godot 4.8!).

### 3.5. Проверка запуска GUI
- Запуск без `--headless` (`--editor --quit`) завершился предсказуемо без дисплея:
  - `ERROR: X11 Display is not available`
  - `ERROR: XDG_RUNTIME_DIR is not set or empty.`
  - `ERROR: Unable to create DisplayServer, all display drivers failed.`
- В контейнере нет `DISPLAY`/`WAYLAND_DISPLAY`, `/tmp/.X11-unix`, `/dev/dri` и `xvfb-run`.

---

## 4. Итог и ограничения

- **Выполнено фактически:** найден и установлен официальный бинарник **`Godot 4.8.stable.official.6b1d9928d`** в `tools/godot/`, проверен SHA-512 и `ldd`, выполнен реальный headless-импорт всех 18 оптимизированных GLB, 9 текстур и копии проекта, проверена загрузка `ASSET_QA_SCENE.tscn`, выявлена реальная ошибка типизации в `ZombieNavigation.gd` (блокирующая `GameMain.gd`) и 2 UV-предупреждения в `zombie.glb` / `traffic_light.glb`.
- **НЕ выполнялось:** визуальное открытие GUI-редактора и визуальный осмотр моделей в кадре (в контейнере нет дисплея и GPU). Headless-проверка подтверждает только корректность парсинга, импорта и загрузки сцен/ресурсов.

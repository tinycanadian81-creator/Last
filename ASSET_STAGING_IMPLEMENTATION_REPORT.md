# Отчёт о реализации staging-механизма — Вариант 1A (LAST TANK)

**Дата:** 2026-12-22  
**Вариант:** **1A** из `ASSET_STAGING_PLAN.md` (полная воспроизводимость из Git без внешних хранилищ и без файловой связи QA Lab с `app/`).  
**Машиночитаемый протокол проверок (включая SHA-256 всех 98 GLB):** `ASSET_STAGING_VALIDATION.json`.

---

## 1. Изменённые и созданные файлы

| Файл | Действие | Назначение |
|---|---|---|
| `tools/qa_staging/stage_qa_assets.py` | Создан | Staging и SHA-256 верификация всех `98` GLB для QA Lab (режимы `--dry-run`, `--check`, `--clean`, `--project-root`, `--dest`, `--json-report`) |
| `qa_android_lab/app/build.gradle.kts` | Дополнен (строки 64–79) | Добавлена Gradle-задача `stageQaAssets`, привязанная к `preBuild` (поддерживает `-PskipQaStaging=true`). Секция `android { ... }`, `signingConfigs`, `buildTypes` и зависимости **не изменялись** |
| `.gitignore` | Дополнен (строки 83–91) | Исключены только безопасные дубли Варианта 1A; все предыдущие правила защиты секретов и артефактов сохранены |
| `ASSET_STAGING_VALIDATION.json` | Создан | Полный JSON-отчёт валидации с SHA-256 каждого из 98 GLB и списком всех `134` исключённых файлов |
| `ASSET_STAGING_IMPLEMENTATION_REPORT.md` | Создан | Данный отчёт |

### Что намеренно НЕ изменялось (строгие ограничения соблюдены)
- Оригинальные модели, текстуры, игровые механики и локальные APK/архивы не удалялись и не изменялись.
- `Main.tscn`, `GameMain.gd`, `ZombieSystem.gd`, `VisualQALab.gd`, `AssetQAController.gd` — **без изменений**.
- APK не собирался, `.git` не инициализировался, GitHub Actions workflow не создавались, отправка в GitHub не выполнялась.

---

## 2. Исключения `.gitignore` (Вариант 1A)

Добавленный блок:
```gitignore
# Variant 1A asset deduplication (restored by tools/qa_staging/stage_qa_assets.py)
qa_android_lab/app/src/main/assets/qa_assets/**/*.glb
Assets_LOD/**/*_LOD0.glb
Assets_Optimized_UVFixed/lods/**/*_LOD0.glb
Assets_Original/local_models/*
!Assets_Original/local_models/btr80a.glb
Assets_Original/local_textures/
Assets_Original/drive/realistic-fire-flames-checkered-transparent-background-burn-hot-heat-flame-wildfire-energy-vector-il.zip
Assets_Original/drive/shopping_mall (1).glb
```

**Проверено, что в Git ОСТАЮТСЯ:**
- `qa_android_lab/app/src/main/assets/qa_assets/qa_manifest.json` и `.gdignore`;
- `tools/qa_staging/stage_qa_assets.py` и `qa_android_lab/app/build.gradle.kts`;
- `PURE_3`: `Assets_Original/local_models/btr80a.glb`, `Assets_Original/drive/ghoul_animation.glb`, `Assets_Original/drive/russian_city_fence.glb`;
- все `15` уникальных Drive GLB в `Assets_Original/drive/` (включая 5 файлов с кириллическими именами);
- все `18` моделей в `Assets_Optimized/`;
- все `54` файла `LOD1–LOD3` в `Assets_LOD/`;
- все `8` файлов `Assets_Optimized_UVFixed/` (`zombie`, `traffic_light` + их `LOD1–LOD3`);
- все `9` POT-текстур в `Assets_Textures/` и все ресурсы `app/src/main/assets/`.

---

## 3. Размеры будущего Git-репозитория (до и после Варианта 1A)

Замер выполнен через `git -c core.quotepath=false ls-files -z --others --exclude-standard` на временном bare-репозитории в `/tmp/` (без инициализации `.git` в проекте):

| Метрика | До Варианта 1A (та же базовая база) | Исключено Вариантом 1A | После Варианта 1A |
|---|---:|---:|---:|
| Файлов | `579` | `134` | **`445`** |
| Размер (байты) | `923,679,902 B` | `472,214,455 B` | **`451,465,447 B`** |
| Размер (MiB) | `880.89 MiB` | **`450.34 MiB`** (`-51.1%`) | **`430.55 MiB`** |

*Примечание:* разница `+2` файла / `+0.05 MiB` по сравнению с предварительной оценкой `443 / 430.50 MiB` в `ASSET_STAGING_PLAN.md` обусловлена добавлением `tools/qa_staging/stage_qa_assets.py` и самого `ASSET_STAGING_PLAN.md`; объём исключённых дубликатов совпал с планом байт в байт (`450.34 MiB`).

---

## 4. Результаты реально выполненных проверок

| Проверка | Команда / метод | Результат |
|---|---|---|
| Live `--dry-run` | `stage_qa_assets.py --dry-run` | **PASS** (exit `0`, `expected=98, skipped=98, would_copy=0, missing=0, sha_mismatch=0, stray=0`) |
| Live `--check` | `stage_qa_assets.py --check` | **PASS** (exit `0`, `98/98`, `409,278,776 B` / `390.32 MiB`) |
| Симуляция чистого клона GitHub | Копия только `445` файлов из `git ls-files --exclude-standard` в `/tmp/` | В `qa_assets/` до staging: **`0` GLB**, но `qa_manifest.json` и `.gdignore` на месте |
| Staging #1 в чистом клоне | `stage_qa_assets.py --project-root <clean_clone>` | **PASS** (exit `0`, `copied=98, skipped=0, final=98, 390.32 MiB`) |
| Сверка SHA-256 восстановленных vs рабочие файлы | Побайтный `hashlib.sha256` всех `98` GLB | **PASS** (**`98/98`** точных совпадений, `0` расхождений) |
| Повторный запуск (идемпотентность) | Повторный `stage_qa_assets.py` в чистом клоне | **PASS** (exit `0`, `copied=0, skipped=98`, `mtime` всех 98 файлов не изменился) |
| `--check` в чистом клоне | `stage_qa_assets.py --check` | **PASS** (exit `0`) |
| Независимость основной игры | Проверка ссылок в `app/src/main/assets/` внутри чистого клона | **PASS** (`qa_android_lab` / `res://qa_assets` ссылок: **`0`**, недостающих `res://`: **`0`**) |
| Целостность путей `VisualQALab` (`qa_manifest.json`) | Проверка всех путей после staging в чистом клоне | **PASS** (`0` пропущенных файлов) |
| Целостность путей PC `AssetQAController.gd` | Проверка `18 orig + 18 opt + 54 LOD1–3` в чистом клоне | **PASS** (`0` пропущенных файлов) |
| Негативный тест: пропавший целевой GLB | Удалён `opt/btr80a.glb` → `--check`, затем staging | **PASS** (`--check` вернул exit `2`, повторный staging восстановил файл с exit `0`, `copied=1, skipped=97`) |
| Негативный тест: повреждённый целевой GLB | Изменены байты `opt/btr80a.glb` → `--check`, затем staging | **PASS** (`--check` вернул exit `2`, `sha_mismatch=1`; повторный staging восстановил оригинал с exit `0`) |
| Негативный тест: пропавший канонический источник | Временно убран `Assets_LOD/btr80a/btr80a_LOD3.glb` | **PASS** (скрипт завершился с exit `1`, `missing_src=1`) |
| Проверка Gradle-задачи (без сборки APK) | `./gradlew -p qa_android_lab :app:stageQaAssets --no-daemon` | **PASS** (Gradle `9.3.1`, `BUILD SUCCESSFUL in 29s`, `expected=98, skipped=98, exit=0`) |

Контрольные суммы ключевых файлов:
- `tools/qa_staging/stage_qa_assets.py`: см. `staging_script_sha256` в `ASSET_STAGING_VALIDATION.json`.
- `qa_android_lab/app/src/main/assets/qa_assets/qa_manifest.json`: см. `qa_manifest_sha256` в `ASSET_STAGING_VALIDATION.json`.
- `.gitignore`: см. `gitignore_sha256` в `ASSET_STAGING_VALIDATION.json`.
- `qa_android_lab/app/build.gradle.kts`: см. `qa_build_gradle_sha256` в `ASSET_STAGING_VALIDATION.json`.
- Полный список `98` GLB с размерами и SHA-256 находится в массиве `files` файла `ASSET_STAGING_VALIDATION.json`.

---

## 5. Оставшиеся ограничения (честно НЕ проверялось)

1. Полная пересборка APK (`assembleDebug`) для QA Lab и основной игры на этом этапе **не запускалась** (по ограничению задания).
2. Репозиторий Git ещё **не инициализирован**, GitHub Actions workflow **не создавались** и в облаке не выполнялись.
3. Установка и запуск пересобранного APK на физическом Galaxy Z Fold4 не проводились.

---

## 6. Готовность к следующему этапу

Проект готов к следующему этапу — инициализации Git и созданию раздельных workflow GitHub Actions (`build-main.yml` без staging и `build-qa-lab.yml` со staging, проверкой подписи и загрузкой APK в Artifacts). Ожидаю вашего подтверждения.

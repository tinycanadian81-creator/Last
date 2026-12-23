# Результат подготовки безопасной очистки GitHub — LAST TANK

**Дата:** 2026-12-23  
**Рабочий клон (остановлен ПЕРЕД `git commit`):** `/tmp/last_tank_cleanup_clone`  
**Репозиторий:** `https://github.com/tinycanadian81-creator/Last`  
**Ветка:** `main`  
**Исходный commit (`HEAD`):** `8851c4aec65d247c74cb88703f46bd77d46da35b` (`All`, родитель `e7e158e` `Initial commit`)  
**Статус:** **staged и проверено — `git commit` и `git push` НЕ выполнялись** (ожидается подтверждение).

---

## 1. Проверка четырёх канонических моделей в свежем клоне

Все 4 модели, отсутствовавшие в локальном контейнере AI Studio, присутствуют в свежем клоне `main` и побайтно совпадают с `ASSET_STAGING_VALIDATION.json` (не затронуты очисткой, остаются в Git):

| Путь | Размер | SHA-256 | Совпадение с планом |
|---|---:|---|---|
| `Assets_Original/drive/large_modular_pack_of_russian_roads.glb` | 27,470,764 B | `698f7caba007e30c7ac458d5d097a308f46e32e53236834d09132137097025fc` | **PASS** (`True`) |
| `Assets_Original/drive/little_shop.glb` | 32,009,804 B | `542c2d981a4975c745bf873107cad0a4dfc3f3796df4b3681b18a2ee46305f00` | **PASS** (`True`) |
| `Assets_Original/drive/traffic_light.glb` | 26,038,796 B | `32c0812f095e22c686a87a707ed8cdf423b31265655313dbd48108795e1d5c68` | **PASS** (`True`) |
| `Assets_Original/drive/zombie.glb` | 24,790,904 B | `a4790ac8d30b93c8761b38d0659e656daf9bb6230bcceeb91fa275af7edda7d7` | **PASS** (`True`) |

---

## 2. Итоговый состав подготовленного (staged) коммита

| Показатель | Значение |
|---|---:|
| Удалено из Git-отслеживания (`D`, `git rm --cached`) | **`206`** *(все `206/206` физических файлов сохранены на диске)* |
| Изменено (`M`) | **`2`** |
| Добавлено (`A`) | **`7`** |
| Всего записей в `git diff --cached --name-status` | **`215`** |
| Незастейдженных изменений / видимых untracked файлов | **`0` / `0`** |
| Сохранённые скриншоты `public/assets/aistudio/Screenshot_*` | **`12/12`** (без изменений) |
| Объём текстовых добавлений и правок (новый payload коммита) | **`262,646 B` (`256.49 KiB`)** |
| Итоговое дерево `main` после коммита | **`449` файлов / `451,625,023 B` (`430.70 MiB`)** *(вместо `648` файлов / `1,435.72 MiB`)* |

### Добавленные файлы (`A`, `7` шт.)
- `A` `ASSET_DUPLICATE_AUDIT.md`
- `A` `ASSET_STAGING_IMPLEMENTATION_REPORT.md`
- `A` `ASSET_STAGING_PLAN.md`
- `A` `ASSET_STAGING_VALIDATION.json`
- `A` `GITHUB_CLEANUP_PLAN.md`
- `A` `GITHUB_PRE_SYNC_AUDIT.md`
- `A` `tools/qa_staging/stage_qa_assets.py`

### Изменённые файлы (`M`, `2` шт.)
- `M` `.gitignore`
- `M` `qa_android_lab/app/build.gradle.kts`

### Снятые с отслеживания Git (`D`, `206` шт.)
- Ровно точный список из раздела 7 `GITHUB_CLEANUP_PLAN.md` (`98` `qa_assets/**/*.glb` + `18` `Assets_LOD/*/*_LOD0.glb` + `2` `Assets_Optimized_UVFixed/lods/*/*_LOD0.glb` + `6` `Assets_Original/local_models/*` кроме `btr80a.glb` + `8` `Assets_Original/local_textures/*` + `2` неиспользуемых `drive/` файла + `35` APK/томов + `36` `.godot/` + `1` `backups/pre_recovery_20261220.tar.gz`).
- Сверх списка **ни один файл не удалялся**.
- Физическое наличие на диске после `git rm --cached`: **`206/206` сохранены**.

### Выдержка из `git diff --cached --stat`
```text
 .gitignore                                         |   66 ++
 ASSET_DUPLICATE_AUDIT.md                           |  247 ++++
 ASSET_STAGING_IMPLEMENTATION_REPORT.md             |  105 ++
 ASSET_STAGING_PLAN.md                              |  208 ++++
 ASSET_STAGING_VALIDATION.json                      | 1205 ++++++++++++++++++++
 GITHUB_CLEANUP_PLAN.md                             |  644 +++++++++++
 GITHUB_PRE_SYNC_AUDIT.md                           |  561 +++++++++
 qa_android_lab/app/build.gradle.kts                |   18 +
 tools/qa_staging/stage_qa_assets.py                |  644 +++++++++++
...
 215 files changed, 3698 insertions(+), 399 deletions(-)
```

---

## 3. Результаты проверок

| Проверка | Результат |
|---|---|
| `git status` (нет незастейдженных правок и лишних untracked) | **PASS** (`0` unstaged, `0` untracked visible) |
| Проверка сохранности 4 канонических Drive GLB + `PURE_3` + `qa_manifest.json` + `.gdignore` | **PASS** (все присутствуют в Git-индексе) |
| Проверка `12` скриншотов `public/assets/aistudio/` | **PASS** (`12/12` в индексе без изменений) |
| Проверка отсутствия удаления уникальных игровых ресурсов (`app/src/main/assets/`, `Assets_Optimized/`, `Assets_LOD/` LOD1–3, `Assets_Optimized_UVFixed/` кроме LOD0, `Assets_Textures/`) | **PASS** (`0` нарушений) |
| Проверка секретов и личных данных во всех `9` добавленных/изменённых файлах | **PASS** *(см. важное примечание ниже)* |
| Чистый пост-клинап снимок (строго `git ls-files --cached`, `0` GLB в `qa_assets/`) → `stage_qa_assets.py` | **PASS** (`[QA_STAGING] mode=stage status=PASS expected=98 final=98 copied=98 skipped=0 would_copy=0 bytes=409278776 (390.32 MiB) missing_src=0 missing_dst=0 size_mismatch=0 sha_mismatch=0 stray=0 io_err=0`) |
| `stage_qa_assets.py --check` в чистом пост-клинап снимке | **PASS** (`[QA_STAGING] mode=check status=PASS expected=98 final=98 copied=0 skipped=98 would_copy=0 bytes=409278776 (390.32 MiB) missing_src=0 missing_dst=0 size_mismatch=0 sha_mismatch=0 stray=0 io_err=0`) |
| `./gradlew -p qa_android_lab :app:stageQaAssets --no-daemon` (повторный, поверх готовых `98` GLB) | **PASS** (exit `0`) |
| `./gradlew -p qa_android_lab :app:stageQaAssets --no-daemon` (**с пустого `qa_assets/`, `0` GLB!**) | **PASS** (exit `0`, восстановил `98/98` GLB!) |

Вывод Gradle `:app:stageQaAssets` (с готовых GLB):
```text
  > Task :app:stageQaAssets
  [QA_STAGING] mode=stage status=PASS expected=98 final=98 copied=0 skipped=98 would_copy=0 bytes=409278776 (390.32 MiB) missing_src=0 missing_dst=0 size_mismatch=0 sha_mismatch=0 stray=0 io_err=0
  BUILD SUCCESSFUL in 37s
```

Вывод Gradle `:app:stageQaAssets` (с полностью пустого `qa_assets/`):
```text
  > Task :app:stageQaAssets
  [QA_STAGING] mode=stage status=PASS expected=98 final=98 copied=98 skipped=0 would_copy=0 bytes=409278776 (390.32 MiB) missing_src=0 missing_dst=0 size_mismatch=0 sha_mismatch=0 stray=0 io_err=0
  BUILD SUCCESSFUL in 32s
```

### Важное примечание по приватности (найдено и устранено в staged-копии)
- Сканер секретов обнаружил буквальный личный e-mail в строке `45` файла `GITHUB_PRE_SYNC_AUDIT.md` (он был процитирован в тексте отчёта).
- В **staged-копии** `/tmp/last_tank_cleanup_clone/GITHUB_PRE_SYNC_AUDIT.md` этот адрес заменён на `<redacted>` и файл повторно проиндексирован (`git add`). Повторное сканирование: **`0` попаданий**. *(Локальный файл в корне рабочего пространства не изменялся.)*

---

## 4. Соблюдение строгих ограничений

- История Git **не переписывалась**.
- `git commit`, `git push`, `force push`, удаление ветки `main` и GitHub Actions **не выполнялись**.
- Физически **ни один файл не удалён** (`206/206` остались в `/tmp/last_tank_cleanup_clone`).
- Игровая логика, модели, текстуры и `12` скриншотов `public/assets/aistudio/` **не изменялись**.
- APK **не собирался**.

---

## 5. Следующий шаг (ожидается подтверждение)

Если итоговый состав устраивает, подтвердите создание локального коммита в `/tmp/last_tank_cleanup_clone` (например, с включением данного `GITHUB_CLEANUP_RESULT.md` или без него) и — отдельным решением — обычный `git push origin main` (без `--force`).

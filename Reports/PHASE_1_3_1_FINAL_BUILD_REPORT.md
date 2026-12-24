# LAST TANK — PHASE 1.3.1 FINAL BUILD REPORT

**Дата:** 2026-12-24  
**Репозиторий:** `tinycanadian81-creator/Last` (`main`)  
**Рабочий каталог:** `/app/applet`  
**Движок / Рендерер:** Godot `4.8.0.stable` | `GL Compatibility` | Android ARM64  
**Статус:** **ОЖИДАЕТ ДЕЙСТВИЯ ПОЛЬЗОВАТЕЛЯ (Sync to GitHub)** — в контейнере нет `.git`, `gh` CLI и токена записи в GitHub, поэтому синхронизация PHASE 1.3.1 и новый запуск CI (`Run #5`) не могут быть выполнены агентом автоматически.

---

## 1. Pre-Sync Check и разделение изменений

### Текущее состояние Git / GitHub
- **Локальный `.git`:** отсутствует (`fatal: not a git repository`).
- **Удалённая ветка `main` (проверено read-only):**
  - `HEAD`: `dccae24e464a760c3cf78a4979f8e5d7f543c2e2`
  - Дата: `2026-12-24T11:09:56Z`
  - Сообщение: `feat(core): add RTS foundation infrastructure and diagnostics`

### 1.1. Изменения PHASE 1.3.1 (готовы к Sync to GitHub — ровно 5 файлов + этот отчёт)
Сравнение SHA-1 blob-хэшей с `dccae24e464a760c3cf78a4979f8e5d7f543c2e2` показало **0 посторонних изменений и 0 удалённых файлов**.

| Статус vs `main` | Размер (Б) | SHA-256 | Файл |
|---|---:|---|---|
| `MODIFIED` | 4393 | `7fd59f05eccd98e27bbb2287de531169183e0b52e12e796e4f84f5b68f9e5c5e` | `app/src/main/assets/scripts/core/AssetRegistry.gd` |
| `MODIFIED` | 10659 | `93426fe7d7bafcdc36878cf978ad1dda018c405f7aa081b5f75b469e8c49f91b` | `app/src/main/assets/scripts/core/ExternalAssetLoader.gd` |
| `MODIFIED` | 10288 | `52e7c2f317774d5a4f936383b25efbf459061b4868726dfe8e0be5bd880264d2` | `app/src/main/assets/scripts/zombies/ZombieAnimation.gd` |
| `MODIFIED` | 13740 | `7a06043f598c54967e9f1746e4183e8a30f96789ffc012d3d0a561314332e0ed` | `app/src/main/assets/scripts/zombies/ZombieSystem.gd` *(только `_last_effects` для очистки теней)* |
| `NEW` | 20367 | `63b724bd8e343c16d7727ea247fcbd17d5086b85776650b4423e0d5e0f34727b` | `Reports/PHASE_1_3_1_ZOMBIE_VISUAL_REPORT.md` |

*(Также создан данный отчёт `Reports/PHASE_1_3_1_FINAL_BUILD_REPORT.md`.)*

### 1.2. Изменения PHASE 1 / PHASE 1.1 / PHASE 1.2 (УЖЕ опубликованы в `dccae24e464a`)
Все **17** файлов предыдущих этапов уже находятся в `main`:
- **9 новых RTS/UI-скриптов:** `RtsTypes.gd`, `RtsUnitData.gd`, `RtsUnitRegistry.gd`, `RtsCameraController.gd`, `SelectionManager.gd`, `CommandSystem.gd`, `RtsCoreBootstrap.gd`, `RtsResponsiveLayout.gd`, `RtsHudShell.gd`.
- **5 изменённых ранее скриптов:** `EventBus.gd` (`+8/-0`), `GameMain.gd` (`+10/-0`), `MissionController.gd` (`+5/-1`), `CivilianRescueGroup.gd` (`+4/-0`), `ZombieSystem.gd` (`+6/-0` — логи `[DIAG][M2]`).
- **3 отчёта:** `PHASE_1_1_VALIDATION_REPORT.md`, `RTS_TRANSFORMATION_AUDIT.md`, `Reports/PHASE_1_2_BUILD_VALIDATION.md`.

### 1.3. Контроль ограничений и запрещённых файлов
- **Посторонние изменения** в `app/build.gradle.kts`, `qa_android_lab/app/build.gradle.kts`, `tools/`, `gradle/`: **отсутствуют (`[]`)**.
- **`app/src/main/assets/models/external/ghoul_animation.glb`:** совпадает с GitHub `main` байт-в-байт (`753588` Б, Git SHA-1 `7c8e38b94c6a13fb4323b4706b20c43116fde924`, SHA-256 `d351ad04ed5c58c2b2af0040c150e3bfb1cf7c7cc9524d36ae5a0c3107c3e921`).
- **`.github/workflows/android-ci.yml`:** совпадает с GitHub `main` (CI/CD **не изменён**).
- **`Reports/PHASE_1_3_1_ZOMBIE_VISUAL_REPORT.md`:** присутствует (`20367` Б) и соответствует фактическим правкам.
- **Локальные исключённые артефакты (покрыты `.gitignore`, в Git не попадают):** `./debug.keystore`, `./app/build/outputs/apk/debug/app-debug.apk`, `./.build-outputs/app-debug.apk`.

---

## 2. Commit SHA и GitHub Actions Run ID

- **Commit SHA с правками PHASE 1.3.1:** **ЕЩЁ НЕ СОЗДАН** (требуется **Sync to GitHub** пользователем).
- **Последний опубликованный Commit SHA (baseline БЕЗ PHASE 1.3.1):** `dccae24e464a760c3cf78a4979f8e5d7f543c2e2`.
- **GitHub Actions Run ID для PHASE 1.3.1:** **ЕЩЁ НЕ ЗАПУЩЕН** (автоматически стартует после Sync в `main`).
- **Последний завершённый Run ID (baseline БЕЗ PHASE 1.3.1):** **Run `#4` (`51572475918`)** — `https://github.com/tinycanadian81-creator/Last/actions/runs/51572475918` (`conclusion=success`, все шаги успешны).

---

## 3. Результат сборки

- **PHASE 1.3.1 (новая сборка):** **НЕ ВЫПОЛНЯЛАСЬ** — ожидает синхронизации в GitHub.
- **Справочный baseline — Run `#4` (`dccae24e464a`, БЕЗ правок PHASE 1.3.1):**
  - `Headless import main game (Godot 4.8)`: `success`
  - `Build main game ARM64 Debug APK`: `success`
  - `Stage QA Lab assets` / `Headless import QA Lab` / `Build QA Lab ARM64 Debug APK`: `success`
  - `Verify contents of both built APKs`: `success`
  - `Upload ARM64 Debug APK artifacts`: `success`

---

## 4. Размер основного APK, SHA-256 и список артефактов

- **Для PHASE 1.3.1:** размер основного APK и SHA-256 **не получены** (новая сборка не запускалась).
- **Справочный baseline — Run `#4` (`51572475918`, БЕЗ PHASE 1.3.1):**
  - Опубликованный артефакт: `last-tank-arm64-debug-apks` (`expired=False`)
  - Размер архива артефакта: `399582825` байт (~381.07 MiB)
  - SHA-256 digest архива (GitHub): `sha256:6c084419c69a7d8c0a450c32e3e3afd699299ffaa0a75defd34585eb92e7a817`
  - Отдельные размеры и SHA-256 обоих APK внутри архива (`SHA256SUMS.txt`) недоступны без авторизованного скачивания артефакта из GitHub Actions.

---

## 5. Результаты проверки ресурсов

- **`ghoul_animation.glb` в репозитории:** проверен и не повреждён (`753588` Б, SHA-256 `d351ad04...`, `1` скин `94` кости, `4` анимации `idle`/`walk`/`run`/`shoot`, встроенный PNG `256×256` RGB с валидными CRC).
- **`.import` для `ghoul_animation.glb`:** в Git отсутствует; генерируется автоматически на шаге `Headless import main game (Godot 4.8)` в CI.
- **Наличие `ghoul_animation.glb` и `.godot/imported/` внутри нового APK PHASE 1.3.1:** **не проверено**, так как новый Run `#5` ещё не стартовал (в workflow уже есть шаг `Verify contents of both built APKs`).

---

## 6. Что требует ручной проверки на Samsung Galaxy Z Fold4

После того как вы выполните **Sync to GitHub**, дождётесь успешного прогона нового GitHub Actions workflow и установите свежий ARM64 APK:

1. Проверить, что ближние зомби (`< 36 м`) стоят **точно над своими контактными тенями** на уровне земли (`y = 0`), без ухода под землю и без смещения на ~30 м.
2. Проверить отображение текстуры плоти (`256×256` PNG / `ETC2/ASTC`) у **Tier 0** зомби и босса под `GL Compatibility` (`Adreno 730`).
3. Проверить отсутствие **T-позы** при спавне, при входе/выходе зомби из радиуса `36–44 м` и после перезапуска миссии.
4. Проверить воспроизведение `idle`, `walk`, `run` и визуальный вид двуручной атаки `shoot` (учитывая её обрыв на `0.48–0.74 с` из-за `STATE_ATTACK`).
5. Проверить отсутствие «остаточных» теней после перезапуска миссии, выхода в меню или убийства босса.
6. Снять `logcat` при запуске и проверить ошибки шейдеров/текстур/GLTF:
   ```bash
   adb logcat -v time | grep -E "godot|Godot|AssetRegistry|DIAG\]\[M2|GLES|Adreno|FATAL"
   ```

**Ограничение:** проверка на устройстве не выполнялась, игра не объявляется проверенной на Galaxy Z Fold4. **PHASE 1.3.2 не начиналась. Работа остановлена в ожидании Sync to GitHub пользователем.**

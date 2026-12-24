# LAST TANK — PHASE 1.2: СИНХРОНИЗАЦИЯ С GITHUB И ВАЛИДАЦИЯ ANDROID-СБОРКИ

**Дата:** 2026-12-24  
**Реальный рабочий каталог:** `/app/applet`  
**Целевой репозиторий:** `https://github.com/tinycanadian81-creator/Last` (`main`)  
**Статус публикации PHASE 1 и PHASE 1.1:** **ОСТАНОВЛЕНО (ЗАБЛОКИРОВАНО)** — локальный репозиторий `.git` и авторизация записи в GitHub в текущей среде отсутствуют.  
**Граница этапа:** `.github/workflows/android-ci.yml` не изменялся, `M1A2 Abrams` не возвращался, фиктивная интеграция Урал-МРАП не создавалась, **PHASE 2 не начиналась**.

---

## 1. GitHub commit и branch

- **Локальное состояние (`/app/applet`):**
  - `.git` отсутствует: `git rev-parse --show-toplevel`, `git branch -a`, `git rev-parse HEAD`, `git status --short`, `git remote -v` → `fatal: not a git repository (or any of the parent directories): .git`.
  - Авторизация и CLI для записи в GitHub отсутствуют: `gh` не установлен, переменные `GITHUB_TOKEN` / `GH_TOKEN` не заданы, `~/.git-credentials` и `~/.config/gh` отсутствуют.
  - **Новый commit (`feat(rts): add RTS foundation and validation fixes`) не создан. `push` в `main` не выполнен.**
- **Проверенное (read-only) состояние удалённого GitHub:**
  - Ветка: `main`
  - Текущий `HEAD`: `5447df76acda0de999dba770627c0244a5f83099`
  - Дата commit: `2026-12-23T12:14:46Z`
  - Сообщение: `ci: add Godot 4.8 binary setup and headless import to workflow`
  - Файл `.github/workflows/android-ci.yml` локально (`19687` байт) **полностью идентичен** версии в `main`.

---

## 2. Опубликованные файлы

**Фактически опубликовано в GitHub в рамках PHASE 1.2: `0` файлов** (публикация заблокирована отсутствием `.git` и прав записи).

### Подготовленный и сверенный с `main` (`5447df76acda`) список из 16 файлов PHASE 1 / PHASE 1.1

| Статус vs `main` | Размер (Б) | SHA-256 | Путь |
|---|---:|---|---|
| `NEW_LOCAL_ONLY` | 1207 | `b3f20045322f547712e5fc7ab5089a37fdc8fa1d812ee7e58ddb405f8697532b` | `app/src/main/assets/scripts/rts/core/RtsTypes.gd` |
| `NEW_LOCAL_ONLY` | 4718 | `3a4fe89e4d8fc2b99a8829fdd021bce74a9759775e2c4a1d17ed117549559a59` | `app/src/main/assets/scripts/rts/units/RtsUnitData.gd` |
| `NEW_LOCAL_ONLY` | 4760 | `323edad9f830664e3a4d00a066573cadb822342f51c040be7d5194a41ca4ffe1` | `app/src/main/assets/scripts/rts/units/RtsUnitRegistry.gd` |
| `NEW_LOCAL_ONLY` | 7989 | `9c436c81649b91bab29eee25ff9ed594b79db834c295d48a0318553d803a58ab` | `app/src/main/assets/scripts/rts/camera/RtsCameraController.gd` |
| `NEW_LOCAL_ONLY` | 2765 | `13fa56341b96a88dbbfd1ae15fd21a006abe33f22fe496be2c1fbe6ca03b9993` | `app/src/main/assets/scripts/rts/selection/SelectionManager.gd` |
| `NEW_LOCAL_ONLY` | 2973 | `843521a8e1b13fb06b8632b2dabe2148fd246c5e93f456b5e19248f0a790bcbd` | `app/src/main/assets/scripts/rts/commands/CommandSystem.gd` |
| `NEW_LOCAL_ONLY` | 2849 | `d2f69eb9a8ef0fb65497b8e0de953f9fe4ec71401d29c74ddb72eeed6989286a` | `app/src/main/assets/scripts/rts/core/RtsCoreBootstrap.gd` |
| `NEW_LOCAL_ONLY` | 2160 | `67852729992c243e02d61d5717ca95616f6eec50f0e1d3f54f04cf6dd95ad60b` | `app/src/main/assets/scripts/ui/rts/RtsResponsiveLayout.gd` |
| `NEW_LOCAL_ONLY` | 4557 | `f6f0c80f660435357a9f863da6f2930a5d7352541e7ecc5af649a1b8a80aaded` | `app/src/main/assets/scripts/ui/rts/RtsHudShell.gd` |
| `MODIFIED (+8/-0)` | 1067 | `89bdfab38780903e560e6b6492b5f198f25b993556b48ef911237619168cb543` | `app/src/main/assets/scripts/core/EventBus.gd` |
| `MODIFIED (+10/-0)` | 30684 | `3dfb4bb420892739aad308cbbe9a7ce478e5b593b101c8517f304e0961328e28` | `app/src/main/assets/scripts/core/GameMain.gd` |
| `MODIFIED (+5/-1)` | 12187 | `842dbc1e67e2e88a459ab9cd41fe30d1b401274b5993deca165152a5e8effc1d` | `app/src/main/assets/scripts/core/MissionController.gd` |
| `MODIFIED (+6/-0)` | 13671 | `4e5e361da9a0d23e3adcff785b1c1ec340d3a36b64a6779855886453f75f5649` | `app/src/main/assets/scripts/zombies/ZombieSystem.gd` |
| `MODIFIED (+4/-0)` | 5219 | `d32dd32d2fea9a44df3de64c1087b83a765cbecff985743240edc0e8cfb999ab` | `app/src/main/assets/scripts/units/CivilianRescueGroup.gd` |
| `NEW_LOCAL_ONLY` | 17143 | `93a11ebbe8db7356af69f63efd6eaeb60a3c2be2867f5c885d3445bf53b2b105` | `PHASE_1_1_VALIDATION_REPORT.md` |
| `NEW_LOCAL_ONLY` | 55894 | `d48304c2b2e8db7bd9787d144e4ab830588830e78292ea7f4c699fcadbaa386a` | `RTS_TRANSFORMATION_AUDIT.md` |

*(Также создан данный отчёт `Reports/PHASE_1_2_BUILD_VALIDATION.md`. Проверка diff пяти изменённых GDScript-файлов подтвердила только сигналы RTS в `EventBus.gd`, однократное создание `_rts_core` в `GameMain.gd` и диагностические логи `[DIAG][M2]` + guard для `truck_node` в `CivilianRescueGroup.gd`. Запрещённые файлы вроде `./.build-outputs/app-debug.apk`, `debug.keystore*`, `.env`, `.godot/` и кэши покрыты `.gitignore` и в публикацию не входят.)*

---

## 3. Результат Godot import

- **Для PHASE 1 + PHASE 1.1:** **НЕ ВЫПОЛНЯЛСЯ** (изменения ещё не отправлены в GitHub; локальный бинарник Godot 4.8 в контейнере отсутствует).
- **Справочный baseline — текущий `main` (`5447df76acda`, Run #3 `51329656069`, БЕЗ кода PHASE 1/1.1):**
  - `Headless import main game (Godot 4.8)`: `success`
  - `Headless import QA Lab (Godot 4.8)`: `success`

---

## 4. Результат обеих Android-сборок

- **Для PHASE 1 + PHASE 1.1:** **НЕ ВЫПОЛНЯЛИСЬ** (запуск GitHub Actions workflow после push невозможен, так как push заблокирован).
- **Справочный baseline — текущий `main` (`5447df76acda`, Run #3 `51329656069`, БЕЗ кода PHASE 1/1.1):**
  - `Build main game ARM64 Debug APK`: `success`
  - `Build QA Lab ARM64 Debug APK`: `success`
  - `Verify contents of both built APKs`: `success`
  - `Package APK artifacts and SHA256SUMS.txt`: `success`
  - `Upload ARM64 Debug APK artifacts`: `success`

---

## 5. Ссылки на artifacts

- **Для PHASE 1 + PHASE 1.1:** **отсутствуют** (сборка с новыми RTS-файлами не запускалась).
- **Справочный baseline (Run #3, commit `5447df76acda`):**
  - Workflow run: `https://github.com/tinycanadian81-creator/Last/actions/runs/51329656069`
  - Артефакт: `last-tank-arm64-debug-apks` (`expired=False`) — **не содержит** изменения PHASE 1 / PHASE 1.1.

---

## 6. Размеры и SHA-256

- **Для PHASE 1 + PHASE 1.1:** размеры и SHA-256 обеих ARM64 APK **не получены**, так как сборка не запускалась.
- **Справочный baseline (архив артефакта Run #3, commit `5447df76acda`):**
  - `last-tank-arm64-debug-apks`: `399568031` байт (~381.06 MiB)
  - GitHub digest архива: `sha256:3d6b3b5f47ce426cd57ae9a0955718fa2446964f9a5beef8ea340e1680117104`
  - Отдельные размеры и SHA-256 файлов внутри zip (`SHA256SUMS.txt`, оба APK) недоступны без авторизованного скачивания артефакта из GitHub Actions.
- *Справка по Run #2 (`e40009c533b5`, без headless import): `370993696` байт, `sha256:11adcc068d78338466df9c57c172fb26a61a9949ffdc87ec14c47aefd3eb5e94`.*

---

## 7. Непроверенные моменты и ограничения

1. **Блокер публикации и CI для PHASE 1 / 1.1:** в `/app/applet` отсутствует каталог `.git`, `gh` CLI и токены/ключи записи в GitHub. Для синхронизации используйте встроенную панель GitHub в AI Studio (кнопка **GitHub** в чате) или локальный `git` с авторизацией, используя commit message `feat(rts): add RTS foundation and validation fixes`.
2. **Непроверенная компиляция Godot 4.8 для PHASE 1 / 1.1:** 9 новых и 5 изменённых GDScript-файлов ещё не проходили headless-импорт и Gradle-сборку в GitHub Actions.
3. **Устройство Samsung Galaxy Z Fold4 не тестировалось:** даже успешный baseline Run #3 (сборка без RTS-слоя) и будущий успешный CI-прогон с RTS-слоем **не подтверждают** отсутствие чёрного экрана, корректность раскладки Fold4 или производительность в рантайме без реальной установки и проверки APK.
4. **Вылет второй миссии (`village_evac`) НЕ объявлен исправленным:** причина не подтверждена; требуется Logcat с Galaxy Z Fold4.
5. **Урал-МРАП:** оригинальный файл `Ural_MRAP_Last_Tank_v2.glb` отсутствует; интеграция не выполнялась и заглушки не создавались.
6. **Остановка перед PHASE 2:** дальнейшие действия (проверка нового CI-прогона после push и переход к PHASE 2) ожидают отдельного подтверждения пользователя.

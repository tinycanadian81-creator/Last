# CI Signing & QA Staging Readiness Audit — LAST TANK

Дата: 2026-12-23  
Проверенная ветка GitHub: `tinycanadian81-creator/Last` (`main`, HEAD `0a06034d8b35c9c0db79974b44daa41daf8ba966`)  
Ограничения: `signingConfigs` не изменялись, ключи не создавались и не добавлялись в репозиторий, GitHub Actions workflow не создавался, APK не собирался, операции `commit`/`push`/`reset`/`clean`/`checkout` не выполнялись.

---

## 1. Исправление QA Asset Staging

В `tools/qa_staging/stage_qa_assets.py` изменена **только одна строка** (строка 37, словарь `ORIG_MAP`):

```diff
-    "btr80a": "Assets_Original/local_models/btr80a.glb",
+    "btr80a": "app/src/main/assets/models/vehicles/btr80a/btr80a.glb",
```

- Удалённый дубликат `Assets_Original/local_models/btr80a.glb` **не восстанавливался** (в GitHub `main` отсутствует).
- Остальные 97 источников, `qa_android_lab/app/src/main/assets/qa_assets/qa_manifest.json`, ожидаемые размеры и контрольные суммы SHA-256 **не изменялись**.
- Размер файла `tools/qa_staging/stage_qa_assets.py`: `644` строки (без изменений).

### Результаты проверки на чистом состоянии репозитория

Симуляция выполнялась во временном каталоге с полным набором канонических источников и **без** `Assets_Original/local_models/btr80a.glb`:

| Проверка | Код выхода | Статус | `expected` | `final` | `copied` | `skipped` | `missing_src` | `size_mismatch` | `sha_mismatch` | `stray` | `io_err` |
|---|---:|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| 1-й запуск (пустая папка) | 0 | **PASS** | 98 | 98 | 98 | 0 | 0 | 0 | 0 | 0 | 0 |
| 2-й запуск (идемпотентность) | 0 | **PASS** | 98 | 98 | 0 | 98 | 0 | 0 | 0 | 0 | 0 |
| Режим `--check` | 0 | **PASS** | 98 | 98 | 0 | 98 | 0 | 0 | 0 | 0 | 0 |

- Общий объём staging: `409,278,776 B` (`390.32 MiB`).
- `orig/btr80a.glb`: скопирован из `app/src/main/assets/models/vehicles/btr80a/btr80a.glb` (`14,488,020 B`, SHA-256 `473744d831b97ef80c7fdf607ec4536757942fddead78418b28572efdfb43b2e`), при повторном запуске `action=skipped`.
- Сверка с `ASSET_STAGING_VALIDATION.json`: `size_diff = 0`, `sha256_diff = 0`, `src_rel_diff = 1` (только `orig/btr80a.glb`).

> **Важно:** правка `tools/qa_staging/stage_qa_assets.py` сейчас находится только в локальном рабочем каталоге `/app/applet` и ещё **не опубликована** в GitHub `main`.

---

## 2. Аудит `signingConfigs`

### Основная игра — `app/build.gradle.kts` (строки 42–72)

| Build Type | `signingConfig` | `storeFile` | `storePassword` | `keyAlias` | `keyPassword` |
|---|---|---|---|---|---|
| `debug` | `debugConfig` | `${rootDir}/debug.keystore` (корень репо) | `"android"` (в Gradle) | `"androiddebugkey"` (в Gradle) | `"android"` (в Gradle) |
| `release` | `release` | `System.getenv("KEYSTORE_PATH") ?: "${rootDir}/my-upload-key.jks"` | `System.getenv("STORE_PASSWORD")` | `"upload"` (в Gradle) | `System.getenv("KEY_PASSWORD")` |

### QA Lab — `qa_android_lab/app/build.gradle.kts` (строки 26–45)

| Build Type | `signingConfig` | `storeFile` | `storePassword` | `keyAlias` | `keyPassword` |
|---|---|---|---|---|---|
| `debug` | `qaDebug` | `${rootDir}/../debug.keystore` (корень репо) | `"android"` (в Gradle) | `"androiddebugkey"` (в Gradle) | `"android"` (в Gradle) |
| `release` | `qaDebug` | `${rootDir}/../debug.keystore` (корень репо) | `"android"` (в Gradle) | `"androiddebugkey"` (в Gradle) | `"android"` (в Gradle) |

Особенности:
- Обе сборки QA Lab (`debug` и `release`) используют общий `debug.keystore` из корня репозитория. Отдельного release-ключа у QA Lab нет.
- У основной игры `release` использует фиксированный `keyAlias = "upload"` — upload-ключ в CI обязан содержать именно этот alias.
- `gradlew`, `gradle/wrapper/gradle-wrapper.jar`, `gradle/wrapper/gradle-wrapper.properties` присутствуют в GitHub `main` как для корня, так и для `qa_android_lab/` (файлов `gradlew.bat` нет, для Linux runner используется `./gradlew`).
- Плагин `google-services` настроен с `MissingGoogleServicesStrategy.WARN` и `googleServices.missing.passthrough=true` (`gradle.properties:28`), поэтому отсутствие `google-services.json` сборку не блокирует.

---

## 3. Проверка отсутствия ключей в Git

| Проверка | Результат |
|---|---|
| `debug.keystore` в GitHub `main` (`0a06034d`) | **Отсутствует** (`False`) |
| `debug.keystore.base64` в GitHub `main` (`0a06034d`) | **Отсутствует** (`False`) |
| `my-upload-key.jks` в GitHub `main` (`0a06034d`) | **Отсутствует** (`False`) |
| Поиск `*.keystore`, `*.jks`, `*.base64`, `*.p12`, `*.pfx`, `*.pem`, `*.key`, `upload-key` в `main` | **0 совпадений** |
| История коммитов (проверка клона) на keystore/jks/base64 | **0 совпадений** |
| `.gitignore` (строки 19–22, 79–81) | Исключает `debug.keystore`, `debug.keystore.base64`, `*.jks`, `*.keystore`, `google-services.json`, `*.pem`, `*.key`, `.env` |

Локальное состояние в `/app/applet` (только метаданные, содержимое ключей не читалось):
- `debug.keystore`: присутствует (`2,650 B`), вне Git.
- `debug.keystore.base64`: присутствует (`3,536 B`), вне Git.
- `my-upload-key.jks`: **отсутствует**.
- `.env`, `google-services.json`, `app/google-services.json`: **отсутствуют**.

---

## 4. Требования для сборки на чистом GitHub runner

### A. Debug (основная игра `app`) и Debug/Release (QA Lab)

- **Требуемый файл:** `./debug.keystore` в корне репозитория (`storePassword=android`, `keyAlias=androiddebugkey`, `keyPassword=android`).
- **Переменные окружения:** не требуются (значения заданы в Gradle).
- **Рекомендуемый GitHub Secret:**
  - `DEBUG_KEYSTORE_BASE64` — base64-кодированное содержимое `debug.keystore`. На runner декодируется в `${GITHUB_WORKSPACE}/debug.keystore` перед запуском Gradle (сохраняет совместимость подписи с предыдущими debug/QA-установками).
- **Альтернатива (если совместимость подписи не нужна):** генерация временного `debug.keystore` на runner через `keytool -genkeypair` с теми же `alias=androiddebugkey`, `storepass=android`, `keypass=android`.

### B. Release (основная игра `app`)

- **Требуемый файл:** upload keystore (`.jks`) с обязательным `keyAlias = "upload"`.
- **Обязательные GitHub Secrets:**

| GitHub Secret | Назначение | Куда передаётся на runner |
|---|---|---|
| `RELEASE_KEYSTORE_BASE64` | Base64-содержимое upload `.jks` с alias `"upload"` | Декодируется во временный файл, например `${{ runner.temp }}/my-upload-key.jks` (либо `${GITHUB_WORKSPACE}/my-upload-key.jks`) |
| `STORE_PASSWORD` | Пароль хранилища keystore | Env var `STORE_PASSWORD` |
| `KEY_PASSWORD` | Пароль приватного ключа `"upload"` | Env var `KEY_PASSWORD` |

- **Переменная окружения в шаге сборки (если файл декодирован вне корня репо):**
  - `KEYSTORE_PATH=${{ runner.temp }}/my-upload-key.jks`
- Временные файлы keystore необходимо удалять в post-step (`if: always()`), а секреты никогда не выводить в логи.

### C. Прочие требования runner

- Linux runner с JDK 17/21 (Gradle `sourceCompatibility/targetCompatibility = JavaVersion.VERSION_11`), Android SDK (`compileSdk = 36`, minor API level 1), Python 3 (stdlib, для `tools/qa_staging/stage_qa_assets.py`).
- Выполнение `./gradlew` для основной игры и `./gradlew -p qa_android_lab` для QA Lab.

---

## 5. Вердикт

**`NOT READY FOR CI`** (в текущем состоянии GitHub `main`)

Причины:
1. Исправление `tools/qa_staging/stage_qa_assets.py` (строка 37) выполнено локально и проверено (**PASS**, 98/98, идемпотентно), но ещё **не опубликовано** в GitHub `main`.
2. Для сборки **debug / QA Lab** в GitHub ещё не добавлен секрет `DEBUG_KEYSTORE_BASE64` (либо не зафиксировано решение генерировать временный debug-ключ в workflow).
3. Для сборки **release основной игры** отсутствует upload-ключ (`my-upload-key.jks` отсутствует и локально, и в Git) и не настроены секреты `RELEASE_KEYSTORE_BASE64`, `STORE_PASSWORD`, `KEY_PASSWORD`.
4. В репозитории ещё отсутствуют файлы `.github/workflows/*.yml`.

После публикации `tools/qa_staging/stage_qa_assets.py` и добавления `DEBUG_KEYSTORE_BASE64` + workflow-файла ветка будет готова к CI-сборкам **debug** и **QA Lab**. Для CI **release** основной игры дополнительно потребуются upload keystore (`alias=upload`) и три release-секрета выше.

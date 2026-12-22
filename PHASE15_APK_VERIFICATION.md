# PHASE 15 — APK VERIFICATION & SESSION A REPORT

**Session:** **SESSION A** (`PHASE 15.0`, `PHASE 15.1`, `PHASE 15.7`)  
**Target device:** Samsung Galaxy Z Fold4 (`SM-F936B`, Android 16, Adreno 730, `arm64-v8a`)  
**Physical-device status:** **NOT TESTED** (developer has not yet installed/run this build on hardware; no screenshots, videos, or Adreno 730 telemetry exist yet).

---

## 1. Verification Type Classification

| Check | Verification Type | Status |
|---|---|---|
| APK existence, size, SHA-256, signing, badging, embedded inventory | **APK Inspection (real disk read)** | ✅ PASS |
| Main-game independence (`applicationId`, no `Main.tscn`/gameplay scripts) | **APK Inspection** | ✅ PASS |
| Header/HUD, `PASS`/`FAIL`/`NOT TESTED`, offline JSON/MD export logic | **Headless Verification (Godot 4.8)** | ✅ PASS |
| All 98 GLB model loads (from Phase 14 headless run; GLBs unchanged in 15.1/15.7) | **Headless Verification (Godot 4.8)** | ✅ PASS |
| Adreno 730 FPS, visual rendering, lighting, animations, touch ergonomics | **Physical-Device Testing** | ⏳ **Awaiting developer evidence** |
| Folded / unfolded Samsung Galaxy Z Fold4 screen screenshots & video | **Awaiting Screenshots / Video** | ⏳ **Not provided yet** |

---

## 2. PHASE 15.0 — Baseline & Updated QA APK Verification

### 2.1. Initial Phase 14 APK (`v1.0-qa`, verified BEFORE Phase 15.1/15.7 edits)
- **Path:** `qa_android_lab/app/build/outputs/apk/debug/app-debug.apk`
- **Size:** `480,520,944 B` (`458.26 MiB`)
- **SHA-256:** `792a4f605dae2e39b47c1114a975d027f5f1ec3f188ab429bbd0cf5e61da1ba0`
- **Package / Version:** `com.aistudio.deaddrift.xkmpqz.qalab`, `versionCode=1`, `versionName='1.0-qa'`, `targetSdk=36` (Android 16)
- **Native ABI:** `arm64-v8a` only (`lib/arm64-v8a/libgodot_android.so` present)
- **Signing:** APK Signature Scheme v2 = `true`, `CN=Android Debug, O=Android, C=US`, SHA-256 `3aecf45365d0831c330c5a9a847f67794c83844c79525cbb5722f247bd5cd8ab`
- **Permissions:** only `DYNAMIC_RECEIVER_NOT_EXPORTED_PERMISSION` (no internet, storage, camera, location, or personal data permissions).

### 2.2. Updated Phase 15 QA APK (`v1.1-qa`, current file on disk)
Rebuilt solely to include `PHASE 15.1` (Device Test Mode HUD) and `PHASE 15.7` (strict 3-state offline reporting):
- **Path:** `qa_android_lab/app/build/outputs/apk/debug/app-debug.apk`
- **Size:** **`480,524,288 B` (`458.26 MiB`)**
- **SHA-256:** **`22a053c3a86d4d3416ec4b66985bdef7e5d984b6708a58ad884d251dcfc02c59`**
- **Package / Version:** **`com.aistudio.deaddrift.xkmpqz.qalab`**, **`versionCode=2`**, **`versionName='1.1-qa'`**, `targetSdk=36` (Android 16)
- **Application Label:** **`Last Tank QA Lab`**
- **Launchable Activity:** `com.aistudio.deaddrift.qalab.QALabActivity` (`sensorLandscape`, immersive fullscreen)
- **Native ABI:** **`arm64-v8a`** only
- **Signing:** APK Signature Scheme v2 = `true`, `CN=Android Debug`, SHA-256 `3aecf45365d0831c330c5a9a847f67794c83844c79525cbb5722f247bd5cd8ab`
- **Startup Scene (`assets/project.godot`):** `run/main_scene="res://scenes/VISUAL_QA_LAB.tscn"`
- **Renderer (`assets/project.godot`):** `gl_compatibility` / `gl_compatibility/driver.android="opengl3"`, `import_etc2_astc=true`
- **Gradle build result:** `BUILD SUCCESSFUL in 50s` (`9 executed, 26 up-to-date`)

### 2.3. Embedded Asset Inventory (verified inside APK ZIP)
- **Total ZIP entries:** `256` (**`0`** non-ASCII filenames)
- **Embedded `.glb` files:** **`98`** (`ZIP_STORED / noCompress`: **`98/98`**, compressed: `0`)
  - `assets/qa_assets/orig/*.glb`: **`18`**
  - `assets/qa_assets/opt/*.glb`: **`18`** (also reused as `LOD0`)
  - `assets/qa_assets/lod/*_lod{1..3}.glb`: **`54`**
  - `assets/qa_assets/uvfixed/*.glb`: **`8`** (`traffic_light` & `zombie` base + `LOD1–LOD3`)
- **Manifest integrity:** `assets/qa_assets/qa_manifest.json` lists **`18`** models, **`0`** missing APK references.
- **Required scripts/scene:** `project.godot`, `VISUAL_QA_LAB.tscn`, `VisualQALab.gd`, `QAHud.gd`, `QAMetrics.gd` — all **`OK`**.

### 2.4. Independence from Main Game
| Property | Main Game (UNTOUCHED) | QA Lab APK |
|---|---|---|
| APK path | `app/build/outputs/apk/debug/app-debug.apk` | `qa_android_lab/app/build/outputs/apk/debug/app-debug.apk` |
| SHA-256 | `d93bc92df85508b6529e6865d6df4bb995a83a3d6ee4213c3beb4b30e5ee167e` | `22a053c3a86d4d3416ec4b66985bdef7e5d984b6708a58ad884d251dcfc02c59` |
| `applicationId` | `com.aistudio.deaddrift.xkmpqz` | `com.aistudio.deaddrift.xkmpqz.qalab` |
| `app_name` | `Last Tank` | `Last Tank QA Lab` |
| ABIs | `arm64-v8a`, `armeabi-v7a`, `x86`, `x86_64` | `arm64-v8a` only |
| `Main.tscn` / `GameMain` / `ZombieSystem` inside QA APK | — | **`False` (0 leaks)** |

Original models, `Assets_Original/`, `Assets_Optimized/`, `Assets_Optimized_UVFixed/`, `Assets_LOD/`, `app/src/main/assets/project.godot`, and main gameplay systems were **not modified**.

---

## 3. PHASE 15.1 — Device Test Mode Upgrades (Samsung Galaxy Z Fold4)

Updated `QAHud.gd` and `VisualQALab.gd` (touch-only ready, no keyboard/mouse required):
- Persistent top banner always displays: **`LAST TANK VISUAL QA LAB  •  v1.1-qa  •  GL Compatibility / OpenGL ES 3.0`**.
- Dynamic title line always displays: **`[idx/18] Model Name (Category)  •  ORIG vs OPT/UVFixed  •  LOD0..3  •  Side-by-Side/Overlap  •  [PASS | FAIL | NOT TESTED]`**.
- Live telemetry line compares `ORIG` (green pedestal) vs `OPT`/`UVFixed` (blue pedestal): triangles, meshes, materials, `doubleSided`, skeletons, animations, file size, plus live FPS / ms counter.
- Responsive drawer width (`clamp(viewport_width * 0.42, 260, 360)`) updates on `viewport.size_changed` for both folded and unfolded Galaxy Z Fold4 screens.
- Guarded mouse handlers against `InputEvent.DEVICE_ID_EMULATION` so touchscreen drags cannot double-rotate the camera on Android.
- All primary touch controls keep `>= 48px` height (`HFlowContainer` wraps cleanly).

---

## 4. PHASE 15.7 — Offline 3-State QA Reporting System

Upgraded `QAMetrics.gd`, `QAHud.gd`, and `VisualQALab.gd`:
- Strict 3-state status per asset: **`PASS`**, **`FAIL`**, **`NOT TESTED`** (default `NOT TESTED`).
- Editable observation field (`LineEdit`) + one-tap quick tags (`+Геометрия`, `+Текстура/UV`, `+Нормали/DS`, `+Анимация`, `+FPS`) saved offline to **`user://qa_results.json`**.
- Per-asset FPS tracking (`fps_avg`, `fps_min`, `frame_ms_avg`) resets cleanly on every model/LOD/variant change; stamped only when the developer records a status (never fabricated).
- **Offline export** (`Экспорт отчёта (MD + JSON + Log)` button):
  - Writes **`user://PHASE15_QA_REPORT.md`** and **`user://PHASE15_QA_REPORT.json`** (zero internet, zero personal data — only device model, OS name/version, QA version, asset metrics, status, notes, and measured FPS/ms).
  - Copies Markdown report to clipboard when supported and prints it to `logcat` (`[QA_LAB] === EXPORTED PHASE 15 REPORT ===`).
- **Headless verification result (`Godot 4.8.stable.official.6b1d9928d`):**
  - `BANNER: LAST TANK VISUAL QA LAB  •  v1.1-qa  •  GL Compatibility / OpenGL ES 3.0`
  - `TITLE:  [1/18] БТР-80А (Военная техника)  •  ORIG vs OPT  •  LOD0  •  Side-by-Side  •  [NOT TESTED]`
  - `SAVE_OK=true LOAD_BTR=PASS LOAD_ZOMBIE=FAIL LOAD_DEFAULT=NOT TESTED EXPORT_OK=true PASS=1 FAIL=1 NT=16`
  - Synthetic test files immediately deleted from `user://` after assertion.

---

## 5. Modified Files in SESSION A

- `qa_android_lab/app/build.gradle.kts` (`versionCode: 1→2`, `versionName: "1.0-qa"→"1.1-qa"`)
- `qa_android_lab/app/src/main/assets/scripts/QAMetrics.gd`
- `qa_android_lab/app/src/main/assets/scripts/QAHud.gd`
- `qa_android_lab/app/src/main/assets/scripts/VisualQALab.gd`
- `PHASE15_APK_VERIFICATION.md` (created)

*(Nothing inside `app/`, `Assets_Original/`, `Assets_Optimized/`, `Assets_Optimized_UVFixed/`, or `Assets_LOD/` was modified.)*

---

## 6. Pending Work — SESSION B (NOT STARTED)

Per execution rules, **SESSION A stops here**. Next command can start **SESSION B**:
- `PHASE 15.2` — BTR-80A visual validation procedure
- `PHASE 15.3` — Zombie visual validation procedure (incl. black emissive map investigation)
- `PHASE 15.4` — Environment validation procedure
- `PHASE 15.5` — Performance test plan (`PHASE15_PERFORMANCE_TEST_PLAN.md`)
- `PHASE 15.6` — Touchscreen & Fold4 display validation checklist
- Remaining reports: `PHASE15_VISUAL_QA_CHECKLIST.md`, `PHASE15_DEVICE_COMPATIBILITY.md`, `PHASE15_PERFORMANCE_TEST_PLAN.md`, `PHASE15_QA_RESULTS_TEMPLATE.md`.

*(And note: physical Galaxy Z Fold4 testing via `adb install -r qa_android_lab/app/build/outputs/apk/debug/app-debug.apk` remains pending developer screenshots, videos, and exported report.)*

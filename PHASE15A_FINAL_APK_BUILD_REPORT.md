# PHASE 15A — FINAL QA APK BUILD & DELIVERY REPORT

**Build date (UTC):** `2026-12-22T11:48:06Z` (`:app:clean :app:assembleDebug`)  
**Compilation status:** ✅ **BUILD SUCCESSFUL in 34s** (`36 actionable tasks: 16 executed, 20 from cache`)  
**Physical-device testing status:** ⏳ **NOT TESTED** (not installed or run on Samsung Galaxy Z Fold4; no screenshots/video/Adreno 730 telemetry yet)  
**Download / attachment status:** ⚠️ **Direct chat attachment and Google Drive upload are BOTH unavailable in this environment** (details & reliable alternatives in Section 4)

---

## 1. Freshly Built APK Summary

| Property | Verified Value |
|---|---|
| Actual APK location | `qa_android_lab/app/build/outputs/apk/debug/app-debug.apk` |
| File timestamp (UTC) | `2026-12-22 11:48:06.427168252 +0000` |
| APK version (`versionName`) | **`1.1-qa`** |
| Version code (`versionCode`) | **`2`** |
| Package ID (`applicationId`) | **`com.aistudio.deaddrift.xkmpqz.qalab`** |
| Launcher label | **`Last Tank QA Lab`** |
| Launchable activity | `com.aistudio.deaddrift.qalab.QALabActivity` |
| File size (exact bytes) | **`480,524,288 B` (`458.26 MiB`)** |
| SHA-256 | **`22a053c3a86d4d3416ec4b66985bdef7e5d984b6708a58ad884d251dcfc02c59`** |
| SDK / Android target | `minSdk=24`, `compileSdk=36.1`, **`targetSdk=36` (Android 16)** |
| Architecture (ABI) | **`arm64-v8a`** only |
| Engine / Renderer | `org.godotengine:godot:4.8.0.stable` / `GL Compatibility` (`opengl3`, `import_etc2_astc=true`) |
| Startup scene | `res://scenes/VISUAL_QA_LAB.tscn` |
| Signature verification (`apksigner`) | ✅ **`Verifies`** (`APK Signature Scheme v2 = true`, 1 signer, `CN=Android Debug, O=Android, C=US`, cert SHA-256 `3aecf45365d0831c330c5a9a847f67794c83844c79525cbb5722f247bd5cd8ab`) |
| ZIP CRC check (`zipfile.testzip()`) | ✅ **`None`** (0 corrupted entries) |
| Permissions | Only `DYNAMIC_RECEIVER_NOT_EXPORTED_PERMISSION` (no internet, storage, or personal-data permissions) |

---

## 2. Asset Packaging Verification (Inside Fresh APK)

- **Total ZIP entries:** `256` (**`0`** non-ASCII filenames)
- **Embedded `.glb` assets:** **`98`** (`ZIP_STORED / noCompress`: **`98/98`**, compressed: `0`)
  - `assets/qa_assets/orig/*.glb`: **`18`**
  - `assets/qa_assets/opt/*.glb`: **`18`** (reused as `LOD0`)
  - `assets/qa_assets/lod/*_lod{1..3}.glb`: **`54`**
  - `assets/qa_assets/uvfixed/*.glb`: **`8`** (`traffic_light` & `zombie` base + `LOD1–LOD3`)
- **Manifest integrity (`qa_manifest.json`):** `18` models, **`0`** missing APK references
- **Fonts bundled:** `DejaVuSans.ttf`, `DejaVuSans-Bold.ttf`, `inter.ttf`
- **Offline QA reporting:** `QAMetrics.gd`, `QAHud.gd`, `VisualQALab.gd` (3-state `PASS` / `FAIL` / `NOT TESTED`, notes, quick tags, local JSON/MD/clipboard/`logcat` export)

---

## 3. Independence from Main Game

- **Main game APK (`app/build/outputs/apk/debug/app-debug.apk`):** **NOT rebuilt or modified** (`302,828,180 B`, timestamp `2026-12-22 10:12:34 UTC`, SHA-256 `d93bc92df85508b6529e6865d6df4bb995a83a3d6ee4213c3beb4b30e5ee167e`).
- **Main game `project.godot`:** unchanged (`config/name="Last Tank"`, `run/main_scene="res://scenes/Main.tscn"`).
- **Main game leak check inside QA APK:** `Main.tscn` / `GameMain` / `ZombieSystem` → **`False`** (zero leaks).
- Separate `applicationId` (`com.aistudio.deaddrift.xkmpqz.qalab` vs `com.aistudio.deaddrift.xkmpqz`) allows **side-by-side installation** without replacing or affecting the main game.

---

## 4. Download Availability & Honest Technical Limitations

1. **Direct binary attachment in AI Studio chat:** **NOT AVAILABLE.** This agent environment has **no tool** to attach binary `.apk` files directly to chat messages (responses are text-only).
2. **Google Drive upload:** **NOT AVAILABLE.** No `rclone`, `gdrive`, `gdown`, OAuth credentials, or Drive integration tools exist in this container, so **no upload was performed** and **no Drive link exists**.
3. **AI Studio ZIP export constraint (confirmed from `apk/README.txt`):** AI Studio ZIP export **skips individual files larger than ~32 MB**, so a single `458.26 MiB` APK will be omitted from an ordinary project ZIP download.

### Reliable Alternatives to Get the APK onto Samsung Galaxy Z Fold4

1. **GitHub Sync / Local Build (recommended, clean & fast):**
   - Push the workspace to GitHub via AI Studio settings, pull on PC/Termux, and run:
     ```bash
     ./gradlew -p qa_android_lab :app:assembleDebug --no-daemon
     adb install -r qa_android_lab/app/build/outputs/apk/debug/app-debug.apk
     ```
2. **Split-volume export (same method used for `LastTank-v1.4-arm64.apk.001–.003` in `apk/README.txt`):**
   - On request, the APK can be split into `<= 15 MB` volumes (`31` parts: `.001`..`.031` + SHA-256 checksums) so AI Studio ZIP export includes every part; then reassemble on Fold4 with **ZArchiver** (`Объединить`) or Termux (`cat ... > LastTank-QA-Lab-v1.1-arm64.apk`). *(Not pre-generated automatically to avoid duplicating 458 MiB unasked.)*
3. **Lightweight `~30 MB` QA APK option:**
   - If you want a single APK **under AI Studio's ~32 MB ZIP limit** without splitting into 31 parts, `qa_android_lab` can be packaged **without** the 390 MiB embedded GLBs so it loads models from `Android/data/com.aistudio.deaddrift.xkmpqz.qalab/files/qa_assets/` instead. *(Not changed in this build, preserving all-in-one APK config.)*

---

## 5. Strict Scope Status

- Main game modified: **NO**
- Original assets replaced: **NO**
- SESSION B started: **NO**
- Phase 16 started: **NO**
- Physical-device testing claimed: **NO** (compilation & APK inspection only)
- Download/upload fabricated: **NO**

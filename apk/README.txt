LAST TANK: МИАСС v1.4 (arm64-v8a) — ИНСТРУКЦИЯ
===============================================

AI Studio при экспорте ZIP пропускает отдельные файлы больше ~32 МБ, поэтому
подписанный arm64-v8a APK (46 893 850 байт / 44,72 МБ, versionCode=5, versionName=1.4)
разрезан на 3 тома по <= 15 МБ:

  - LastTank-v1.4-arm64.apk.001 (15 728 640 байт, sha256: e7341c84469459ab42dca6df60c6145e2ff95069539fb6fc1b6d0ae35bb9ec9c)
  - LastTank-v1.4-arm64.apk.002 (15 728 640 байт, sha256: 5e366901e9a1fb8d6f5fdeb388d6a09992bc4c4e95101502aee833488b1f2d1e)
  - LastTank-v1.4-arm64.apk.003 (15 436 570 байт, sha256: e8819fb4dc83cf664c369bc7ca80fde279cff36bc36f3fd2a642a8305379dee2)

КАК СОБРАТЬ APK:
• На Android (ZArchiver / Total Commander / RAR):
  Распакуйте все 3 файла (.001, .002, .003) в одну папку.
  В ZArchiver нажмите на LastTank-v1.4-arm64.apk.001 -> «Объединить» (или «Соединить»).
• На Windows (cmd):
  copy /b LastTank-v1.4-arm64.apk.001+LastTank-v1.4-arm64.apk.002+LastTank-v1.4-arm64.apk.003 LastTank-v1.4-arm64.apk
• На Linux / macOS / Termux:
  cat LastTank-v1.4-arm64.apk.001 LastTank-v1.4-arm64.apk.002 LastTank-v1.4-arm64.apk.003 > LastTank-v1.4-arm64.apk

Проверка SHA-256 готового APK:
  8883e75f3287d8fd94201e03175cf2e1efc811539993a8f2d4407830ad310ada

Проверка целостности и подписи (выполнены):
  - ZIP CRC: OK
  - APK Signature Scheme v2: true (1 signer)
  - native-code: arm64-v8a
  - targetSdkVersion: 36 (Android 16)
  - Внутри: 62 GDScript-файла, 3 GPU-шейдера (grass_wind, smoke_billboard,
    fire_billboard), default_bus_layout.tres (5 аудиошин), 6 GLB-моделей,
    8 текстур и все системы сессий SESSION 02 – SESSION 07.

ЧТО НОВОГО В v1.4:
  - Spatial Hash Broadphase, EventBus, SaveManager (user://save_v1.json)
  - GPU-ветер травы, биллбордный дым и огонь, blob-тени, пресеты Low/Medium/High
  - Модульный ИИ зомби (7 модулей, Flow-Field навигация, 4 архетипа + босс)
  - Физика массы/тарана, умная камера (look-ahead, pinch-zoom, cutaway зданий)
  - Мини-карта, стрелка цели, выбор управления (Стрелки / Джойстик), вибро
  - Аудиошины (SFX/Ambient/UI/Music/Master), RPM мотора, эмбиент погоды
  - Экономика, Гараж (4 машины + 6 веток апгрейдов), База (4 3D-постройки + ремплощадка)
  - Кампания из 5 миссий, экран загрузки, итоги с рангом C/B/A/S

ВАЖНО:
• Перед установкой удалите старое приложение Last Tank.
• В главном меню новой версии отображается метка «• v1.4».
• НЕ УСТАНАВЛИВАЙТЕ старый apk/last-tank-debug.apk (32 МБ) — это устаревшая копия платформы.

Альтернатива (сборка из исходников на ПК):
  ./gradlew :app:assembleDebug -PtargetAbi=arm64-v8a -PcompressJni=true

LAST TANK VISUAL QA LAB v1.1-qa (arm64-v8a) — ИНСТРУКЦИЯ ПО СБОРКЕ ТОМОВ
=========================================================================

AI Studio при экспорте ZIP пропускает отдельные файлы больше ~32 МБ, поэтому
подписанный arm64-v8a QA APK (480 524 288 байт / 458.26 MiB,
package: com.aistudio.deaddrift.xkmpqz.qalab, versionCode=2, versionName=1.1-qa)
разрезан на 31 том по <= 15 MiB в этой папке (apk/qa_lab_v1.1/):

  - LastTank-QA-Lab-v1.1-arm64.apk.001 .. .030  (по 15 728 640 байт / 15.00 MiB)
  - LastTank-QA-Lab-v1.1-arm64.apk.031          (8 665 088 байт / 8.26 MiB)

Полный список контрольных сумм каждого тома: apk/qa_lab_v1.1/SHA256SUMS.txt

КАК СОБРАТЬ И УСТАНОВИТЬ НА SAMSUNG GALAXY Z FOLD4:
• На Android (ZArchiver / Total Commander / RAR):
  1. Скачайте проект из AI Studio как ZIP и распакуйте папку apk/qa_lab_v1.1/
     (все 31 файл .001 .. .031 в одну папку).
  2. В ZArchiver нажмите на LastTank-QA-Lab-v1.1-arm64.apk.001 -> «Объединить»
     (или «Соединить»).
  3. Дождитесь создания файла LastTank-QA-Lab-v1.1-arm64.apk и установите его.
     Приложение «Last Tank QA Lab» установится РЯДОМ с основной игрой «Last Tank»
     (разные applicationId) и не затронет игру или сохранения.

• На Windows (cmd):
  copy /b LastTank-QA-Lab-v1.1-arm64.apk.* LastTank-QA-Lab-v1.1-arm64.apk

• На Linux / macOS / Termux:
  cat LastTank-QA-Lab-v1.1-arm64.apk.* > LastTank-QA-Lab-v1.1-arm64.apk

ПРОВЕРКА SHA-256 ГОТОВОГО APK (ПОСЛЕ ОБЪЕДИНЕНИЯ):
  22a053c3a86d4d3416ec4b66985bdef7e5d984b6708a58ad884d251dcfc02c59

ПОДТВЕРЖДЁННЫЕ ХАРАКТЕРИСТИКИ:
  - applicationId: com.aistudio.deaddrift.xkmpqz.qalab
  - versionName: 1.1-qa (versionCode: 2)
  - targetSdkVersion: 36 (Android 16)
  - ABI: arm64-v8a
  - Подпись: APK Signature Scheme v2 (CN=Android Debug)
  - Внутри: 98/98 GLB (ZIP_STORED), 18 ORIG + 18 OPT (=LOD0) + 54 LOD1-3 + 8 UVFixed
  - Круговая проверка склейки томов выполнена: SHA-256 совпал 100%.

ВАЖНО:
  - Не удаляйте основную игру Last Tank — QA Lab работает независимо и параллельно.
  - Файлы основной игры в apk/LastTank-v1.4-arm64.apk.* не изменялись.

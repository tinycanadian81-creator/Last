# GODOT_IMPORT_ERRORS.md — Проверка импорта Godot 4.8 и потенциальные предупреждения

**Дата:** 2026-12-22

---

## 1. Статус фактического импорта в Godot 4.8 Editor

- **Выполнение реального импорта:** **НЕ ВЫПОЛНЕНО** (бинарник `godot` / `godot4` отсутствует в серверном контейнере; проверено `which godot godot4 godot-mono` и поиск по ФС).
- **Выполнено вместо этого:** полная статическая проверка бинарной структуры glTF 2.0 (заголовки, `bufferView` bounds, атрибуты, расширения, текстуры, кодировки имён, POT, скиннинг, анимации) и сверка со скриптами проекта (`Btr80PostImport.gd`, `AssetRegistry.gd`, `ExternalAssetLoader.gd`).

---

## 2. Критические ошибки (блокирующие импорт)

- **В оптимизированных файлах `Assets_Optimized/` и `Assets_LOD/`:** **0 критических ошибок** (`18/18` и `72/72` PASS).
- **В `Assets_Textures/`:** **0 ошибок** (`9/9` PASS, все `POT=True`).
- **Устаревшее расширение `KHR_materials_pbrSpecularGlossiness`:** **исправлено** в `little_shop.glb` (заменено на `pbrMetallicRoughness`).
- **Служебные узлы V-Ray / Camera (`VRaySun001`, `PhysCamera001`):** **исправлены** (удалены из `the_gray_house.glb`).
- **Не-POT текстуры (`fire_sheet_3x3.png` `768×768`, локальный `little_shop.glb` `34×384×384`):** **исправлены** в оптимизированных файлах.

---

## 3. Предупреждения и риски, которые нужно проверить при первом открытии в Godot 4.8 Editor

| № | Файл / Ассет | Предупреждение / риск | Рекомендация / статус |
|---|---|---|---|
| 1 | `models/external/*.glb` и `textures/external/*` (текущий проект) | **Нет `.import` файлов** → `AssetRegistry.gd` грузит их в рантайме как несжатый `RGBA8` (`ImageTexture`) без ETC2/ASTC и авто-мипов | Открыть проект в Godot 4.8 Editor после переноса файлов, чтобы сгенерировались `.import` с `compress/mode=2` (шаблоны в `Reports/godot_import_presets/`) |
| 2 | `little_shop.glb`, `house.glb`, `sedan1.glb`, `sedan2.glb`, `traffic_light.glb`, `zombie.glb` | Опциональные расширения `KHR_materials_specular` / `KHR_materials_ior` / `KHR_materials_emissive_strength` | Поддерживаются Godot 4.x с возможными информационными сообщениями в логе импорта (`Missing optional extension` в сторонних парсерах); для `GL Compatibility` часть specular-тонкостей упрощается — проверить блик визуально |
| 3 | `gaz_tigr_free.glb`, `russian_roads_pack.glb` | **Не-ASCII / кириллические имена узлов и анимации** (например, `node:_0`, `node:Plane_..._0`, 2-я анимация в `gaz_tigr_free`) | Иногда вызывает битую кодировку или неудобную адресацию в GDScript; при импорте проверить лог Godot Output и при необходимости переименовать узлы/клипы в Blender |
| 4 | `russian_city_fence.glb`, `the_gray_house.glb` | Частично отсутствует `TEXCOORD_0` (у нетекстурированных цветовых примитивов исходника: `1/2` и `21/30`) | Для сплошного цвета безопасно; **если** в Godot назначать на них текстурный материал, потребуется перегенерация UV (или `uv1_triplanar = true`) |
| 5 | `road_main_normal.jpg`, `road_2x2_normal.jpg` | Исходные карты нормалей в JPEG уже содержат потери; PNG-копии в `Assets_Textures/` не восстанавливают их и увеличивают размер файла на диске при том же VRAM | Если в Godot видны блочные артефакты нормалей — ослабить `normal_scale` или перепечь нормали; для экономии APK можно оставить исходные `.jpg` с `compress/normal_map=1` |
| 6 | `Btr80PostImport.gd` (строка 184) | Принудительно ставит `CULL_DISABLED` на все материалы БТР-80А при импорте | Безопасно, но увеличивает overdraw; менять на `CULL_BACK` только после визуальной проверки в `ASSET_QA_SCENE.tscn` |
| 7 | `AssetQAController.gd` (новая сцена) | Не импортировалась через Godot CLI (нет бинарника) | При первом открытии `ASSET_QA_SCENE.tscn` проверить консоль Godot Output на отсутствие предупреждений типизации/путей (`workspace_root_override` можно указать вручную в Inspector, если открываете не из корня репозитория) |

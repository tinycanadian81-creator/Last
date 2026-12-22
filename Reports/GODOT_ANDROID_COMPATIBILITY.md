# GODOT_ANDROID_COMPATIBILITY.md — Готовность к интеграции в Godot 4.8 Android (PHASE 7)

**Проект:** `LAST TANK: ZOMBIE APOCALYPSE` (`app/src/main/assets/`)  
**Движок / рендерер:** Godot `4.8` Stable, `GL Compatibility` (`opengl3`), `import_etc2_astc=true`  
**Целевое устройство:** Samsung Galaxy Z Fold4 (`arm64-v8a`, Android 16 / `targetSdk=36`, GPU Adreno 730)

> **Важно:** файлы в `app/src/main/assets/` **НЕ перезаписывались автоматически**. Ниже — безопасный план интеграции и список узких мест существующего кода.

---

## 1. Совместимость форматов и ограничений `GL Compatibility`

- **Почему выбран стандартный `.glb` без Draco/Meshopt/KTX2:** рантайм-парсер `GLTFDocument.append_from_buffer()` (используемый в `AssetRegistry.gd`) надёжно поддерживает стандартный glTF 2.0 без внешних декодеров. Аппаратное GPU-сжатие **ASTC/ETC2** корректно выполняется самим **Godot Editor при импорте** (`.import` с `compress/mode=2`).
- **Миграция `KHR_materials_pbrSpecularGlossiness`:** полностью устранена в `Assets_Optimized/little_shop.glb` (заменена на стандартный `pbrMetallicRoughness`).
- **Power-of-Two (POT) и мипмапы:** 100% текстур в `Assets_Optimized/` и `Assets_Textures/` имеют размеры степени двойки (`POT=True`), что обязательно для качественной генерации мипмапов и блочного сжатия ETC2/ASTC в OpenGL ES 3.
- **Прозрачность и overdraw:** отключён лишний `doubleSided` у 194 из 201 материала (`-96.5%`), что существенно снижает перерасход fillrate на TBDR GPU Adreno 730.

---

## 2. Критическое улучшение интеграции (устранение рантайм-RGBA)

Сейчас в `app/src/main/assets/`:
- **Только `btr80a.glb`** имеет `.import` файл (`btr80a.glb.import` → `.scn` `5.3 MiB`).
- **Все 6 моделей в `models/external/` и все 8 текстур в `textures/external/`** не имеют `.import`, поэтому `AssetRegistry.gd` декодирует их в рантайме как несжатый **RGBA8** (`ImageTexture.create_from_image`) и без предвычисленных мипмапов/LOD!

### Безопасный порядок переноса (в Godot 4.8 Editor на ПК)

1. Сделайте резервную копию `app/src/main/assets/models/` и `app/src/main/assets/textures/`.
2. Скопируйте проверенные модели с **сохранением существующих имён и путей**:
   - `Assets_Optimized/btr80a.glb` → `models/vehicles/btr80a/btr80a.glb`
   - `Assets_Optimized/ghoul_animation.glb` → `models/external/ghoul_animation.glb`
   - `Assets_Optimized/little_shop.glb` → `models/external/little_shop.glb`
   - `Assets_Optimized/russian_city_fence.glb` → `models/external/russian_city_fence.glb`
   - `Assets_Optimized/sedan1.glb` → `models/external/sedan1.glb`
   - `Assets_Optimized/sedan2.glb` → `models/external/sedan2.glb`
   - `Assets_Optimized/shopping_mall.glb` → `models/external/shopping_mall.glb`
   - `Assets_Textures/fire_sheet_3x3.png` (и др.) → `textures/external/`
3. **Точечная правка `Btr80PostImport.gd` (строка 184):** замените принудительный `sm.cull_mode = BaseMaterial3D.CULL_DISABLED` на `BaseMaterial3D.CULL_BACK` (после визуальной проверки в Godot, чтобы убедиться, что у БТР-80А нет вывернутых полигонов). Имена всех 7 материалов и координаты антенны/башни/колёс полностью сохранены!
4. Откройте проект в Godot 4.8 Desktop, чтобы движок автоматически создал `.import` файлы с `compress/mode=2` (VRAM Compressed ETC2/ASTC) и `mipmaps/generate=true` (эталонные параметры находятся в `Reports/godot_import_presets/*.import.template`).
5. Для `LOD1–3` из `Assets_LOD/` в `GL Compatibility` (где встроенный `mesh_lod` работает иначе, чем в Forward+): используйте ручное переключение по дистанции (`visibility_range_begin` / `visibility_range_end` на `MeshInstance3D` с шагом `0–20 / 20–45 / 45–80 / 80+ м`).
6. Перед использованием новых моделей из Drive в сценах (`gaz_tigr_free`, `country_house`, `house`, `russian_village_house`, `the_gray_house`, `military_base_2`, `russian_roads_pack`, `traffic_light`, `zombie`, `polyart_zombies_pack`):
   - **Нормализуйте масштаб** при импорте или через `ExternalAssetLoader.instantiate_normalized()` (исходные файлы имеют разные единицы — например, `the_gray_house` `45108×5454×48431`, `russian_village_house` `22.1×6.1×13.1`, `house` `337×92×337`).
   - Для `polyart_zombies_pack.glb` (10 скинов в одном GLB) при необходимости разделите персонажей на отдельные сцены в Blender перед массовым спавном.
   - У `vehicle_63bf527a.glb` (`4.6×5.1×12.6`) визуально уточните тип техники и ориентацию оси `forward` в Godot.
7. Проверьте работу всех существующих систем (`ExternalAssetLoader.gd`, `AssetRegistry.gd`, `Btr80Builder.gd`, `MiassCityBuilder.gd`, `VehicleWreckSystem.gd`, `ZombieAnimation.gd`, `EffectsPool.gd`), выполните реэкспорт и только после визуального теста собирайте APK.

## 3. Проверка совместимости Android-ограничений

- Формат `arm64-v8a` / Android 16 (`targetSdk=36`): никаких новых нативных `.so`, плагинов или разрешений не добавлено.
- Никакие несуществующие API Godot 4.8 не использовались.

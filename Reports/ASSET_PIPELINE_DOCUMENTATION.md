# ASSET_PIPELINE_DOCUMENTATION.md — Автоматизированный пайплайн оптимизации (PHASE 2–3)

## Архитектура и состав

| Файл / Каталог | Назначение |
|---|---|
| `tools/asset_pipeline/package.json` | Изолированные Node.js-зависимости (`@gltf-transform/core`, `extensions`, `functions`, `meshoptimizer`, `sharp 0.35.6`) — не затрагивают корень проекта и Android-сборку |
| `tools/asset_pipeline/profiles.json` | Профили оптимизации по категориям (`military_vehicle_hero`, `military_vehicle_support`, `civilian_vehicle`, `zombie_rigged`, `zombie_pack`, `building_large`, `building_small`, `road_pack`, `prop_small`, `fence_thin`) и манифест ассетов |
| `tools/asset_pipeline/optimize_pipeline.mjs` | Основной пакетный оптимизатор GLB + генератор `LOD0–3` + оптимизатор внешних текстур + генератор `.import` шаблонов Godot 4.8 |
| `tools/asset_pipeline/verify_outputs.py` | Независимый бинарный QA-валидатор (заголовки GLB v2, `bufferView` bounds, NaN bbox, POT-текстуры, наличие UV0/NORMAL, сохранность скинов/анимаций и имён материалов `btr80a`) |
| `Assets_Original/` | Неприкосновенные копии исходных файлов (`drive/`, `local_models/`, `local_textures/`) |
| `Assets_Optimized/` | Итоговые оптимизированные модели (`LOD0`, стандартный glTF 2.0 без Draco/Meshopt compression для прямой совместимости с Godot 4.8) |
| `Assets_LOD/<id>/` | Наборы уровней детализации `<id>_LOD0.glb` … `<id>_LOD3.glb` (дистанции по умолчанию: `0–20 м`, `20–45 м`, `45–80 м`, `80+ м`) |
| `Assets_Textures/` | Оптимизированные POT-текстуры (включая `512×512` и `1024×1024` варианты `fire_sheet_3x3.png`) |
| `Reports/` | Метрики (`asset_metrics.json`, `asset_metrics.csv`, `qa_validation.json`), `.import` шаблоны (`godot_import_presets/`) и Markdown-отчёты |

## Этапы обработки каждой модели в `optimize_pipeline.mjs`

1. **Очистка служебных узлов** (`stripAuxiliaryNodes`): удаление камер, `VRaySun001`, `PhysCamera001` и их пустых таргетов.
2. **Миграция материалов** (`metalRough`): конвертация устаревшего расширения `KHR_materials_pbrSpecularGlossiness` в стандартный `pbrMetallicRoughness` (выполнено для `little_shop.glb`, 13 материалов).
3. **Дедупликация и очистка** (`dedup` + `prune`): удаление дублирующихся буферов, неиспользуемых материалов/текстур и 3 дубликатов изображений в `little_shop.glb`. Для анимированных/скин-моделей сохраняются листья-кости (`keepLeaves: true`).
4. **Оптимизация материалов для мобильного TBDR GPU** (`tuneMaterialsForMobile`): отключение `doubleSided` на непрозрачных (`OPAQUE`) материалах (оставлено только для `BLEND`/`MASK` и тонких заборов/декалей).
5. **Снижение draw calls** (`flatten` + `join`): объединение статических мешей по материалу (пропускается для `btr80a`, скин-моделей, `gaz_tigr_free` с анимациями и модульного `russian_roads_pack`).
6. **Оптимизация встроенных текстур** (`sharp`): уменьшение до Power-of-Two (POT) не выше лимита категории, сохранение PNG для карт нормалей, metallic-roughness/AO и изображений с реальной альфой; перекодирование непрозрачных RGB albedo/emissive в компактный `mozjpeg`.
7. **Склейка вершин и упрощение** (`weld` + `MeshoptSimplifier`): упрощение `LOD0` до бюджета категории (`lockBorder: true` для `btr80a.glb` и `error=0.004`, чтобы сохранить антенну), затем генерация `LOD1` (`~70%`), `LOD2` (`~40%`), `LOD3` (`~18%`).
8. **Экспорт под Godot 4.8 Android:** стандартный бинарный `.glb` без `EXT_meshopt_compression` / `KHR_draco_mesh_compression`, чтобы гарантированно читаться и импортером Godot 4.8, и рантайм-загрузчиком `GLTFDocument`.

## Повторный запуск

```bash
# Установка зависимостей (однократно)
npm --prefix tools/asset_pipeline install

# Пакетная оптимизация всех моделей и текстур
node tools/asset_pipeline/optimize_pipeline.mjs

# Бинарная QA-валидация всех результатов
python3 tools/asset_pipeline/verify_outputs.py
```

## Как добавить новую модель

1. Положите исходный `.glb` в `Assets_Original/drive/` (или другой подкаталог).
2. Добавьте запись `{ "id": "...", "source": "...", "category": "...", "profile": "..." }` в массив `assets` файла `tools/asset_pipeline/profiles.json`.
3. Запустите `node tools/asset_pipeline/optimize_pipeline.mjs` и затем `python3 tools/asset_pipeline/verify_outputs.py`.

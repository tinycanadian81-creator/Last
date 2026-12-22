# ASSET_REPLACEMENT_PLAN.md — Безопасный план поэтапной замены ассетов

**Принцип:** ни один файл в `app/src/main/assets/` не заменяется вслепую; резервные копии `Assets_Original/` сохраняются до завершения финального теста на Samsung Galaxy Z Fold4. **APK не пересобирать до отдельного подтверждения.**

---

## Этап A — Резервное копирование (перед любым переносом)

1. Сохраните текущие `app/src/main/assets/models/` и `app/src/main/assets/textures/` в отдельный архив/ветку git.
2. Убедитесь, что `Assets_Original/` (`drive/`, `local_models/`, `local_textures/`) остаётся нетронутым.

## Этап B — Визуальный приёмочный прогон (Godot 4.8 Desktop)

1. Откройте `app/src/main/assets/project.godot` в Godot 4.8 Editor.
2. Запустите `res://scenes/ASSET_QA_SCENE.tscn` и пройдитесь по всем 18 моделям (`Tab`, `L` для `LOD0–3`, `Space` для наложения, `C` для проверки `CULL_BACK` vs `CULL_DISABLED`, `A` для анимаций).
3. Особо отметьте:
   - антенну и башню `btr80a`;
   - качество `zombie.glb` (`109k → 8k`) и `traffic_light.glb` (`43k → 8.5k`);
   - блик и прозрачность `little_shop.glb` после конвертации `pbrSpecularGlossiness`;
   - отсутствие пропавших плоскостей у заборов/деревьев/дорог/проволоки;
   - тип и ориентацию `vehicle_63bf527a.glb`.

## Этап C — Волна 1: замена уже используемых в игре файлов (низкий риск)

| Источник | Целевой путь в `app/src/main/assets/` | Примечание |
|---|---|---|
| `Assets_Optimized/btr80a.glb` | `models/vehicles/btr80a/btr80a.glb` | Имена 7 материалов и координаты сохранены; `Btr80PostImport.gd` сработает автоматически |
| `Assets_Optimized/ghoul_animation.glb` | `models/external/ghoul_animation.glb` | 1 скин / 4 анимации сохранены |
| `Assets_Optimized/sedan1.glb` | `models/external/sedan1.glb` | `16→1` меш, VRAM `16→4 MiB` (до ASTC) |
| `Assets_Optimized/sedan2.glb` | `models/external/sedan2.glb` | `15→2` меша, VRAM `16→4 MiB` (до ASTC) |
| `Assets_Optimized/little_shop.glb` | `models/external/little_shop.glb` | Устранены `pbrSpecularGlossiness` и non-POT `384×384` |
| `Assets_Optimized/shopping_mall.glb` | `models/external/shopping_mall.glb` | `13→4` меша, `ograda` `doubleSided=true` |
| `Assets_Optimized/russian_city_fence.glb` | `models/external/russian_city_fence.glb` | `22→2` меша, `doubleSided=true` |
| `Assets_Textures/fire_sheet_3x3.png` | `textures/external/fire_sheet_3x3.png` | `768×768 → 512×512` POT RGBA (или `fire_sheet_3x3_1024.png` если нужен HQ) |
| `Assets_Textures/grass_real.jpg`, `road_main.jpg`, `road_2x2.jpg`, `road_yard.jpg`, `curb_real.jpg` | `textures/external/*.jpg` | Все POT `256–512` |

> После копирования дождитесь автоматического импорта в Godot 4.8 Editor, чтобы создались `.import` файлы с **`compress/mode=2`** (ETC2/ASTC) и **`mipmaps/generate=true`**. (Для `road_*_normal.jpg` рекомендуется оставить `.jpg`, чтобы не раздувать APK, либо заменить на `.png` вместе с обновлением путей в `ExternalAssetLoader.gd:15,18`).

## Этап D — Волна 2: подключение новых ассетов из Google Drive (по мере надобности)

1. `gaz_tigr_free.glb`, `traffic_light.glb`, `country_house.glb`, `house.glb`, `russian_village_house.glb`, `the_gray_house.glb`, `military_base_2.glb`, `russian_roads_pack.glb`, `zombie.glb`.
2. Обязательно нормализовать масштаб через `ExternalAssetLoader.instantiate_normalized()` (у моделей разные единицы измерения!).
3. Для `polyart_zombies_pack.glb` предварительно разделить 10 скинов на отдельные `.glb` перед массовым спавном.
4. Для `Assets_LOD/` в `GL Compatibility` подключить `visibility_range_begin/end` (`0–20 / 20–45 / 45–80 / 80+ м`) на `MeshInstance3D` статических зданий/пропов/остовов.

## Этап E — Проверка и откат

1. Проверить в `Main.tscn`: меню, брифинг, загрузку Миасса, БТР-80А (поворот башни и всех 8 колёс), остовы машин, пул зомби, огонь (`fire_sheet_3x3.png`).
2. **Откат:** при любой проблеме с конкретной моделью скопируйте её обратно из `Assets_Original/` (или из резервной копии Волны 1) и переимпортируйте в Godot 4.8.
3. Только после успешной проверки в Godot/на устройстве запрашивайте сборку нового APK (с учётом обновления `versionCode`).

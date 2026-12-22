# ASSET_INTEGRATION_QA.md — Финальный аудит интеграции 3D-ассетов (Godot 4.8)

**Дата:** 2026-12-22  
**Режим:** только безопасный QA и подготовка. **Оригинальные файлы в `app/src/main/assets/models/` и `app/src/main/assets/textures/` НЕ заменялись; резервные копии `Assets_Original/` НЕ удалялись; APK НЕ пересобирался.**

---

## 1. Общая сводка проверки

| Параметр | Результат |
|---|---|
| Сравнено оптимизированных GLB с оригиналами | **18 / 18 PASS** |
| Проверка `Assets_LOD/` (`LOD0–3`) | **72 / 72 PASS** (монотонное убывание треугольников, сохранность скинов/анимаций) |
| Проверка текстур `Assets_Textures/` | **9 / 9 PASS** (`POT=True`, валидные заголовки PNG/JPEG) |
| Мировой bounding box (`dX, dY, dZ` к оригиналу) | **18 / 18 OK** (макс. отклонение `0.40%` у `little_shop.glb`, у 14 моделей `≤0.19%`) |
| `UV0` на всех текстурированных примитивах | **100% сохранено** (`0` потерь) |
| `NORMAL` на всех примитивах | **100% сохранено** |
| `TANGENT` на материалах с картой нормалей | **`0` пропусков** (`tang_missing_on_norm=0` на всех 18 моделях) |
| Восстановление `doubleSided=true` (после QA-аудита) | Восстановлено **27 материалов** в 8 моделях и во всех 32 их LOD-файлах (`201 → 34` `doubleSided`, **`-83.1%`**) |
| Скриншоты / визуальный осмотр в Godot 4.8 Editor | **НЕ выполнялись** — бинарник Godot 4.8 отсутствует в контейнере |

---

## 2. По-категорийная проверка (пп. 2–5 задания)

### БТР-80А (`btr80a.glb`, техника игрока)
- **Совместимость с `Btr80PostImport.gd` и `Btr80Builder.gd`:**
  - `Btr80Builder.gd` обращается к `BodyPivot`, `TurretPivot`, `SteerPivot_0_0..1_1`, `WheelPivot_0_0..3_1`, которые **создаются скриптом `Btr80PostImport.gd`** из сырой геометрии GLB по координатам (`SCALE_M=0.001`, `AXLE_Y_RAW`, `SIDE_X_RAW`, `turret z>1790`).
  - В `Assets_Optimized/btr80a.glb` сохранены **все 48 мешей** (объединение не применялось!), **все 7 точных имён материалов** (`Color_C05`, `Color_C08`, `Color_M04`, `Color_M05`, `Color_M06`, `Color_M07`, `material`), **мировой bbox `[2718.7, 4297.3, 7126.9]` против `[2718.7, 4297.3, 7127.9]`** (антенна сохранена с точностью `0.00%` по Y!).
  - **`doubleSided`:** в GLB `0/7`, но `Btr80PostImport.gd:184` принудительно выставляет `CULL_DISABLED` — это страхует от пропадания граней при импорте до визуальной проверки.
  - **Риск `UV0`:** `prune()` убрал `TEXCOORD_0` (т.к. у `btr80a.glb` нет встроенных текстур; материал `material` использует `uv1_triplanar = true`). `Btr80PostImport.gd:69` корректно проверяет `has_uvs := uvs.size() == verts.size()` — ошибок не будет.

### Зомби (`ghoul_animation.glb`, `zombie.glb`, `polyart_zombies_pack.glb`)
- **`ghoul_animation.glb` (активно используется `ZombieAnimation.gd`):** `1` скин (`94` кости), **все 4 анимации** (`idle`, `walk`, `run`, `shoot`) совпадают по именам и длительности. `1` меш, `5 036` тр., `256×256` POT. Ссылка из `ZombieAnimation.gd:70,103` и `ExternalAssetLoader.tint_meshes()` полностью совместимы.
- **`zombie.glb`:** `1` скин (`66` костей), `1` анимация (`Armature|mixamo.com|Layer0`, `11.67s`) сохранены; `109 396 → 7 990` тр. (`-92.7%`); VRAM `85.33 → 5.33 MiB`. **Проверка `emissiveTexture`:** в оригинале карта была полностью чёрной (`mean=0, max=0`, `2048×2048`), её удаление безопасно и не меняет внешний вид.
- **`polyart_zombies_pack.glb`:** все **10 скинов** (`40–42` кости) и анимация `Take 001` сохранены. Перед массовым спавном рекомендуется разделить на 10 отдельных персонажей.

### Военная техника (`gaz_tigr_free.glb`, `vehicle_63bf527a.glb`)
- **`gaz_tigr_free.glb`:** `32` меша (не объединялись!), **2 анимации** сохранены, bbox `dX=-0.15%`. 4 дублирующих материала `Plastic_rubber*` с **одинаковой** normal-картой объединены `dedup()` в `Plastic_rubber.001` (без визуальных потерь).
- **`vehicle_63bf527a.glb`:** `96 → 16` мешей (статический транспорт, без анимаций/скинов и ссылок из GDScript). `2` `BLEND`-материала (`Material.003`, `FARFA`) сохранены с **`doubleSided=true`**. Требуется визуальное опознание в `ASSET_QA_SCENE.tscn` (`bbox 4.6×5.1×12.6`).

### Гражданский транспорт (`sedan1.glb`, `sedan2.glb`)
- Обе модели используются в `VehicleWreckSystem.gd:53` **только как статические остовы** (`instantiate_normalized()` + `tint_meshes()`, ссылок на отдельные колёса/двери в GDScript нет).
- `sedan1`: `16 → 1` меш, `9 591 → 6 500` тр., `normal+MR+AO` сохранены, `TANGENT` `1/1`, `UV0` `1/1`, VRAM `16 → 4 MiB`.
- `sedan2`: `15 → 2` меша, `16 463 → 7 998` тр., `normal+MR+AO` сохранены, `TANGENT` `2/2`, `UV0` `2/2`, VRAM `16 → 4 MiB`.

### Здания, дороги и пропы
- **GDScript-ссылки проверены:** `MiassCityBuilder.gd` грузит `shopping_mall.glb`, `little_shop.glb`, `russian_city_fence.glb` только через `ExternalAssetLoader.instantiate_normalized()` — зависимостей от имён дочерних мешей/узлов **нет**.
- **`military_base_2.glb` (`429 → 25` мешей):** проверка MD5 текстур подтвердила, что 3 пропавших имени (`New_Factory`, `RIver_Side_Fence_Grill`, `Tree_Base_T`) не удалены, а **объединены по идентичным текстурам** в `army_warehouse`, `RIver_Side_Fence` и `Tree_Base`.
- **`russian_roads_pack.glb` (`119 → 112` мешей):** все **119 узлов с мешами** на месте (`dedup` объединил 7 повторяющихся геометрий).
- **`little_shop.glb`:** устаревшее `KHR_materials_pbrSpecularGlossiness` заменено на стандартный `pbrMetallicRoughness` (11 normal-карт и `Glass` `BLEND` сохранены).
- **`the_gray_house.glb`:** служебные `VRaySun001` и `PhysCamera001` удалены; `296 → 30` мешей.
- **`country_house.glb`:** `1361 → 20` мешей (`-98.5%` draw calls).
- **`russian_city_fence.glb`:** `22 → 2` меша, оба сохранены с `doubleSided=true`.

---

## 3. Восстановление `doubleSided` (п. 4 задания)

Инструмент: `tools/asset_pipeline/restore_double_sided.mjs` (журнал: `Reports/double_sided_audit.json`). Обновлены **и `Assets_Optimized/`, и все `Assets_LOD/`**:

| Модель | Восстановленные материалы (`doubleSided=true`) | Итого `DS` |
|---|---|---|
| `military_base_2` | `barbwire`, `Tree_Base`, `Dry_Median_Tree`, `Trees_Sheet`, `FAR_PLANE`, `Fence`, `RIver_Side_Fence` | `7 / 25` |
| `the_gray_house` | `old_roof`, `trees` | `2 / 30` |
| `shopping_mall` | `ograda` | `1 / 4` |
| `little_shop` | `Roof_2`, `Roof_3`, `wire_115115115` (+ `Glass` уже был `DS`) | `4 / 12` |
| `country_house` | `Glass_01`, `Shifer_01`, `Shifer_2`, `grgrass` | `4 / 20` |
| `house` | `roof` | `1 / 5` |
| `russian_roads_pack` | `Road`, `bord`, `grass`, `Road1`, `Road3`, `Road2x`, `Road2x2`, `RoadYard` (+ `sever`, `decal1` уже были `DS`) | `10 / 12` |
| `traffic_light` | `plates` | `1 / 10` |
| `russian_city_fence` | (уже было `2 / 2`) | `2 / 2` |
| `vehicle_63bf527a` | (уже было `2 / 16` — `Material.003`, `FARFA`) | `2 / 16` |

## 4. Совместимость текстур с `GL Compatibility` / OpenGL ES 3.0 (п. 7)

- Все **18/18** оптимизированных GLB и **9/9** отдельных текстур имеют `POT=True` и макс. размер **`≤1024 px`** (большинство `≤512 px`).
- Альфа-канал сохранён в `fire_sheet_3x3.png` (`512×512` и `1024×1024` RGBA PNG) и в `BLEND`-материалах.
- Рекомендуется генерация `.import` файлов в Godot 4.8 Desktop (`compress/mode=2`, `mipmaps/generate=true`, `import_etc2_astc=true` уже включён в `project.godot`).
- Тестовая сцена готова: `app/src/main/assets/scenes/ASSET_QA_SCENE.tscn` (+ `app/src/main/assets/scripts/qa/AssetQAController.gd`).

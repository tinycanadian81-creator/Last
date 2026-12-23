# План безопасной очистки ветки `main` — LAST TANK

**Дата:** 2026-12-23  
**Целевой репозиторий:** `https://github.com/tinycanadian81-creator/Last` (публичный, ветка `main`, HEAD `8851c4a`).  
**Режим:** только планирование и чтение. Ни один файл не удалён и не изменён, история Git не переписывалась, `force push` не использовался, `commit`/`push`/`git init` и сборка APK не выполнялись.

---

## ⚠️ КРИТИЧЕСКОЕ ОБНАРУЖЕНИЕ (после перезапуска контейнера)

При проверке локального диска после ошибки/перезапуска контейнера (`2026-12-23`) обнаружено, что **4 крупных канонических файла (>23 MiB каждый) отсутствуют локально в AI Studio**, но **целы и присутствуют в GitHub `main` (`8851c4a`)**:

- `Assets_Original/drive/large_modular_pack_of_russian_roads.glb` (26.20 MiB)
- `Assets_Original/drive/little_shop.glb` (30.53 MiB)
- `Assets_Original/drive/traffic_light.glb` (24.83 MiB)
- `Assets_Original/drive/zombie.glb` (23.64 MiB)

*(Также локально отсутствуют 5 игнорируемых копий: `apk/last-tank-debug.apk` и 4 соответствующие копии в `qa_android_lab/app/src/main/assets/qa_assets/orig/`.)*

**Следствие:** очистку **обязательно выполнять поверх свежего `git clone` ветки `main` с GitHub**, где все 4 канонических Drive GLB уже есть! Нельзя слепо перезаписывать `main` файлами из текущего контейнера, иначе `stage_qa_assets.py` потеряет 4 обязательных источника.

---

## 1. Сводка всех `206` файлов к снятию с отслеживания Git

Текущая ветка `main` содержит **`648` файлов** (`1,505,463,492 B` / **`1435.72 MiB`** без сжатия).  
Из них **`442` файлов** (`451,364,176 B` / **`430.45 MiB`**) остаются в Git, а **`206` файлов** снимаются **только с отслеживания Git** (`git rm --cached`), без физического удаления на локальном компьютере.

| Категория | Файлов | Размер (B) | Размер (MiB) | Действие |
|---|---:|---:|---:|---|
| 1. Сгенерированные GLB QA Lab (восстанавливаются staging) | 98 | 409,278,776 B | 390.32 MiB | `git rm --cached` |
| 2. Дубли `Assets_LOD/*/*_LOD0.glb` | 18 | 46,954,464 B | 44.78 MiB | `git rm --cached` |
| 3. Дубли `Assets_Optimized_UVFixed/lods/*/*_LOD0.glb` | 2 | 4,795,616 B | 4.57 MiB | `git rm --cached` |
| 4. Дубли `Assets_Original/local_models/*` (кроме `btr80a.glb`) | 6 | 4,724,308 B | 4.51 MiB | `git rm --cached` |
| 5. Дубли `Assets_Original/local_textures/*` | 8 | 595,581 B | 0.57 MiB | `git rm --cached` |
| 6. Неиспользуемые файлы `Assets_Original/drive/` | 2 | 5,865,710 B | 5.59 MiB | `git rm --cached` |
| 7. Собранные APK и разделённые тома (`apk/`) | 35 | 560,262,385 B | 534.31 MiB | `git rm --cached` |
| 8. Кэш Godot основной игры (`app/src/main/assets/.godot/`) | 21 | 6,370,885 B | 6.08 MiB | `git rm --cached` |
| 9. Кэш Godot QA Lab (`qa_android_lab/app/src/main/assets/.godot/`) | 15 | 862,289 B | 0.82 MiB | `git rm --cached` |
| 10. Локальный архив резервной копии (`backups/`) | 1 | 14,389,302 B | 13.72 MiB | `git rm --cached` |
| **ИТОГО** | **206** | **1,054,099,316 B** | **1005.27 MiB** | **Локальные файлы не удаляются** |

*Важно:* обычный коммит с `git rm --cached` **не переписывает историю Git** и **не уменьшает старые коммиты** (`e7e158e`, `8851c4a`) — он безопасно убирает все `206` файлов из текущего дерева `main` (`HEAD`) и будущих клонов с `--depth=1` (GitHub Actions по умолчанию делает shallow clone!). Старые коммиты сохраняются в истории полностью.

---

## 2. Проверка зависимостей и точный список всех `206` файлов

Проведена прямая проверка всех скриптов, сцен, `project.godot`, Gradle-файлов и `tools/qa_staging/stage_qa_assets.py`: **`0` ссылок** на исключаемые не-staging файлы (`local_models/*` кроме `btr80a.glb`, `local_textures/*`, `*_LOD0.glb`, `shopping_mall (1).glb`, `.zip`, `apk/`, `backups/`). Все `98` GLB QA Lab побайтно восстанавливаются из оставшихся в Git источников.


### 1. Сгенерированные GLB QA Lab (восстанавливаются staging) (98 шт.)
- **Проверка зависимостей сборки:** НЕ нужен в Git (восстанавливается `tools/qa_staging/stage_qa_assets.py` перед сборкой QA Lab)
- **Действие:** Сохранить локально; убрать из Git (`git rm --cached`)

| # | Путь в Git | Размер (B) | Git SHA-1 | Есть локально сейчас |
|---:|---|---:|---|---|
| 1 | `qa_android_lab/app/src/main/assets/qa_assets/lod/btr80a_lod1.glb` | 2,161,956 | `54b5713159` | Да |
| 2 | `qa_android_lab/app/src/main/assets/qa_assets/lod/btr80a_lod2.glb` | 2,026,452 | `41cee3e457` | Да |
| 3 | `qa_android_lab/app/src/main/assets/qa_assets/lod/btr80a_lod3.glb` | 1,989,848 | `ba361a9be7` | Да |
| 4 | `qa_android_lab/app/src/main/assets/qa_assets/lod/country_house_lod1.glb` | 3,480,728 | `6ff4f9c13c` | Да |
| 5 | `qa_android_lab/app/src/main/assets/qa_assets/lod/country_house_lod2.glb` | 3,463,752 | `ca0f8ee7e0` | Да |
| 6 | `qa_android_lab/app/src/main/assets/qa_assets/lod/country_house_lod3.glb` | 3,462,776 | `dae1ad9083` | Да |
| 7 | `qa_android_lab/app/src/main/assets/qa_assets/lod/gaz_tigr_free_lod1.glb` | 1,905,396 | `0e7d1762c9` | Да |
| 8 | `qa_android_lab/app/src/main/assets/qa_assets/lod/gaz_tigr_free_lod2.glb` | 1,577,580 | `88c772725e` | Да |
| 9 | `qa_android_lab/app/src/main/assets/qa_assets/lod/gaz_tigr_free_lod3.glb` | 1,164,116 | `b4114e373c` | Да |
| 10 | `qa_android_lab/app/src/main/assets/qa_assets/lod/ghoul_animation_lod1.glb` | 502,900 | `dcd8610e3a` | Да |
| 11 | `qa_android_lab/app/src/main/assets/qa_assets/lod/ghoul_animation_lod2.glb` | 445,788 | `e2e913eb1b` | Да |
| 12 | `qa_android_lab/app/src/main/assets/qa_assets/lod/ghoul_animation_lod3.glb` | 400,436 | `3adf7c08f8` | Да |
| 13 | `qa_android_lab/app/src/main/assets/qa_assets/lod/house_lod1.glb` | 3,257,828 | `686bae5164` | Да |
| 14 | `qa_android_lab/app/src/main/assets/qa_assets/lod/house_lod2.glb` | 3,222,052 | `308a94c2fc` | Да |
| 15 | `qa_android_lab/app/src/main/assets/qa_assets/lod/house_lod3.glb` | 3,221,452 | `359070c9e7` | Да |
| 16 | `qa_android_lab/app/src/main/assets/qa_assets/lod/little_shop_lod1.glb` | 7,208,596 | `b97fcad920` | Да |
| 17 | `qa_android_lab/app/src/main/assets/qa_assets/lod/little_shop_lod2.glb` | 7,077,448 | `9bd2637f96` | Да |
| 18 | `qa_android_lab/app/src/main/assets/qa_assets/lod/little_shop_lod3.glb` | 6,981,940 | `254d26be75` | Да |
| 19 | `qa_android_lab/app/src/main/assets/qa_assets/lod/military_base_2_lod1.glb` | 2,966,908 | `a8726a99df` | Да |
| 20 | `qa_android_lab/app/src/main/assets/qa_assets/lod/military_base_2_lod2.glb` | 2,917,232 | `089ceae1ba` | Да |
| 21 | `qa_android_lab/app/src/main/assets/qa_assets/lod/military_base_2_lod3.glb` | 2,886,296 | `bf1243ca5f` | Да |
| 22 | `qa_android_lab/app/src/main/assets/qa_assets/lod/polyart_zombies_pack_lod1.glb` | 5,968,272 | `5ff353f610` | Да |
| 23 | `qa_android_lab/app/src/main/assets/qa_assets/lod/polyart_zombies_pack_lod2.glb` | 5,967,936 | `a07a548de8` | Да |
| 24 | `qa_android_lab/app/src/main/assets/qa_assets/lod/polyart_zombies_pack_lod3.glb` | 5,967,936 | `a07a548de8` | Да |
| 25 | `qa_android_lab/app/src/main/assets/qa_assets/lod/russian_city_fence_lod1.glb` | 39,136 | `cd332e044c` | Да |
| 26 | `qa_android_lab/app/src/main/assets/qa_assets/lod/russian_city_fence_lod2.glb` | 25,748 | `71da7d33c3` | Да |
| 27 | `qa_android_lab/app/src/main/assets/qa_assets/lod/russian_city_fence_lod3.glb` | 15,972 | `6cb67913aa` | Да |
| 28 | `qa_android_lab/app/src/main/assets/qa_assets/lod/russian_roads_pack_lod1.glb` | 4,780,524 | `75a88352ef` | Да |
| 29 | `qa_android_lab/app/src/main/assets/qa_assets/lod/russian_roads_pack_lod2.glb` | 4,731,100 | `5d8240884b` | Да |
| 30 | `qa_android_lab/app/src/main/assets/qa_assets/lod/russian_roads_pack_lod3.glb` | 4,698,092 | `af15d92e9c` | Да |
| 31 | `qa_android_lab/app/src/main/assets/qa_assets/lod/russian_village_house_lod1.glb` | 49,832 | `a56d014933` | Да |
| 32 | `qa_android_lab/app/src/main/assets/qa_assets/lod/russian_village_house_lod2.glb` | 49,832 | `a56d014933` | Да |
| 33 | `qa_android_lab/app/src/main/assets/qa_assets/lod/russian_village_house_lod3.glb` | 49,832 | `a56d014933` | Да |
| 34 | `qa_android_lab/app/src/main/assets/qa_assets/lod/sedan1_lod1.glb` | 1,127,732 | `5a181a573d` | Да |
| 35 | `qa_android_lab/app/src/main/assets/qa_assets/lod/sedan1_lod2.glb` | 1,032,412 | `25c99902de` | Да |
| 36 | `qa_android_lab/app/src/main/assets/qa_assets/lod/sedan1_lod3.glb` | 993,904 | `c0cb1e5a2a` | Да |
| 37 | `qa_android_lab/app/src/main/assets/qa_assets/lod/sedan2_lod1.glb` | 1,527,316 | `a414637353` | Да |
| 38 | `qa_android_lab/app/src/main/assets/qa_assets/lod/sedan2_lod2.glb` | 1,446,876 | `e34fe88a0c` | Да |
| 39 | `qa_android_lab/app/src/main/assets/qa_assets/lod/sedan2_lod3.glb` | 1,445,804 | `4d8c5af6d7` | Да |
| 40 | `qa_android_lab/app/src/main/assets/qa_assets/lod/shopping_mall_lod1.glb` | 63,900 | `dfb2a61974` | Да |
| 41 | `qa_android_lab/app/src/main/assets/qa_assets/lod/shopping_mall_lod2.glb` | 63,868 | `afd732cedf` | Да |
| 42 | `qa_android_lab/app/src/main/assets/qa_assets/lod/shopping_mall_lod3.glb` | 63,052 | `5b8c3e8b91` | Да |
| 43 | `qa_android_lab/app/src/main/assets/qa_assets/lod/the_gray_house_lod1.glb` | 3,037,112 | `217bb70e09` | Да |
| 44 | `qa_android_lab/app/src/main/assets/qa_assets/lod/the_gray_house_lod2.glb` | 3,033,712 | `70ce7c10f2` | Да |
| 45 | `qa_android_lab/app/src/main/assets/qa_assets/lod/the_gray_house_lod3.glb` | 3,031,032 | `575228b5f1` | Да |
| 46 | `qa_android_lab/app/src/main/assets/qa_assets/lod/traffic_light_lod1.glb` | 2,138,724 | `b1c76ffc52` | Да |
| 47 | `qa_android_lab/app/src/main/assets/qa_assets/lod/traffic_light_lod2.glb` | 2,117,720 | `8f2a4f3afa` | Да |
| 48 | `qa_android_lab/app/src/main/assets/qa_assets/lod/traffic_light_lod3.glb` | 2,104,536 | `f3bf164a71` | Да |
| 49 | `qa_android_lab/app/src/main/assets/qa_assets/lod/vehicle_63bf527a_lod1.glb` | 2,563,184 | `2ea4e59ebd` | Да |
| 50 | `qa_android_lab/app/src/main/assets/qa_assets/lod/vehicle_63bf527a_lod2.glb` | 2,555,616 | `8c6c8fa536` | Да |
| 51 | `qa_android_lab/app/src/main/assets/qa_assets/lod/vehicle_63bf527a_lod3.glb` | 2,552,888 | `c8c704fe61` | Да |
| 52 | `qa_android_lab/app/src/main/assets/qa_assets/lod/zombie_lod1.glb` | 2,462,692 | `70f23c4205` | Да |
| 53 | `qa_android_lab/app/src/main/assets/qa_assets/lod/zombie_lod2.glb` | 2,350,120 | `e203e3e476` | Да |
| 54 | `qa_android_lab/app/src/main/assets/qa_assets/lod/zombie_lod3.glb` | 2,264,472 | `c4082bfafe` | Да |
| 55 | `qa_android_lab/app/src/main/assets/qa_assets/opt/btr80a.glb` | 2,515,156 | `f2658919d0` | Да |
| 56 | `qa_android_lab/app/src/main/assets/qa_assets/opt/country_house.glb` | 3,552,716 | `765ec60cac` | Да |
| 57 | `qa_android_lab/app/src/main/assets/qa_assets/opt/gaz_tigr_free.glb` | 2,227,188 | `a4f91f5a8a` | Да |
| 58 | `qa_android_lab/app/src/main/assets/qa_assets/opt/ghoul_animation.glb` | 557,108 | `d9c07b90e5` | Да |
| 59 | `qa_android_lab/app/src/main/assets/qa_assets/opt/house.glb` | 3,351,932 | `fd5c906c44` | Да |
| 60 | `qa_android_lab/app/src/main/assets/qa_assets/opt/little_shop.glb` | 7,346,356 | `7a26f252c2` | Да |
| 61 | `qa_android_lab/app/src/main/assets/qa_assets/opt/military_base_2.glb` | 3,095,644 | `9297132064` | Да |
| 62 | `qa_android_lab/app/src/main/assets/qa_assets/opt/polyart_zombies_pack.glb` | 5,969,800 | `c7be49acc9` | Да |
| 63 | `qa_android_lab/app/src/main/assets/qa_assets/opt/russian_city_fence.glb` | 52,320 | `adcccf2fa7` | Да |
| 64 | `qa_android_lab/app/src/main/assets/qa_assets/opt/russian_roads_pack.glb` | 4,837,476 | `5c224562f9` | Да |
| 65 | `qa_android_lab/app/src/main/assets/qa_assets/opt/russian_village_house.glb` | 49,904 | `b1438f2b01` | Да |
| 66 | `qa_android_lab/app/src/main/assets/qa_assets/opt/sedan1.glb` | 1,215,524 | `5d5222f4b2` | Да |
| 67 | `qa_android_lab/app/src/main/assets/qa_assets/opt/sedan2.glb` | 1,677,360 | `95d97b3faf` | Да |
| 68 | `qa_android_lab/app/src/main/assets/qa_assets/opt/shopping_mall.glb` | 65,232 | `10b83e7e6f` | Да |
| 69 | `qa_android_lab/app/src/main/assets/qa_assets/opt/the_gray_house.glb` | 3,043,940 | `2a94025c87` | Да |
| 70 | `qa_android_lab/app/src/main/assets/qa_assets/opt/traffic_light.glb` | 2,222,044 | `759550790f` | Да |
| 71 | `qa_android_lab/app/src/main/assets/qa_assets/opt/vehicle_63bf527a.glb` | 2,601,140 | `6420ef1e34` | Да |
| 72 | `qa_android_lab/app/src/main/assets/qa_assets/opt/zombie.glb` | 2,573,624 | `51c76b7217` | Да |
| 73 | `qa_android_lab/app/src/main/assets/qa_assets/orig/btr80a.glb` | 14,488,020 | `d22796d3f5` | Да |
| 74 | `qa_android_lab/app/src/main/assets/qa_assets/orig/country_house.glb` | 6,851,508 | `3cefbf1b71` | Да |
| 75 | `qa_android_lab/app/src/main/assets/qa_assets/orig/gaz_tigr_free.glb` | 6,566,500 | `4af26cecd1` | Да |
| 76 | `qa_android_lab/app/src/main/assets/qa_assets/orig/ghoul_animation.glb` | 753,588 | `7c8e38b94c` | Да |
| 77 | `qa_android_lab/app/src/main/assets/qa_assets/orig/house.glb` | 15,059,576 | `a8509595ad` | Да |
| 78 | `qa_android_lab/app/src/main/assets/qa_assets/orig/little_shop.glb` | 32,009,804 | `a6a90416c6` | Нет (в GitHub `main` есть) |
| 79 | `qa_android_lab/app/src/main/assets/qa_assets/orig/military_base_2.glb` | 15,514,432 | `9613526733` | Да |
| 80 | `qa_android_lab/app/src/main/assets/qa_assets/orig/polyart_zombies_pack.glb` | 7,194,056 | `8110ef512a` | Да |
| 81 | `qa_android_lab/app/src/main/assets/qa_assets/orig/russian_city_fence.glb` | 85,460 | `62f8bd15d2` | Да |
| 82 | `qa_android_lab/app/src/main/assets/qa_assets/orig/russian_roads_pack.glb` | 27,470,764 | `20d9b71ce6` | Нет (в GitHub `main` есть) |
| 83 | `qa_android_lab/app/src/main/assets/qa_assets/orig/russian_village_house.glb` | 271,868 | `68c202df0e` | Да |
| 84 | `qa_android_lab/app/src/main/assets/qa_assets/orig/sedan1.glb` | 3,933,060 | `3c58fc4844` | Да |
| 85 | `qa_android_lab/app/src/main/assets/qa_assets/orig/sedan2.glb` | 5,055,480 | `8fa7c68a05` | Да |
| 86 | `qa_android_lab/app/src/main/assets/qa_assets/orig/shopping_mall.glb` | 4,945,324 | `3fb219b139` | Да |
| 87 | `qa_android_lab/app/src/main/assets/qa_assets/orig/the_gray_house.glb` | 16,341,388 | `b4231f3567` | Да |
| 88 | `qa_android_lab/app/src/main/assets/qa_assets/orig/traffic_light.glb` | 26,038,796 | `64964634a8` | Нет (в GitHub `main` есть) |
| 89 | `qa_android_lab/app/src/main/assets/qa_assets/orig/vehicle_63bf527a.glb` | 4,077,696 | `9052eb3e4a` | Да |
| 90 | `qa_android_lab/app/src/main/assets/qa_assets/orig/zombie.glb` | 24,790,904 | `35c5236a6d` | Нет (в GitHub `main` есть) |
| 91 | `qa_android_lab/app/src/main/assets/qa_assets/uvfixed/traffic_light.glb` | 2,222,016 | `5abe5a38e0` | Да |
| 92 | `qa_android_lab/app/src/main/assets/qa_assets/uvfixed/traffic_light_lod1.glb` | 2,138,696 | `de3cf8b694` | Да |
| 93 | `qa_android_lab/app/src/main/assets/qa_assets/uvfixed/traffic_light_lod2.glb` | 2,117,696 | `428e8ddc4c` | Да |
| 94 | `qa_android_lab/app/src/main/assets/qa_assets/uvfixed/traffic_light_lod3.glb` | 2,104,508 | `f695cbe996` | Да |
| 95 | `qa_android_lab/app/src/main/assets/qa_assets/uvfixed/zombie.glb` | 2,573,600 | `067f033c05` | Да |
| 96 | `qa_android_lab/app/src/main/assets/qa_assets/uvfixed/zombie_lod1.glb` | 2,462,668 | `3f4eda096c` | Да |
| 97 | `qa_android_lab/app/src/main/assets/qa_assets/uvfixed/zombie_lod2.glb` | 2,350,092 | `d11ac0715a` | Да |
| 98 | `qa_android_lab/app/src/main/assets/qa_assets/uvfixed/zombie_lod3.glb` | 2,264,448 | `0dd49761e2` | Да |

### 2. Дубли `Assets_LOD/*/*_LOD0.glb` (18 шт.)
- **Проверка зависимостей сборки:** НЕ нужен (ни `VisualQALab.gd`, ни `AssetQAController.gd:240` не читают `*_LOD0.glb`; используют `Assets_Optimized/`)
- **Действие:** Сохранить локально; убрать из Git (`git rm --cached`)

| # | Путь в Git | Размер (B) | Git SHA-1 | Есть локально сейчас |
|---:|---|---:|---|---|
| 1 | `Assets_LOD/btr80a/btr80a_LOD0.glb` | 2,515,156 | `f2658919d0` | Да |
| 2 | `Assets_LOD/country_house/country_house_LOD0.glb` | 3,552,716 | `765ec60cac` | Да |
| 3 | `Assets_LOD/gaz_tigr_free/gaz_tigr_free_LOD0.glb` | 2,227,188 | `a4f91f5a8a` | Да |
| 4 | `Assets_LOD/ghoul_animation/ghoul_animation_LOD0.glb` | 557,108 | `d9c07b90e5` | Да |
| 5 | `Assets_LOD/house/house_LOD0.glb` | 3,351,932 | `fd5c906c44` | Да |
| 6 | `Assets_LOD/little_shop/little_shop_LOD0.glb` | 7,346,356 | `7a26f252c2` | Да |
| 7 | `Assets_LOD/military_base_2/military_base_2_LOD0.glb` | 3,095,644 | `9297132064` | Да |
| 8 | `Assets_LOD/polyart_zombies_pack/polyart_zombies_pack_LOD0.glb` | 5,969,800 | `c7be49acc9` | Да |
| 9 | `Assets_LOD/russian_city_fence/russian_city_fence_LOD0.glb` | 52,320 | `adcccf2fa7` | Да |
| 10 | `Assets_LOD/russian_roads_pack/russian_roads_pack_LOD0.glb` | 4,837,476 | `5c224562f9` | Да |
| 11 | `Assets_LOD/russian_village_house/russian_village_house_LOD0.glb` | 49,904 | `b1438f2b01` | Да |
| 12 | `Assets_LOD/sedan1/sedan1_LOD0.glb` | 1,215,524 | `5d5222f4b2` | Да |
| 13 | `Assets_LOD/sedan2/sedan2_LOD0.glb` | 1,677,360 | `95d97b3faf` | Да |
| 14 | `Assets_LOD/shopping_mall/shopping_mall_LOD0.glb` | 65,232 | `10b83e7e6f` | Да |
| 15 | `Assets_LOD/the_gray_house/the_gray_house_LOD0.glb` | 3,043,940 | `2a94025c87` | Да |
| 16 | `Assets_LOD/traffic_light/traffic_light_LOD0.glb` | 2,222,044 | `759550790f` | Да |
| 17 | `Assets_LOD/vehicle_63bf527a/vehicle_63bf527a_LOD0.glb` | 2,601,140 | `6420ef1e34` | Да |
| 18 | `Assets_LOD/zombie/zombie_LOD0.glb` | 2,573,624 | `51c76b7217` | Да |

### 3. Дубли `Assets_Optimized_UVFixed/lods/*/*_LOD0.glb` (2 шт.)
- **Проверка зависимостей сборки:** НЕ нужен (`uvfixed_lods[0]` указывает на `Assets_Optimized_UVFixed/<id>.glb`)
- **Действие:** Сохранить локально; убрать из Git (`git rm --cached`)

| # | Путь в Git | Размер (B) | Git SHA-1 | Есть локально сейчас |
|---:|---|---:|---|---|
| 1 | `Assets_Optimized_UVFixed/lods/traffic_light/traffic_light_LOD0.glb` | 2,222,016 | `5abe5a38e0` | Да |
| 2 | `Assets_Optimized_UVFixed/lods/zombie/zombie_LOD0.glb` | 2,573,600 | `067f033c05` | Да |

### 4. Дубли `Assets_Original/local_models/*` (кроме `btr80a.glb`) (6 шт.)
- **Проверка зависимостей сборки:** НЕ нужен (`btr80a.glb` остаётся в Git как `PURE_3`; 6 других дублируются в `app/` и `Assets_Original/drive/`)
- **Действие:** Сохранить локально; убрать из Git (`git rm --cached`)

| # | Путь в Git | Размер (B) | Git SHA-1 | Есть локально сейчас |
|---:|---|---:|---|---|
| 1 | `Assets_Original/local_models/ghoul_animation.glb` | 753,588 | `7c8e38b94c` | Да |
| 2 | `Assets_Original/local_models/little_shop.glb` | 1,623,068 | `68d2e089ea` | Да |
| 3 | `Assets_Original/local_models/russian_city_fence.glb` | 85,460 | `62f8bd15d2` | Да |
| 4 | `Assets_Original/local_models/sedan1.glb` | 726,460 | `72e0d691b0` | Да |
| 5 | `Assets_Original/local_models/sedan2.glb` | 1,470,412 | `4d0342488a` | Да |
| 6 | `Assets_Original/local_models/shopping_mall.glb` | 65,320 | `4f1a65b22d` | Да |

### 5. Дубли `Assets_Original/local_textures/*` (8 шт.)
- **Проверка зависимостей сборки:** НЕ нужен (`0` ссылок в активных скриптах/сценах/Gradle)
- **Действие:** Сохранить локально; убрать из Git (`git rm --cached`)

| # | Путь в Git | Размер (B) | Git SHA-1 | Есть локально сейчас |
|---:|---|---:|---|---|
| 1 | `Assets_Original/local_textures/curb_real.jpg` | 4,268 | `e2b9c7eb1d` | Да |
| 2 | `Assets_Original/local_textures/fire_sheet_3x3.png` | 324,667 | `043dee9799` | Да |
| 3 | `Assets_Original/local_textures/grass_real.jpg` | 115,721 | `d3fd3a9f60` | Да |
| 4 | `Assets_Original/local_textures/road_2x2.jpg` | 32,544 | `4f94bd44e1` | Да |
| 5 | `Assets_Original/local_textures/road_2x2_normal.jpg` | 11,776 | `dc6c15fd73` | Да |
| 6 | `Assets_Original/local_textures/road_main.jpg` | 37,609 | `bdba70cfb3` | Да |
| 7 | `Assets_Original/local_textures/road_main_normal.jpg` | 22,862 | `e95c9e8a0a` | Да |
| 8 | `Assets_Original/local_textures/road_yard.jpg` | 46,134 | `3692a7a77d` | Да |

### 6. Неиспользуемые файлы `Assets_Original/drive/` (2 шт.)
- **Проверка зависимостей сборки:** НЕ нужен (`0` ссылок во всём проекте)
- **Действие:** Сохранить локально; убрать из Git (`git rm --cached`)

| # | Путь в Git | Размер (B) | Git SHA-1 | Есть локально сейчас |
|---:|---|---:|---|---|
| 1 | `Assets_Original/drive/realistic-fire-flames-checkered-transparent-background-burn-hot-heat-flame-wildfire-energy-vector-il.zip` | 5,422,778 | `5e49a3ecd6` | Да |
| 2 | `Assets_Original/drive/shopping_mall (1).glb` | 442,932 | `170d16436f` | Да |

### 7. Собранные APK и разделённые тома (`apk/`) (35 шт.)
- **Проверка зависимостей сборки:** НЕ нужен (артефакты сборки; место им в GitHub Releases / Artifacts, не в дереве Git)
- **Действие:** Сохранить локально; убрать из Git (`git rm --cached`)

| # | Путь в Git | Размер (B) | Git SHA-1 | Есть локально сейчас |
|---:|---|---:|---|---|
| 1 | `apk/LastTank-v1.4-arm64.apk.001` | 15,728,640 | `2033636597` | Да |
| 2 | `apk/LastTank-v1.4-arm64.apk.002` | 15,728,640 | `472dc46540` | Да |
| 3 | `apk/LastTank-v1.4-arm64.apk.003` | 15,436,570 | `0c835a9dc0` | Да |
| 4 | `apk/last-tank-debug.apk` | 32,844,247 | `a9f30f3e23` | Нет (в GitHub `main` есть) |
| 5 | `apk/qa_lab_v1.1/LastTank-QA-Lab-v1.1-arm64.apk.001` | 15,728,640 | `93b27dd196` | Да |
| 6 | `apk/qa_lab_v1.1/LastTank-QA-Lab-v1.1-arm64.apk.002` | 15,728,640 | `3989f19262` | Да |
| 7 | `apk/qa_lab_v1.1/LastTank-QA-Lab-v1.1-arm64.apk.003` | 15,728,640 | `f45337acfb` | Да |
| 8 | `apk/qa_lab_v1.1/LastTank-QA-Lab-v1.1-arm64.apk.004` | 15,728,640 | `f5c8e867df` | Да |
| 9 | `apk/qa_lab_v1.1/LastTank-QA-Lab-v1.1-arm64.apk.005` | 15,728,640 | `05f3edac22` | Да |
| 10 | `apk/qa_lab_v1.1/LastTank-QA-Lab-v1.1-arm64.apk.006` | 15,728,640 | `f188927dda` | Да |
| 11 | `apk/qa_lab_v1.1/LastTank-QA-Lab-v1.1-arm64.apk.007` | 15,728,640 | `73edfde646` | Да |
| 12 | `apk/qa_lab_v1.1/LastTank-QA-Lab-v1.1-arm64.apk.008` | 15,728,640 | `7ec34313c5` | Да |
| 13 | `apk/qa_lab_v1.1/LastTank-QA-Lab-v1.1-arm64.apk.009` | 15,728,640 | `c5a54b99ef` | Да |
| 14 | `apk/qa_lab_v1.1/LastTank-QA-Lab-v1.1-arm64.apk.010` | 15,728,640 | `cff60afeac` | Да |
| 15 | `apk/qa_lab_v1.1/LastTank-QA-Lab-v1.1-arm64.apk.011` | 15,728,640 | `906127a9e0` | Да |
| 16 | `apk/qa_lab_v1.1/LastTank-QA-Lab-v1.1-arm64.apk.012` | 15,728,640 | `de606df1cf` | Да |
| 17 | `apk/qa_lab_v1.1/LastTank-QA-Lab-v1.1-arm64.apk.013` | 15,728,640 | `8aa5ad7209` | Да |
| 18 | `apk/qa_lab_v1.1/LastTank-QA-Lab-v1.1-arm64.apk.014` | 15,728,640 | `a6eac1c2e9` | Да |
| 19 | `apk/qa_lab_v1.1/LastTank-QA-Lab-v1.1-arm64.apk.015` | 15,728,640 | `2f700c80ff` | Да |
| 20 | `apk/qa_lab_v1.1/LastTank-QA-Lab-v1.1-arm64.apk.016` | 15,728,640 | `09dc525fcb` | Да |
| 21 | `apk/qa_lab_v1.1/LastTank-QA-Lab-v1.1-arm64.apk.017` | 15,728,640 | `2e003804af` | Да |
| 22 | `apk/qa_lab_v1.1/LastTank-QA-Lab-v1.1-arm64.apk.018` | 15,728,640 | `aa0f207b8e` | Да |
| 23 | `apk/qa_lab_v1.1/LastTank-QA-Lab-v1.1-arm64.apk.019` | 15,728,640 | `35d9dbdc15` | Да |
| 24 | `apk/qa_lab_v1.1/LastTank-QA-Lab-v1.1-arm64.apk.020` | 15,728,640 | `b8647c52fb` | Да |
| 25 | `apk/qa_lab_v1.1/LastTank-QA-Lab-v1.1-arm64.apk.021` | 15,728,640 | `2da423b7cf` | Да |
| 26 | `apk/qa_lab_v1.1/LastTank-QA-Lab-v1.1-arm64.apk.022` | 15,728,640 | `b404267712` | Да |
| 27 | `apk/qa_lab_v1.1/LastTank-QA-Lab-v1.1-arm64.apk.023` | 15,728,640 | `1babf92a65` | Да |
| 28 | `apk/qa_lab_v1.1/LastTank-QA-Lab-v1.1-arm64.apk.024` | 15,728,640 | `7d55a42ef1` | Да |
| 29 | `apk/qa_lab_v1.1/LastTank-QA-Lab-v1.1-arm64.apk.025` | 15,728,640 | `91d5ad7585` | Да |
| 30 | `apk/qa_lab_v1.1/LastTank-QA-Lab-v1.1-arm64.apk.026` | 15,728,640 | `0cfa9cff2b` | Да |
| 31 | `apk/qa_lab_v1.1/LastTank-QA-Lab-v1.1-arm64.apk.027` | 15,728,640 | `904488255c` | Да |
| 32 | `apk/qa_lab_v1.1/LastTank-QA-Lab-v1.1-arm64.apk.028` | 15,728,640 | `631498de5a` | Да |
| 33 | `apk/qa_lab_v1.1/LastTank-QA-Lab-v1.1-arm64.apk.029` | 15,728,640 | `685905dd0d` | Да |
| 34 | `apk/qa_lab_v1.1/LastTank-QA-Lab-v1.1-arm64.apk.030` | 15,728,640 | `d917475c50` | Да |
| 35 | `apk/qa_lab_v1.1/LastTank-QA-Lab-v1.1-arm64.apk.031` | 8,665,088 | `b0dff54d4a` | Да |

### 8. Кэш Godot основной игры (`app/src/main/assets/.godot/`) (21 шт.)
- **Проверка зависимостей сборки:** НЕ нужен (служебный кэш редактора; регенерируется Godot)
- **Действие:** Сохранить локально; убрать из Git (`git rm --cached`)

| # | Путь в Git | Размер (B) | Git SHA-1 | Есть локально сейчас |
|---:|---|---:|---|---|
| 1 | `app/src/main/assets/.godot/.gdignore` | 1 | `8b13789179` | Да |
| 2 | `app/src/main/assets/.godot/editor/DejaVuSans-Bold.ttf-ca97b5ff67f808c6a578b98a2cb8e0fc.fontdata-folding-a32461c76e1e066977bfc0598d29b467.cfg` | 49 | `e860dd492d` | Да |
| 3 | `app/src/main/assets/.godot/editor/DejaVuSans.ttf-178e8f184caa85854adec7368964cca3.fontdata-folding-ef5636472fd69d55dd3114646eccc24b.cfg` | 49 | `e860dd492d` | Да |
| 4 | `app/src/main/assets/.godot/editor/Main.tscn-folding-4a24720ee5e787dbe30abc634fa3679d.cfg` | 136 | `ae3387e1c6` | Да |
| 5 | `app/src/main/assets/.godot/editor/btr80a.glb-3ba941195a49ee46c9c6aa15c4f84264.scn-folding-3ddca8f72f5ba99c2227a605f76fdbff.cfg` | 49 | `e860dd492d` | Да |
| 6 | `app/src/main/assets/.godot/editor/filesystem_cache10` | 5,718 | `0fef874906` | Да |
| 7 | `app/src/main/assets/.godot/editor/inter.ttf-43c41d5a044cd95bcceb752713eb33b7.fontdata-folding-96a03254911421d8f7686484e31432d2.cfg` | 49 | `e860dd492d` | Да |
| 8 | `app/src/main/assets/.godot/editor/jetbrains_mono.ttf-c6fb2064e6549327e2ae26409cd8dde2.fontdata-folding-05cc8b1784672467adbf5b69afb78557.cfg` | 49 | `e860dd492d` | Да |
| 9 | `app/src/main/assets/.godot/editor/project_metadata.cfg` | 189 | `308641f36d` | Да |
| 10 | `app/src/main/assets/.godot/global_script_class_cache.cfg` | 10,156 | `f4840a77bf` | Да |
| 11 | `app/src/main/assets/.godot/imported/DejaVuSans-Bold.ttf-ca97b5ff67f808c6a578b98a2cb8e0fc.fontdata` | 396,732 | `06190395b8` | Да |
| 12 | `app/src/main/assets/.godot/imported/DejaVuSans-Bold.ttf-ca97b5ff67f808c6a578b98a2cb8e0fc.md5` | 91 | `aa2d45015e` | Да |
| 13 | `app/src/main/assets/.godot/imported/DejaVuSans.ttf-178e8f184caa85854adec7368964cca3.fontdata` | 428,800 | `4fe13ddb63` | Да |
| 14 | `app/src/main/assets/.godot/imported/DejaVuSans.ttf-178e8f184caa85854adec7368964cca3.md5` | 91 | `c263ae5b40` | Да |
| 15 | `app/src/main/assets/.godot/imported/btr80a.glb-3ba941195a49ee46c9c6aa15c4f84264.md5` | 91 | `970b2f102b` | Да |
| 16 | `app/src/main/assets/.godot/imported/btr80a.glb-3ba941195a49ee46c9c6aa15c4f84264.scn` | 5,460,028 | `ddf5a186d2` | Да |
| 17 | `app/src/main/assets/.godot/imported/inter.ttf-43c41d5a044cd95bcceb752713eb33b7.fontdata` | 34,122 | `11ed0ea36a` | Да |
| 18 | `app/src/main/assets/.godot/imported/inter.ttf-43c41d5a044cd95bcceb752713eb33b7.md5` | 91 | `2e35e50ee0` | Да |
| 19 | `app/src/main/assets/.godot/imported/jetbrains_mono.ttf-c6fb2064e6549327e2ae26409cd8dde2.fontdata` | 32,311 | `a1effec3de` | Да |
| 20 | `app/src/main/assets/.godot/imported/jetbrains_mono.ttf-c6fb2064e6549327e2ae26409cd8dde2.md5` | 91 | `687e0bc46a` | Да |
| 21 | `app/src/main/assets/.godot/uid_cache.bin` | 1,992 | `bdc8848ce3` | Да |

### 9. Кэш Godot QA Lab (`qa_android_lab/app/src/main/assets/.godot/`) (15 шт.)
- **Проверка зависимостей сборки:** НЕ нужен (служебный кэш редактора; регенерируется Godot)
- **Действие:** Сохранить локально; убрать из Git (`git rm --cached`)

| # | Путь в Git | Размер (B) | Git SHA-1 | Есть локально сейчас |
|---:|---|---:|---|---|
| 1 | `qa_android_lab/app/src/main/assets/.godot/.gdignore` | 1 | `8b13789179` | Да |
| 2 | `qa_android_lab/app/src/main/assets/.godot/editor/DejaVuSans-Bold.ttf-ca97b5ff67f808c6a578b98a2cb8e0fc.fontdata-folding-a32461c76e1e066977bfc0598d29b467.cfg` | 49 | `e860dd492d` | Да |
| 3 | `qa_android_lab/app/src/main/assets/.godot/editor/DejaVuSans.ttf-178e8f184caa85854adec7368964cca3.fontdata-folding-ef5636472fd69d55dd3114646eccc24b.cfg` | 49 | `e860dd492d` | Да |
| 4 | `qa_android_lab/app/src/main/assets/.godot/editor/VISUAL_QA_LAB.tscn-folding-e140515440a3c00bfb7a9d58c753eece.cfg` | 136 | `ae3387e1c6` | Да |
| 5 | `qa_android_lab/app/src/main/assets/.godot/editor/filesystem_cache10` | 1,145 | `52c15b9d5e` | Да |
| 6 | `qa_android_lab/app/src/main/assets/.godot/editor/inter.ttf-43c41d5a044cd95bcceb752713eb33b7.fontdata-folding-96a03254911421d8f7686484e31432d2.cfg` | 49 | `e860dd492d` | Да |
| 7 | `qa_android_lab/app/src/main/assets/.godot/editor/project_metadata.cfg` | 209 | `a2f2a7aaf1` | Да |
| 8 | `qa_android_lab/app/src/main/assets/.godot/global_script_class_cache.cfg` | 494 | `a85732428b` | Да |
| 9 | `qa_android_lab/app/src/main/assets/.godot/imported/DejaVuSans-Bold.ttf-ca97b5ff67f808c6a578b98a2cb8e0fc.fontdata` | 396,732 | `06190395b8` | Да |
| 10 | `qa_android_lab/app/src/main/assets/.godot/imported/DejaVuSans-Bold.ttf-ca97b5ff67f808c6a578b98a2cb8e0fc.md5` | 91 | `aa2d45015e` | Да |
| 11 | `qa_android_lab/app/src/main/assets/.godot/imported/DejaVuSans.ttf-178e8f184caa85854adec7368964cca3.fontdata` | 428,800 | `4fe13ddb63` | Да |
| 12 | `qa_android_lab/app/src/main/assets/.godot/imported/DejaVuSans.ttf-178e8f184caa85854adec7368964cca3.md5` | 91 | `c263ae5b40` | Да |
| 13 | `qa_android_lab/app/src/main/assets/.godot/imported/inter.ttf-43c41d5a044cd95bcceb752713eb33b7.fontdata` | 34,122 | `11ed0ea36a` | Да |
| 14 | `qa_android_lab/app/src/main/assets/.godot/imported/inter.ttf-43c41d5a044cd95bcceb752713eb33b7.md5` | 91 | `2e35e50ee0` | Да |
| 15 | `qa_android_lab/app/src/main/assets/.godot/uid_cache.bin` | 230 | `1b519b1102` | Да |

### 10. Локальный архив резервной копии (`backups/`) (1 шт.)
- **Проверка зависимостей сборки:** НЕ нужен (устаревший снимок от 2026-12-20; секретов внутри нет)
- **Действие:** Сохранить локально; убрать из Git (`git rm --cached`)

| # | Путь в Git | Размер (B) | Git SHA-1 | Есть локально сейчас |
|---:|---|---:|---|---|
| 1 | `backups/pre_recovery_20261220.tar.gz` | 14,389,302 | `ef3e623fd4` | Да |

---

## 3. Проверка `public/assets/aistudio/` (приватность скриншотов)

**Ни один файл не удалялся.** Проверены все **`27`** изображений в `public/assets/aistudio/`:

### 3.1. Проверка метаданных (EXIF / GPS / XMP / PNG-текст)
- **`has_gps = False` на всех `27/27` файлах** (GPS-координат не обнаружено).
- У `25/27` JPG присутствует базовый заголовок `Exif` (обычные служебные теги изображения/устройства), у `road-3_74c3e6bd.jpg` также есть XMP-блок.

### 3.2. Визуальный осмотр всех `12` скриншотов (`Screenshot_*`)
| Группа | Файлы | Что реально видно на изображении | Личные данные | Рекомендация |
|---|---|---|---|---|
| **Instagram (3 шт.)** | `Screenshot_20261214_022755_Instagram_74731c4e.jpg`<br>`Screenshot_20261215_130019_Instagram_967fcf3d.jpg`<br>`Screenshot_20261215_130030_Instagram_3faf8e5d.jpg` | Публичный пост/Reels стороннего аккаунта `mantakustudio` (референс танков); верхняя строка Android (время, погода `-6°`, значок VPN, заряд `96`/`84`) | **Нет** (ни ФИО, ни e-mail, ни переписок, ни профиля пользователя) | По вашему решению можно убрать из публичного Git (чужой контент/референс, не нужен для сборки APK) |
| **Chrome (1 шт.)** | `Screenshot_20261216_130741_Chrome_ce4e3fa5.jpg` | Пустая вкладка с иконкой ошибки загрузки `Dead Drift`; верхняя строка Android (`-8°`, VPN, заряд `92`) | **Нет** | Бесполезный скриншот ошибки — по вашему решению можно убрать из Git |
| **RAR (3 шт.)** | `Screenshot_20261215_145021_RAR_d3029ed1.jpg`<br>`Screenshot_20261220_034006_RAR_02e5ab00.jpg`<br>`Screenshot_20261220_034021_RAR_01afb184.jpg` | Списки файлов старых ZIP-архивов проекта (`dead-drift-dec-15-2026-2-43-13-pm.zip`, `dead-drift-dec-20-2026-3-36-24-am.zip`: папки `.aistudio`, `apk`, `app`, `gradle`, и т.д.); строка Android (`-5°`, VPN, заряд `62`/`89`) | **Нет** (секретов/ключей/путей к личным папкам телефона нет) | Не нужны для сборки — по вашему решению можно убрать из Git |
| **Last Tank (5 шт.)** | `Screenshot_20261217_134642_Last_Tank_2157c73d.jpg`<br>`Screenshot_20261217_134727_Last_Tank_ba08b45c.jpg`<br>`Screenshot_20261218_173019_Last_Tank_bd9cffd6.jpg`<br>`Screenshot_20261220_032506_Last_Tank_2b7e4c1e.jpg`<br>`Screenshot_20261220_033238_Last_Tank_ab57eedd.jpg` | Геймплей и меню паузы игры LAST TANK (на 2-х видна верхняя строка Android с зарядом `67`, на игровом HUD — текст миссии «Миасс») | **Нет** | Можно оставить или убрать (для сборки Android APK не используются) |

*Вывод:* критичных утечек личных данных в `public/assets/aistudio/` **не найдено**. Однако ни один из `12` скриншотов **не нужен** для сборки Android APK — удалять их из Git следует **только после вашего отдельного подтверждения**. (Остальные `15` файлов — `1797*`, `grok_*`, `BTR-80A`, `road-3`, `file_*` — концепты/текстуры/референсы; также не используются Android-сборкой.)

---

## 4. Локальные изменения и новые staging-файлы для коммита очистки

### 4.1. Изменённые файлы (`2` шт., обновить поверх `main`)
1. `.gitignore` (`381 B` → `1,378 B`, SHA-1 `0487ca4c3a`) — правила безопасности + исключения Варианта 1A.
2. `qa_android_lab/app/build.gradle.kts` (`1,418 B` → `2,231 B`, SHA-1 `4ded64c735`) — добавлена Gradle-задача `stageQaAssets` (привязана к `preBuild`).

### 4.2. Новые локальные файлы для добавления (`6` шт. + данный план = `7` шт.)
1. `tools/qa_staging/stage_qa_assets.py` (**обязательный**) — staging и SHA-256 проверка 98 GLB.
2. `ASSET_DUPLICATE_AUDIT.md` — аудит дубликатов SHA-256.
3. `ASSET_STAGING_PLAN.md` — план Варианта 1A.
4. `ASSET_STAGING_IMPLEMENTATION_REPORT.md` — отчёт реализации staging.
5. `ASSET_STAGING_VALIDATION.json` — протокол проверок с SHA-256 всех 98 GLB.
6. `GITHUB_PRE_SYNC_AUDIT.md` *(сейчас отсутствует локально после перезапуска контейнера — при необходимости пересоздать)*.
7. `GITHUB_CLEANUP_PLAN.md` — данный план (по желанию).

---

## 5. Готовность чистого клона к сборке обеих ARM64 APK после очистки

| Проверка | Основная игра (`:app:assembleDebug -PtargetAbi=arm64-v8a`) | QA Lab (`-p qa_android_lab :app:assembleDebug`) |
|---|---|---|
| Исходники и сцены (`project.godot`, `.gd`, `.tscn`) | **Да** (`app/src/main/assets/`) | **Да** (`qa_android_lab/app/src/main/assets/`) |
| Игровые/QA ресурсы после очистки `206` файлов | **Да** (автономно внутри `app/src/main/assets/`, `0` зависимостей от `qa_android_lab` или исключённых файлов) | **Да** (`stage_qa_assets.py` восстанавливает `98/98` GLB из оставшихся `442` файлов Git, включая 4 Drive GLB, которые уже есть в GitHub `main`) |
| Gradle wrapper (`gradlew`, `gradle/wrapper/*`) | **Да** (`gradlew` + `jar` + `properties`) | **Да** (`qa_android_lab/gradlew` + `jar` + `properties`) |
| Секрет/ключ подписи (`debug.keystore`) | **Нужен отдельно** (исключён из Git; локально или через GitHub Secret / генерацию debug-ключа в CI) | **Нужен отдельно** (тот же `debug.keystore` в корне) |
| Фактическая сборка APK на этом этапе | **НЕ запускалась** (запрещено ограничениями этапа) | **НЕ запускалась** (запрещено ограничениями этапа) |

**Итог по чистому клону:** после удаления `206` файлов **только из отслеживания Git** и добавления `.gitignore`, `qa_android_lab/app/build.gradle.kts` и `tools/qa_staging/stage_qa_assets.py`, чистый клон `main` содержит **100% файлов, необходимых для сборки обеих ARM64 APK** (кроме `debug.keystore`, который намеренно хранится вне Git).

---

## 6. Безопасный порядок команд (БЕЗ удаления локальных файлов, БЕЗ переписывания истории, БЕЗ force push)

Выполнять **на машине/в среде, где есть доступ к GitHub**, поверх **свежего клона `main`** (чтобы гарантированно сохранить 4 крупных Drive GLB!):

```bash
# 1. Склонировать текущую ветку main (все 4 крупных Drive GLB сохранятся!)
git clone https://github.com/tinycanadian81-creator/Last.git last-tank-clean
cd last-tank-clean

# 2. Создать резервную локальную ветку (опционально, для страховки)
git branch backup-before-cleanup

# 3. Скопировать ТОЛЬКО проверенные локальные обновления и новые staging-файлы:
#    - .gitignore
#    - qa_android_lab/app/build.gradle.kts
#    - tools/qa_staging/stage_qa_assets.py
#    - (по желанию) ASSET_DUPLICATE_AUDIT.md, ASSET_STAGING_PLAN.md,
#      ASSET_STAGING_IMPLEMENTATION_REPORT.md, ASSET_STAGING_VALIDATION.json,
#      GITHUB_CLEANUP_PLAN.md
#    НЕ копировать весь каталог поверх клона (чтобы не потерять 4 крупных Drive GLB)!

# 4. Сохранить список 206 файлов в /tmp/untrack_206.txt (см. раздел 7) и снять ИХ
#    ТОЛЬКО С ОТСЛЕЖИВАНИЯ GIT (--cached НЕ удаляет файлы с диска!):
git rm --cached --pathspec-from-file=/tmp/untrack_206.txt

# 5. Проверить, что staging-скрипт восстанавливает все 98 GLB из оставшихся файлов Git:
python3 tools/qa_staging/stage_qa_assets.py --check

# 6. Проверить статус (должно быть: 206 deleted in index, 2 modified, N new files;
#    4 крупных Drive GLB НЕ должны быть в списке deleted!):
git status --short | head -n 40
git status --short | grep -E "large_modular_pack|little_shop\.glb|traffic_light\.glb|zombie\.glb" || true

# 7. Добавить обновлённые/новые файлы, закоммитить и выполнить ОБЫЧНЫЙ push (БЕЗ --force):
git add .gitignore qa_android_lab/app/build.gradle.kts tools/qa_staging/stage_qa_assets.py
# (при желании добавить отчёты .md / .json)
git commit -m "chore: untrack 206 redundant/build artifacts and enable Variant 1A QA staging"
git push origin main
```

---

## 7. Полный список `206` путей для `/tmp/untrack_206.txt`

```text
Assets_LOD/btr80a/btr80a_LOD0.glb
Assets_LOD/country_house/country_house_LOD0.glb
Assets_LOD/gaz_tigr_free/gaz_tigr_free_LOD0.glb
Assets_LOD/ghoul_animation/ghoul_animation_LOD0.glb
Assets_LOD/house/house_LOD0.glb
Assets_LOD/little_shop/little_shop_LOD0.glb
Assets_LOD/military_base_2/military_base_2_LOD0.glb
Assets_LOD/polyart_zombies_pack/polyart_zombies_pack_LOD0.glb
Assets_LOD/russian_city_fence/russian_city_fence_LOD0.glb
Assets_LOD/russian_roads_pack/russian_roads_pack_LOD0.glb
Assets_LOD/russian_village_house/russian_village_house_LOD0.glb
Assets_LOD/sedan1/sedan1_LOD0.glb
Assets_LOD/sedan2/sedan2_LOD0.glb
Assets_LOD/shopping_mall/shopping_mall_LOD0.glb
Assets_LOD/the_gray_house/the_gray_house_LOD0.glb
Assets_LOD/traffic_light/traffic_light_LOD0.glb
Assets_LOD/vehicle_63bf527a/vehicle_63bf527a_LOD0.glb
Assets_LOD/zombie/zombie_LOD0.glb
Assets_Optimized_UVFixed/lods/traffic_light/traffic_light_LOD0.glb
Assets_Optimized_UVFixed/lods/zombie/zombie_LOD0.glb
Assets_Original/drive/realistic-fire-flames-checkered-transparent-background-burn-hot-heat-flame-wildfire-energy-vector-il.zip
Assets_Original/drive/shopping_mall (1).glb
Assets_Original/local_models/ghoul_animation.glb
Assets_Original/local_models/little_shop.glb
Assets_Original/local_models/russian_city_fence.glb
Assets_Original/local_models/sedan1.glb
Assets_Original/local_models/sedan2.glb
Assets_Original/local_models/shopping_mall.glb
Assets_Original/local_textures/curb_real.jpg
Assets_Original/local_textures/fire_sheet_3x3.png
Assets_Original/local_textures/grass_real.jpg
Assets_Original/local_textures/road_2x2.jpg
Assets_Original/local_textures/road_2x2_normal.jpg
Assets_Original/local_textures/road_main.jpg
Assets_Original/local_textures/road_main_normal.jpg
Assets_Original/local_textures/road_yard.jpg
apk/LastTank-v1.4-arm64.apk.001
apk/LastTank-v1.4-arm64.apk.002
apk/LastTank-v1.4-arm64.apk.003
apk/last-tank-debug.apk
apk/qa_lab_v1.1/LastTank-QA-Lab-v1.1-arm64.apk.001
apk/qa_lab_v1.1/LastTank-QA-Lab-v1.1-arm64.apk.002
apk/qa_lab_v1.1/LastTank-QA-Lab-v1.1-arm64.apk.003
apk/qa_lab_v1.1/LastTank-QA-Lab-v1.1-arm64.apk.004
apk/qa_lab_v1.1/LastTank-QA-Lab-v1.1-arm64.apk.005
apk/qa_lab_v1.1/LastTank-QA-Lab-v1.1-arm64.apk.006
apk/qa_lab_v1.1/LastTank-QA-Lab-v1.1-arm64.apk.007
apk/qa_lab_v1.1/LastTank-QA-Lab-v1.1-arm64.apk.008
apk/qa_lab_v1.1/LastTank-QA-Lab-v1.1-arm64.apk.009
apk/qa_lab_v1.1/LastTank-QA-Lab-v1.1-arm64.apk.010
apk/qa_lab_v1.1/LastTank-QA-Lab-v1.1-arm64.apk.011
apk/qa_lab_v1.1/LastTank-QA-Lab-v1.1-arm64.apk.012
apk/qa_lab_v1.1/LastTank-QA-Lab-v1.1-arm64.apk.013
apk/qa_lab_v1.1/LastTank-QA-Lab-v1.1-arm64.apk.014
apk/qa_lab_v1.1/LastTank-QA-Lab-v1.1-arm64.apk.015
apk/qa_lab_v1.1/LastTank-QA-Lab-v1.1-arm64.apk.016
apk/qa_lab_v1.1/LastTank-QA-Lab-v1.1-arm64.apk.017
apk/qa_lab_v1.1/LastTank-QA-Lab-v1.1-arm64.apk.018
apk/qa_lab_v1.1/LastTank-QA-Lab-v1.1-arm64.apk.019
apk/qa_lab_v1.1/LastTank-QA-Lab-v1.1-arm64.apk.020
apk/qa_lab_v1.1/LastTank-QA-Lab-v1.1-arm64.apk.021
apk/qa_lab_v1.1/LastTank-QA-Lab-v1.1-arm64.apk.022
apk/qa_lab_v1.1/LastTank-QA-Lab-v1.1-arm64.apk.023
apk/qa_lab_v1.1/LastTank-QA-Lab-v1.1-arm64.apk.024
apk/qa_lab_v1.1/LastTank-QA-Lab-v1.1-arm64.apk.025
apk/qa_lab_v1.1/LastTank-QA-Lab-v1.1-arm64.apk.026
apk/qa_lab_v1.1/LastTank-QA-Lab-v1.1-arm64.apk.027
apk/qa_lab_v1.1/LastTank-QA-Lab-v1.1-arm64.apk.028
apk/qa_lab_v1.1/LastTank-QA-Lab-v1.1-arm64.apk.029
apk/qa_lab_v1.1/LastTank-QA-Lab-v1.1-arm64.apk.030
apk/qa_lab_v1.1/LastTank-QA-Lab-v1.1-arm64.apk.031
app/src/main/assets/.godot/.gdignore
app/src/main/assets/.godot/editor/DejaVuSans-Bold.ttf-ca97b5ff67f808c6a578b98a2cb8e0fc.fontdata-folding-a32461c76e1e066977bfc0598d29b467.cfg
app/src/main/assets/.godot/editor/DejaVuSans.ttf-178e8f184caa85854adec7368964cca3.fontdata-folding-ef5636472fd69d55dd3114646eccc24b.cfg
app/src/main/assets/.godot/editor/Main.tscn-folding-4a24720ee5e787dbe30abc634fa3679d.cfg
app/src/main/assets/.godot/editor/btr80a.glb-3ba941195a49ee46c9c6aa15c4f84264.scn-folding-3ddca8f72f5ba99c2227a605f76fdbff.cfg
app/src/main/assets/.godot/editor/filesystem_cache10
app/src/main/assets/.godot/editor/inter.ttf-43c41d5a044cd95bcceb752713eb33b7.fontdata-folding-96a03254911421d8f7686484e31432d2.cfg
app/src/main/assets/.godot/editor/jetbrains_mono.ttf-c6fb2064e6549327e2ae26409cd8dde2.fontdata-folding-05cc8b1784672467adbf5b69afb78557.cfg
app/src/main/assets/.godot/editor/project_metadata.cfg
app/src/main/assets/.godot/global_script_class_cache.cfg
app/src/main/assets/.godot/imported/DejaVuSans-Bold.ttf-ca97b5ff67f808c6a578b98a2cb8e0fc.fontdata
app/src/main/assets/.godot/imported/DejaVuSans-Bold.ttf-ca97b5ff67f808c6a578b98a2cb8e0fc.md5
app/src/main/assets/.godot/imported/DejaVuSans.ttf-178e8f184caa85854adec7368964cca3.fontdata
app/src/main/assets/.godot/imported/DejaVuSans.ttf-178e8f184caa85854adec7368964cca3.md5
app/src/main/assets/.godot/imported/btr80a.glb-3ba941195a49ee46c9c6aa15c4f84264.md5
app/src/main/assets/.godot/imported/btr80a.glb-3ba941195a49ee46c9c6aa15c4f84264.scn
app/src/main/assets/.godot/imported/inter.ttf-43c41d5a044cd95bcceb752713eb33b7.fontdata
app/src/main/assets/.godot/imported/inter.ttf-43c41d5a044cd95bcceb752713eb33b7.md5
app/src/main/assets/.godot/imported/jetbrains_mono.ttf-c6fb2064e6549327e2ae26409cd8dde2.fontdata
app/src/main/assets/.godot/imported/jetbrains_mono.ttf-c6fb2064e6549327e2ae26409cd8dde2.md5
app/src/main/assets/.godot/uid_cache.bin
backups/pre_recovery_20261220.tar.gz
qa_android_lab/app/src/main/assets/.godot/.gdignore
qa_android_lab/app/src/main/assets/.godot/editor/DejaVuSans-Bold.ttf-ca97b5ff67f808c6a578b98a2cb8e0fc.fontdata-folding-a32461c76e1e066977bfc0598d29b467.cfg
qa_android_lab/app/src/main/assets/.godot/editor/DejaVuSans.ttf-178e8f184caa85854adec7368964cca3.fontdata-folding-ef5636472fd69d55dd3114646eccc24b.cfg
qa_android_lab/app/src/main/assets/.godot/editor/VISUAL_QA_LAB.tscn-folding-e140515440a3c00bfb7a9d58c753eece.cfg
qa_android_lab/app/src/main/assets/.godot/editor/filesystem_cache10
qa_android_lab/app/src/main/assets/.godot/editor/inter.ttf-43c41d5a044cd95bcceb752713eb33b7.fontdata-folding-96a03254911421d8f7686484e31432d2.cfg
qa_android_lab/app/src/main/assets/.godot/editor/project_metadata.cfg
qa_android_lab/app/src/main/assets/.godot/global_script_class_cache.cfg
qa_android_lab/app/src/main/assets/.godot/imported/DejaVuSans-Bold.ttf-ca97b5ff67f808c6a578b98a2cb8e0fc.fontdata
qa_android_lab/app/src/main/assets/.godot/imported/DejaVuSans-Bold.ttf-ca97b5ff67f808c6a578b98a2cb8e0fc.md5
qa_android_lab/app/src/main/assets/.godot/imported/DejaVuSans.ttf-178e8f184caa85854adec7368964cca3.fontdata
qa_android_lab/app/src/main/assets/.godot/imported/DejaVuSans.ttf-178e8f184caa85854adec7368964cca3.md5
qa_android_lab/app/src/main/assets/.godot/imported/inter.ttf-43c41d5a044cd95bcceb752713eb33b7.fontdata
qa_android_lab/app/src/main/assets/.godot/imported/inter.ttf-43c41d5a044cd95bcceb752713eb33b7.md5
qa_android_lab/app/src/main/assets/.godot/uid_cache.bin
qa_android_lab/app/src/main/assets/qa_assets/lod/btr80a_lod1.glb
qa_android_lab/app/src/main/assets/qa_assets/lod/btr80a_lod2.glb
qa_android_lab/app/src/main/assets/qa_assets/lod/btr80a_lod3.glb
qa_android_lab/app/src/main/assets/qa_assets/lod/country_house_lod1.glb
qa_android_lab/app/src/main/assets/qa_assets/lod/country_house_lod2.glb
qa_android_lab/app/src/main/assets/qa_assets/lod/country_house_lod3.glb
qa_android_lab/app/src/main/assets/qa_assets/lod/gaz_tigr_free_lod1.glb
qa_android_lab/app/src/main/assets/qa_assets/lod/gaz_tigr_free_lod2.glb
qa_android_lab/app/src/main/assets/qa_assets/lod/gaz_tigr_free_lod3.glb
qa_android_lab/app/src/main/assets/qa_assets/lod/ghoul_animation_lod1.glb
qa_android_lab/app/src/main/assets/qa_assets/lod/ghoul_animation_lod2.glb
qa_android_lab/app/src/main/assets/qa_assets/lod/ghoul_animation_lod3.glb
qa_android_lab/app/src/main/assets/qa_assets/lod/house_lod1.glb
qa_android_lab/app/src/main/assets/qa_assets/lod/house_lod2.glb
qa_android_lab/app/src/main/assets/qa_assets/lod/house_lod3.glb
qa_android_lab/app/src/main/assets/qa_assets/lod/little_shop_lod1.glb
qa_android_lab/app/src/main/assets/qa_assets/lod/little_shop_lod2.glb
qa_android_lab/app/src/main/assets/qa_assets/lod/little_shop_lod3.glb
qa_android_lab/app/src/main/assets/qa_assets/lod/military_base_2_lod1.glb
qa_android_lab/app/src/main/assets/qa_assets/lod/military_base_2_lod2.glb
qa_android_lab/app/src/main/assets/qa_assets/lod/military_base_2_lod3.glb
qa_android_lab/app/src/main/assets/qa_assets/lod/polyart_zombies_pack_lod1.glb
qa_android_lab/app/src/main/assets/qa_assets/lod/polyart_zombies_pack_lod2.glb
qa_android_lab/app/src/main/assets/qa_assets/lod/polyart_zombies_pack_lod3.glb
qa_android_lab/app/src/main/assets/qa_assets/lod/russian_city_fence_lod1.glb
qa_android_lab/app/src/main/assets/qa_assets/lod/russian_city_fence_lod2.glb
qa_android_lab/app/src/main/assets/qa_assets/lod/russian_city_fence_lod3.glb
qa_android_lab/app/src/main/assets/qa_assets/lod/russian_roads_pack_lod1.glb
qa_android_lab/app/src/main/assets/qa_assets/lod/russian_roads_pack_lod2.glb
qa_android_lab/app/src/main/assets/qa_assets/lod/russian_roads_pack_lod3.glb
qa_android_lab/app/src/main/assets/qa_assets/lod/russian_village_house_lod1.glb
qa_android_lab/app/src/main/assets/qa_assets/lod/russian_village_house_lod2.glb
qa_android_lab/app/src/main/assets/qa_assets/lod/russian_village_house_lod3.glb
qa_android_lab/app/src/main/assets/qa_assets/lod/sedan1_lod1.glb
qa_android_lab/app/src/main/assets/qa_assets/lod/sedan1_lod2.glb
qa_android_lab/app/src/main/assets/qa_assets/lod/sedan1_lod3.glb
qa_android_lab/app/src/main/assets/qa_assets/lod/sedan2_lod1.glb
qa_android_lab/app/src/main/assets/qa_assets/lod/sedan2_lod2.glb
qa_android_lab/app/src/main/assets/qa_assets/lod/sedan2_lod3.glb
qa_android_lab/app/src/main/assets/qa_assets/lod/shopping_mall_lod1.glb
qa_android_lab/app/src/main/assets/qa_assets/lod/shopping_mall_lod2.glb
qa_android_lab/app/src/main/assets/qa_assets/lod/shopping_mall_lod3.glb
qa_android_lab/app/src/main/assets/qa_assets/lod/the_gray_house_lod1.glb
qa_android_lab/app/src/main/assets/qa_assets/lod/the_gray_house_lod2.glb
qa_android_lab/app/src/main/assets/qa_assets/lod/the_gray_house_lod3.glb
qa_android_lab/app/src/main/assets/qa_assets/lod/traffic_light_lod1.glb
qa_android_lab/app/src/main/assets/qa_assets/lod/traffic_light_lod2.glb
qa_android_lab/app/src/main/assets/qa_assets/lod/traffic_light_lod3.glb
qa_android_lab/app/src/main/assets/qa_assets/lod/vehicle_63bf527a_lod1.glb
qa_android_lab/app/src/main/assets/qa_assets/lod/vehicle_63bf527a_lod2.glb
qa_android_lab/app/src/main/assets/qa_assets/lod/vehicle_63bf527a_lod3.glb
qa_android_lab/app/src/main/assets/qa_assets/lod/zombie_lod1.glb
qa_android_lab/app/src/main/assets/qa_assets/lod/zombie_lod2.glb
qa_android_lab/app/src/main/assets/qa_assets/lod/zombie_lod3.glb
qa_android_lab/app/src/main/assets/qa_assets/opt/btr80a.glb
qa_android_lab/app/src/main/assets/qa_assets/opt/country_house.glb
qa_android_lab/app/src/main/assets/qa_assets/opt/gaz_tigr_free.glb
qa_android_lab/app/src/main/assets/qa_assets/opt/ghoul_animation.glb
qa_android_lab/app/src/main/assets/qa_assets/opt/house.glb
qa_android_lab/app/src/main/assets/qa_assets/opt/little_shop.glb
qa_android_lab/app/src/main/assets/qa_assets/opt/military_base_2.glb
qa_android_lab/app/src/main/assets/qa_assets/opt/polyart_zombies_pack.glb
qa_android_lab/app/src/main/assets/qa_assets/opt/russian_city_fence.glb
qa_android_lab/app/src/main/assets/qa_assets/opt/russian_roads_pack.glb
qa_android_lab/app/src/main/assets/qa_assets/opt/russian_village_house.glb
qa_android_lab/app/src/main/assets/qa_assets/opt/sedan1.glb
qa_android_lab/app/src/main/assets/qa_assets/opt/sedan2.glb
qa_android_lab/app/src/main/assets/qa_assets/opt/shopping_mall.glb
qa_android_lab/app/src/main/assets/qa_assets/opt/the_gray_house.glb
qa_android_lab/app/src/main/assets/qa_assets/opt/traffic_light.glb
qa_android_lab/app/src/main/assets/qa_assets/opt/vehicle_63bf527a.glb
qa_android_lab/app/src/main/assets/qa_assets/opt/zombie.glb
qa_android_lab/app/src/main/assets/qa_assets/orig/btr80a.glb
qa_android_lab/app/src/main/assets/qa_assets/orig/country_house.glb
qa_android_lab/app/src/main/assets/qa_assets/orig/gaz_tigr_free.glb
qa_android_lab/app/src/main/assets/qa_assets/orig/ghoul_animation.glb
qa_android_lab/app/src/main/assets/qa_assets/orig/house.glb
qa_android_lab/app/src/main/assets/qa_assets/orig/little_shop.glb
qa_android_lab/app/src/main/assets/qa_assets/orig/military_base_2.glb
qa_android_lab/app/src/main/assets/qa_assets/orig/polyart_zombies_pack.glb
qa_android_lab/app/src/main/assets/qa_assets/orig/russian_city_fence.glb
qa_android_lab/app/src/main/assets/qa_assets/orig/russian_roads_pack.glb
qa_android_lab/app/src/main/assets/qa_assets/orig/russian_village_house.glb
qa_android_lab/app/src/main/assets/qa_assets/orig/sedan1.glb
qa_android_lab/app/src/main/assets/qa_assets/orig/sedan2.glb
qa_android_lab/app/src/main/assets/qa_assets/orig/shopping_mall.glb
qa_android_lab/app/src/main/assets/qa_assets/orig/the_gray_house.glb
qa_android_lab/app/src/main/assets/qa_assets/orig/traffic_light.glb
qa_android_lab/app/src/main/assets/qa_assets/orig/vehicle_63bf527a.glb
qa_android_lab/app/src/main/assets/qa_assets/orig/zombie.glb
qa_android_lab/app/src/main/assets/qa_assets/uvfixed/traffic_light.glb
qa_android_lab/app/src/main/assets/qa_assets/uvfixed/traffic_light_lod1.glb
qa_android_lab/app/src/main/assets/qa_assets/uvfixed/traffic_light_lod2.glb
qa_android_lab/app/src/main/assets/qa_assets/uvfixed/traffic_light_lod3.glb
qa_android_lab/app/src/main/assets/qa_assets/uvfixed/zombie.glb
qa_android_lab/app/src/main/assets/qa_assets/uvfixed/zombie_lod1.glb
qa_android_lab/app/src/main/assets/qa_assets/uvfixed/zombie_lod2.glb
qa_android_lab/app/src/main/assets/qa_assets/uvfixed/zombie_lod3.glb
```

---

## 8. Действия, требующие вашего подтверждения

Ни одно из этих действий **не выполнялось**:

1. **Подтвердите выполнение безопасного коммита очистки `main`** (`git rm --cached` для всех **`206`** перечисленных файлов + добавление `.gitignore`, `qa_android_lab/app/build.gradle.kts` и `tools/qa_staging/stage_qa_assets.py`, обычный `git push origin main` без `--force`).
2. **Укажите, включать ли отчёты аудита/планирования** (`ASSET_DUPLICATE_AUDIT.md`, `ASSET_STAGING_PLAN.md`, `ASSET_STAGING_IMPLEMENTATION_REPORT.md`, `ASSET_STAGING_VALIDATION.json`, `GITHUB_CLEANUP_PLAN.md`) в тот же коммит.
3. **Примите решение по `12` скриншотам в `public/assets/aistudio/`** (личных данных и GPS нет, но есть 3 сторонних скриншота `mantakustudio` из Instagram, 1 ошибка Chrome, 3 скриншота RAR и 5 скриншотов Last Tank): оставить как есть или добавить в список снятия с отслеживания Git?
4. **Подтвердите способ очистки старой истории:** устраивает ли обычный безопасный коммит (рекомендуется — история `e7e158e` / `8851c4a` сохраняется, а GitHub Actions использует `--depth=1`), либо позже отдельно понадобится пересоздание истории.
5. **Восстановление 4 крупных Drive GLB в AI Studio:** обратите внимание, что 4 канонических файла (`large_modular_pack_of_russian_roads.glb`, `little_shop.glb`, `traffic_light.glb`, `zombie.glb`) сейчас отсутствуют локально в этом контейнере после перезапуска, но **целы на GitHub `main`** — при очистке работаем строго через `git clone` с GitHub.

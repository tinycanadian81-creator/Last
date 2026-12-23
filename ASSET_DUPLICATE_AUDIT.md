# ASSET DUPLICATE AUDIT — SHA-256 (LAST TANK)

**Режим проверки:** только чтение (файлы не удалялись, не перемещались, не изменялись, APK не собирался).  
**Уточнение пути:** запрошенный путь `qa_android_lab/qa_assets/` не существует; фактический каталог в проекте — **`qa_android_lab/app/src/main/assets/qa_assets/`**.  
**Исключённые служебные кэши при сканировании:** `.godot/`, `*.import`, `.gdignore`.

---

## 1. Сводка сканирования

- **Всего проверено файлов:** **`368`**
- **Общий размер:** **`905,380,143 B` (`863.44 MiB`)**
- **Групп точных дубликатов (одинаковый SHA-256):** **`107`**
- **Лишних копий (сверх 1 эталонного файла в каждой группе):** **`139`**
- **Суммарный размер лишних точных копий:** **`487,747,681 B` (`465.15 MiB`, `53.9%` от общего объёма!)**
- **Похожие по имени файлы с РАЗНЫМ содержимым (не дубликаты!):** **`31`** имён

### Разбивка по каталогам

| Каталог | Файлов | Размер (MiB) | Роль |
|---|---:|---:|---|
| `Assets_LOD/` | 72 | 171.28 | 72 LOD-файла (`LOD0–LOD3` × 18 моделей) |
| `Assets_Optimized/` | 18 | 44.78 | 18 оптимизированных GLB (PHASE 2–8) |
| `Assets_Optimized_UVFixed/` | 10 | 21.96 | 10 исправленных копий (`traffic_light`, `zombie` + LOD0–3) |
| `Assets_Original/` | 34 | 212.32 | Архив оригинальных моделей/текстур (Drive + локальные) |
| `Assets_Textures/` | 9 | 1.87 | 9 POT-текстур для Android |
| `app/src/main/assets/` | 126 | 20.90 | Активные ресурсы **основной игры** (скрипты, сцены, модели, текстуры, шрифты) |
| `qa_android_lab/app/src/main/assets/qa_assets/` | 99 | 390.33 | ASCII-копии GLB + `qa_manifest.json` для **QA Lab APK** |

---

## 2. Группы точных дубликатов (SHA-256)

Ниже перечислены **все 107 групп**, отсортированные по объёму дублирующихся байт.

| # | SHA-256 (полный) | Размер файла | Копий | Перерасход (MiB) | Пути |
|---:|---|---:|---:|---:|---|
| 1 | `542c2d981a4975c745bf873107cad0a4dfc3f3796df4b3681b18a2ee46305f00` | 32,009,804 B | ×2 | 30.53 | `Assets_Original/drive/little_shop.glb`<br>`qa_android_lab/app/src/main/assets/qa_assets/orig/little_shop.glb` |
| 2 | `473744d831b97ef80c7fdf607ec4536757942fddead78418b28572efdfb43b2e` | 14,488,020 B | ×3 | 27.63 | `Assets_Original/local_models/btr80a.glb`<br>`app/src/main/assets/models/vehicles/btr80a/btr80a.glb`<br>`qa_android_lab/app/src/main/assets/qa_assets/orig/btr80a.glb` |
| 3 | `698f7caba007e30c7ac458d5d097a308f46e32e53236834d09132137097025fc` | 27,470,764 B | ×2 | 26.20 | `Assets_Original/drive/large_modular_pack_of_russian_roads.glb`<br>`qa_android_lab/app/src/main/assets/qa_assets/orig/russian_roads_pack.glb` |
| 4 | `32c0812f095e22c686a87a707ed8cdf423b31265655313dbd48108795e1d5c68` | 26,038,796 B | ×2 | 24.83 | `Assets_Original/drive/traffic_light.glb`<br>`qa_android_lab/app/src/main/assets/qa_assets/orig/traffic_light.glb` |
| 5 | `a4790ac8d30b93c8761b38d0659e656daf9bb6230bcceeb91fa275af7edda7d7` | 24,790,904 B | ×2 | 23.64 | `Assets_Original/drive/zombie.glb`<br>`qa_android_lab/app/src/main/assets/qa_assets/orig/zombie.glb` |
| 6 | `4b8e571acaf01da5838e69a6e4d2232a370481029c75af33113ae29b04c46b50` | 5,967,936 B | ×4 | 17.07 | `Assets_LOD/polyart_zombies_pack/polyart_zombies_pack_LOD2.glb`<br>`Assets_LOD/polyart_zombies_pack/polyart_zombies_pack_LOD3.glb`<br>`qa_android_lab/app/src/main/assets/qa_assets/lod/polyart_zombies_pack_lod2.glb`<br>`qa_android_lab/app/src/main/assets/qa_assets/lod/polyart_zombies_pack_lod3.glb` |
| 7 | `21aef70ee04bb57dc66889e8789a490cbd39b158983c8b7e8224f856de4cde23` | 16,341,388 B | ×2 | 15.58 | `Assets_Original/drive/the_house_in_which..._the_gray_house.glb`<br>`qa_android_lab/app/src/main/assets/qa_assets/orig/the_gray_house.glb` |
| 8 | `1261d9349ea3d08b7959deb435cc720a124442df44e53125c1f13a50a9ace7f9` | 15,514,432 B | ×2 | 14.80 | `Assets_Original/drive/military_base_2_-_truck_masters_india_simulator.glb`<br>`qa_android_lab/app/src/main/assets/qa_assets/orig/military_base_2.glb` |
| 9 | `33ee6578ac53abd1f94f9224384d8a39bab47f0bed2adf9e1da9e54a22d728d0` | 15,059,576 B | ×2 | 14.36 | `Assets_Original/drive/Дома поселок__house.glb`<br>`qa_android_lab/app/src/main/assets/qa_assets/orig/house.glb` |
| 10 | `d5b79e5ed6d2cef3d0fe6951eeb38c6eb88a4a294305bb7ff8db2e0cda1dbcc7` | 7,346,356 B | ×3 | 14.01 | `Assets_Optimized/little_shop.glb`<br>`Assets_LOD/little_shop/little_shop_LOD0.glb`<br>`qa_android_lab/app/src/main/assets/qa_assets/opt/little_shop.glb` |
| 11 | `17f52d1180ad269543874b6835614f1eae82f0f4dc654fe4408ef7769881f1db` | 5,969,800 B | ×3 | 11.39 | `Assets_Optimized/polyart_zombies_pack.glb`<br>`Assets_LOD/polyart_zombies_pack/polyart_zombies_pack_LOD0.glb`<br>`qa_android_lab/app/src/main/assets/qa_assets/opt/polyart_zombies_pack.glb` |
| 12 | `b3c817a60fd5a65c8f6dea97c198a99a854481663268e97e8b315695228367fc` | 4,837,476 B | ×3 | 9.23 | `Assets_Optimized/russian_roads_pack.glb`<br>`Assets_LOD/russian_roads_pack/russian_roads_pack_LOD0.glb`<br>`qa_android_lab/app/src/main/assets/qa_assets/opt/russian_roads_pack.glb` |
| 13 | `eec835b714736e5bee4a98c2b07beb665f3373e419fbcb2b82a0e055e14a3b21` | 7,208,596 B | ×2 | 6.87 | `Assets_LOD/little_shop/little_shop_LOD1.glb`<br>`qa_android_lab/app/src/main/assets/qa_assets/lod/little_shop_lod1.glb` |
| 14 | `17b40fbdc717423184872f6bbfe3bdc92ca2390f6d32947e7ee433a67e278e73` | 7,194,056 B | ×2 | 6.86 | `Assets_Original/drive/polyart_zombies_with_animations_free_pack.glb`<br>`qa_android_lab/app/src/main/assets/qa_assets/orig/polyart_zombies_pack.glb` |
| 15 | `0137d71aa0aa356f2422d4c023ce46acad95d968e9e79cd0c4b19c722f2cfcf7` | 3,552,716 B | ×3 | 6.78 | `Assets_Optimized/country_house.glb`<br>`Assets_LOD/country_house/country_house_LOD0.glb`<br>`qa_android_lab/app/src/main/assets/qa_assets/opt/country_house.glb` |
| 16 | `94152123ce209482b6a2384d086fd5e10f99b3b3415238e37e9bed53bdea5870` | 7,077,448 B | ×2 | 6.75 | `Assets_LOD/little_shop/little_shop_LOD2.glb`<br>`qa_android_lab/app/src/main/assets/qa_assets/lod/little_shop_lod2.glb` |
| 17 | `d4654df7777e069bc9a5f2d1d91d52ed6ca2d1ef05f49070eed55394d95bb7d4` | 6,981,940 B | ×2 | 6.66 | `Assets_LOD/little_shop/little_shop_LOD3.glb`<br>`qa_android_lab/app/src/main/assets/qa_assets/lod/little_shop_lod3.glb` |
| 18 | `4df46b497307f776174112f94b38293aabd79a1fc6bbc68165d8b1f271715c31` | 6,851,508 B | ×2 | 6.53 | `Assets_Original/drive/Дома поселок__country_house.glb`<br>`qa_android_lab/app/src/main/assets/qa_assets/orig/country_house.glb` |
| 19 | `eb51c7a66018f039ebc9bdb364f61ada8f93e9d83c258b2aa948ec8138d4021a` | 3,351,932 B | ×3 | 6.39 | `Assets_Optimized/house.glb`<br>`Assets_LOD/house/house_LOD0.glb`<br>`qa_android_lab/app/src/main/assets/qa_assets/opt/house.glb` |
| 20 | `0d2afb28a11ef2b28a67212cc36e4ff385f96bc1927ab2cece5fb66b7804586a` | 6,566,500 B | ×2 | 6.26 | `Assets_Original/drive/Техника__gaz_tigr_free.glb`<br>`qa_android_lab/app/src/main/assets/qa_assets/orig/gaz_tigr_free.glb` |
| 21 | `ee73dfd54a14565cd86cbd3c06b8cc86ed0c2ae4efc27f20d064fd9304d19840` | 3,095,644 B | ×3 | 5.90 | `Assets_Optimized/military_base_2.glb`<br>`Assets_LOD/military_base_2/military_base_2_LOD0.glb`<br>`qa_android_lab/app/src/main/assets/qa_assets/opt/military_base_2.glb` |
| 22 | `9acd52294a399746093b971b07f862ab5aaa03c9edd8c3b89105a0fda79da2a0` | 3,043,940 B | ×3 | 5.81 | `Assets_Optimized/the_gray_house.glb`<br>`Assets_LOD/the_gray_house/the_gray_house_LOD0.glb`<br>`qa_android_lab/app/src/main/assets/qa_assets/opt/the_gray_house.glb` |
| 23 | `04f3f615609eaa1d50dbfc5ee0fa8b05e538788528396ecf8dc59d2a57400157` | 5,968,272 B | ×2 | 5.69 | `Assets_LOD/polyart_zombies_pack/polyart_zombies_pack_LOD1.glb`<br>`qa_android_lab/app/src/main/assets/qa_assets/lod/polyart_zombies_pack_lod1.glb` |
| 24 | `83542efd246709b06d234f79c6754ef262ccfc7ac497d2ab99f1f6e16f7a0e2d` | 2,601,140 B | ×3 | 4.96 | `Assets_Optimized/vehicle_63bf527a.glb`<br>`Assets_LOD/vehicle_63bf527a/vehicle_63bf527a_LOD0.glb`<br>`qa_android_lab/app/src/main/assets/qa_assets/opt/vehicle_63bf527a.glb` |
| 25 | `abbbd663c2845d0b81cc6b08ad5c986c0e5e7ce352e8e665413312649356a041` | 2,573,624 B | ×3 | 4.91 | `Assets_Optimized/zombie.glb`<br>`Assets_LOD/zombie/zombie_LOD0.glb`<br>`qa_android_lab/app/src/main/assets/qa_assets/opt/zombie.glb` |
| 26 | `a12089a1f95148db96f4d3b70c4454aa9458e322f62b18949dbc575f20fa2336` | 2,573,600 B | ×3 | 4.91 | `Assets_Optimized_UVFixed/zombie.glb`<br>`Assets_Optimized_UVFixed/lods/zombie/zombie_LOD0.glb`<br>`qa_android_lab/app/src/main/assets/qa_assets/uvfixed/zombie.glb` |
| 27 | `fb562875212476944ac046b67a0b2f28fe5db2cf70b8bf68f7f82896dea7fbbf` | 5,055,480 B | ×2 | 4.82 | `Assets_Original/drive/abandoned_generic_sedan_2_-_game_ready.glb`<br>`qa_android_lab/app/src/main/assets/qa_assets/orig/sedan2.glb` |
| 28 | `b7d7eab545ef4c7ae309c03cb20c6e0e2b76b3893956305531549858dcf056f2` | 2,515,156 B | ×3 | 4.80 | `Assets_Optimized/btr80a.glb`<br>`Assets_LOD/btr80a/btr80a_LOD0.glb`<br>`qa_android_lab/app/src/main/assets/qa_assets/opt/btr80a.glb` |
| 29 | `6166ab95ce1209613f24c19687a87fe93456c9cca963dc5e36f2e631dbcfd2d4` | 4,945,324 B | ×2 | 4.72 | `Assets_Original/drive/shopping_mall.glb`<br>`qa_android_lab/app/src/main/assets/qa_assets/orig/shopping_mall.glb` |
| 30 | `893c6c3e1cfc8d63deb739a5c3ff5345139360affa57f858ae96719dce624ce2` | 4,780,524 B | ×2 | 4.56 | `Assets_LOD/russian_roads_pack/russian_roads_pack_LOD1.glb`<br>`qa_android_lab/app/src/main/assets/qa_assets/lod/russian_roads_pack_lod1.glb` |
| 31 | `c3defe63341b1570d6b022b192c25834b5fe3129b76a979145e68f15c1b1d1e6` | 4,731,100 B | ×2 | 4.51 | `Assets_LOD/russian_roads_pack/russian_roads_pack_LOD2.glb`<br>`qa_android_lab/app/src/main/assets/qa_assets/lod/russian_roads_pack_lod2.glb` |
| 32 | `b71d48b040445feebafa0ad04fced452a9e2103ef501e96b9867cf5ac8f28564` | 4,698,092 B | ×2 | 4.48 | `Assets_LOD/russian_roads_pack/russian_roads_pack_LOD3.glb`<br>`qa_android_lab/app/src/main/assets/qa_assets/lod/russian_roads_pack_lod3.glb` |
| 33 | `624cc9e1c93fad31681d362d07066d47489ca1144dbffaa6441f254096eb3457` | 2,227,188 B | ×3 | 4.25 | `Assets_Optimized/gaz_tigr_free.glb`<br>`Assets_LOD/gaz_tigr_free/gaz_tigr_free_LOD0.glb`<br>`qa_android_lab/app/src/main/assets/qa_assets/opt/gaz_tigr_free.glb` |
| 34 | `1a0e196d28d4dd9594526f441d28bd18b026cec1f845e852ea640f3234e57bce` | 2,222,044 B | ×3 | 4.24 | `Assets_Optimized/traffic_light.glb`<br>`Assets_LOD/traffic_light/traffic_light_LOD0.glb`<br>`qa_android_lab/app/src/main/assets/qa_assets/opt/traffic_light.glb` |
| 35 | `a705bd1b1db8da21e16c244b9ac98947fe642bacbbbabf2c32d5575a43963d71` | 2,222,016 B | ×3 | 4.24 | `Assets_Optimized_UVFixed/traffic_light.glb`<br>`Assets_Optimized_UVFixed/lods/traffic_light/traffic_light_LOD0.glb`<br>`qa_android_lab/app/src/main/assets/qa_assets/uvfixed/traffic_light.glb` |
| 36 | `619bfc950682f512305f9c7a1f7cdf3c36497420900707c28ee88138081fbd6c` | 4,077,696 B | ×2 | 3.89 | `Assets_Original/drive/Техника__63bf527a2a834d99b0a1f29994be2f9d.glb`<br>`qa_android_lab/app/src/main/assets/qa_assets/orig/vehicle_63bf527a.glb` |
| 37 | `e0382283f20a2be8ffe3060969c624c4ebd48cf78d4aadbe9488769b052efc7e` | 3,933,060 B | ×2 | 3.75 | `Assets_Original/drive/abandoned_generic_sedan_1_-_game_ready.glb`<br>`qa_android_lab/app/src/main/assets/qa_assets/orig/sedan1.glb` |
| 38 | `fb26b6a35a7362a46385cbed683bb9bf7cc63bbd221b6030664be6964e4c90fb` | 3,480,728 B | ×2 | 3.32 | `Assets_LOD/country_house/country_house_LOD1.glb`<br>`qa_android_lab/app/src/main/assets/qa_assets/lod/country_house_lod1.glb` |
| 39 | `e1a605692dc6248d820076f9fbdce75f24b5fe6e012c5208ffb868d3aa504ea8` | 3,463,752 B | ×2 | 3.30 | `Assets_LOD/country_house/country_house_LOD2.glb`<br>`qa_android_lab/app/src/main/assets/qa_assets/lod/country_house_lod2.glb` |
| 40 | `aa94500dabfa5214d72008f43a5f64925f60ca424fc859eefdc8cbcb30a87bc9` | 3,462,776 B | ×2 | 3.30 | `Assets_LOD/country_house/country_house_LOD3.glb`<br>`qa_android_lab/app/src/main/assets/qa_assets/lod/country_house_lod3.glb` |
| 41 | `09e94a0598d6437305e18b9e172e9066207a00ec04c8792148f7c570a83bf58e` | 1,677,360 B | ×3 | 3.20 | `Assets_Optimized/sedan2.glb`<br>`Assets_LOD/sedan2/sedan2_LOD0.glb`<br>`qa_android_lab/app/src/main/assets/qa_assets/opt/sedan2.glb` |
| 42 | `61b1cca11dfcce564d047f3f1d1f3364251f44f6db0d2b15a86bd0036ba23f33` | 3,257,828 B | ×2 | 3.11 | `Assets_LOD/house/house_LOD1.glb`<br>`qa_android_lab/app/src/main/assets/qa_assets/lod/house_lod1.glb` |
| 43 | `c61d24af1fd75436367934a5b70f793d1ab647525558549748fdc58feec5442f` | 3,222,052 B | ×2 | 3.07 | `Assets_LOD/house/house_LOD2.glb`<br>`qa_android_lab/app/src/main/assets/qa_assets/lod/house_lod2.glb` |
| 44 | `9c78378e00b9831f2269d99baa1d0a6c5aa98e43fbdbc5843a38eae150d31f39` | 3,221,452 B | ×2 | 3.07 | `Assets_LOD/house/house_LOD3.glb`<br>`qa_android_lab/app/src/main/assets/qa_assets/lod/house_lod3.glb` |
| 45 | `c6e03b6178f13cabb6dbed46f7f36922729f69a45d3977e50c22c2a718173133` | 3,037,112 B | ×2 | 2.90 | `Assets_LOD/the_gray_house/the_gray_house_LOD1.glb`<br>`qa_android_lab/app/src/main/assets/qa_assets/lod/the_gray_house_lod1.glb` |
| 46 | `38099f1faa536ed34ea161b7973aa5586c2003e8e8bf487dec8b36bdbbdc9c36` | 3,033,712 B | ×2 | 2.89 | `Assets_LOD/the_gray_house/the_gray_house_LOD2.glb`<br>`qa_android_lab/app/src/main/assets/qa_assets/lod/the_gray_house_lod2.glb` |
| 47 | `fc67fcae8657c497055aacabf0223b32129c47f961bb4653f8bf06cd78bea6d3` | 3,031,032 B | ×2 | 2.89 | `Assets_LOD/the_gray_house/the_gray_house_LOD3.glb`<br>`qa_android_lab/app/src/main/assets/qa_assets/lod/the_gray_house_lod3.glb` |
| 48 | `18a9d1e0705c51b4c897b070a6d1d3f91353bb109ffd2e262615f87c3b0f4468` | 2,966,908 B | ×2 | 2.83 | `Assets_LOD/military_base_2/military_base_2_LOD1.glb`<br>`qa_android_lab/app/src/main/assets/qa_assets/lod/military_base_2_lod1.glb` |
| 49 | `7d7210c7dddd47c32afe4614487566fa6e1186a26948fba66e9ff69188dbf919` | 2,917,232 B | ×2 | 2.78 | `Assets_LOD/military_base_2/military_base_2_LOD2.glb`<br>`qa_android_lab/app/src/main/assets/qa_assets/lod/military_base_2_lod2.glb` |
| 50 | `eeb8bd58e65c719cfb3dc858fb14fd1a2141c8d65c24618a5abccd4e4520ec32` | 2,886,296 B | ×2 | 2.75 | `Assets_LOD/military_base_2/military_base_2_LOD3.glb`<br>`qa_android_lab/app/src/main/assets/qa_assets/lod/military_base_2_lod3.glb` |
| 51 | `e709c222c680aa81ff06ac6b31f26e1c634408b6ba917a879d23e5a59de00b43` | 2,563,184 B | ×2 | 2.44 | `Assets_LOD/vehicle_63bf527a/vehicle_63bf527a_LOD1.glb`<br>`qa_android_lab/app/src/main/assets/qa_assets/lod/vehicle_63bf527a_lod1.glb` |
| 52 | `7c03927322231ae07cb77c06e16c059f3ad1a28540f413ad276e3411e4d5bb1f` | 2,555,616 B | ×2 | 2.44 | `Assets_LOD/vehicle_63bf527a/vehicle_63bf527a_LOD2.glb`<br>`qa_android_lab/app/src/main/assets/qa_assets/lod/vehicle_63bf527a_lod2.glb` |
| 53 | `e784cc5bf9361532893b9298a874f6511257518419aeef210798931f5b0946b8` | 2,552,888 B | ×2 | 2.43 | `Assets_LOD/vehicle_63bf527a/vehicle_63bf527a_LOD3.glb`<br>`qa_android_lab/app/src/main/assets/qa_assets/lod/vehicle_63bf527a_lod3.glb` |
| 54 | `f001a2de8d72ac994e5f07d0aab29de2b6444438119369c068d9b9d354c8f89f` | 2,462,692 B | ×2 | 2.35 | `Assets_LOD/zombie/zombie_LOD1.glb`<br>`qa_android_lab/app/src/main/assets/qa_assets/lod/zombie_lod1.glb` |
| 55 | `35ce648eaad9ccddef8f389b4f83476a8894345bc8305c88d3eac2e6e19b0b16` | 2,462,668 B | ×2 | 2.35 | `Assets_Optimized_UVFixed/lods/zombie/zombie_LOD1.glb`<br>`qa_android_lab/app/src/main/assets/qa_assets/uvfixed/zombie_lod1.glb` |
| 56 | `577569a9d57c8b727357dfc48d9979eb114b8dc4c465b0b2f7470d7479136f40` | 1,215,524 B | ×3 | 2.32 | `Assets_Optimized/sedan1.glb`<br>`Assets_LOD/sedan1/sedan1_LOD0.glb`<br>`qa_android_lab/app/src/main/assets/qa_assets/opt/sedan1.glb` |
| 57 | `f4f91b9fafb9a591a938b5256bfd428f15d2dcaeeeb6403f60ade6b1f251e7f9` | 2,350,120 B | ×2 | 2.24 | `Assets_LOD/zombie/zombie_LOD2.glb`<br>`qa_android_lab/app/src/main/assets/qa_assets/lod/zombie_lod2.glb` |
| 58 | `458c79f5be16ab30cc0e1c6308fc1a6e1a40a8e81230adac387404c012cbfb35` | 2,350,092 B | ×2 | 2.24 | `Assets_Optimized_UVFixed/lods/zombie/zombie_LOD2.glb`<br>`qa_android_lab/app/src/main/assets/qa_assets/uvfixed/zombie_lod2.glb` |
| 59 | `00ad9629166dd793bed8be154e54d5eb2ae16c3fbf079a6ce312f56adc11762b` | 2,264,472 B | ×2 | 2.16 | `Assets_LOD/zombie/zombie_LOD3.glb`<br>`qa_android_lab/app/src/main/assets/qa_assets/lod/zombie_lod3.glb` |
| 60 | `1c01d37836f60db8e338b17968f60a45731ddbff3bbd729836af09ed43f59eae` | 2,264,448 B | ×2 | 2.16 | `Assets_Optimized_UVFixed/lods/zombie/zombie_LOD3.glb`<br>`qa_android_lab/app/src/main/assets/qa_assets/uvfixed/zombie_lod3.glb` |
| 61 | `d351ad04ed5c58c2b2af0040c150e3bfb1cf7c7cc9524d36ae5a0c3107c3e921` | 753,588 B | ×4 | 2.16 | `Assets_Original/drive/ghoul_animation.glb`<br>`Assets_Original/local_models/ghoul_animation.glb`<br>`app/src/main/assets/models/external/ghoul_animation.glb`<br>`qa_android_lab/app/src/main/assets/qa_assets/orig/ghoul_animation.glb` |
| 62 | `54ba1c60c8827b2e123c17f6309654e6482947837e54f48d9b41556f9b7ff2be` | 2,161,956 B | ×2 | 2.06 | `Assets_LOD/btr80a/btr80a_LOD1.glb`<br>`qa_android_lab/app/src/main/assets/qa_assets/lod/btr80a_lod1.glb` |
| 63 | `2ee464aac0fbe4d2db7fa88a332c3da06ae49aeb7a1a9289881d77329b0a479e` | 2,138,724 B | ×2 | 2.04 | `Assets_LOD/traffic_light/traffic_light_LOD1.glb`<br>`qa_android_lab/app/src/main/assets/qa_assets/lod/traffic_light_lod1.glb` |
| 64 | `22ec1bf7c8498e156fc987144cad82fb81404f768cdcb6432dfd1d3d83bc5532` | 2,138,696 B | ×2 | 2.04 | `Assets_Optimized_UVFixed/lods/traffic_light/traffic_light_LOD1.glb`<br>`qa_android_lab/app/src/main/assets/qa_assets/uvfixed/traffic_light_lod1.glb` |
| 65 | `1c0e19af3cc820e44644eff10f90599bd23ccf0627fe9476d926299d48d74f97` | 2,117,720 B | ×2 | 2.02 | `Assets_LOD/traffic_light/traffic_light_LOD2.glb`<br>`qa_android_lab/app/src/main/assets/qa_assets/lod/traffic_light_lod2.glb` |
| 66 | `7d059078e02d7b7bd06addc9496162386d8a0103e16e44be5db011019d3463a4` | 2,117,696 B | ×2 | 2.02 | `Assets_Optimized_UVFixed/lods/traffic_light/traffic_light_LOD2.glb`<br>`qa_android_lab/app/src/main/assets/qa_assets/uvfixed/traffic_light_lod2.glb` |
| 67 | `f2be086b16dfb23e171321a4a9b941818f668d848fd01a91616250d4780761ce` | 2,104,536 B | ×2 | 2.01 | `Assets_LOD/traffic_light/traffic_light_LOD3.glb`<br>`qa_android_lab/app/src/main/assets/qa_assets/lod/traffic_light_lod3.glb` |
| 68 | `8db335aa4a6430472036e090603cd1f99072f5a846ed891e2df3b65b65d0af3e` | 2,104,508 B | ×2 | 2.01 | `Assets_Optimized_UVFixed/lods/traffic_light/traffic_light_LOD3.glb`<br>`qa_android_lab/app/src/main/assets/qa_assets/uvfixed/traffic_light_lod3.glb` |
| 69 | `0f61eaa956d28b99af694bd7af9ef407ea5b4d7791bb6566f402bab867e0f934` | 2,026,452 B | ×2 | 1.93 | `Assets_LOD/btr80a/btr80a_LOD2.glb`<br>`qa_android_lab/app/src/main/assets/qa_assets/lod/btr80a_lod2.glb` |
| 70 | `0575ca176ec532fd4da242bc2751794091678517a83d9bccab2777f89e44e12d` | 1,989,848 B | ×2 | 1.90 | `Assets_LOD/btr80a/btr80a_LOD3.glb`<br>`qa_android_lab/app/src/main/assets/qa_assets/lod/btr80a_lod3.glb` |
| 71 | `3755a5b80a3b1d98ca84990948bb6b484c977f7270cba6dc4c29e7fb8654ffb3` | 1,905,396 B | ×2 | 1.82 | `Assets_LOD/gaz_tigr_free/gaz_tigr_free_LOD1.glb`<br>`qa_android_lab/app/src/main/assets/qa_assets/lod/gaz_tigr_free_lod1.glb` |
| 72 | `fdf33ba17cf0f4e1a2741e0e56b8ee5c9596e8e7b44d7cdba9579e3a17cc40dd` | 1,623,068 B | ×2 | 1.55 | `Assets_Original/local_models/little_shop.glb`<br>`app/src/main/assets/models/external/little_shop.glb` |
| 73 | `41f538aea926a801155caf7bdfc333694826da8294e17243313a7488cc8c442d` | 1,577,580 B | ×2 | 1.50 | `Assets_LOD/gaz_tigr_free/gaz_tigr_free_LOD2.glb`<br>`qa_android_lab/app/src/main/assets/qa_assets/lod/gaz_tigr_free_lod2.glb` |
| 74 | `208d790f081cb03c80986b600624281a925bb3221c23224cdda89662b336f879` | 1,527,316 B | ×2 | 1.46 | `Assets_LOD/sedan2/sedan2_LOD1.glb`<br>`qa_android_lab/app/src/main/assets/qa_assets/lod/sedan2_lod1.glb` |
| 75 | `8895c971dba1f465c781ceada93105dd3ee504db8ffa09a204b3695c98b0bb7a` | 1,470,412 B | ×2 | 1.40 | `Assets_Original/local_models/sedan2.glb`<br>`app/src/main/assets/models/external/sedan2.glb` |
| 76 | `338ef6f724364e9cd4fa9aafc49111882ea3dad446e7c860400d8662029e83a6` | 1,446,876 B | ×2 | 1.38 | `Assets_LOD/sedan2/sedan2_LOD2.glb`<br>`qa_android_lab/app/src/main/assets/qa_assets/lod/sedan2_lod2.glb` |
| 77 | `53dc1e491d7273b5a778e4c8acdf9f4fe1bb464be6044bc0c6c41120b994de53` | 1,445,804 B | ×2 | 1.38 | `Assets_LOD/sedan2/sedan2_LOD3.glb`<br>`qa_android_lab/app/src/main/assets/qa_assets/lod/sedan2_lod3.glb` |
| 78 | `acbbb2fdd6c61a06d778db78ec80aa1ca1ce15cd705f8b62c0afd2c456a5223b` | 1,164,116 B | ×2 | 1.11 | `Assets_LOD/gaz_tigr_free/gaz_tigr_free_LOD3.glb`<br>`qa_android_lab/app/src/main/assets/qa_assets/lod/gaz_tigr_free_lod3.glb` |
| 79 | `62f275aa027fa320ec796b96e3c1f3274c9419da8703f82a014c57f7c54f4fe3` | 1,127,732 B | ×2 | 1.08 | `Assets_LOD/sedan1/sedan1_LOD1.glb`<br>`qa_android_lab/app/src/main/assets/qa_assets/lod/sedan1_lod1.glb` |
| 80 | `dbf186fa020583b3a3023e7ca51e03b23035c7ce8957dee6076bdebb535761fd` | 557,108 B | ×3 | 1.06 | `Assets_Optimized/ghoul_animation.glb`<br>`Assets_LOD/ghoul_animation/ghoul_animation_LOD0.glb`<br>`qa_android_lab/app/src/main/assets/qa_assets/opt/ghoul_animation.glb` |
| 81 | `3fc4b5834889334a55018056184d2f1cfed1011f0d9b6582702376cf53d67eea` | 1,032,412 B | ×2 | 0.98 | `Assets_LOD/sedan1/sedan1_LOD2.glb`<br>`qa_android_lab/app/src/main/assets/qa_assets/lod/sedan1_lod2.glb` |
| 82 | `5610142087a80a683d499151411896ba543d30577e9d541d6a1deb824445872e` | 993,904 B | ×2 | 0.95 | `Assets_LOD/sedan1/sedan1_LOD3.glb`<br>`qa_android_lab/app/src/main/assets/qa_assets/lod/sedan1_lod3.glb` |
| 83 | `7818d275ae39326211d352c2e1d1a0db968371fb87d996173c2516d2e471bee5` | 726,460 B | ×2 | 0.69 | `Assets_Original/local_models/sedan1.glb`<br>`app/src/main/assets/models/external/sedan1.glb` |
| 84 | `2bb254b3e02daa3991b137471c32a058f572d73e9a3da365ab560d72f541833e` | 502,900 B | ×2 | 0.48 | `Assets_LOD/ghoul_animation/ghoul_animation_LOD1.glb`<br>`qa_android_lab/app/src/main/assets/qa_assets/lod/ghoul_animation_lod1.glb` |
| 85 | `23b9b85e7ff426c1cab576f18de53f2cd2c250a7810e6fc0b73127cbcf1aa557` | 445,788 B | ×2 | 0.43 | `Assets_LOD/ghoul_animation/ghoul_animation_LOD2.glb`<br>`qa_android_lab/app/src/main/assets/qa_assets/lod/ghoul_animation_lod2.glb` |
| 86 | `79e90d5fdf6cc238a12ff5e07f4f49ffbe11e9a35eda66dababdb29980340365` | 400,436 B | ×2 | 0.38 | `Assets_LOD/ghoul_animation/ghoul_animation_LOD3.glb`<br>`qa_android_lab/app/src/main/assets/qa_assets/lod/ghoul_animation_lod3.glb` |
| 87 | `fd3e56c845489b297ce7e2a5396620afc63a2e8fc6dcf71bb875c7ff4ea3905c` | 324,667 B | ×2 | 0.31 | `Assets_Original/local_textures/fire_sheet_3x3.png`<br>`app/src/main/assets/textures/external/fire_sheet_3x3.png` |
| 88 | `95e5b1bab55cfb1499b71be7c1efd1aa6662d33cb1de8b4495435c5f15acde19` | 271,868 B | ×2 | 0.26 | `Assets_Original/drive/Дома поселок__russian_village_house.glb`<br>`qa_android_lab/app/src/main/assets/qa_assets/orig/russian_village_house.glb` |
| 89 | `642ddbd265a37a136178367679386e5765ff9853d627a198ee776715ac4c4c65` | 85,460 B | ×4 | 0.24 | `Assets_Original/drive/russian_city_fence.glb`<br>`Assets_Original/local_models/russian_city_fence.glb`<br>`app/src/main/assets/models/external/russian_city_fence.glb`<br>`qa_android_lab/app/src/main/assets/qa_assets/orig/russian_city_fence.glb` |
| 90 | `89e1f078dc74b71fcf4aa6c9694f803b21cc863ceff7cfeadd67c19e596090b0` | 49,832 B | ×6 | 0.24 | `Assets_LOD/russian_village_house/russian_village_house_LOD1.glb`<br>`Assets_LOD/russian_village_house/russian_village_house_LOD2.glb`<br>`Assets_LOD/russian_village_house/russian_village_house_LOD3.glb`<br>`qa_android_lab/app/src/main/assets/qa_assets/lod/russian_village_house_lod1.glb`<br>`qa_android_lab/app/src/main/assets/qa_assets/lod/russian_village_house_lod2.glb`<br>`qa_android_lab/app/src/main/assets/qa_assets/lod/russian_village_house_lod3.glb` |
| 91 | `2d67a2f6f952d1e8d688abf994c2d5a91fc79b2bf119195b478e04d9e211be3e` | 65,232 B | ×3 | 0.12 | `Assets_Optimized/shopping_mall.glb`<br>`Assets_LOD/shopping_mall/shopping_mall_LOD0.glb`<br>`qa_android_lab/app/src/main/assets/qa_assets/opt/shopping_mall.glb` |
| 92 | `459ea2380e676e69582038204b90a2167e8762884bdaa1c993bf11136e520e72` | 115,721 B | ×2 | 0.11 | `Assets_Original/local_textures/grass_real.jpg`<br>`app/src/main/assets/textures/external/grass_real.jpg` |
| 93 | `11fe66e175d3b0ea43480e58341083cd69cd06a21f07c104a820f2e2b8743380` | 52,320 B | ×3 | 0.10 | `Assets_Optimized/russian_city_fence.glb`<br>`Assets_LOD/russian_city_fence/russian_city_fence_LOD0.glb`<br>`qa_android_lab/app/src/main/assets/qa_assets/opt/russian_city_fence.glb` |
| 94 | `c889aa029162f836059275428ff37bea1f31cd4b8abdb6ef2d49ee84512019c2` | 49,904 B | ×3 | 0.10 | `Assets_Optimized/russian_village_house.glb`<br>`Assets_LOD/russian_village_house/russian_village_house_LOD0.glb`<br>`qa_android_lab/app/src/main/assets/qa_assets/opt/russian_village_house.glb` |
| 95 | `0357b9b162da1c1fa4bbe13c43d1c927b3dce56bbf792584bd450762f2feb260` | 65,320 B | ×2 | 0.06 | `Assets_Original/local_models/shopping_mall.glb`<br>`app/src/main/assets/models/external/shopping_mall.glb` |
| 96 | `5bc364e00f42a89f16f2e5d57ad3ffe833dde8ed59365135614e92e33aff32e8` | 63,900 B | ×2 | 0.06 | `Assets_LOD/shopping_mall/shopping_mall_LOD1.glb`<br>`qa_android_lab/app/src/main/assets/qa_assets/lod/shopping_mall_lod1.glb` |
| 97 | `4580e83ae81e88c412998dbe76df36c7a9202c3400e401fe9514b8e95b1132e1` | 63,868 B | ×2 | 0.06 | `Assets_LOD/shopping_mall/shopping_mall_LOD2.glb`<br>`qa_android_lab/app/src/main/assets/qa_assets/lod/shopping_mall_lod2.glb` |
| 98 | `76374b422da85674990be694f2388fd635fd5ed9d2e50ed53e306749efb78b77` | 63,052 B | ×2 | 0.06 | `Assets_LOD/shopping_mall/shopping_mall_LOD3.glb`<br>`qa_android_lab/app/src/main/assets/qa_assets/lod/shopping_mall_lod3.glb` |
| 99 | `a760b3f1ce661888c7798bf17f6860b6851aaea7bd8e630f9dc6e825f7d373bb` | 46,134 B | ×2 | 0.04 | `Assets_Original/local_textures/road_yard.jpg`<br>`app/src/main/assets/textures/external/road_yard.jpg` |
| 100 | `27e9b7a593d409d18088befa272b653eb49fdd0eca3b917fd3ed690be9550f4b` | 39,136 B | ×2 | 0.04 | `Assets_LOD/russian_city_fence/russian_city_fence_LOD1.glb`<br>`qa_android_lab/app/src/main/assets/qa_assets/lod/russian_city_fence_lod1.glb` |
| 101 | `482b2820c6be3a9f335bc44caab02978c8645f627361c90d0c358deb198ecfa0` | 37,609 B | ×2 | 0.04 | `Assets_Original/local_textures/road_main.jpg`<br>`app/src/main/assets/textures/external/road_main.jpg` |
| 102 | `49477065e3692806921a7b3e666671bcddb94f77799766ed7cf3a6679ee42fc3` | 32,544 B | ×2 | 0.03 | `Assets_Original/local_textures/road_2x2.jpg`<br>`app/src/main/assets/textures/external/road_2x2.jpg` |
| 103 | `fe986ddeb69b2695d636a90dea6ab6c15f21956081cf08496992f7a85ca0d56b` | 25,748 B | ×2 | 0.02 | `Assets_LOD/russian_city_fence/russian_city_fence_LOD2.glb`<br>`qa_android_lab/app/src/main/assets/qa_assets/lod/russian_city_fence_lod2.glb` |
| 104 | `4c72917eb48e4b1ec8bc08194177908da3a823fc5da8ac5b6214b9f75e80c315` | 22,862 B | ×2 | 0.02 | `Assets_Original/local_textures/road_main_normal.jpg`<br>`app/src/main/assets/textures/external/road_main_normal.jpg` |
| 105 | `cc9521c09308e06169970dcd23897261737cc16a88b12e0264da0734d5e43b49` | 15,972 B | ×2 | 0.02 | `Assets_LOD/russian_city_fence/russian_city_fence_LOD3.glb`<br>`qa_android_lab/app/src/main/assets/qa_assets/lod/russian_city_fence_lod3.glb` |
| 106 | `e54a8e10ef2db7cf8ed6b480a09a22676a6c8ce368321c78b6806e51c854b707` | 11,776 B | ×2 | 0.01 | `Assets_Original/local_textures/road_2x2_normal.jpg`<br>`app/src/main/assets/textures/external/road_2x2_normal.jpg` |
| 107 | `5bdc3b4e7cd019c24f79944b539c462cf0c9e2bf457c6905f6ff875ff3d15c63` | 4,268 B | ×3 | 0.01 | `Assets_Original/local_textures/curb_real.jpg`<br>`Assets_Textures/curb_real.jpg`<br>`app/src/main/assets/textures/external/curb_real.jpg` |

---

## 3. Похожие по имени файлы с РАЗНЫМ содержимым (НЕ точные дубликаты!)

Эти файлы имеют одинаковое имя (без учёта регистра), но **разный SHA-256** (например, оригинал vs оптимизированная модель, `Assets_Optimized` vs `Assets_Optimized_UVFixed`, либо локальная пережатая копия в `app/src/main/assets/` vs исходник с Google Drive). **Нельзя считать их взаимозаменяемыми дубликатами.**

| Имя файла | Вариантов | Пути, размеры и SHA-256 (12 симв.) |
|---|---:|---|
| `btr80a.glb` | 5 | `Assets_Original/local_models/btr80a.glb` (14,488,020 B, `473744d831b9`)<br>`Assets_Optimized/btr80a.glb` (2,515,156 B, `b7d7eab545ef`)<br>`app/src/main/assets/models/vehicles/btr80a/btr80a.glb` (14,488,020 B, `473744d831b9`)<br>`qa_android_lab/app/src/main/assets/qa_assets/opt/btr80a.glb` (2,515,156 B, `b7d7eab545ef`)<br>`qa_android_lab/app/src/main/assets/qa_assets/orig/btr80a.glb` (14,488,020 B, `473744d831b9`) |
| `country_house.glb` | 3 | `Assets_Optimized/country_house.glb` (3,552,716 B, `0137d71aa0aa`)<br>`qa_android_lab/app/src/main/assets/qa_assets/opt/country_house.glb` (3,552,716 B, `0137d71aa0aa`)<br>`qa_android_lab/app/src/main/assets/qa_assets/orig/country_house.glb` (6,851,508 B, `4df46b497307`) |
| `fire_sheet_3x3.png` | 3 | `Assets_Original/local_textures/fire_sheet_3x3.png` (324,667 B, `fd3e56c84548`)<br>`Assets_Textures/fire_sheet_3x3.png` (279,644 B, `eda1c04c752e`)<br>`app/src/main/assets/textures/external/fire_sheet_3x3.png` (324,667 B, `fd3e56c84548`) |
| `gaz_tigr_free.glb` | 3 | `Assets_Optimized/gaz_tigr_free.glb` (2,227,188 B, `624cc9e1c93f`)<br>`qa_android_lab/app/src/main/assets/qa_assets/opt/gaz_tigr_free.glb` (2,227,188 B, `624cc9e1c93f`)<br>`qa_android_lab/app/src/main/assets/qa_assets/orig/gaz_tigr_free.glb` (6,566,500 B, `0d2afb28a11e`) |
| `ghoul_animation.glb` | 6 | `Assets_Original/drive/ghoul_animation.glb` (753,588 B, `d351ad04ed5c`)<br>`Assets_Original/local_models/ghoul_animation.glb` (753,588 B, `d351ad04ed5c`)<br>`Assets_Optimized/ghoul_animation.glb` (557,108 B, `dbf186fa0205`)<br>`app/src/main/assets/models/external/ghoul_animation.glb` (753,588 B, `d351ad04ed5c`)<br>`qa_android_lab/app/src/main/assets/qa_assets/opt/ghoul_animation.glb` (557,108 B, `dbf186fa0205`)<br>`qa_android_lab/app/src/main/assets/qa_assets/orig/ghoul_animation.glb` (753,588 B, `d351ad04ed5c`) |
| `grass_real.jpg` | 3 | `Assets_Original/local_textures/grass_real.jpg` (115,721 B, `459ea2380e67`)<br>`Assets_Textures/grass_real.jpg` (103,946 B, `8c3fb4ada667`)<br>`app/src/main/assets/textures/external/grass_real.jpg` (115,721 B, `459ea2380e67`) |
| `house.glb` | 3 | `Assets_Optimized/house.glb` (3,351,932 B, `eb51c7a66018`)<br>`qa_android_lab/app/src/main/assets/qa_assets/opt/house.glb` (3,351,932 B, `eb51c7a66018`)<br>`qa_android_lab/app/src/main/assets/qa_assets/orig/house.glb` (15,059,576 B, `33ee6578ac53`) |
| `little_shop.glb` | 6 | `Assets_Original/drive/little_shop.glb` (32,009,804 B, `542c2d981a49`)<br>`Assets_Original/local_models/little_shop.glb` (1,623,068 B, `fdf33ba17cf0`)<br>`Assets_Optimized/little_shop.glb` (7,346,356 B, `d5b79e5ed6d2`)<br>`app/src/main/assets/models/external/little_shop.glb` (1,623,068 B, `fdf33ba17cf0`)<br>`qa_android_lab/app/src/main/assets/qa_assets/opt/little_shop.glb` (7,346,356 B, `d5b79e5ed6d2`)<br>`qa_android_lab/app/src/main/assets/qa_assets/orig/little_shop.glb` (32,009,804 B, `542c2d981a49`) |
| `military_base_2.glb` | 3 | `Assets_Optimized/military_base_2.glb` (3,095,644 B, `ee73dfd54a14`)<br>`qa_android_lab/app/src/main/assets/qa_assets/opt/military_base_2.glb` (3,095,644 B, `ee73dfd54a14`)<br>`qa_android_lab/app/src/main/assets/qa_assets/orig/military_base_2.glb` (15,514,432 B, `1261d9349ea3`) |
| `polyart_zombies_pack.glb` | 3 | `Assets_Optimized/polyart_zombies_pack.glb` (5,969,800 B, `17f52d1180ad`)<br>`qa_android_lab/app/src/main/assets/qa_assets/opt/polyart_zombies_pack.glb` (5,969,800 B, `17f52d1180ad`)<br>`qa_android_lab/app/src/main/assets/qa_assets/orig/polyart_zombies_pack.glb` (7,194,056 B, `17b40fbdc717`) |
| `road_2x2.jpg` | 3 | `Assets_Original/local_textures/road_2x2.jpg` (32,544 B, `49477065e369`)<br>`Assets_Textures/road_2x2.jpg` (30,069 B, `8c606937d868`)<br>`app/src/main/assets/textures/external/road_2x2.jpg` (32,544 B, `49477065e369`) |
| `road_main.jpg` | 3 | `Assets_Original/local_textures/road_main.jpg` (37,609 B, `482b2820c6be`)<br>`Assets_Textures/road_main.jpg` (34,506 B, `166ca0d58867`)<br>`app/src/main/assets/textures/external/road_main.jpg` (37,609 B, `482b2820c6be`) |
| `road_yard.jpg` | 3 | `Assets_Original/local_textures/road_yard.jpg` (46,134 B, `a760b3f1ce66`)<br>`Assets_Textures/road_yard.jpg` (40,255 B, `d81bc15f7022`)<br>`app/src/main/assets/textures/external/road_yard.jpg` (46,134 B, `a760b3f1ce66`) |
| `russian_city_fence.glb` | 6 | `Assets_Original/drive/russian_city_fence.glb` (85,460 B, `642ddbd265a3`)<br>`Assets_Original/local_models/russian_city_fence.glb` (85,460 B, `642ddbd265a3`)<br>`Assets_Optimized/russian_city_fence.glb` (52,320 B, `11fe66e175d3`)<br>`app/src/main/assets/models/external/russian_city_fence.glb` (85,460 B, `642ddbd265a3`)<br>`qa_android_lab/app/src/main/assets/qa_assets/opt/russian_city_fence.glb` (52,320 B, `11fe66e175d3`)<br>`qa_android_lab/app/src/main/assets/qa_assets/orig/russian_city_fence.glb` (85,460 B, `642ddbd265a3`) |
| `russian_roads_pack.glb` | 3 | `Assets_Optimized/russian_roads_pack.glb` (4,837,476 B, `b3c817a60fd5`)<br>`qa_android_lab/app/src/main/assets/qa_assets/opt/russian_roads_pack.glb` (4,837,476 B, `b3c817a60fd5`)<br>`qa_android_lab/app/src/main/assets/qa_assets/orig/russian_roads_pack.glb` (27,470,764 B, `698f7caba007`) |
| `russian_village_house.glb` | 3 | `Assets_Optimized/russian_village_house.glb` (49,904 B, `c889aa029162`)<br>`qa_android_lab/app/src/main/assets/qa_assets/opt/russian_village_house.glb` (49,904 B, `c889aa029162`)<br>`qa_android_lab/app/src/main/assets/qa_assets/orig/russian_village_house.glb` (271,868 B, `95e5b1bab55c`) |
| `sedan1.glb` | 5 | `Assets_Original/local_models/sedan1.glb` (726,460 B, `7818d275ae39`)<br>`Assets_Optimized/sedan1.glb` (1,215,524 B, `577569a9d57c`)<br>`app/src/main/assets/models/external/sedan1.glb` (726,460 B, `7818d275ae39`)<br>`qa_android_lab/app/src/main/assets/qa_assets/opt/sedan1.glb` (1,215,524 B, `577569a9d57c`)<br>`qa_android_lab/app/src/main/assets/qa_assets/orig/sedan1.glb` (3,933,060 B, `e0382283f20a`) |
| `sedan2.glb` | 5 | `Assets_Original/local_models/sedan2.glb` (1,470,412 B, `8895c971dba1`)<br>`Assets_Optimized/sedan2.glb` (1,677,360 B, `09e94a0598d6`)<br>`app/src/main/assets/models/external/sedan2.glb` (1,470,412 B, `8895c971dba1`)<br>`qa_android_lab/app/src/main/assets/qa_assets/opt/sedan2.glb` (1,677,360 B, `09e94a0598d6`)<br>`qa_android_lab/app/src/main/assets/qa_assets/orig/sedan2.glb` (5,055,480 B, `fb5628752124`) |
| `shopping_mall.glb` | 6 | `Assets_Original/drive/shopping_mall.glb` (4,945,324 B, `6166ab95ce12`)<br>`Assets_Original/local_models/shopping_mall.glb` (65,320 B, `0357b9b162da`)<br>`Assets_Optimized/shopping_mall.glb` (65,232 B, `2d67a2f6f952`)<br>`app/src/main/assets/models/external/shopping_mall.glb` (65,320 B, `0357b9b162da`)<br>`qa_android_lab/app/src/main/assets/qa_assets/opt/shopping_mall.glb` (65,232 B, `2d67a2f6f952`)<br>`qa_android_lab/app/src/main/assets/qa_assets/orig/shopping_mall.glb` (4,945,324 B, `6166ab95ce12`) |
| `the_gray_house.glb` | 3 | `Assets_Optimized/the_gray_house.glb` (3,043,940 B, `9acd52294a39`)<br>`qa_android_lab/app/src/main/assets/qa_assets/opt/the_gray_house.glb` (3,043,940 B, `9acd52294a39`)<br>`qa_android_lab/app/src/main/assets/qa_assets/orig/the_gray_house.glb` (16,341,388 B, `21aef70ee04b`) |
| `traffic_light.glb` | 6 | `Assets_Original/drive/traffic_light.glb` (26,038,796 B, `32c0812f095e`)<br>`Assets_Optimized/traffic_light.glb` (2,222,044 B, `1a0e196d28d4`)<br>`Assets_Optimized_UVFixed/traffic_light.glb` (2,222,016 B, `a705bd1b1db8`)<br>`qa_android_lab/app/src/main/assets/qa_assets/opt/traffic_light.glb` (2,222,044 B, `1a0e196d28d4`)<br>`qa_android_lab/app/src/main/assets/qa_assets/orig/traffic_light.glb` (26,038,796 B, `32c0812f095e`)<br>`qa_android_lab/app/src/main/assets/qa_assets/uvfixed/traffic_light.glb` (2,222,016 B, `a705bd1b1db8`) |
| `traffic_light_lod0.glb` | 2 | `Assets_Optimized_UVFixed/lods/traffic_light/traffic_light_LOD0.glb` (2,222,016 B, `a705bd1b1db8`)<br>`Assets_LOD/traffic_light/traffic_light_LOD0.glb` (2,222,044 B, `1a0e196d28d4`) |
| `traffic_light_lod1.glb` | 4 | `Assets_Optimized_UVFixed/lods/traffic_light/traffic_light_LOD1.glb` (2,138,696 B, `22ec1bf7c849`)<br>`Assets_LOD/traffic_light/traffic_light_LOD1.glb` (2,138,724 B, `2ee464aac0fb`)<br>`qa_android_lab/app/src/main/assets/qa_assets/lod/traffic_light_lod1.glb` (2,138,724 B, `2ee464aac0fb`)<br>`qa_android_lab/app/src/main/assets/qa_assets/uvfixed/traffic_light_lod1.glb` (2,138,696 B, `22ec1bf7c849`) |
| `traffic_light_lod2.glb` | 4 | `Assets_Optimized_UVFixed/lods/traffic_light/traffic_light_LOD2.glb` (2,117,696 B, `7d059078e02d`)<br>`Assets_LOD/traffic_light/traffic_light_LOD2.glb` (2,117,720 B, `1c0e19af3cc8`)<br>`qa_android_lab/app/src/main/assets/qa_assets/lod/traffic_light_lod2.glb` (2,117,720 B, `1c0e19af3cc8`)<br>`qa_android_lab/app/src/main/assets/qa_assets/uvfixed/traffic_light_lod2.glb` (2,117,696 B, `7d059078e02d`) |
| `traffic_light_lod3.glb` | 4 | `Assets_Optimized_UVFixed/lods/traffic_light/traffic_light_LOD3.glb` (2,104,508 B, `8db335aa4a64`)<br>`Assets_LOD/traffic_light/traffic_light_LOD3.glb` (2,104,536 B, `f2be086b16df`)<br>`qa_android_lab/app/src/main/assets/qa_assets/lod/traffic_light_lod3.glb` (2,104,536 B, `f2be086b16df`)<br>`qa_android_lab/app/src/main/assets/qa_assets/uvfixed/traffic_light_lod3.glb` (2,104,508 B, `8db335aa4a64`) |
| `vehicle_63bf527a.glb` | 3 | `Assets_Optimized/vehicle_63bf527a.glb` (2,601,140 B, `83542efd2467`)<br>`qa_android_lab/app/src/main/assets/qa_assets/opt/vehicle_63bf527a.glb` (2,601,140 B, `83542efd2467`)<br>`qa_android_lab/app/src/main/assets/qa_assets/orig/vehicle_63bf527a.glb` (4,077,696 B, `619bfc950682`) |
| `zombie.glb` | 6 | `Assets_Original/drive/zombie.glb` (24,790,904 B, `a4790ac8d30b`)<br>`Assets_Optimized/zombie.glb` (2,573,624 B, `abbbd663c284`)<br>`Assets_Optimized_UVFixed/zombie.glb` (2,573,600 B, `a12089a1f951`)<br>`qa_android_lab/app/src/main/assets/qa_assets/opt/zombie.glb` (2,573,624 B, `abbbd663c284`)<br>`qa_android_lab/app/src/main/assets/qa_assets/orig/zombie.glb` (24,790,904 B, `a4790ac8d30b`)<br>`qa_android_lab/app/src/main/assets/qa_assets/uvfixed/zombie.glb` (2,573,600 B, `a12089a1f951`) |
| `zombie_lod0.glb` | 2 | `Assets_Optimized_UVFixed/lods/zombie/zombie_LOD0.glb` (2,573,600 B, `a12089a1f951`)<br>`Assets_LOD/zombie/zombie_LOD0.glb` (2,573,624 B, `abbbd663c284`) |
| `zombie_lod1.glb` | 4 | `Assets_Optimized_UVFixed/lods/zombie/zombie_LOD1.glb` (2,462,668 B, `35ce648eaad9`)<br>`Assets_LOD/zombie/zombie_LOD1.glb` (2,462,692 B, `f001a2de8d72`)<br>`qa_android_lab/app/src/main/assets/qa_assets/lod/zombie_lod1.glb` (2,462,692 B, `f001a2de8d72`)<br>`qa_android_lab/app/src/main/assets/qa_assets/uvfixed/zombie_lod1.glb` (2,462,668 B, `35ce648eaad9`) |
| `zombie_lod2.glb` | 4 | `Assets_Optimized_UVFixed/lods/zombie/zombie_LOD2.glb` (2,350,092 B, `458c79f5be16`)<br>`Assets_LOD/zombie/zombie_LOD2.glb` (2,350,120 B, `f4f91b9fafb9`)<br>`qa_android_lab/app/src/main/assets/qa_assets/lod/zombie_lod2.glb` (2,350,120 B, `f4f91b9fafb9`)<br>`qa_android_lab/app/src/main/assets/qa_assets/uvfixed/zombie_lod2.glb` (2,350,092 B, `458c79f5be16`) |
| `zombie_lod3.glb` | 4 | `Assets_Optimized_UVFixed/lods/zombie/zombie_LOD3.glb` (2,264,448 B, `1c01d37836f6`)<br>`Assets_LOD/zombie/zombie_LOD3.glb` (2,264,472 B, `00ad9629166d`)<br>`qa_android_lab/app/src/main/assets/qa_assets/lod/zombie_lod3.glb` (2,264,472 B, `00ad9629166d`)<br>`qa_android_lab/app/src/main/assets/qa_assets/uvfixed/zombie_lod3.glb` (2,264,448 B, `1c01d37836f6`) |

---

## 4. Зависимости основной игры и QA Lab

### 4.1. Основная игра (`app/src/main/assets/`)
Проверены все `.gd`, `.tscn`, `.tres`, `.gdshader`, `project.godot` и `AssetRegistry.gd` (`AssetRegistry.gd` — кэширующий загрузчик, хардкод-списков ассетов не содержит).

Активные ссылки `res://models/...` и `res://textures/...` (**15 шт.**):

| Ресурс в `app/src/main/assets/` | Где используется |
|---|---|
| `res://models/external/ghoul_animation.glb` | `app/src/main/assets/scripts/zombies/ZombieAnimation.gd` |
| `res://models/external/little_shop.glb` | `app/src/main/assets/scripts/world/MiassCityBuilder.gd` |
| `res://models/external/russian_city_fence.glb` | `app/src/main/assets/scripts/world/MiassCityBuilder.gd` |
| `res://models/external/sedan1.glb` | `app/src/main/assets/scripts/physics/VehicleWreckSystem.gd` |
| `res://models/external/sedan2.glb` | `app/src/main/assets/scripts/physics/VehicleWreckSystem.gd` |
| `res://models/external/shopping_mall.glb` | `app/src/main/assets/scripts/world/MiassCityBuilder.gd` |
| `res://models/vehicles/btr80a/btr80a.glb` | `app/src/main/assets/scripts/vehicles/Btr80Builder.gd` |
| `res://textures/external/curb_real.jpg` | `app/src/main/assets/scripts/core/ExternalAssetLoader.gd` |
| `res://textures/external/fire_sheet_3x3.png` | `app/src/main/assets/scripts/combat/EffectsPool.gd` |
| `res://textures/external/grass_real.jpg` | `app/src/main/assets/scripts/core/ExternalAssetLoader.gd` |
| `res://textures/external/road_2x2.jpg` | `app/src/main/assets/scripts/core/ExternalAssetLoader.gd` |
| `res://textures/external/road_2x2_normal.jpg` | `app/src/main/assets/scripts/core/ExternalAssetLoader.gd` |
| `res://textures/external/road_main.jpg` | `app/src/main/assets/scripts/core/ExternalAssetLoader.gd` |
| `res://textures/external/road_main_normal.jpg` | `app/src/main/assets/scripts/core/ExternalAssetLoader.gd` |
| `res://textures/external/road_yard.jpg` | `app/src/main/assets/scripts/core/ExternalAssetLoader.gd` |

> **Вывод:** основная игра **НЕ зависит** от `Assets_Original/`, `Assets_Optimized/`, `Assets_Optimized_UVFixed/`, `Assets_LOD/`, `Assets_Textures/` и `qa_android_lab/app/src/main/assets/qa_assets/`. Все нужные ей файлы уже лежат внутри `app/src/main/assets/`.

### 4.2. QA Lab (`qa_android_lab/`)
- `qa_android_lab/app/src/main/assets/qa_assets/qa_manifest.json` ссылается на **`98`** ресурсов `res://qa_assets/...` (**98 GLB**, ровно все 98 являются **100% точными SHA-256 копиями** файлов из `Assets_Original/`, `Assets_Optimized/`, `Assets_Optimized_UVFixed/` и `Assets_LOD/`).
- Единственный уникальный файл в `qa_android_lab/app/src/main/assets/qa_assets/` — сам **`qa_manifest.json`** (`1` файл).
- Для **сборки** QA Lab APK каталог `qa_android_lab/app/src/main/assets/qa_assets/*.glb` **требуется на диске в момент Gradle-сборки** (либо должен автоматически восстанавливаться staging-скриптом из `Assets_*` перед `./gradlew`).

---

## 5. Безопасные кандидаты на исключение из Git (БЕЗ нарушения сборок)

| Категория | Файлов | Размер (MiB) | Можно ли исключить из Git? | Условие безопасности |
|---|---:|---:|---|---|
| **A.** `qa_android_lab/app/src/main/assets/qa_assets/{orig,opt,lod,uvfixed}/*.glb` | 98 | **390.32** | ✅ Да (при наличии скрипта staging) | Все 98 GLB побайтово есть в `Assets_*`; перед сборкой QA APK достаточно копировать их скриптом по `qa_manifest.json` |
| **B.** `Assets_LOD/*/*_LOD0.glb` | 18 | **44.78** | ✅ Да | Все 18 `LOD0` побайтово равны `Assets_Optimized/*.glb` (а `LOD0` для `zombie`/`traffic_light` в `Assets_Optimized_UVFixed/lods/` равны базовым UVFixed-файлам) |
| **C.** `Assets_Original/local_models/*` + `local_textures/*` (+ 2 файла в `drive/`) | 17 | **19.69** | ✅ Да (если архив хранится вне Git) | Все 15 `local_*` + `drive/ghoul_animation.glb` и `drive/russian_city_fence.glb` побайтово совпадают с `app/src/main/assets/` |
| **D.** Лишние файлы в `Assets_Original/drive/` (`.zip` с «шахматкой» и `shopping_mall (1).glb`) | 2 | **5.59** | ✅ Да | Не используются ни основной игрой, ни QA Lab, ни оптимизационным пайплайном |
| **E.** `Assets_LOD/polyart_zombies_pack/polyart_zombies_pack_LOD3.glb` | 1 | 5.69 | ⚠️ Опционально | Побайтово равен `polyart_zombies_pack_LOD2.glb`; исключать только если обновить ссылку в манифесте/скриптах |

### Потенциальная экономия в Git-репозитории
- **Только исключение копий QA Lab (`A`):** **`390.32 MiB`** (~`45.2%` от `863.44 MiB`) — ноль влияния на основную игру, `qa_manifest.json` остаётся в Git.
- **`A + B` (минус `qa_assets/*.glb` и дубли `LOD0`):** **`435.10 MiB`** (~`50.4%`).
- **`A + B + C + D` (максимальная безопасная очистка дубликатов без потери уникальных файлов):** **`460.38 MiB`** (с учётом возможного пересечения `local_*` проверяется по точным путям: фактическая сумма уникальных байт ≈ **`465.15 MiB`** при полном устранении всех 139 лишних точных копий).

> **Важно:** ни один из перечисленных файлов **НЕ удалён** и **не предлагается к удалению вслепую**. Основная игра (`app/src/main/assets/`) полностью самодостаточна; `Assets_Original/` (Google Drive) содержит оригиналы, которых нет в основной игре (`btr80a` есть в обеих), и остаётся архивом.

---

## 6. Рекомендации по оптимизации Git-репозитория

1. **Хранить в Git один канонический источник каждого уникального GLB:** `app/src/main/assets/` (для основной игры) + `Assets_Optimized/` + `Assets_Optimized_UVFixed/` + `Assets_LOD/*/*_LOD{1..3}.glb` (без `LOD0`).
2. **Заменить коммит `qa_android_lab/app/src/main/assets/qa_assets/*.glb` (`390.32 MiB`)** на короткий скрипт `stage_qa_assets.py` (вместе с `qa_manifest.json`), который копирует нужные ASCII-GLB из `Assets_*` перед сборкой QA Lab APK — это мгновенно уменьшит Git-репозиторий почти на **400 MiB** без потери воспроизводимости.
3. **Не хранить `Assets_Original/` (`212.32 MiB`) внутри обычного Git** (держать его как бэкап на Google Drive или через **Git LFS**), если в репозитории не требуется полная история сырых исходников — а для уникальных моделей (`little_shop.glb`, `zombie.glb`, `traffic_light.glb` и др.) использовать LFS-трекинг `*.glb`.
4. **Оставить `Assets_Optimized_UVFixed/`** отдельно от `Assets_Optimized/` до завершения визуальной проверки на Galaxy Z Fold4.
5. **Не изменять `app/src/main/assets/`** — все 15 ссылок основной игры подтверждены и требуются для текущей сборки `Main.tscn`.

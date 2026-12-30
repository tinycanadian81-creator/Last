extends RefCounted
class_name ProceduralTextures

static var _cache: Dictionary = {}

static func get_texture(key: String) -> ImageTexture:
	if _cache.has(key):
		return _cache[key]
	var tex: ImageTexture
	match key:
		"po2_fence":
			tex = _make_po2_fence()
		"helipad_pad":
			tex = _make_helipad_pad()
		"parade_ground":
			tex = _make_parade_ground()
		"sandbag_wall":
			tex = _make_sandbag_wall()
		"asphalt":
			tex = _make_asphalt(false, false)
		"asphalt_prospekt":
			tex = _make_asphalt(true, false)
		"asphalt_avenue":
			tex = _make_asphalt(false, true)
		"asphalt_wet":
			tex = _make_asphalt(false, false, true)
		"crosswalk":
			tex = _make_crosswalk()
		"sidewalk":
			tex = _make_sidewalk()
		"grass":
			tex = _make_grass()
		"dirt":
			tex = _make_dirt()
		"water":
			tex = _make_water()
		"brick_red":
			tex = _make_brick(Color(0.33, 0.19, 0.15), Color(0.32, 0.30, 0.27))
		"brick_ochre":
			tex = _make_brick(Color(0.52, 0.44, 0.33), Color(0.36, 0.33, 0.29))
		"panel_soviet":
			tex = _make_soviet_panel(Color(0.49, 0.47, 0.43))
		"panel_facade":
			# Plain panel, NO baked windows: overlay windows own the grid.
			tex = _make_soviet_panel(Color(0.94, 0.92, 0.88))
		"panel_concrete":
			tex = _make_soviet_panel(Color(0.43, 0.43, 0.41))
		# Facade finish variants (plain panel, no baked windows) so
		# neighbouring blocks are not clones; picked per building seed.
		"panel_facade_beige":
			tex = _make_soviet_panel(Color(0.96, 0.88, 0.74))
		"panel_facade_grey":
			tex = _make_soviet_panel(Color(0.78, 0.80, 0.82))
		"panel_facade_green":
			tex = _make_soviet_panel(Color(0.72, 0.84, 0.74))
		"panel_facade_rose":
			tex = _make_soviet_panel(Color(0.94, 0.80, 0.74))
		"sign_atlas":
			tex = _make_sign_atlas()
		"road_sign_atlas":
			tex = _make_road_sign_atlas()
		"garage_door":
			tex = _make_garage_door()
		"ground_atlas":
			tex = _make_ground_atlas()
		"sign_gas_price":
			tex = _make_banner("АЗС 92 95 ДТ", Color(0.08, 0.30, 0.16), Color(0.98, 0.96, 0.88))
		"window_atlas":
			tex = _make_window_atlas()
		"wood_log":
			tex = _make_wood_log()
		"wood_log_dark":
			tex = _make_wood_log(true)
		"roof_slate":
			tex = _make_corrugated(Color(0.24, 0.26, 0.28), 14, false)
		"roof_rust":
			tex = _make_corrugated(Color(0.34, 0.32, 0.30), 16, true)
		"roof_green":
			tex = _make_corrugated(Color(0.18, 0.27, 0.19), 14, false)
		"corrugated_metal":
			tex = _make_corrugated(Color(0.34, 0.37, 0.40), 18, false)
		"btr_camo":
			tex = _make_btr_camo()
		"btr_300":
			tex = _make_stencil_plate("300", Color(0.28, 0.33, 0.21), Color(0.92, 0.92, 0.88))
		"tigr_pixel":
			tex = _make_tigr_pixel_camo()
		"tigr_vz":
			tex = _make_stencil_plate("V/Z", Color(0.25, 0.30, 0.19), Color(0.92, 0.92, 0.90))
		"ural_camo":
			tex = _make_ural_camo()
		"ural_tarp":
			tex = _make_ural_tarp()
		"abrams_desert":
			tex = _make_abrams_desert()
		"tire_tread":
			tex = _make_tire_tread()
		"sign_ural":
			tex = _make_banner("УРАЛ АВТОЗАВОД", Color(0.11, 0.25, 0.46), Color(0.96, 0.97, 0.99))
		"sign_miass":
			tex = _make_banner("МИАСС", Color(0.15, 0.20, 0.28), Color(0.94, 0.95, 0.96))
		"sign_magazin":
			tex = _make_banner("ПРОДУКТЫ", Color(0.14, 0.35, 0.22), Color(0.98, 0.93, 0.72))
		"sign_kpp":
			tex = _make_banner("КПП №1", Color(0.46, 0.12, 0.10), Color(0.98, 0.95, 0.86))
		"sign_base_unit":
			tex = _make_banner("ВОЕННАЯ ЧАСТЬ", Color(0.20, 0.30, 0.20), Color(0.95, 0.94, 0.86))
		"sign_fuel":
			tex = _make_banner("ГСМ • ОГНЕОПАСНО", Color(0.55, 0.16, 0.12), Color(0.98, 0.94, 0.86))
		"sign_dk":
			tex = _make_banner("ДВОРЕЦ АВТОМОБИЛЕСТРОИТЕЛЕЙ", Color(0.72, 0.55, 0.38), Color(0.98, 0.94, 0.86))
		"sign_ural_plant":
			tex = _make_banner("УРАЛ АВТОМОБИЛЬНЫЙ ЗАВОД", Color(0.10, 0.28, 0.42), Color(0.97, 0.98, 1.0))
		"sign_zis_1944":
			tex = _make_banner("ЗИС-5В 8 ИЮЛЯ 1944", Color(0.16, 0.17, 0.18), Color(0.92, 0.88, 0.74))
		"sign_predzavodskaya":
			tex = _make_banner("ПРЕДЗАВОДСКАЯ ПЛОЩАДЬ", Color(0.13, 0.30, 0.24), Color(0.95, 0.96, 0.92))
		"sign_medeo":
			tex = _make_banner("МЕДЕО", Color(0.05, 0.22, 0.48), Color(0.75, 0.92, 1.0))
		"sign_mashgorodok":
			tex = _make_banner("МАШГОРОДОК", Color(0.10, 0.28, 0.34), Color(0.95, 0.97, 0.98))
		"sign_oktyabrya":
			tex = _make_banner("ПРОСПЕКТ ОКТЯБРЯ", Color(0.16, 0.20, 0.26), Color(0.94, 0.95, 0.96))
		"sign_magnit":
			tex = _make_banner("МАГНИТ", Color(0.72, 0.08, 0.10), Color(1.0, 0.98, 0.94))
		"sign_shop_produkty":
			tex = _make_shop_banner("ПРОДУКТЫ", Color(0.14, 0.35, 0.22), Color(0.98, 0.93, 0.72))
		"sign_shop_apteka":
			tex = _make_shop_banner("АПТЕКА", Color(0.10, 0.45, 0.30), Color(0.95, 1.0, 0.95))
		"sign_shop_cvety":
			tex = _make_shop_banner("ЦВЕТЫ", Color(0.45, 0.16, 0.30), Color(1.0, 0.90, 0.94))
		"sign_shop_mebel":
			tex = _make_shop_banner("МЕБЕЛЬ", Color(0.30, 0.20, 0.12), Color(0.96, 0.90, 0.78))
		"sign_shop_svyaz":
			tex = _make_shop_banner("СОТОВАЯ СВЯЗЬ", Color(0.08, 0.25, 0.50), Color(0.85, 0.93, 1.0))
		"sign_shop_hleb":
			tex = _make_shop_banner("ХЛЕБ", Color(0.55, 0.32, 0.10), Color(1.0, 0.95, 0.82))
		"win_dark_tex":
			tex = _make_window(0)
		"win_lit_tex":
			tex = _make_window(1)
		"win_curtain_tex":
			tex = _make_window(2)
		"win_tv_tex":
			tex = _make_window(3)
		"balcony_glaze":
			tex = _make_balcony_glaze()
		"balcony_rail":
			tex = _make_balcony_rail()
		"door_tex":
			tex = _make_door()
		"ac_tex":
			tex = _make_ac()
		"vitrine_tex":
			tex = _make_vitrine()
		"poster_tex":
			tex = _make_poster()
		"notice_tex":
			tex = _make_notice()
		"laundry_tex":
			tex = _make_laundry()
		"clock_dial":
			tex = _make_clock_dial()
		"heli_star":
			tex = _make_stencil_plate("★ 04", Color(0.27, 0.32, 0.23), Color(0.86, 0.22, 0.18))
		"blood_splatter":
			tex = _make_blood_splatter()
		"blob_shadow":
			tex = _make_blob_shadow()
		"track_mark":
			tex = _make_track_mark()
		_:
			tex = _make_noise_solid(Color(0.5, 0.5, 0.5), 64)
	if tex != null:
		var im := tex.get_image()
		if im != null and not im.has_mipmaps():
			im.generate_mipmaps()
			tex = ImageTexture.create_from_image(im)
	_cache[key] = tex
	return tex

static func make_material(tex_key: String, albedo_tint: Color = Color.WHITE, roughness: float = 0.82, metallic: float = 0.05, uv_scale: Vector2 = Vector2.ONE) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	if tex_key != "":
		mat.albedo_texture = get_texture(tex_key)
	mat.albedo_color = albedo_tint
	mat.roughness = roughness
	mat.metallic = metallic
	# All procedural textures carry mipmaps (see get_texture/_tex);
	# anisotropic filtering keeps facades/signs sharp at grazing angles.
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	mat.texture_repeat = true
	if uv_scale != Vector2.ONE:
		mat.uv1_scale = Vector3(uv_scale.x, uv_scale.y, 1.0)
	return mat

static func _hash2(x: int, y: int, seed_v: int = 17) -> float:
	var n: int = x * 374761393 + y * 668265263 + seed_v * 1442695041
	n = (n ^ (n >> 13)) * 1274126177
	n = n ^ (n >> 16)
	return float(n & 0x7FFF) / 32767.0

static func _smooth_noise(u: float, v: float, freq: float, seed_v: int) -> float:
	var fx := u * freq
	var fy := v * freq
	var x0 := int(floor(fx))
	var y0 := int(floor(fy))
	var tx := fx - float(x0)
	var ty := fy - float(y0)
	tx = tx * tx * (3.0 - 2.0 * tx)
	ty = ty * ty * (3.0 - 2.0 * ty)
	var a := _hash2(x0, y0, seed_v)
	var b := _hash2(x0 + 1, y0, seed_v)
	var c := _hash2(x0, y0 + 1, seed_v)
	var d := _hash2(x0 + 1, y0 + 1, seed_v)
	return lerp(lerp(a, b, tx), lerp(c, d, tx), ty)

static func _tex(img: Image) -> ImageTexture:
	if img.get_width() >= 64 and img.get_height() >= 64:
		img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

static func _make_asphalt(center_double: bool, dashed_center: bool, wet: bool = false) -> ImageTexture:
	var s := 512
	var data := PackedByteArray()
	data.resize(s * s * 3)
	var idx := 0
	for y in s:
		var v := float(y) / float(s)
		var tire_l := exp(-pow((v - 0.30) * 10.0, 2.0)) * 0.055 if (center_double or dashed_center) else 0.0
		var tire_r := exp(-pow((v - 0.70) * 10.0, 2.0)) * 0.055 if (center_double or dashed_center) else 0.0
		for x in s:
			var u := float(x) / float(s)
			var grit := (_hash2(x, y, 41) - 0.5) * 0.042
			var patch := _smooth_noise(u, v, 6.0, 12) * 0.045 + _smooth_noise(u, v, 17.0, 77) * 0.028
			var oil := 0.05 if _smooth_noise(u, v, 4.0, 123) > 0.62 else 0.0 # dark oil/grime stains
			var crack_v := absf(_smooth_noise(u, v, 10.0, 99) - 0.5)
			var crack := 0.032 if crack_v < 0.008 else 0.0
			var base := 0.175 + grit + patch - tire_l - tire_r - crack - oil
			if wet:
				base *= 0.72
			var r := clampf(base, 0.06, 0.92)
			var g := clampf(base + 0.004, 0.06, 0.92)
			var b := clampf(base + 0.010, 0.06, 0.94)
			if center_double:
				if (absf(v - 0.482) < 0.012) or (absf(v - 0.518) < 0.012):
					r = 0.88; g = 0.86; b = 0.78
			elif dashed_center:
				if absf(v - 0.5) < 0.015 and (x % 48) < 26:
					r = 0.85; g = 0.84; b = 0.76
			data[idx] = int(r * 255.0)
			data[idx + 1] = int(g * 255.0)
			data[idx + 2] = int(b * 255.0)
			idx += 3
	var img := Image.create_from_data(s, s, false, Image.FORMAT_RGB8, data)
	return _tex(img)

static func _make_parade_ground() -> ImageTexture:
	var s := 512
	var data := PackedByteArray()
	data.resize(s * s * 3)
	var idx := 0
	for y in s:
		var v := float(y) / float(s)
		for x in s:
			var u := float(x) / float(s)
			var grit := (_hash2(x, y, 47) - 0.5) * 0.055
			var patch := _smooth_noise(u, v, 8.0, 29) * 0.045
			var base := 0.23 + grit + patch
			var r := base
			var g := base + 0.003
			var b := base + 0.008
			var border_x := (absf(u - 0.035) < 0.012 or absf(u - 0.965) < 0.012) and v > 0.035 and v < 0.965
			var border_y := (absf(v - 0.045) < 0.012 or absf(v - 0.955) < 0.012) and u > 0.035 and u < 0.965
			var lane_line := false
			for ly in [0.27, 0.50, 0.73]:
				if absf(v - float(ly)) < 0.008 and u > 0.06 and u < 0.94 and ((x % 24) < 16):
					lane_line = true
			var cross_dash := (absf(u - 0.50) < 0.007 and v > 0.06 and v < 0.94 and ((y % 22) < 14))
			if border_x or border_y or lane_line or cross_dash:
				var wear := 0.82 - _hash2(x, y, 81) * 0.14
				r = wear; g = wear; b = wear * 0.97
			data[idx] = int(clampf(r, 0.04, 0.95) * 255.0)
			data[idx + 1] = int(clampf(g, 0.04, 0.95) * 255.0)
			data[idx + 2] = int(clampf(b, 0.04, 0.95) * 255.0)
			idx += 3
	return _tex(Image.create_from_data(s, s, false, Image.FORMAT_RGB8, data))

static func _make_helipad_pad() -> ImageTexture:
	var s := 512
	var data := PackedByteArray()
	data.resize(s * s * 3)
	var idx := 0
	for y in s:
		var v := float(y) / float(s)
		for x in s:
			var u := float(x) / float(s)
			var seam := (x % 64 <= 1) or (y % 64 <= 1)
			var n := (_hash2(x, y, 63) - 0.5) * 0.055
			var patch := _smooth_noise(u, v, 9.0, 17) * 0.05
			var c := (0.28 if seam else 0.42) + n * 0.7 + patch * 0.6
			var r := c; var g := c; var b := c + 0.01
			var dx := u - 0.5
			var dy := v - 0.5
			var dist := sqrt(dx * dx + dy * dy)
			var in_ring := absf(dist - 0.36) < 0.026
			var in_h := (absf(dy) < 0.16 and (absf(dx - 0.085) < 0.022 or absf(dx + 0.085) < 0.022)) or (absf(dy) < 0.022 and absf(dx) < 0.095)
			var edge_mark := (u < 0.04 or u > 0.96 or v < 0.04 or v > 0.96) and (((x + y) / 16) % 2 == 0)
			if in_ring or in_h:
				r = 0.88; g = 0.72; b = 0.22
			elif edge_mark:
				r = 0.84; g = 0.70; b = 0.26
			data[idx] = int(clampf(r, 0.06, 0.96) * 255.0)
			data[idx + 1] = int(clampf(g, 0.06, 0.96) * 255.0)
			data[idx + 2] = int(clampf(b, 0.06, 0.96) * 255.0)
			idx += 3
	return _tex(Image.create_from_data(s, s, false, Image.FORMAT_RGB8, data))

static func _make_po2_fence() -> ImageTexture:
	var s := 256
	var data := PackedByteArray()
	data.resize(s * s * 3)
	var idx := 0
	for y in s:
		var v := float(y) / float(s)
		for x in s:
			var u := float(x) / float(s)
			var n := (_hash2(x, y, 123) - 0.5) * 0.05
			var grime := (1.0 - smoothstep(0.0, 0.22, 1.0 - v)) * -0.10
			var c := 0.58 + n + grime
			# Frame border
			if u < 0.06 or u > 0.94 or v < 0.08 or v > 0.90:
				c += 0.06
			else:
				# Classic Russian PO-2 diamond grid (4 cols x 2 rows)
				var gx := fmod((u - 0.06) / 0.88 * 4.0, 1.0) - 0.5
				var gy := fmod((v - 0.08) / 0.82 * 2.0, 1.0) - 0.5
				var diamond := absf(gx) + absf(gy)
				if diamond < 0.42:
					# Raised bevel inside diamond
					var bevel := (gx + gy) * -0.10
					c += 0.07 + bevel
				else:
					c -= 0.11
			data[idx] = int(clampf(c, 0.10, 0.92) * 255.0)
			data[idx + 1] = int(clampf(c, 0.10, 0.92) * 255.0)
			data[idx + 2] = int(clampf(c + 0.01, 0.10, 0.92) * 255.0)
			idx += 3
	return _tex(Image.create_from_data(s, s, false, Image.FORMAT_RGB8, data))

static func _make_sandbag_wall() -> ImageTexture:
	var s := 256
	var data := PackedByteArray()
	data.resize(s * s * 3)
	var idx := 0
	for y in s:
		var row := int(y / 16)
		var off := 16 if (row % 2 == 1) else 0
		var ry := float(y % 16) / 16.0
		for x in s:
			var rx := float((x + off) % 32) / 32.0
			var seam_y := sin(ry * PI)
			var seam_x := sin(rx * PI)
			var pillow := pow(seam_y * seam_x, 0.45)
			var weave := (_hash2(x, y, 71) - 0.5) * 0.06
			var k := 0.24 + pillow * 0.42 + weave
			data[idx] = int(clampf(k * 1.02, 0.08, 0.92) * 255.0)
			data[idx + 1] = int(clampf(k * 0.91, 0.08, 0.88) * 255.0)
			data[idx + 2] = int(clampf(k * 0.67, 0.06, 0.78) * 255.0)
			idx += 3
	return _tex(Image.create_from_data(s, s, false, Image.FORMAT_RGB8, data))

static func _make_crosswalk() -> ImageTexture:
	var s := 64
	var data := PackedByteArray()
	data.resize(s * s * 3)
	var idx := 0
	for y in s:
		var stripe := (y % 16) < 8
		for x in s:
			var grit := _hash2(x, y, 7) * 0.05
			var v := (0.86 - grit) if stripe else (0.19 + grit)
			data[idx] = int(v * 255.0)
			data[idx + 1] = int((v * 0.98) * 255.0)
			data[idx + 2] = int((v * 0.93) * 255.0)
			idx += 3
	return _tex(Image.create_from_data(s, s, false, Image.FORMAT_RGB8, data))

static func _make_sidewalk() -> ImageTexture:
	var s := 256
	var data := PackedByteArray()
	data.resize(s * s * 3)
	var idx := 0
	for y in s:
		for x in s:
			var seam := (x % 32 == 0) or (y % 32 == 0)
			var n := _hash2(x, y, 5) * 0.06
			var c := (0.26 if seam else 0.39) + n * 0.8
			data[idx] = int(c * 255.0)
			data[idx + 1] = int(c * 255.0)
			data[idx + 2] = int((c + 0.01) * 255.0)
			idx += 3
	return _tex(Image.create_from_data(s, s, false, Image.FORMAT_RGB8, data))

static func _make_grass() -> ImageTexture:
	var s := 512
	var data := PackedByteArray()
	data.resize(s * s * 3)
	var idx := 0
	for y in s:
		var v := float(y) / float(s)
		for x in s:
			var u := float(x) / float(s)
			var f1 := _smooth_noise(u, v, 6.0, 21)
			var f2 := _smooth_noise(u, v, 18.0, 55)
			var f3 := (_hash2(x, y, 22) - 0.5) * 0.08
			var dry := _smooth_noise(u, v, 5.0, 87) # scorched/dry patches
			var g := clampf(0.21 + f1 * 0.10 + f2 * 0.05 + f3 - dry * 0.03, 0.10, 0.40)
			var r := clampf(0.20 + f1 * 0.08 + f2 * 0.04 + f3 * 0.8 + dry * 0.05, 0.08, 0.38)
			var b := clampf(0.11 + f1 * 0.04 + f3 * 0.4, 0.05, 0.22)
			data[idx] = int(r * 255.0)
			data[idx + 1] = int(g * 255.0)
			data[idx + 2] = int(b * 255.0)
			idx += 3
	return _tex(Image.create_from_data(s, s, false, Image.FORMAT_RGB8, data))

static func _make_dirt() -> ImageTexture:
	var s := 512
	var data := PackedByteArray()
	data.resize(s * s * 3)
	var idx := 0
	for y in s:
		var v := float(y) / float(s)
		var rut := (exp(-pow((v - 0.32) * 8.0, 2.0)) + exp(-pow((v - 0.68) * 8.0, 2.0))) * 0.09
		for x in s:
			var u := float(x) / float(s)
			var n := _smooth_noise(u, v, 9.0, 31) * 0.11 + (_hash2(x, y, 32) - 0.5) * 0.06
			var r := clampf(0.30 + n - rut, 0.10, 0.52)
			var g := clampf(0.24 + n * 0.85 - rut * 0.9, 0.08, 0.44)
			var b := clampf(0.16 + n * 0.65 - rut * 0.7, 0.05, 0.32)
			data[idx] = int(r * 255.0)
			data[idx + 1] = int(g * 255.0)
			data[idx + 2] = int(b * 255.0)
			idx += 3
	return _tex(Image.create_from_data(s, s, false, Image.FORMAT_RGB8, data))

static func _make_water() -> ImageTexture:
	var s := 64
	var data := PackedByteArray()
	data.resize(s * s * 3)
	var idx := 0
	for y in s:
		for x in s:
			var ripple := sin(float(x) * 0.35 + float(y) * 0.18) * 0.03 + _hash2(x, y, 88) * 0.025
			data[idx] = int(clampf(0.10 + ripple, 0.04, 0.28) * 255.0)
			data[idx + 1] = int(clampf(0.22 + ripple, 0.08, 0.42) * 255.0)
			data[idx + 2] = int(clampf(0.26 + ripple, 0.10, 0.46) * 255.0)
			idx += 3
	return _tex(Image.create_from_data(s, s, false, Image.FORMAT_RGB8, data))

static func _make_brick(col: Color, mortar: Color) -> ImageTexture:
	var s := 512
	var data := PackedByteArray()
	data.resize(s * s * 3)
	var idx := 0
	for y in s:
		var row := int(y / 16)
		var off := 16 if (row % 2 == 1) else 0
		var y_seam := (y % 16 <= 1)
		for x in s:
			var col_b := int((x + off) / 32)
			var x_seam := ((x + off) % 32 <= 1)
			var per_brick := (_hash2(col_b, row, 31) - 0.5) * 0.16
			var grime := (_smooth_noise(float(x) / s, float(y) / s, 5.0, 91) - 0.5) * 0.13
			var streak := 0.0
			var sx := int(x / 37)
			if _hash2(sx, 7, 43) > 0.72:
				streak = -0.10 * (1.0 - absf(float(x % 37) - 18.0) / 18.0) * (0.4 + 0.6 * float(y) / s)
			var n := (_hash2(x, y, 11) - 0.5) * 0.07
			var c := mortar if (x_seam or y_seam) else Color(col.r + per_brick, col.g + per_brick * 0.72, col.b + per_brick * 0.5)
			if not (x_seam or y_seam) and _hash2(col_b, row, 77) > 0.93:
				c = c.darkened(0.35) # burnt / missing brick
			var k := n + grime + streak
			data[idx] = int(clampf(c.r + k, 0.04, 0.96) * 255.0)
			data[idx + 1] = int(clampf(c.g + k * 0.9, 0.04, 0.96) * 255.0)
			data[idx + 2] = int(clampf(c.b + k * 0.8, 0.04, 0.96) * 255.0)
			idx += 3
	return _tex(Image.create_from_data(s, s, false, Image.FORMAT_RGB8, data))

static func _make_soviet_panel(col: Color) -> ImageTexture:
	# Detailed panel facade at 1024px (mipmapped): panel joints with
	# highlight, small-tile facing grid, per-panel tint, rain streaks,
	# rust weeps, cracks, soot and patched spots. No baked windows.
	var s := 1024
	var data := PackedByteArray()
	data.resize(s * s * 3)
	var idx := 0
	for y in s:
		var py := int(y / 256)
		for x in s:
			var px := int(x / 256)
			var seam_x := (x % 256 <= 4)
			var seam_y := (y % 256 <= 4)
			var hi_x := (x % 256 == 5)
			var hi_y := (y % 256 == 5)
			var panel_tint := (_hash2(px, py, 23) - 0.5) * 0.09
			var grime := (_smooth_noise(float(x) / s, float(y) / s, 6.0, 67) - 0.5) * 0.11
			var streak := 0.0
			var sx := int(x / 106)
			if _hash2(sx, py, 41) > 0.62:
				var local := float(y % 256) / 256.0
				streak = -0.13 * (1.0 - absf(float(x % 106) - 52.0) / 52.0) * local
			var rust := 0.0
			if _hash2(px, py, 59) > 0.78 and y % 256 > 140 and abs(x % 256 - 128) < 14:
				rust = 0.16 * float(y % 256 - 140) / 116.0
			var crack := 0.0
			var cx := int(_hash2(px, py, 71) * 256.0)
			if abs(x % 256 - cx - int(sin(float(y) * 0.11 + float(px)) * 3.0)) <= 0 and _hash2(px, py, 71) > 0.55:
				crack = -0.16
			var patch := 0.0
			if _hash2(px, py, 83) > 0.86 and x % 256 > 60 and x % 256 < 184 and y % 256 > 80 and y % 256 < 192:
				patch = 0.07
			var n := (_hash2(x, y, 54) - 0.5) * 0.055
			# Small ceramic tile facing (16px tiles) with per-tile tint.
			var tile := (_hash2(int(x / 16), int(y / 16), 91) - 0.5) * 0.045
			if x % 16 == 0 or y % 16 == 0:
				tile -= 0.035
			n += tile
			var k := panel_tint + grime + streak + crack + patch + n
			if seam_x or seam_y:
				k -= 0.20
			elif hi_x or hi_y:
				k += 0.05
			data[idx] = int(clampf(col.r + k + rust, 0.05, 0.96) * 255.0)
			data[idx + 1] = int(clampf(col.g + k + rust * 0.45, 0.05, 0.96) * 255.0)
			data[idx + 2] = int(clampf(col.b + k, 0.05, 0.96) * 255.0)
			idx += 3
	return _tex(Image.create_from_data(s, s, false, Image.FORMAT_RGB8, data))

static func _make_wood_log(dark: bool = false) -> ImageTexture:
	# 512px log-wall atlas (was 64px mush): 16 horizontal logs per
	# tile, per-log tint, staggered butt joints, grain streaks, knots,
	# AO shadow under each log and a top highlight -- at the triplanar
	# 0.30 scale one tile covers 3.3 m, so a log reads ~0.21 m.
	var s := 512
	var log_h := 32
	var data := PackedByteArray()
	data.resize(s * s * 3)
	var idx := 0
	var base_col := Color(0.34, 0.22, 0.13) if dark else Color(0.46, 0.32, 0.19)
	for y in s:
		var row := int(y / log_h)
		var ly := float(y % log_h) / float(log_h) # 0 top .. 1 bottom
		var curve := sin(ly * PI) # round-log shading
		var seam := ly > 0.90
		var ao := -0.16 * smoothstep(0.72, 1.0, ly) + 0.05 * smoothstep(0.25, 0.0, ly)
		var row_tint := (_hash2(row, 7, 61) - 0.5) * 0.10
		var joint_x := int(_hash2(row, 13, 77) * float(s))
		for x in s:
			var u := float(x) / float(s)
			var grain := (_smooth_noise(u, float(row) * 0.37, 22.0, 61) - 0.5) * 0.07 \
				+ (_hash2(x, y, 97) - 0.5) * 0.035
			var streak := (_smooth_noise(u * 3.0, float(y) / float(s), 9.0, 43) - 0.5) * 0.05
			var c := base_col
			var k := curve * 0.10 + ao + row_tint + grain + streak
			if seam:
				c = Color(0.16, 0.10, 0.06)
				k = grain * 0.5
			# Butt joint: dark vertical cut + pale end grain beside it.
			var jdx := absi(x - joint_x)
			if jdx <= 1:
				k -= 0.22
			elif jdx <= 5:
				k += 0.06
			# Occasional knot.
			var kx := int(_hash2(row, 29, 31) * float(s))
			var kdx := float(x - kx)
			var kdy := (ly - 0.5) * float(log_h)
			if kdx * kdx + kdy * kdy < 30.0:
				k -= 0.20 * (1.0 - (kdx * kdx + kdy * kdy) / 30.0)
			data[idx] = int(clampf(c.r + k, 0.04, 0.92) * 255.0)
			data[idx + 1] = int(clampf(c.g + k * 0.82, 0.04, 0.92) * 255.0)
			data[idx + 2] = int(clampf(c.b + k * 0.62, 0.04, 0.92) * 255.0)
			idx += 3
	return _tex(Image.create_from_data(s, s, false, Image.FORMAT_RGB8, data))

static func _make_corrugated(col: Color, ribs: int, rusty: bool = false) -> ImageTexture:
	# 512px roof/metal atlas: rib shading with AO in the valleys,
	# sheet seams both ways with screw dots, grime streaks running
	# down-slope, rust patches on the rusty variant.
	var s := 512
	var data := PackedByteArray()
	data.resize(s * s * 3)
	var idx := 0
	for y in s:
		var v := float(y) / float(s)
		var sheet_seam_y := (y % 128 <= 1)
		for x in s:
			var u := float(x) / float(s)
			var phase := u * TAU * float(ribs)
			var wave := sin(phase) * 0.052
			var valley_ao := -0.07 * pow(0.5 - 0.5 * sin(phase), 2.0)
			var n := (_hash2(x, y, 71) - 0.5) * 0.04
			var grime := (_smooth_noise(u * 6.0, v, 7.0, 53) - 0.5) * 0.05
			var r := col.r + wave + valley_ao + n + grime
			var g := col.g + wave + valley_ao + n + grime
			var b := col.b + wave + valley_ao + n + grime
			if rusty:
				var r_patch := _smooth_noise(u, v, 5.5, 19) * _smooth_noise(u, v, 11.0, 83)
				if r_patch > 0.24:
					var rt := clampf((r_patch - 0.24) * 3.4, 0.0, 0.85)
					r = lerp(r, 0.44 + wave * 0.5, rt)
					g = lerp(g, 0.23 + wave * 0.4, rt)
					b = lerp(b, 0.14 + wave * 0.3, rt)
			if sheet_seam_y or x % 170 <= 1:
				r -= 0.10; g -= 0.10; b -= 0.10
			# Screw dots along horizontal seams.
			if y % 128 >= 5 and y % 128 <= 7 and x % 64 >= 30 and x % 64 <= 32:
				r -= 0.14; g -= 0.14; b -= 0.14
			data[idx] = int(clampf(r, 0.04, 0.95) * 255.0)
			data[idx + 1] = int(clampf(g, 0.04, 0.95) * 255.0)
			data[idx + 2] = int(clampf(b, 0.04, 0.95) * 255.0)
			idx += 3
	return _tex(Image.create_from_data(s, s, false, Image.FORMAT_RGB8, data))

static func _make_btr_camo() -> ImageTexture:
	var s := 256
	var data := PackedByteArray()
	data.resize(s * s * 3)
	var olive := Color(0.28, 0.33, 0.20)
	var tan_c := Color(0.57, 0.52, 0.39)
	var dark_c := Color(0.14, 0.16, 0.14)
	var idx := 0
	for y in s:
		var v := float(y) / float(s)
		for x in s:
			var u := float(x) / float(s)
			var n1 := _smooth_noise(u, v, 5.5, 101)
			var n2 := _smooth_noise(u, v, 7.5, 202)
			var col := olive
			if n1 > 0.60:
				col = tan_c
			elif n2 < 0.34:
				col = dark_c
			var seam := -0.05 if (x % 32 == 0 or y % 32 == 0) else 0.0
			var grain := (_hash2(x, y, 109) - 0.5) * 0.035
			data[idx] = int(clampf(col.r + seam + grain, 0.04, 0.92) * 255.0)
			data[idx + 1] = int(clampf(col.g + seam + grain, 0.04, 0.92) * 255.0)
			data[idx + 2] = int(clampf(col.b + seam + grain, 0.04, 0.92) * 255.0)
			idx += 3
	return _tex(Image.create_from_data(s, s, false, Image.FORMAT_RGB8, data))

static func _make_tigr_pixel_camo() -> ImageTexture:
	var s := 256
	var data := PackedByteArray()
	data.resize(s * s * 3)
	var olive := Color(0.27, 0.32, 0.20)
	var light_g := Color(0.42, 0.45, 0.31)
	var dark_g := Color(0.15, 0.18, 0.12)
	var tan_c := Color(0.51, 0.46, 0.32)
	var idx := 0
	for y in s:
		var qy := int(y / 4)
		for x in s:
			var qx := int(x / 4)
			var h := _hash2(qx, qy, 303)
			var col := olive
			if h > 0.78:
				col = tan_c
			elif h > 0.56:
				col = light_g
			elif h < 0.24:
				col = dark_g
			var dirt := float(y) / float(s) * 0.04
			data[idx] = int(clampf(col.r + dirt * 0.8, 0.04, 0.9) * 255.0)
			data[idx + 1] = int(clampf(col.g + dirt * 0.5, 0.04, 0.9) * 255.0)
			data[idx + 2] = int(clampf(col.b + dirt * 0.3, 0.04, 0.9) * 255.0)
			idx += 3
	return _tex(Image.create_from_data(s, s, false, Image.FORMAT_RGB8, data))

static func _make_ural_camo() -> ImageTexture:
	var s := 64
	var data := PackedByteArray()
	data.resize(s * s * 3)
	var olive := Color(0.28, 0.35, 0.21)
	var mud := Color(0.39, 0.34, 0.22)
	var idx := 0
	for y in s:
		for x in s:
			var n := _smooth_noise(float(x) / 64.0, float(y) / 64.0, 4.5, 405)
			var c := mud if n > 0.58 else olive
			var g := (_hash2(x, y, 409) - 0.5) * 0.04
			data[idx] = int(clampf(c.r + g, 0.05, 0.9) * 255.0)
			data[idx + 1] = int(clampf(c.g + g, 0.05, 0.9) * 255.0)
			data[idx + 2] = int(clampf(c.b + g, 0.05, 0.9) * 255.0)
			idx += 3
	return _tex(Image.create_from_data(s, s, false, Image.FORMAT_RGB8, data))

static func _make_ural_tarp() -> ImageTexture:
	var s := 64
	var data := PackedByteArray()
	data.resize(s * s * 3)
	var idx := 0
	for y in s:
		var rib := sin(float(y) / 64.0 * TAU * 6.0) * 0.05
		for x in s:
			var n := _smooth_noise(float(x) / 64.0, float(y) / 64.0, 5.0, 512) * 0.07
			var base := Color(0.45, 0.44, 0.31)
			data[idx] = int(clampf(base.r + rib + n, 0.1, 0.9) * 255.0)
			data[idx + 1] = int(clampf(base.g + rib + n, 0.1, 0.9) * 255.0)
			data[idx + 2] = int(clampf(base.b + rib * 0.8 + n, 0.1, 0.9) * 255.0)
			idx += 3
	return _tex(Image.create_from_data(s, s, false, Image.FORMAT_RGB8, data))

static func _make_abrams_desert() -> ImageTexture:
	var s := 64
	var data := PackedByteArray()
	data.resize(s * s * 3)
	var idx := 0
	for y in s:
		for x in s:
			var seam := -0.05 if (x % 32 == 0 or y % 32 == 0) else 0.0
			var n := (_hash2(x, y, 701) - 0.5) * 0.04
			var c := Color(0.76, 0.65, 0.48)
			data[idx] = int(clampf(c.r + seam + n, 0.1, 0.95) * 255.0)
			data[idx + 1] = int(clampf(c.g + seam + n, 0.1, 0.95) * 255.0)
			data[idx + 2] = int(clampf(c.b + seam + n, 0.1, 0.95) * 255.0)
			idx += 3
	return _tex(Image.create_from_data(s, s, false, Image.FORMAT_RGB8, data))

static func _make_tire_tread() -> ImageTexture:
	var s := 64
	var data := PackedByteArray()
	data.resize(s * s * 3)
	var idx := 0
	for y in s:
		for x in s:
			var lug := ((x + y) % 10 < 5) and (x < 30 or x > 34)
			var base := 0.14 if lug else 0.08
			var dirt := _hash2(x, y, 811) * 0.04
			data[idx] = int((base + dirt * 0.8) * 255.0)
			data[idx + 1] = int((base + dirt * 0.7) * 255.0)
			data[idx + 2] = int((base + dirt * 0.5) * 255.0)
			idx += 3
	return _tex(Image.create_from_data(s, s, false, Image.FORMAT_RGB8, data))

static func _make_noise_solid(col: Color, s: int) -> ImageTexture:
	var data := PackedByteArray()
	data.resize(s * s * 3)
	var idx := 0
	for y in s:
		for x in s:
			var n := (_hash2(x, y, 9) - 0.5) * 0.06
			data[idx] = int(clampf(col.r + n, 0.0, 1.0) * 255.0)
			data[idx + 1] = int(clampf(col.g + n, 0.0, 1.0) * 255.0)
			data[idx + 2] = int(clampf(col.b + n, 0.0, 1.0) * 255.0)
			idx += 3
	return _tex(Image.create_from_data(s, s, false, Image.FORMAT_RGB8, data))

static func _make_blood_splatter() -> ImageTexture:
	var s := 48
	var data := PackedByteArray()
	data.resize(s * s * 4)
	var idx := 0
	for y in s:
		var dy := (float(y) / float(s) - 0.5) * 2.0
		for x in s:
			var dx := (float(x) / float(s) - 0.5) * 2.0
			var dist := sqrt(dx * dx + dy * dy)
			var ang := atan2(dy, dx)
			var blob := 0.55 + 0.25 * sin(ang * 5.0) + 0.16 * _hash2(x, y, 912)
			var alpha := clampf((blob - dist) * 3.0, 0.0, 0.92)
			data[idx] = 115
			data[idx + 1] = 14
			data[idx + 2] = 16
			data[idx + 3] = int(alpha * 255.0)
			idx += 4
	return ImageTexture.create_from_image(Image.create_from_data(s, s, false, Image.FORMAT_RGBA8, data))

static func _make_blob_shadow() -> ImageTexture:
	# Soft radial falloff so contact shadows read as an ellipse, not a
	# hard-edged square plane (the previous untextured blob quad).
	var s := 256
	var data := PackedByteArray()
	data.resize(s * s * 4)
	var idx := 0
	for y in s:
		var dy := (float(y) / float(s - 1) - 0.5) * 2.0
		for x in s:
			var dx := (float(x) / float(s - 1) - 0.5) * 2.0
			var d := sqrt(dx * dx + dy * dy)
			var a := clampf(1.0 - d, 0.0, 1.0)
			a = a * a * (3.0 - 2.0 * a)
			data[idx] = 8
			data[idx + 1] = 10
			data[idx + 2] = 14
			data[idx + 3] = int(a * 255.0)
			idx += 4
	return ImageTexture.create_from_image(Image.create_from_data(s, s, false, Image.FORMAT_RGBA8, data))

static func _make_track_mark() -> ImageTexture:
	# One tyre-print segment: tread lugs with feathered edges on every side,
	# so overlapping segments blend instead of showing hard box edges.
	var w := 64
	var h := 96
	var data := PackedByteArray()
	data.resize(w * h * 4)
	var idx := 0
	for y in h:
		var v := float(y) / float(h - 1)
		var edge_y := clampf(minf(v, 1.0 - v) * 5.0, 0.0, 1.0)
		for x in w:
			var u := float(x) / float(w - 1)
			var edge_x := clampf(minf(u, 1.0 - u) * 4.0, 0.0, 1.0)
			var lug := 1.0 if ((x + y) % 14 < 7) else 0.45
			var centre := 0.55 if (u > 0.42 and u < 0.58) else 1.0
			var a := edge_x * edge_y * lug * centre
			data[idx] = 18
			data[idx + 1] = 17
			data[idx + 2] = 15
			data[idx + 3] = int(clampf(a, 0.0, 1.0) * 255.0)
			idx += 4
	return _tex(Image.create_from_data(w, h, false, Image.FORMAT_RGBA8, data))

static func _make_clock_dial() -> ImageTexture:
	var s := 96
	var img := Image.create(s, s, false, Image.FORMAT_RGB8)
	img.fill(Color(0.95, 0.93, 0.87))
	var c := s / 2
	for y in s:
		for x in s:
			var dx := float(x - c)
			var dy := float(y - c)
			var r := sqrt(dx * dx + dy * dy)
			if r > 42.0 and r < 46.0:
				img.set_pixel(x, y, Color(0.14, 0.16, 0.20))
	for i in 12:
		var a := float(i) * TAU / 12.0
		for t in range(30, 40):
			var px := int(c + cos(a) * t)
			var py := int(c + sin(a) * t)
			img.set_pixel(clampi(px, 0, s - 1), clampi(py, 0, s - 1), Color(0.12, 0.12, 0.15))
	for t in 28:
		img.set_pixel(c, clampi(c - t, 0, s - 1), Color(0.10, 0.10, 0.12))
	for t in 20:
		img.set_pixel(clampi(c + t, 0, s - 1), clampi(c - int(t * 0.4), 0, s - 1), Color(0.12, 0.12, 0.14))
	return _tex(img)


static func _rect(img: Image, x: int, y: int, w: int, h: int, col: Color) -> void:
	img.fill_rect(Rect2i(x, y, w, h), col)

static func _make_window(kind: int) -> ImageTexture:
	# 256px window with frame, mullions, sill shadow and an interior:
	# 0 dark glass, 1 warm lit room, 2 curtains, 3 lit room with TV glow.
	var s := 256
	var img := Image.create(s, s, false, Image.FORMAT_RGB8)
	var frame := Color(0.78, 0.76, 0.70)
	img.fill(frame)
	_rect(img, 14, 14, s - 28, s - 28, Color(0.16, 0.15, 0.14))
	var glass := Color(0.10, 0.15, 0.20)
	if kind == 1 or kind == 3:
		glass = Color(0.98, 0.72, 0.34)
	elif kind == 2:
		glass = Color(0.55, 0.52, 0.44)
	_rect(img, 22, 22, s - 44, s - 44, glass)
	for y in range(22, s - 22):
		for x in range(22, s - 22):
			var n := (_hash2(x, y, 37 + kind) - 0.5) * 0.05
			var c := img.get_pixel(x, y)
			# Diagonal sky reflection on dark glass.
			if kind == 0 and abs(x - y - 40) < 26:
				n += 0.10
			img.set_pixel(x, y, Color(clampf(c.r + n, 0, 1), clampf(c.g + n, 0, 1), clampf(c.b + n, 0, 1)))
	if kind == 1 or kind == 3:
		# Interior: ceiling lamp glow, plant silhouette, picture frame.
		_rect(img, 108, 30, 40, 14, Color(1.0, 0.92, 0.66))
		_rect(img, 34, 150, 52, 62, Color(0.36, 0.22, 0.12))
		_rect(img, 40, 156, 40, 50, Color(0.55, 0.38, 0.22))
		for i in 26:
			var px := 196 + int(_hash2(i, 3, 51) * 34.0) - 17
			var py := 168 + int(_hash2(i, 7, 53) * 44.0)
			_rect(img, px, py, 5, 16, Color(0.16, 0.30, 0.14))
		_rect(img, 202, 212, 22, 20, Color(0.45, 0.24, 0.14))
	if kind == 3:
		_rect(img, 92, 128, 72, 48, Color(0.35, 0.55, 0.85))
		_rect(img, 98, 134, 60, 36, Color(0.55, 0.75, 0.98))
	if kind == 2:
		for x in range(22, s - 22, 14):
			_rect(img, x, 22, 6, s - 44, Color(0.66, 0.62, 0.52))
		_rect(img, 22, 22, s - 44, 26, Color(0.72, 0.68, 0.58))
	# Mullions: centre vertical + transom, white PVC/wood frame.
	_rect(img, 122, 14, 12, s - 28, frame)
	_rect(img, 14, 74, s - 28, 10, frame)
	_rect(img, 14, s - 24, s - 28, 10, Color(0.62, 0.60, 0.55))
	return _tex(img)

static func _make_balcony_glaze() -> ImageTexture:
	var img := Image.create(256, 192, false, Image.FORMAT_RGB8)
	img.fill(Color(0.72, 0.74, 0.72))
	for i in 4:
		var x := 10 + i * 62
		_rect(img, x, 12, 52, 128, Color(0.34, 0.46, 0.54))
		_rect(img, x + 6, 18, 18, 116, Color(0.48, 0.60, 0.68))
	_rect(img, 0, 148, 256, 44, Color(0.52, 0.50, 0.46))
	for x in range(0, 256, 32):
		_rect(img, x, 148, 3, 44, Color(0.40, 0.38, 0.35))
	return _tex(img)

static func _make_balcony_rail() -> ImageTexture:
	var img := Image.create(256, 128, false, Image.FORMAT_RGB8)
	img.fill(Color(0.46, 0.44, 0.40))
	for x in range(6, 256, 18):
		_rect(img, x, 10, 5, 108, Color(0.24, 0.26, 0.28))
	_rect(img, 0, 0, 256, 12, Color(0.30, 0.32, 0.34))
	_rect(img, 0, 112, 256, 16, Color(0.36, 0.34, 0.31))
	return _tex(img)

static func _make_door() -> ImageTexture:
	var img := Image.create(128, 256, false, Image.FORMAT_RGB8)
	img.fill(Color(0.14, 0.26, 0.28))
	for y in range(16, 240, 36):
		_rect(img, 14, y, 100, 26, Color(0.18, 0.32, 0.34))
	_rect(img, 20, 24, 88, 44, Color(0.30, 0.42, 0.48))
	_rect(img, 102, 124, 8, 34, Color(0.75, 0.76, 0.74))
	_rect(img, 34, 196, 60, 34, Color(0.82, 0.80, 0.72))
	return _tex(img)

static func _make_ac() -> ImageTexture:
	var img := Image.create(128, 96, false, Image.FORMAT_RGB8)
	img.fill(Color(0.82, 0.84, 0.85))
	for y in range(12, 84, 9):
		_rect(img, 12, y, 72, 4, Color(0.45, 0.47, 0.48))
	for i in 7:
		_rect(img, 92 + i * 4, 14 + i * 8, 26 - i * 2, 5, Color(0.55, 0.57, 0.58))
	_rect(img, 0, 88, 128, 8, Color(0.60, 0.62, 0.63))
	return _tex(img)

static func _make_vitrine() -> ImageTexture:
	var img := Image.create(256, 192, false, Image.FORMAT_RGB8)
	img.fill(Color(0.92, 0.62, 0.30))
	_rect(img, 12, 12, 232, 168, Color(0.98, 0.74, 0.40))
	for shelf in 3:
		var y := 58 + shelf * 44
		_rect(img, 20, y, 216, 7, Color(0.55, 0.36, 0.18))
		for i in 9:
			var cols := [Color(0.75, 0.25, 0.18), Color(0.25, 0.50, 0.28), Color(0.25, 0.38, 0.70), Color(0.92, 0.85, 0.60)]
			_rect(img, 28 + i * 24, y - 30, 16, 30, cols[(i + shelf) % 4])
	_rect(img, 122, 0, 12, 192, Color(0.42, 0.30, 0.18))
	return _tex(img)

static func _make_poster() -> ImageTexture:
	var img := Image.create(128, 192, false, Image.FORMAT_RGB8)
	img.fill(Color(0.88, 0.84, 0.72))
	_rect(img, 10, 10, 108, 58, Color(0.70, 0.20, 0.16))
	_rect(img, 18, 82, 92, 10, Color(0.25, 0.25, 0.28))
	_rect(img, 18, 102, 76, 8, Color(0.45, 0.45, 0.48))
	_rect(img, 18, 120, 88, 8, Color(0.45, 0.45, 0.48))
	_rect(img, 34, 142, 60, 34, Color(0.20, 0.38, 0.55))
	return _tex(img)

static func _make_notice() -> ImageTexture:
	var img := Image.create(128, 160, false, Image.FORMAT_RGB8)
	img.fill(Color(0.30, 0.34, 0.36))
	for i in 6:
		_rect(img, 12 + (i % 2) * 56, 12 + (i / 2) * 48, 46, 38, Color(0.90, 0.88, 0.80))
	return _tex(img)

static func _make_laundry() -> ImageTexture:
	var img := Image.create(192, 128, false, Image.FORMAT_RGB8)
	img.fill(Color(0.55, 0.62, 0.68))
	var cols := [Color(0.92, 0.90, 0.86), Color(0.72, 0.30, 0.28), Color(0.30, 0.48, 0.72), Color(0.92, 0.78, 0.42)]
	for i in 4:
		_rect(img, 8 + i * 46, 14, 38, 78 + (i % 2) * 22, cols[i])
	_rect(img, 0, 8, 192, 5, Color(0.25, 0.26, 0.28))
	return _tex(img)

# Retail sign atlas: 2 cols x 4 rows of 512x128 cells in a 1024x512
# mipmapped texture. All names invented in the spirit of street signs;
# no real brand logos/trademarks. Cell index = category (see
# PanelkiGenerator.SHOP_CATEGORIES); swap a cell to rebrand a slot.
const SIGN_CELLS := [
	["ПРОДУКТЫ", Color(0.13, 0.38, 0.22), Color(0.98, 0.94, 0.74)],
	["АПТЕКА 24", Color(0.08, 0.46, 0.34), Color(0.96, 1.0, 0.96)],
	["ПВЗ ВЫДАЧА", Color(0.36, 0.16, 0.52), Color(0.96, 0.92, 1.0)],
	["ПЕКАРНЯ", Color(0.62, 0.36, 0.12), Color(1.0, 0.95, 0.84)],
	["ХОЗТОВАРЫ", Color(0.16, 0.30, 0.46), Color(0.90, 0.95, 1.0)],
	["ОПТИКА", Color(0.10, 0.42, 0.48), Color(0.92, 0.99, 1.0)],
	["СВЯЗЬ", Color(0.08, 0.24, 0.54), Color(0.86, 0.93, 1.0)],
	["ЦВЕТЫ", Color(0.48, 0.15, 0.32), Color(1.0, 0.91, 0.95)],
]

static func _make_sign_atlas() -> ImageTexture:
	var img := Image.create(1024, 512, false, Image.FORMAT_RGB8)
	for i in SIGN_CELLS.size():
		var cell: Array = SIGN_CELLS[i]
		var banner := _make_shop_banner(cell[0], cell[1], cell[2]).get_image()
		banner.resize(512, 128, Image.INTERPOLATE_LANCZOS)
		img.blit_rect(banner, Rect2i(0, 0, 512, 128),
			Vector2i((i % 2) * 512, (i / 2) * 128))
	return _tex(img)

# Window atlas: 2x2 cells of 256px (0 dark, 1 lit, 2 curtain, 3 TV)
# in one mipmapped texture; the parallax window shader picks the cell
# via INSTANCE_CUSTOM so all windows stay one MultiMesh draw call.
static func _make_window_atlas() -> ImageTexture:
	var img := Image.create(512, 512, false, Image.FORMAT_RGB8)
	for kind in 4:
		var win := _make_window(kind).get_image()
		img.blit_rect(win, Rect2i(0, 0, 256, 256),
			Vector2i((kind % 2) * 256, (kind / 2) * 256))
	return _tex(img)

static func _make_stencil_plate(txt: String, bg: Color, fg: Color) -> ImageTexture:
	return _render_pixel_text(txt, bg, fg, 96, 48, 3)

static func _make_shop_banner(txt: String, bg: Color, fg: Color) -> ImageTexture:
	# Wide canvas matching the 3-bay shop sign board aspect, so the
	# lettering is not squashed vertically.
	return _render_pixel_text(txt, bg, fg, 1024, 128, 12)

static func _make_banner(txt: String, bg: Color, fg: Color) -> ImageTexture:
	var w := clampi(txt.length() * 14 + 24, 96, 512)
	return _render_pixel_text(txt, bg, fg, w, 48, 2)

const GLYPHS := {
	"0": [0x3E,0x51,0x49,0x45,0x3E], "1": [0x00,0x42,0x7F,0x40,0x00],
	"3": [0x22,0x41,0x49,0x49,0x36], "4": [0x18,0x14,0x12,0x7F,0x10],
	"V": [0x1F,0x20,0x40,0x20,0x1F], "Z": [0x61,0x51,0x49,0x45,0x43],
	"/": [0x20,0x10,0x08,0x04,0x02], " ": [0x00,0x00,0x00,0x00,0x00],
	"№": [0x7F,0x06,0x18,0x7F,0x1A], "★": [0x10,0x38,0x7C,0x38,0x10],
	"А": [0x7C,0x12,0x11,0x12,0x7C], "В": [0x7F,0x49,0x49,0x49,0x36],
	"Д": [0x60,0x3F,0x21,0x3F,0x60], "З": [0x22,0x41,0x49,0x49,0x36],
	"И": [0x7F,0x10,0x08,0x04,0x7F], "К": [0x7F,0x08,0x14,0x22,0x41],
	"Л": [0x60,0x1E,0x01,0x01,0x7F], "М": [0x7F,0x06,0x18,0x06,0x7F],
	"О": [0x3E,0x41,0x41,0x41,0x3E], "П": [0x7F,0x01,0x01,0x01,0x7F],
	"Р": [0x7F,0x09,0x09,0x09,0x06], "С": [0x3E,0x41,0x41,0x41,0x22],
	"Т": [0x01,0x01,0x7F,0x01,0x01], "У": [0x47,0x48,0x30,0x08,0x07],
	"Ы": [0x7F,0x48,0x48,0x30,0x7F],
	"2": [0x62,0x51,0x49,0x49,0x46], "5": [0x7F,0x49,0x49,0x49,0x31],
	"6": [0x3E,0x49,0x49,0x49,0x26], "7": [0x01,0x71,0x09,0x05,0x03],
	"8": [0x36,0x49,0x49,0x49,0x36], "9": [0x30,0x49,0x49,0x4A,0x3C],
	"-": [0x08,0x08,0x08,0x08,0x08],
	"Б": [0x7F,0x49,0x49,0x49,0x36], "Г": [0x7F,0x01,0x01,0x01,0x01],
	"Е": [0x7F,0x49,0x49,0x49,0x41], "Ж": [0x22,0x14,0x7F,0x14,0x22],
	"Й": [0x60,0x10,0x08,0x04,0x7F], "Н": [0x7F,0x08,0x08,0x08,0x7F],
	"Ф": [0x0C,0x12,0x7F,0x12,0x0C], "Х": [0x22,0x14,0x08,0x14,0x22],
	"Ц": [0x3F,0x20,0x20,0x20,0x7F], "Ч": [0x07,0x04,0x04,0x7F,0x04],
	"Ш": [0x3F,0x20,0x20,0x20,0x3F], "Щ": [0x3F,0x20,0x20,0x20,0x7F],
	"Ъ": [0x01,0x7F,0x48,0x48,0x30], "Ь": [0x7F,0x48,0x48,0x48,0x30],
	"Э": [0x22,0x41,0x49,0x49,0x36], "Ю": [0x7F,0x08,0x1C,0x22,0x41],
	"Я": [0x62,0x51,0x49,0x7F,0x40],
}

static func _render_pixel_text(txt: String, bg: Color, fg: Color, w: int, h: int, scale: int) -> ImageTexture:
	var img := Image.create(w, h, false, Image.FORMAT_RGB8)
	img.fill(bg)
	var total_w := txt.length() * (6 * scale)
	var sx := maxi(4, (w - total_w) / 2)
	var sy := maxi(4, (h - 7 * scale) / 2)
	for i in txt.length():
		var ch := txt.substr(i, 1)
		var cols: Array = GLYPHS.get(ch, [0x7F, 0x41, 0x41, 0x41, 0x7F])
		for cx in 5:
			var bits := int(cols[cx])
			for cy in 7:
				if (bits & (1 << cy)) != 0:
					for py in scale:
						for px in scale:
							var ix := sx + i * 6 * scale + cx * scale + px
							var iy := sy + cy * scale + py
							if ix >= 0 and ix < w and iy >= 0 and iy < h:
								img.set_pixel(ix, iy, fg)
	return _tex(img)


# Road sign atlas: 2x2 cells of 256px (0 pedestrian crossing,
# 1 yield, 2 speed 40, 3 parking), own drawn pictograms, mipmapped.
# Cell picked via INSTANCE_CUSTOM in DistrictDetailBuilder.
static func _make_road_sign_atlas() -> ImageTexture:
	var img := Image.create(512, 512, false, Image.FORMAT_RGB8)
	img.fill(Color(0.85, 0.85, 0.83))
	# 0: pedestrian crossing - blue square, white triangle, walker bars.
	_rect(img, 8, 8, 240, 240, Color(0.08, 0.30, 0.72))
	for i in 110:
		var wdt := int(float(i) * 0.95)
		_rect(img, 128 - wdt, 34 + i * 2, wdt * 2, 2, Color(0.96, 0.96, 0.94))
	_rect(img, 118, 92, 20, 44, Color(0.10, 0.10, 0.12))
	_rect(img, 104, 136, 16, 58, Color(0.10, 0.10, 0.12))
	_rect(img, 136, 136, 16, 58, Color(0.10, 0.10, 0.12))
	_rect(img, 116, 66, 24, 24, Color(0.10, 0.10, 0.12))
	# 1: yield - white inverted triangle, red border.
	_rect(img, 264, 8, 240, 240, Color(0.94, 0.94, 0.92))
	for i in 100:
		var wdt2 := 108 - i
		_rect(img, 384 - wdt2, 40 + i * 2, wdt2 * 2, 2, Color(0.82, 0.10, 0.10))
	for i in 66:
		var wdt3 := 72 - i
		_rect(img, 384 - wdt3, 72 + i * 2, wdt3 * 2, 2, Color(0.96, 0.96, 0.94))
	# 2: speed limit 40 - white disc, red ring, digits.
	_rect(img, 8, 264, 240, 240, Color(0.94, 0.94, 0.92))
	for y in 240:
		for x in 240:
			var d := Vector2(x - 120, y - 120).length()
			if d < 112.0 and d > 84.0:
				img.set_pixel(8 + x, 264 + y, Color(0.82, 0.10, 0.10))
	var digits := _render_pixel_text("40", Color(0.96, 0.96, 0.94), Color(0.08, 0.08, 0.10), 160, 112, 14).get_image()
	img.blit_rect(digits, Rect2i(0, 0, 160, 112), Vector2i(48, 264 + 64))
	# 3: parking - blue square, white P (Cyrillic Er glyph shape).
	_rect(img, 264, 264, 240, 240, Color(0.08, 0.30, 0.72))
	var plet := _render_pixel_text("Р", Color(0.08, 0.30, 0.72), Color(0.96, 0.96, 0.94), 128, 160, 20).get_image()
	img.blit_rect(plet, Rect2i(0, 0, 128, 160), Vector2i(264 + 56, 264 + 40))
	return _tex(img)

# Garage door: corrugated steel with frame, handle and worn bottom.
static func _make_garage_door() -> ImageTexture:
	var img := Image.create(256, 256, false, Image.FORMAT_RGB8)
	img.fill(Color(0.55, 0.57, 0.58))
	for x in range(0, 256, 16):
		_rect(img, x, 0, 5, 256, Color(0.42, 0.44, 0.45))
		_rect(img, x + 8, 0, 3, 256, Color(0.66, 0.68, 0.69))
	_rect(img, 0, 0, 256, 12, Color(0.34, 0.35, 0.36))
	_rect(img, 0, 244, 256, 12, Color(0.38, 0.32, 0.26))
	_rect(img, 120, 0, 10, 256, Color(0.40, 0.41, 0.42))
	_rect(img, 104, 128, 20, 8, Color(0.20, 0.20, 0.22))
	_rect(img, 132, 128, 20, 8, Color(0.20, 0.20, 0.22))
	for i in 40:
		var px := int(_hash2(i, 11, 71) * 240.0)
		var py := 190 + int(_hash2(i, 13, 73) * 58.0)
		_rect(img, px, py, 10, 5, Color(0.45, 0.32, 0.22))
	return _tex(img)


# Ground atlas: 2x2 cells of 256px (0 cracked worn asphalt,
# 1 trampled dirt, 2 worn grass/wasteland, 3 mud), own procedural,
# mipmapped; cell via INSTANCE_CUSTOM, alpha feathered at edges so
# patches blend into the district ground without hard rectangles.
static func _make_ground_atlas() -> ImageTexture:
	var img := Image.create(512, 512, false, Image.FORMAT_RGBA8)
	var bases := [Color(0.30, 0.30, 0.31), Color(0.42, 0.35, 0.26),
		Color(0.38, 0.46, 0.28), Color(0.30, 0.24, 0.18)]
	for cell in 4:
		var ox := (cell % 2) * 256
		var oy := (cell / 2) * 256
		for y in 256:
			for x in 256:
				var n := _smooth_noise(float(x) / 256.0, float(y) / 256.0,
					9.0, 91 + cell * 7)
				var c: Color = bases[cell]
				var v := 0.82 + n * 0.36
				c = Color(c.r * v, c.g * v, c.b * v)
				if cell == 0 and _hash2(x / 3, y / 3, 55) > 0.965:
					c = Color(0.16, 0.16, 0.17) # cracks/patches
				if cell == 2 and _hash2(x, y, 61) > 0.93:
					c = Color(0.48, 0.44, 0.30) # dry tufts
				if cell == 3 and n > 0.72:
					c = Color(0.20, 0.17, 0.14) # wet mud pools
				var edge := minf(minf(float(x), 255.0 - x),
					minf(float(y), 255.0 - y)) / 42.0
				img.set_pixel(ox + x, oy + y,
					Color(c.r, c.g, c.b, clampf(edge, 0.0, 1.0)))
	return _tex(img)

extends CanvasLayer
class_name IntroCutscene

## Engine cutscene: camera flight over the highway to the base,
## Russian voice lines with subtitles, letterbox bars, skip button.

signal finished

const LINES := [
	["volkov1", "Майор Волков (рация)", "Экипаж, слушай задачу. Город молчит с трёх ночи. УралАЗ, Машгородок — ни одного ответа. Вы — глаза гарнизона. Трасса, заправка, дальше по обстановке. И без героизма: машина у нас одна."],
	["serega1", "Серёга", "Одна машина, один город и, судя по звукам, очень много бывших горожан. Нормальный вторник."],
	["volkov2", "Майор Волков (рация)", "Серёга. По делу."],
	["serega2", "Серёга", "Понял. Двигатель тёплый, пушка заряжена, пулемёт тоже. Выходим."],
	["anya1", "Аня (сквозь помехи)", "…если кто-то слышит… Машгородок, «Медео», нас тут…"],
	["volkov3", "Майор Волков (рация)", "Записали? Вот и первая точка. Вперёд."],
]

var _cam: Camera3D = null
var _t: float = 0.0
var _line_idx: int = -1
var _player: AudioStreamPlayer = null
var _name_label: Label = null
var _text_label: Label = null
var _active: bool = false
var _line_timer: float = 0.0
var _panels: Dictionary = {}
var _bars: Array = []
var _faces: Array = []

func _ready() -> void:
	layer = 40
	visible = false
	var top := ColorRect.new()
	top.color = Color(0, 0, 0, 0.92)
	top.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top.custom_minimum_size.y = 64
	top.offset_bottom = 64
	add_child(top)
	var bottom := ColorRect.new()
	bottom.color = Color(0, 0, 0, 0.92)
	bottom.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bottom.offset_top = -196
	add_child(bottom)
	_name_label = Label.new()
	_name_label.add_theme_font_size_override("font_size", 26)
	_name_label.add_theme_color_override("font_color", Color(0.95, 0.62, 0.20))
	_name_label.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_name_label.offset_top = -188
	_name_label.offset_left = 60
	_name_label.offset_right = -60
	add_child(_name_label)
	_text_label = Label.new()
	_text_label.add_theme_font_size_override("font_size", 27)
	_text_label.add_theme_color_override("font_color", Color(0.94, 0.94, 0.92))
	_text_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text_label.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_text_label.offset_top = -150
	_text_label.offset_left = 60
	_text_label.offset_right = -60
	_text_label.offset_bottom = -12
	add_child(_text_label)
	var skip := Button.new()
	skip.text = "ПРОПУСТИТЬ ≫"
	skip.add_theme_font_size_override("font_size", 24)
	skip.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	skip.offset_left = -240
	skip.offset_right = -24
	skip.offset_top = 76
	skip.offset_bottom = 124
	skip.pressed.connect(_finish)
	add_child(skip)
	_player = AudioStreamPlayer.new()
	add_child(_player)
	# Video-call portrait panels: Volkov / Serega / Anya.
	var chars := [["volkov", "ВОЛКОВ", "В", Color(0.20, 0.28, 0.20)], ["serega", "СЕРЁГА", "С", Color(0.28, 0.24, 0.16)], ["anya", "АНЯ", "А", Color(0.30, 0.20, 0.24)]]
	for i in chars.size():
		var c: Array = chars[i]
		var panel := PanelContainer.new()
		panel.position = Vector2(24 + i * 168, 84)
		panel.custom_minimum_size = Vector2(156, 150)
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(c[3].r, c[3].g, c[3].b, 0.92)
		sb.border_color = Color(0.45, 0.48, 0.45)
		sb.set_border_width_all(2)
		sb.set_corner_radius_all(10)
		panel.add_theme_stylebox_override("panel", sb)
		add_child(panel)
		var vb := VBoxContainer.new()
		panel.add_child(vb)
		var face := TextureRect.new()
		face.texture = load("res://textures/portraits/%s.jpg" % c[0])
		face.custom_minimum_size = Vector2(132, 96)
		face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		vb.add_child(face)
		var nm := Label.new()
		nm.text = c[1]
		nm.add_theme_font_size_override("font_size", 20)
		nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		vb.add_child(nm)
		var bar := ColorRect.new()
		bar.color = Color(0.35, 0.95, 0.45)
		bar.custom_minimum_size = Vector2(10, 6)
		vb.add_child(bar)
		_panels[c[0]] = panel
		_bars.append(bar)
		_faces.append(face)

func play(cam: Camera3D) -> void:
	_cam = cam
	_t = 0.0
	_line_idx = -1
	_line_timer = 0.6
	_active = true
	visible = true

func _finish() -> void:
	if not _active:
		return
	_active = false
	visible = false
	_player.stop()
	finished.emit()

func _process(dt: float) -> void:
	if not _active:
		return
	_t += dt
	for i in _bars.size():
		var keys := ["volkov", "serega", "anya"]
		var speaking: bool = _line_idx >= 0 and _line_idx < LINES.size() and String(LINES[_line_idx][0]).begins_with(keys[i])
		(_bars[i] as Control).custom_minimum_size.x = (60.0 + 55.0 * absf(sin(_t * 11.0 + float(i) * 2.0))) if speaking else 10.0
		# Animated face: blinking eyes, talking mouth.
		# Portrait animation: talking head bob + blink dip.
		var face_rect := _faces[i] as TextureRect
		var bob := sin(_t * 9.0 + float(i) * 2.0) * 2.0 if speaking else sin(_t * 1.4 + float(i)) * 0.8
		face_rect.position.y = bob
		var blink: bool = fposmod(_t * 0.7 + float(i) * 1.3, 3.0) < 0.12
		face_rect.modulate = Color(0.82, 0.82, 0.85) if blink else Color.WHITE
	# Camera flight: from the highway east of the base, sweeping in
	# over the gate to the parked vehicle.
	var k := clampf(_t / 34.0, 0.0, 1.0)
	var ease := k * k * (3.0 - 2.0 * k)
	var from := Vector3(-1180.0, 42.0, 55.0)
	var to := Vector3(-1392.0, 9.0, 16.0)
	if _cam != null:
		_cam.global_position = from.lerp(to, ease)
		var look := Vector3(-1406.0, 1.6, 1.0)
		_cam.look_at(look, Vector3.UP)
	_line_timer -= dt
	if _line_timer <= 0.0:
		_line_idx += 1
		if _line_idx >= LINES.size():
			_finish()
			return
		var line: Array = LINES[_line_idx]
		for key in _panels:
			var active: bool = String(line[0]).begins_with(key)
			(_panels[key] as Control).modulate = Color(1.25, 1.25, 1.25) if active else Color(0.55, 0.55, 0.58)
		_name_label.text = line[1]
		_text_label.text = line[2]
		var stream: AudioStream = load("res://audio/voice/%s.ogg" % line[0])
		_player.stream = stream
		_player.play()
		_line_timer = stream.get_length() + 0.55

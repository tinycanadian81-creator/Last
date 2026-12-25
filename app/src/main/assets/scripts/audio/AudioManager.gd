extends Node
class_name AudioManager

# Multi-bus audio manager with optional res://audio/*.ogg auto-override
# and clean procedural multi-layered PCM fallbacks.

const BUS_MASTER := "Master"
const BUS_SFX := "SFX"
const BUS_MUSIC := "Music"
const BUS_UI := "UI"
const BUS_AMBIENT := "Ambient"

const SFX_POOL_SIZE: int = 14
const PCM_RATE: int = 22050

var muted: bool = false
var _bus_volumes: Dictionary = {
	"SFX": 0.85,
	"Music": 0.55,
	"UI": 0.80,
	"Ambient": 0.65,
}

var _sfx_players: Array[AudioStreamPlayer] = []
var _sfx_cursor: int = 0
var _ui_player: AudioStreamPlayer
var _engine_player: AudioStreamPlayer
var _ambient_player: AudioStreamPlayer
var _zombie_players: Array[AudioStreamPlayer] = []
var _zombie_cursor: int = 0
const ZOMBIE_MAX_VOICES := 3 # groans never stack into mush

var _streams: Dictionary = {}
var _ambient_streams: Dictionary = {}
var _current_weather: String = ""
var _listener_pos: Vector3 = Vector3.ZERO
var _cooldowns: Dictionary = {}

func _ready() -> void:
	_setup_players()
	_load_or_synthesize_streams()
	_apply_all_bus_volumes()
	set_weather_ambient("clear")
	var bus := get_node_or_null("/root/EventBus")
	if bus != null and bus.has_signal("weather_changed") and not bus.is_connected("weather_changed", _on_weather_changed):
		bus.connect("weather_changed", _on_weather_changed)

func _process(dt: float) -> void:
	if _cooldowns.is_empty():
		return
	var done_keys: Array[String] = []
	for k in _cooldowns.keys():
		var rem: float = float(_cooldowns[k]) - dt
		if rem <= 0.0:
			done_keys.append(String(k))
		else:
			_cooldowns[k] = rem
	for dk in done_keys:
		_cooldowns.erase(dk)

func _setup_players() -> void:
	var sfx_bus := _safe_bus(BUS_SFX)
	var ui_bus := _safe_bus(BUS_UI)
	var amb_bus := _safe_bus(BUS_AMBIENT)

	for i in SFX_POOL_SIZE:
		var ap := AudioStreamPlayer.new()
		ap.bus = sfx_bus
		add_child(ap)
		_sfx_players.append(ap)

	_ui_player = AudioStreamPlayer.new()
	_ui_player.bus = ui_bus
	add_child(_ui_player)

	_engine_player = AudioStreamPlayer.new()
	_engine_player.bus = sfx_bus
	_engine_player.volume_db = -24.0
	add_child(_engine_player)

	_ambient_player = AudioStreamPlayer.new()
	_ambient_player.bus = amb_bus
	_ambient_player.volume_db = -14.0
	add_child(_ambient_player)
	for i in ZOMBIE_MAX_VOICES:
		var zp := AudioStreamPlayer.new()
		zp.bus = sfx_bus
		add_child(zp)
		_zombie_players.append(zp)

func _safe_bus(bus_name: String) -> String:
	var idx := AudioServer.get_bus_index(bus_name)
	return bus_name if idx >= 0 else BUS_MASTER

func _try_load_external(key: String) -> AudioStream:
	for ext in [".ogg", ".wav"]:
		var path := "res://audio/%s%s" % [key, ext]
		if ResourceLoader.exists(path):
			var res := ResourceLoader.load(path)
			if res is AudioStream:
				return res as AudioStream
	return null

func _load_or_synthesize_streams() -> void:
	# Primary SFX (drop-in res://audio/<key>.ogg overrides procedural fallback)
	_streams["cannon_30"] = _or_gen("cannon_30", func(): return _gen_cannon(0.24, 138.0, 44.0, 0.80, 0.56))
	_streams["cannon_120"] = _or_gen("cannon_125", func(): return _gen_cannon(0.42, 96.0, 28.0, 0.94, 0.68))
	_streams["mg"] = _or_gen("mg", func(): return _gen_shot(0.068, 290.0, 96.0, 0.36, 0.64))
	_streams["ak"] = _or_gen("ak", func(): return _gen_shot(0.060, 340.0, 125.0, 0.28, 0.58))
	_streams["explosion"] = _or_gen("explosion", func(): return _gen_explosion(0.56, 0.86))
	_streams["reload"] = _or_gen("reload", func(): return _gen_chime(0.16, 420.0, 680.0, 0.28))
	_streams["hit"] = _or_gen("hit", func(): return _gen_shot(0.055, 165.0, 72.0, 0.24, 0.52))
	_streams["ram"] = _or_gen("ram", func(): return _gen_cannon(0.19, 108.0, 38.0, 0.62, 0.72))
	_streams["ui_click"] = _or_gen("ui_click", func(): return _gen_chime(0.055, 580.0, 760.0, 0.22))
	_streams["ui_buy"] = _or_gen("ui_buy", func(): return _gen_double_chime(0.20, 520.0, 780.0, 0.26))
	_streams["ui_err"] = _or_gen("ui_err", func(): return _gen_chime(0.14, 240.0, 150.0, 0.24))

	# Engine loop
	for i in 7:
		var g := _try_load_external("zombie_groan%d" % (i + 1))
		if g != null:
			_streams["zombie_groan%d" % (i + 1)] = g
	for zk in ["zombie_scream", "zombie_screech"]:
		var zs := _try_load_external(zk)
		if zs != null:
			_streams[zk] = zs
	var eng_stream := _try_load_external("engine_loop")
	_engine_t72 = _try_load_external("engine_t72")
	if _engine_t72 is AudioStreamOggVorbis:
		(_engine_t72 as AudioStreamOggVorbis).loop = true
	_engine_btr = eng_stream
	if eng_stream is AudioStreamOggVorbis:
		(eng_stream as AudioStreamOggVorbis).loop = true
	if eng_stream == null:
		eng_stream = _gen_engine_loop(0.40)
	_engine_player.stream = eng_stream

	# Weather ambient beds
	_ambient_streams["clear"] = _or_gen("amb_clear", func(): return _gen_ambient_loop(1.6, 0.14, 0.03, 0.06))
	_ambient_streams["rain"] = _or_gen("amb_rain", func(): return _gen_ambient_loop(1.6, 0.34, 0.24, 0.10))
	_ambient_streams["ash_storm"] = _or_gen("amb_storm", func(): return _gen_ambient_loop(1.6, 0.42, 0.16, 0.22))
	for ak in _ambient_streams.keys():
		if _ambient_streams[ak] is AudioStreamOggVorbis:
			(_ambient_streams[ak] as AudioStreamOggVorbis).loop = true

func _or_gen(key: String, gen: Callable) -> AudioStream:
	var ext := _try_load_external(key)
	if ext != null:
		return ext
	return gen.call() as AudioStream

func set_muted(m: bool) -> void:
	muted = m
	var master_idx := AudioServer.get_bus_index(BUS_MASTER)
	if master_idx >= 0:
		AudioServer.set_bus_mute(master_idx, muted)
	if muted and _engine_player != null and _engine_player.playing:
		_engine_player.stop()

func set_bus_volume(bus_name: String, linear: float) -> void:
	var clamped := clampf(linear, 0.0, 1.0)
	_bus_volumes[bus_name] = clamped
	var idx := AudioServer.get_bus_index(bus_name)
	if idx >= 0:
		var db := linear_to_db(maxf(0.0005, clamped))
		AudioServer.set_bus_volume_db(idx, db)
		AudioServer.set_bus_mute(idx, clamped <= 0.005)

func get_bus_volume(bus_name: String) -> float:
	return float(_bus_volumes.get(bus_name, 0.85))

func _apply_all_bus_volumes() -> void:
	for k in _bus_volumes.keys():
		set_bus_volume(String(k), float(_bus_volumes[k]))
	var master_idx := AudioServer.get_bus_index(BUS_MASTER)
	if master_idx >= 0:
		AudioServer.set_bus_mute(master_idx, muted)

func set_listener_pos(pos: Vector3) -> void:
	_listener_pos = pos

func set_weather_ambient(mode: String) -> void:
	var target := mode if _ambient_streams.has(mode) else "clear"
	if target == _current_weather and _ambient_player != null and _ambient_player.playing:
		return
	_current_weather = target
	if _ambient_player == null:
		return
	_ambient_player.stream = _ambient_streams[target]
	if target == "rain":
		_ambient_player.volume_db = -8.5
	elif target == "ash_storm":
		_ambient_player.volume_db = -7.0
	else:
		_ambient_player.volume_db = -14.5
	if not _ambient_player.playing:
		_ambient_player.play()

func _on_weather_changed(mode: String) -> void:
	set_weather_ambient(mode)

var _engine_t72: AudioStream = null
var _engine_btr: AudioStream = null

func update_engine(speed_ratio: float, throttle: float, is_heavy: bool, active: bool) -> void:
	var want: AudioStream = _engine_t72 if (is_heavy and _engine_t72 != null) else _engine_btr
	if want != null and _engine_player.stream != want:
		_engine_player.stream = want
		if active and not muted:
			_engine_player.play()
	if _engine_player == null or _engine_player.stream == null:
		return
	if muted or not active:
		if _engine_player.playing:
			_engine_player.stop()
		return
	if not _engine_player.playing:
		_engine_player.play()
	var s := clampf(speed_ratio, 0.0, 1.35)
	var load_f := absf(clampf(throttle, -1.0, 1.0))
	var base_pitch := 0.68 if is_heavy else 0.84
	_engine_player.pitch_scale = base_pitch + s * 0.72 + load_f * 0.14
	var target_db := -17.5 + s * 6.0 + load_f * 2.5
	_engine_player.volume_db = lerpf(_engine_player.volume_db, target_db, 0.16)

func play_sfx(key: String, vol_db: float = 0.0, pitch: float = 1.0, cooldown_key: String = "", cooldown_sec: float = 0.0) -> void:
	if muted or not _streams.has(key) or _sfx_players.is_empty():
		return
	if not cooldown_key.is_empty():
		if _cooldowns.has(cooldown_key):
			return
		_cooldowns[cooldown_key] = maxf(0.01, cooldown_sec)
	# Prefer idle player; otherwise round-robin voice steal
	for i in _sfx_players.size():
		var idx := (_sfx_cursor + i) % _sfx_players.size()
		var ap := _sfx_players[idx]
		if not ap.playing:
			ap.stream = _streams[key]
			ap.volume_db = vol_db
			ap.pitch_scale = pitch
			ap.play()
			_sfx_cursor = (idx + 1) % _sfx_players.size()
			return
	var steal := _sfx_players[_sfx_cursor]
	steal.stream = _streams[key]
	steal.volume_db = vol_db
	steal.pitch_scale = pitch
	steal.play()
	_sfx_cursor = (_sfx_cursor + 1) % _sfx_players.size()

func play_sfx_at(key: String, world_pos: Vector3, vol_db: float = 0.0, pitch: float = 1.0, max_dist: float = 95.0, cooldown_key: String = "", cooldown_sec: float = 0.0) -> void:
	var dist := Vector2(world_pos.x - _listener_pos.x, world_pos.z - _listener_pos.z).length()
	if dist >= max_dist:
		return
	var atten_db := -24.0 * clampf(dist / max_dist, 0.0, 1.0)
	play_sfx(key, vol_db + atten_db, pitch, cooldown_key, cooldown_sec)

func play_zombie_at(kind: String, world_pos: Vector3) -> void:
	# kind: groan | scream | screech. Hard cap of 3 voices, global pacing,
	# distance attenuation — a horde sounds like a horde, not clipping noise.
	if muted or _zombie_players.is_empty():
		return
	if _cooldowns.has("zombie_voice"):
		return
	var dist := Vector2(world_pos.x - _listener_pos.x, world_pos.z - _listener_pos.z).length()
	if dist > 70.0:
		return
	var key := kind
	if kind == "groan":
		key = "zombie_groan%d" % randi_range(1, 7)
	elif kind == "scream":
		key = "zombie_scream"
	else:
		key = "zombie_screech"
	if not _streams.has(key):
		return
	for i in _zombie_players.size():
		var idx := (_zombie_cursor + i) % _zombie_players.size()
		var zp := _zombie_players[idx]
		if not zp.playing:
			zp.stream = _streams[key]
			zp.volume_db = -7.0 - 18.0 * clampf(dist / 70.0, 0.0, 1.0)
			zp.pitch_scale = randf_range(0.82, 1.12)
			zp.play()
			_zombie_cursor = (idx + 1) % _zombie_players.size()
			_cooldowns["zombie_voice"] = 0.45 if kind == "groan" else 1.6
			return
	# all voices busy: drop the sound instead of stacking

func play_ui(key: String, vol_db: float = -4.0, pitch: float = 1.0) -> void:
	if muted or _ui_player == null or not _streams.has(key):
		return
	if _cooldowns.has("ui_" + key):
		return
	_cooldowns["ui_" + key] = 0.04
	_ui_player.stream = _streams[key]
	_ui_player.volume_db = vol_db
	_ui_player.pitch_scale = pitch
	_ui_player.play()

func _make_wav(samples: PackedFloat32Array, loop_mode: AudioStreamWAV.LoopMode = AudioStreamWAV.LOOP_DISABLED) -> AudioStreamWAV:
	var count := samples.size()
	var data := PackedByteArray()
	data.resize(count * 2)
	for i in count:
		var s := int(clampf(samples[i], -1.0, 1.0) * 32767.0)
		data[i * 2] = s & 0xFF
		data[i * 2 + 1] = (s >> 8) & 0xFF
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = PCM_RATE
	wav.data = data
	wav.loop_mode = loop_mode
	if loop_mode != AudioStreamWAV.LOOP_DISABLED:
		wav.loop_begin = 0
		wav.loop_end = count
	return wav

func _gen_cannon(dur: float, f0: float, f1: float, amp: float, noise_mix: float) -> AudioStreamWAV:
	var count := maxi(1, int(dur * float(PCM_RATE)))
	var buf := PackedFloat32Array()
	buf.resize(count)
	var phase := 0.0
	var lp := 0.0
	for i in count:
		var t := float(i) / float(count)
		var env := pow(1.0 - t, 1.65)
		var punch := exp(-t * 14.0)
		var freq := lerpf(f0, f1, pow(t, 0.55))
		phase += (TAU * freq) / float(PCM_RATE)
		var body := sin(phase) * (0.75 + 0.25 * punch) + sin(phase * 0.5) * 0.35
		var raw_nz := randf() * 2.0 - 1.0
		lp = lerpf(lp, raw_nz, lerpf(0.48, 0.10, t))
		var mixed := (body * (1.0 - noise_mix) + lp * noise_mix * 1.35) * env * amp
		buf[i] = mixed
	return _make_wav(buf)

func _gen_shot(dur: float, f0: float, f1: float, amp: float, noise_mix: float) -> AudioStreamWAV:
	var count := maxi(1, int(dur * float(PCM_RATE)))
	var buf := PackedFloat32Array()
	buf.resize(count)
	var phase := 0.0
	for i in count:
		var t := float(i) / float(count)
		var env := pow(1.0 - t, 2.0)
		var freq := lerpf(f0, f1, t)
		phase += (TAU * freq) / float(PCM_RATE)
		var tone := sin(phase) * (1.0 - noise_mix)
		var nz := (randf() * 2.0 - 1.0) * noise_mix
		buf[i] = (tone + nz) * env * amp
	return _make_wav(buf)

func _gen_explosion(dur: float, amp: float) -> AudioStreamWAV:
	var count := maxi(1, int(dur * float(PCM_RATE)))
	var buf := PackedFloat32Array()
	buf.resize(count)
	var phase := 0.0
	var lp := 0.0
	for i in count:
		var t := float(i) / float(count)
		var env := pow(1.0 - t, 1.4)
		var sub_f := lerpf(84.0, 22.0, pow(t, 0.6))
		phase += (TAU * sub_f) / float(PCM_RATE)
		var sub := sin(phase) * 0.62
		var crack := (randf() * 2.0 - 1.0) * exp(-t * 8.0) * 0.55
		lp = lerpf(lp, randf() * 2.0 - 1.0, lerpf(0.35, 0.06, t))
		buf[i] = (sub + lp * 0.72 + crack) * env * amp
	return _make_wav(buf)

func _gen_chime(dur: float, f0: float, f1: float, amp: float) -> AudioStreamWAV:
	var count := maxi(1, int(dur * float(PCM_RATE)))
	var buf := PackedFloat32Array()
	buf.resize(count)
	var phase := 0.0
	for i in count:
		var t := float(i) / float(count)
		var env := sin(t * PI) * (1.0 - t * 0.35)
		phase += (TAU * lerpf(f0, f1, t)) / float(PCM_RATE)
		buf[i] = sin(phase) * env * amp
	return _make_wav(buf)

func _gen_double_chime(dur: float, f0: float, f1: float, amp: float) -> AudioStreamWAV:
	var count := maxi(1, int(dur * float(PCM_RATE)))
	var buf := PackedFloat32Array()
	buf.resize(count)
	var phase := 0.0
	for i in count:
		var t := float(i) / float(count)
		var f := f0 if t < 0.45 else f1
		var local_t := (t / 0.45) if t < 0.45 else ((t - 0.45) / 0.55)
		var env := sin(clampf(local_t, 0.0, 1.0) * PI)
		phase += (TAU * f) / float(PCM_RATE)
		buf[i] = (sin(phase) * 0.8 + sin(phase * 2.0) * 0.2) * env * amp
	return _make_wav(buf)

func _gen_engine_loop(dur: float) -> AudioStreamWAV:
	var count := maxi(1, int(dur * float(PCM_RATE)))
	var buf := PackedFloat32Array()
	buf.resize(count)
	# Integer cycle counts guarantee seamless loop boundaries
	for i in count:
		var ph := (float(i) / float(count)) * TAU
		var cyl := sin(ph * 16.0) * 0.42 + sin(ph * 32.0) * 0.22 + sin(ph * 8.0) * 0.26
		var chug := 0.72 + 0.28 * sin(ph * 4.0)
		var grit := (randf() * 2.0 - 1.0) * 0.08
		buf[i] = (cyl * chug + grit) * 0.42
	return _make_wav(buf, AudioStreamWAV.LOOP_FORWARD)

func _gen_ambient_loop(dur: float, wind_amp: float, hiss_amp: float, howl_amp: float) -> AudioStreamWAV:
	var count := maxi(1, int(dur * float(PCM_RATE)))
	var buf := PackedFloat32Array()
	buf.resize(count)
	var lp := 0.0
	for i in count:
		var ph := (float(i) / float(count)) * TAU
		var nz := randf() * 2.0 - 1.0
		lp = lerpf(lp, nz, 0.045)
		var swell := 0.65 + 0.35 * sin(ph)
		var howl := sin(ph * 22.0 + sin(ph * 2.0) * 1.4) * howl_amp * swell
		var wind := lp * wind_amp * swell
		var hiss := nz * hiss_amp
		buf[i] = wind + hiss + howl
	return _make_wav(buf, AudioStreamWAV.LOOP_FORWARD)

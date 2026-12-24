extends RefCounted
class_name AssetRegistry

# Centralized cache preferring Godot pre-imported VRAM resources (.import / ETC2-ASTC / .scn)
# and falling back to single-parse runtime GLB/Image decoding without duplicate parsing.
static var _tex_cache: Dictionary = {}
static var _glb_proto_cache: Dictionary = {}
static var _glb_packed_cache: Dictionary = {}
static var _glb_meta_cache: Dictionary = {}
static var _stats: Dictionary = {
	"tex_imported_hits": 0,
	"tex_runtime_decodes": 0,
	"glb_imported_hits": 0,
	"glb_parses": 0,
	"glb_instances": 0,
}

static func get_stats() -> Dictionary:
	return _stats.duplicate()

static func reset_stats() -> void:
	_stats["tex_imported_hits"] = 0
	_stats["tex_runtime_decodes"] = 0
	_stats["glb_imported_hits"] = 0
	_stats["glb_parses"] = 0
	_stats["glb_instances"] = 0

static func clear_caches() -> void:
	_tex_cache.clear()
	_glb_meta_cache.clear()
	for k in _glb_proto_cache.keys():
		var n: Node = _glb_proto_cache[k]
		if n != null and is_instance_valid(n):
			n.free()
	_glb_proto_cache.clear()
	_glb_packed_cache.clear()

static func load_texture(res_path: String) -> Texture2D:
	if _tex_cache.has(res_path):
		return _tex_cache[res_path]

	# Prefer pre-imported ETC2/ASTC VRAM-compressed Texture2D when editor .import exists.
	if ResourceLoader.exists(res_path, "Texture2D"):
		var res := ResourceLoader.load(res_path, "Texture2D")
		if res is Texture2D:
			_stats["tex_imported_hits"] = int(_stats["tex_imported_hits"]) + 1
			_tex_cache[res_path] = res
			return res

	# Runtime fallback when raw files are bundled without .import metadata.
	if not FileAccess.file_exists(res_path):
		_tex_cache[res_path] = null
		return null
	var bytes := FileAccess.get_file_as_bytes(res_path)
	if bytes.is_empty():
		_tex_cache[res_path] = null
		return null
	var img := Image.new()
	var err := ERR_FILE_UNRECOGNIZED
	var lower := res_path.to_lower()
	if lower.ends_with(".png"):
		err = img.load_png_from_buffer(bytes)
	elif lower.ends_with(".jpg") or lower.ends_with(".jpeg"):
		err = img.load_jpg_from_buffer(bytes)
	elif lower.ends_with(".webp"):
		err = img.load_webp_from_buffer(bytes)
	if err != OK or img.is_empty():
		push_warning("AssetRegistry: failed to decode image %s (err=%d)" % [res_path, err])
		_tex_cache[res_path] = null
		return null
	img.generate_mipmaps()
	var tex := ImageTexture.create_from_image(img)
	_stats["tex_runtime_decodes"] = int(_stats["tex_runtime_decodes"]) + 1
	_tex_cache[res_path] = tex
	return tex

static func get_glb_entry(res_path: String, compute_bounds_cb: Callable) -> Dictionary:
	if _glb_meta_cache.has(res_path):
		return _glb_meta_cache[res_path]

	var root: Node3D = null
	var cached_packed: PackedScene = null
	# Prefer pre-imported PackedScene (.scn) if available.
	if ResourceLoader.exists(res_path, "PackedScene"):
		var packed := ResourceLoader.load(res_path, "PackedScene")
		if packed is PackedScene:
			cached_packed = packed as PackedScene
			var inst := cached_packed.instantiate()
			if inst is Node3D:
				root = inst as Node3D
				_stats["glb_imported_hits"] = int(_stats["glb_imported_hits"]) + 1
			elif inst != null:
				inst.queue_free()

	if root == null:
		if not FileAccess.file_exists(res_path):
			push_warning("AssetRegistry: missing GLB %s" % res_path)
			_glb_meta_cache[res_path] = {}
			return {}
		var bytes := FileAccess.get_file_as_bytes(res_path)
		if bytes.is_empty():
			_glb_meta_cache[res_path] = {}
			return {}
		var gltf_doc := GLTFDocument.new()
		var gltf_state := GLTFState.new()
		var err := gltf_doc.append_from_buffer(bytes, res_path.get_base_dir() + "/", gltf_state)
		if err != OK:
			push_warning("AssetRegistry: append_from_buffer failed for %s (err=%d)" % [res_path, err])
			_glb_meta_cache[res_path] = {}
			return {}
		var scene := gltf_doc.generate_scene(gltf_state)
		if scene is Node3D:
			root = scene as Node3D
			_stats["glb_parses"] = int(_stats["glb_parses"]) + 1
		else:
			if scene != null:
				scene.queue_free()
			_glb_meta_cache[res_path] = {}
			return {}

	var bounds: AABB = compute_bounds_cb.call(root)
	_glb_proto_cache[res_path] = root
	if cached_packed != null:
		_glb_packed_cache[res_path] = cached_packed
	var meta := {"scene": root, "aabb": bounds, "packed": cached_packed}
	_glb_meta_cache[res_path] = meta
	return meta

static func note_glb_instance() -> void:
	_stats["glb_instances"] = int(_stats["glb_instances"]) + 1

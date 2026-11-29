## Single entry point for replaceable graphics/audio (see assets/README.md).
## A file in custom/graphics or custom/audio overrides the packaged template_ asset
## with the same logical name. Resolved once per session and cached.
class_name AssetResolver
extends RefCounted

const GRAPHICS_EXT: Array[String] = ["png"]
const AUDIO_EXT: Array[String] = ["ogg", "wav"]
const FALLBACK_GRAPHICS := "res://assets/graphics/"
const FALLBACK_AUDIO := "res://assets/audio/"

## Absolute override root; empty means "compute default". Tests inject a folder here.
static var override_root := ""
static var _cache := {}


static func default_override_root() -> String:
	if OS.has_feature("template"):
		return OS.get_executable_path().get_base_dir().path_join("custom")
	return ProjectSettings.globalize_path("res://custom")


static func root() -> String:
	if override_root == "":
		override_root = default_override_root()
	return override_root


static func clear_cache() -> void:
	_cache.clear()


static func texture(logical: String) -> Texture2D:
	var key := "g:" + logical
	if _cache.has(key):
		return _cache[key]
	var tex: Texture2D = null
	var path := _find_override("graphics", logical, GRAPHICS_EXT)
	if path != "":
		var img := Image.load_from_file(path)
		if img != null and not img.is_empty():
			tex = ImageTexture.create_from_image(img)
		else:
			push_warning("Asset override could not be decoded, using fallback: " + path)
	if tex == null:
		var fallback := FALLBACK_GRAPHICS + "template_" + logical + ".png"
		if ResourceLoader.exists(fallback):
			tex = load(fallback)
	_cache[key] = tex
	return tex


static func audio(logical: String) -> AudioStream:
	var key := "a:" + logical
	if _cache.has(key):
		return _cache[key]
	var stream: AudioStream = null
	var path := _find_override("audio", logical, AUDIO_EXT)
	if path != "":
		if path.get_extension().to_lower() == "ogg":
			stream = AudioStreamOggVorbis.load_from_file(path)
		else:
			stream = AudioStreamWAV.load_from_file(path)
		if stream == null:
			push_warning("Asset override could not be decoded, using fallback: " + path)
	if stream == null:
		for ext in AUDIO_EXT:
			var fallback := FALLBACK_AUDIO + "template_" + logical + "." + ext
			if ResourceLoader.exists(fallback):
				stream = load(fallback)
				break
	_cache[key] = stream
	return stream


static func _find_override(kind: String, logical: String, exts: Array[String]) -> String:
	var base := root().path_join(kind).path_join(logical)
	for ext in exts:
		var p := base + "." + ext
		if FileAccess.file_exists(p):
			return p
	return ""

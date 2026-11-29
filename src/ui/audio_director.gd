## Plays one-shot effects, looping ambience and music through AssetResolver.
class_name AudioDirector
extends Node

var _pool: Array[AudioStreamPlayer] = []
var _music: AudioStreamPlayer
var _ambience: AudioStreamPlayer
var _cooldowns := {}


func _ready() -> void:
	for i in 10:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_pool.append(p)
	_music = AudioStreamPlayer.new()
	add_child(_music)
	_ambience = AudioStreamPlayer.new()
	add_child(_ambience)


func _process(delta: float) -> void:
	for k in _cooldowns.keys():
		_cooldowns[k] -= delta


## `min_gap` stops the same sound stacking when many events fire together.
func play(logical: String, volume_db := 0.0, pitch := 1.0, min_gap := 0.05) -> void:
	if _cooldowns.get(logical, 0.0) > 0.0:
		return
	var stream := AssetResolver.audio(logical)
	if stream == null:
		return
	_cooldowns[logical] = min_gap
	var player := _pool[0]
	for p in _pool:
		if not p.playing:
			player = p
			break
	player.stream = stream
	player.volume_db = volume_db
	player.pitch_scale = pitch
	player.play()


func play_music(logical: String, volume_db := -10.0) -> void:
	_loop(_music, logical, volume_db)


func play_ambience(logical: String, volume_db := -14.0) -> void:
	_loop(_ambience, logical, volume_db)


func stop_music() -> void:
	_music.stop()


func stop_ambience() -> void:
	_ambience.stop()


func _loop(player: AudioStreamPlayer, logical: String, volume_db: float) -> void:
	var stream := AssetResolver.audio(logical)
	if stream == null:
		return
	if stream is AudioStreamOggVorbis:
		(stream as AudioStreamOggVorbis).loop = true
	elif stream is AudioStreamWAV:
		var wav := stream as AudioStreamWAV
		if wav.loop_mode == AudioStreamWAV.LOOP_DISABLED:
			wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
			wav.loop_end = int(wav.get_length() * wav.mix_rate)
	if player.stream == stream and player.playing:
		player.volume_db = volume_db
		return
	player.stream = stream
	player.volume_db = volume_db
	player.play()

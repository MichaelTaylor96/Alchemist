extends Node
## Plays the game's sound effects and music. Sounds are WAV files in
## assets/audio/, synthesized by tools/audio/make_sounds.py. Missing files
## are skipped quietly, so the game runs without them. An autoload.

const DIR := "res://assets/audio/"
const POOL := 16

var _cache: Dictionary[StringName, AudioStream] = {}
var _players: Array[AudioStreamPlayer2D] = []
var _ui: Array[AudioStreamPlayer] = []
var _music: AudioStreamPlayer
var _ambience: AudioStreamPlayer
var _next := 0
var _next_ui := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in POOL:
		var p := AudioStreamPlayer2D.new()
		p.max_distance = 420.0
		p.attenuation = 1.6
		p.bus = &"Master"
		add_child(p)
		_players.append(p)
	for i in 6:
		var u := AudioStreamPlayer.new()
		add_child(u)
		_ui.append(u)
	_music = AudioStreamPlayer.new()
	_music.volume_db = -8.0
	add_child(_music)
	_ambience = AudioStreamPlayer.new()
	_ambience.volume_db = -12.0
	add_child(_ambience)


func stream(name: StringName) -> AudioStream:
	if _cache.has(name):
		return _cache[name]
	var s: AudioStream = null
	for ext in [".wav", ".ogg"]:
		var path: String = DIR + String(name) + ext
		if ResourceLoader.exists(path):
			s = load(path)
			break
	_cache[name] = s
	return s


## Makes a music or ambience stream loop forever.
func _looping(s: AudioStream) -> AudioStream:
	if s is AudioStreamOggVorbis:
		s.loop = true
	elif s is AudioStreamWAV:
		s.loop_mode = AudioStreamWAV.LOOP_FORWARD
		s.loop_end = int(s.get_length() * s.mix_rate)
	return s


## A sound at a place in the world. Pitch varies a little each time so
## repeated sounds don't feel mechanical.
func play(name: StringName, at: Vector2, volume_db := 0.0, pitch_spread := 0.08) -> void:
	var s := stream(name)
	if s == null:
		return
	var p := _players[_next]
	_next = (_next + 1) % POOL
	p.stream = s
	p.global_position = at
	p.volume_db = volume_db
	p.pitch_scale = randf_range(1.0 - pitch_spread, 1.0 + pitch_spread)
	p.play()


## A sound that isn't anywhere, such as a menu click.
func ui(name: StringName, volume_db := 0.0, pitch := 1.0) -> void:
	var s := stream(name)
	if s == null:
		return
	var p := _ui[_next_ui]
	_next_ui = (_next_ui + 1) % _ui.size()
	p.stream = s
	p.volume_db = volume_db
	p.pitch_scale = pitch
	p.play()


func music(name: StringName, volume_db := -8.0) -> void:
	var s := stream(name)
	if s == null or _music.stream == s:
		return
	_music.stream = _looping(s)
	_music.volume_db = volume_db
	_music.play()


func ambience(name: StringName, volume_db := -12.0) -> void:
	var s := stream(name)
	if s == null or _ambience.stream == s:
		return
	_ambience.stream = _looping(s)
	_ambience.volume_db = volume_db
	_ambience.play()


func stop_music() -> void:
	_music.stop()
	_music.stream = null

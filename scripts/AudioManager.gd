class_name AudioManager
extends Node

const AUDIO_CONFIG_PATH := "res://data/audio_config.json"

var bpm: float = 87.5
var song_path: String = ""
var menu_music_path: String = ""
var end_music_path: String = ""
var amp_explode_path: String = ""
var countdown_path: String = ""
var oops_path: String = ""
var bedtime_path: String = ""
var start_sfx_path: String = ""
var chart_path: String = "res://data/chart.json"
var click_paths: Array[String] = []
var innocent_voice_paths: Array[String] = []

@onready var music_player: AudioStreamPlayer = $MusicPlayer
@onready var bgm_player: AudioStreamPlayer = $BgmPlayer
@onready var sfx_player: AudioStreamPlayer = $SfxPlayer

var _stream_cache: Dictionary = {}

var _saved_music_db: float = -10.0
var _is_muted_innocent: bool = false
var _is_user_muted: bool = false
var _click_toggle: int = 0

var _volume_tween: Tween
var _bgm_tween: Tween
var _is_running: bool = false
var _song_time: float = 0.0
var _song_start_usec: int = 0
var _web_audio_started: bool = false
var _last_playback_pos: float = -1.0


func _ready() -> void:
	_load_config()
	_setup_players()


func _load_config() -> void:
	if not FileAccess.file_exists(AUDIO_CONFIG_PATH):
		return
	var file := FileAccess.open(AUDIO_CONFIG_PATH, FileAccess.READ)
	if file == null:
		return
	var data = JSON.parse_string(file.get_as_text())
	if typeof(data) != TYPE_DICTIONARY:
		return

	bpm = float(data.get("bpm", 87.5))
	song_path = str(data.get("song_path", ""))
	menu_music_path = str(data.get("menu_music_path", ""))
	end_music_path = str(data.get("end_music_path", ""))
	amp_explode_path = str(data.get("amp_explode_path", ""))
	countdown_path = str(data.get("countdown_path", ""))
	oops_path = str(data.get("oops_path", ""))
	bedtime_path = str(data.get("bedtime_path", ""))
	start_sfx_path = str(data.get("start_sfx_path", ""))
	chart_path = str(data.get("chart_path", "res://data/chart.json"))

	click_paths.clear()
	for p in data.get("click_paths", []):
		click_paths.append(str(p))

	innocent_voice_paths.clear()
	for p in data.get("innocent_voice_paths", []):
		innocent_voice_paths.append(str(p))


func _setup_players() -> void:
	if song_path != "" and ResourceLoader.exists(song_path):
		var loaded := _get_stream(song_path)
		if loaded != null:
			music_player.stream = loaded

	for p in [menu_music_path, end_music_path, countdown_path, start_sfx_path, oops_path, bedtime_path, amp_explode_path]:
		_get_stream(p)
	for p in click_paths:
		_get_stream(p)
	for p in innocent_voice_paths:
		_get_stream(p)


func _get_stream(path: String) -> AudioStream:
	if path == "":
		return null
	if _stream_cache.has(path):
		return _stream_cache[path]
	if not ResourceLoader.exists(path):
		return null
	var loaded = load(path)
	if loaded is AudioStream:
		_stream_cache[path] = loaded
		return loaded
	return null


func start_music(initial_volume_db: float = -10.0) -> void:
	_song_time = 0.0
	_song_start_usec = Time.get_ticks_usec()
	_web_audio_started = false
	_last_playback_pos = -1.0
	_is_running = true
	_saved_music_db = initial_volume_db
	music_player.volume_db = initial_volume_db
	music_player.play(0.0)


func stop_music() -> void:
	_is_running = false
	music_player.stop()


func pause_music() -> float:
	var saved := _song_time
	_is_running = false
	music_player.stop()
	return saved


func resume_music_at(resume_time: float) -> void:
	var t := maxf(0.0, resume_time)
	_song_time = t
	_song_start_usec = Time.get_ticks_usec() - int(t * 1000000.0)
	_web_audio_started = false
	_last_playback_pos = -1.0
	_is_running = true
	music_player.volume_db = _saved_music_db
	music_player.play(t)


func start_menu_music() -> void:
	_start_bgm(menu_music_path, -6.0, 0.0 if OS.has_feature("web") else 0.25)


func start_end_music() -> void:
	_start_bgm(end_music_path, -4.0, 0.4)


func _start_bgm(path: String, target_db: float, fade_in: float) -> void:
	if bgm_player == null or path == "":
		return
	var loaded := _get_stream(path)
	if loaded == null:
		return
	if bgm_player.playing and bgm_player.stream == loaded:
		return
	if loaded is AudioStreamMP3:
		(loaded as AudioStreamMP3).loop = true
	bgm_player.stream = loaded
	if _bgm_tween != null and _bgm_tween.is_valid():
		_bgm_tween.kill()
	if fade_in > 0.05:
		bgm_player.volume_db = -30.0
		bgm_player.play(0.0)
		_bgm_tween = create_tween()
		_bgm_tween.tween_property(bgm_player, "volume_db", target_db, fade_in)
	else:
		bgm_player.volume_db = target_db
		bgm_player.play(0.0)


func stop_bgm(fade_out: float = 0.35) -> void:
	if bgm_player == null or not bgm_player.playing:
		return
	if _bgm_tween != null and _bgm_tween.is_valid():
		_bgm_tween.kill()
	if fade_out > 0.05:
		_bgm_tween = create_tween()
		_bgm_tween.tween_property(bgm_player, "volume_db", -40.0, fade_out)
		_bgm_tween.tween_callback(func(): bgm_player.stop())
	else:
		bgm_player.stop()


func _process(delta: float) -> void:
	if not _is_running:
		return
	if OS.has_feature("web"):
		# wait till browser actually starts playing then use wall clock
		if not _web_audio_started:
			var raw_pos := music_player.get_playback_position()
			if raw_pos > 0.001:
				_web_audio_started = true
				var latency := clampf(AudioServer.get_output_latency(), 0.04, 0.14)
				var start_pos := maxf(0.0, raw_pos - latency)
				_song_start_usec = Time.get_ticks_usec() - int(start_pos * 1000000.0)
				_song_time = start_pos
			else:
				_song_time = 0.0
			return
		_song_time = float(Time.get_ticks_usec() - _song_start_usec) / 1000000.0
		return

	_song_time += delta
	if music_player.playing:
		var raw_pos := music_player.get_playback_position()
		if raw_pos > 0.0 and not is_equal_approx(raw_pos, _last_playback_pos):
			_last_playback_pos = raw_pos
			var latency := clampf(AudioServer.get_output_latency(), 0.0, 0.12)
			var target := maxf(0.0, raw_pos - latency)
			if absf(target - _song_time) > 0.12:
				_song_time = target
			else:
				_song_time = lerpf(_song_time, target, 0.35)


func get_song_time() -> float:
	return maxf(0.0, _song_time - GameState.audio_offset_ms / 1000.0)


func get_beat_phase() -> float:
	var beat_sec := 60.0 / maxf(40.0, bpm)
	return fposmod(get_song_time(), beat_sec) / beat_sec


func set_music_volume_db(target_db: float, duration: float = 0.4) -> void:
	_saved_music_db = target_db
	if _is_muted_innocent:
		return
	if _volume_tween != null and _volume_tween.is_valid():
		_volume_tween.kill()
	_volume_tween = create_tween()
	_volume_tween.tween_property(music_player, "volume_db", target_db, maxf(0.05, duration))


func set_innocent_mute(muted: bool) -> void:
	if _is_muted_innocent == muted:
		return
	_is_muted_innocent = muted
	if _volume_tween != null and _volume_tween.is_valid():
		_volume_tween.kill()
	music_player.volume_db = -38.0 if muted else _saved_music_db


func toggle_user_mute() -> bool:
	_is_user_muted = not _is_user_muted
	AudioServer.set_bus_mute(0, _is_user_muted)
	return _is_user_muted


func set_master_volume_linear(val: float) -> void:
	var clamped := clampf(val, 0.0, 1.0)
	if clamped <= 0.001:
		_is_user_muted = true
		AudioServer.set_bus_mute(0, true)
	else:
		_is_user_muted = false
		AudioServer.set_bus_mute(0, false)
		AudioServer.set_bus_volume_db(0, linear_to_db(clamped))


func get_master_volume_linear() -> float:
	if AudioServer.is_bus_mute(0):
		return 0.0
	return clampf(db_to_linear(AudioServer.get_bus_volume_db(0)), 0.0, 1.0)


func _play_sfx(path: String, volume_db: float = 0.0, pitch: float = 1.0) -> bool:
	var stream := _get_stream(path)
	if stream != null:
		sfx_player.stream = stream
		sfx_player.volume_db = volume_db
		sfx_player.pitch_scale = pitch
		sfx_player.play()
		return true
	return false


func play_countdown_voice() -> bool:
	return _play_sfx(countdown_path, 4.5, 1.0)


func play_start_sfx() -> void:
	_play_sfx(start_sfx_path, 7.5, 1.0)


func play_ui_click() -> void:
	if click_paths.is_empty():
		return
	var path := click_paths[_click_toggle % click_paths.size()]
	_click_toggle += 1
	_play_sfx(path, 0.0, 1.0)


func play_innocent_voice(idx: int) -> void:
	if innocent_voice_paths.is_empty():
		return
	_play_sfx(innocent_voice_paths[idx % innocent_voice_paths.size()], 2.5, 1.0)


func play_oops() -> void:
	_play_sfx(oops_path, 2.5, 1.0)


func play_bedtime() -> void:
	_play_sfx(bedtime_path, 2.5, 1.0)


func play_caught_buzz() -> void:
	play_bedtime()


func play_notch_up(notch: int) -> void:
	if click_paths.is_empty():
		return
	var path := click_paths[_click_toggle % click_paths.size()]
	_click_toggle += 1
	var pitch := lerpf(0.95, 1.25, clampf(float(notch) / 10.0, 0.0, 1.0))
	_play_sfx(path, 0.5, pitch)


func play_knob_strain(streak_step: int) -> void:
	if click_paths.is_empty():
		return
	var path := click_paths[_click_toggle % click_paths.size()]
	_click_toggle += 1
	_play_sfx(path, 0.5, 1.0 + float(streak_step) * 0.12)


func play_amp_snap() -> void:
	play_ui_click()


func play_amp_explode() -> void:
	_play_sfx(amp_explode_path, 2.0, 1.0)

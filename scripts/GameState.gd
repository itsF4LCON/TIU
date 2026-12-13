extends Node

signal notch_changed(n: int)
signal streak_changed(n: int)
signal crank_ready_changed(is_ready: bool)
signal song_finished

const ESCALATION_TABLE_PATH := "res://data/escalation_table.json"
const RECORDS_PATH := "user://records.cfg"

enum Difficulty { EASY, NORMAL, HARD }
var difficulty: int = Difficulty.NORMAL

var best_score: int = 0
var best_time_sec: float = -1.0
var is_new_best_time: bool = false
var is_new_best_score: bool = false
var audio_offset_ms: float = 0.0

var notch: int = 0
var streak: int = 0
var crank_ready: bool = false

var score: int = 0
var speed_bonus: int = 0
var good_hits: int = 0
var misses: int = 0
var busted_count: int = 0
var run_time_sec: float = 0.0

var base_goods_per_notch: int = 8
var goods_per_notch: int = 8
var hit_window_ms: float = 120.0
var normal_max_notch: int = 10
var snap_notch: int = 11

var is_playing: bool = false
var is_paused: bool = false
var has_snapped: bool = false
var skip_tutorial_once: bool = false

var key_lane0: Key = KEY_Z
var key_lane1: Key = KEY_X
var key_crank: Key = KEY_SPACE
var key_innocent: Key = KEY_SHIFT


func get_key_label(phys_key: Key) -> String:
	if phys_key == KEY_SPACE:
		return "SPACE"
	if phys_key == KEY_SHIFT:
		return "SHIFT"
	var s := OS.get_keycode_string(phys_key)
	return s.to_upper() if s != "" else "?"


func _ready() -> void:
	_load_rules()
	_load_records()


func _load_rules() -> void:
	if not FileAccess.file_exists(ESCALATION_TABLE_PATH):
		return
	var file := FileAccess.open(ESCALATION_TABLE_PATH, FileAccess.READ)
	if file == null:
		return
	var parsed = JSON.parse_string(file.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY:
		return
	var rules: Dictionary = parsed.get("rules", {})
	base_goods_per_notch = int(rules.get("goods_per_notch", base_goods_per_notch))
	hit_window_ms = float(rules.get("hit_window_ms", hit_window_ms))
	normal_max_notch = int(rules.get("normal_max_notch", normal_max_notch))
	snap_notch = int(rules.get("snap_notch", snap_notch))
	set_difficulty(difficulty)


func set_difficulty(diff: int) -> void:
	difficulty = diff
	match difficulty:
		Difficulty.EASY:
			goods_per_notch = maxi(3, int(round(float(base_goods_per_notch) * 0.5)))
		Difficulty.NORMAL:
			goods_per_notch = maxi(4, int(round(float(base_goods_per_notch) * 0.75)))
		_:
			goods_per_notch = base_goods_per_notch


func reset() -> void:
	notch = 0
	streak = 0
	crank_ready = false
	score = 0
	speed_bonus = 0
	good_hits = 0
	misses = 0
	busted_count = 0
	run_time_sec = 0.0
	is_playing = false
	is_paused = false
	has_snapped = false
	emit_signal("crank_ready_changed", crank_ready)
	emit_signal("streak_changed", streak)
	emit_signal("notch_changed", notch)


func start_run() -> void:
	notch = 0
	streak = 0
	crank_ready = false
	score = 0
	speed_bonus = 0
	good_hits = 0
	misses = 0
	busted_count = 0
	run_time_sec = 0.0
	is_playing = true
	is_paused = false
	has_snapped = false
	emit_signal("crank_ready_changed", crank_ready)
	emit_signal("streak_changed", streak)
	emit_signal("notch_changed", notch)


func _process(delta: float) -> void:
	if is_playing and not is_paused and not has_snapped:
		run_time_sec += delta


func register_good(is_perfect: bool = false) -> void:
	if not is_playing or has_snapped:
		return
	good_hits += 1
	# no score farming while crank_ready is full
	if crank_ready:
		return
	score += 150 if is_perfect else 100
	streak = mini(streak + 1, goods_per_notch)
	emit_signal("streak_changed", streak)
	if streak >= goods_per_notch:
		crank_ready = true
		emit_signal("crank_ready_changed", true)


func apply_speed_bonus(song_length_sec: float) -> void:
	var remaining := maxf(0.0, song_length_sec - run_time_sec)
	speed_bonus = int(round(remaining * 60.0))
	score += speed_bonus


func register_miss() -> void:
	if not is_playing or has_snapped:
		return
	misses += 1
	# keep crank_ready charged even if you whiff
	if crank_ready:
		return
	if streak != 0:
		streak = 0
		emit_signal("streak_changed", streak)


func register_busted() -> void:
	busted_count += 1
	score = maxi(0, score - 250)


func try_crank_amp() -> bool:
	if not is_playing or has_snapped or not crank_ready:
		return false
	crank_ready = false
	streak = 0
	score += 1100 if (notch + 1 >= snap_notch) else 500
	emit_signal("crank_ready_changed", false)
	emit_signal("streak_changed", streak)
	set_notch(notch + 1)
	return true


func get_rank_letter() -> String:
	if busted_count == 0 and misses <= 4 and run_time_sec <= 65.0:
		return "S"
	if busted_count == 0 and misses <= 12:
		return "A"
	if busted_count <= 1 and misses <= 22:
		return "B"
	if score >= 9500:
		return "C"
	return "D"


func record_completed_run() -> void:
	is_new_best_score = false
	is_new_best_time = false
	if score > best_score:
		best_score = score
		is_new_best_score = true
	if best_time_sec < 0.0 or run_time_sec < best_time_sec:
		best_time_sec = run_time_sec
		is_new_best_time = true
	_save_records()


func set_audio_offset_ms(ms: float) -> void:
	audio_offset_ms = clampf(ms, -250.0, 250.0)
	_save_records()


func _load_records() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(RECORDS_PATH) == OK:
		best_score = int(cfg.get_value("records", "best_score", 0))
		best_time_sec = float(cfg.get_value("records", "best_time_sec", -1.0))
		audio_offset_ms = clampf(float(cfg.get_value("settings", "audio_offset_ms", 0.0)), -250.0, 250.0)


func _save_records() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("records", "best_score", best_score)
	cfg.set_value("records", "best_time_sec", best_time_sec)
	cfg.set_value("settings", "audio_offset_ms", audio_offset_ms)
	cfg.save(RECORDS_PATH)


func set_notch(target: int) -> void:
	var clamped := clampi(target, 0, snap_notch)
	if clamped == notch and not (clamped == snap_notch and not has_snapped):
		return
	notch = clamped
	if crank_ready:
		crank_ready = false
		emit_signal("crank_ready_changed", false)
	if streak != 0:
		streak = 0
		emit_signal("streak_changed", streak)
	if notch >= snap_notch:
		has_snapped = true
	emit_signal("notch_changed", notch)


func notify_song_finished() -> void:
	emit_signal("song_finished")

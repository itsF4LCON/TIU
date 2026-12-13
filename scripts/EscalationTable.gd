class_name EscalationTable
extends Node

signal notch_applied(notch: int, entry: Dictionary)
signal snap_sequence_triggered(entry: Dictionary)

const TABLE_PATH := "res://data/escalation_table.json"

var entries: Dictionary = {}
var current_entry: Dictionary = {}

var _camera: Camera2D
var _basement: Node
var _audio_manager: AudioManager
var _zoom_tween: Tween
var _base_camera_offset: Vector2 = Vector2.ZERO
var _shake_strength: float = 0.0
var _shake_time: float = 0.0
var _punch_strength: float = 0.0


func _ready() -> void:
	load_table()


func load_table() -> void:
	entries.clear()
	if not FileAccess.file_exists(TABLE_PATH):
		return
	var file := FileAccess.open(TABLE_PATH, FileAccess.READ)
	if file == null:
		return
	var parsed = JSON.parse_string(file.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY:
		return
	var list = parsed.get("notches", [])
	if typeof(list) == TYPE_ARRAY:
		for item in list:
			if typeof(item) == TYPE_DICTIONARY and item.has("notch"):
				entries[int(item["notch"])] = item


func bind(camera: Camera2D, basement: Node, audio_manager: AudioManager) -> void:
	_camera = camera
	_basement = basement
	_audio_manager = audio_manager
	if not GameState.notch_changed.is_connected(_on_notch_changed):
		GameState.notch_changed.connect(_on_notch_changed)


func get_entry(notch_value: int) -> Dictionary:
	if entries.is_empty():
		load_table()
	return entries.get(notch_value, {})


func apply_notch(notch_value: int, immediate: bool = false) -> void:
	var entry := get_entry(notch_value)
	if entry.is_empty():
		return
	current_entry = entry

	var zoom_val := float(entry.get("camera_zoom", 1.0))
	var offset_arr = entry.get("camera_offset", [0.0, 0.0])
	var target_offset := Vector2(float(offset_arr[0]), float(offset_arr[1])) if typeof(offset_arr) == TYPE_ARRAY and offset_arr.size() >= 2 else Vector2.ZERO
	var zoom_dur := 0.01 if immediate else float(entry.get("zoom_duration", 0.5))
	var target_shake := float(entry.get("shake_strength", 0.0))
	var music_db := float(entry.get("music_volume_db", -10.0))

	_animate_camera(zoom_val, target_offset, target_shake, zoom_dur)

	if _audio_manager != null:
		_audio_manager.set_music_volume_db(music_db, zoom_dur)

	if _basement != null and _basement.has_method("apply_escalation_entry"):
		_basement.apply_escalation_entry(entry, notch_value, immediate)

	emit_signal("notch_applied", notch_value, entry)

	if bool(entry.get("snap_sequence", false)):
		emit_signal("snap_sequence_triggered", entry)


func _on_notch_changed(n: int) -> void:
	apply_notch(n, false)


func _animate_camera(zoom_val: float, target_offset: Vector2, target_shake: float, duration: float) -> void:
	if _camera == null:
		return
	if _zoom_tween != null and _zoom_tween.is_valid():
		_zoom_tween.kill()
	_zoom_tween = create_tween()
	_zoom_tween.set_parallel(true)
	_zoom_tween.set_trans(Tween.TRANS_CUBIC)
	_zoom_tween.set_ease(Tween.EASE_OUT)
	_zoom_tween.tween_property(_camera, "zoom", Vector2(zoom_val, zoom_val), duration)
	_zoom_tween.tween_property(self, "_base_camera_offset", target_offset, duration)
	_zoom_tween.tween_property(self, "_shake_strength", target_shake, duration)


func punch_camera(strength: float) -> void:
	_punch_strength = maxf(_punch_strength, strength)


func focus_amp_for_mash() -> void:
	_animate_camera(2.35, Vector2(8.0, 165.4), 2.2, 0.35)


func focus_kid_face_for_oops() -> void:
	_punch_strength = 0.0
	_shake_strength = 0.0
	if _camera != null:
		_camera.zoom = Vector2.ONE
		_base_camera_offset = Vector2.ZERO
		_camera.offset = Vector2.ZERO
	_animate_camera(5.6, Vector2(-97.0, 207.0), 0.0, 0.65)


func set_innocent_camera(active: bool) -> void:
	if active:
		_punch_strength = 0.0
		_shake_strength = 0.0
		_animate_camera(3.8, Vector2(-97.0, 218.0), 0.0, 0.18)
	elif not current_entry.is_empty():
		var zoom_val := float(current_entry.get("camera_zoom", 1.0))
		var offset_arr = current_entry.get("camera_offset", [0.0, 0.0])
		var target_offset := Vector2(float(offset_arr[0]), float(offset_arr[1])) if typeof(offset_arr) == TYPE_ARRAY and offset_arr.size() >= 2 else Vector2.ZERO
		var target_shake := float(current_entry.get("shake_strength", 0.0))
		_animate_camera(zoom_val, target_offset, target_shake, 0.22)


func _process(delta: float) -> void:
	if _camera == null:
		return
	_punch_strength = maxf(0.0, _punch_strength - delta * 42.0)
	var total_shake := _shake_strength + _punch_strength
	if total_shake > 0.01:
		_shake_time += delta * 46.0
		var shake_x := sin(_shake_time * 1.7) * total_shake + cos(_shake_time * 3.1) * total_shake * 0.4
		var shake_y := cos(_shake_time * 2.3) * total_shake + sin(_shake_time * 3.7) * total_shake * 0.4
		_camera.offset = _base_camera_offset + Vector2(shake_x, shake_y)
	else:
		_camera.offset = _base_camera_offset

class_name NoteChart
extends Control

signal note_hit(note_data: Dictionary, delta_ms: float)
signal note_missed(note_data: Dictionary, reason: String)
signal hold_started(note_data: Dictionary)
signal hold_completed(note_data: Dictionary)
signal hold_dropped(note_data: Dictionary)

@export var scroll_speed_px_per_sec: float = 520.0
@export var hit_line_x: float = 210.0
@export var hold_release_forgiveness_sec: float = 0.15
@export var note_texture: Texture2D

var chart_notes: Array[Dictionary] = []
var _raw_chart_notes: Array[Dictionary] = []
var song_length_seconds: float = 67.5
var lane_count: int = 2

var _audio_manager: AudioManager
var _active: bool = false
var _innocent_mode: bool = false
var _judged_indices: Dictionary = {}
var _active_holds: Dictionary = {}
var _lane_held: Array[bool] = [false, false]
var _hold_spark_timers: Array[float] = [0.0, 0.0]

var _lane_colors: Array[Color] = [
	Color(0.95, 0.98, 1.0, 1.0),
	Color(1.0, 0.86, 0.42, 1.0)
]
var _lane_press_anim: Array[float] = [0.0, 0.0]
var _lane_miss_anim: Array[float] = [0.0, 0.0]
var _bursts: Array[Dictionary] = []

var _feedback_text: String = ""
var _feedback_color: Color = Color.WHITE
var _feedback_timer: float = 0.0
var _feedback_lane: int = 0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func setup(audio_manager: AudioManager) -> void:
	_audio_manager = audio_manager
	load_chart(_audio_manager.chart_path)


func load_chart(path: String) -> void:
	chart_notes.clear()
	_raw_chart_notes.clear()
	_judged_indices.clear()
	_active_holds.clear()
	if not FileAccess.file_exists(path):
		return
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return
	var parsed = JSON.parse_string(file.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY:
		return
	song_length_seconds = float(parsed.get("length_seconds", 67.5))
	lane_count = maxi(1, int(parsed.get("lanes", 2)))
	var raw_notes = parsed.get("notes", [])
	if typeof(raw_notes) == TYPE_ARRAY:
		for entry in raw_notes:
			if typeof(entry) == TYPE_DICTIONARY:
				_raw_chart_notes.append({
					"time": float(entry.get("time", 0.0)),
					"lane": clampi(int(entry.get("lane", 0)), 0, lane_count - 1),
					"duration": maxf(0.0, float(entry.get("duration", 0.0)))
				})
	_raw_chart_notes.sort_custom(func(a, b):
		if is_equal_approx(a["time"], b["time"]):
			return a["lane"] < b["lane"]
		return a["time"] < b["time"]
	)
	apply_difficulty(GameState.difficulty)


func apply_difficulty(diff: int) -> void:
	chart_notes.clear()
	if diff == GameState.Difficulty.HARD:
		for n in _raw_chart_notes:
			chart_notes.append(n.duplicate())
		return

	var min_gap: float = 0.55 if diff == GameState.Difficulty.EASY else 0.26
	var last_kept_end: float = -99.0
	var last_kept_time: float = -99.0

	for n in _raw_chart_notes:
		var t: float = float(n["time"])
		var dur: float = float(n["duration"])
		# no double notes on easy/normal
		if absf(t - last_kept_time) < 0.04:
			continue
		# keep some breathing room between notes
		if (t - last_kept_time) < min_gap or (t - last_kept_end) < (min_gap * 0.65):
			continue
		chart_notes.append(n.duplicate())
		last_kept_time = t
		last_kept_end = t + dur


func start_chart() -> void:
	apply_difficulty(GameState.difficulty)
	_judged_indices.clear()
	_active_holds.clear()
	_lane_held = [false, false]
	_bursts.clear()
	_active = true
	_feedback_text = ""
	_feedback_timer = 0.0
	visible = true
	queue_redraw()


func stop_chart() -> void:
	_active = false
	_active_holds.clear()
	_lane_held = [false, false]
	queue_redraw()


func pause_chart() -> void:
	_active = false
	_active_holds.clear()
	_lane_held = [false, false]
	queue_redraw()


func resume_chart(now_sec: float) -> void:
	# skip notes right after resume so you dont get jumpscared
	for i in range(chart_notes.size()):
		if _judged_indices.has(i):
			continue
		var t: float = float(chart_notes[i]["time"])
		if t <= now_sec + 1.0:
			_judged_indices[i] = true
		else:
			break
	_active = true
	visible = true
	queue_redraw()


func is_any_hold_active() -> bool:
	return not _active_holds.is_empty()


func set_innocent_mode(enabled: bool) -> void:
	if _innocent_mode == enabled:
		return
	_innocent_mode = enabled
	if enabled:
		_active_holds.clear()
		_lane_held = [false, false]
		visible = false
	else:
		# skip next 1.35s of notes so coming back from hiding feels fair
		if _audio_manager != null:
			var now := _audio_manager.get_song_time()
			for i in range(chart_notes.size()):
				if _judged_indices.has(i):
					continue
				var t: float = float(chart_notes[i]["time"])
				if t <= now + 1.35:
					_judged_indices[i] = true
				else:
					break
		modulate.a = 1.0
		visible = true
	queue_redraw()


func _process(delta: float) -> void:
	if _feedback_timer > 0.0:
		_feedback_timer = maxf(0.0, _feedback_timer - delta)

	for i in range(2):
		_lane_press_anim[i] = maxf(0.0, _lane_press_anim[i] - delta * 6.5)
		_lane_miss_anim[i] = maxf(0.0, _lane_miss_anim[i] - delta * 4.5)

	for i in range(_bursts.size() - 1, -1, -1):
		_bursts[i]["t"] = float(_bursts[i]["t"]) + delta * 3.8
		if float(_bursts[i]["t"]) >= 1.0:
			_bursts.remove_at(i)

	if not _active or _audio_manager == null:
		return

	var now := _audio_manager.get_song_time()
	var hit_window_sec := GameState.hit_window_ms / 1000.0

	var completed_lanes: Array[int] = []
	for lane_key in _active_holds.keys():
		var lane_idx: int = int(lane_key)
		var note_idx: int = int(_active_holds[lane_key])
		var note: Dictionary = chart_notes[note_idx]
		var end_time: float = float(note["time"]) + float(note["duration"])

		_hold_spark_timers[lane_idx % 2] -= delta
		if _hold_spark_timers[lane_idx % 2] <= 0.0:
			_hold_spark_timers[lane_idx % 2] = 0.14
			_bursts.append({
				"lane": lane_idx,
				"t": 0.15,
				"color": _lane_colors[lane_idx % _lane_colors.size()]
			})

		if now >= end_time:
			completed_lanes.append(lane_idx)

	for lane_idx in completed_lanes:
		_complete_hold(lane_idx)

	for i in range(chart_notes.size()):
		if _judged_indices.has(i):
			continue
		var note_time: float = chart_notes[i]["time"]
		if now - note_time > hit_window_sec:
			_judged_indices[i] = true
			if not _innocent_mode:
				var lane_idx: int = int(chart_notes[i]["lane"])
				_lane_miss_anim[lane_idx % 2] = 1.0
				_show_feedback("MISS", Color(1.0, 0.35, 0.35, 1.0), lane_idx)
				GameState.register_miss()
				emit_signal("note_missed", chart_notes[i], "late")
		elif note_time > now + hit_window_sec:
			break

	if now >= song_length_seconds:
		stop_chart()
		GameState.notify_song_finished()
		return

	queue_redraw()


func attempt_hit(lane: int = -1) -> bool:
	if not _active or _audio_manager == null or GameState.has_snapped or _innocent_mode:
		return false

	if lane >= 0 and lane < 2:
		_lane_held[lane] = true
		_lane_press_anim[lane] = 1.0

	var now := _audio_manager.get_song_time()
	var hit_window_sec := GameState.hit_window_ms / 1000.0
	var best_idx: int = -1
	var best_abs_diff: float = INF
	var best_signed_diff: float = 0.0

	for i in range(chart_notes.size()):
		if _judged_indices.has(i):
			continue
		var note_lane: int = int(chart_notes[i]["lane"])
		if lane >= 0 and note_lane != lane:
			continue
		var diff: float = now - float(chart_notes[i]["time"])
		var abs_diff: float = absf(diff)
		if abs_diff <= hit_window_sec and abs_diff < best_abs_diff:
			best_abs_diff = abs_diff
			best_signed_diff = diff
			best_idx = i
		elif float(chart_notes[i]["time"]) - now > hit_window_sec:
			break

	if best_idx >= 0:
		_judged_indices[best_idx] = true
		var note: Dictionary = chart_notes[best_idx]
		var hit_lane: int = int(note["lane"])
		_lane_press_anim[hit_lane % 2] = 1.0
		_bursts.append({
			"lane": hit_lane,
			"t": 0.0,
			"color": _lane_colors[hit_lane % _lane_colors.size()]
		})
		var is_perfect := best_abs_diff <= 0.045
		var label := "PERFECT!" if is_perfect else "GOOD!"
		var col := Color(1.0, 0.96, 0.55, 1.0) if is_perfect else Color(0.55, 1.0, 0.68, 1.0)
		_show_feedback(label, col, hit_lane)
		GameState.register_good(is_perfect)
		emit_signal("note_hit", note, best_signed_diff * 1000.0)

		if float(note.get("duration", 0.0)) > 0.05:
			_active_holds[hit_lane] = best_idx
			_hold_spark_timers[hit_lane % 2] = 0.08
			emit_signal("hold_started", note)

		queue_redraw()
		return true
	else:
		# ghost tapping is free, dont break streak
		queue_redraw()
		return false


func release_lane(lane: int) -> void:
	if lane >= 0 and lane < 2:
		_lane_held[lane] = false

	if not _active or _audio_manager == null or GameState.has_snapped:
		return

	if not _active_holds.has(lane):
		return

	var note_idx: int = int(_active_holds[lane])
	var note: Dictionary = chart_notes[note_idx]
	var end_time: float = float(note["time"]) + float(note["duration"])
	var now := _audio_manager.get_song_time()

	if end_time - now <= hold_release_forgiveness_sec:
		_complete_hold(lane)
	else:
		_active_holds.erase(lane)
		_lane_miss_anim[lane % 2] = 1.0
		_show_feedback("DROP!", Color(1.0, 0.35, 0.35, 1.0), lane)
		GameState.register_miss()
		emit_signal("hold_dropped", note)
		emit_signal("note_missed", note, "early_release")
		queue_redraw()


func _complete_hold(lane: int) -> void:
	if not _active_holds.has(lane):
		return
	var note_idx: int = int(_active_holds[lane])
	var note: Dictionary = chart_notes[note_idx]
	_active_holds.erase(lane)
	_lane_press_anim[lane % 2] = 1.0
	_bursts.append({
		"lane": lane,
		"t": 0.0,
		"color": Color(1.0, 0.96, 0.55, 1.0)
	})
	_show_feedback("HOLD!", Color(1.0, 0.96, 0.55, 1.0), lane)
	GameState.register_good()
	emit_signal("hold_completed", note)
	queue_redraw()


func _show_feedback(text: String, color: Color, lane: int) -> void:
	_feedback_text = text
	_feedback_color = color
	_feedback_lane = clampi(lane, 0, 1)
	_feedback_timer = 0.42


func _get_lane_y(lane: int, h: float) -> float:
	return h * 0.32 if lane == 0 else h * 0.70


func _draw() -> void:
	if not visible:
		return

	var rect := get_rect()
	var w := rect.size.x
	var h := rect.size.y
	var font := get_theme_default_font()

	var y0 := _get_lane_y(0, h)
	var y1 := _get_lane_y(1, h)

	var beat_pulse: float = 0.0
	if _audio_manager != null and _active:
		var now := _audio_manager.get_song_time()
		var beat_sec := 60.0 / maxf(40.0, _audio_manager.bpm)
		beat_pulse = pow(1.0 - _audio_manager.get_beat_phase(), 3.0)
		var first_beat := int(floor((now - 0.5) / beat_sec))
		var last_beat := int(ceil((now + (w - hit_line_x) / scroll_speed_px_per_sec) / beat_sec))
		for b in range(first_beat, last_beat + 1):
			var bx := hit_line_x + (float(b) * beat_sec - now) * scroll_speed_px_per_sec
			if bx < hit_line_x - 10.0 or bx > w:
				continue
			var is_bar := (b % 4 == 0)
			if is_bar:
				draw_line(Vector2(bx, y0 - 18.0), Vector2(bx, y1 + 18.0), Color(0.0, 0.0, 0.0, 0.18), 2.0)

	draw_line(Vector2(hit_line_x, y0), Vector2(w, y0), Color(1.0, 1.0, 1.0, 0.7), 6.0)
	draw_line(Vector2(hit_line_x, y0), Vector2(w, y0), Color(0.05, 0.05, 0.08, 0.8), 2.5)
	draw_line(Vector2(hit_line_x, y1), Vector2(w, y1), Color(1.0, 1.0, 1.0, 0.7), 6.0)
	draw_line(Vector2(hit_line_x, y1), Vector2(w, y1), Color(0.05, 0.05, 0.08, 0.8), 2.5)

	if _audio_manager != null and _active:
		var now := _audio_manager.get_song_time()
		for lane_key in _active_holds.keys():
			var lane_idx: int = int(lane_key)
			var note: Dictionary = chart_notes[int(_active_holds[lane_key])]
			var end_time: float = float(note["time"]) + float(note["duration"])
			var tail_x := maxf(hit_line_x, hit_line_x + (end_time - now) * scroll_speed_px_per_sec)
			var cy := _get_lane_y(lane_idx, h)
			var col := _lane_colors[lane_idx % _lane_colors.size()]
			_draw_hold_ribbon(hit_line_x, minf(tail_x, w + 40.0), cy, col, true)

		for i in range(chart_notes.size()):
			if _judged_indices.has(i):
				continue
			var note := chart_notes[i]
			var dur: float = float(note.get("duration", 0.0))
			if dur <= 0.05:
				continue
			var head_x := hit_line_x + (float(note["time"]) - now) * scroll_speed_px_per_sec
			var tail_x := hit_line_x + (float(note["time"]) + dur - now) * scroll_speed_px_per_sec
			if tail_x < -40.0:
				continue
			if head_x > w + 60.0:
				break
			var lane_idx: int = int(note["lane"])
			var cy := _get_lane_y(lane_idx, h)
			var col := _lane_colors[lane_idx % _lane_colors.size()]
			_draw_hold_ribbon(maxf(-40.0, head_x), minf(tail_x, w + 40.0), cy, col, false)

	for lane in range(2):
		var cy := _get_lane_y(lane, h)
		var is_holding := _active_holds.has(lane)
		var press_boost := _lane_press_anim[lane] * 9.0 + (5.0 if is_holding else 0.0)
		var miss_shake := sin(_lane_miss_anim[lane] * 28.0) * _lane_miss_anim[lane] * 7.0
		var center := Vector2(hit_line_x + miss_shake, cy)
		var base_r := 23.0 + beat_pulse * 4.0 + press_boost
		var ring_col := Color(0.95, 0.2, 0.2, 1.0) if _lane_miss_anim[lane] > 0.1 else Color(0.05, 0.05, 0.08, 1.0)
		var fill_col := Color(1.0, 0.9, 0.35, 0.92) if is_holding else Color(1.0, 1.0, 1.0, 0.92)
		draw_circle(center, base_r, fill_col)
		draw_arc(center, base_r, 0.0, TAU, 32, ring_col, 4.5, true)
		if font != null:
			var lbl := GameState.get_key_label(GameState.key_lane0 if lane == 0 else GameState.key_lane1)
			if lbl.length() > 3:
				lbl = lbl.substr(0, 3)
			var fsz := 22 if lbl.length() == 1 else (16 if lbl.length() == 2 else 13)
			var x_off := -7.0 if lbl.length() == 1 else (-10.0 if lbl.length() == 2 else -13.0)
			draw_string(font, center + Vector2(x_off, 7.0), lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz, ring_col)

	var pip_x := hit_line_x - 56.0
	var pip_count := maxi(1, GameState.goods_per_notch)
	var pip_start_y := h * 0.16 if pip_count > 6 else h * 0.24
	var pip_span_y := h * 0.72 if pip_count > 6 else h * 0.56
	var pip_step_y := pip_span_y / float(maxi(1, pip_count - 1))
	var base_filled_r := 4.8 if pip_count > 6 else 8.0
	var base_empty_r := 3.5 if pip_count > 6 else 6.0
	var ready_r := 5.8 if pip_count > 6 else 9.5
	for p in range(pip_count):
		var py := pip_start_y + float(p) * pip_step_y
		var filled := p < GameState.streak or GameState.crank_ready
		var pip_col := Color(1.0, 0.85, 0.2, 1.0) if filled else Color(1.0, 1.0, 1.0, 0.85)
		if GameState.crank_ready:
			pip_col = Color(1.0, 0.42, 0.18, 1.0) if GameState.notch >= GameState.normal_max_notch else Color(0.35, 0.95, 0.5, 1.0)
		elif GameState.notch >= GameState.normal_max_notch and filled:
			pip_col = Color(1.0, 0.42, 0.18, 1.0)
		var r := (ready_r + beat_pulse * 1.8) if GameState.crank_ready else (base_filled_r if filled else base_empty_r)
		draw_circle(Vector2(pip_x, py), r, pip_col)
		draw_arc(Vector2(pip_x, py), r, 0.0, TAU, 16, Color(0.05, 0.05, 0.08, 1.0), 1.8 if pip_count > 6 else 2.5, true)

	var badge_center := Vector2(hit_line_x - 118.0, h * 0.51)
	var badge_r := 34.0 + (beat_pulse * 5.0 if GameState.crank_ready else beat_pulse * 1.5)
	var badge_fill := Color(1.0, 0.9, 0.3, 0.96) if GameState.crank_ready else Color(1.0, 1.0, 1.0, 0.94)
	if GameState.crank_ready and GameState.notch >= GameState.normal_max_notch:
		badge_fill = Color(1.0, 0.48, 0.2, 0.98)
	draw_circle(badge_center, badge_r, badge_fill)
	draw_arc(badge_center, badge_r, 0.0, TAU, 36, Color(0.05, 0.05, 0.08, 1.0), 4.5, true)
	if font != null:
		var num_str := "?" if GameState.notch >= GameState.snap_notch else str(GameState.notch)
		var num_x_off := -15.0 if num_str.length() >= 2 else -8.0
		draw_string(font, badge_center + Vector2(-18.0, -14.0), "AMP", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.08, 0.08, 0.1, 1.0))
		draw_string(font, badge_center + Vector2(num_x_off, 14.0), num_str, HORIZONTAL_ALIGNMENT_LEFT, -1, 28, Color(0.05, 0.05, 0.08, 1.0))
		if GameState.crank_ready:
			var sp_col := Color(0.95, 0.28, 0.1, 1.0) if GameState.notch >= GameState.normal_max_notch else Color(0.05, 0.05, 0.08, 1.0)
			var sp_lbl := "[%s]" % GameState.get_key_label(GameState.key_crank)
			draw_string(font, badge_center + Vector2(-float(sp_lbl.length()) * 4.0, badge_r + 18.0), sp_lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, sp_col)

	for b in _bursts:
		var t: float = float(b["t"])
		var cy := _get_lane_y(int(b["lane"]), h)
		var col: Color = b["color"]
		col.a = (1.0 - t) * 0.9
		draw_arc(Vector2(hit_line_x, cy), 24.0 + t * 44.0, 0.0, TAU, 28, col, 4.0 * (1.0 - t) + 1.0, true)

	if _audio_manager != null and _active:
		var now := _audio_manager.get_song_time()
		var note_r := 18.0
		var visible_notes: Array[Dictionary] = []
		for i in range(chart_notes.size()):
			if _judged_indices.has(i):
				continue
			var note := chart_notes[i]
			var dt: float = float(note["time"]) - now
			var x := hit_line_x + dt * scroll_speed_px_per_sec
			if x < -50.0:
				continue
			if x > w + 60.0:
				break
			visible_notes.append({"x": x, "lane": int(note["lane"]), "time": float(note["time"])})

		for i in range(visible_notes.size() - 1):
			if is_equal_approx(float(visible_notes[i]["time"]), float(visible_notes[i + 1]["time"])):
				var cx: float = float(visible_notes[i]["x"])
				draw_line(Vector2(cx, y0), Vector2(cx, y1), Color(1.0, 0.95, 0.7, 0.85), 5.0)

		for vn in visible_notes:
			var x: float = float(vn["x"])
			var lane_idx: int = int(vn["lane"])
			var y := _get_lane_y(lane_idx, h)
			var tint := _lane_colors[lane_idx % _lane_colors.size()]
			var note_r_draw := 21.0
			var note_rect := Rect2(x - note_r_draw, y - note_r_draw, note_r_draw * 2.0, note_r_draw * 2.0)
			if note_texture != null:
				draw_texture_rect(note_texture, note_rect, false, tint)
			else:
				draw_circle(Vector2(x, y), note_r, tint)
				draw_arc(Vector2(x, y), note_r + 1.0, 0.0, TAU, 24, Color(0.05, 0.05, 0.08, 0.9), 2.5, true)

	if _feedback_timer > 0.0 and _feedback_text != "" and font != null:
		var col := _feedback_color
		col.a = clampf(_feedback_timer / 0.42, 0.0, 1.0)
		var fy := _get_lane_y(_feedback_lane, h) - 30.0 - (1.0 - _feedback_timer / 0.42) * 14.0
		draw_string(font, Vector2(hit_line_x - 36.0, maxf(22.0, fy)), _feedback_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, col)


func _draw_hold_ribbon(start_x: float, end_x: float, cy: float, col: Color, is_active: bool) -> void:
	if end_x <= start_x:
		return
	var half_h := 12.0 if is_active else 9.0
	var outline_h := half_h + 2.5
	var outer_col := col
	outer_col.a = 0.95 if is_active else 0.8
	draw_rect(Rect2(start_x, cy - outline_h, end_x - start_x, outline_h * 2.0), Color(0.05, 0.05, 0.08, 0.85), true)
	draw_rect(Rect2(start_x, cy - half_h, end_x - start_x, half_h * 2.0), outer_col, true)
	draw_circle(Vector2(end_x, cy), half_h, outer_col)
	draw_arc(Vector2(end_x, cy), half_h + 1.0, 0.0, TAU, 16, Color(0.05, 0.05, 0.08, 0.9), 2.5, true)

extends Node

const DEBUG_KEYS_ENABLED := true

const ALBUM_URL := "https://soundcloud.com/jannescambier/sets/im-the-fish-in-a-tank?si=728783072732490694d19f7b32b646d4&utm_source=clipboard&utm_medium=text&utm_campaign=social_sharing"
const OST_ARTIST_NAME := "Jimmy Kobaine"
const OST_ARTIST_URL := "https://soundcloud.com/immyobaine"

const RANK_TEXTURES := {
	"S": preload("res://art/rank_s.png"),
	"A": preload("res://art/rank_a.png"),
	"B": preload("res://art/rank_b.png"),
	"C": preload("res://art/rank_c.png"),
	"D": preload("res://art/rank_d.png"),
}

const INNOCENT_EXCUSES: Array[String] = [
	"hhm yes words.",
	"very good book.",
	"i'm not built for this"
]

const BUSTED_LINES: Array[String] = [
	"grounded. (-1 amp)"
]

enum CheckState { IDLE, WARNING, CHECKING, RESOLVED }

@export var title_frames: Array[Texture2D] = []
@export var tutorial_frames: Array[Texture2D] = []
@export var end_frames: Array[Texture2D] = []
@export var diff_style_selected_normal: StyleBoxFlat
@export var diff_style_selected_hover: StyleBoxFlat
@export var diff_style_unselected_normal: StyleBoxFlat
@export var diff_style_unselected_hover: StyleBoxFlat

@onready var basement: Basement = $World/Basement
@onready var audio_manager: AudioManager = $AudioManager
@onready var escalation_table: EscalationTable = $EscalationTable
@onready var note_chart: NoteChart = $CanvasLayer/NoteChart
@onready var hud: Control = $CanvasLayer/HUD
@onready var crank_prompt: Label = $CanvasLayer/HUD/CrankPrompt
@onready var check_vignette: ColorRect = $CanvasLayer/HUD/CheckVignette
@onready var check_banner: Panel = $CanvasLayer/HUD/CheckBanner
@onready var check_label: Label = $CanvasLayer/HUD/CheckBanner/CheckLabel
@onready var check_bar: ProgressBar = $CanvasLayer/HUD/CheckBanner/CheckBar
@onready var innocent_bubble: Label = $CanvasLayer/HUD/InnocentBubble
@onready var tutorial_overlay: ColorRect = $CanvasLayer/TutorialOverlay
@onready var tutorial_art: TextureRect = $CanvasLayer/TutorialOverlay/TutorialArt
@onready var mash_overlay: Panel = $CanvasLayer/MashOverlay
@onready var mash_label: Label = $CanvasLayer/MashOverlay/MashLabel
@onready var mash_bar: ProgressBar = $CanvasLayer/MashOverlay/MashBar
@onready var title_overlay: Control = $CanvasLayer/TitleOverlay
@onready var title_art: TextureRect = $CanvasLayer/TitleOverlay/TitleArt
@onready var diff_easy_btn: Button = $CanvasLayer/TitleOverlay/DifficultyPanel/VBoxContainer/ButtonsRow/EasyButton
@onready var diff_normal_btn: Button = $CanvasLayer/TitleOverlay/DifficultyPanel/VBoxContainer/ButtonsRow/NormalButton
@onready var diff_hard_btn: Button = $CanvasLayer/TitleOverlay/DifficultyPanel/VBoxContainer/ButtonsRow/HardButton
@onready var _diff_desc_label: Label = $CanvasLayer/TitleOverlay/DifficultyPanel/VBoxContainer/DescLabel
@onready var flash_rect: ColorRect = $CanvasLayer/FlashRect
@onready var oops_label: Label = $CanvasLayer/OopsLabel
@onready var countdown_label: Label = $CanvasLayer/CountdownLabel
@onready var _ost_shoutout_panel: PanelContainer = $CanvasLayer/OstShoutoutPopup
@onready var _menu_button: Button = $CanvasLayer/MenuButton
@onready var _pause_overlay: ColorRect = $CanvasLayer/PauseOverlay
@onready var _pause_title_label: Label = $CanvasLayer/PauseOverlay/PauseBox/VBoxContainer/PauseTitleLabel
@onready var _volume_label: Label = $CanvasLayer/PauseOverlay/PauseBox/VBoxContainer/VolumeLabel
@onready var _volume_slider: HSlider = $CanvasLayer/PauseOverlay/PauseBox/VBoxContainer/VolumeSlider
@onready var _pause_mute_btn: Button = $CanvasLayer/PauseOverlay/PauseBox/VBoxContainer/PauseMuteButton
@onready var _offset_label: Label = $CanvasLayer/PauseOverlay/PauseBox/VBoxContainer/OffsetLabel
@onready var _offset_slider: HSlider = $CanvasLayer/PauseOverlay/PauseBox/VBoxContainer/OffsetSlider
@onready var _bind_lane0_btn: Button = $CanvasLayer/PauseOverlay/PauseBox/VBoxContainer/KeybindsGrid/BindLane0Button
@onready var _bind_lane1_btn: Button = $CanvasLayer/PauseOverlay/PauseBox/VBoxContainer/KeybindsGrid/BindLane1Button
@onready var _bind_crank_btn: Button = $CanvasLayer/PauseOverlay/PauseBox/VBoxContainer/KeybindsGrid/BindCrankButton
@onready var _bind_innocent_btn: Button = $CanvasLayer/PauseOverlay/PauseBox/VBoxContainer/KeybindsGrid/BindInnocentButton
@onready var _pause_resume_btn: Button = $CanvasLayer/PauseOverlay/PauseBox/VBoxContainer/PauseResumeButton
@onready var _pause_restart_btn: Button = $CanvasLayer/PauseOverlay/PauseBox/VBoxContainer/PauseRestartButton
@onready var _pause_title_btn: Button = $CanvasLayer/PauseOverlay/PauseBox/VBoxContainer/PauseTitleButton
@onready var ending_overlay: ColorRect = $CanvasLayer/EndingOverlay
@onready var end_art: TextureRect = $CanvasLayer/EndingOverlay/EndArt
@onready var score_box: VBoxContainer = $CanvasLayer/EndingOverlay/ScoreBox
@onready var score_value_label: Label = $CanvasLayer/EndingOverlay/ScoreBox/ScoreValue
@onready var stats_label: Label = $CanvasLayer/EndingOverlay/ScoreBox/StatsLabel
@onready var _best_label: Label = $CanvasLayer/EndingOverlay/ScoreBox/BestRecordLabel
@onready var replay_button: Button = $CanvasLayer/EndingOverlay/ReplayButton
@onready var _rank_container: Control = $CanvasLayer/EndingOverlay/RankBadgeHolder
@onready var _rank_tex_rect: TextureRect = $CanvasLayer/EndingOverlay/RankBadgeHolder/RankTexture
@onready var _rank_fallback_label: Label = $CanvasLayer/EndingOverlay/RankBadgeHolder/RankFallbackLabel
@onready var _fail_overlay: ColorRect = $CanvasLayer/FailOverlay

var _ignore_click_this_frame: bool = false
var _ending_started: bool = false
var _web_audio_unlocked: bool = false
var _fail_active: bool = false
var _pause_open: bool = false
var _pause_from_gameplay: bool = false
var _paused_song_time: float = 0.0
var _rebinding_action: String = ""
var _bind_buttons: Dictionary = {}
var _ost_shoutout_tween: Tween
var _diff_buttons: Dictionary = {}
var _title_frames: Array[Texture2D] = []
var _title_anim_timer: float = 0.0
var _title_frame_idx: int = 0
var _end_frames: Array[Texture2D] = []
var _end_anim_timer: float = 0.0
var _end_frame_idx: int = 0

var _countdown_active: bool = false
var _tutorial_art_active: bool = false
var _tutorial_frames: Array[Texture2D] = []
var _tutorial_slide_idx: int = 0
var _check_pulse_time: float = 0.0

var _mash_active: bool = false
var _mash_progress: float = 0.0

var _is_acting_innocent: bool = false
var _check_state: int = CheckState.IDLE
var _check_timer: float = 8.0
var _check_duration: float = 1.65
var _check_grace: float = 0.0
var _excuse_idx: int = 0
var _busted_line_idx: int = 0


func _ready() -> void:
	note_chart.setup(audio_manager)
	note_chart.visible = false
	hud.visible = false
	mash_overlay.visible = false
	title_overlay.visible = true
	flash_rect.visible = false
	flash_rect.modulate.a = 0.0
	ending_overlay.visible = false
	ending_overlay.modulate.a = 0.0
	replay_button.modulate.a = 0.0
	replay_button.disabled = true

	_load_optional_screen_art()
	_setup_difficulty_selector()
	_setup_pause_and_menu_ui()
	_setup_end_rank_and_best_ui()

	escalation_table.bind(basement.camera, basement, audio_manager)
	escalation_table.apply_notch(0, true)

	GameState.notch_changed.connect(_on_notch_changed)
	GameState.streak_changed.connect(_on_streak_changed)
	GameState.crank_ready_changed.connect(_on_crank_ready_changed)
	GameState.song_finished.connect(_on_song_finished)
	note_chart.note_hit.connect(_on_note_hit)
	note_chart.note_missed.connect(_on_note_missed)
	note_chart.hold_started.connect(_on_hold_started)
	note_chart.hold_completed.connect(_on_hold_completed)
	note_chart.hold_dropped.connect(_on_hold_dropped)
	escalation_table.snap_sequence_triggered.connect(_on_snap_sequence_triggered)

	if GameState.skip_tutorial_once:
		GameState.skip_tutorial_once = false
		title_overlay.visible = false
		tutorial_overlay.visible = false
		_start_countdown_then_song()
	elif not OS.has_feature("web"):
		audio_manager.start_menu_music()


func _load_optional_screen_art() -> void:
	_title_frames = title_frames.duplicate()
	if not _title_frames.is_empty():
		title_art.texture = _title_frames[0]
		title_art.visible = true
		(title_overlay as ColorRect).color = Color(1.0, 1.0, 1.0, 1.0)

	_tutorial_frames = tutorial_frames.duplicate()
	if not _tutorial_frames.is_empty():
		tutorial_art.texture = _tutorial_frames[0]

	_end_frames = end_frames.duplicate()
	if not _end_frames.is_empty():
		end_art.texture = _end_frames[0]
		end_art.visible = true


func _on_album_shoutout_pressed() -> void:
	_ignore_click_this_frame = true
	OS.shell_open(ALBUM_URL)


func _on_ost_link_pressed() -> void:
	_ignore_click_this_frame = true
	OS.shell_open(OST_ARTIST_URL)


func _setup_difficulty_selector() -> void:
	_diff_buttons = {
		GameState.Difficulty.EASY: diff_easy_btn,
		GameState.Difficulty.NORMAL: diff_normal_btn,
		GameState.Difficulty.HARD: diff_hard_btn,
	}
	_refresh_difficulty_buttons()


func _on_difficulty_selected(diff_id: int) -> void:
	_ignore_click_this_frame = true
	GameState.set_difficulty(diff_id)
	note_chart.apply_difficulty(diff_id)
	audio_manager.play_ui_click()
	_refresh_difficulty_buttons()


func _refresh_difficulty_buttons() -> void:
	for diff_id in _diff_buttons.keys():
		var dbtn: Button = _diff_buttons[diff_id]
		var selected: bool = (int(diff_id) == GameState.difficulty)
		var norm: StyleBoxFlat = diff_style_selected_normal if selected else diff_style_unselected_normal
		var hov: StyleBoxFlat = diff_style_selected_hover if selected else diff_style_unselected_hover
		dbtn.add_theme_stylebox_override("normal", norm)
		dbtn.add_theme_stylebox_override("hover", hov)
		dbtn.add_theme_stylebox_override("pressed", hov)
		dbtn.add_theme_stylebox_override("focus", norm)
		var txt_col := Color(1.0, 1.0, 1.0, 1.0) if selected else Color(0.05, 0.05, 0.08, 1.0)
		dbtn.add_theme_color_override("font_color", txt_col)
		dbtn.add_theme_color_override("font_hover_color", txt_col)

	var count: int = note_chart.chart_notes.size()
	var per_notch: int = GameState.goods_per_notch
	match GameState.difficulty:
		GameState.Difficulty.EASY:
			_diff_desc_label.text = "Chill | %d notes | %d/notch" % [count, per_notch]
		GameState.Difficulty.HARD:
			_diff_desc_label.text = "Full chart | %d notes | %d/notch" % [count, per_notch]
		_:
			_diff_desc_label.text = "Balanced | %d notes | %d/notch" % [count, per_notch]


func _show_ost_shoutout_popup() -> void:
	if _ost_shoutout_tween != null and _ost_shoutout_tween.is_valid():
		_ost_shoutout_tween.kill()

	_ost_shoutout_panel.visible = true
	_ost_shoutout_panel.modulate.a = 0.0
	_ost_shoutout_panel.offset_top = -90.0
	_ost_shoutout_panel.offset_bottom = 6.0

	_ost_shoutout_tween = create_tween()
	_ost_shoutout_tween.set_parallel(true)
	_ost_shoutout_tween.tween_property(_ost_shoutout_panel, "modulate:a", 1.0, 0.3).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_ost_shoutout_tween.tween_property(_ost_shoutout_panel, "offset_top", 18.0, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_ost_shoutout_tween.tween_property(_ost_shoutout_panel, "offset_bottom", 114.0, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_ost_shoutout_tween.chain().tween_interval(6.0)
	_ost_shoutout_tween.chain().tween_property(_ost_shoutout_panel, "modulate:a", 0.0, 0.45).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	_ost_shoutout_tween.tween_property(_ost_shoutout_panel, "offset_top", -90.0, 0.45).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	_ost_shoutout_tween.tween_property(_ost_shoutout_panel, "offset_bottom", 6.0, 0.45).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	_ost_shoutout_tween.chain().tween_callback(func(): _ost_shoutout_panel.visible = false)


func _on_start_pressed() -> void:
	_ignore_click_this_frame = true
	audio_manager.play_start_sfx() # unlocks browser audio on click
	audio_manager.start_menu_music()
	title_overlay.visible = false
	if not _tutorial_frames.is_empty():
		_tutorial_art_active = true
		_tutorial_slide_idx = 0
		tutorial_art.texture = _tutorial_frames[0]
		tutorial_overlay.visible = true
	else:
		_start_countdown_then_song()


func _advance_tutorial_slide() -> void:
	_tutorial_slide_idx += 1
	if _tutorial_slide_idx >= _tutorial_frames.size():
		_tutorial_art_active = false
		tutorial_overlay.visible = false
		_start_countdown_then_song()
	else:
		tutorial_art.texture = _tutorial_frames[_tutorial_slide_idx]
		audio_manager.play_ui_click()


func _setup_pause_and_menu_ui() -> void:
	_ost_shoutout_panel.visible = false
	_ost_shoutout_panel.modulate.a = 0.0
	_pause_overlay.visible = false
	_fail_overlay.visible = false

	_volume_slider.set_value_no_signal(audio_manager.get_master_volume_linear())
	_update_volume_label(_volume_slider.value)
	_update_mute_button_text()

	_offset_slider.set_value_no_signal(GameState.audio_offset_ms)
	_update_offset_label(_offset_slider.value)

	_bind_buttons = {
		"lane0": _bind_lane0_btn,
		"lane1": _bind_lane1_btn,
		"crank": _bind_crank_btn,
		"innocent": _bind_innocent_btn,
	}
	_refresh_keybind_buttons()


func _on_menu_button_pressed() -> void:
	_ignore_click_this_frame = true
	_toggle_pause_menu()


func _on_pause_mute_pressed() -> void:
	_ignore_click_this_frame = true
	var is_muted := audio_manager.toggle_user_mute()
	_volume_slider.set_value_no_signal(0.0 if is_muted else audio_manager.get_master_volume_linear())
	_update_volume_label(_volume_slider.value)
	_update_mute_button_text()


func _on_bind_button_pressed(action_name: String) -> void:
	_ignore_click_this_frame = true
	_begin_rebind(action_name)


func _on_pause_resume_pressed() -> void:
	_ignore_click_this_frame = true
	_close_pause_menu()


func _on_pause_restart_pressed() -> void:
	_ignore_click_this_frame = true
	_pause_open = false
	_pause_overlay.visible = false
	_on_replay_pressed()


func _on_pause_title_pressed() -> void:
	_ignore_click_this_frame = true
	_pause_open = false
	_pause_overlay.visible = false
	audio_manager.stop_music()
	audio_manager.stop_bgm(0.0)
	GameState.reset()
	GameState.skip_tutorial_once = false
	get_tree().reload_current_scene()


func _on_volume_slider_changed(val: float) -> void:
	audio_manager.set_master_volume_linear(val)
	_update_volume_label(val)
	_update_mute_button_text()


func _update_mute_button_text() -> void:
	_pause_mute_btn.text = "UNMUTE" if AudioServer.is_bus_mute(0) else "MUTE"


func _begin_rebind(action_name: String) -> void:
	_rebinding_action = action_name
	_refresh_keybind_buttons()


func _apply_rebind(phys_key: Key) -> void:
	match _rebinding_action:
		"lane0":
			GameState.key_lane0 = phys_key
		"lane1":
			GameState.key_lane1 = phys_key
		"crank":
			GameState.key_crank = phys_key
		"innocent":
			GameState.key_innocent = phys_key
	_rebinding_action = ""
	_refresh_keybind_buttons()
	if crank_prompt.visible:
		_update_crank_prompt_text()
	note_chart.queue_redraw()
	audio_manager.play_ui_click()


func _refresh_keybind_buttons() -> void:
	var entries := {
		"lane0": ["TOP", GameState.key_lane0],
		"lane1": ["BOT", GameState.key_lane1],
		"crank": ["CRANK", GameState.key_crank],
		"innocent": ["HIDE", GameState.key_innocent]
	}
	for act in entries.keys():
		if not _bind_buttons.has(act):
			continue
		var btn: Button = _bind_buttons[act]
		if _rebinding_action == act:
			btn.text = "%s: [PRESS KEY]" % entries[act][0]
		else:
			btn.text = "%s: [ %s ]" % [entries[act][0], GameState.get_key_label(entries[act][1])]


func _update_volume_label(val: float) -> void:
	_volume_label.text = "VOLUME: %d%%" % int(round(clampf(val, 0.0, 1.0) * 100.0))


func _on_offset_slider_changed(ms: float) -> void:
	GameState.set_audio_offset_ms(ms)
	_update_offset_label(ms)


func _update_offset_label(ms: float) -> void:
	var i := int(round(ms))
	var sign_str := "+" if i > 0 else ""
	_offset_label.text = "AUDIO OFFSET: %s%dms (Bluetooth +)" % [sign_str, i]


func _toggle_pause_menu() -> void:
	if _pause_open:
		_close_pause_menu()
	else:
		_open_pause_menu()


func _open_pause_menu() -> void:
	if _pause_open or _countdown_active or _fail_active or _mash_active:
		return
	var in_gameplay := GameState.is_playing and not GameState.has_snapped
	var on_end_screen := ending_overlay.visible and not replay_button.disabled
	if not in_gameplay and not title_overlay.visible and not on_end_screen:
		return

	_pause_open = true
	_pause_from_gameplay = in_gameplay
	_rebinding_action = ""
	_volume_slider.set_value_no_signal(audio_manager.get_master_volume_linear())
	_update_volume_label(_volume_slider.value)
	_offset_slider.set_value_no_signal(GameState.audio_offset_ms)
	_update_offset_label(GameState.audio_offset_ms)
	_update_mute_button_text()
	_refresh_keybind_buttons()

	if in_gameplay:
		GameState.is_paused = true
		_set_acting_innocent(false)
		_paused_song_time = audio_manager.pause_music()
		note_chart.pause_chart()
		_pause_title_label.text = "PAUSED"
		_pause_resume_btn.text = "RESUME"
		_pause_restart_btn.visible = true
		_pause_title_btn.visible = true
	elif on_end_screen:
		_pause_title_label.text = "MENU"
		_pause_resume_btn.text = "CLOSE"
		_pause_restart_btn.visible = false
		_pause_title_btn.visible = true
	else:
		_pause_title_label.text = "MENU"
		_pause_resume_btn.text = "CLOSE"
		_pause_restart_btn.visible = false
		_pause_title_btn.visible = false

	_pause_overlay.visible = true
	audio_manager.play_ui_click()


func _close_pause_menu() -> void:
	if not _pause_open:
		return
	_rebinding_action = ""
	_pause_open = false
	_pause_overlay.visible = false
	audio_manager.play_ui_click()
	if _pause_from_gameplay:
		_start_countdown_then_song(true)


func _start_countdown_then_song(is_resume: bool = false) -> void:
	if _countdown_active:
		return
	_countdown_active = true
	if not is_resume:
		audio_manager.stop_bgm(0.35)
		_show_ost_shoutout_popup()
	hud.visible = true
	note_chart.visible = false
	countdown_label.visible = true
	countdown_label.text = ""

	var has_voice := audio_manager.play_countdown_voice()
	var steps: Array[Dictionary] = []
	if has_voice:
		# synced to countdown.mp3: Ready (0.15s), 3 (1.00s), 2 (1.45s), 1 (1.85s), GO (2.35s)
		steps = [
			{"delay": 0.15, "text": "Ready?", "go": false},
			{"delay": 0.85, "text": "3", "go": false},
			{"delay": 0.45, "text": "2", "go": false},
			{"delay": 0.40, "text": "1", "go": false},
			{"delay": 0.50, "text": "GO!", "go": true}
		]
	else:
		var beat_sec := 60.0 / maxf(60.0, audio_manager.bpm)
		steps = [
			{"delay": 0.0, "text": "Ready?", "go": false},
			{"delay": beat_sec * 1.4, "text": "3", "go": false},
			{"delay": beat_sec, "text": "2", "go": false},
			{"delay": beat_sec, "text": "1", "go": false},
			{"delay": beat_sec, "text": "GO!", "go": true}
		]

	var tw := create_tween()
	for s in steps:
		var wait_d: float = float(s["delay"])
		var txt: String = str(s["text"])
		var is_go: bool = bool(s["go"])
		if wait_d > 0.0:
			tw.tween_interval(wait_d)
		tw.tween_callback(func():
			countdown_label.text = txt
			countdown_label.scale = Vector2(1.35, 1.35)
			var pop := create_tween()
			pop.tween_property(countdown_label, "scale", Vector2.ONE, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			if is_go:
				if is_resume:
					GameState.is_paused = false
					audio_manager.resume_music_at(_paused_song_time)
					note_chart.resume_chart(_paused_song_time)
				else:
					_begin_song_now()
		)
	tw.tween_interval(0.55)
	tw.tween_callback(func():
		countdown_label.visible = false
		_countdown_active = false
	)


func _begin_song_now() -> void:
	hud.visible = true
	note_chart.visible = true
	GameState.start_run()
	var start_entry := escalation_table.get_entry(0)
	var start_db := float(start_entry.get("music_volume_db", -10.0))
	audio_manager.start_music(start_db)
	note_chart.start_chart()


func _start_mash_event() -> void:
	if _mash_active or GameState.has_snapped:
		return
	_mash_active = true
	_mash_progress = 18.0
	_set_acting_innocent(false)
	_check_state = CheckState.IDLE
	check_banner.visible = false
	check_vignette.visible = false
	note_chart.stop_chart()
	note_chart.visible = false
	crank_prompt.visible = false
	mash_label.text = "MASH [%s] TO SNAP PAST 10!!" % GameState.get_key_label(GameState.key_crank)
	mash_overlay.visible = true
	mash_bar.value = _mash_progress
	escalation_table.focus_amp_for_mash()
	basement.strain_knob_at_max(4)
	audio_manager.play_knob_strain(3)


func _register_mash_hit() -> void:
	if not _mash_active:
		return
	_mash_progress = minf(100.0, _mash_progress + 11.5)
	mash_bar.value = _mash_progress
	mash_label.scale = Vector2(1.08, 1.08)
	var tw := create_tween()
	tw.tween_property(mash_label, "scale", Vector2.ONE, 0.1)
	basement.strain_knob_at_max(4)
	audio_manager.play_knob_strain(mini(4, int(_mash_progress / 25.0) + 1))
	escalation_table.punch_camera(3.5 + _mash_progress * 0.05)

	if _mash_progress >= 100.0:
		_mash_active = false
		mash_overlay.visible = false
		GameState.try_crank_amp()


func _on_replay_pressed() -> void:
	audio_manager.stop_bgm(0.0)
	GameState.reset()
	GameState.skip_tutorial_once = true
	get_tree().reload_current_scene()


func _process(delta: float) -> void:
	_ignore_click_this_frame = false

	var on_end_screen := ending_overlay.visible and not replay_button.disabled
	var can_show_menu := (title_overlay.visible or on_end_screen or (GameState.is_playing and not GameState.has_snapped)) and not _countdown_active and not _fail_active and not _mash_active and not _tutorial_art_active
	_menu_button.visible = can_show_menu

	if title_overlay.visible and _title_frames.size() > 1:
		_title_anim_timer += delta
		if _title_anim_timer >= 0.28:
			_title_anim_timer -= 0.28
			_title_frame_idx = (_title_frame_idx + 1) % _title_frames.size()
			title_art.texture = _title_frames[_title_frame_idx]
		return

	if ending_overlay.visible and _end_frames.size() > 1:
		_end_anim_timer += delta
		if _end_anim_timer >= 0.36:
			_end_anim_timer -= 0.36
			_end_frame_idx = (_end_frame_idx + 1) % _end_frames.size()
			end_art.texture = _end_frames[_end_frame_idx]

	if _mash_active:
		_mash_progress = maxf(0.0, _mash_progress - delta * 14.0)
		mash_bar.value = _mash_progress
		return

	if _pause_open:
		return

	if GameState.is_playing and not GameState.is_paused and not GameState.has_snapped:
		var pulse := pow(1.0 - audio_manager.get_beat_phase(), 3.0)
		if crank_prompt.visible:
			crank_prompt.scale = Vector2.ONE * (1.0 + pulse * 0.14)
		_update_parent_check(delta)


func _set_acting_innocent(active: bool) -> void:
	if _is_acting_innocent == active:
		return
	_is_acting_innocent = active
	audio_manager.set_innocent_mute(active)
	note_chart.set_innocent_mode(active)
	escalation_table.set_innocent_camera(active)
	if active:
		basement.set_innocent(true)
		var idx := _excuse_idx % INNOCENT_EXCUSES.size()
		innocent_bubble.text = INNOCENT_EXCUSES[idx]
		_excuse_idx += 1
		innocent_bubble.visible = true
		audio_manager.play_innocent_voice(idx)
	else:
		basement.set_innocent(false)
		innocent_bubble.visible = false


func _update_parent_check(delta: float) -> void:
	if GameState.notch < 2:
		check_banner.visible = false
		check_vignette.visible = false
		return

	_check_pulse_time += delta * 14.0

	match _check_state:
		CheckState.IDLE:
			check_vignette.visible = false
			_check_timer -= delta
			if _check_timer <= 0.0:
				_check_state = CheckState.WARNING
				_check_duration = 2.25
				_check_timer = _check_duration
				check_banner.visible = true
				check_vignette.visible = true
				check_label.text = "footsteps... (hold %s)" % GameState.get_key_label(GameState.key_innocent)
				check_label.add_theme_color_override("font_color", Color(0.0, 0.0, 0.0, 1.0))
				check_bar.visible = true
				check_bar.value = 100.0
				escalation_table.punch_camera(3.5)
		CheckState.WARNING:
			_check_timer -= delta
			check_bar.value = clampf((_check_timer / _check_duration) * 100.0, 0.0, 100.0)
			var flash_a := 0.10 + absf(sin(_check_pulse_time)) * 0.22
			check_vignette.color = Color(1.0, 0.72, 0.12, flash_a)
			check_banner.scale = Vector2.ONE * (1.0 + absf(sin(_check_pulse_time)) * 0.06)
			if _check_timer <= 0.0:
				_check_state = CheckState.CHECKING
				_check_duration = 1.9
				_check_timer = _check_duration
				_check_grace = 0.35
				check_banner.scale = Vector2.ONE
				check_bar.value = 100.0
		CheckState.CHECKING:
			_check_timer -= delta
			_check_grace = maxf(0.0, _check_grace - delta)
			check_bar.value = clampf((_check_timer / _check_duration) * 100.0, 0.0, 100.0)
			if _is_acting_innocent:
				check_label.text = "almost in the clear..."
				check_label.add_theme_color_override("font_color", Color(0.0, 0.0, 0.0, 1.0))
				check_vignette.color = Color(0.1, 0.1, 0.1, 0.18)
			else:
				check_label.text = "parents checking..."
				check_label.add_theme_color_override("font_color", Color(0.85, 0.08, 0.08, 1.0))
				check_vignette.color = Color(1.0, 0.15, 0.1, 0.28)
			if not _is_acting_innocent and _check_grace <= 0.0:
				_check_state = CheckState.RESOLVED
				_check_timer = 1.5
				check_bar.visible = false
				check_vignette.color = Color(1.0, 0.1, 0.1, 0.36)
				check_label.text = BUSTED_LINES[_busted_line_idx % BUSTED_LINES.size()]
				_busted_line_idx += 1
				check_label.add_theme_color_override("font_color", Color(0.85, 0.08, 0.08, 1.0))
				audio_manager.play_caught_buzz()
				escalation_table.punch_camera(6.5)
				GameState.register_busted()
				if GameState.notch > 0:
					GameState.set_notch(GameState.notch - 1)
			elif _check_timer <= 0.0:
				_check_state = CheckState.RESOLVED
				_check_timer = 1.3
				check_bar.visible = false
				check_vignette.visible = false
				check_label.text = "they left."
				check_label.add_theme_color_override("font_color", Color(0.0, 0.0, 0.0, 1.0))
		CheckState.RESOLVED:
			_check_timer -= delta
			if _check_timer <= 0.0:
				_check_state = CheckState.IDLE
				check_banner.visible = false
				check_vignette.visible = false
				check_banner.scale = Vector2.ONE
				var ratio := clampf(float(GameState.notch - 2) / 8.0, 0.0, 1.0)
				_check_timer = lerpf(11.0, 6.5, ratio)


func _input(event: InputEvent) -> void:
	if OS.has_feature("web") and not _web_audio_unlocked:
		if (event is InputEventMouseButton and event.pressed) or (event is InputEventKey and event.pressed and not event.echo):
			_web_audio_unlocked = true
			if title_overlay.visible or _tutorial_art_active:
				audio_manager.start_menu_music()


func _unhandled_input(event: InputEvent) -> void:
	if _pause_open and _rebinding_action != "":
		if event is InputEventKey and event.pressed and not event.echo:
			if event.keycode == KEY_ESCAPE:
				_rebinding_action = ""
				_refresh_keybind_buttons()
			else:
				var chosen: Key = event.physical_keycode if event.physical_keycode != KEY_NONE else event.keycode
				_apply_rebind(chosen)
			get_viewport().set_input_as_handled()
		return

	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		var on_end_screen := ending_overlay.visible and not replay_button.disabled
		if _pause_open or title_overlay.visible or on_end_screen or (GameState.is_playing and not GameState.has_snapped and not _countdown_active and not _mash_active and not _fail_active):
			_toggle_pause_menu()
			get_viewport().set_input_as_handled()
			return

	if _pause_open:
		return

	if title_overlay.visible:
		if event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_SPACE, KEY_ENTER]:
			_on_start_pressed()
			get_viewport().set_input_as_handled()
		return

	if ending_overlay.visible and not replay_button.disabled:
		if event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_SPACE, KEY_ENTER]:
			_on_replay_pressed()
			get_viewport().set_input_as_handled()
		return

	if _fail_active:
		if event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_SPACE, KEY_ENTER]:
			_on_replay_pressed()
			get_viewport().set_input_as_handled()
		return

	if _tutorial_art_active:
		if (event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_SPACE, KEY_ENTER, KEY_Z, KEY_X]) or (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and not _ignore_click_this_frame):
			_advance_tutorial_slide()
			get_viewport().set_input_as_handled()
		return

	if _mash_active:
		if event is InputEventKey and event.pressed and not event.echo and (event.physical_keycode == GameState.key_crank or event.keycode == GameState.key_crank or event.keycode == KEY_SPACE):
			_register_mash_hit()
			get_viewport().set_input_as_handled()
		return

	if not GameState.is_playing or GameState.has_snapped:
		return

	if event is InputEventKey and not event.echo:
		var pk: Key = event.physical_keycode if event.physical_keycode != KEY_NONE else event.keycode
		if pk == GameState.key_innocent or event.keycode == GameState.key_innocent:
			_set_acting_innocent(event.pressed)
			get_viewport().set_input_as_handled()
			return
		if _is_acting_innocent:
			return
		if event.pressed:
			if pk == GameState.key_lane0 or pk == KEY_F or event.keycode == KEY_UP:
				note_chart.attempt_hit(0)
				get_viewport().set_input_as_handled()
				return
			if pk == GameState.key_lane1 or pk == KEY_J or event.keycode == KEY_DOWN:
				note_chart.attempt_hit(1)
				get_viewport().set_input_as_handled()
				return
			if pk == GameState.key_crank or event.keycode == GameState.key_crank:
				if GameState.crank_ready:
					if GameState.notch >= GameState.normal_max_notch:
						_start_mash_event()
					else:
						GameState.try_crank_amp()
				get_viewport().set_input_as_handled()
				return
			if _are_debug_keys_active():
				if _handle_debug_key(event.keycode):
					get_viewport().set_input_as_handled()
					return
		else:
			if pk == GameState.key_lane0 or pk == KEY_F or event.keycode == KEY_UP:
				note_chart.release_lane(0)
				get_viewport().set_input_as_handled()
				return
			if pk == GameState.key_lane1 or pk == KEY_J or event.keycode == KEY_DOWN:
				note_chart.release_lane(1)
				get_viewport().set_input_as_handled()
				return

	if event is InputEventMouseButton:
		if event.pressed:
			if not _ignore_click_this_frame:
				if event.button_index == MOUSE_BUTTON_LEFT:
					note_chart.attempt_hit(0)
					get_viewport().set_input_as_handled()
				elif event.button_index == MOUSE_BUTTON_RIGHT:
					note_chart.attempt_hit(1)
					get_viewport().set_input_as_handled()
		else:
			if event.button_index == MOUSE_BUTTON_LEFT:
				note_chart.release_lane(0)
				get_viewport().set_input_as_handled()
			elif event.button_index == MOUSE_BUTTON_RIGHT:
				note_chart.release_lane(1)
				get_viewport().set_input_as_handled()


func _are_debug_keys_active() -> bool:
	return DEBUG_KEYS_ENABLED and OS.has_feature("editor")


func _handle_debug_key(keycode: Key) -> bool:
	match keycode:
		KEY_1:
			GameState.set_notch(1)
			return true
		KEY_2:
			GameState.set_notch(2)
			return true
		KEY_3:
			GameState.set_notch(3)
			return true
		KEY_4:
			GameState.set_notch(4)
			return true
		KEY_5:
			GameState.set_notch(5)
			return true
		KEY_6:
			GameState.set_notch(6)
			return true
		KEY_7:
			GameState.set_notch(7)
			return true
		KEY_8:
			GameState.set_notch(8)
			return true
		KEY_9:
			GameState.set_notch(9)
			return true
		KEY_0:
			GameState.set_notch(10)
			return true
		KEY_MINUS:
			GameState.set_notch(GameState.snap_notch)
			return true
	return false


func _on_note_hit(note_data: Dictionary, _delta_ms: float) -> void:
	var lane := int(note_data.get("lane", 0))
	basement.on_note_hit(lane, GameState.notch)
	escalation_table.punch_camera(0.4 + float(GameState.notch) * 0.08)


func _on_note_missed(_note_data: Dictionary, _reason: String) -> void:
	basement.on_note_miss()


func _on_hold_started(_note_data: Dictionary) -> void:
	basement.set_holding(note_chart.is_any_hold_active())


func _on_hold_completed(note_data: Dictionary) -> void:
	basement.set_holding(note_chart.is_any_hold_active())
	var lane := int(note_data.get("lane", 0))
	basement.on_note_hit(lane, GameState.notch)
	escalation_table.punch_camera(0.6 + float(GameState.notch) * 0.1)


func _on_hold_dropped(_note_data: Dictionary) -> void:
	basement.set_holding(note_chart.is_any_hold_active())


func _on_notch_changed(n: int) -> void:
	if n > 0 and n <= GameState.normal_max_notch and GameState.is_playing:
		audio_manager.play_notch_up(n)
		escalation_table.punch_camera(2.0 + float(n) * 0.15)


func _on_streak_changed(s: int) -> void:
	if GameState.is_playing and GameState.notch == GameState.normal_max_notch:
		basement.strain_knob_at_max(s)
		if s > 0:
			escalation_table.punch_camera(1.2 + float(s) * 0.5)


func _update_crank_prompt_text() -> void:
	var crank_key := GameState.get_key_label(GameState.key_crank)
	if GameState.notch >= GameState.normal_max_notch:
		crank_prompt.text = "[%s] SNAP IT TO 11!!" % crank_key
		crank_prompt.add_theme_color_override("font_color", Color(0.85, 0.12, 0.08, 1.0))
	else:
		crank_prompt.text = "[%s] CRANK IT UP!" % crank_key
		crank_prompt.add_theme_color_override("font_color", Color(0.0, 0.0, 0.0, 1.0))


func _on_crank_ready_changed(is_ready: bool) -> void:
	crank_prompt.visible = is_ready and GameState.is_playing and not GameState.has_snapped and not _mash_active
	if crank_prompt.visible:
		_update_crank_prompt_text()


func _setup_end_rank_and_best_ui() -> void:
	_best_label.text = ""
	_rank_container.visible = false


func _update_end_score_display() -> void:
	var mins := int(GameState.run_time_sec / 60.0)
	var secs := int(GameState.run_time_sec) % 60
	score_value_label.text = str(GameState.score)
	stats_label.text = "HITS %d   •   MISSES %d   •   BUSTED %d   •   %d:%02d" % [
		GameState.good_hits,
		GameState.misses,
		GameState.busted_count,
		mins,
		secs
	]
	var bt := GameState.best_time_sec if GameState.best_time_sec >= 0.0 else GameState.run_time_sec
	var b_mins := int(bt / 60.0)
	var b_secs := int(bt) % 60
	var time_tag := " (NEW!)" if GameState.is_new_best_time else ""
	_best_label.text = "BEST TIME %d:%02d%s   •   BEST SCORE %d" % [b_mins, b_secs, time_tag, GameState.best_score]

	var letter := GameState.get_rank_letter()
	var rank_tex: Texture2D = RANK_TEXTURES.get(letter, null)
	if rank_tex != null:
		_rank_tex_rect.texture = rank_tex
		_rank_tex_rect.visible = true
		_rank_fallback_label.visible = false
	else:
		_rank_tex_rect.visible = false
		_rank_fallback_label.visible = true
		_rank_fallback_label.text = letter


func _on_snap_sequence_triggered(_entry: Dictionary) -> void:
	if _ending_started:
		return
	_ending_started = true

	note_chart.stop_chart()
	note_chart.visible = false
	mash_overlay.visible = false
	check_banner.visible = false
	check_vignette.visible = false
	innocent_bubble.visible = false
	_set_acting_innocent(false)
	hud.visible = false

	audio_manager.play_amp_snap()
	audio_manager.stop_music()

	oops_label.visible = false
	score_box.visible = false
	_rank_container.visible = false
	GameState.apply_speed_bonus(note_chart.song_length_seconds)
	GameState.record_completed_run()
	_update_end_score_display()
	ending_overlay.visible = false
	ending_overlay.modulate.a = 0.0
	replay_button.modulate.a = 0.0
	replay_button.disabled = true

	var seq := create_tween()
	seq.tween_interval(0.38)
	seq.tween_callback(func():
		audio_manager.play_amp_explode()
		basement.explode_amp()
		escalation_table.punch_camera(14.0)
		flash_rect.visible = true
		flash_rect.modulate.a = 1.0
		var flash_tw := create_tween()
		flash_tw.tween_property(flash_rect, "modulate:a", 0.0, 0.7).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		flash_tw.tween_callback(func(): flash_rect.visible = false)
	)
	seq.tween_interval(1.25)
	seq.tween_callback(func():
		audio_manager.stop_music()
		escalation_table.focus_kid_face_for_oops()
	)
	seq.tween_interval(0.65)
	seq.tween_callback(func():
		oops_label.visible = true
		audio_manager.play_oops()
	)
	seq.tween_interval(1.45)
	seq.tween_callback(func():
		oops_label.visible = false
		ending_overlay.visible = true
		score_box.visible = true
		_rank_container.visible = true
		audio_manager.start_end_music()
	)
	seq.tween_property(ending_overlay, "modulate:a", 1.0, 0.85)
	seq.tween_property(replay_button, "modulate:a", 1.0, 0.2)
	seq.tween_callback(func(): replay_button.disabled = false)


func _on_song_finished() -> void:
	if _ending_started or _fail_active or GameState.has_snapped or not GameState.is_playing:
		return
	_fail_active = true
	GameState.is_playing = false
	_mash_active = false
	note_chart.stop_chart()
	note_chart.visible = false
	mash_overlay.visible = false
	check_banner.visible = false
	check_vignette.visible = false
	innocent_bubble.visible = false
	_set_acting_innocent(false)
	hud.visible = false
	audio_manager.stop_music()
	audio_manager.play_bedtime()

	_fail_overlay.modulate.a = 0.0
	_fail_overlay.visible = true
	var tw := create_tween()
	tw.tween_property(_fail_overlay, "modulate:a", 1.0, 0.35)

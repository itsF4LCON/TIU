class_name Basement
extends Node2D

signal prop_broken

@export var kid_idle_texture: Texture2D
@export var kid_playing_texture: Texture2D
@export var kid_innocent_texture: Texture2D

@onready var camera: Camera2D = $Camera2D
@onready var kid_sprite: Sprite2D = $Kid
@onready var amp_root: Node2D = $AmpRoot
@onready var amp_sprite: Sprite2D = $AmpRoot/AmpSprite
@onready var lamp_pivot: Node2D = $HangingLampPivot
@onready var yell_popup: Label = $YellPopup
@onready var amp_explosion: Sprite2D = $FallingProps/AmpExplosion

var _lamp_swing_deg: float = 0.0
var _lamp_time: float = 0.0
var _kid_strum_timer: float = 0.0
var _rattle_strength: float = 0.0
var _knob_strain_level: int = 0
var _knob_strain_time: float = 0.0
var _is_holding_note: bool = false
var _hold_wave_timer: float = 0.0

var _yell_tween: Tween
var _amp_tween: Tween

var _props: Array[PropItem] = []
var _shelves: Array[ShelfSurface] = []
var _triggered_drop_groups: Dictionary = {}
var _soundwaves: Array[Dictionary] = []


func _ready() -> void:
	amp_sprite.frame = 0
	yell_popup.visible = false
	_collect_props_and_shelves(self)


func _collect_props_and_shelves(node: Node) -> void:
	for child in node.get_children():
		if child is PropItem:
			var prop := child as PropItem
			prop.broken.connect(_on_prop_broken)
			_props.append(prop)
		elif child is ShelfSurface:
			_shelves.append(child as ShelfSurface)
		_collect_props_and_shelves(child)


func _on_prop_broken(_prop: PropItem) -> void:
	emit_signal("prop_broken")


func set_holding(active: bool) -> void:
	_is_holding_note = active
	if active:
		kid_sprite.texture = kid_playing_texture
		_hold_wave_timer = 0.08
	else:
		_kid_strum_timer = 0.08


func on_note_hit(lane: int = 0, notch: int = 0) -> void:
	kid_sprite.texture = kid_playing_texture
	_kid_strum_timer = 0.20

	if _amp_tween != null and _amp_tween.is_valid():
		_amp_tween.kill()
	var thump := 0.06 + float(notch) * 0.01
	var base_scale := amp_root.get_meta("base_scale", amp_root.scale) as Vector2
	amp_root.set_meta("base_scale", base_scale)
	amp_root.scale = Vector2(base_scale.x * (1.0 + thump), base_scale.y * (1.0 - thump * 0.7))
	_amp_tween = create_tween()
	_amp_tween.tween_property(amp_root, "scale", base_scale, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	var wave_col := Color(0.95, 0.98, 1.0, 0.9) if lane == 0 else Color(1.0, 0.86, 0.42, 0.9)
	_soundwaves.append({
		"origin": amp_root.position,
		"t": 0.0,
		"max_r": 120.0 + float(notch) * 26.0,
		"color": wave_col
	})
	queue_redraw()


func on_note_miss() -> void:
	kid_sprite.texture = kid_idle_texture
	_kid_strum_timer = 0.0


func set_innocent(active: bool) -> void:
	_is_holding_note = false
	_kid_strum_timer = 0.0
	kid_sprite.texture = kid_innocent_texture if active else kid_idle_texture


func strain_knob_at_max(streak_step: int) -> void:
	_knob_strain_level = clampi(streak_step, 0, GameState.goods_per_notch)
	if _knob_strain_level > 0:
		_soundwaves.append({
			"origin": amp_root.position + Vector2(46.0, -46.0),
			"t": 0.0,
			"max_r": 70.0 + float(_knob_strain_level) * 30.0,
			"color": Color(1.0, 0.48, 0.2, 1.0)
		})
		queue_redraw()


func apply_escalation_entry(entry: Dictionary, notch_value: int, immediate: bool = false) -> void:
	_lamp_swing_deg = float(entry.get("lamp_swing_deg", 0.0))
	_rattle_strength = float(entry.get("rattle_strength", 0.0))
	_knob_strain_level = 0

	for prop in _props:
		if is_instance_valid(prop):
			prop.set_rattle_strength(_rattle_strength)
	for shelf in _shelves:
		if is_instance_valid(shelf):
			shelf.set_rattle_strength(_rattle_strength)

	# frames 0..9 = normal dial, last frame = "?" at notch 11
	if amp_sprite.vframes > 1:
		if notch_value >= GameState.snap_notch:
			amp_sprite.frame = amp_sprite.vframes - 1
		else:
			amp_sprite.frame = clampi(notch_value, 0, amp_sprite.vframes - 2)

	if not immediate and notch_value > 0:
		_soundwaves.append({
			"origin": amp_root.position,
			"t": 0.0,
			"max_r": 220.0 + float(notch_value) * 35.0,
			"color": Color(1.0, 0.95, 0.55, 1.0)
		})
		queue_redraw()

	var drop_groups = entry.get("drop_groups", [])
	if typeof(drop_groups) == TYPE_ARRAY and not immediate:
		for group_name in drop_groups:
			_trigger_drop_group(str(group_name))

	if bool(entry.get("parent_yell", false)) and not immediate:
		var text := str(entry.get("parent_yell_text", "TURN IT DOWN!"))
		_show_parent_yell(text)


func _trigger_drop_group(group_name: String) -> void:
	if group_name == "" or _triggered_drop_groups.has(group_name):
		return
	_triggered_drop_groups[group_name] = true

	for shelf in _shelves:
		if is_instance_valid(shelf) and shelf.drop_group == group_name:
			shelf.drop_shelf()

	for prop in _props:
		if is_instance_valid(prop) and prop.drop_group == group_name:
			prop.trigger_drop()


func lift_all_props() -> void:
	for prop in _props:
		if is_instance_valid(prop):
			prop.lift_off()


func explode_amp() -> void:
	var origin := amp_root.position
	amp_root.visible = false
	_is_holding_note = false
	_kid_strum_timer = 0.0
	kid_sprite.texture = kid_idle_texture

	amp_explosion.frame = 0
	amp_explosion.position = origin + Vector2(0.0, -48.0)
	amp_explosion.visible = true
	var total_frames := amp_explosion.hframes * amp_explosion.vframes
	var anim := amp_explosion.create_tween()
	for f in range(total_frames):
		var frame_idx := f
		anim.tween_callback(func(): amp_explosion.frame = frame_idx)
		anim.tween_interval(0.085)
	anim.tween_callback(func(): amp_explosion.visible = false)

	lift_all_props()


func _show_parent_yell(text: String) -> void:
	yell_popup.text = text
	yell_popup.visible = true
	yell_popup.modulate.a = 1.0
	yell_popup.scale = Vector2(0.6, 0.6)
	yell_popup.rotation_degrees = randf_range(-4.0, 4.0)
	if _yell_tween != null and _yell_tween.is_valid():
		_yell_tween.kill()
	_yell_tween = create_tween()
	_yell_tween.tween_property(yell_popup, "scale", Vector2(1.16, 1.16), 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_yell_tween.tween_property(yell_popup, "scale", Vector2(1.0, 1.0), 0.12)
	_yell_tween.tween_interval(1.35)
	_yell_tween.tween_property(yell_popup, "modulate:a", 0.0, 0.35)
	_yell_tween.tween_callback(func(): yell_popup.visible = false)


func _process(delta: float) -> void:
	if _is_holding_note and GameState.is_playing and not GameState.has_snapped:
		_hold_wave_timer -= delta
		if _hold_wave_timer <= 0.0:
			_hold_wave_timer = 0.16
			_soundwaves.append({
				"origin": amp_root.position,
				"t": 0.0,
				"max_r": 140.0 + float(GameState.notch) * 26.0,
				"color": Color(1.0, 0.94, 0.55, 0.85)
			})
			queue_redraw()
	elif _kid_strum_timer > 0.0:
		_kid_strum_timer -= delta
		if _kid_strum_timer <= 0.0:
			kid_sprite.texture = kid_idle_texture

	if _lamp_swing_deg > 0.01:
		_lamp_time += delta * 3.3
		lamp_pivot.rotation_degrees = sin(_lamp_time) * _lamp_swing_deg
	else:
		lamp_pivot.rotation_degrees = lerpf(lamp_pivot.rotation_degrees, 0.0, clampf(delta * 5.0, 0.0, 1.0))

	if _knob_strain_level > 0 and GameState.notch == GameState.normal_max_notch:
		_knob_strain_time += delta * 55.0
		amp_sprite.position.x = sin(_knob_strain_time) * (1.5 + float(_knob_strain_level) * 1.2)
	elif amp_sprite.position.x != 0.0:
		amp_sprite.position.x = 0.0

	if not _soundwaves.is_empty():
		for i in range(_soundwaves.size() - 1, -1, -1):
			_soundwaves[i]["t"] = float(_soundwaves[i]["t"]) + delta * 2.8
			if float(_soundwaves[i]["t"]) >= 1.0:
				_soundwaves.remove_at(i)
		queue_redraw()


func _draw() -> void:
	for sw in _soundwaves:
		var t: float = float(sw["t"])
		if t < 0.0:
			continue
		var origin: Vector2 = sw["origin"]
		var r: float = lerpf(48.0, float(sw["max_r"]), 1.0 - pow(1.0 - t, 2.0))
		var col: Color = sw["color"]
		col.a = (1.0 - t) * 0.85
		draw_arc(origin, r, 0.0, TAU, 36, col, 6.0 * (1.0 - t) + 2.0, true)

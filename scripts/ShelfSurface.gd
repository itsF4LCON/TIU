class_name ShelfSurface
extends Node2D

@export var drop_group: String = ""
@export var rattle_enabled: bool = true

var _rest_position: Vector2
var _rest_rotation: float
var _rattle_strength: float = 0.0
var _rattle_phase: float = 0.0
var _has_dropped: bool = false


func _ready() -> void:
	_rest_position = position
	_rest_rotation = rotation
	_rattle_phase = randf() * TAU


func set_rattle_strength(strength: float) -> void:
	_rattle_strength = strength
	if strength <= 0.01 and not _has_dropped:
		position = _rest_position
		rotation = _rest_rotation


func _process(delta: float) -> void:
	if _has_dropped or not rattle_enabled:
		return
	if _rattle_strength > 0.01:
		_rattle_phase += delta * 29.0
		var rx := sin(_rattle_phase) * _rattle_strength * 0.25
		position = _rest_position + Vector2(rx, 0.0)
		rotation = _rest_rotation + sin(_rattle_phase * 1.4) * deg_to_rad(_rattle_strength * 0.2)


func drop_shelf() -> void:
	if _has_dropped:
		return
	_has_dropped = true

	for child in get_children():
		if child is PropItem:
			child.trigger_drop()

	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(self, "rotation_degrees", 26.0, 0.25).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(self, "position:y", position.y + 42.0, 0.32).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)

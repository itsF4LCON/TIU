class_name PropItem
extends Node2D

signal broken(prop: PropItem)

@export var broken_texture: Texture2D
@export var breakable: bool = true
@export var drop_group: String = ""
@export var rattle_enabled: bool = true
@export var non_breakable_drop_distance: float = 190.0

var sprite: Sprite2D
var _rigid_body: RigidBody2D = null
var _falling_collision: CollisionShape2D = null
var _debris_container: Node2D = null

var _rest_position: Vector2
var _rest_rotation: float
var _rattle_strength: float = 0.0
var _rattle_phase: float = 0.0
var _has_dropped: bool = false
var _has_broken: bool = false
var _has_lifted: bool = false


func _ready() -> void:
	_rest_position = position
	_rest_rotation = rotation
	_rattle_phase = randf() * TAU

	_rigid_body = get_node_or_null("FallingBody") as RigidBody2D
	if _rigid_body != null:
		_falling_collision = _rigid_body.get_node_or_null("CollisionShape2D") as CollisionShape2D
		sprite = _rigid_body.get_node_or_null("Sprite2D") as Sprite2D
	if sprite == null:
		sprite = get_node_or_null("Sprite2D") as Sprite2D
	_debris_container = get_node_or_null("Debris") as Node2D


func set_rattle_strength(strength: float) -> void:
	_rattle_strength = strength
	if strength <= 0.01 and not _has_dropped and not _has_lifted:
		position = _rest_position
		rotation = _rest_rotation


func _process(delta: float) -> void:
	if _has_dropped or _has_lifted or not rattle_enabled:
		return
	if _rattle_strength > 0.01:
		_rattle_phase += delta * 38.0
		var rx := sin(_rattle_phase * 1.9) * _rattle_strength * 0.45
		var ry := cos(_rattle_phase * 2.7) * _rattle_strength * 0.25
		position = _rest_position + Vector2(rx, ry)
		rotation = _rest_rotation + sin(_rattle_phase * 2.3) * deg_to_rad(_rattle_strength * 0.8)


func trigger_drop() -> void:
	if _has_dropped or _has_lifted:
		return
	_has_dropped = true

	if breakable:
		_drop_as_rigid_body()
	else:
		_drop_without_physics()


func _drop_as_rigid_body() -> void:
	if _rigid_body == null:
		return

	var start_pos := global_position
	var start_rot := global_rotation
	_rigid_body.top_level = true
	_rigid_body.global_position = start_pos
	_rigid_body.global_rotation = start_rot
	if _falling_collision != null:
		_falling_collision.disabled = false
	_rigid_body.freeze = false
	_rigid_body.linear_velocity = Vector2(randf_range(-45.0, 45.0), -35.0)
	_rigid_body.angular_velocity = randf_range(-5.5, 5.5)

	if not _rigid_body.body_entered.is_connected(_on_rigid_body_entered):
		_rigid_body.body_entered.connect(_on_rigid_body_entered)

	var safety_timer := get_tree().create_timer(2.2)
	safety_timer.timeout.connect(_on_break_timeout)


func _on_rigid_body_entered(_body: Node) -> void:
	_break_prop()


func _on_break_timeout() -> void:
	if not _has_broken and is_instance_valid(_rigid_body):
		_break_prop()


func _break_prop() -> void:
	if _has_broken or not is_instance_valid(_rigid_body):
		return
	_has_broken = true

	if broken_texture != null and sprite != null:
		sprite.texture = broken_texture

	_rigid_body.linear_velocity = Vector2.ZERO
	_rigid_body.angular_velocity = 0.0
	_rigid_body.rotation = 0.0
	_rigid_body.set_deferred("freeze", true)

	_spawn_debris(_rigid_body.global_position)
	emit_signal("broken", self)

	var cleanup_timer := get_tree().create_timer(3.0)
	cleanup_timer.timeout.connect(func():
		if is_instance_valid(self):
			queue_free()
	)


func _spawn_debris(origin: Vector2) -> void:
	if _debris_container == null:
		return
	var pieces := _debris_container.get_children()
	var piece_count := mini(randi_range(2, 3), pieces.size())
	for i in range(piece_count):
		var piece := pieces[i] as Sprite2D
		if piece == null:
			continue
		piece.top_level = true
		piece.visible = true
		piece.modulate.a = 1.0
		piece.global_position = origin + Vector2(randf_range(-10.0, 10.0), randf_range(-6.0, 4.0))
		piece.scale = Vector2.ONE * randf_range(0.75, 1.15)

		var dx := randf_range(-65.0, 65.0)
		var apex := origin + Vector2(dx * 0.5, randf_range(-55.0, -28.0))
		var land := origin + Vector2(dx, randf_range(0.0, 12.0))
		var tw := piece.create_tween()
		tw.tween_property(piece, "global_position", apex, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(piece, "rotation_degrees", randf_range(-180.0, 180.0), 0.36)
		tw.tween_property(piece, "global_position", land, 0.2).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_interval(1.8)
		tw.tween_property(piece, "modulate:a", 0.0, 0.45)
		tw.tween_callback(func(): piece.visible = false)


func _drop_without_physics() -> void:
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(self, "global_position:y", global_position.y + non_breakable_drop_distance, 0.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(self, "rotation_degrees", randf_range(-16.0, 16.0), 0.5)
	tw.chain().tween_interval(2.5)
	tw.chain().tween_property(self, "modulate:a", 0.0, 0.45)
	tw.chain().tween_callback(queue_free)


func lift_off() -> void:
	if _has_dropped or _has_lifted:
		return
	_has_lifted = true
	var lift_y := randf_range(-85.0, -45.0)
	var tw := create_tween()
	tw.set_parallel(true)
	tw.set_trans(Tween.TRANS_SINE)
	tw.set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "position:y", position.y + lift_y, 0.7)
	tw.tween_property(self, "rotation_degrees", randf_range(-14.0, 14.0), 0.7)

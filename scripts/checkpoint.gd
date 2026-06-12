class_name Checkpoint
extends Area2D
## Mid-level respawn point (used on the long level 3 bridge).

var _heart: Sprite2D
var _hit := false


func _ready() -> void:
	collision_layer = 0
	collision_mask = 2
	_heart = Sprite2D.new()
	_heart.texture = SpriteLib.tex("res://assets/sprites/heart.png")
	_heart.position = Vector2(0, -12)
	_heart.modulate = Color(1, 1, 1, 0.5)
	add_child(_heart)
	var cs := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(12, 32)
	cs.shape = rect
	cs.position = Vector2(0, -16)
	add_child(cs)
	body_entered.connect(_on_body)


func _on_body(body: Node2D) -> void:
	if _hit or not body is Player:
		return
	_hit = true
	_heart.modulate = Color.WHITE
	var tw := create_tween()
	tw.tween_property(_heart, "scale", Vector2(1.6, 1.6), 0.15)
	tw.tween_property(_heart, "scale", Vector2.ONE, 0.15)
	var level := get_parent() as LevelBase
	if level != null:
		GameState.set_checkpoint(level.level_index, global_position)

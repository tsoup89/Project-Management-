class_name PowerupBox
extends StaticBody2D
## Classic ?-block. Bonk it from below to pop out a power-up pickup.

## One of "giraffe", "lizard", "hangry".
var contents := "giraffe"
var used := false

var _sprite: AnimatedSprite2D


func _ready() -> void:
	collision_layer = 1
	collision_mask = 0
	_sprite = AnimatedSprite2D.new()
	_sprite.sprite_frames = SpriteLib.make_frames("res://assets/sprites/powerup_box.png", 16, 16, {
		"active": {"frames": [0, 1], "fps": 3.0, "loop": true},
		"used": {"frames": [2], "fps": 1.0, "loop": true},
	})
	_sprite.play("active")
	add_child(_sprite)
	var cs := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(16, 16)
	cs.shape = rect
	add_child(cs)


func bump() -> void:
	if used:
		return
	used = true
	_sprite.play("used")
	GameState.add_score(50)
	var tw := create_tween()
	tw.tween_property(_sprite, "position:y", -4.0, 0.08)
	tw.tween_property(_sprite, "position:y", 0.0, 0.08)
	var pickup := Pickup.new()
	pickup.kind = contents
	pickup.global_position = global_position + Vector2(0, -8)
	get_parent().add_child(pickup)

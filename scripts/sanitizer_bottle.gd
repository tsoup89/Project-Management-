class_name SanitizerBottle
extends Area2D
## Lobbed hand-sanitizer bottle. Flies in an arc; pops on Linny or after 3s.

var velocity := Vector2.ZERO
var _life := 3.0


func _ready() -> void:
	collision_layer = 0
	collision_mask = 2
	var sp := Sprite2D.new()
	sp.texture = SpriteLib.tex("res://assets/sprites/proj_sanitizer.png")
	add_child(sp)
	var cs := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(7, 9)
	cs.shape = rect
	add_child(cs)
	body_entered.connect(_on_body)


func _physics_process(delta: float) -> void:
	velocity.y += 500.0 * delta
	global_position += velocity * delta
	rotation += 6.0 * delta
	_life -= delta
	if _life <= 0.0:
		queue_free()


func _on_body(body: Node2D) -> void:
	if body is Player:
		(body as Player).take_damage()
		queue_free()

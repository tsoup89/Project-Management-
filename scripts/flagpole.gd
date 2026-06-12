class_name Flagpole
extends Area2D
## The level goal: a flagpole with a glorious HAM on top.
## Origin is at the base of the pole.

const POLE_HEIGHT := 112.0

var ham: Sprite2D
var triggered := false


func _ready() -> void:
	collision_layer = 0
	collision_mask = 2
	var pole := Sprite2D.new()
	pole.texture = SpriteLib.tex("res://assets/sprites/flagpole.png")
	pole.centered = false
	pole.position = Vector2(-4, -POLE_HEIGHT)
	add_child(pole)
	ham = Sprite2D.new()
	ham.texture = SpriteLib.tex("res://assets/sprites/ham.png")
	ham.position = Vector2(6, -POLE_HEIGHT + 6.0)
	add_child(ham)
	var cs := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(8, POLE_HEIGHT)
	cs.shape = rect
	cs.position = Vector2(0, -POLE_HEIGHT / 2.0)
	add_child(cs)
	body_entered.connect(_on_body)


func _on_body(body: Node2D) -> void:
	if triggered or not body is Player:
		return
	triggered = true
	var level := get_parent() as LevelBase
	if level != null:
		level.start_flag_sequence(self, body as Player)

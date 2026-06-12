class_name Hazard
extends Area2D
## Static floor hazard (spilled drink, biohazard spill, park spikes).
## Damages Linny on contact. Visual is either a custom texture (level 1's
## spilled drink) or the hazard tile from the level's tileset.

## When empty, draws tile 6 of `tileset_tex` instead.
var custom_tex := ""
var tileset_tex := ""


func _ready() -> void:
	collision_layer = 0
	collision_mask = 2
	var sp := Sprite2D.new()
	if custom_tex != "":
		sp.texture = SpriteLib.tex(custom_tex)
		sp.position = Vector2(0, 4)  # squat puddle sits on the floor line
	else:
		var at := AtlasTexture.new()
		at.atlas = SpriteLib.tex(tileset_tex)
		at.region = Rect2(6 * 16, 0, 16, 16)
		sp.texture = at
	add_child(sp)
	var cs := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(14, 10)
	cs.shape = rect
	cs.position = Vector2(0, 3)
	add_child(cs)


func _physics_process(_delta: float) -> void:
	for body in get_overlapping_bodies():
		if body is Player:
			(body as Player).take_damage()
			break

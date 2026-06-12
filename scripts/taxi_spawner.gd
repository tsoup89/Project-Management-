class_name TaxiSpawner
extends Node2D
## Spawns taxis on a timer, driving in `direction` from this marker.

var direction := -1.0
var interval := 3.2

var _timer := 1.0


func _physics_process(delta: float) -> void:
	_timer -= delta
	if _timer <= 0.0:
		_timer = interval
		var taxi := Taxi.new()
		taxi.facing = direction
		taxi.global_position = global_position
		get_parent().add_child(taxi)

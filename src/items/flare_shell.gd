class_name FlareShell
extends HomingRocket
## Leader Hunter Flare: a faster light projectile that always hunts the 1st place kart.


func _init() -> void:
	super._init()
	item_id = &"leader_hunter"
	color = Color(1.0, 0.85, 0.3)
	lifetime = 12.0
	turn_rate = 4.2
	speed = 62.0

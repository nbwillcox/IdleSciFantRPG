class_name PlatformAdapter
extends RefCounted
## What a store platform (Steam, for one) would provide: its own achievements and cloud saves.
## The game ships none. PlatformServices holds the adapter in use, if a build ever registers
## one; with none, the game says so and keeps achievements in the save.


func platform_name() -> String:
	return ""


func has_achievements() -> bool:
	return false


func has_cloud_saves() -> bool:
	return false


## Tells the platform an achievement was earned. Returns whether it took it.
func unlock(_id: StringName) -> bool:
	return false

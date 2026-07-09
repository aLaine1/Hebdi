extends Node

## Godot core n'a pas d'API de notification locale : ce wrapper isole ce
## point pour brancher un plugin (ex. godot-local-notifications) plus tard
## sans toucher au reste du jeu. _schedule() est un TODO tant qu'aucun
## plugin n'est choisi.

var reminder_hour: int = 19
var reminder_minute: int = 0

func _ready() -> void:
	var settings: Dictionary = SaveManager.data.get("settings", {})
	reminder_hour = settings.get("reminder_hour", reminder_hour)
	reminder_minute = settings.get("reminder_minute", reminder_minute)

func set_reminder_time(hour: int, minute: int) -> void:
	reminder_hour = hour
	reminder_minute = minute
	SaveManager.data["settings"]["reminder_hour"] = hour
	SaveManager.data["settings"]["reminder_minute"] = minute
	SaveManager.save_data()
	_schedule()

func _schedule() -> void:
	pass  # TODO: brancher un plugin de notification locale (Android/iOS).

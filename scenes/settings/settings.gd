extends Control

## Réglage de l'heure du rappel quotidien (doc section 8), + outils de
## mode développeur pour tester la pousse sans attendre un vrai jour/
## semaine/mois (arrosage sans limite, avance de cycle, réinitialisation
## complète).
## TODO : édition de la liste de récompenses (doc section 7.2) — voir RewardEditor.

@onready var hour_spin: SpinBox = $ReminderTimePicker/HourSpin
@onready var minute_spin: SpinBox = $ReminderTimePicker/MinuteSpin
@onready var dev_mode_toggle: CheckButton = $DevTools/DevModeToggle
@onready var advance_cycle_button: Button = $DevTools/AdvanceCycleButton
@onready var reset_button: Button = $DevTools/ResetButton

func _ready() -> void:
	hour_spin.value = NotificationScheduler.reminder_hour
	minute_spin.value = NotificationScheduler.reminder_minute
	dev_mode_toggle.button_pressed = HabitService.dev_mode
	advance_cycle_button.visible = HabitService.dev_mode
	reset_button.visible = HabitService.dev_mode

func _on_hour_spin_value_changed(value: float) -> void:
	NotificationScheduler.set_reminder_time(int(value), int(minute_spin.value))

func _on_minute_spin_value_changed(value: float) -> void:
	NotificationScheduler.set_reminder_time(int(hour_spin.value), int(value))

func _on_dev_mode_toggled(enabled: bool) -> void:
	HabitService.dev_mode = enabled
	advance_cycle_button.visible = enabled
	reset_button.visible = enabled

func _on_advance_cycle_button_pressed() -> void:
	HabitService.dev_advance_all_cycles()
	get_tree().reload_current_scene()

func _on_reset_button_pressed() -> void:
	HabitService.dev_reset_all()
	get_tree().reload_current_scene()

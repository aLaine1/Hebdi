extends Control

## Coquille racine : navigation par onglets, instancie la vue courante
## dans ViewContainer. Déclenche aussi le rollover hebdo au lancement.

const TABS := {
	"garden": preload("res://scenes/garden/Garden.tscn"),
	"tracker": preload("res://scenes/tracker/Tracker.tscn"),
	"herbarium": preload("res://scenes/herbarium/Herbarium.tscn"),
	"shop": preload("res://scenes/shop/Shop.tscn"),
	"settings": preload("res://scenes/settings/Settings.tscn"),
}

@onready var view_container: Control = $ViewContainer
@onready var _nav_buttons: Dictionary = {
	"garden": $NavBar/Buttons/GardenButton,
	"tracker": $NavBar/Buttons/TrackerButton,
	"herbarium": $NavBar/Buttons/HerbariumButton,
	"shop": $NavBar/Buttons/ShopButton,
	"settings": $NavBar/Buttons/SettingsButton,
}

var _current_view: Node

func _ready() -> void:
	HabitService.check_week_rollover()
	_show_tab("garden")

func _on_garden_button_pressed() -> void:
	_show_tab("garden")

func _on_tracker_button_pressed() -> void:
	_show_tab("tracker")

func _on_herbarium_button_pressed() -> void:
	_show_tab("herbarium")

func _on_shop_button_pressed() -> void:
	_show_tab("shop")

func _on_settings_button_pressed() -> void:
	_show_tab("settings")

func _show_tab(tab_id: String) -> void:
	if _current_view:
		_current_view.queue_free()
	_current_view = TABS[tab_id].instantiate()
	view_container.add_child(_current_view)
	_highlight_active_tab(tab_id)

## Onglet actif = texte en couleur de marque ; les autres reprennent la couleur
## de la variation NavButton (gris doux du thème).
func _highlight_active_tab(tab_id: String) -> void:
	for id in _nav_buttons:
		var button: Button = _nav_buttons[id]
		if id == tab_id:
			button.add_theme_color_override("font_color", Palette.PRIMARY)
		else:
			button.remove_theme_color_override("font_color")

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
## Nav en icônes seules (pas de texte, pour rester lisible à petite taille sur
## téléphone — voir nav_icon.gd) : l'onglet actif se marque en teintant l'icône,
## pas en changeant une couleur de police.
@onready var _nav_icons: Dictionary = {
	"garden": $NavBar/Buttons/GardenButton/Icon,
	"tracker": $NavBar/Buttons/TrackerButton/Icon,
	"herbarium": $NavBar/Buttons/HerbariumButton/Icon,
	"shop": $NavBar/Buttons/ShopButton/Icon,
	"settings": $NavBar/Buttons/SettingsButton/Icon,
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

## Onglet actif = icône en couleur de marque ; les autres restent en gris doux.
func _highlight_active_tab(tab_id: String) -> void:
	for id in _nav_icons:
		var icon: CanvasItem = _nav_icons[id]
		icon.modulate = Palette.PRIMARY if id == tab_id else Palette.TEXT_MUTED

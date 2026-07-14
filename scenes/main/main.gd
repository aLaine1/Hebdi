extends Control

## Coquille racine : navigation par onglets (Jardin/Atelier/Marché/Journal),
## instancie la vue courante dans ViewContainer. Déclenche aussi le rollover
## hebdo au lancement.
##
## Les réglages ne sont plus dans la barre de nav (accès temporaire réservé
## au développement, voir SettingsOverlay ci-dessous et garden_root.gd côté
## Jardin) : quand l'onglet Jardin est affiché, on écoute son signal
## `settings_requested` pour ouvrir l'overlay plutôt que de basculer un onglet.

const TABS := {
	"garden": preload("res://scenes/garden/Garden.tscn"),
	"atelier": preload("res://scenes/atelier/Atelier.tscn"),
	"market": preload("res://scenes/market/Market.tscn"),
	"journal": preload("res://scenes/journal/Journal.tscn"),
}

@onready var view_container: Control = $ViewContainer
@onready var settings_overlay: Control = $SettingsOverlay
## Nav en icônes seules (pas de texte, pour rester lisible à petite taille sur
## téléphone — voir nav_icon.gd) : l'onglet actif se marque en teintant l'icône,
## pas en changeant une couleur de police.
@onready var _nav_icons: Dictionary = {
	"garden": $NavBar/Buttons/GardenButton/Icon,
	"atelier": $NavBar/Buttons/AtelierButton/Icon,
	"market": $NavBar/Buttons/MarketButton/Icon,
	"journal": $NavBar/Buttons/JournalButton/Icon,
}

var _current_view: Node

func _ready() -> void:
	HabitService.check_week_rollover()
	_show_tab("garden")

func _on_garden_button_pressed() -> void:
	_show_tab("garden")

func _on_atelier_button_pressed() -> void:
	_show_tab("atelier")

func _on_market_button_pressed() -> void:
	_show_tab("market")

func _on_journal_button_pressed() -> void:
	_show_tab("journal")

func _show_tab(tab_id: String) -> void:
	if _current_view:
		_current_view.queue_free()
	_current_view = TABS[tab_id].instantiate()
	view_container.add_child(_current_view)
	if _current_view.has_signal("settings_requested"):
		_current_view.settings_requested.connect(_on_settings_requested)
	_highlight_active_tab(tab_id)

## Onglet actif = icône en couleur de marque ; les autres restent en gris doux.
func _highlight_active_tab(tab_id: String) -> void:
	for id in _nav_icons:
		var icon: CanvasItem = _nav_icons[id]
		icon.modulate = Palette.PRIMARY if id == tab_id else Palette.TEXT_MUTED

func _on_settings_requested() -> void:
	settings_overlay.visible = true

func _on_settings_close_button_pressed() -> void:
	settings_overlay.visible = false

func _on_settings_dim_gui_input(event: InputEvent) -> void:
	var tapped: bool = (event is InputEventScreenTouch and event.pressed) or (event is InputEventMouseButton and event.pressed)
	if tapped:
		settings_overlay.visible = false

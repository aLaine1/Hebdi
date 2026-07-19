extends Control

## Onglet Journal : point d'entrée façon Atelier/Marché — un Kicker/Prompt en
## haut (voir Header), puis 3 icônes (Herbier, Suivi, Succès) disposées en
## triforce ; taper une icône demande l'ouverture de JournalPopup sur la vue
## correspondante (voir journal_popup.gd), qui vit au niveau de Main — même
## raison que composition_requested/shop_requested (voir main.gd) : un popup
## doit assombrir toute la barre de nav, ce qui est impossible tant qu'il
## reste un enfant de cet onglet. Regroupe les écrans Herbier et Suivi
## existants (inchangés) avec la vitrine Succès.
signal journal_view_requested(view_id: String)

@onready var heading_label: Label = $Header/Heading

func _ready() -> void:
	# Même couleur d'accent que le Kicker de l'Atelier / du Marché
	# (Palette.PRIMARY) — cf. atelier.gd/market.gd pour le même choix.
	heading_label.add_theme_color_override("font_color", Palette.PRIMARY)

func _on_herbarium_card_gui_input(event: InputEvent) -> void:
	_on_icon_tapped(event, "herbarium")

func _on_tracker_card_gui_input(event: InputEvent) -> void:
	_on_icon_tapped(event, "tracker")

func _on_achievements_card_gui_input(event: InputEvent) -> void:
	_on_icon_tapped(event, "achievements")

func _on_icon_tapped(event: InputEvent, view_id: String) -> void:
	var tapped: bool = (event is InputEventScreenTouch and event.pressed) or (event is InputEventMouseButton and event.pressed)
	if tapped:
		journal_view_requested.emit(view_id)

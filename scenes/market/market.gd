extends Control

## Onglet Marché : achat de graines/accessoires/décorations contre des Pièces
## d'or. Écran d'entrée façon Atelier — un Kicker/Prompt en haut (voir
## Header), puis 3 icônes (Graines, Accessoires, Décorations) disposées en
## triforce (une en haut, deux en bas) ; taper une icône ouvre ShopPopup sur
## la catégorie correspondante, qui liste les articles disponibles (voir
## shop_popup.gd). Vendre des plantes se fait désormais uniquement depuis
## l'Atelier (composition d'un bouquet/panier), il n'y a plus rien à vendre
## ici.

@onready var heading_label: Label = $Header/Heading
@onready var gold_label: Label = $Header/GoldCounter
@onready var shop_popup: Control = $ShopPopup

func _ready() -> void:
	# Même couleur d'accent que le Kicker des Parcelles du Jardin / de
	# l'Atelier (Palette.PRIMARY) — cf. atelier.gd pour le même choix.
	heading_label.add_theme_color_override("font_color", Palette.PRIMARY)
	shop_popup.visibility_changed.connect(_refresh_gold_label)
	_refresh_gold_label()

func _refresh_gold_label() -> void:
	gold_label.text = "%d Pièces d'or" % int(SaveManager.data["gold_currency"])

func _on_seeds_card_gui_input(event: InputEvent) -> void:
	_on_icon_tapped(event, "seeds")

func _on_accessories_card_gui_input(event: InputEvent) -> void:
	_on_icon_tapped(event, "accessories")

func _on_decorations_card_gui_input(event: InputEvent) -> void:
	_on_icon_tapped(event, "decorations")

func _on_icon_tapped(event: InputEvent, kind: String) -> void:
	var tapped: bool = (event is InputEventScreenTouch and event.pressed) or (event is InputEventMouseButton and event.pressed)
	if tapped:
		shop_popup.open(kind)

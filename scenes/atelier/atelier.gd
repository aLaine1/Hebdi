extends Control

## Onglet Atelier : point d'entrée pour composer un bouquet (Sport/fleurs) ou
## un panier (Activité/légumes) — la sélection des ingrédients, le prix estimé
## et la vente (marché ou quête client, choix automatique) se passent dans
## CompositionPopup (voir composition_popup.gd). Un bouton flottant façon
## marque-page ouvre en popup la liste des quêtes actives + le petit boulot du
## jour (voir QuestPopup.tscn), indépendant de la composition.
##
## Les deux popups vivent désormais au niveau de Main (voir main.gd), pas ici :
## un popup doit assombrir tout l'écran, y compris la barre de nav, ce qui est
## impossible tant qu'il reste un enfant de cet onglet (rendu/routage d'input
## sous la NavBar, elle-même un sibling de ViewContainer sous Main). On se
## contente donc d'émettre une demande, exactement comme garden_root.gd le
## fait déjà pour settings_requested.
signal composition_requested(category_id: String, title: String)
signal quest_requested()

## category_id -> titre de la composition (Sport/fleurs -> Bouquet, Activité/
## légumes -> Panier). La catégorie Leçon (arbres) n'a pas de composition —
## design v3 §4 ne parle que de bouquets/paniers, jamais d'un équivalent pour
## les arbres.
const COMPOSITION_TITLES := {
	"sport": "Bouquet",
	"activity": "Panier",
}

@onready var heading_label: Label = $Header/Heading

func _ready() -> void:
	# Même couleur d'accent que le Kicker des Parcelles du Jardin
	# (Palette.category_accent), mais fixe : l'Atelier n'a pas UNE catégorie
	# (il propose Bouquet ET Panier), donc pas de category_id à lui passer —
	# on retombe sur la couleur de marque, qui est de toute façon la valeur
	# actuelle des 3 accents catégorie (non différenciés, cf. palette.gd).
	heading_label.add_theme_color_override("font_color", Palette.PRIMARY)

func _on_bouquet_card_gui_input(event: InputEvent) -> void:
	_on_card_tapped(event, "sport")

func _on_panier_card_gui_input(event: InputEvent) -> void:
	_on_card_tapped(event, "activity")

func _on_card_tapped(event: InputEvent, category_id: String) -> void:
	var tapped: bool = (event is InputEventScreenTouch and event.pressed) or (event is InputEventMouseButton and event.pressed)
	if tapped:
		composition_requested.emit(category_id, COMPOSITION_TITLES.get(category_id, ""))

func _on_quest_tab_button_pressed() -> void:
	quest_requested.emit()

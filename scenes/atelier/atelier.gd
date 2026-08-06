extends Control

## Onglet Atelier : point d'entrée pour composer un bouquet (Sport/fleurs) ou
## un panier (Activité/légumes) — la sélection des ingrédients, le prix estimé
## et la vente (marché ou quête client, choix automatique) se passent dans
## CompositionPopup (voir composition_popup.gd). Le marque-page de quêtes
## (QuestPopup) n'est plus propre à cet onglet : il vit désormais au niveau de
## Main, visible sur les 4 onglets (voir main.gd).
##
## CompositionPopup vit au niveau de Main (voir main.gd), pas ici : un popup
## doit assombrir tout l'écran, y compris la barre de nav, ce qui est
## impossible tant qu'il reste un enfant de cet onglet (rendu/routage d'input
## sous la NavBar, elle-même un sibling de ViewContainer sous Main). On se
## contente donc d'émettre une demande, exactement comme garden_root.gd le
## fait déjà pour settings_requested.
signal composition_requested(category_id: String, title: String)

## category_id -> titre de la composition (Sport/fleurs -> Bouquet, Activité/
## légumes -> Panier). La catégorie Leçon (arbres) n'a pas de composition —
## design v3 §4 ne parle que de bouquets/paniers, jamais d'un équivalent pour
## les arbres.
const COMPOSITION_TITLES := {
	"sport": "Bouquet",
	"activity": "Panier",
}

@onready var heading_label: Label = $Header/Heading
@onready var gold_counter: GoldCounter = $Header/GoldCounter

func _ready() -> void:
	# Même couleur d'accent que le Kicker des Parcelles du Jardin
	# (Palette.category_accent), mais fixe : l'Atelier n'a pas UNE catégorie
	# (il propose Bouquet ET Panier), donc pas de category_id à lui passer —
	# on retombe sur la couleur de marque, qui est de toute façon la valeur
	# actuelle des 3 accents catégorie (non différenciés, cf. palette.gd).
	heading_label.add_theme_color_override("font_color", Palette.PRIMARY)

## Appelé par main.gd à la fermeture de CompositionPopup (même schéma que
## market.gd::refresh_gold_label pour ShopPopup) : une vente change l'or
## pendant que ce popup masque l'Atelier, l'animation ne doit se jouer qu'une
## fois revenu sur cet écran, sans quoi elle serait invisible (le popup se
## ferme dès la vente réussie, voir composition_popup.gd::_on_sell_button_pressed).
func refresh_gold_label() -> void:
	gold_counter.refresh()

func _on_bouquet_card_gui_input(event: InputEvent) -> void:
	_on_card_tapped(event, "sport")

func _on_panier_card_gui_input(event: InputEvent) -> void:
	_on_card_tapped(event, "activity")

func _on_card_tapped(event: InputEvent, category_id: String) -> void:
	var tapped: bool = (event is InputEventScreenTouch and event.pressed) or (event is InputEventMouseButton and event.pressed)
	if tapped:
		composition_requested.emit(category_id, COMPOSITION_TITLES.get(category_id, ""))

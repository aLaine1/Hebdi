extends Control

## Onglet Marché : achat de graines/accessoires/décorations contre des Pièces
## d'or. Écran d'entrée façon Atelier — un Kicker/Prompt en haut (voir
## Header), puis 3 icônes (Graines, Accessoires, Décorations) disposées en
## triforce (une en haut, deux en bas) ; taper une icône demande l'ouverture
## de ShopPopup sur la catégorie correspondante (voir shop_popup.gd), qui vit
## désormais au niveau de Main — voir composition_requested dans atelier.gd
## pour la même raison (un popup doit assombrir toute la barre de nav, ce qui
## est impossible tant qu'il reste un enfant de cet onglet). Vendre des
## plantes se fait désormais uniquement depuis l'Atelier (composition d'un
## bouquet/panier), il n'y a plus rien à vendre ici.
signal shop_requested(kind: String)

@onready var heading_label: Label = $Header/Heading
@onready var gold_counter: GoldCounter = $Header/GoldCounter
@onready var _card_vboxes: Dictionary = {
	"seeds": $Icons/TopRow/SeedsCard/VBox,
	"accessories": $Icons/BottomRow/AccessoriesCard/VBox,
	"decorations": $Icons/BottomRow/DecorationsCard/VBox,
}

func _ready() -> void:
	# Même couleur d'accent que le Kicker des Parcelles du Jardin / de
	# l'Atelier (Palette.PRIMARY) — cf. atelier.gd pour le même choix.
	heading_label.add_theme_color_override("font_color", Palette.PRIMARY)
	refresh_gold_label()
	# Onglet reconstruit à chaque affichage (voir main.gd::_show_tab, qui
	# libère puis réinstancie), donc l'état de verrouillage courant suffit
	# ici — pas besoin d'écouter un changement de palier en direct.
	for kind in _card_vboxes:
		var unlocked: bool = TutorialService.is_market_card_unlocked(kind)
		_card_vboxes[kind].modulate = Color.WHITE if unlocked else Palette.TEXT_MUTED

## Appelé par main.gd (Main possède ShopPopup) à chaque fermeture/ouverture,
## pour refléter l'or dépensé sans que cet onglet ait de référence au popup —
## délègue l'affichage/animation à GoldCounter (voir gold_counter.gd),
## partagé avec l'Atelier et ShopPopup.
func refresh_gold_label() -> void:
	gold_counter.refresh()

func _on_seeds_card_gui_input(event: InputEvent) -> void:
	_on_icon_tapped(event, "seeds")

func _on_accessories_card_gui_input(event: InputEvent) -> void:
	_on_icon_tapped(event, "accessories")

func _on_decorations_card_gui_input(event: InputEvent) -> void:
	_on_icon_tapped(event, "decorations")

func _on_icon_tapped(event: InputEvent, kind: String) -> void:
	var tapped: bool = (event is InputEventScreenTouch and event.pressed) or (event is InputEventMouseButton and event.pressed)
	if tapped and TutorialService.is_market_card_unlocked(kind):
		shop_requested.emit(kind)

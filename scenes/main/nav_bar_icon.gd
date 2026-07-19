class_name NavBarIcon
extends TextureRect

## Icônes de la barre de navigation (Jardin/Atelier/Marché/Journal), chargées
## depuis assets/sprites/nav_bar/ (fournies en deux teintes toutes faites —
## grise pour inactif, verte pour actif — donc pas de modulate ici, on
## échange directement la texture ; voir main.gd::_highlight_active_tab).
## Remplace l'ancien rendu procédural de nav_icon.gd pour ces 4 onglets ; le
## bouton Réglages du Jardin (sans sprite fourni) continue d'utiliser
## nav_icon.gd tel quel.
enum Kind { GARDEN, ATELIER, MARKET, JOURNAL }

const GREY_TEXTURES := {
	Kind.GARDEN: preload("res://assets/sprites/nav_bar/ico_garden_grey.png"),
	Kind.ATELIER: preload("res://assets/sprites/nav_bar/ico_workshop_grey.png"),
	Kind.MARKET: preload("res://assets/sprites/nav_bar/ico_shop_grey.png"),
	Kind.JOURNAL: preload("res://assets/sprites/nav_bar/ico_logbook_grey.png"),
}
const GREEN_TEXTURES := {
	Kind.GARDEN: preload("res://assets/sprites/nav_bar/ico_garden_green.png"),
	Kind.ATELIER: preload("res://assets/sprites/nav_bar/ico_workshop_green.png"),
	Kind.MARKET: preload("res://assets/sprites/nav_bar/ico_shop_green.png"),
	Kind.JOURNAL: preload("res://assets/sprites/nav_bar/ico_logbook_green.png"),
}

@export var kind: Kind = Kind.GARDEN:
	set(value):
		kind = value
		_refresh()

var _active: bool = false

func _ready() -> void:
	_refresh()

func set_active(active: bool) -> void:
	_active = active
	_refresh()

func _refresh() -> void:
	texture = (GREEN_TEXTURES if _active else GREY_TEXTURES)[kind]

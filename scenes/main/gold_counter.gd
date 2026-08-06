class_name GoldCounter
extends HBoxContainer

## Affichage animé des Pièces d'or, réutilisé partout où une variation d'or
## doit être visible en direct — Marché (Header), Atelier (Header, pour la
## vente via CompositionPopup) et boutique (ShopPopup, pour l'achat) — voir
## chacun de ces écrans pour son instanciation et l'appel à refresh(). "Compteur
## qui défile" (style retenu après comparaison de plusieurs propositions
## d'animation) : la valeur affichée s'anime de l'ancien au nouveau total sur
## ~0.48s plutôt que de sauter directement, pièce qui tourne sur elle-même si
## l'or augmente, tremble si l'or diminue.

@onready var icon: TextureRect = $Icon
@onready var value_label: Label = $Value

## -1 tant qu'aucun affichage n'a eu lieu : le tout premier refresh() (à
## l'apparition de l'écran hébergeant ce compteur) doit peindre le montant
## directement, jamais compter depuis 0.
var _displayed_gold: int = -1
var _count_tween: Tween
var _icon_tween: Tween

func _ready() -> void:
	refresh()

## À appeler après toute action pouvant changer l'or, pendant que ce compteur
## est visible (vente, achat, fermeture d'un popup qui a pu en changer le
## montant...).
func refresh() -> void:
	var new_gold: int = int(SaveManager.data["gold_currency"])
	if _displayed_gold < 0:
		_displayed_gold = new_gold
		value_label.text = str(new_gold)
		return
	if new_gold == _displayed_gold:
		return
	_animate_change(_displayed_gold, new_gold)
	_displayed_gold = new_gold

func _animate_change(from: int, to: int) -> void:
	if _count_tween and _count_tween.is_valid():
		_count_tween.kill()
	if _icon_tween and _icon_tween.is_valid():
		_icon_tween.kill()
	icon.rotation = 0.0

	_count_tween = create_tween()
	_count_tween.tween_method(_set_display, from, to, 0.48).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

	_icon_tween = create_tween()
	if to > from:
		_icon_tween.tween_property(icon, "rotation", TAU, 0.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	else:
		# Petit tremblement amorti (3 allers-retours qui se resserrent) plutôt
		# qu'un tour complet — lecture immédiate "dépense" vs "gain".
		_icon_tween.tween_property(icon, "rotation", -0.22, 0.08)
		_icon_tween.tween_property(icon, "rotation", 0.22, 0.08)
		_icon_tween.tween_property(icon, "rotation", -0.14, 0.08)
		_icon_tween.tween_property(icon, "rotation", 0.0, 0.08)

func _set_display(value: int) -> void:
	value_label.text = str(value)

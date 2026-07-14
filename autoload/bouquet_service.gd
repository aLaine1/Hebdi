extends Node

## Composition de bouquets/paniers (design v3 §4) : jusqu'à 4 plantes d'une
## même catégorie, valorisées au prix marché courant (MarketService) avec un
## multiplicateur de diversité + un bonus accessoire optionnel cumulé.
## Encourage la récolte diversifiée plutôt que la vente en vrac de la
## première variété venue (objectif explicite du design).
##
## Le bonus accessoire est reçu en multiplicateur brut (pas un accessory_id) :
## la boutique d'accessoires n'existe pas encore (Phase 5) — ce découplage
## évite de câbler un ContentDB.get_accessory() prématuré. La Phase 5 n'aura
## qu'à passer accessory.bonus_multiplier ici, sans toucher ce fichier.

const MAX_ITEMS := 4

## Multiplicateur selon le nombre de variétés DISTINCTES dans la composition
## (pas le nombre total de plantes) — barème validé, design v3 §4/§13.
const _DIVERSITY_MULTIPLIER_BY_DISTINCT_COUNT := {
	1: 1.05,
	2: 1.15,
	3: 1.30,
	4: 1.50,
}

## true si la composition est vendable : 1 à 4 plantes, toutes de la même
## catégorie (un bouquet/panier ne mélange pas fleurs et légumes, design v3 §4).
func is_valid_composition(variety_ids: Array) -> bool:
	if variety_ids.is_empty() or variety_ids.size() > MAX_ITEMS:
		return false
	var category_id := ""
	for variety_id in variety_ids:
		var variety: PlantVarietyDef = ContentDB.get_variety(variety_id)
		if variety == null:
			return false
		if category_id.is_empty():
			category_id = variety.category_id
		elif variety.category_id != category_id:
			return false
	return true

## Valeur de vente : somme des prix marché courants × multiplicateur de
## diversité × bonus accessoire (cumulatifs, design v3 §4/§6). accessory_bonus
## = 1.0 -> pas d'accessoire. Composition invalide -> 0.0.
func compute_value(variety_ids: Array, accessory_bonus: float = 1.0) -> float:
	if not is_valid_composition(variety_ids):
		return 0.0

	var total := 0.0
	for variety_id in variety_ids:
		total += MarketService.get_current_price(variety_id)

	var distinct: Dictionary = {}
	for variety_id in variety_ids:
		distinct[variety_id] = true
	var diversity_multiplier: float = _DIVERSITY_MULTIPLIER_BY_DISTINCT_COUNT.get(distinct.size(), 1.0)

	return total * diversity_multiplier * accessory_bonus

## Vend la composition : vérifie le stock agrégé (une composition peut
## répéter une même variété) puis retire tout de l'InventoryService et
## crédite l'or à la valeur calculée. Tout ou rien : refuse sans rien retirer
## si le stock est insuffisant ne serait-ce que pour une des variétés.
func sell_bouquet(variety_ids: Array, accessory_bonus: float = 1.0) -> bool:
	if not is_valid_composition(variety_ids):
		return false

	var required: Dictionary = {}
	for variety_id in variety_ids:
		required[variety_id] = required.get(variety_id, 0) + 1
	for variety_id in required:
		if InventoryService.get_quantity(variety_id) < required[variety_id]:
			return false

	var value := compute_value(variety_ids, accessory_bonus)
	for variety_id in required:
		InventoryService.remove_item(variety_id, required[variety_id])
	SaveManager.data["gold_currency"] += int(round(value))
	SaveManager.save_data()
	return true

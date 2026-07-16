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
## Une seule plante ne fait pas un "bouquet" (design v3 §4, précisé par la
## refonte Atelier : la composition doit représenter un vrai geste, pas juste
## emballer une plante seule) — seul appelant UI, composition_popup.gd,
## applique déjà ce plancher, mais le service le fait respecter à tous les
## appelants (y compris QuestService.matches/complete_quest).
const MIN_ITEMS := 2

## Multiplicateur selon le nombre de variétés DISTINCTES dans la composition
## (pas le nombre total de plantes) — barème validé, design v3 §4/§13.
const _DIVERSITY_MULTIPLIER_BY_DISTINCT_COUNT := {
	1: 1.05,
	2: 1.15,
	3: 1.30,
	4: 1.50,
}

## true si la composition est vendable : 2 à 4 plantes, toutes de la même
## catégorie (un bouquet/panier ne mélange pas fleurs et légumes, design v3 §4).
func is_valid_composition(variety_ids: Array) -> bool:
	if variety_ids.size() < MIN_ITEMS or variety_ids.size() > MAX_ITEMS:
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

## Vend la composition : retire tout de l'InventoryService (tout ou rien, voir
## InventoryService.remove_composition) et crédite l'or à la valeur calculée.
func sell_bouquet(variety_ids: Array, accessory_bonus: float = 1.0) -> bool:
	if not is_valid_composition(variety_ids):
		return false

	var value := compute_value(variety_ids, accessory_bonus)
	if not InventoryService.remove_composition(variety_ids):
		return false

	SaveManager.add_gold(int(round(value)))
	# Succès "vente spécifique" (design v3 §10) : proxy = la plus grande
	# diversité jamais vendue en une seule composition, jamais réinitialisé.
	var distinct: Dictionary = {}
	for variety_id in variety_ids:
		distinct[variety_id] = true
	var stats: Dictionary = SaveManager.data["stats"]
	stats["max_bouquet_diversity_sold"] = max(int(stats["max_bouquet_diversity_sold"]), distinct.size())
	SaveManager.save_data()
	AchievementService.check_all()
	return true

extends Node

## Composition de bouquets/paniers (design v3 §4) : jusqu'à 4 plantes d'une
## même catégorie, valorisées au prix marché courant (MarketService) avec un
## multiplicateur de diversité + un bonus accessoire optionnel cumulé.
## Encourage la récolte diversifiée plutôt que la vente en vrac de la
## première variété venue (objectif explicite du design).
##
## Le bonus accessoire entre dans compute_value() comme un multiplicateur
## brut (pas un accessory_id) : ce calcul reste décorrélé d'AccessoryDef/
## ContentDB. sell_bouquet() accepte séparément un accessory_id optionnel,
## utilisé uniquement pour décompter une utilisation du lot (design v4 §1-2),
## jamais pour le calcul de la valeur elle-même.

const MAX_ITEMS := 4
## Une seule plante ne fait pas un "bouquet" (design v3 §4, précisé par la
## refonte Atelier : la composition doit représenter un vrai geste, pas juste
## emballer une plante seule) — seul appelant UI, composition_popup.gd,
## applique déjà ce plancher, mais le service le fait respecter à tous les
## appelants (y compris QuestService.matches/complete_quest).
const MIN_ITEMS := 2

## Bonus selon le nombre de variétés DISTINCTES dans la composition (pas le
## nombre total de plantes) — design v4, révisé suite au constat qu'un
## barème purement indexé sur la diversité (design v3) bonifiait même une
## composition à une seule variété répétée (×1.05), à l'opposé de l'objectif
## "encourager la récolte diversifiée". Neutre à 1 et 2 distinctes (la
## répétition est désormais pénalisée séparément, voir
## _SAME_VARIETY_PENALTY ci-dessous), la vraie récompense ne démarre qu'à
## partir de 3 distinctes. Voir design_v4_economy_rebalance.md §6.
const _DIVERSITY_BONUS_BY_DISTINCT_COUNT := {
	1: 1.0,
	2: 1.0,
	3: 1.15,
	4: 1.30,
}

## Pénalité multiplicative appliquée UNE SEULE FOIS dès qu'une variété
## apparaît en plusieurs exemplaires dans la composition — peu importe le
## nombre de doublons ou combien de variétés sont concernées. Design v4 §6.2
## (révisé) : une pénalité qui EMPIRE avec le nombre de doublons (ex. 0.8 par
## exemplaire en trop, version initiale) crée toujours une incitation à
## fractionner la vente en plusieurs petites compositions moins pénalisées
## (2×[2 identiques] rapportait alors plus qu'1×[4 identiques]) — un défaut
## mathématique inévitable dès qu'une pénalité PAR COMPOSITION décroît avec
## la quantité, quelle que soit sa valeur exacte. Une pénalité plate (une
## seule fois, peu importe le nombre de doublons) rend fractionner et
## combiner strictement équivalents : 4× identique (4×0.8) égale exactement
## 2×[2× identique] (2×[2×0.8]) — plus aucune raison de fractionner. Voir
## design_v4_economy_rebalance.md §6.1 (mise à jour).
const _SAME_VARIETY_PENALTY := 0.8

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

## Valeur de vente : somme des prix marché courants × pénalité de répétition
## × bonus de diversité × bonus accessoire (tous cumulatifs, design v4 §6).
## accessory_bonus = 1.0 -> pas d'accessoire. Composition invalide -> 0.0.
func compute_value(variety_ids: Array, accessory_bonus: float = 1.0) -> float:
	if not is_valid_composition(variety_ids):
		return 0.0

	var total := 0.0
	for variety_id in variety_ids:
		total += MarketService.get_current_price(variety_id)

	var counts: Dictionary = {}
	for variety_id in variety_ids:
		counts[variety_id] = counts.get(variety_id, 0) + 1

	var has_repeated_variety := false
	for variety_id in counts:
		if counts[variety_id] > 1:
			has_repeated_variety = true
			break
	var same_variety_penalty: float = _SAME_VARIETY_PENALTY if has_repeated_variety else 1.0

	var diversity_bonus: float = _DIVERSITY_BONUS_BY_DISTINCT_COUNT.get(counts.size(), 1.0)

	return total * same_variety_penalty * diversity_bonus * accessory_bonus

## Vend la composition : retire tout de l'InventoryService (tout ou rien, voir
## InventoryService.remove_composition) et crédite l'or à la valeur calculée.
## `accessory_id` (optionnel) sert UNIQUEMENT à décompter une utilisation du
## lot (design v4 §1-2, voir AccessoryService.consume_use) — compute_value
## reste décorrélé de tout accessory_id, seul accessory_bonus (le
## multiplicateur brut) entre dans le calcul de la valeur, pour ne pas
## coupler la logique de prix à AccessoryDef/ContentDB.
func sell_bouquet(variety_ids: Array, accessory_bonus: float = 1.0, accessory_id: String = "") -> bool:
	if not is_valid_composition(variety_ids):
		return false

	var value := compute_value(variety_ids, accessory_bonus)
	if not InventoryService.remove_composition(variety_ids):
		return false

	SaveManager.add_gold(int(round(value)))
	AccessoryService.consume_use(accessory_id)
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

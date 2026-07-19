extends Node

## Boutique de graines de rareté supérieure (design v3 §5) : acheter une
## graine d'un PALIER de rareté (peu commune/rare/légendaire) — pas une variété
## précise — remplace, au prochain cycle de la catégorie visée, le tirage
## commun par un tirage uniforme au sein de ce palier. Le pool commun
## (variétés "commune") reste le seul tirage gratuit et automatique,
## inchangé (voir HabitService._draw_common_variety, désormais filtré sur la
## rareté commune — point d'intégration identifié en amont dans
## docs/reward_revamp_phase0_inspection.md).
##
## [POINT OUVERT] Coût par palier de rareté non calibré (design v3 §13) —
## valeurs ci-dessous à ajuster librement.
const _COST_BY_RARITY := {
	PlantVarietyDef.Rarity.UNCOMMON: 50,
	PlantVarietyDef.Rarity.RARE: 120,
	PlantVarietyDef.Rarity.LEGENDARY: 250,
}

func is_locked(category_id: String) -> bool:
	return SaveManager.data["seed_shop"].get(category_id, {}).get("locked", false)

## Palier en attente pour cette catégorie, ou -1 si aucun achat en cours.
func get_pending_rarity(category_id: String) -> int:
	return SaveManager.data["seed_shop"].get(category_id, {}).get("pending_rarity", -1)

## Coût en Pièces d'or du palier, ou -1 si non vendable ("commune", palier inconnu).
func cost_for(rarity: PlantVarietyDef.Rarity) -> int:
	return _COST_BY_RARITY.get(rarity, -1)

## true si au moins une variété de ce palier existe dans la catégorie —
## sinon acheter la graine ne pourrait jamais rien planter.
func has_seeds_available(category_id: String, rarity: PlantVarietyDef.Rarity) -> bool:
	return not _pool_for_rarity(category_id, rarity).is_empty()

## Achète une graine du palier rarity pour category_id : verrouille l'onglet
## jusqu'à la plantation au cycle suivant. Refuse (sans rien modifier) si :
## la catégorie a déjà un achat en attente, le palier est "commune" (pool
## gratuit, jamais en boutique), aucune variété de ce palier n'existe dans la
## catégorie, ou l'or est insuffisant.
func buy_seed(category_id: String, rarity: PlantVarietyDef.Rarity) -> bool:
	if rarity == PlantVarietyDef.Rarity.COMMON:
		return false
	if is_locked(category_id):
		return false
	if not has_seeds_available(category_id, rarity):
		return false
	var cost: int = cost_for(rarity)
	if cost < 0 or SaveManager.data["gold_currency"] < cost:
		return false

	SaveManager.data["gold_currency"] -= cost
	SaveManager.data["seed_shop"][category_id] = {
		"locked": true,
		"pending_rarity": rarity,
	}
	SaveManager.save_data()
	return true

## Consomme l'achat en attente pour category_id (si présent) : tire une
## variété uniformément dans le palier acheté et réactive l'onglet. Appelé
## une seule fois, au moment où HabitService démarre un nouveau cycle — pas
## de SaveManager.save_data() ici, l'appelant sauvegarde déjà à la fin de
## cette opération. Retourne "" si aucun achat n'était en attente
## (comportement inchangé : le tirage commun reprend son cours).
func consume_pending_seed(category_id: String) -> String:
	var pending_rarity := get_pending_rarity(category_id)
	if pending_rarity < 0:
		return ""
	SaveManager.data["seed_shop"].erase(category_id)
	return _draw_from_rarity(category_id, pending_rarity as PlantVarietyDef.Rarity)

func _pool_for_rarity(category_id: String, rarity: PlantVarietyDef.Rarity) -> Array:
	return ContentDB.variety_database.get_by_category(category_id).filter(
		func(v: PlantVarietyDef) -> bool: return v.rarity == rarity
	)

## Tirage uniforme au sein du palier acheté, en excluant les variétés déjà
## complètes pour laisser une chance aux incomplètes (même philosophie que le
## pool commun, doc 3.3/4.3) — retombe sur tout le palier si toutes ses
## variétés sont déjà complètes plutôt que de bloquer le tirage.
func _draw_from_rarity(category_id: String, rarity: PlantVarietyDef.Rarity) -> String:
	var completed_ids: Array = HabitService.completed_variety_ids()
	var pool := _pool_for_rarity(category_id, rarity)
	var candidates: Array = pool.filter(func(v: PlantVarietyDef) -> bool: return not completed_ids.has(v.id))
	if candidates.is_empty():
		candidates = pool
	return candidates[randi() % candidates.size()].id if not candidates.is_empty() else ""

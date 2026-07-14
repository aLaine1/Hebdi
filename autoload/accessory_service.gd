extends Node

## Boutique d'accessoires de personnalisation (design v3 §6) : achat payé en
## Pièces d'or, stocké dans un inventaire d'accessoires SÉPARÉ de l'inventaire
## de plantes (InventoryService) — jamais vendable (règle anti-abus, design
## v3 §3), jamais consommé (contrairement aux plantes, un accessoire acheté
## une fois reste réutilisable sur n'importe quel bouquet/panier). Le bonus
## de valeur qu'il procure est un multiplicateur brut passé à
## BouquetService.compute_value/sell_bouquet, pas un accessory_id — voir
## bonus_multiplier_for() ci-dessous pour faire le pont entre les deux.

func is_owned(accessory_id: String) -> bool:
	return SaveManager.data["owned_accessories"].has(accessory_id)

func get_owned() -> Array:
	return SaveManager.data["owned_accessories"].duplicate()

## Achète accessory_id : refuse (sans rien modifier) si l'accessoire est
## inconnu, déjà possédé (rien à gagner à le racheter, il n'est jamais
## consommé), ou si l'or est insuffisant.
func buy_accessory(accessory_id: String) -> bool:
	var accessory: AccessoryDef = ContentDB.get_accessory(accessory_id)
	if accessory == null or is_owned(accessory_id):
		return false
	if SaveManager.data["gold_currency"] < accessory.cost_gold:
		return false

	SaveManager.data["gold_currency"] -= accessory.cost_gold
	SaveManager.data["owned_accessories"].append(accessory_id)
	SaveManager.save_data()
	return true

## Bonus multiplicatif de l'accessoire possédé, pour BouquetService (voir
## compute_value/sell_bouquet) — 1.0 (aucun effet) si l'id est vide, inconnu,
## ou pas possédé, plutôt que de laisser le bouquet planter un accessoire non
## acheté.
func bonus_multiplier_for(accessory_id: String) -> float:
	if accessory_id.is_empty() or not is_owned(accessory_id):
		return 1.0
	var accessory: AccessoryDef = ContentDB.get_accessory(accessory_id)
	return accessory.bonus_multiplier if accessory else 1.0

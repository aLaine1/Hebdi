extends Node

## Boutique d'accessoires de personnalisation (design v3 §6, révisé design v4
## §1-2) : achat payé en Pièces d'or, stocké dans un inventaire d'accessoires
## SÉPARÉ de l'inventaire de plantes (InventoryService) — jamais vendable
## (règle anti-abus, design v3 §3). Un achat crédite un LOT de LOT_SIZE
## utilisations plutôt qu'une possession permanente (design v4 : un achat
## unique sans limite rendait le bonus invisible sur la durée, noyé dans le
## bruit de la fluctuation marché) — chaque vente d'un bouquet/panier portant
## l'accessoire (marché ou remise à un client) décrémente le lot via
## consume_use(). Le bonus de valeur qu'il procure est un multiplicateur brut
## passé à BouquetService.compute_value/sell_bouquet, pas un accessory_id —
## voir bonus_multiplier_for() ci-dessous pour faire le pont entre les deux.
##
## Chaque catégorie a UN accessoire par défaut (AccessoryDef.is_default,
## cordon_blanc/sac_papier) : possédé sans achat et en quantité illimitée —
## is_owned()/remaining_uses() le traitent à part, jamais stocké dans
## owned_accessories (pas de compteur à décrémenter, jamais épuisé).

## Nombre d'utilisations créditées par achat (design_v4_economy_rebalance.md
## §2) — uniforme pour tous les accessoires achetables, pas de palier
## différencié (décision explicite : plus simple).
const LOT_SIZE := 5

func is_owned(accessory_id: String) -> bool:
	var accessory: AccessoryDef = ContentDB.get_accessory(accessory_id)
	if accessory != null and accessory.is_default:
		return true
	return SaveManager.data["owned_accessories"].has(accessory_id)

func get_owned() -> Array:
	return SaveManager.data["owned_accessories"].keys()

## Utilisations restantes pour accessory_id : -1 pour l'accessoire par défaut
## de sa catégorie (illimité, pas un compteur fini), 0 si jamais acheté ou
## épuisé, sinon le nombre réellement restant dans le lot en cours.
func remaining_uses(accessory_id: String) -> int:
	var accessory: AccessoryDef = ContentDB.get_accessory(accessory_id)
	if accessory != null and accessory.is_default:
		return -1
	return int(SaveManager.data["owned_accessories"].get(accessory_id, 0))

## Achète un lot de LOT_SIZE utilisations pour accessory_id : refuse (sans
## rien modifier) si l'accessoire est inconnu, déjà possédé (un lot en cours
## n'est pas rechargeable avant épuisement — et l'accessoire par défaut est
## déjà "possédé" via is_owned), ou si l'or est insuffisant.
func buy_accessory(accessory_id: String) -> bool:
	var accessory: AccessoryDef = ContentDB.get_accessory(accessory_id)
	if accessory == null or is_owned(accessory_id):
		return false
	if SaveManager.data["gold_currency"] < accessory.cost_gold:
		return false

	SaveManager.data["gold_currency"] -= accessory.cost_gold
	SaveManager.data["owned_accessories"][accessory_id] = LOT_SIZE
	SaveManager.save_data()
	return true

## Décompte une utilisation du lot en cours pour accessory_id — appelé à
## chaque vente d'un bouquet/panier portant cet accessoire (marché ET remise
## à un client, design v4 §7 : les deux consomment de la même façon). Sans
## effet pour un id vide, inconnu, l'accessoire par défaut (illimité), ou un
## accessoire pas possédé (ne devrait pas arriver si le flux d'achat/vente
## est respecté, mais rester sans effet plutôt que planter). Le lot épuisé
## (0 utilisation) est effacé de la sauvegarde : is_owned() redevient false et
## le bouton d'achat se réactive en boutique, sans code UI dédié (la boutique
## relit déjà is_owned() à chaque rafraîchissement).
func consume_use(accessory_id: String) -> void:
	if accessory_id.is_empty():
		return
	var accessory: AccessoryDef = ContentDB.get_accessory(accessory_id)
	if accessory == null or accessory.is_default:
		return
	var owned: Dictionary = SaveManager.data["owned_accessories"]
	if not owned.has(accessory_id):
		return
	owned[accessory_id] -= 1
	if owned[accessory_id] <= 0:
		owned.erase(accessory_id)
	SaveManager.save_data()

## Bonus multiplicatif de l'accessoire possédé, pour BouquetService (voir
## compute_value/sell_bouquet) — 1.0 (aucun effet) si l'id est vide, inconnu,
## ou pas possédé, plutôt que de laisser le bouquet planter un accessoire non
## acheté ou épuisé.
func bonus_multiplier_for(accessory_id: String) -> float:
	if accessory_id.is_empty() or not is_owned(accessory_id):
		return 1.0
	var accessory: AccessoryDef = ContentDB.get_accessory(accessory_id)
	return accessory.bonus_multiplier if accessory else 1.0

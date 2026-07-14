extends Node

## Quêtes clients (design v3 §7, sans PNJ nommé pour cette itération — hors
## scope explicite). Une quête active par catégorie, renouvelée après
## complétion (proposition de la passation) : un bouquet/panier composé
## (BouquetService) qui matche les critères est remis au client au lieu
## d'être vendu au marché — récompense en Pièces d'or fixe (pas le prix
## marché) + progression vers les succès liés aux quêtes (Phase 9).
##
## [POINT OUVERT] Barème de récompense non calibré (design v3 §13) — valeurs
## ci-dessous à ajuster librement.
const _BASE_REWARD_GOLD := 20
const _REWARD_GOLD_PER_DISTINCT_VARIETY := 15

func get_active_quest(category_id: String) -> Dictionary:
	for quest: Dictionary in SaveManager.data["quests"]["active"]:
		if quest["category_id"] == category_id:
			return quest
	return {}

## Garantit une quête active pour category_id : renvoie celle en cours si elle
## existe déjà (une seule par catégorie), sinon en génère et enregistre une
## nouvelle.
func ensure_active_quest(category_id: String) -> Dictionary:
	var existing := get_active_quest(category_id)
	if not existing.is_empty():
		return existing
	var quest := generate_quest(category_id)
	SaveManager.data["quests"]["active"].append(quest)
	SaveManager.save_data()
	return quest

## Mode développeur : remplace la quête active de category_id par une
## nouvelle, sans attendre une complétion réelle — utile pour tester
## différents critères générés sans passer par tout le flux de composition.
func dev_force_new_quest(category_id: String) -> void:
	var active: Array = SaveManager.data["quests"]["active"]
	active = active.filter(func(q: Dictionary) -> bool: return q["category_id"] != category_id)
	SaveManager.data["quests"]["active"] = active
	ensure_active_quest(category_id)

## Génère une demande aléatoire pour category_id : nombre de variétés
## distinctes exigées (borné par le nombre de variétés réellement disponibles
## dans la catégorie, jamais un objectif impossible à atteindre) et, une
## chance sur deux, un tag d'accessoire requis parmi les accessoires
## authored (voir ContentDB.get_accessories) — pas forcément déjà possédé,
## pour donner une raison d'aller l'acheter (design v3 §6).
func generate_quest(category_id: String) -> Dictionary:
	var variety_count: int = ContentDB.variety_database.get_by_category(category_id).size()
	var max_distinct: int = clampi(variety_count, 1, BouquetService.MAX_ITEMS)
	var min_distinct_varieties: int = randi_range(1, max_distinct)

	var required_accessory_tag := ""
	var accessories := ContentDB.get_accessories()
	if not accessories.is_empty() and randi() % 2 == 0:
		var accessory: AccessoryDef = accessories[randi() % accessories.size()]
		required_accessory_tag = accessory.tag

	return {
		"id": "quest_%d" % Time.get_ticks_usec(),
		"category_id": category_id,
		"min_distinct_varieties": min_distinct_varieties,
		"required_accessory_tag": required_accessory_tag,
		"reward_gold": _BASE_REWARD_GOLD + _REWARD_GOLD_PER_DISTINCT_VARIETY * min_distinct_varieties,
	}

## true si la composition (+ accessoire optionnel) satisfait les critères de
## quest : même catégorie, assez de variétés distinctes, et — si exigé — un
## accessoire du bon tag effectivement possédé (pas seulement connu de
## ContentDB, sans quoi on pourrait "tricher" avec un id jamais acheté).
func matches(quest: Dictionary, variety_ids: Array, accessory_id: String = "") -> bool:
	if quest.is_empty() or not BouquetService.is_valid_composition(variety_ids):
		return false
	var variety: PlantVarietyDef = ContentDB.get_variety(variety_ids[0])
	if variety.category_id != quest["category_id"]:
		return false

	var distinct: Dictionary = {}
	for variety_id in variety_ids:
		distinct[variety_id] = true
	if distinct.size() < int(quest["min_distinct_varieties"]):
		return false

	var required_tag: String = quest["required_accessory_tag"]
	if required_tag.is_empty():
		return true
	if not AccessoryService.is_owned(accessory_id):
		return false
	var accessory: AccessoryDef = ContentDB.get_accessory(accessory_id)
	return accessory != null and accessory.tag == required_tag

## Remet la composition au client actif de sa catégorie si elle matche :
## retire tout de l'InventoryService (tout ou rien), crédite la récompense
## FIXE de la quête (pas le prix marché — c'est une remise à un client, pas
## une vente), déplace la quête vers "completed" et en génère aussitôt une
## nouvelle pour la catégorie.
func complete_quest(variety_ids: Array, accessory_id: String = "") -> bool:
	if not BouquetService.is_valid_composition(variety_ids):
		return false
	var category_id: String = ContentDB.get_variety(variety_ids[0]).category_id
	var quest := get_active_quest(category_id)
	if not matches(quest, variety_ids, accessory_id):
		return false
	if not InventoryService.remove_composition(variety_ids):
		return false

	SaveManager.add_gold(int(quest["reward_gold"]))
	SaveManager.data["quests"]["active"].erase(quest)
	SaveManager.data["quests"]["completed"].append(quest)
	SaveManager.save_data()
	AchievementService.check_all()
	ensure_active_quest(category_id)
	return true

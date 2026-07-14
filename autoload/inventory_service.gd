extends Node

## Stock consommable de plantes récoltées (design v3 §2) — système
## indépendant de l'Herbier (permanent, jamais affecté par la vente ou la
## consommation, voir HabitService._record_herbarium_entry). Alimenté par
## HabitService à la complétion d'un cycle (voir _apply_watering), vidé par
## la vente (MarketService, Phase 2) ou la composition d'un bouquet/panier
## (Phase 3).
##
## Ne fait aucun SaveManager.save_data() lui-même : comme le reste du moteur
## de règles, c'est à l'appelant (l'opération complète : arrosage, vente...)
## de sauvegarder une fois à la fin, pas à chaque mutation individuelle.

func add_item(variety_id: String, quantity: int = 1) -> void:
	var inventory: Dictionary = SaveManager.data["inventory"]
	inventory[variety_id] = inventory.get(variety_id, 0) + quantity

func get_quantity(variety_id: String) -> int:
	return SaveManager.data["inventory"].get(variety_id, 0)

## Retire quantity exemplaires de variety_id si le stock est suffisant (false
## sinon, sans rien modifier). Ne touche jamais à l'Herbier : vendre/consommer
## la dernière copie d'une variété ne fait pas disparaître sa découverte
## (principe "jamais punitif").
func remove_item(variety_id: String, quantity: int = 1) -> bool:
	var inventory: Dictionary = SaveManager.data["inventory"]
	var current: int = inventory.get(variety_id, 0)
	if current < quantity:
		return false
	var remaining := current - quantity
	if remaining > 0:
		inventory[variety_id] = remaining
	else:
		inventory.erase(variety_id)
	return true

func get_all() -> Dictionary:
	return SaveManager.data["inventory"].duplicate()

## Retire toute une composition (une même variété peut apparaître plusieurs
## fois) d'un coup, tout ou rien : si le stock est insuffisant ne serait-ce
## que pour une des variétés, rien n'est retiré. Partagé par BouquetService
## (vente) et QuestService (remise au client) pour ne pas dupliquer cette
## vérification agrégée à chaque appelant.
func remove_composition(variety_ids: Array) -> bool:
	var required: Dictionary = {}
	for variety_id in variety_ids:
		required[variety_id] = required.get(variety_id, 0) + 1
	for variety_id in required:
		if get_quantity(variety_id) < required[variety_id]:
			return false
	for variety_id in required:
		remove_item(variety_id, required[variety_id])
	return true

extends Node

## Décorations de jardin (design v3 §9) : sink cosmétique pur, achat plus
## onéreux que les accessoires, AUCUN impact gameplay — uniquement un levier
## d'attachement visuel à long terme. Achat -> inventaire séparé, jamais
## vendable. Une décoration équipée par slot (DecorationDef.Slot) : équiper
## une clôture désélectionne l'ancienne clôture équipée, mais laisse le
## chemin/thème équipés intacts.

func is_owned(decoration_id: String) -> bool:
	return SaveManager.data["owned_decorations"].has(decoration_id)

func get_owned() -> Array:
	return SaveManager.data["owned_decorations"].duplicate()

## Achète decoration_id : refuse (sans rien modifier) si l'id est inconnu,
## déjà possédé, ou si l'or est insuffisant.
func buy_decoration(decoration_id: String) -> bool:
	var decoration: DecorationDef = ContentDB.get_decoration(decoration_id)
	if decoration == null or is_owned(decoration_id):
		return false
	if SaveManager.data["gold_currency"] < decoration.cost_gold:
		return false

	SaveManager.data["gold_currency"] -= decoration.cost_gold
	SaveManager.data["owned_decorations"].append(decoration_id)
	SaveManager.save_data()
	return true

## Décoration actuellement équipée pour ce slot, ou "" si aucune.
func get_equipped(slot: DecorationDef.Slot) -> String:
	return SaveManager.data["equipped_decorations"].get(DecorationDef.slot_key(slot), "")

## Équipe decoration_id : remplace l'ancienne décoration équipée du MÊME slot
## (une seule à la fois), sans toucher aux autres slots. Refuse si l'id est
## inconnu ou pas possédé.
func equip(decoration_id: String) -> bool:
	var decoration: DecorationDef = ContentDB.get_decoration(decoration_id)
	if decoration == null or not is_owned(decoration_id):
		return false

	SaveManager.data["equipped_decorations"][DecorationDef.slot_key(decoration.slot)] = decoration_id
	SaveManager.save_data()
	return true

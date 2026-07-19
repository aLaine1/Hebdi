extends TestCase

## Tests d'AccessoryService (autoload/accessory_service.gd) : achat contre
## Pièces d'or dans un inventaire séparé de celui des plantes (jamais
## vendable), lot de LOT_SIZE utilisations décompté à chaque vente (design v4
## §1-2, remplace l'ancienne possession permanente), bonus_multiplier_for()
## comme pont vers BouquetService, et l'accessoire par défaut de chaque
## catégorie (cordon_blanc/sac_papier, AccessoryDef.is_default) toujours
## possédé sans achat et jamais décompté.

func _fresh() -> void:
	SaveManager.reset()

func test_content_db_loads_authored_accessories() -> void:
	is_true(ContentDB.get_accessory("ruban_rouge") != null, "ruban_rouge.tres chargé")
	eq(ContentDB.get_accessory("ruban_rouge").bonus_multiplier, 1.15, "bonus du ruban rouge")

func test_default_accessory_is_owned_without_purchase() -> void:
	_fresh()
	is_true(AccessoryService.is_owned("cordon_blanc"), "cordon blanc possédé sans achat")
	is_true(AccessoryService.is_owned("sac_papier"), "sac en papier possédé sans achat")
	is_true(not AccessoryService.get_owned().has("cordon_blanc"), "pas ajouté à owned_accessories (jamais 'acheté')")

func test_default_accessory_bonus_is_neutral() -> void:
	_fresh()
	eq(AccessoryService.bonus_multiplier_for("cordon_blanc"), 1.0, "cordon blanc neutre")
	eq(AccessoryService.bonus_multiplier_for("sac_papier"), 1.0, "sac en papier neutre")

func test_default_accessory_remaining_uses_is_unlimited_sentinel() -> void:
	_fresh()
	eq(AccessoryService.remaining_uses("cordon_blanc"), -1, "défaut -> pas un compteur fini")

func test_default_accessory_never_consumed() -> void:
	_fresh()
	AccessoryService.consume_use("cordon_blanc")
	is_true(AccessoryService.is_owned("cordon_blanc"), "toujours possédé après consume_use (illimité)")
	eq(AccessoryService.remaining_uses("cordon_blanc"), -1, "toujours illimité")

func test_buy_accessory_rejects_default_accessory() -> void:
	_fresh()
	SaveManager.data["gold_currency"] = 999
	is_true(not AccessoryService.buy_accessory("cordon_blanc"), "déjà possédé par défaut -> achat refusé")
	eq(SaveManager.data["gold_currency"], 999, "or inchangé")

func test_is_owned_false_before_purchase() -> void:
	_fresh()
	is_true(not AccessoryService.is_owned("ruban_rouge"), "rien possédé après reset")

func test_buy_accessory_success_deducts_gold_and_grants_lot() -> void:
	_fresh()
	SaveManager.data["gold_currency"] = 100
	is_true(AccessoryService.buy_accessory("ruban_rouge"), "achat réussi")
	eq(SaveManager.data["gold_currency"], 100 - ContentDB.get_accessory("ruban_rouge").cost_gold, "or débité du coût")
	is_true(AccessoryService.is_owned("ruban_rouge"), "possédé après achat")
	is_true(AccessoryService.get_owned().has("ruban_rouge"), "présent dans get_owned()")
	eq(AccessoryService.remaining_uses("ruban_rouge"), AccessoryService.LOT_SIZE, "lot neuf de LOT_SIZE utilisations")

func test_buy_accessory_rejects_unknown_id() -> void:
	_fresh()
	SaveManager.data["gold_currency"] = 999
	is_true(not AccessoryService.buy_accessory("variete_inexistante_xyz"), "id inconnu -> refusé")
	eq(SaveManager.data["gold_currency"], 999, "or inchangé")

func test_buy_accessory_rejects_insufficient_gold() -> void:
	_fresh()
	SaveManager.data["gold_currency"] = 0
	is_true(not AccessoryService.buy_accessory("ruban_rouge"), "or insuffisant -> refusé")
	is_true(not AccessoryService.is_owned("ruban_rouge"), "pas possédé si l'achat échoue")

func test_buy_accessory_rejects_already_owned_with_uses_remaining() -> void:
	_fresh()
	SaveManager.data["gold_currency"] = 999
	is_true(AccessoryService.buy_accessory("ruban_rouge"), "premier achat réussi")
	var gold_after_first := int(SaveManager.data["gold_currency"])
	is_true(not AccessoryService.buy_accessory("ruban_rouge"), "lot pas épuisé -> deuxième achat refusé")
	eq(SaveManager.data["gold_currency"], gold_after_first, "or inchangé au deuxième essai")

func test_consume_use_decrements_remaining_uses() -> void:
	_fresh()
	SaveManager.data["gold_currency"] = 999
	AccessoryService.buy_accessory("ruban_rouge")
	AccessoryService.consume_use("ruban_rouge")
	eq(AccessoryService.remaining_uses("ruban_rouge"), AccessoryService.LOT_SIZE - 1, "une utilisation décomptée")
	is_true(AccessoryService.is_owned("ruban_rouge"), "toujours possédé, lot pas épuisé")

func test_consume_use_exhausts_lot_and_frees_the_slot_for_repurchase() -> void:
	_fresh()
	SaveManager.data["gold_currency"] = 999
	AccessoryService.buy_accessory("ruban_rouge")
	for i in AccessoryService.LOT_SIZE:
		AccessoryService.consume_use("ruban_rouge")
	is_true(not AccessoryService.is_owned("ruban_rouge"), "lot épuisé -> plus possédé")
	eq(AccessoryService.remaining_uses("ruban_rouge"), 0, "0 utilisation restante")
	is_true(AccessoryService.buy_accessory("ruban_rouge"), "rachetable une fois le lot épuisé")
	eq(AccessoryService.remaining_uses("ruban_rouge"), AccessoryService.LOT_SIZE, "nouveau lot neuf")

func test_consume_use_ignores_empty_unknown_or_unowned_id() -> void:
	_fresh()
	AccessoryService.consume_use("")
	AccessoryService.consume_use("variete_inexistante_xyz")
	AccessoryService.consume_use("ruban_rouge")  # jamais acheté
	is_true(not AccessoryService.is_owned("ruban_rouge"), "toujours pas possédé, aucun effet de bord")

func test_bonus_multiplier_for_unowned_or_unknown_is_neutral() -> void:
	_fresh()
	eq(AccessoryService.bonus_multiplier_for(""), 1.0, "pas d'accessoire -> neutre")
	eq(AccessoryService.bonus_multiplier_for("ruban_rouge"), 1.0, "pas encore acheté -> neutre (pas de triche via un id connu)")
	eq(AccessoryService.bonus_multiplier_for("variete_inexistante_xyz"), 1.0, "id inconnu -> neutre")

func test_bonus_multiplier_for_owned_accessory_matches_its_def() -> void:
	_fresh()
	SaveManager.data["gold_currency"] = 999
	AccessoryService.buy_accessory("ruban_rouge")
	eq(AccessoryService.bonus_multiplier_for("ruban_rouge"), ContentDB.get_accessory("ruban_rouge").bonus_multiplier, "bonus de l'accessoire possédé")

func test_get_accessories_for_category_matches_family() -> void:
	var sport_ids: Array = ContentDB.get_accessories_for_category("sport").map(func(a: AccessoryDef) -> String: return a.id)
	var activity_ids: Array = ContentDB.get_accessories_for_category("activity").map(func(a: AccessoryDef) -> String: return a.id)
	is_true(sport_ids.has("cordon_blanc") and sport_ids.has("ruban_rouge"), "famille bouquet : rubans/fils")
	is_true(activity_ids.has("sac_papier") and activity_ids.has("panier_osier"), "famille panier : paniers/cagettes")
	is_true(not sport_ids.has("sac_papier"), "pas de mélange entre familles")

func test_get_default_accessory_per_category() -> void:
	eq(ContentDB.get_default_accessory("sport").id, "cordon_blanc", "défaut bouquet : cordon blanc")
	eq(ContentDB.get_default_accessory("activity").id, "sac_papier", "défaut panier : sac en papier")

func test_get_purchasable_accessories_excludes_defaults() -> void:
	var purchasable: Array = ContentDB.get_purchasable_accessories()
	for accessory: AccessoryDef in purchasable:
		is_true(not accessory.is_default, "%s ne devrait pas être par défaut" % accessory.id)
	is_true(not purchasable.any(func(a: AccessoryDef) -> bool: return a.id == "cordon_blanc"), "cordon_blanc exclu")

extends TestCase

## Tests d'AccessoryService (autoload/accessory_service.gd) : achat contre
## Pièces d'or dans un inventaire séparé de celui des plantes (jamais
## vendable), et bonus_multiplier_for() comme pont vers BouquetService.

func _fresh() -> void:
	SaveManager.reset()

func test_content_db_loads_authored_accessories() -> void:
	is_true(ContentDB.get_accessory("ruban") != null, "ruban.tres chargé")
	eq(ContentDB.get_accessory("ruban").bonus_multiplier, 1.10, "bonus du ruban")

func test_is_owned_false_before_purchase() -> void:
	_fresh()
	is_true(not AccessoryService.is_owned("ruban"), "rien possédé après reset")

func test_buy_accessory_success_deducts_gold_and_grants_ownership() -> void:
	_fresh()
	SaveManager.data["gold_currency"] = 100
	is_true(AccessoryService.buy_accessory("ruban"), "achat réussi")
	eq(SaveManager.data["gold_currency"], 100 - ContentDB.get_accessory("ruban").cost_gold, "or débité du coût")
	is_true(AccessoryService.is_owned("ruban"), "possédé après achat")
	is_true(AccessoryService.get_owned().has("ruban"), "présent dans get_owned()")

func test_buy_accessory_rejects_unknown_id() -> void:
	_fresh()
	SaveManager.data["gold_currency"] = 999
	is_true(not AccessoryService.buy_accessory("variete_inexistante_xyz"), "id inconnu -> refusé")
	eq(SaveManager.data["gold_currency"], 999, "or inchangé")

func test_buy_accessory_rejects_insufficient_gold() -> void:
	_fresh()
	SaveManager.data["gold_currency"] = 0
	is_true(not AccessoryService.buy_accessory("ruban"), "or insuffisant -> refusé")
	is_true(not AccessoryService.is_owned("ruban"), "pas possédé si l'achat échoue")

func test_buy_accessory_rejects_already_owned() -> void:
	_fresh()
	SaveManager.data["gold_currency"] = 999
	is_true(AccessoryService.buy_accessory("ruban"), "premier achat réussi")
	var gold_after_first := int(SaveManager.data["gold_currency"])
	is_true(not AccessoryService.buy_accessory("ruban"), "déjà possédé -> deuxième achat refusé")
	eq(SaveManager.data["gold_currency"], gold_after_first, "or inchangé au deuxième essai")

func test_bonus_multiplier_for_unowned_or_unknown_is_neutral() -> void:
	_fresh()
	eq(AccessoryService.bonus_multiplier_for(""), 1.0, "pas d'accessoire -> neutre")
	eq(AccessoryService.bonus_multiplier_for("ruban"), 1.0, "pas encore acheté -> neutre (pas de triche via un id connu)")
	eq(AccessoryService.bonus_multiplier_for("variete_inexistante_xyz"), 1.0, "id inconnu -> neutre")

func test_bonus_multiplier_for_owned_accessory_matches_its_def() -> void:
	_fresh()
	SaveManager.data["gold_currency"] = 999
	AccessoryService.buy_accessory("emballage")
	eq(AccessoryService.bonus_multiplier_for("emballage"), ContentDB.get_accessory("emballage").bonus_multiplier, "bonus de l'accessoire possédé")

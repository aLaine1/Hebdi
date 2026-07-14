extends TestCase

## Tests de DecorationService (autoload/decoration_service.gd) : achat contre
## Pièces d'or dans un inventaire séparé (jamais vendable), équipement par
## slot (une clôture n'affecte pas le chemin/thème équipés), et survie de la
## clé de slot à un aller-retour JSON (voir DecorationDef.slot_key : une clé
## int serait silencieusement convertie en string par JSON.stringify).

func _fresh() -> void:
	SaveManager.reset()

func test_content_db_loads_authored_decorations() -> void:
	is_true(ContentDB.get_decoration("cloture_bois") != null, "cloture_bois.tres chargé")
	eq(ContentDB.get_decoration("cloture_bois").slot, DecorationDef.Slot.FENCE, "slot clôture")

func test_is_owned_false_before_purchase() -> void:
	_fresh()
	is_true(not DecorationService.is_owned("cloture_bois"), "rien possédé après reset")

func test_buy_decoration_success_deducts_gold_and_grants_ownership() -> void:
	_fresh()
	SaveManager.data["gold_currency"] = 999
	is_true(DecorationService.buy_decoration("cloture_bois"), "achat réussi")
	eq(SaveManager.data["gold_currency"], 999 - ContentDB.get_decoration("cloture_bois").cost_gold, "or débité du coût")
	is_true(DecorationService.is_owned("cloture_bois"), "possédé après achat")

func test_buy_decoration_rejects_unknown_id() -> void:
	_fresh()
	SaveManager.data["gold_currency"] = 999
	is_true(not DecorationService.buy_decoration("variete_inexistante_xyz"), "id inconnu -> refusé")

func test_buy_decoration_rejects_insufficient_gold() -> void:
	_fresh()
	SaveManager.data["gold_currency"] = 0
	is_true(not DecorationService.buy_decoration("cloture_bois"), "or insuffisant -> refusé")

func test_buy_decoration_rejects_already_owned() -> void:
	_fresh()
	SaveManager.data["gold_currency"] = 999
	is_true(DecorationService.buy_decoration("cloture_bois"), "premier achat réussi")
	var gold_after_first := int(SaveManager.data["gold_currency"])
	is_true(not DecorationService.buy_decoration("cloture_bois"), "déjà possédé -> refusé")
	eq(SaveManager.data["gold_currency"], gold_after_first, "or inchangé au deuxième essai")

func test_equip_rejects_unowned() -> void:
	_fresh()
	is_true(not DecorationService.equip("cloture_bois"), "pas possédé -> équipement refusé")
	eq(DecorationService.get_equipped(DecorationDef.Slot.FENCE), "", "aucune clôture équipée")

func test_equip_replaces_same_slot_only() -> void:
	_fresh()
	SaveManager.data["gold_currency"] = 999
	DecorationService.buy_decoration("cloture_bois")
	DecorationService.buy_decoration("cloture_pierre")
	DecorationService.buy_decoration("chemin_gravier")

	is_true(DecorationService.equip("cloture_bois"), "clôture bois équipée")
	is_true(DecorationService.equip("chemin_gravier"), "chemin gravier équipé")
	eq(DecorationService.get_equipped(DecorationDef.Slot.FENCE), "cloture_bois", "clôture toujours bois")
	eq(DecorationService.get_equipped(DecorationDef.Slot.PATH), "chemin_gravier", "chemin équipé sans toucher la clôture")

	is_true(DecorationService.equip("cloture_pierre"), "changement pour clôture pierre")
	eq(DecorationService.get_equipped(DecorationDef.Slot.FENCE), "cloture_pierre", "clôture remplacée")
	eq(DecorationService.get_equipped(DecorationDef.Slot.PATH), "chemin_gravier", "chemin inchangé par le changement de clôture")

func test_equipped_slot_key_survives_json_roundtrip() -> void:
	_fresh()
	SaveManager.data["gold_currency"] = 999
	DecorationService.buy_decoration("theme_printemps")
	DecorationService.equip("theme_printemps")

	var roundtripped: Dictionary = JSON.parse_string(JSON.stringify(SaveManager.data))
	SaveManager.data = roundtripped
	eq(DecorationService.get_equipped(DecorationDef.Slot.THEME), "theme_printemps", "le slot équipé se relit correctement après un aller-retour JSON")

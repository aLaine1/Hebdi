extends TestCase

## Tests de QuestService (autoload/quest_service.gd) : génération bornée,
## une quête active par catégorie, matching des critères (catégorie,
## diversité, tag d'accessoire) et complétion (récompense fixe, pas le prix
## marché — voir la distinction avec BouquetService.sell_bouquet).

func _fresh() -> void:
	SaveManager.reset()

func _set_active_quest(quest: Dictionary) -> void:
	SaveManager.data["quests"]["active"] = [quest]

func test_generate_quest_bounds() -> void:
	_fresh()
	var quest := QuestService.generate_quest("sport")
	eq(quest["category_id"], "sport", "catégorie correcte")
	is_true(quest["min_distinct_varieties"] >= 1 and quest["min_distinct_varieties"] <= 4, "diversité exigée bornée à [1, 4]")
	eq(quest["reward_gold"], 20 + 15 * quest["min_distinct_varieties"], "récompense dérivée de la diversité exigée")

func test_ensure_active_quest_reuses_existing() -> void:
	_fresh()
	var first := QuestService.ensure_active_quest("sport")
	var second := QuestService.ensure_active_quest("sport")
	eq(second["id"], first["id"], "une seule quête active par catégorie, pas régénérée à chaque appel")

func test_get_active_quest_empty_when_none() -> void:
	_fresh()
	eq(QuestService.get_active_quest("sport"), {}, "aucune quête active -> {}")

func test_matches_rejects_wrong_category() -> void:
	_fresh()
	var quest := {"id": "q1", "category_id": "sport", "min_distinct_varieties": 1, "required_accessory_tag": "", "reward_gold": 20}
	is_true(not QuestService.matches(quest, ["vegetable_001"]), "composition d'une autre catégorie -> refusée")

func test_matches_rejects_insufficient_diversity() -> void:
	_fresh()
	var quest := {"id": "q1", "category_id": "sport", "min_distinct_varieties": 3, "required_accessory_tag": "", "reward_gold": 20}
	is_true(not QuestService.matches(quest, ["flower_001", "flower_002"]), "2 distinctes < 3 exigées -> refusée")
	is_true(QuestService.matches(quest, ["flower_001", "flower_002", "flower_003"]), "3 distinctes -> acceptée")

func test_matches_requires_owned_accessory_of_right_tag() -> void:
	_fresh()
	var quest := {"id": "q1", "category_id": "sport", "min_distinct_varieties": 1, "required_accessory_tag": "ruban", "reward_gold": 20}
	is_true(not QuestService.matches(quest, ["flower_001"], ""), "pas d'accessoire fourni -> refusée")
	is_true(not QuestService.matches(quest, ["flower_001"], "ruban"), "ruban pas encore possédé -> refusée")

	SaveManager.data["gold_currency"] = 999
	AccessoryService.buy_accessory("emballage")
	is_true(not QuestService.matches(quest, ["flower_001"], "emballage"), "accessoire possédé mais mauvais tag -> refusée")

	AccessoryService.buy_accessory("ruban")
	is_true(QuestService.matches(quest, ["flower_001"], "ruban"), "ruban possédé, bon tag -> acceptée")

func test_complete_quest_success_credits_fixed_reward_and_renews_quest() -> void:
	_fresh()
	_set_active_quest({"id": "q1", "category_id": "sport", "min_distinct_varieties": 2, "required_accessory_tag": "", "reward_gold": 50})
	InventoryService.add_item("flower_001", 1)
	InventoryService.add_item("flower_002", 1)

	is_true(QuestService.complete_quest(["flower_001", "flower_002"]), "quête complétée")
	eq(SaveManager.data["gold_currency"], 50, "récompense FIXE de la quête créditée (pas un prix marché)")
	eq(InventoryService.get_quantity("flower_001"), 0, "flower_001 retiré")
	eq(InventoryService.get_quantity("flower_002"), 0, "flower_002 retiré")
	eq(SaveManager.data["quests"]["completed"].size(), 1, "quête déplacée vers completed")

	var new_active := QuestService.get_active_quest("sport")
	is_true(not new_active.is_empty() and new_active["id"] != "q1", "une nouvelle quête est aussitôt disponible pour la catégorie")

func test_complete_quest_fails_when_criteria_not_met() -> void:
	_fresh()
	_set_active_quest({"id": "q1", "category_id": "sport", "min_distinct_varieties": 3, "required_accessory_tag": "", "reward_gold": 50})
	InventoryService.add_item("flower_001", 1)
	is_true(not QuestService.complete_quest(["flower_001"]), "diversité insuffisante -> refusée")
	eq(SaveManager.data["gold_currency"], 0, "aucune récompense")
	eq(InventoryService.get_quantity("flower_001"), 1, "inventaire inchangé")

func test_complete_quest_fails_on_insufficient_stock_without_consuming_quest() -> void:
	_fresh()
	_set_active_quest({"id": "q1", "category_id": "sport", "min_distinct_varieties": 1, "required_accessory_tag": "", "reward_gold": 50})
	is_true(not QuestService.complete_quest(["flower_001"]), "pas de stock -> refusée")
	eq(SaveManager.data["gold_currency"], 0, "aucune récompense")
	eq(QuestService.get_active_quest("sport")["id"], "q1", "la quête active n'est pas consommée par un échec")

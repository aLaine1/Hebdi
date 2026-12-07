extends TestCase

## Tests de QuestService (autoload/quest_service.gd) : UNE seule quête active à
## la fois, parcours tutoriel scripté (4 étapes dans l'ordre) puis génération
## aléatoire (sport/activité seulement, jamais lesson), matching des critères
## (catégorie, diversité, tag d'accessoire, valeur minimale) et complétion
## (récompense fixe, pas le prix marché — voir la distinction avec
## BouquetService.sell_bouquet).

func _fresh() -> void:
	SaveManager.reset()

func _set_active_quest(quest: Dictionary) -> void:
	SaveManager.data["quests"]["active"] = quest

func _set_tutorial_index(index: int) -> void:
	SaveManager.data["quests"]["tutorial_index"] = index

func test_generate_quest_follows_scripted_tutorial_in_order() -> void:
	_fresh()
	for i in QuestService.TUTORIAL_QUESTS.size():
		_set_tutorial_index(i)
		var quest := QuestService.generate_quest()
		var expected: Dictionary = QuestService.TUTORIAL_QUESTS[i]
		eq(quest["category_id"], expected["category_id"], "étape %d : catégorie scriptée" % i)
		eq(quest["min_distinct_varieties"], expected["min_distinct_varieties"], "étape %d : diversité scriptée" % i)
		eq(quest["required_accessory_tag"], expected["required_accessory_tag"], "étape %d : accessoire scripté" % i)
		eq(quest["min_value_gold"], expected["min_value_gold"], "étape %d : valeur minimale scriptée" % i)
		eq(quest["reward_gold"], expected["reward_gold"], "étape %d : récompense scriptée" % i)
		is_true(not String(quest["id"]).is_empty(), "étape %d : id généré" % i)

## L'ex-étape 1 ("vendre un panier sans contrainte") a été retirée : le
## joueur a déjà composé/vendu bien avant que le marque-page de quête ne se
## débloque (onboarding global + quête d'introduction, voir
## test_completing_intro_quest_does_not_advance_tutorial_index_or_skip_first_step
## plus bas) — elle n'apprenait plus rien de neuf à ce stade.
func test_first_tutorial_quest_requires_ruban_rouge() -> void:
	_fresh()
	var quest: Dictionary = QuestService.TUTORIAL_QUESTS[0]
	eq(quest["category_id"], "sport", "quête 1 : un bouquet (fleurs)")
	eq(quest["required_accessory_tag"], "ruban_rouge", "quête 1 : ruban rouge exigé")

func test_second_tutorial_quest_requires_three_distinct_varieties() -> void:
	_fresh()
	var quest: Dictionary = QuestService.TUTORIAL_QUESTS[1]
	eq(quest["category_id"], "activity", "quête 2 : un panier (légumes)")
	eq(quest["min_distinct_varieties"], 3, "quête 2 : 3 variétés distinctes")

func test_third_tutorial_quest_requires_minimum_value() -> void:
	_fresh()
	var quest: Dictionary = QuestService.TUTORIAL_QUESTS[2]
	eq(quest["category_id"], "sport", "quête 3 : un bouquet (fleurs)")
	is_true(float(quest["min_value_gold"]) > 0.0, "quête 3 : valeur minimale exigée")

func test_generate_quest_after_tutorial_is_random_and_never_lesson() -> void:
	_fresh()
	_set_tutorial_index(QuestService.TUTORIAL_QUESTS.size())
	for i in 30:
		var quest := QuestService.generate_quest()
		is_true(quest["category_id"] == "sport" or quest["category_id"] == "activity", "génération aléatoire : jamais la catégorie leçon (pas de composition d'arbres dans l'Atelier)")
		is_true(int(quest["min_distinct_varieties"]) >= 1 and int(quest["min_distinct_varieties"]) <= 4, "diversité exigée bornée à [1, 4]")
		eq(quest["min_value_gold"], 0.0, "pas de critère de valeur au-delà du tutoriel")
		eq(quest["reward_gold"], 10 + 8 * int(quest["min_distinct_varieties"]), "prime dérivée de la diversité exigée")

func test_ensure_active_quest_reuses_existing() -> void:
	_fresh()
	var first := QuestService.ensure_active_quest()
	var second := QuestService.ensure_active_quest()
	eq(second["id"], first["id"], "une seule quête active à la fois, pas régénérée à chaque appel")

func test_get_active_quest_empty_when_none() -> void:
	_fresh()
	eq(QuestService.get_active_quest(), {}, "aucune quête active -> {}")

func test_dev_force_new_quest_replaces_active_without_touching_tutorial_index() -> void:
	_fresh()
	_set_tutorial_index(2)
	QuestService.ensure_active_quest()
	QuestService.dev_force_new_quest()
	is_true(not QuestService.get_active_quest().is_empty(), "une nouvelle quête active est générée")
	eq(int(SaveManager.data["quests"]["tutorial_index"]), 2, "dev_force_new_quest ne fait pas progresser le tutoriel")

func test_matches_rejects_wrong_category() -> void:
	_fresh()
	var quest := {"id": "q1", "category_id": "sport", "min_distinct_varieties": 1, "required_accessory_tag": "", "min_value_gold": 0.0, "reward_gold": 20}
	is_true(not QuestService.matches(quest, ["vegetable_001", "vegetable_002"]), "composition d'une autre catégorie -> refusée")

func test_matches_rejects_insufficient_diversity() -> void:
	_fresh()
	var quest := {"id": "q1", "category_id": "sport", "min_distinct_varieties": 3, "required_accessory_tag": "", "min_value_gold": 0.0, "reward_gold": 20}
	is_true(not QuestService.matches(quest, ["flower_001", "flower_002"]), "2 distinctes < 3 exigées -> refusée")
	is_true(QuestService.matches(quest, ["flower_001", "flower_002", "flower_003"]), "3 distinctes -> acceptée")

func test_matches_requires_owned_accessory_of_right_tag() -> void:
	_fresh()
	var quest := {"id": "q1", "category_id": "sport", "min_distinct_varieties": 1, "required_accessory_tag": "ruban_rouge", "min_value_gold": 0.0, "reward_gold": 20}
	is_true(not QuestService.matches(quest, ["flower_001", "flower_002"], ""), "pas d'accessoire fourni -> refusée")
	is_true(not QuestService.matches(quest, ["flower_001", "flower_002"], "ruban_rouge"), "ruban rouge pas encore possédé -> refusée")

	SaveManager.data["gold_currency"] = 999
	AccessoryService.buy_accessory("cordon_jute")
	is_true(not QuestService.matches(quest, ["flower_001", "flower_002"], "cordon_jute"), "accessoire possédé mais mauvais tag -> refusée")

	AccessoryService.buy_accessory("ruban_rouge")
	is_true(QuestService.matches(quest, ["flower_001", "flower_002"], "ruban_rouge"), "ruban rouge possédé, bon tag -> acceptée")

func test_matches_requires_minimum_sale_value() -> void:
	IsoWeek._set_fixed_now(2026, 1, 5)
	SaveManager.reset()
	var price := MarketService.get_current_price("flower_001")
	var two_common_value: float = price * 2 * 0.8  # 2x même variété -> pénalité de répétition x0.8 (design v4 §6.1)
	var quest := {"id": "q1", "category_id": "sport", "min_distinct_varieties": 1, "required_accessory_tag": "", "min_value_gold": two_common_value + 1.0, "reward_gold": 20}
	is_true(not QuestService.matches(quest, ["flower_001", "flower_001"]), "valeur insuffisante -> refusée")

	quest["min_value_gold"] = two_common_value - 1.0
	is_true(QuestService.matches(quest, ["flower_001", "flower_001"]), "valeur suffisante -> acceptée")

func test_matches_minimum_sale_value_accounts_for_accessory_bonus() -> void:
	IsoWeek._set_fixed_now(2026, 1, 5)
	SaveManager.reset()
	SaveManager.data["gold_currency"] = 999
	AccessoryService.buy_accessory("ruban_rouge")
	var price := MarketService.get_current_price("flower_001")
	var without_bonus: float = price * 2 * 0.8  # pénalité de répétition x0.8 (design v4 §6.1)
	var with_bonus: float = without_bonus * ContentDB.get_accessory("ruban_rouge").bonus_multiplier
	var quest := {"id": "q1", "category_id": "sport", "min_distinct_varieties": 1, "required_accessory_tag": "", "min_value_gold": without_bonus + 1.0, "reward_gold": 20}
	is_true(not QuestService.matches(quest, ["flower_001", "flower_001"], ""), "sans accessoire, valeur insuffisante -> refusée")

	quest["min_value_gold"] = with_bonus - 1.0
	is_true(QuestService.matches(quest, ["flower_001", "flower_001"], "ruban_rouge"), "bonus accessoire suffit à atteindre la valeur -> acceptée")

## La remise au client paie le prix de vente normal du lot PLUS la prime de
## quête : jamais moins qu'une vente au marché du même lot.
func test_complete_quest_success_credits_sale_price_plus_bonus_and_advances_tutorial() -> void:
	_fresh()
	_set_active_quest({"id": "q1", "category_id": "sport", "min_distinct_varieties": 2, "required_accessory_tag": "", "min_value_gold": 0.0, "reward_gold": 50, "is_tutorial_step": true})
	_set_tutorial_index(1)
	InventoryService.add_item("flower_001", 1)
	InventoryService.add_item("flower_002", 1)

	var sale_value := int(round(BouquetService.compute_value(["flower_001", "flower_002"])))
	is_true(QuestService.complete_quest(["flower_001", "flower_002"]), "quête complétée")
	eq(SaveManager.data["gold_currency"], sale_value + 50, "prix de vente normal + prime de quête crédités")
	eq(InventoryService.get_quantity("flower_001"), 0, "flower_001 retiré")
	eq(InventoryService.get_quantity("flower_002"), 0, "flower_002 retiré")
	eq(SaveManager.data["quests"]["completed"].size(), 1, "quête archivée dans l'historique")
	eq(int(SaveManager.data["quests"]["tutorial_index"]), 2, "le tutoriel avance d'une étape")

	var new_active := QuestService.get_active_quest()
	is_true(not new_active.is_empty() and new_active["id"] != "q1", "une nouvelle quête active est aussitôt disponible")

## Bug corrigé : la quête d'introduction du palier "graines" (voir
## TutorialService.refresh -> start_tutorial_intro_quest) n'appartient pas à
## TUTORIAL_QUESTS et ne doit donc jamais faire avancer tutorial_index — sans
## quoi TUTORIAL_QUESTS[0] ne s'affichait jamais, silencieusement "consommé"
## par la quête d'intro (voir l'ancien commentaire sur
## start_tutorial_intro_quest).
func test_completing_intro_quest_does_not_advance_tutorial_index_or_skip_first_step() -> void:
	_fresh()
	QuestService.start_tutorial_intro_quest("sport")
	eq(int(SaveManager.data["quests"]["tutorial_index"]), 0, "tutorial_index inchangé tant que la quête d'intro n'est pas complétée")

	# La quête d'intro exige 3 variétés distinctes dont au moins une peu
	# commune (voir start_tutorial_intro_quest) : flower_001 (peu commune),
	# flower_004 et flower_005 (communes) suffisent.
	InventoryService.add_item("flower_001", 1)
	InventoryService.add_item("flower_004", 1)
	InventoryService.add_item("flower_005", 1)
	is_true(QuestService.complete_quest(["flower_001", "flower_004", "flower_005"]), "quête d'intro complétée")
	eq(int(SaveManager.data["quests"]["tutorial_index"]), 0, "la quête d'intro ne fait PAS avancer tutorial_index")

	var next_quest := QuestService.get_active_quest()
	var expected: Dictionary = QuestService.TUTORIAL_QUESTS[0]
	eq(next_quest["category_id"], expected["category_id"], "TUTORIAL_QUESTS[0] proposée ensuite, jamais sautée")
	eq(next_quest["min_distinct_varieties"], expected["min_distinct_varieties"], "TUTORIAL_QUESTS[0] proposée ensuite, jamais sautée")

## Bug corrigé : le tirage de l'accessoire exigé piochait dans tous les
## accessoires achetables toutes catégories confondues au lieu de filtrer sur
## la catégorie de la quête — une quête "panier" pouvait exiger un ruban de
## bouquet, un carrousel qui n'apparaît jamais pour un panier dans
## CompositionPopup (voir composition_popup.gd::get_accessories_for_category),
## rendant la quête impossible à compléter.
func test_generate_random_quest_accessory_requirement_matches_its_own_category() -> void:
	_fresh()
	_set_tutorial_index(QuestService.TUTORIAL_QUESTS.size())
	for i in 60:
		var quest := QuestService.generate_quest()
		var tag: String = quest["required_accessory_tag"]
		if tag.is_empty():
			continue
		var found := false
		for accessory: AccessoryDef in ContentDB.get_accessories_for_category(quest["category_id"]):
			if accessory.tag == tag:
				found = true
				break
		is_true(found, "l'accessoire exigé appartient à la catégorie de la quête, jamais l'autre famille")

func test_complete_quest_after_tutorial_does_not_advance_index_further() -> void:
	_fresh()
	_set_tutorial_index(QuestService.TUTORIAL_QUESTS.size())
	_set_active_quest({"id": "q1", "category_id": "sport", "min_distinct_varieties": 1, "required_accessory_tag": "", "min_value_gold": 0.0, "reward_gold": 40})
	InventoryService.add_item("flower_001", 2)

	is_true(QuestService.complete_quest(["flower_001", "flower_001"]), "quête complétée")
	eq(int(SaveManager.data["quests"]["tutorial_index"]), QuestService.TUTORIAL_QUESTS.size(), "index de tutoriel plafonné une fois le tutoriel terminé")

## design v4 §7 : une remise à un client consomme une utilisation d'accessoire
## exactement comme une vente au marché, pas de traitement spécial.
func test_complete_quest_consumes_accessory_use() -> void:
	_fresh()
	SaveManager.data["gold_currency"] = 999
	AccessoryService.buy_accessory("ruban_rouge")
	_set_active_quest({"id": "q1", "category_id": "sport", "min_distinct_varieties": 1, "required_accessory_tag": "ruban_rouge", "min_value_gold": 0.0, "reward_gold": 50})
	InventoryService.add_item("flower_001", 2)

	is_true(QuestService.complete_quest(["flower_001", "flower_001"], "ruban_rouge"), "quête complétée avec l'accessoire exigé")
	eq(AccessoryService.remaining_uses("ruban_rouge"), AccessoryService.LOT_SIZE - 1, "une utilisation décomptée par la remise au client")

func test_complete_quest_fails_when_criteria_not_met() -> void:
	_fresh()
	_set_active_quest({"id": "q1", "category_id": "sport", "min_distinct_varieties": 3, "required_accessory_tag": "", "min_value_gold": 0.0, "reward_gold": 50})
	InventoryService.add_item("flower_001", 1)
	InventoryService.add_item("flower_002", 1)
	is_true(not QuestService.complete_quest(["flower_001", "flower_002"]), "diversité insuffisante -> refusée")
	eq(SaveManager.data["gold_currency"], 0, "aucune récompense")
	eq(InventoryService.get_quantity("flower_001"), 1, "inventaire inchangé")

func test_complete_quest_fails_on_insufficient_stock_without_consuming_quest() -> void:
	_fresh()
	_set_active_quest({"id": "q1", "category_id": "sport", "min_distinct_varieties": 1, "required_accessory_tag": "", "min_value_gold": 0.0, "reward_gold": 50})
	is_true(not QuestService.complete_quest(["flower_001", "flower_002"]), "pas de stock -> refusée")
	eq(SaveManager.data["gold_currency"], 0, "aucune récompense")
	eq(QuestService.get_active_quest()["id"], "q1", "la quête active n'est pas consommée par un échec")

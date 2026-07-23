extends TestCase

## Tests de TutorialService (autoload/tutorial_service.gd) : onboarding
## progressif d'une save neuve (palier 0, Jardin seul) jusqu'au palier final
## (quêtes débloquées), et non-régression pour une save déjà existante
## (voir aussi save_manager_test.gd pour la migration v8->v9 elle-même).

func _fresh() -> void:
	SaveManager.reset()

func test_fresh_save_starts_at_garden_only() -> void:
	_fresh()
	eq(TutorialService.stage(), TutorialService.STAGE_GARDEN_ONLY, "save neuve : palier 0")
	is_true(TutorialService.is_tab_unlocked("garden"), "jardin toujours débloqué")
	is_true(not TutorialService.is_tab_unlocked("atelier"), "atelier verrouillé au palier 0")
	is_true(not TutorialService.is_tab_unlocked("market"), "marché verrouillé au palier 0")
	is_true(not TutorialService.is_tab_unlocked("journal"), "journal verrouillé au palier 0")
	is_true(not TutorialService.is_quest_bookmark_unlocked(), "marque-page de quête masqué au palier 0")

func test_stage_advances_only_after_harvest_and_week_rollover() -> void:
	_fresh()
	EventBus.week_rolled_over.emit("sport", {})
	eq(TutorialService.stage(), TutorialService.STAGE_GARDEN_ONLY, "rollover sans récolte -> toujours palier 0")

	SaveManager.data["stats"]["total_harvests"] = 1
	EventBus.week_rolled_over.emit("sport", {})
	eq(TutorialService.stage(), TutorialService.STAGE_ATELIER_JOURNAL, "rollover après 1ère récolte -> palier 1")
	is_true(TutorialService.is_tab_unlocked("atelier"), "atelier débloqué au palier 1")
	is_true(TutorialService.is_tab_unlocked("journal"), "journal débloqué au palier 1")
	is_true(not TutorialService.is_tab_unlocked("market"), "marché encore verrouillé au palier 1")

func test_refresh_advances_stage_on_gold_thresholds() -> void:
	_fresh()
	SaveManager.data["tutorial"]["stage"] = TutorialService.STAGE_ATELIER_JOURNAL

	SaveManager.data["stats"]["total_gold_earned"] = 19
	TutorialService.refresh()
	eq(TutorialService.stage(), TutorialService.STAGE_ATELIER_JOURNAL, "19 or -> pas encore le marché")

	SaveManager.data["stats"]["total_gold_earned"] = 20
	TutorialService.refresh()
	eq(TutorialService.stage(), TutorialService.STAGE_MARKET_ACCESSORIES, "20 or -> marché (accessoires) débloqué")
	is_true(TutorialService.is_market_card_unlocked("accessories"), "carte Accessoires débloquée")
	is_true(not TutorialService.is_market_card_unlocked("seeds"), "carte Graines pas encore débloquée")
	is_true(not TutorialService.is_market_card_unlocked("decorations"), "décorations verrouillées en permanence")

	SaveManager.data["stats"]["total_gold_earned"] = 49
	TutorialService.refresh()
	eq(TutorialService.stage(), TutorialService.STAGE_MARKET_ACCESSORIES, "49 or -> graines pas encore débloquées")

	SaveManager.data["stats"]["total_gold_earned"] = 50
	TutorialService.refresh()
	eq(TutorialService.stage(), TutorialService.STAGE_SEEDS_UNLOCKED, "50 or -> carte Graines débloquée")
	is_true(TutorialService.is_market_card_unlocked("seeds"), "carte Graines débloquée")
	is_true(not TutorialService.is_market_card_unlocked("decorations"), "décorations toujours verrouillées")

func test_on_seed_purchased_only_records_uncommon_during_seeds_stage() -> void:
	_fresh()
	SaveManager.data["tutorial"]["stage"] = TutorialService.STAGE_MARKET_ACCESSORIES
	TutorialService.on_seed_purchased("sport", PlantVarietyDef.Rarity.UNCOMMON)
	eq(SaveManager.data["tutorial"]["seed_category_id"], "", "palier trop tôt -> rien mémorisé")

	SaveManager.data["tutorial"]["stage"] = TutorialService.STAGE_SEEDS_UNLOCKED
	TutorialService.on_seed_purchased("sport", PlantVarietyDef.Rarity.RARE)
	eq(SaveManager.data["tutorial"]["seed_category_id"], "", "rareté rare -> pas mémorisée, seule 'peu commune' compte")

	TutorialService.on_seed_purchased("activity", PlantVarietyDef.Rarity.UNCOMMON)
	eq(SaveManager.data["tutorial"]["seed_category_id"], "activity", "graine peu commune achetée au bon palier -> catégorie mémorisée")

func test_stage_advances_to_quests_unlocked_once_seed_actually_planted() -> void:
	_fresh()
	SaveManager.data["tutorial"]["stage"] = TutorialService.STAGE_SEEDS_UNLOCKED
	TutorialService.on_seed_purchased("sport", PlantVarietyDef.Rarity.UNCOMMON)

	# Graine encore en attente de plantation -> aucune avancée.
	SaveManager.data["seed_shop"]["sport"] = {"locked": true, "pending_rarity": PlantVarietyDef.Rarity.UNCOMMON}
	TutorialService.refresh()
	eq(TutorialService.stage(), TutorialService.STAGE_SEEDS_UNLOCKED, "toujours en attente tant que la graine n'a pas poussé")
	is_true(not TutorialService.is_quest_bookmark_unlocked(), "marque-page toujours masqué")

	# La graine est plantée (consommée) -> le palier final se débloque.
	SaveManager.data["seed_shop"].erase("sport")
	TutorialService.refresh()
	eq(TutorialService.stage(), TutorialService.STAGE_QUESTS_UNLOCKED, "graine plantée -> quêtes débloquées")
	is_true(TutorialService.is_quest_bookmark_unlocked(), "marque-page de quête révélé")

	var quest := QuestService.get_active_quest()
	eq(quest["category_id"], "sport", "quête d'intro dans la catégorie de la graine achetée")
	eq(quest["min_distinct_varieties"], 3, "quête d'intro : 3 variétés distinctes")
	is_true(quest.get("require_uncommon_variety", false), "quête d'intro : exige une variété peu commune")

func test_dev_skip_tutorial_unlocks_everything() -> void:
	_fresh()
	TutorialService.dev_skip_tutorial()
	eq(TutorialService.stage(), TutorialService.STAGE_QUESTS_UNLOCKED, "palier final atteint")
	is_true(TutorialService.is_tab_unlocked("atelier"), "atelier débloqué")
	is_true(TutorialService.is_tab_unlocked("market"), "marché débloqué")
	is_true(TutorialService.is_tab_unlocked("journal"), "journal débloqué")
	is_true(TutorialService.is_quest_bookmark_unlocked(), "marque-page débloqué")

func test_dev_advance_stage_moves_one_step_at_a_time() -> void:
	_fresh()
	TutorialService.dev_advance_stage()
	eq(TutorialService.stage(), TutorialService.STAGE_ATELIER_JOURNAL, "un cran à la fois, pas directement à la fin")
	TutorialService.dev_advance_stage()
	eq(TutorialService.stage(), TutorialService.STAGE_MARKET_ACCESSORIES, "deuxième cran")
	TutorialService.dev_advance_stage()
	eq(TutorialService.stage(), TutorialService.STAGE_SEEDS_UNLOCKED, "troisième cran")

func test_dev_advance_stage_defaults_quest_category_without_a_purchased_seed() -> void:
	_fresh()
	SaveManager.data["tutorial"]["stage"] = TutorialService.STAGE_SEEDS_UNLOCKED
	TutorialService.dev_advance_stage()
	eq(TutorialService.stage(), TutorialService.STAGE_QUESTS_UNLOCKED, "dernier cran atteint")
	var quest := QuestService.get_active_quest()
	eq(quest["category_id"], "sport", "sans graine réellement achetée, retombe sur 'sport' pour la démo")

func test_banner_text_for_garden_disappears_past_stage_zero() -> void:
	_fresh()
	is_true(not TutorialService.get_banner_text("garden").is_empty(), "palier 0 : bannière jardin non vide")
	SaveManager.data["tutorial"]["stage"] = TutorialService.STAGE_ATELIER_JOURNAL
	eq(TutorialService.get_banner_text("garden"), "", "palier 1 : plus rien à dire côté jardin")
	eq(TutorialService.get_banner_text("market"), "", "palier 1 : rien côté marché non plus")

extends TestCase

## Tests de SeedShopService (autoload/seed_shop_service.gd) et de son point
## d'intégration critique dans HabitService._new_cycle_state (design v3 §5) :
## achat d'une graine d'un PALIER de rareté (pas une variété précise) ->
## tirage restreint à ce palier au cycle suivant, à la place du tirage commun
## (désormais restreint aux variétés "commune", voir HabitService._draw_common_variety).
## Onglet reverrouillé puis déverrouillé au bon moment.
##
## Sans rarity.txt réel encore déposé (Phase 0), les variétés non communes
## sont simulées en enregistrant temporairement une PlantVarietyDef dans
## ContentDB.variety_database.

func _fresh(year: int, month: int, day: int) -> void:
	IsoWeek._set_fixed_now(year, month, day)
	SaveManager.reset()

func _register_test_variety(id: String, category_id: String, rarity: PlantVarietyDef.Rarity) -> void:
	var v := PlantVarietyDef.new()
	v.id = id
	v.category_id = category_id
	v.rarity = rarity
	ContentDB.variety_database.varieties.append(v)

func _unregister_test_variety(id: String) -> void:
	for v: PlantVarietyDef in ContentDB.variety_database.varieties:
		if v.id == id:
			ContentDB.variety_database.varieties.erase(v)
			return

func test_cost_for_common_returns_negative_one() -> void:
	eq(SeedShopService.cost_for(PlantVarietyDef.Rarity.COMMON), -1, "palier commune -> pas vendu en boutique")

func test_buy_seed_rejects_common_rarity() -> void:
	_fresh(2026, 1, 5)
	SaveManager.data["gold_currency"] = 999
	is_true(not SeedShopService.buy_seed("sport", PlantVarietyDef.Rarity.COMMON), "palier commune -> achat refusé")
	eq(SaveManager.data["gold_currency"], 999, "or inchangé")

## "lesson" (arbres) plutôt que "sport" : depuis l'ajout de rarity.txt réels
## pour tester l'onglet Graines (flower_008 = légendaire), sport a maintenant
## une vraie variété légendaire — lesson reste sans rarity.txt et convient
## donc mieux pour vérifier le rejet "aucune variété de ce palier".
func test_buy_seed_rejects_when_no_variety_of_that_rarity_exists() -> void:
	_fresh(2026, 1, 5)
	SaveManager.data["gold_currency"] = 999
	is_true(not SeedShopService.buy_seed("lesson", PlantVarietyDef.Rarity.LEGENDARY), "aucune variété légendaire dans lesson -> achat refusé")

func test_buy_seed_success_deducts_gold_and_locks_category() -> void:
	_fresh(2026, 1, 5)
	_register_test_variety("test_rare_sport", "sport", PlantVarietyDef.Rarity.RARE)
	SaveManager.data["gold_currency"] = 999
	var cost := SeedShopService.cost_for(PlantVarietyDef.Rarity.RARE)
	is_true(SeedShopService.buy_seed("sport", PlantVarietyDef.Rarity.RARE), "achat réussi")
	eq(SaveManager.data["gold_currency"], 999 - cost, "or débité du coût du palier")
	is_true(SeedShopService.is_locked("sport"), "catégorie verrouillée après achat")
	eq(SeedShopService.get_pending_rarity("sport"), PlantVarietyDef.Rarity.RARE, "palier en attente enregistré")
	_unregister_test_variety("test_rare_sport")

func test_buy_seed_rejects_when_already_locked() -> void:
	_fresh(2026, 1, 5)
	_register_test_variety("test_rare_sport", "sport", PlantVarietyDef.Rarity.RARE)
	_register_test_variety("test_legendary_sport", "sport", PlantVarietyDef.Rarity.LEGENDARY)
	SaveManager.data["gold_currency"] = 999
	is_true(SeedShopService.buy_seed("sport", PlantVarietyDef.Rarity.RARE), "premier achat réussi")
	is_true(not SeedShopService.buy_seed("sport", PlantVarietyDef.Rarity.LEGENDARY), "deuxième achat refusé -> catégorie déjà verrouillée")
	eq(SeedShopService.get_pending_rarity("sport"), PlantVarietyDef.Rarity.RARE, "le palier en attente reste le premier acheté")
	_unregister_test_variety("test_rare_sport")
	_unregister_test_variety("test_legendary_sport")

func test_buy_seed_rejects_insufficient_gold() -> void:
	_fresh(2026, 1, 5)
	_register_test_variety("test_rare_sport", "sport", PlantVarietyDef.Rarity.RARE)
	SaveManager.data["gold_currency"] = 0
	is_true(not SeedShopService.buy_seed("sport", PlantVarietyDef.Rarity.RARE), "or insuffisant -> achat refusé")
	is_true(not SeedShopService.is_locked("sport"), "catégorie non verrouillée si l'achat échoue")
	_unregister_test_variety("test_rare_sport")

func test_consume_pending_seed_returns_empty_when_none() -> void:
	_fresh(2026, 1, 5)
	eq(SeedShopService.consume_pending_seed("sport"), "", "aucun achat en attente -> \"\"")

## Vérifie le palier tiré (rare), pas l'identité exacte de la variété : depuis
## l'ajout de rarity.txt réels pour tester l'onglet Graines, sport a aussi une
## vraie variété rare (flower_006) en plus de celle injectée ici — un tirage
## uniforme entre les deux serait un test flaky s'il fallait deviner laquelle
## sort (même piège que celui documenté dans
## test_buy_seed_rejects_when_no_variety_of_that_rarity_exists ci-dessus).
func test_purchased_seed_restricts_next_draw_to_its_rarity() -> void:
	_fresh(2026, 1, 5)
	HabitService.check_week_rollover()  # ouvre le cycle W02 avec le tirage commun habituel
	_register_test_variety("test_rare_sport", "sport", PlantVarietyDef.Rarity.RARE)
	SaveManager.data["gold_currency"] = 999
	is_true(SeedShopService.buy_seed("sport", PlantVarietyDef.Rarity.RARE), "achat réussi")

	IsoWeek._set_fixed_now(2026, 1, 12)  # semaine suivante -> nouveau cycle
	HabitService.check_week_rollover()

	var variety_id: String = SaveManager.data["categories"]["sport"]["variety_id"]
	var variety: PlantVarietyDef = ContentDB.get_variety(variety_id)
	is_true(variety != null and variety.category_id == "sport" and variety.rarity == PlantVarietyDef.Rarity.RARE, "palier acheté (rare) respecté au lieu du tirage commun")
	is_true(not SeedShopService.is_locked("sport"), "onglet réactivé une fois la graine plantée")
	eq(SeedShopService.get_pending_rarity("sport"), -1, "plus d'achat en attente après plantation")
	_unregister_test_variety("test_rare_sport")

func test_no_pending_seed_keeps_common_draw_restricted_to_common_rarity() -> void:
	_fresh(2026, 1, 5)
	_register_test_variety("test_rare_sport", "sport", PlantVarietyDef.Rarity.RARE)
	HabitService.check_week_rollover()
	IsoWeek._set_fixed_now(2026, 1, 12)
	HabitService.check_week_rollover()

	var variety_id: String = SaveManager.data["categories"]["sport"]["variety_id"]
	eq(variety_id != "test_rare_sport", true, "sans achat, le tirage commun ne pioche jamais dans un palier supérieur")
	var variety: PlantVarietyDef = ContentDB.get_variety(variety_id)
	is_true(variety != null and variety.category_id == "sport" and variety.rarity == PlantVarietyDef.Rarity.COMMON, "tirage commun -> variété commune de la catégorie")
	is_true(not SeedShopService.is_locked("sport"), "aucun verrou sans achat")
	_unregister_test_variety("test_rare_sport")

## Même principe (doc 3.3) que le tirage commun, appliqué cette fois au
## tirage restreint à un palier acheté (_draw_from_rarity) : une variété de ce
## palier déjà "complete" dans l'herbier ne doit plus sortir tant qu'il en
## reste une incomplète. "lesson" (arbres) n'a aucune vraie variété rare —
## utilisé ici comme catégorie neutre pour ne mélanger que les 2 variétés
## injectées par ce test, tirage déterministe sur la seule incomplète.
func test_purchased_seed_draw_excludes_completed_varieties() -> void:
	_fresh(2026, 1, 5)
	_register_test_variety("test_rare_a", "lesson", PlantVarietyDef.Rarity.RARE)
	_register_test_variety("test_rare_b", "lesson", PlantVarietyDef.Rarity.RARE)
	HabitService.check_week_rollover()
	SaveManager.data["herbarium"].append({
		"variety_id": "test_rare_a", "category_id": "lesson",
		"week_obtained": "x", "status": "complete", "stage": 4, "gilded": false,
	})
	SaveManager.data["gold_currency"] = 999
	is_true(SeedShopService.buy_seed("lesson", PlantVarietyDef.Rarity.RARE), "achat réussi")

	IsoWeek._set_fixed_now(2026, 2, 2)  # mois suivant -> nouveau cycle mensuel (lesson)
	HabitService.check_week_rollover()

	eq(SaveManager.data["categories"]["lesson"]["variety_id"], "test_rare_b", "seule variété rare encore incomplète tirée, pas celle déjà complète")
	_unregister_test_variety("test_rare_a")
	_unregister_test_variety("test_rare_b")

## Repli doc 3.3 côté palier acheté : si la seule variété disponible dans ce
## palier est déjà complète, le tirage retombe dessus plutôt que d'échouer.
func test_purchased_seed_draw_falls_back_to_full_rarity_pool_once_all_completed() -> void:
	_fresh(2026, 1, 5)
	_register_test_variety("test_rare_a", "lesson", PlantVarietyDef.Rarity.RARE)
	HabitService.check_week_rollover()
	SaveManager.data["herbarium"].append({
		"variety_id": "test_rare_a", "category_id": "lesson",
		"week_obtained": "x", "status": "complete", "stage": 4, "gilded": false,
	})
	SaveManager.data["gold_currency"] = 999
	is_true(SeedShopService.buy_seed("lesson", PlantVarietyDef.Rarity.RARE), "achat réussi")

	IsoWeek._set_fixed_now(2026, 2, 2)
	HabitService.check_week_rollover()

	eq(SaveManager.data["categories"]["lesson"]["variety_id"], "test_rare_a", "seule variété rare disponible déjà complète -> repli dessus plutôt qu'un tirage vide")
	_unregister_test_variety("test_rare_a")

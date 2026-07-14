extends TestCase

## Tests d'AchievementService (autoload/achievement_service.gd) : un test par
## type de déclencheur (design v3 §10), franchissement de seuil vs en
## dessous, et non-régression (jamais reverrouillé une fois débloqué).

func _fresh(year: int, month: int, day: int) -> void:
	IsoWeek._set_fixed_now(year, month, day)
	SaveManager.reset()

func test_content_db_loads_authored_achievements() -> void:
	var a: AchievementDef = ContentDB.get_achievement("recolte_10")
	is_true(a != null, "recolte_10.tres chargé")
	eq(a.trigger, AchievementDef.Trigger.HARVEST_COUNT, "déclencheur récolte cumulée")
	eq(a.threshold, 10, "seuil 10")

func test_harvest_count_below_threshold_does_not_unlock() -> void:
	_fresh(2026, 1, 5)
	SaveManager.data["stats"]["total_harvests"] = 9
	AchievementService.check_all()
	is_true(not AchievementService.is_unlocked("recolte_10"), "9 récoltes < 10 -> pas débloqué")

func test_harvest_count_at_threshold_unlocks() -> void:
	_fresh(2026, 1, 5)
	SaveManager.data["stats"]["total_harvests"] = 10
	AchievementService.check_all()
	is_true(AchievementService.is_unlocked("recolte_10"), "10 récoltes -> débloqué")
	eq(SaveManager.data["achievements"]["recolte_10"], IsoWeek.today_date_string(), "date de déblocage enregistrée")

func test_gold_milestone_uses_lifetime_total_not_current_balance() -> void:
	_fresh(2026, 1, 5)
	SaveManager.data["gold_currency"] = 500       # solde courant élevé...
	SaveManager.data["stats"]["total_gold_earned"] = 99  # ...mais peu gagné au total
	AchievementService.check_all()
	is_true(not AchievementService.is_unlocked("pecule_100"), "le solde courant ne compte pas, seul le cumulé gagné")

	SaveManager.data["stats"]["total_gold_earned"] = 100
	AchievementService.check_all()
	is_true(AchievementService.is_unlocked("pecule_100"), "100 gagnés au total -> débloqué")

func test_seniority_unlocks_after_enough_days() -> void:
	_fresh(2026, 1, 12)
	SaveManager.data["stats"]["first_launch_date"] = "2026-01-05"  # 7 jours plus tôt
	AchievementService.check_all()
	is_true(AchievementService.is_unlocked("anciennete_7j"), "7 jours d'ancienneté -> débloqué")

func test_seniority_does_not_unlock_before_enough_days() -> void:
	_fresh(2026, 1, 10)
	SaveManager.data["stats"]["first_launch_date"] = "2026-01-05"  # 5 jours plus tôt
	AchievementService.check_all()
	is_true(not AchievementService.is_unlocked("anciennete_7j"), "5 jours < 7 -> pas débloqué")

func test_specific_sale_unlocks_at_max_diversity() -> void:
	_fresh(2026, 1, 5)
	SaveManager.data["stats"]["max_bouquet_diversity_sold"] = 3
	AchievementService.check_all()
	is_true(not AchievementService.is_unlocked("bouquet_complet"), "3 variétés < 4 -> pas débloqué")

	SaveManager.data["stats"]["max_bouquet_diversity_sold"] = 4
	AchievementService.check_all()
	is_true(AchievementService.is_unlocked("bouquet_complet"), "bouquet 4 variétés déjà vendu -> débloqué")

func test_quests_completed_unlocks_at_threshold() -> void:
	_fresh(2026, 1, 5)
	AchievementService.check_all()
	is_true(not AchievementService.is_unlocked("client_1"), "aucune quête complétée -> pas débloqué")

	SaveManager.data["quests"]["completed"].append({"id": "q1"})
	AchievementService.check_all()
	is_true(AchievementService.is_unlocked("client_1"), "1 quête complétée -> débloqué")
	is_true(not AchievementService.is_unlocked("client_20"), "1 < 20 -> palier supérieur pas débloqué")

func test_herbarium_completion_zero_does_not_unlock() -> void:
	_fresh(2026, 1, 5)
	AchievementService.check_all()
	is_true(not AchievementService.is_unlocked("herbier_50pct"), "aucune variété complétée -> pas débloqué")

func test_herbarium_full_completion_unlocks_all_percent_tiers() -> void:
	_fresh(2026, 1, 5)
	var herbarium: Array = []
	for v: PlantVarietyDef in ContentDB.variety_database.varieties:
		herbarium.append({"variety_id": v.id, "category_id": v.category_id, "status": "complete", "stage": 3, "gilded": false, "week_obtained": "2026-W01"})
	SaveManager.data["herbarium"] = herbarium

	AchievementService.check_all()
	is_true(AchievementService.is_unlocked("herbier_100pct"), "100% de l'herbier -> débloqué")
	is_true(AchievementService.is_unlocked("herbier_50pct"), "100% implique aussi le palier 50%")

func test_check_all_never_relocks_once_unlocked() -> void:
	_fresh(2026, 1, 5)
	SaveManager.data["stats"]["total_harvests"] = 10
	AchievementService.check_all()
	is_true(AchievementService.is_unlocked("recolte_10"), "débloqué une première fois")

	SaveManager.data["stats"]["total_harvests"] = 0  # régression artificielle (ne devrait jamais arriver en vrai)
	AchievementService.check_all()
	is_true(AchievementService.is_unlocked("recolte_10"), "jamais reverrouillé, même si la statistique sous-jacente régresse")

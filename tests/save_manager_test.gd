extends TestCase

## Tests de la migration de sauvegarde (autoload/save_manager.gd), surtout
## V1 -> V6 (économie du revamp récompenses, voir
## docs/reward_revamp_phase0_inspection.md) : une save existante ne doit
## jamais perdre de données ni planter quand de nouveaux champs apparaissent.

func test_v1_save_migrates_to_latest_with_safe_defaults() -> void:
	var raw := {
		"schema_version": 1,
		"categories": {"sport": {"stage": 2}},
		"herbarium": [{"variety_id": "flower_001"}],
		"weekly_history": {},
		"badges": {"bouquet": 2},
		"badge_currency": 2,
		"rewards_redeemed": [],
		"settings": {"reminder_hour": 19, "reminder_minute": 0},
	}
	var migrated := SaveManager._migrate(raw)

	eq(migrated["schema_version"], 9, "version relevée à la dernière (9)")
	eq(migrated["gold_currency"], 0, "monnaie neuve à 0")
	eq(migrated["inventory"], {}, "inventaire neuf vide")
	eq(migrated["seed_shop"], {}, "graines boutique neuves déverrouillées")
	eq(migrated["market"], {"week_id": "", "prices": {}}, "marché neuf vide")
	eq(migrated["quests"], {"active": {}, "completed": [], "tutorial_index": 4}, "quêtes neuves vides, tutoriel sauté (save déjà expérimentée)")
	eq(migrated["owned_accessories"], {}, "accessoires neufs vides")
	eq(migrated["odd_jobs"], {"day": "", "job_id": "", "completed": false}, "petit boulot neuf vide")
	eq(migrated["owned_decorations"], [], "décorations neuves vides")
	eq(migrated["equipped_decorations"], {}, "aucune décoration équipée")
	eq(migrated["tutorial"], {"stage": 4, "seed_category_id": ""}, "save déjà expérimentée -> tutoriel sauté (jamais punitif)")

	# Rien de V1 n'est perdu (principe "jamais punitif").
	eq(migrated["herbarium"], [{"variety_id": "flower_001"}], "herbier V1 intact")
	eq(migrated["badges"], {"bouquet": 2}, "badges V1 intacts (référence historique, plus la monnaie active)")
	eq(migrated["badge_currency"], 2, "monnaie de badge V1 intacte")
	eq(migrated["categories"]["sport"]["stage"], 2, "progression de catégorie V1 intacte")

	# Badge Bouquet obtenu au moins une fois (V1) -> succès équivalent débloqué,
	# sans perte de progression (design v3 §10).
	is_true(migrated["achievements"].has("bouquet"), "badge Bouquet V1 reversé en succès débloqué")
	is_true(not migrated["achievements"].has("panier"), "badge Panier jamais obtenu -> pas de succès inventé")

func test_stats_seeded_by_migration() -> void:
	var raw := {
		"schema_version": 1,
		"categories": {},
		"herbarium": [],
		"weekly_history": {},
		"badges": {},
		"badge_currency": 0,
		"rewards_redeemed": [],
		"settings": {"reminder_hour": 19, "reminder_minute": 0},
	}
	var migrated := SaveManager._migrate(raw)
	eq(migrated["stats"]["total_harvests"], 0, "récoltes neuves à 0")
	eq(migrated["stats"]["max_bouquet_diversity_sold"], 0, "diversité vendue neuve à 0")
	is_true(not migrated["stats"]["first_launch_date"].is_empty(), "date de première utilisation renseignée (date de migration, pas antidatée)")

func test_v2_save_migrates_to_v3_without_resetting_v2_fields() -> void:
	var raw := {
		"schema_version": 2,
		"categories": {},
		"herbarium": [],
		"weekly_history": {},
		"badges": {},
		"badge_currency": 0,
		"rewards_redeemed": [],
		"settings": {"reminder_hour": 19, "reminder_minute": 0},
		"gold_currency": 77,
		"inventory": {"flower_001": 3},
		"seed_shop": {},
		"market": {"week_id": "2026-W02", "prices": {"flower_001": 12.0}},
		"quests": {"active": [], "completed": []},
		"achievements": {},
	}
	var migrated := SaveManager._migrate(raw)

	eq(migrated["schema_version"], 9, "version relevée jusqu'à la dernière (9)")
	eq(migrated["owned_accessories"], {}, "accessoires neufs vides")
	eq(migrated["odd_jobs"], {"day": "", "job_id": "", "completed": false}, "petit boulot neuf vide")
	eq(migrated["owned_decorations"], [], "décorations neuves vides")
	eq(migrated["equipped_decorations"], {}, "aucune décoration équipée")
	eq(migrated["tutorial"], {"stage": 4, "seed_category_id": ""}, "save déjà expérimentée -> tutoriel sauté (jamais punitif)")
	eq(migrated["stats"]["total_gold_earned"], 77, "plancher du cumulé = solde V2 déjà en poche")
	eq(migrated["gold_currency"], 77, "or V2 intact")
	eq(migrated["inventory"], {"flower_001": 3}, "inventaire V2 intact")
	eq(migrated["market"], {"week_id": "2026-W02", "prices": {"flower_001": 12.0}}, "marché V2 intact")

func test_migration_is_idempotent_on_already_migrated_save() -> void:
	var raw := SaveManager._default_data()
	raw["gold_currency"] = 42
	var migrated := SaveManager._migrate(raw)
	eq(migrated["schema_version"], 9, "reste à 9")
	eq(migrated["gold_currency"], 42, "ne réinitialise pas une save déjà à jour")

func test_missing_top_level_key_falls_back_to_default() -> void:
	var raw := SaveManager._default_data()
	raw.erase("herbarium")
	var migrated := SaveManager._migrate(raw)
	eq(migrated["herbarium"], [], "clé top-level manquante -> filet de sécurité, pas de crash")

## V7 -> V8 (design v4 §1-2) : les accessoires déjà possédés sur une save
## existante (ancien format Array[String], "possédé pour toujours") reçoivent
## un lot neuf de 5 utilisations plutôt que d'être perdus — principe "jamais
## punitif" appliqué à ce changement de forme.
func test_v7_owned_accessories_migrate_to_fresh_lot_of_five() -> void:
	var raw := SaveManager._default_data()
	raw.erase("owned_accessories")
	raw["schema_version"] = 7
	raw["owned_accessories"] = ["ruban_rouge", "cagette_bois"]
	var migrated := SaveManager._migrate(raw)

	eq(migrated["schema_version"], 9, "version relevée jusqu'à la dernière (9)")
	eq(migrated["owned_accessories"], {"ruban_rouge": 5, "cagette_bois": 5}, "chaque accessoire déjà possédé reçoit un lot neuf de 5 utilisations")

func test_add_gold_credits_balance_and_lifetime_total() -> void:
	SaveManager.reset()
	SaveManager.add_gold(30)
	SaveManager.add_gold(20)
	eq(SaveManager.data["gold_currency"], 50, "solde courant cumulé")
	eq(SaveManager.data["stats"]["total_gold_earned"], 50, "cumulé vie entière (succès GOLD_MILESTONE)")

## Fixture représentative d'une vraie save V1 jouée depuis plusieurs semaines :
## 3 catégories en progression (dont un arbre en cours), Herbier avec un
## mélange de variétés complètes/incomplètes/dorées sur les 3 catégories,
## historique hebdo rempli, les 3 badges avec des compteurs différents, et un
## historique de récompenses réelles échangées (ancien système, désormais
## inerte mais jamais supprimé) — Phase 11 (non-régression globale).
func _realistic_v1_fixture() -> Dictionary:
	return {
		"schema_version": 1,
		"categories": {
			"sport": {
				"cycle_id": "2026-W05", "variety_id": "flower_003", "stage": 2,
				"periods_watered": ["2026-01-26", "2026-01-27"], "fertilizer": 0,
				"complete_cycles_count": 3, "last_heatmap_week_id": "2026-W05",
			},
			"activity": {
				"cycle_id": "2026-W05", "variety_id": "vegetable_002", "stage": 2,
				"periods_watered": ["2026-01-26", "2026-01-28"], "fertilizer": 1,
				"complete_cycles_count": 1, "last_heatmap_week_id": "2026-W05",
			},
			"lesson": {
				"cycle_id": "2026-01", "variety_id": "tree_001", "stage": 4,
				"periods_watered": ["2026-W02", "2026-W03", "2026-W04", "2026-W05"],
				"fertilizer": 0, "complete_cycles_count": 0, "last_heatmap_week_id": "2026-W05",
			},
		},
		"herbarium": [
			{"variety_id": "flower_001", "category_id": "sport", "week_obtained": "2026-W02", "status": "complete", "stage": 3, "gilded": true},
			{"variety_id": "flower_002", "category_id": "sport", "week_obtained": "2026-W03", "status": "complete", "stage": 3, "gilded": false},
			{"variety_id": "flower_003", "category_id": "sport", "week_obtained": "2026-W05", "status": "incomplete", "stage": 2, "gilded": false},
			{"variety_id": "vegetable_001", "category_id": "activity", "week_obtained": "2026-W04", "status": "complete", "stage": 2, "gilded": true},
			{"variety_id": "tree_001", "category_id": "lesson", "week_obtained": "2026-01", "status": "complete", "stage": 4, "gilded": true},
		],
		"weekly_history": {
			"sport": [
				{"week_id": "2026-W02", "completions": 3, "target": 3, "completion_rate": 1.0},
				{"week_id": "2026-W03", "completions": 3, "target": 3, "completion_rate": 1.0},
				{"week_id": "2026-W04", "completions": 1, "target": 3, "completion_rate": 0.333},
			],
			"activity": [
				{"week_id": "2026-W04", "completions": 2, "target": 2, "completion_rate": 1.0},
			],
		},
		"badges": {"bouquet": 2, "panier": 1, "verger": 1},
		"badge_currency": 4,
		"rewards_redeemed": [
			{"reward_id": "petit_plaisir", "date": "2026-01-15"},
			{"reward_id": "moyen_plaisir", "date": "2026-01-22"},
		],
		"settings": {"reminder_hour": 20, "reminder_minute": 30},
	}

func test_realistic_v1_save_migrates_fully_without_data_loss() -> void:
	var raw := _realistic_v1_fixture()
	var migrated := SaveManager._migrate(raw)

	eq(migrated["schema_version"], 9, "migrée jusqu'à la dernière version")

	# Rien de V1 n'est perdu, quelle que soit la profondeur de la structure.
	eq(migrated["categories"], raw["categories"], "progression des 3 catégories intacte")
	eq(migrated["herbarium"].size(), 5, "les 5 entrées d'Herbier sont toutes présentes")
	eq(migrated["herbarium"], raw["herbarium"], "Herbier byte-for-byte intact")
	eq(migrated["weekly_history"], raw["weekly_history"], "historique hebdo intact")
	eq(migrated["badges"], {"bouquet": 2, "panier": 1, "verger": 1}, "les 3 compteurs de badges intacts")
	eq(migrated["badge_currency"], 4, "monnaie de badge V1 intacte")
	eq(migrated["rewards_redeemed"], raw["rewards_redeemed"], "historique des récompenses réelles échangées intact (système inerte, pas supprimé)")
	eq(migrated["settings"], {"reminder_hour": 20, "reminder_minute": 30}, "réglages utilisateur intacts")

	# Les 3 badges V1 (au moins 1 obtention chacun) deviennent des succès débloqués.
	is_true(migrated["achievements"].has("bouquet"), "Bouquet -> succès débloqué")
	is_true(migrated["achievements"].has("panier"), "Panier -> succès débloqué")
	is_true(migrated["achievements"].has("verger"), "Verger -> succès débloqué")

	# Toute la nouvelle économie démarre proprement, sans rien halluciner à
	# partir des données V1.
	eq(migrated["gold_currency"], 0, "or neuf à 0")
	eq(migrated["stats"]["total_gold_earned"], 0, "cumulé neuf à 0 (aucun or V1 préexistant)")
	eq(migrated["inventory"], {}, "inventaire neuf vide")
	eq(migrated["owned_accessories"], {}, "accessoires neufs vides")
	eq(migrated["owned_decorations"], [], "décorations neuves vides")
	eq(migrated["quests"], {"active": {}, "completed": [], "tutorial_index": 4}, "quêtes neuves vides, tutoriel sauté (save déjà expérimentée)")
	eq(migrated["odd_jobs"], {"day": "", "job_id": "", "completed": false}, "petit boulot neuf vide")
	eq(migrated["tutorial"], {"stage": 4, "seed_category_id": ""}, "onboarding progressif sauté (save déjà expérimentée)")

	var remigrated := SaveManager._migrate(migrated)
	eq(remigrated, migrated, "remigrer une save déjà à jour est un no-op")

func test_migrated_v1_save_survives_achievement_check_without_crash() -> void:
	var previous_data: Dictionary = SaveManager.data
	SaveManager.data = SaveManager._migrate(_realistic_v1_fixture())
	AchievementService.check_all()  # ne doit pas planter sur une save réaliste
	is_true(SaveManager.data["achievements"].has("bouquet"), "succès migrés toujours présents après check_all()")
	SaveManager.data = previous_data  # ne pas polluer les tests suivants

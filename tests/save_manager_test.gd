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

	eq(migrated["schema_version"], 6, "version relevée à la dernière (6)")
	eq(migrated["gold_currency"], 0, "monnaie neuve à 0")
	eq(migrated["inventory"], {}, "inventaire neuf vide")
	eq(migrated["seed_shop"], {}, "graines boutique neuves déverrouillées")
	eq(migrated["market"], {"week_id": "", "prices": {}}, "marché neuf vide")
	eq(migrated["quests"], {"active": [], "completed": []}, "quêtes neuves vides")
	eq(migrated["owned_accessories"], [], "accessoires neufs vides")
	eq(migrated["odd_jobs"], {"day": "", "job_id": "", "completed": false}, "petit boulot neuf vide")
	eq(migrated["owned_decorations"], [], "décorations neuves vides")
	eq(migrated["equipped_decorations"], {}, "aucune décoration équipée")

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

	eq(migrated["schema_version"], 6, "version relevée jusqu'à la dernière (6)")
	eq(migrated["owned_accessories"], [], "accessoires neufs vides")
	eq(migrated["odd_jobs"], {"day": "", "job_id": "", "completed": false}, "petit boulot neuf vide")
	eq(migrated["owned_decorations"], [], "décorations neuves vides")
	eq(migrated["equipped_decorations"], {}, "aucune décoration équipée")
	eq(migrated["stats"]["total_gold_earned"], 77, "plancher du cumulé = solde V2 déjà en poche")
	eq(migrated["gold_currency"], 77, "or V2 intact")
	eq(migrated["inventory"], {"flower_001": 3}, "inventaire V2 intact")
	eq(migrated["market"], {"week_id": "2026-W02", "prices": {"flower_001": 12.0}}, "marché V2 intact")

func test_migration_is_idempotent_on_already_migrated_save() -> void:
	var raw := SaveManager._default_data()
	raw["gold_currency"] = 42
	var migrated := SaveManager._migrate(raw)
	eq(migrated["schema_version"], 6, "reste à 6")
	eq(migrated["gold_currency"], 42, "ne réinitialise pas une save déjà à jour")

func test_missing_top_level_key_falls_back_to_default() -> void:
	var raw := SaveManager._default_data()
	raw.erase("herbarium")
	var migrated := SaveManager._migrate(raw)
	eq(migrated["herbarium"], [], "clé top-level manquante -> filet de sécurité, pas de crash")

func test_add_gold_credits_balance_and_lifetime_total() -> void:
	SaveManager.reset()
	SaveManager.add_gold(30)
	SaveManager.add_gold(20)
	eq(SaveManager.data["gold_currency"], 50, "solde courant cumulé")
	eq(SaveManager.data["stats"]["total_gold_earned"], 50, "cumulé vie entière (succès GOLD_MILESTONE)")

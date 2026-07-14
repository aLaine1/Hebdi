extends TestCase

## Tests de la migration de sauvegarde (autoload/save_manager.gd), surtout
## V1 -> V2 (économie du revamp récompenses, voir
## docs/reward_revamp_phase0_inspection.md) : une save existante ne doit
## jamais perdre de données ni planter quand de nouveaux champs apparaissent.

func test_v1_save_migrates_to_v2_with_safe_defaults() -> void:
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

	eq(migrated["schema_version"], 2, "version relevée à 2")
	eq(migrated["gold_currency"], 0, "monnaie neuve à 0")
	eq(migrated["inventory"], {}, "inventaire neuf vide")
	eq(migrated["seed_shop"], {}, "graines boutique neuves déverrouillées")
	eq(migrated["market"], {"week_id": "", "prices": {}}, "marché neuf vide")
	eq(migrated["quests"], {"active": [], "completed": []}, "quêtes neuves vides")
	eq(migrated["achievements"], {}, "succès neufs vides")

	# Rien de V1 n'est perdu (principe "jamais punitif").
	eq(migrated["herbarium"], [{"variety_id": "flower_001"}], "herbier V1 intact")
	eq(migrated["badges"], {"bouquet": 2}, "badges V1 intacts (migrés en succès à la Phase 9, pas ici)")
	eq(migrated["badge_currency"], 2, "monnaie de badge V1 intacte")
	eq(migrated["categories"]["sport"]["stage"], 2, "progression de catégorie V1 intacte")

func test_migration_is_idempotent_on_already_migrated_save() -> void:
	var raw := SaveManager._default_data()
	raw["gold_currency"] = 42
	var migrated := SaveManager._migrate(raw)
	eq(migrated["schema_version"], 2, "reste à 2")
	eq(migrated["gold_currency"], 42, "ne réinitialise pas une save déjà en V2")

func test_missing_top_level_key_falls_back_to_default() -> void:
	var raw := SaveManager._default_data()
	raw.erase("herbarium")
	var migrated := SaveManager._migrate(raw)
	eq(migrated["herbarium"], [], "clé top-level manquante -> filet de sécurité, pas de crash")

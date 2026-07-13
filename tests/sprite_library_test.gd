extends TestCase

## Vérifie le chargement de sprites par convention (scripts/util/sprite_library.gd).
## Cas positifs (un vrai sprite présent) : validés visuellement sur l'émulateur.

func test_missing_variety_returns_null() -> void:
	eq(SpriteLibrary.get_stage_texture("variete_inexistante_xyz", 1), null, "variété sans sprite -> null (repli procédural)")

func test_empty_id_returns_null() -> void:
	eq(SpriteLibrary.get_stage_texture("", 2), null, "id vide -> null")

func test_invalid_stage_returns_null() -> void:
	eq(SpriteLibrary.get_stage_texture("flower_001", 0), null, "stade < 1 -> null")

func test_display_name_reads_name_txt() -> void:
	eq(SpriteLibrary.get_display_name("flower_001"), "Alstromeria", "nom lu depuis name.txt")

func test_display_name_missing_returns_empty() -> void:
	eq(SpriteLibrary.get_display_name("variete_inexistante_xyz"), "", "pas de name.txt -> \"\"")

func test_variety_def_falls_back_to_id_without_name_txt() -> void:
	var v := PlantVarietyDef.new()
	v.id = "variete_inexistante_xyz"
	eq(v.get_display_name(), "variete_inexistante_xyz", "repli sur l'id technique si pas encore nommée")

func test_discover_variety_ids_finds_every_dropped_folder() -> void:
	var ids := SpriteLibrary.discover_variety_ids("flower")
	# Couvre le cas qui a motivé cette fonction : 8 dossiers flower_XXX déposés,
	# pas seulement les 3 premiers qu'un manifeste .tres à jour à la main aurait figés.
	is_true(ids.size() >= 8, "au moins les 8 dossiers flower_XXX présents sur le disque")
	is_true(ids.has("flower_001") and ids.has("flower_008"), "bornes du lot pilote découvertes")

func test_discover_variety_ids_unknown_prefix_returns_empty() -> void:
	eq(SpriteLibrary.discover_variety_ids("variete_inexistante_prefix").size(), 0, "préfixe sans dossier -> liste vide")

func test_content_db_variety_database_includes_all_flowers() -> void:
	var flowers := ContentDB.variety_database.get_by_category("sport")
	is_true(flowers.size() >= 8, "ContentDB expose les 8 fleurs découvertes, pas seulement un sous-ensemble figé")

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
	eq(SpriteLibrary.get_display_name("flower_001"), "Coquelicot", "nom lu depuis name.txt")

func test_display_name_missing_returns_empty() -> void:
	eq(SpriteLibrary.get_display_name("variete_inexistante_xyz"), "", "pas de name.txt -> \"\"")

func test_variety_def_falls_back_to_id_without_name_txt() -> void:
	var v := PlantVarietyDef.new()
	v.id = "variete_inexistante_xyz"
	eq(v.get_display_name(), "variete_inexistante_xyz", "repli sur l'id technique si pas encore nommée")

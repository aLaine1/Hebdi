extends TestCase

## Vérifie le chargement de sprites par convention (scripts/util/sprite_library.gd).
## Cas positifs (un vrai sprite présent) : validés visuellement sur l'émulateur.

func test_missing_variety_returns_null() -> void:
	eq(SpriteLibrary.get_stage_texture("variete_inexistante_xyz", 1), null, "variété sans sprite -> null (repli procédural)")

func test_empty_id_returns_null() -> void:
	eq(SpriteLibrary.get_stage_texture("", 2), null, "id vide -> null")

func test_invalid_stage_returns_null() -> void:
	eq(SpriteLibrary.get_stage_texture("flower_001", 0), null, "stade < 1 -> null")

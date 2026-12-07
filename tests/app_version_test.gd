extends TestCase

## Tests de scripts/util/app_version.gd : comparaison de versions utilisée par
## la vérification de mise à jour, et lecture de la version depuis project.godot.

func test_current_reads_project_setting() -> void:
	var v := AppVersion.current()
	is_true(AppVersion.is_valid(v), "application/config/version doit être une version lisible (obtenu '%s')" % v)
	eq(AppVersion.display_label(), "Hebdi v%s" % v, "libellé affiché")

func test_parse() -> void:
	eq(AppVersion.parse("1.0.1"), {"nums": [1, 0, 1], "pre": ""}, "simple")
	eq(AppVersion.parse("v2.3"), {"nums": [2, 3], "pre": ""}, "préfixe v (tag GitHub)")
	eq(AppVersion.parse(" V1.2.0-beta.2+build7 "), {"nums": [1, 2, 0], "pre": "beta.2"}, "pré-version + métadonnées")
	eq(AppVersion.parse(""), {}, "vide")
	eq(AppVersion.parse("abc"), {}, "texte")
	eq(AppVersion.parse("1..2"), {}, "segment vide")
	eq(AppVersion.parse("1.x"), {}, "segment non numérique")

func test_compare_numeric() -> void:
	eq(AppVersion.compare("1.0.1", "1.0.0"), 1, "patch supérieur")
	eq(AppVersion.compare("1.0.0", "1.0.1"), -1, "patch inférieur")
	eq(AppVersion.compare("1.0.1", "1.0.1"), 0, "égales")
	eq(AppVersion.compare("1.10.0", "1.9.9"), 1, "comparaison numérique, pas lexicale")
	eq(AppVersion.compare("2.0", "1.99.99"), 1, "majeure")
	eq(AppVersion.compare("1.2", "1.2.0"), 0, "segment manquant = 0")
	eq(AppVersion.compare("1.2.0.1", "1.2"), 1, "segment supplémentaire")
	eq(AppVersion.compare("v1.1.0", "1.0.9"), 1, "préfixe v ignoré")

func test_compare_prerelease() -> void:
	eq(AppVersion.compare("1.1.0-beta", "1.1.0"), -1, "pré-version < finale")
	eq(AppVersion.compare("1.1.0", "1.1.0-rc.1"), 1, "finale > pré-version")
	eq(AppVersion.compare("1.1.0-beta.2", "1.1.0-beta.10"), -1, "ordre naturel des pré-versions")
	eq(AppVersion.compare("1.1.0-beta", "1.0.9"), 1, "pré-version d'une version supérieure")
	eq(AppVersion.compare("1.0.0+abc", "1.0.0"), 0, "métadonnées de build ignorées")

func test_is_newer() -> void:
	is_true(AppVersion.is_newer("1.0.2", "1.0.1"), "plus récente")
	is_true(not AppVersion.is_newer("1.0.1", "1.0.1"), "même version -> pas de mise à jour")
	is_true(not AppVersion.is_newer("1.0.0", "1.0.1"), "plus ancienne -> pas de mise à jour")
	is_true(not AppVersion.is_newer("", "1.0.1"), "réponse vide -> silencieux")
	is_true(not AppVersion.is_newer("<html>", "1.0.1"), "réponse malformée -> silencieux")
	is_true(not AppVersion.is_newer("9.9.9", ""), "version installée inconnue -> silencieux")

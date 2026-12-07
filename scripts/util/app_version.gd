class_name AppVersion
extends RefCounted

## Version de l'app et comparaison de versions (vérification de mise à jour).
##
## SOURCE UNIQUE : `application/config/version` dans project.godot. Le preset
## Android (export_presets.cfg) laisse `version/name` vide exprès — Godot
## retombe alors sur ce même réglage pour le versionName de l'APK. Seul
## `version/code` (entier croissant exigé par Android) reste dans le preset :
## il ne s'affiche nulle part, il ne fait que gater l'installation.

const SETTING := "application/config/version"

## Version installée, ex. "1.0.1" ("" si le réglage manque).
static func current() -> String:
	return str(ProjectSettings.get_setting(SETTING, ""))

## Libellé discret affiché dans les Réglages.
static func display_label() -> String:
	var v := current()
	return "Hebdi v%s" % v if v != "" else "Hebdi"

## Découpe "v1.2.3-beta.1" en {"nums": [1, 2, 3], "pre": "beta.1"}.
## Accepte un préfixe v/V (tags GitHub) et ignore les métadonnées "+build".
## Renvoie {} si la chaîne n'est pas une version lisible.
static func parse(version: String) -> Dictionary:
	var s := version.strip_edges()
	if s.begins_with("v") or s.begins_with("V"):
		s = s.substr(1)
	var plus := s.find("+")
	if plus != -1:
		s = s.substr(0, plus)
	var pre := ""
	var dash := s.find("-")
	if dash != -1:
		pre = s.substr(dash + 1)
		s = s.substr(0, dash)
	if s.is_empty():
		return {}
	var nums: Array[int] = []
	for part in s.split("."):
		if part.is_empty() or not part.is_valid_int() or int(part) < 0:
			return {}
		nums.append(int(part))
	return {"nums": nums, "pre": pre}

static func is_valid(version: String) -> bool:
	return not parse(version).is_empty()

## -1 si a < b, 0 si égales, 1 si a > b. Segments manquants = 0 ("1.2" == "1.2.0").
## Une pré-version passe avant la version finale ("1.1.0-beta" < "1.1.0").
## Une version illisible est considérée comme la plus petite possible.
static func compare(a: String, b: String) -> int:
	var pa := parse(a)
	var pb := parse(b)
	if pa.is_empty() or pb.is_empty():
		if pa.is_empty() and pb.is_empty():
			return 0
		return -1 if pa.is_empty() else 1
	var na: Array = pa["nums"]
	var nb: Array = pb["nums"]
	for i in maxi(na.size(), nb.size()):
		var x: int = na[i] if i < na.size() else 0
		var y: int = nb[i] if i < nb.size() else 0
		if x != y:
			return -1 if x < y else 1
	var pre_a: String = pa["pre"]
	var pre_b: String = pb["pre"]
	if pre_a == pre_b:
		return 0
	if pre_a.is_empty():
		return 1
	if pre_b.is_empty():
		return -1
	return -1 if pre_a.naturalnocasecmp_to(pre_b) < 0 else 1

## Vrai seulement si `candidate` est lisible ET strictement plus récente que
## `installed` — une réponse serveur malformée ne déclenche jamais de bannière.
static func is_newer(candidate: String, installed: String) -> bool:
	if not is_valid(candidate) or not is_valid(installed):
		return false
	return compare(candidate, installed) > 0

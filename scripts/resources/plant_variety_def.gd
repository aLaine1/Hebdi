class_name PlantVarietyDef
extends Resource

## Commune par défaut (repli si rarity.txt absent/invalide, voir
## SpriteLibrary.get_rarity) : une variété déposée sans rarity.txt doit rester
## piochable dans le pool commun plutôt que de disparaître du tirage.
enum Rarity { COMMON, UNCOMMON, RARE, LEGENDARY }

const _RARITY_BY_NAME := {
	"commune": Rarity.COMMON,
	"peu_commune": Rarity.UNCOMMON,
	"rare": Rarity.RARE,
	"legendaire": Rarity.LEGENDARY,
}

@export var id: String = ""
@export var category_id: String = ""
## Les sprites, le nom affiché ET la rareté sont chargés par convention depuis
## assets/sprites/<id>/ (stage_<n>.png + name.txt + rarity.txt, voir
## SpriteLibrary) — rien à taper à la main ici, un nouveau dossier de sprites
## suffit à ajouter une variété nommée.
@export var season: String = ""        # "" = collection de base ; sinon "spring"/"summer"/... (V2)
@export var rarity: Rarity = Rarity.COMMON

## Nom lisible de la variété (voir SpriteLibrary.get_display_name). Replie sur
## l'id technique si aucun name.txt n'a encore été déposé, pour ne jamais
## afficher une étiquette vide.
func get_display_name() -> String:
	var name := SpriteLibrary.get_display_name(id)
	return name if not name.is_empty() else id

## Traduit le contenu brut de rarity.txt ("commune", "peu_commune", "rare",
## "legendaire") en enum. Toute valeur absente ou non reconnue retombe sur COMMON
## (fichier pas encore déposé, coquille, variété pilote sans rareté définie).
static func rarity_from_string(raw: String) -> Rarity:
	return _RARITY_BY_NAME.get(raw.strip_edges(), Rarity.COMMON)

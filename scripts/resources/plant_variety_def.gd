class_name PlantVarietyDef
extends Resource

@export var id: String = ""
@export var category_id: String = ""
## Les sprites ET le nom affiché sont chargés par convention depuis
## assets/sprites/<id>/ (stage_<n>.png + name.txt, voir SpriteLibrary) — rien à
## taper à la main ici, un nouveau dossier de sprites suffit à ajouter une
## variété nommée.
@export var season: String = ""        # "" = collection de base ; sinon "spring"/"summer"/... (V2)

## Nom lisible de la variété (voir SpriteLibrary.get_display_name). Replie sur
## l'id technique si aucun name.txt n'a encore été déposé, pour ne jamais
## afficher une étiquette vide.
func get_display_name() -> String:
	var name := SpriteLibrary.get_display_name(id)
	return name if not name.is_empty() else id

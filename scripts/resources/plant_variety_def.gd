class_name PlantVarietyDef
extends Resource

@export var id: String = ""
@export var category_id: String = ""
@export var display_name: String = ""
## Les sprites sont chargés par convention (assets/sprites/<id>/stage_<n>.png,
## voir SpriteLibrary), pas stockés ici — pas d'édition par variété à prévoir.
@export var season: String = ""        # "" = collection de base ; sinon "spring"/"summer"/... (V2)

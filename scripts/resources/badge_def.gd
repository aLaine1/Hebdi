class_name BadgeDef
extends Resource

## Un badge par catégorie (doc 7.1) : obtenu au bout de `threshold` semaines
## complétées à 100%, PAS forcément consécutives.
@export var id: String = ""
@export var category_id: String = ""
@export var display_name: String = ""
@export var threshold: int = 4

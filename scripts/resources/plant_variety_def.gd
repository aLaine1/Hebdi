class_name PlantVarietyDef
extends Resource

@export var id: String = ""
@export var category_id: String = ""
@export var display_name: String = ""
@export var sprite_sprout: Texture2D   # stade 1 : pousse
@export var sprite_bud: Texture2D      # stade 2 : bourgeon
@export var sprite_full: Texture2D     # stade 3 : fleur / fruit complet
@export var season: String = ""        # "" = collection de base ; sinon "spring"/"summer"/... (V2)

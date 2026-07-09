class_name VarietyDatabase
extends Resource

## Manifeste unique de toutes les variétés, pour éviter de scanner res:// à
## chaque tirage hebdomadaire (jusqu'à 50 variétés x 3 catégories).
@export var varieties: Array[PlantVarietyDef] = []

func get_by_category(category_id: String) -> Array[PlantVarietyDef]:
	return varieties.filter(func(v: PlantVarietyDef) -> bool: return v.category_id == category_id)

func get_by_id(variety_id: String) -> PlantVarietyDef:
	for v in varieties:
		if v.id == variety_id:
			return v
	return null

extends PanelContainer

const SILVER_FRAME := preload("res://scenes/herbarium/complete_frame.tres")
const GOLD_FRAME := preload("res://scenes/herbarium/complete_frame_gold.tres")

@onready var icon: Control = $VBox/Icon  # script plant_placeholder.gd (set_plant appelé dynamiquement)
@onready var name_label: Label = $VBox/NameLabel

func set_entry(variety: PlantVarietyDef, entry: Dictionary) -> void:
	if variety == null:
		return
	var category_def: CategoryDef = ContentDB.get_category(entry.get("category_id", ""))
	var plant_kind: CategoryDef.PlantKind = category_def.plant_kind if category_def else CategoryDef.PlantKind.FLOWER
	var max_stage: int = category_def.max_stage if category_def else 3
	icon.set_plant(variety.id, plant_kind, entry.get("stage", max_stage), max_stage)
	icon.modulate = Color.WHITE
	name_label.text = variety.display_name
	name_label.modulate = Color.WHITE
	modulate = Color.WHITE

	# Show, don't tell : le cadre dit "complet" (argent) ou "stade secret 4 /
	# engrais" (or) sans étiquette de texte.
	var is_complete: bool = entry.get("status", "") == "complete"
	var is_gilded: bool = entry.get("gilded", false)
	if is_complete and is_gilded:
		add_theme_stylebox_override("panel", GOLD_FRAME)
	elif is_complete:
		add_theme_stylebox_override("panel", SILVER_FRAME)
	else:
		remove_theme_stylebox_override("panel")

## Variété pas encore obtenue : silhouette générique, nom masqué — façon
## Pokédex, ça donne une raison de revenir la débloquer.
func set_locked(variety: PlantVarietyDef) -> void:
	var category_def: CategoryDef = ContentDB.get_category(variety.category_id)
	var plant_kind: CategoryDef.PlantKind = category_def.plant_kind if category_def else CategoryDef.PlantKind.FLOWER
	var max_stage: int = category_def.max_stage if category_def else 3
	# variety_id vide -> pas de sprite révélé : silhouette procédurale générique
	# (façon Pokédex, on ne dévoile pas la vraie plante tant qu'elle est verrouillée).
	icon.set_plant("", plant_kind, 1, max_stage)
	# Silhouette grisée (visible sur la carte claire) plutôt qu'un fondu quasi
	# invisible : la case reste une carte normale, seuls la plante et le nom
	# sont estompés en gris.
	icon.modulate = Color(0.62, 0.60, 0.56, 0.9)
	name_label.text = "???"
	name_label.modulate = Color(0.62, 0.60, 0.56)
	modulate = Color.WHITE
	remove_theme_stylebox_override("panel")

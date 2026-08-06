extends PanelContainer

## Toute la cellule (PanelContainer racine + VBox + NameLabel dans
## HerbariumCell.tscn) est mouse_filter=IGNORE : ni bouton ni gui_input ici,
## mais un Container/PanelContainer non marqué IGNORE absorbe quand même le
## toucher par défaut (STOP), ce qui empêchait le ScrollContainer parent de
## recevoir le drag — le scroll tactile devenait quasi impossible sur mobile
## puisque les cellules recouvrent la quasi-totalité de la grille (contraste
## avec tracker.gd, qui scrolle bien : ses cellules sont de simples Label,
## IGNORE par défaut).

const SILVER_FRAME := preload("res://scenes/herbarium/complete_frame.tres")
const GOLD_FRAME := preload("res://scenes/herbarium/complete_frame_gold.tres")
## Teinte "masquée" partagée par le nom tant caché (set_entry, avant
## complétion) et la silhouette verrouillée (set_locked).
const MASKED_COLOR := Color(0.62, 0.60, 0.56)

@onready var icon: Control = $VBox/Icon  # script plant_placeholder.gd (set_plant appelé dynamiquement)
@onready var name_label: Label = $VBox/NameLabel

## Le SPRITE se met à jour dès qu'un nouveau stade est atteint (pas besoin
## d'attendre la complétion) : il reflète la progression en direct. Le NOM,
## lui, reste masqué "???" tant que le stade final n'est pas atteint — deux
## signaux distincts, seul le nom est le vrai "spoiler" façon Pokédex.
func set_entry(variety: PlantVarietyDef, entry: Dictionary) -> void:
	if variety == null:
		return
	var category_def: CategoryDef = ContentDB.get_category(entry.get("category_id", ""))
	var plant_kind: CategoryDef.PlantKind = category_def.plant_kind if category_def else CategoryDef.PlantKind.FLOWER
	var max_stage: int = category_def.max_stage if category_def else 3
	var is_complete: bool = entry.get("status", "") == "complete"

	icon.set_plant(variety.id, plant_kind, entry.get("stage", max_stage), max_stage)
	icon.modulate = Color.WHITE
	name_label.text = variety.get_display_name() if is_complete else "???"
	name_label.modulate = Color.WHITE if is_complete else MASKED_COLOR
	modulate = Color.WHITE

	# Show, don't tell : le cadre dit "complet" (argent) ou "stade secret 4 /
	# engrais" (or) sans étiquette de texte.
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
	# variety_id vide + stage 0 -> ni sprite ni repli procédural dessiné (voir
	# plant_placeholder._draw, qui saute la plante entière si stage <= 0) : la
	# case verrouillée ne montre que le plateau vide, pas une silhouette
	# générique qui ne correspond à rien de réel.
	icon.set_plant("", plant_kind, 0, max_stage)
	# Plateau grisé (visible sur la carte claire) plutôt qu'un fondu quasi
	# invisible : la case reste une carte normale, seul son contenu (plateau +
	# nom) est estompé en gris.
	icon.modulate = Color(MASKED_COLOR, 0.9)
	name_label.text = "???"
	name_label.modulate = MASKED_COLOR
	modulate = Color.WHITE
	remove_theme_stylebox_override("panel")

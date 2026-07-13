extends Control

## Onglet Suivi : tableau permanent façon "raid tracker" (doc section 5/9) —
## une ligne par semaine ISO de l'année en cours, générées à l'avance et
## grisées tant qu'aucune donnée n'existe, une colonne par catégorie. Se
## remplit progressivement au fil des semaines qui se terminent, pas besoin
## de changer d'onglet par catégorie.

const HeatmapColors := preload("res://scripts/util/heatmap_colors.gd")
const ROW_HEIGHT := 40
const WEEK_COLUMN_WIDTH := 130
const DATA_COLUMN_WIDTH := 70

@onready var scroll: ScrollContainer = $Scroll
@onready var grid: GridContainer = $Scroll/Grid

var _category_ids: Array = []

func _ready() -> void:
	_category_ids = ContentDB.categories.keys()
	_build_header()
	_build_rows()
	await get_tree().process_frame
	_scroll_to_current_week()

func _build_header() -> void:
	_add_label("Semaine", WEEK_COLUMN_WIDTH, 16)
	for category_id in _category_ids:
		_add_label(ContentDB.get_category(category_id).display_name, DATA_COLUMN_WIDTH, 16)

func _build_rows() -> void:
	var iso_year := IsoWeek.current_iso_year()
	var total_weeks := IsoWeek.weeks_in_year(iso_year)
	for week in range(1, total_weeks + 1):
		var week_id := "%04d-W%02d" % [iso_year, week]
		var week_label := _add_label(IsoWeek.display_label(week_id), WEEK_COLUMN_WIDTH, 15)
		week_label.name = "week_%s" % week_id
		for category_id in _category_ids:
			_add_data_cell(category_id, week_id)

func _add_label(text: String, width: int, font_size: int) -> Label:
	var label := Label.new()
	label.text = text
	label.custom_minimum_size = Vector2(width, ROW_HEIGHT)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.clip_text = true
	label.add_theme_font_size_override("font_size", font_size)
	grid.add_child(label)
	return label

func _add_data_cell(category_id: String, week_id: String) -> void:
	var entry: Dictionary = _find_history_entry(category_id, week_id)
	var label := _add_label("", DATA_COLUMN_WIDTH, 15)

	# Coins arrondis partout (cartes/boutons/onglets le sont déjà ailleurs dans
	# l'appli) : des carrés à angles droits détonnaient dans la charte "doux &
	# cosy". Une case vide devient une carte "en attente" (fond clair + liseré,
	# comme input_box/card dans le thème) plutôt qu'un bloc taupe uni plein,
	# pour se lire comme une case pas encore remplie et non comme une donnée.
	var style := StyleBoxFlat.new()
	style.corner_radius_top_left = 8
	style.corner_radius_top_right = 8
	style.corner_radius_bottom_right = 8
	style.corner_radius_bottom_left = 8
	if entry.is_empty():
		style.bg_color = Palette.SURFACE
		style.border_width_left = 1
		style.border_width_top = 1
		style.border_width_right = 1
		style.border_width_bottom = 1
		style.border_color = Palette.BORDER
	else:
		style.bg_color = HeatmapColors.for_rate(entry["completion_rate"])
		label.text = "%d/%d" % [entry.get("completions", 0), entry.get("target", 1)]
	label.add_theme_stylebox_override("normal", style)

func _find_history_entry(category_id: String, week_id: String) -> Dictionary:
	var history: Array = SaveManager.data["weekly_history"].get(category_id, [])
	for entry in history:
		if entry["week_id"] == week_id:
			return entry
	return {}

func _scroll_to_current_week() -> void:
	var target: Label = grid.get_node_or_null("week_%s" % IsoWeek.current_week_id())
	if target == null:
		return
	scroll.scroll_vertical = int(max(0.0, target.position.y - scroll.size.y / 2.0))

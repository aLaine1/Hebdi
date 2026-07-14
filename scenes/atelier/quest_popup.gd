extends Control

## Popup des quêtes actives (une par catégorie) + petit boulot du jour, ouvert
## depuis le bouton flottant de l'Atelier (voir atelier.gd). Contenu repris de
## l'ancien onglet Quêtes de la Boutique — la complétion d'une quête client se
## fait depuis l'Atelier (bouton "Remettre au client"), ce popup est surtout
## informatif pour les quêtes, mais reste actionnable pour le petit boulot
## (action directe, pas de composition nécessaire).

@onready var quests_list: VBoxContainer = $Card/VBox/Scroll/Content/QuestsList
@onready var odd_job_label: Label = $Card/VBox/Scroll/Content/OddJobLabel
@onready var odd_job_button: Button = $Card/VBox/Scroll/Content/OddJobButton

func open() -> void:
	visible = true
	_refresh()

func close() -> void:
	visible = false

func _on_dim_gui_input(event: InputEvent) -> void:
	var tapped: bool = (event is InputEventScreenTouch and event.pressed) or (event is InputEventMouseButton and event.pressed)
	if tapped:
		close()

func _on_close_button_pressed() -> void:
	close()

func _refresh() -> void:
	_build_quests_list()
	_refresh_odd_job()

func _build_quests_list() -> void:
	for child in quests_list.get_children():
		child.queue_free()
	for category_id in ContentDB.categories.keys():
		var category_def: CategoryDef = ContentDB.get_category(category_id)
		var quest := QuestService.ensure_active_quest(category_id)

		var title := Label.new()
		title.text = category_def.display_name
		title.add_theme_font_size_override("font_size", 18)
		quests_list.add_child(title)

		var criteria := Label.new()
		criteria.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		criteria.text = _describe_quest(quest)
		quests_list.add_child(criteria)

func _describe_quest(quest: Dictionary) -> String:
	var parts: PackedStringArray = []
	parts.append("%d variété(s) distincte(s) minimum" % int(quest["min_distinct_varieties"]))
	var required_tag: String = quest["required_accessory_tag"]
	if not required_tag.is_empty():
		parts.append("accessoire requis : %s" % required_tag)
	parts.append("récompense : %d Pièces d'or" % int(quest["reward_gold"]))
	return "Demande : %s." % ", ".join(parts)

func _refresh_odd_job() -> void:
	var job := OddJobService.get_todays_job()
	if job["id"].is_empty():
		odd_job_label.text = "Aucun petit boulot disponible aujourd'hui."
		odd_job_button.visible = false
		return
	if job["completed"]:
		odd_job_label.text = "%s — fait aujourd'hui !" % job["display_name"]
		odd_job_button.visible = false
	else:
		odd_job_label.text = "%s — %d Pièces d'or" % [job["display_name"], job["reward_gold"]]
		odd_job_button.visible = true

func _on_odd_job_button_pressed() -> void:
	if OddJobService.complete_today():
		_refresh_odd_job()

extends Control

## Popup de LA quête active (une seule à la fois, voir QuestService) + petit
## boulot du jour, ouvert depuis le bouton flottant de l'Atelier (voir
## atelier.gd). La complétion d'une quête client se fait depuis le popup de
## composition (bouton "Vendre" intelligent) ; celui-ci est surtout informatif
## pour la quête, mais reste actionnable pour le petit boulot (action directe,
## pas de composition nécessaire).

@onready var quests_list: VBoxContainer = $Card/VBox/Scroll/Content/QuestsList
@onready var odd_job_label: RichTextLabel = $Card/VBox/Scroll/Content/OddJobLabel
@onready var odd_job_button: Button = $Card/VBox/Scroll/Content/OddJobButton

func open() -> void:
	visible = true
	_refresh()

func close() -> void:
	visible = false

## Ferme au relâchement : voir le commentaire équivalent dans
## composition_popup.gd (ce popup vit aussi au niveau de Main, par-dessus la
## NavBar).
func _on_dim_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and not event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		close()

func _on_close_button_pressed() -> void:
	close()

func _refresh() -> void:
	_build_quests_list()
	_refresh_odd_job()

func _build_quests_list() -> void:
	for child in quests_list.get_children():
		child.queue_free()
	var quest := QuestService.ensure_active_quest()

	# "Requête spéciale" plutôt que le type de composition (Bouquet/Panier) :
	# ce dernier est déjà dit dans le texte roleplay ci-dessous (_describe_quest),
	# pas besoin de le répéter en titre — le titre annonce la NATURE de la
	# section (une commande client), pas la composition attendue. Même
	# traitement "titre de section" que "Petit boulot du jour" (OddJobTitle
	# dans QuestPopup.tscn) et que les sous-titres de la boutique
	# Accessoires (voir shop_popup.gd::_add_row_label, emphasized=true).
	var title := Label.new()
	title.text = "Requête spéciale"
	title.add_theme_color_override("font_color", Palette.PRIMARY)
	title.add_theme_font_size_override("font_size", 20)
	quests_list.add_child(title)

	var criteria := RichTextLabel.new()
	criteria.bbcode_enabled = true
	criteria.fit_content = true
	criteria.scroll_active = false
	criteria.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	criteria.text = _describe_quest(quest)
	quests_list.add_child(criteria)

## Énoncé "client" plutôt qu'une liste de critères techniques : les quêtes
## scriptées du tutoriel (voir QuestService.TUTORIAL_QUESTS) portent leur
## propre texte ("flavor"), écrit à la main pour bien lire ; au-delà, la
## génération aléatoire n'a pas de texte fixe, donc _describe_random_quest en
## compose un à partir des critères tirés.
func _describe_quest(quest: Dictionary) -> String:
	var story: String = quest.get("flavor", "")
	if story.is_empty():
		story = _describe_random_quest(quest)
	return "%s\n\nRécompense : prix de vente + %d %s de prime." % [story, int(quest["reward_gold"]), Palette.GOLD_ICON_BBCODE]

func _describe_random_quest(quest: Dictionary) -> String:
	var noun := "bouquet" if quest["category_id"] == "sport" else "panier"
	var clauses: Array[String] = []

	var min_distinct: int = int(quest["min_distinct_varieties"])
	if min_distinct > 1:
		clauses.append("composé d'au moins %d variétés différentes" % min_distinct)

	var required_tag: String = quest["required_accessory_tag"]
	if not required_tag.is_empty():
		var accessory := _find_accessory_for_tag(required_tag)
		clauses.append("accompagné d'un %s" % (accessory.display_name.to_lower() if accessory else required_tag))

	if clauses.is_empty():
		return "Un client passe commande : un %s, sans exigence particulière." % noun
	return "Un client passe commande : un %s %s." % [noun, ", ".join(clauses)]

func _find_accessory_for_tag(tag: String) -> AccessoryDef:
	for accessory: AccessoryDef in ContentDB.get_accessories():
		if accessory.tag == tag:
			return accessory
	return null

func _refresh_odd_job() -> void:
	var job := OddJobService.get_todays_job()
	if job["id"].is_empty():
		odd_job_label.text = "Aucun petit boulot disponible aujourd'hui."
		odd_job_button.visible = false
		return
	odd_job_button.visible = true
	# Le bouton reste visible mais se désactive une fois fait ("Complété"),
	# plutôt que de disparaître — même convention que le WaterButton du
	# Jardin ("Terminé", désactivé) : montrer l'état plutôt que le cacher.
	if job["completed"]:
		odd_job_label.text = "%s — fait aujourd'hui !" % job["display_name"]
		odd_job_button.text = "Complété"
		odd_job_button.disabled = true
	else:
		odd_job_label.text = "%s — %d %s" % [job["display_name"], job["reward_gold"], Palette.GOLD_ICON_BBCODE]
		odd_job_button.text = "Compléter"
		odd_job_button.disabled = false

func _on_odd_job_button_pressed() -> void:
	if OddJobService.complete_today():
		_refresh_odd_job()

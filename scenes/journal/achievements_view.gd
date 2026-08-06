extends Control

## Vitrine des succès (design v3 §10) : liste tous les AchievementDef
## authored avec leur état débloqué/verrouillé (AchievementService), plus les
## anciens badges (Bouquet/Panier/Verger) reversés en succès lors d'une
## migration de save (voir SaveManager._migrate_v5_to_v6) — ils ne sont pas
## du contenu réévalué en continu, mais les cacher ferait disparaître une
## progression migrée. Purement informatif : aucune action ici, les succès ne
## se dépensent jamais.

@onready var list: VBoxContainer = $Scroll/List

func _ready() -> void:
	_refresh()

func _refresh() -> void:
	for child in list.get_children():
		child.queue_free()
	for achievement: AchievementDef in ContentDB.get_achievements():
		list.add_child(_build_card(achievement.id, achievement.display_name, _threshold_hint(achievement)))
	for legacy_id in _legacy_achievement_ids():
		var badge: BadgeDef = ContentDB.get_badge(legacy_id)
		var label: String = badge.display_name if badge else legacy_id
		list.add_child(_build_card(legacy_id, label, "Succès historique"))

func _legacy_achievement_ids() -> Array:
	var authored_ids: Dictionary = {}
	for achievement: AchievementDef in ContentDB.get_achievements():
		authored_ids[achievement.id] = true
	var legacy: Array = []
	for id in SaveManager.data["achievements"]:
		if not authored_ids.has(id):
			legacy.append(id)
	return legacy

## Chaque nœud ci-dessous est mouse_filter=IGNORE : la carte est purement
## informative (aucun gui_input, aucun bouton), mais un PanelContainer/
## HBoxContainer/VBoxContainer/RichTextLabel non marqué IGNORE absorbe quand
## même le toucher par défaut (STOP) — ça empêchait le ScrollContainer parent
## de recevoir le drag, rendant le scroll tactile quasi impossible sur mobile
## puisque les cartes recouvrent la quasi-totalité de la liste (même bug que
## herbarium_cell.gd, voir son commentaire pour le détail du mécanisme).
func _build_card(id: String, display_name: String, locked_hint: String) -> PanelContainer:
	var unlocked_date: String = SaveManager.data["achievements"].get(id, "")
	var unlocked: bool = not unlocked_date.is_empty()

	var card := PanelContainer.new()
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Palette.SURFACE
	style.border_color = Palette.GOLD if unlocked else Palette.BORDER
	style.set_border_width_all(2)
	style.set_corner_radius_all(10)
	style.set_content_margin_all(10)
	card.add_theme_stylebox_override("panel", style)

	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(row)

	var badge := Panel.new()
	badge.custom_minimum_size = Vector2(28, 28)
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var badge_style := StyleBoxFlat.new()
	badge_style.bg_color = Palette.GOLD if unlocked else Palette.SURFACE_ALT
	badge_style.set_corner_radius_all(14)
	badge.add_theme_stylebox_override("panel", badge_style)
	row.add_child(badge)

	var texts := VBoxContainer.new()
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	texts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(texts)

	var name_label := RichTextLabel.new()
	name_label.bbcode_enabled = true
	name_label.fit_content = true
	name_label.scroll_active = false
	name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	name_label.text = display_name
	name_label.modulate = Color.WHITE if unlocked else Palette.TEXT_MUTED
	texts.add_child(name_label)

	var detail_label := RichTextLabel.new()
	detail_label.bbcode_enabled = true
	detail_label.fit_content = true
	detail_label.scroll_active = false
	detail_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	detail_label.add_theme_font_size_override("normal_font_size", 13)
	detail_label.modulate = Palette.TEXT_MUTED
	# Le nom (moins évident, façon titre) reste toujours visible, mais ce qu'il
	# faut faire pour l'obtenir est un vrai secret façon Pokédex (voir Herbier)
	# tant que le succès n'est pas débloqué — "???" plutôt que la condition en
	# clair, qui se révèle en même temps que la date une fois obtenu. Le mode
	# développeur (Réglages) lève ce secret sans compter comme une vraie
	# obtention : la condition s'affiche, mais sans date ni cadre doré.
	if unlocked:
		detail_label.text = "%s — débloqué le %s" % [locked_hint, unlocked_date]
	elif HabitService.dev_mode:
		detail_label.text = locked_hint
	else:
		detail_label.text = "???"
	texts.add_child(detail_label)

	return card

func _threshold_hint(achievement: AchievementDef) -> String:
	match achievement.trigger:
		AchievementDef.Trigger.HARVEST_COUNT:
			return "%d récoltes cumulées" % achievement.threshold
		AchievementDef.Trigger.SENIORITY_DAYS:
			return "%d jours d'ancienneté" % achievement.threshold
		AchievementDef.Trigger.GOLD_MILESTONE:
			return "%d %s gagnées au total" % [achievement.threshold, Palette.GOLD_ICON_BBCODE]
		AchievementDef.Trigger.SPECIFIC_SALE:
			return "Vendre un bouquet de %d variétés" % achievement.threshold
		AchievementDef.Trigger.HERBARIUM_COMPLETION:
			return "%d%% de l'Herbier complété" % achievement.threshold
		AchievementDef.Trigger.QUESTS_COMPLETED:
			return "%d quêtes client complétées" % achievement.threshold
	return ""

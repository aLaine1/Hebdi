extends Control

## Récapitulatif hebdomadaire (voir HabitService.pending_harvest_recap) :
## affiché une fois au lancement quand check_week_rollover() vient de
## terminer un cycle avec au moins une plante à son stade final. "Montée
## florale" (style retenu après comparaison de plusieurs propositions
## d'animation) : tout apparaît en douceur, sans rebond — la bannière glisse
## puis chaque plante récoltée monte en fondu l'une après l'autre, quelques
## pétales flottent autour d'elle.

const RISE_DISTANCE := 22.0
const RISE_DURATION := 0.9
const STAGGER_DELAY := 0.26
const ITEM_MIN_SIZE := Vector2(88, 118)

@onready var banner: Label = $Card/VBox/Header/Banner
@onready var grid: HBoxContainer = $Card/VBox/Grid

func open(entries: Array) -> void:
	for child in grid.get_children():
		child.queue_free()

	banner.modulate.a = 0.0
	banner.position.y = -14.0
	visible = true

	var banner_tween := create_tween()
	banner_tween.set_parallel(true)
	banner_tween.tween_property(banner, "modulate:a", 1.0, 0.55).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	banner_tween.tween_property(banner, "position:y", 0.0, 0.55).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

	for i in entries.size():
		var card := _build_card(entries[i])
		grid.add_child(card)
		_reveal_card(card, 0.2 + STAGGER_DELAY * i)

func _build_card(entry: Dictionary) -> VBoxContainer:
	var variety: PlantVarietyDef = ContentDB.get_variety(entry["variety_id"])
	var category_def: CategoryDef = ContentDB.get_category(entry["category_id"])

	var box := VBoxContainer.new()
	box.custom_minimum_size = ITEM_MIN_SIZE
	box.modulate.a = 0.0
	box.position.y = RISE_DISTANCE

	var icon := PlantPlaceholder.new()
	icon.custom_minimum_size = Vector2(84, 84)
	icon.set_plant(entry["variety_id"], category_def.plant_kind, category_def.max_stage, category_def.max_stage)
	box.add_child(icon)

	var label := Label.new()
	label.text = variety.get_display_name() if variety else ""
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", 13)
	box.add_child(label)

	return box

func _reveal_card(card: Control, delay: float) -> void:
	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(card, "modulate:a", 1.0, RISE_DURATION).set_delay(delay).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tween.tween_property(card, "position:y", 0.0, RISE_DURATION).set_delay(delay).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tween.chain().tween_callback(_spawn_petals.bind(card))

## Deux petits pétales décoratifs qui flottent vers le haut en tournant et en
## s'effaçant — purement cosmétique, se détruisent d'eux-mêmes une fois
## l'animation finie.
func _spawn_petals(card: Control) -> void:
	if not is_instance_valid(card):
		return
	for i in 2:
		var petal := ColorRect.new()
		petal.color = Palette.PRIMARY if i == 0 else Palette.GOLD
		petal.size = Vector2(6, 9)
		petal.pivot_offset = petal.size * 0.5
		petal.position = Vector2(card.size.x * 0.5 + randf_range(-16.0, 16.0), card.size.y * 0.5)
		petal.mouse_filter = MOUSE_FILTER_IGNORE
		card.add_child(petal)

		var petal_tween := create_tween()
		petal_tween.set_parallel(true)
		petal_tween.tween_property(petal, "position:y", petal.position.y - 42.0, 1.1).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		petal_tween.tween_property(petal, "rotation", randf_range(2.0, 4.0), 1.1)
		petal_tween.tween_property(petal, "modulate:a", 0.0, 0.9).set_delay(0.2)
		petal_tween.chain().tween_callback(petal.queue_free)

func close() -> void:
	visible = false

## Ferme au relâchement, pas à l'appui — même raison que les autres popups au
## niveau de Main (voir composition_popup.gd) : par-dessus la NavBar, un appui
## laisserait le relâchement du même tap tomber sur un bouton fraîchement
## démasqué.
func _on_dim_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and not event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		close()

func _on_close_button_pressed() -> void:
	close()

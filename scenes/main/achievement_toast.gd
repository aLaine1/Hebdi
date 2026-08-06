extends Control

## Notification d'obtention d'un succès (voir AchievementService.check_all,
## EventBus.achievement_unlocked). "Bannière + halo doré" (style retenu après
## comparaison de plusieurs propositions d'animation) : glisse depuis le haut
## de l'écran — adapté du coin de la maquette comparée avec l'utilisateur, les
## deux coins hauts sont déjà pris par SettingsButton/QuestTabButton dans
## cette appli — avec un halo doré qui s'étend brièvement derrière, puis
## disparaît seule après quelques secondes. Vit au niveau de Main (comme les
## autres popups) : check_all() peut se déclencher depuis n'importe quel
## onglet. Une file simple rejoue les succès un par un si plusieurs se
## débloquent d'un coup (ex. récolte qui franchit deux seuils à la fois),
## jamais superposés.

const SLIDE_DURATION := 0.55
const DISPLAY_DURATION := 2.6
const HALO_SIZE := 96.0
const REST_Y := 0.0
const HIDDEN_Y := -90.0

@onready var card: PanelContainer = $Card
@onready var icon: TextureRect = $Card/HBox/Icon
@onready var name_label: Label = $Card/HBox/Texts/Name
@onready var halo: TextureRect = $Halo

var _queue: Array[String] = []
var _showing: bool = false

func _ready() -> void:
	visible = false
	halo.texture = _build_halo_texture()
	halo.custom_minimum_size = Vector2(HALO_SIZE, HALO_SIZE)
	halo.pivot_offset = Vector2(HALO_SIZE, HALO_SIZE) * 0.5
	halo.modulate.a = 0.0
	EventBus.achievement_unlocked.connect(_on_achievement_unlocked)

func _on_achievement_unlocked(achievement_id: String) -> void:
	_queue.append(achievement_id)
	if not _showing:
		_show_next()

func _show_next() -> void:
	if _queue.is_empty():
		_showing = false
		return
	_showing = true
	var achievement_id: String = _queue.pop_front()
	var achievement: AchievementDef = ContentDB.get_achievement(achievement_id)
	if achievement == null:
		_show_next()
		return
	await _play_toast(achievement)
	_show_next()

func _play_toast(achievement: AchievementDef) -> void:
	name_label.text = achievement.display_name
	visible = true
	card.position.y = HIDDEN_Y
	icon.scale = Vector2.ZERO
	halo.scale = Vector2(0.3, 0.3)
	halo.modulate.a = 0.0

	var slide := create_tween()
	slide.tween_property(card, "position:y", REST_Y, SLIDE_DURATION).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)

	var icon_tween := create_tween()
	icon_tween.tween_interval(0.2)
	icon_tween.tween_property(icon, "scale", Vector2.ONE, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	var halo_tween := create_tween()
	halo_tween.tween_interval(0.05)
	halo_tween.tween_property(halo, "modulate:a", 0.7, 0.15)
	halo_tween.parallel().tween_property(halo, "scale", Vector2(2.6, 2.6), 0.9).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	halo_tween.chain().tween_property(halo, "modulate:a", 0.0, 0.5)

	await get_tree().create_timer(DISPLAY_DURATION).timeout
	if not is_inside_tree():
		return

	var out_tween := create_tween()
	out_tween.tween_property(card, "position:y", HIDDEN_Y, 0.4).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_IN)
	await out_tween.finished
	visible = false

## Petit halo radial doré construit une fois en code (pas de nouvel asset) —
## même esprit que le halo de rareté déjà dessiné en procédural dans
## plant_placeholder.gd, ici via un GradientTexture2D plutôt que des cercles
## dessinés à la main puisqu'il n'a pas besoin de respirer en boucle.
func _build_halo_texture() -> GradientTexture2D:
	var gradient := Gradient.new()
	gradient.colors = PackedColorArray([
		Color(Palette.GOLD.r, Palette.GOLD.g, Palette.GOLD.b, 0.9),
		Color(Palette.GOLD.r, Palette.GOLD.g, Palette.GOLD.b, 0.0),
	])
	gradient.offsets = PackedFloat32Array([0.0, 1.0])
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	texture.width = 128
	texture.height = 128
	return texture

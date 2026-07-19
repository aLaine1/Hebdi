class_name PlantPlaceholder
extends Control

## Affiche la plante d'une variété à un stade donné : un vrai SPRITE s'il existe
## (assets/sprites/<variety_id>/stage_<n>.png, via SpriteLibrary), sinon un repli
## PROCÉDURAL doux et coloré. L'app reste jolie même sans aucun asset, et chaque
## sprite déposé apparaît automatiquement (voir docs/sprite_spec.md).
##
## La plante repose sur un plateau ovale aplati (façon terrain de combat
## Pokémon) plutôt qu'une bande de terre : plus cosy, et un socle neutre qui met
## en valeur aussi bien les sprites transparents que le rendu procédural.
##
## Changement de stade = fondu enchaîné + léger rebond d'échelle (l'ancien
## stade s'efface en rétrécissant un peu pendant que le nouveau apparaît en
## grossissant, avec un petit "pop" au passage) plutôt qu'un remplacement
## instantané. Pas un vrai morph géométrique : les stades ont des silhouettes
## trop différentes (pousse à 2 feuilles vs fleur épanouie) pour qu'un
## déplacement de pixels ait l'air naturel — le fondu+pop se lit comme une
## transformation sans ce risque, et fonctionne aussi bien pour le rendu
## procédural que pour un sprite.

const TRANSITION_DURATION := 0.4

## Couleur du stade final selon le type de plante (alignée sur la palette).
const FINAL_COLORS := {
	CategoryDef.PlantKind.FLOWER: Palette.SPORT,
	CategoryDef.PlantKind.VEGETABLE: Palette.ACTIVITY,
	CategoryDef.PlantKind.TREE: Palette.LESSON,
}
const LEAF_COLOR := Color(0.51, 0.78, 0.46)   # vert tendre des stades intermédiaires
const STEM_COLOR := Color(0.46, 0.68, 0.38)

## Halo de rareté (Jardin uniquement, voir enable_rarity_glow) : couleurs
## reprises telles quelles de scenes/market/shop_popup.gd::SEED_RARITY_SHADOW
## pour rester cohérent avec la boutique de graines. Pas d'entrée COMMON :
## Dictionary.has() sert directement de test "cette rareté a un halo".
const RARITY_GLOW_COLORS := {
	PlantVarietyDef.Rarity.UNCOMMON: Palette.RARITY_SHADOW_UNCOMMON,
	PlantVarietyDef.Rarity.RARE: Palette.RARITY_SHADOW_RARE,
	PlantVarietyDef.Rarity.LEGENDARY: Palette.GOLD,
}
## Anneaux du halo, du plus grand/faible (indice 0) au plus petit/marqué,
## en multiplicateur de _platform_radii() — un halo léger, pas un aplat.
const GLOW_RING_RADIUS_MULTIPLIERS: Array[float] = [1.40, 1.25, 1.12]
const GLOW_RING_BASE_ALPHAS: Array[float] = [0.08, 0.15, 0.25]
## Respiration lente d'opacité ("luisance") : jamais totalement invisible,
## pour que le halo ne "pop" pas en réapparaissant à chaque cycle du pulse.
const GLOW_PULSE_ALPHA_MIN := 0.55
const GLOW_PULSE_ALPHA_MAX := 1.0
const GLOW_PULSE_HALF_PERIOD := 1.8  # secondes ; respiration complète ≈ 3.6 s

var plant_kind: CategoryDef.PlantKind = CategoryDef.PlantKind.FLOWER
var stage: int = 0
var max_stage: int = 3
var _texture: Texture2D = null

## État précédent, gardé pour le fondu sortant pendant une transition.
var _prev_texture: Texture2D = null
var _prev_kind: CategoryDef.PlantKind = CategoryDef.PlantKind.FLOWER
var _prev_stage: int = 0
var _prev_max_stage: int = 3

var _has_state: bool = false      # false avant le tout premier set_plant (pas de transition à jouer)
var _transition_progress: float = 1.0  # 1.0 = pas de transition en cours
var _tween: Tween

## Opt-in, désactivé par défaut : seule parcelle.gd (Jardin) l'active — les
## cases de l'Herbier (herbarium_cell.gd) n'y touchent jamais, donc restent
## inchangées même pour une variété de rareté supérieure déjà obtenue.
@export var enable_rarity_glow: bool = false
var _has_glow: bool = false
var _glow_color: Color = Color.TRANSPARENT
var _glow_pulse_alpha: float = GLOW_PULSE_ALPHA_MAX
var _glow_tween: Tween

func set_plant(variety_id: String, new_kind: CategoryDef.PlantKind, new_stage: int, new_max_stage: int = 3) -> void:
	var new_max: int = max(new_max_stage, 1)
	var new_texture: Texture2D = SpriteLibrary.get_stage_texture(variety_id, new_stage) if new_stage > 0 else null

	# Première assignation (case fraîchement créée, ex. grille de l'Herbier) :
	# affichage direct, jamais de fondu depuis un état par défaut arbitraire.
	var stage_changed: bool = _has_state and (new_stage != stage or new_texture != _texture or new_kind != plant_kind)
	if stage_changed:
		_prev_texture = _texture
		_prev_kind = plant_kind
		_prev_stage = stage
		_prev_max_stage = max_stage
		_start_transition()

	plant_kind = new_kind
	stage = new_stage
	max_stage = new_max
	_texture = new_texture
	_has_state = true
	queue_redraw()

## Halo de rareté (voir enable_rarity_glow) : indépendant de set_plant() pour
## ne pas faire grandir son contrat vers l'Herbier, qui ne l'appelle jamais
## (même schéma que fertilizer_particles.emitting, posé en marge de
## set_plant() par parcelle.gd::_refresh() plutôt que dans set_plant()
## lui-même). Rarity.COMMON (ou toute rareté absente de RARITY_GLOW_COLORS)
## éteint le halo.
func set_rarity_glow(rarity: PlantVarietyDef.Rarity) -> void:
	if not enable_rarity_glow:
		return
	var new_color: Color = RARITY_GLOW_COLORS.get(rarity, Color.TRANSPARENT)
	var new_has_glow: bool = RARITY_GLOW_COLORS.has(rarity)
	if new_has_glow == _has_glow and new_color == _glow_color:
		# _refresh() de la parcelle tourne à CHAQUE arrosage, pas seulement au
		# changement de variété : sans ce garde, la pulsation redémarrerait
		# (saut à l'alpha max) à chaque arrosage au lieu de respirer en continu.
		return
	_has_glow = new_has_glow
	_glow_color = new_color
	if _has_glow:
		_start_glow_pulse()
	else:
		_stop_glow_pulse()
	queue_redraw()

func _start_glow_pulse() -> void:
	if _glow_tween and _glow_tween.is_valid():
		_glow_tween.kill()
	_glow_pulse_alpha = GLOW_PULSE_ALPHA_MAX
	_glow_tween = create_tween()
	_glow_tween.set_loops(0)  # 0 = infini, arrêté seulement par _stop_glow_pulse()
	_glow_tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_glow_tween.tween_method(_set_glow_pulse_alpha, GLOW_PULSE_ALPHA_MAX, GLOW_PULSE_ALPHA_MIN, GLOW_PULSE_HALF_PERIOD)
	_glow_tween.tween_method(_set_glow_pulse_alpha, GLOW_PULSE_ALPHA_MIN, GLOW_PULSE_ALPHA_MAX, GLOW_PULSE_HALF_PERIOD)

func _stop_glow_pulse() -> void:
	if _glow_tween and _glow_tween.is_valid():
		_glow_tween.kill()
	_glow_tween = null

func _set_glow_pulse_alpha(a: float) -> void:
	_glow_pulse_alpha = a
	queue_redraw()

func _start_transition() -> void:
	_transition_progress = 0.0
	if _tween and _tween.is_valid():
		_tween.kill()
	_tween = create_tween()
	_tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_tween.tween_method(_set_transition_progress, 0.0, 1.0, TRANSITION_DURATION)

func _set_transition_progress(p: float) -> void:
	_transition_progress = p
	queue_redraw()

func _draw() -> void:
	var radii := _platform_radii()
	var center := Vector2(size.x * 0.5, size.y - radii.y - 2.0)
	if enable_rarity_glow and _has_glow:
		_draw_rarity_glow(center, radii)
	_draw_platform(center, radii)
	# La plante s'ancre légèrement au-dessus du centre du plateau : posée
	# dessus plutôt qu'à cheval pile sur son milieu.
	var anchor := center - Vector2(0, radii.y * 0.15)

	if _transition_progress < 1.0:
		if _prev_stage > 0:
			var out_scale: float = lerp(1.0, 0.85, _transition_progress)
			_draw_plant_state(_prev_texture, _prev_kind, _prev_stage, _prev_max_stage, anchor, radii, 1.0 - _transition_progress, out_scale)
		if stage > 0:
			# Léger dépassement (sin) au milieu du fondu : un petit "pop" plutôt
			# qu'une simple croissance linéaire.
			var pop: float = sin(_transition_progress * PI) * 0.06
			var in_scale: float = lerp(0.85, 1.0, _transition_progress) + pop
			_draw_plant_state(_texture, plant_kind, stage, max_stage, anchor, radii, _transition_progress, in_scale)
	elif stage > 0:
		_draw_plant_state(_texture, plant_kind, stage, max_stage, anchor, radii, 1.0, 1.0)

## Dessine un état de plante (sprite ou procédural) mis à l'échelle autour de
## `anchor` (le pied de la plante reste fixe pendant qu'elle grossit/rétrécit),
## avec une opacité donnée pour le fondu.
func _draw_plant_state(tex: Texture2D, kind: CategoryDef.PlantKind, stg: int, mx: int, anchor: Vector2, radii: Vector2, alpha: float, scale: float) -> void:
	draw_set_transform(anchor * (1.0 - scale), 0.0, Vector2(scale, scale))
	if tex:
		_draw_sprite(tex, anchor, radii, alpha)
	else:
		_draw_procedural(kind, stg, mx, anchor, radii, alpha)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

func _platform_radii() -> Vector2:
	var platform_w := size.x * 0.86
	var platform_h := platform_w * 0.32
	return Vector2(platform_w * 0.5, platform_h * 0.5)

## Plateau ovale aplati à deux tons (contour olive + dessus vert tendre),
## façon terrain de combat Pokémon : un socle qui indique clairement où la
## plante "pose", sans dépendre d'un sprite ni d'une texture de sol.
func _draw_platform(center: Vector2, radii: Vector2) -> void:
	_draw_ellipse(center, radii, Palette.PLATFORM_EDGE)
	_draw_ellipse(center - Vector2(0, radii.y * 0.14), radii * 0.82, Palette.PLATFORM_TOP)

## Halo de rareté : anneaux concentriques dessinés en tout premier par _draw()
## (donc entièrement derrière le plateau/la plante/les particules d'engrais),
## réutilisant _draw_ellipse telle quelle — aucune nouvelle primitive.
func _draw_rarity_glow(center: Vector2, radii: Vector2) -> void:
	for i in GLOW_RING_RADIUS_MULTIPLIERS.size():
		var ring_radii := radii * GLOW_RING_RADIUS_MULTIPLIERS[i]
		var alpha := GLOW_RING_BASE_ALPHAS[i] * _glow_pulse_alpha
		_draw_ellipse(center, ring_radii, Color(_glow_color.r, _glow_color.g, _glow_color.b, alpha))

func _draw_ellipse(center: Vector2, radii: Vector2, color: Color, segments: int = 40) -> void:
	var points := PackedVector2Array()
	for i in segments:
		var angle := TAU * i / segments
		points.append(center + Vector2(cos(angle) * radii.x, sin(angle) * radii.y))
	draw_colored_polygon(points, color)

## Sprite carré, ancré en bas-centre sur le plateau : sa base plonge légèrement
## dedans pour paraître posée plutôt que flottante au-dessus.
func _draw_sprite(tex: Texture2D, anchor: Vector2, radii: Vector2, alpha: float) -> void:
	var side: float = min(size.x, size.y - radii.y)
	var pos := Vector2((size.x - side) * 0.5, anchor.y - side + radii.y * 0.3)
	draw_texture_rect(tex, Rect2(pos, Vector2(side, side)), false, Color(1, 1, 1, alpha))

func _draw_procedural(kind: CategoryDef.PlantKind, stg: int, mx: int, anchor: Vector2, radii: Vector2, alpha: float) -> void:
	var w := size.x
	var growth := float(stg) / float(mx)
	var base := anchor + Vector2(0, radii.y * 0.2)
	var top := base - Vector2(0, size.y * 0.5 * growth)

	draw_line(base, top, _with_alpha(STEM_COLOR, alpha), max(w * 0.035, 3.0))

	var head_radius: float = lerp(w * 0.09, w * 0.24, growth)
	var mature := stg >= mx
	var head_color: Color = FINAL_COLORS.get(kind, LEAF_COLOR) if mature else LEAF_COLOR

	# ombre portée douce
	draw_circle(top + Vector2(0, head_radius * 0.2), head_radius, _with_alpha(Color(0.2, 0.16, 0.12), alpha * 0.1))

	if mature and kind == CategoryDef.PlantKind.FLOWER:
		var petal_r := head_radius * 0.6
		for i in 5:
			var angle := TAU * i / 5.0
			draw_circle(top + Vector2(cos(angle), sin(angle)) * head_radius * 0.95, petal_r, _with_alpha(head_color, alpha))
		draw_circle(top, head_radius * 0.55, _with_alpha(head_color.darkened(0.14), alpha))  # cœur
	else:
		draw_circle(top, head_radius, _with_alpha(head_color, alpha))
		# reflet doux
		draw_circle(top - Vector2(head_radius * 0.28, head_radius * 0.28), head_radius * 0.34, _with_alpha(head_color.lightened(0.22), alpha))

func _with_alpha(c: Color, alpha: float) -> Color:
	return Color(c.r, c.g, c.b, c.a * alpha)

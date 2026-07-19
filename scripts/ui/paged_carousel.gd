class_name PagedCarousel
extends ScrollContainer

## Carrousel à pages généralisé. Reprend l'algorithme du carrousel de
## parcelles du Jardin (voir scenes/garden/garden.gd, non modifié — cette
## classe n'y est pas branchée, elle en reprend seulement les techniques
## déjà éprouvées sur device réel : suivi de doigt continu, flick par
## vélocité, seuil de distance de repli, debounce de repli, tween
## d'accroche, pastilles de pagination), généralisé pour un nombre de pages
## dynamique et un widget plus petit que l'écran.
##
## Deux modes, choisis via `peek_ratio` :
## - `peek_ratio == 0.0` (défaut) : chaque page occupe toute la largeur
##   visible, comme le Jardin.
## - `peek_ratio > 0.0` : la largeur de page est une FRACTION de la largeur
##   réelle du conteneur (`size.x * (1 - 2*peek_ratio)`), pas un pixel fixe —
##   l'aperçu ("peek") des voisines qui en résulte, flanquant la page
##   courante via deux spacers internes ajoutés de part et d'autre de
##   PageList, reste donc une proportion constante et visible quelle que
##   soit la largeur réellement disponible (boutons Prev/Next, marges de
##   thème, etc. — tout ça n'est fiable qu'observé sur device réel, jamais
##   en éditeur headless, voir feedback_godot_standalone_scene_viewport_mismatch
##   en mémoire). Un relâchement sans déplacement notable sur l'aperçu
##   visible d'une voisine y saute directement (_maybe_peek_tap_target) —
##   remplace les anciennes vignettes voisines du carrousel d'accessoires,
##   qui semblaient tapables mais ne faisaient rien.
##
## API attendue par l'appelant : add_page()/clear_pages() pour peupler,
## jump_to_page() pour un repositionnement instantané (rafraîchissements
## passifs, sans animation), go_to_previous()/go_to_next() pour des
## boutons (empruntent le même tween d'accroche que le drag), et le signal
## page_changed(index) pour se synchroniser sur la page affichée — émis
## une fois l'accroche stabilisée, jamais en continu pendant le drag.
##
## Le scène-fille attendue est fixe : un enfant direct "PageList"
## (HBoxContainer, separation=0) qui reçoit les pages, et ailleurs dans la
## même scène un nœud "%PageIndicator" (HBoxContainer, unique_name_in_owner)
## — même convention que Garden.tscn.

signal page_changed(index: int)

enum DragSource { NONE, TOUCH, MOUSE }

const SETTLE_DELAY := 0.15
const SNAP_DURATION := 0.2
const SNAP_DISTANCE_RATIO := 0.3
const FLICK_VELOCITY_THRESHOLD := 800.0
const MIN_FLICK_DISTANCE := 24.0
## En-deçà de ce déplacement, un relâchement compte comme un tap plutôt
## qu'un drag manqué — seul un vrai tap peut sauter sur l'aperçu d'une
## voisine (voir _maybe_peek_tap_target) ; un drag qui n'a pas atteint le
## seuil de distance doit revenir à sa page de départ, pas sauter ailleurs.
const TAP_MAX_MOVEMENT := 8.0
const DOT_SIZE := Vector2(9, 9)
const DOT_RADIUS := 5

## 0 = pleine largeur (une page = tout le conteneur, comme le Jardin).
## >0 = fraction de la largeur réelle laissée visible en aperçu de chaque
## côté (ex. 0.15 = 15% de chaque côté, la page courante occupe le 70%
## restant) — à calibrer à l'œil sur device, comme FLICK_VELOCITY_THRESHOLD
## l'a été pour le Jardin.
@export_range(0.0, 0.4, 0.01) var peek_ratio: float = 0.0
@export var emphasis_min_alpha: float = 0.45

@onready var page_list: HBoxContainer = $PageList
@onready var page_indicator: HBoxContainer = %PageIndicator

var _pages: Array[Control] = []
var _lead_spacer: Control
var _trail_spacer: Control
var _current_index: int = -1  # dernière page confirmée (accroche stabilisée) — voir page_changed
var _target_index: int = -1  # dernière page demandée, même si son tween n'a pas fini — voir go_to_previous/go_to_next

var _settle_timer: Timer
var _settle_tween: Tween
var _drag_source: DragSource = DragSource.NONE
var _drag_start_pos: Vector2
var _drag_start_scroll: float
var _drag_start_page_index: int = 0
var _last_drag_scroll: float = 0.0
var _last_drag_time_msec: int = 0
var _drag_velocity: float = 0.0  # px/s, même signe que scroll_horizontal

func _ready() -> void:
	if peek_ratio > 0.0:
		_lead_spacer = Control.new()
		_lead_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		page_list.add_child(_lead_spacer)
		_trail_spacer = Control.new()
		_trail_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		page_list.add_child(_trail_spacer)

	_settle_timer = Timer.new()
	_settle_timer.wait_time = SETTLE_DELAY
	_settle_timer.one_shot = true
	_settle_timer.timeout.connect(_snap_to_nearest_page)
	add_child(_settle_timer)

	resized.connect(_update_layout)
	gui_input.connect(_on_gui_input)
	get_h_scroll_bar().value_changed.connect(_on_scroll_changed)
	_update_layout()
	_rebuild_indicator()

## Fraction de size.x, pas un pixel fixe — voir le commentaire d'en-tête sur
## peek_ratio : la largeur réellement disponible (après les boutons Prev/
## Next, les marges de thème...) ne se prédit pas fiablement en éditeur, donc
## la largeur de page s'exprime toujours relativement à ce que size.x vaut
## VRAIMENT au moment du calcul.
func _page_pitch() -> float:
	if peek_ratio <= 0.0:
		return size.x
	return size.x * (1.0 - 2.0 * peek_ratio)

func _spacer_width() -> float:
	return size.x * peek_ratio

func get_page_count() -> int:
	return _pages.size()

func current_page_index() -> int:
	return _current_index

## Retire toutes les pages (garde les spacers de "peek" s'il y en a) — à
## appeler seulement quand l'ensemble réel de pages a changé, pas à chaque
## rafraîchissement passif d'un appelant (voir composition_popup.gd, qui
## distingue les deux pour ne pas faire sauter le carrousel sur un
## changement sans rapport).
func clear_pages() -> void:
	for page in _pages:
		page.queue_free()
	_pages.clear()
	_current_index = -1
	_target_index = -1

func add_page(page: Control) -> void:
	page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.clip_contents = true
	page_list.add_child(page)
	if _trail_spacer:
		page_list.move_child(page, _trail_spacer.get_index())
	_pages.append(page)
	_update_layout()
	_rebuild_indicator()

## Repositionnement instantané, sans tween — pour les reconstructions dont
## l'appelant ne veut pas d'animation (ex. juste après avoir reconstruit
## les pages depuis zéro, voir _build_accessory_carousel).
func jump_to_page(index: int) -> void:
	_snap_to_page(index, false)

## Basé sur _target_index (la dernière page DEMANDÉE), pas current_page_index()
## (la dernière page CONFIRMÉE, qui ne bouge qu'à la fin du tween) — sinon des
## taps répétés sur le bouton avant la fin de l'accroche (0.2s) redemanderaient
## tous la même page suivante au lieu d'avancer à chaque tap.
func go_to_previous() -> void:
	_snap_to_page(_effective_index() - 1)

func go_to_next() -> void:
	_snap_to_page(_effective_index() + 1)

func _effective_index() -> int:
	return _target_index if _target_index >= 0 else _current_index

func _update_layout() -> void:
	var pitch := _page_pitch()
	for page in _pages:
		page.custom_minimum_size = Vector2(pitch, size.y)
	if _lead_spacer and _trail_spacer:
		var spacer_width := _spacer_width()
		_lead_spacer.custom_minimum_size = Vector2(spacer_width, size.y)
		_trail_spacer.custom_minimum_size = Vector2(spacer_width, size.y)
	_update_emphasis(float(scroll_horizontal))

func _rebuild_indicator() -> void:
	for dot in page_indicator.get_children():
		dot.queue_free()
	for i in _pages.size():
		var dot := Panel.new()
		dot.custom_minimum_size = DOT_SIZE
		dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		page_indicator.add_child(dot)
		_style_dot(dot, i == maxi(_current_index, 0))

## Même dualité tactile/souris que garden.gd, gardée à l'identique : un
## garde d'état (_drag_source) empêche le double comptage quand le tactile
## émule aussi des évènements souris sur un vrai appareil Android — sûr ici
## parce que c'est un suivi de drag avec état, pas un handler de tap
## idempotent OR'd naïvement entre les deux types d'évènement (voir
## composition_popup.gd::_on_ingredient_gui_input pour ce dernier cas, qui
## lui reste volontairement souris-seule).
func _on_gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			_start_drag(DragSource.TOUCH, event.position)
		elif _drag_source == DragSource.TOUCH:
			_end_drag()
	elif event is InputEventScreenDrag:
		if _drag_source == DragSource.TOUCH:
			_apply_drag(event.position)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			if _drag_source == DragSource.NONE:
				_start_drag(DragSource.MOUSE, event.position)
		elif _drag_source == DragSource.MOUSE:
			_end_drag()
	elif event is InputEventMouseMotion:
		if _drag_source == DragSource.MOUSE:
			_apply_drag(event.position)

func _start_drag(source: DragSource, pos: Vector2) -> void:
	_drag_source = source
	_drag_start_pos = pos
	_drag_start_scroll = float(scroll_horizontal)
	_drag_start_page_index = _page_index_for_scroll(_drag_start_scroll)
	_last_drag_scroll = _drag_start_scroll
	_last_drag_time_msec = Time.get_ticks_msec()
	_drag_velocity = 0.0
	if _settle_tween and _settle_tween.is_valid():
		_settle_tween.kill()

func _end_drag() -> void:
	_drag_source = DragSource.NONE
	var moved: float = absf(scroll_horizontal - _drag_start_scroll)
	var target := _resolve_release_target()
	if target == _drag_start_page_index and moved < TAP_MAX_MOVEMENT:
		var peek_target := _maybe_peek_tap_target(_drag_start_pos.x)
		if peek_target != -1:
			target = peek_target
	_snap_to_page(target)
	_settle_timer.start()

func _apply_drag(pos: Vector2) -> void:
	var pitch := _page_pitch()
	var max_scroll: float = maxf(0.0, float(_pages.size() - 1) * pitch)
	var delta_x: float = _drag_start_pos.x - pos.x
	scroll_horizontal = int(clamp(_drag_start_scroll + delta_x, 0.0, max_scroll))
	var now := Time.get_ticks_msec()
	var dt: int = now - _last_drag_time_msec
	if dt > 0:
		_drag_velocity = float(scroll_horizontal - _last_drag_scroll) / dt * 1000.0
	_last_drag_scroll = float(scroll_horizontal)
	_last_drag_time_msec = now

func _page_index_for_scroll(scroll_value: float) -> int:
	var pitch := _page_pitch()
	if pitch <= 0.0 or _pages.is_empty():
		return 0
	return clamp(int(round(scroll_value / pitch)), 0, _pages.size() - 1)

## Un flick rapide (vitesse au relâchement au-delà de
## FLICK_VELOCITY_THRESHOLD, sur au moins MIN_FLICK_DISTANCE) change de
## page dans le sens du mouvement même sur une courte distance ; sinon un
## glissement plus lent mais dépassant SNAP_DISTANCE_RATIO de la largeur
## d'une page fait de même — mesuré depuis la page de départ DE CE GESTE,
## pas une position absolue arrondie, pour rester symétrique en avant/
## arrière.
func _resolve_release_target() -> int:
	if _pages.is_empty():
		return 0
	var moved: float = scroll_horizontal - _drag_start_scroll
	if absf(moved) >= MIN_FLICK_DISTANCE and absf(_drag_velocity) >= FLICK_VELOCITY_THRESHOLD:
		var direction: int = int(sign(_drag_velocity))
		return clamp(_drag_start_page_index + direction, 0, _pages.size() - 1)
	var pitch := _page_pitch()
	if pitch <= 0.0:
		return _drag_start_page_index
	var moved_fraction: float = moved / pitch
	if moved_fraction >= SNAP_DISTANCE_RATIO:
		return clamp(_drag_start_page_index + 1, 0, _pages.size() - 1)
	if moved_fraction <= -SNAP_DISTANCE_RATIO:
		return clamp(_drag_start_page_index - 1, 0, _pages.size() - 1)
	return _drag_start_page_index

## Un relâchement sans déplacement notable (TAP_MAX_MOVEMENT) au-delà du
## rectangle centré de la page courante — c-à-d sur l'aperçu visible d'une
## voisine — y saute directement. Seul cas où peek_ratio > 0.0 change le
## comportement au relâchement par rapport au Jardin.
func _maybe_peek_tap_target(tap_x: float) -> int:
	if peek_ratio <= 0.0 or _pages.size() <= 1:
		return -1
	var spacer := _spacer_width()
	var left_edge := spacer
	var right_edge := size.x - spacer
	if tap_x < left_edge and _drag_start_page_index > 0:
		return _drag_start_page_index - 1
	if tap_x > right_edge and _drag_start_page_index < _pages.size() - 1:
		return _drag_start_page_index + 1
	return -1

func _on_scroll_changed(value: float) -> void:
	_update_emphasis(value)
	_settle_timer.start()  # redémarré à chaque mouvement, y compris ceux du tween lui-même

func _snap_to_nearest_page() -> void:
	_snap_to_page(_page_index_for_scroll(scroll_horizontal))

func _snap_to_page(target_index: int, animate: bool = true) -> void:
	if _pages.is_empty():
		return
	target_index = clamp(target_index, 0, _pages.size() - 1)
	_target_index = target_index
	var target_scroll := int(round(target_index * _page_pitch()))

	if not animate:
		if _settle_tween and _settle_tween.is_valid():
			_settle_tween.kill()
		scroll_horizontal = target_scroll
		_update_emphasis(float(target_scroll))
		_set_current_index(target_index)
		return

	if target_scroll == scroll_horizontal:
		_set_current_index(target_index)
		return
	if _settle_tween and _settle_tween.is_valid():
		_settle_tween.kill()
	_settle_tween = create_tween()
	_settle_tween.tween_property(self, "scroll_horizontal", target_scroll, SNAP_DURATION) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_settle_tween.tween_callback(_set_current_index.bind(target_index))

func _set_current_index(index: int) -> void:
	if index == _current_index:
		return
	_current_index = index
	for i in page_indicator.get_child_count():
		_style_dot(page_indicator.get_child(i), i == index)
	page_changed.emit(index)

## Assombrit en continu les pages qui ne sont pas au centre, pendant le drag
## et pendant le tween d'accroche — remplace le contraste figé net/flou des
## anciennes vignettes voisines (modulate binaire posé une fois pour toutes)
## par quelque chose qui bouge avec le doigt. Alpha seul, pas d'échelle :
## `scale` sur un enfant direct d'un Container se fait réinitialiser à (1,1)
## par une passe de mise en page ultérieure (constaté à l'exécution — la
## valeur tient sur l'instant mais ne survit pas au prochain tri des
## enfants), donc pas fiable ici.
func _update_emphasis(scroll_value: float) -> void:
	var pitch := _page_pitch()
	if pitch <= 0.0:
		return
	var progress := scroll_value / pitch
	for i in _pages.size():
		var distance: float = clamp(absf(float(i) - progress), 0.0, 1.0)
		_pages[i].modulate.a = lerp(1.0, emphasis_min_alpha, distance)
	_update_indicator_for_value(scroll_value)

func _update_indicator_for_value(scroll_value: float) -> void:
	var active_index := _page_index_for_scroll(scroll_value)
	for i in page_indicator.get_child_count():
		_style_dot(page_indicator.get_child(i), i == active_index)

## Pastille ronde (Panel + StyleBoxFlat à coins arrondis — un ColorRect ne
## peut pas être arrondi). Un nouveau stylebox à chaque appel plutôt qu'une
## instance partagée mutée en place, pour ne jamais teinter deux pastilles
## à la fois par erreur.
func _style_dot(dot: Panel, active: bool) -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = Palette.PRIMARY if active else Palette.DOT_INACTIVE
	style.corner_radius_top_left = DOT_RADIUS
	style.corner_radius_top_right = DOT_RADIUS
	style.corner_radius_bottom_left = DOT_RADIUS
	style.corner_radius_bottom_right = DOT_RADIUS
	dot.add_theme_stylebox_override("panel", style)

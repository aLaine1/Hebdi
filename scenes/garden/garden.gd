extends ScrollContainer

## Carrousel horizontal entre les 3 parcelles : en portrait, les afficher
## côte à côte est trop étroit pour être lisible. Chaque page fait la largeur
## de l'écran ; un point en bas indique la parcelle active.
##
## Le glissement est géré à la main (InputEventScreenTouch/ScreenDrag) plutôt
## que de compter sur le drag-to-scroll intégré de ScrollContainer : ce
## dernier passe par les évènements souris et est conditionné à
## DisplayServer.is_touchscreen_available(), qui ne s'est pas déclenché
## correctement sur un export Android réel (testé sur émulateur : le scroll
## restait figé). La souris reste gérée en parallèle pour tester au clavier/
## souris dans l'éditeur ; un garde (_drag_source) évite le double comptage
## quand le tactile émule aussi des évènements souris sur un vrai appareil.
##
## Magnétisme de fin de glissement : on ne peut pas se fier à un évènement
## "fin de drag" unique (l'inertie tactile peut continuer de bouger la valeur
## après le lâcher), donc on attend plutôt que la valeur arrête de bouger
## (debounce) avant de se caler sur la page la plus proche.

enum DragSource { NONE, TOUCH, MOUSE }

const SETTLE_DELAY := 0.15
const SNAP_DURATION := 0.2
const DOT_SIZE := Vector2(9, 9)
const DOT_RADIUS := 5
const DOT_ACTIVE := Palette.PRIMARY
const DOT_INACTIVE := Color(0.83, 0.80, 0.73)  # même taupe que les pastilles de progression (Parcelle)

@onready var page_list: HBoxContainer = $PageList
@onready var page_indicator: HBoxContainer = %PageIndicator

var _settle_timer: Timer
var _settle_tween: Tween
var _drag_source: DragSource = DragSource.NONE
var _drag_start_pos: Vector2
var _drag_start_scroll: float

func _ready() -> void:
	for i in page_list.get_child_count():
		var dot := Panel.new()
		dot.custom_minimum_size = DOT_SIZE
		dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		page_indicator.add_child(dot)
		_style_dot(dot, i == 0)

	_settle_timer = Timer.new()
	_settle_timer.wait_time = SETTLE_DELAY
	_settle_timer.one_shot = true
	_settle_timer.timeout.connect(_snap_to_nearest_page)
	add_child(_settle_timer)

	resized.connect(_update_page_sizes)
	gui_input.connect(_on_gui_input)
	get_h_scroll_bar().value_changed.connect(_on_scroll_changed)
	_update_page_sizes()

func _update_page_sizes() -> void:
	for page in page_list.get_children():
		page.custom_minimum_size = size  # chaque page = toute la zone visible, pour que le CenterContainer interne ait de quoi centrer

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
	if _settle_tween and _settle_tween.is_valid():
		_settle_tween.kill()

func _end_drag() -> void:
	_drag_source = DragSource.NONE
	_settle_timer.start()

func _apply_drag(pos: Vector2) -> void:
	var max_scroll: float = max(0.0, page_list.size.x - size.x)
	var delta_x: float = _drag_start_pos.x - pos.x
	scroll_horizontal = int(clamp(_drag_start_scroll + delta_x, 0.0, max_scroll))

func _on_scroll_changed(value: float) -> void:
	_update_indicator_for_value(value)
	_settle_timer.start()  # redémarré à chaque mouvement, y compris ceux du tween lui-même

func _snap_to_nearest_page() -> void:
	if size.x <= 0:
		return
	var page_count := page_list.get_child_count()
	var target_index: int = clamp(int(round(scroll_horizontal / float(size.x))), 0, page_count - 1)
	var target_scroll := target_index * int(size.x)
	if target_scroll == scroll_horizontal:
		return
	_settle_tween = create_tween()
	_settle_tween.tween_property(self, "scroll_horizontal", target_scroll, SNAP_DURATION) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

func _update_indicator_for_value(value: float) -> void:
	if size.x <= 0:
		return
	var active_index := int(round(value / size.x))
	for i in page_indicator.get_child_count():
		_style_dot(page_indicator.get_child(i), i == active_index)

## Pastille ronde (Panel + StyleBoxFlat à coins arrondis — un ColorRect ne
## peut pas être arrondi). Un nouveau stylebox à chaque appel plutôt qu'une
## instance partagée mutée en place, pour ne jamais teinter deux pastilles à
## la fois par erreur.
func _style_dot(dot: Panel, active: bool) -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = DOT_ACTIVE if active else DOT_INACTIVE
	style.corner_radius_top_left = DOT_RADIUS
	style.corner_radius_top_right = DOT_RADIUS
	style.corner_radius_bottom_left = DOT_RADIUS
	style.corner_radius_bottom_right = DOT_RADIUS
	dot.add_theme_stylebox_override("panel", style)

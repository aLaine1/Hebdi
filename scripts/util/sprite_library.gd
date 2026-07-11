class_name SpriteLibrary
extends RefCounted

## Chargement des sprites de plantes PAR CONVENTION de chemin (pas de scan de
## dossier — fiable sur export Android, cf. ContentDB) :
##   res://assets/sprites/<variety_id>/stage_<n>.png
##
## Retourne null si le sprite n'existe pas → le rendu retombe sur le dessin
## procédural (voir plant_placeholder.gd). Ainsi l'app reste jolie sans aucun
## sprite, et chaque image déposée apparaît automatiquement.
##
## Cahier des charges des images : docs/sprite_spec.md.

## Convention principale : "stage_<n>.png". On tolère aussi "stage<n>.png" (sans
## underscore), variante fréquente à la génération — pour éviter que des images
## bien déposées ne s'affichent pas à cause d'un simple souci de nommage.
const _PATH_FORMATS: Array[String] = [
	"res://assets/sprites/%s/stage_%d.png",
	"res://assets/sprites/%s/stage%d.png",
]

## Cache par clé (y compris les absences, mémorisées comme null) pour éviter de
## refaire des ResourceLoader.exists à chaque redraw.
static var _cache: Dictionary = {}

static func get_stage_texture(variety_id: String, stage: int) -> Texture2D:
	if variety_id.is_empty() or stage < 1:
		return null
	var key := "%s/%d" % [variety_id, stage]
	if _cache.has(key):
		return _cache[key]
	var texture: Texture2D = null
	for fmt in _PATH_FORMATS:
		var path: String = fmt % [variety_id, stage]
		if ResourceLoader.exists(path):
			texture = load(path)
			break
	_cache[key] = texture
	return texture

## Vrai si au moins un sprite existe pour cette variété (stade 1) — utile pour
## décider silhouette réelle vs générique, si besoin plus tard.
static func has_sprites(variety_id: String) -> bool:
	return get_stage_texture(variety_id, 1) != null

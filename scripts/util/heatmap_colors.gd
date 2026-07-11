extends RefCounted

## Pas de class_name : référencé via preload() dans ses deux consommateurs
## pour éviter le cache de classes globales qui traîne à réagir sur un
## script tout juste créé (déjà vu avec PlantPlaceholder).

## Dégradé rouge → orange/jaune → vert selon le taux de complétion
## (doc section 5 : 100% vert, X% dégradé jaune-orange, 0% rouge).

const COLOR_EMPTY := Color(0.91, 0.88, 0.82)  # taupe clair, visible sur le fond crème
const COLOR_RED := Palette.HEAT_RED
const COLOR_ORANGE := Palette.HEAT_ORANGE
const COLOR_GREEN := Palette.HEAT_GREEN

static func for_rate(rate: float) -> Color:
	if rate <= 0.5:
		return COLOR_RED.lerp(COLOR_ORANGE, rate / 0.5)
	return COLOR_ORANGE.lerp(COLOR_GREEN, (rate - 0.5) / 0.5)

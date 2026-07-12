class_name Palette
extends RefCounted

## Palette centrale de l'identité visuelle "doux & cosy / clair & lumineux".
## Source de vérité en CODE (rendu procédural des plantes, styles dynamiques,
## accents par catégorie). Les mêmes valeurs sont recopiées dans le thème global
## assets/theme/hebdi.tres pour les contrôles standard — garder les deux en phase.

# Fonds & surfaces (clairs, chaleureux)
const BG := Color(0.980, 0.960, 0.918)          # crème (fond global de l'app)
const SURFACE := Color(1.0, 0.992, 0.976)        # cartes / panneaux
const SURFACE_ALT := Color(0.949, 0.918, 0.859)  # surfaces secondaires / pastilles vides
const BORDER := Color(0.886, 0.851, 0.788)       # bordures douces

# Texte (brun chaud plutôt que noir pur)
const TEXT := Color(0.278, 0.239, 0.200)
const TEXT_MUTED := Color(0.440, 0.400, 0.340)  # assombri pour rester lisible sur blanc/crème
const ON_ACCENT := Color(1.0, 1.0, 1.0)          # texte sur bouton/accent coloré

# Marque & états
const PRIMARY := Color(0.451, 0.741, 0.471)      # vert feuille (boutons, marque)
const PRIMARY_DARK := Color(0.361, 0.631, 0.380) # état pressé
const PRIMARY_LIGHT := Color(0.549, 0.808, 0.565)# état survolé
const GOLD := Color(0.961, 0.761, 0.278)         # dorure / bonus / succès

# Accents par catégorie
const SPORT := Color(0.400, 0.702, 0.420)       
const ACTIVITY := Color(0.400, 0.702, 0.420)      
const LESSON := Color(0.400, 0.702, 0.420)     

# Plateau de la plante (repli procédural ET sprites) : ovale aplati façon
# terrain de combat plutôt qu'une bande de terre — voir plant_placeholder.gd.
const PLATFORM_EDGE := Color(0.494, 0.612, 0.337)  # contour olive
const PLATFORM_TOP := Color(0.729, 0.827, 0.549)   # dessus vert tendre

# Heatmap (adouci — voir heatmap_colors.gd qui peut les réutiliser)
const HEAT_EMPTY := Color(0.0, 0.0, 0.0, 0.06)
const HEAT_RED := Color(0.898, 0.451, 0.451)
const HEAT_ORANGE := Color(0.980, 0.718, 0.302)
const HEAT_GREEN := Color(0.506, 0.780, 0.518)

## Teinte d'accent d'une catégorie (repli : vert marque).
static func category_accent(category_id: String) -> Color:
	match category_id:
		"sport": return SPORT
		"activity": return ACTIVITY
		"lesson": return LESSON
		_: return PRIMARY

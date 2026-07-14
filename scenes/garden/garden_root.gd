extends Control

## Racine du Jardin : héberge le carrousel de parcelles (voir garden.gd sur
## Carousel) + un bouton réglages discret en haut à droite — accès temporaire
## en attendant la fin du développement (les réglages ne sont plus dans la
## barre de nav, voir main.gd).

signal settings_requested

func _on_settings_button_pressed() -> void:
	settings_requested.emit()

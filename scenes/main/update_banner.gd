extends PanelContainer

## Bannière « nouvelle version disponible » (voir UpdateService) : flotte
## au-dessus de la NavBar, sur les 4 onglets — les deux coins hauts sont déjà
## pris par SettingsButton/QuestTabButton, et AchievementToast glisse depuis
## le haut. Placée dans Main.tscn AVANT les popups pour qu'un popup ouvert
## l'assombrisse comme le reste.
##
## Un clic sur « Mettre à jour » télécharge l'APK puis ouvre l'installeur
## Android (UpdateService.start_update, idempotent). Branché sur `pressed`
## (pas sur un gui_input touch+mouse OR'd) : un seul déclenchement par tap
## sur Android. ✕ masque la bannière jusqu'au prochain lancement.

@onready var message_label: Label = $HBox/Texts/Message
@onready var eyebrow_label: Label = $HBox/Texts/Eyebrow
@onready var update_button: Button = $HBox/UpdateButton

func _ready() -> void:
	UpdateService.state_changed.connect(_on_state_changed)
	UpdateService.download_progress.connect(_on_download_progress)
	_refresh()

func _on_state_changed(_state: int) -> void:
	_refresh()

func _on_download_progress(ratio: float) -> void:
	if UpdateService.state == UpdateService.State.DOWNLOADING:
		update_button.text = "%d %%" % roundi(ratio * 100.0)

func _refresh() -> void:
	visible = UpdateService.should_show_banner()
	if not visible:
		return
	message_label.text = "Hebdi v%s est prête" % UpdateService.latest.get("version", "?")
	match UpdateService.state:
		UpdateService.State.AVAILABLE:
			eyebrow_label.text = "Mise à jour disponible"
			update_button.text = "Mettre à jour"
			update_button.disabled = false
		UpdateService.State.DOWNLOADING:
			eyebrow_label.text = "Téléchargement…"
			update_button.text = "0 %"
			update_button.disabled = true
		UpdateService.State.INSTALLING:
			eyebrow_label.text = "Installation lancée"
			update_button.text = "Installer"
			update_button.disabled = false
		UpdateService.State.FAILED:
			eyebrow_label.text = "Échec du téléchargement"
			update_button.text = "Réessayer"
			update_button.disabled = false

func _on_update_button_pressed() -> void:
	UpdateService.start_update()

func _on_close_button_pressed() -> void:
	UpdateService.dismiss()

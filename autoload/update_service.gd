extends Node

## Vérification et installation des mises à jour (APK sideloadé, pas de Play
## Store — voir android_release_prod.md).
##
## Source : GitHub Releases. Le dépôt vient du réglage projet
## `hebdi/update/github_repo` ("owner/repo", par défaut "aLaine1/Hebdi" ;
## vide = vérification désactivée). L'app lit
## https://api.github.com/repos/<owner>/<repo>/releases/latest et compare
## son `tag_name` (ex. "v1.0.2") à la version installée (AppVersion.current(),
## lue depuis project.godot). La release doit contenir un asset `.apk`.
##
## Silencieux par construction : dépôt non configuré, pas de réseau, réponse
## non-200, JSON illisible, pas d'asset .apk, version égale ou plus ancienne
## -> rien ne s'affiche, aucune erreur visible. Seul un échec de
## téléchargement APRÈS un clic sur « Mettre à jour » est signalé (bouton
## « Réessayer »), puisque c'est une action que l'utilisatrice/l'utilisateur
## vient de demander.
##
## Quand : quelques secondes après le lancement, puis à chaque retour au
## premier plan (Android) si la dernière vérification date de plus de
## CHECK_INTERVAL_SEC.
##
## Installation (Android) : l'APK est téléchargé dans user://updates/ puis
## ouvert via OS.shell_open(chemin absolu) — le GodotIO d'Android le transforme
## en Intent ACTION_VIEW via son FileProvider (type MIME
## application/vnd.android.package-archive), ce qui ouvre l'installeur
## système. Exige la permission REQUEST_INSTALL_PACKAGES (export_presets.cfg) ;
## Android demande une seule fois d'autoriser « sources inconnues » pour Hebdi.
## La mise à jour garde la progression tant que l'APK est signé avec la même
## clé release et a un version/code supérieur.

signal state_changed(state: int)
signal download_progress(ratio: float)

enum State { IDLE, CHECKING, AVAILABLE, DOWNLOADING, INSTALLING, FAILED }

const REPO_SETTING := "hebdi/update/github_repo"
const API_URL := "https://api.github.com/repos/%s/releases/latest"
const UPDATES_DIR := "user://updates"
const STARTUP_DELAY_SEC := 3.0
const CHECK_INTERVAL_SEC := 6 * 3600
const REQUEST_TIMEOUT_SEC := 15.0
## Source de l'APK factice du bouton dev « Simuler une mise à jour » : un
## serveur HTTP local exposé à l'émulateur via `adb reverse tcp:8765 tcp:8765`.
const DEV_APK_URL := "http://127.0.0.1:8765/hebdi.apk"

var state: int = State.IDLE
## Dernière release plus récente trouvée : {version, apk_url, apk_size, page_url, notes}.
var latest: Dictionary = {}
## Fermée via ✕ : ne se réaffiche pas avant le prochain lancement (ou une
## version encore plus récente).
var dismissed: bool = false

var _last_check_msec: int = -CHECK_INTERVAL_SEC * 1000
var _check_request: HTTPRequest
var _download_request: HTTPRequest
var _download_path: String = ""

func _ready() -> void:
	_cleanup_old_downloads()
	get_tree().create_timer(STARTUP_DELAY_SEC).timeout.connect(_startup_check)

func _startup_check() -> void:
	if not _is_test_run():  # jamais de réseau pendant la suite de tests
		check_for_update()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_RESUMED and not _is_test_run():
		if Time.get_ticks_msec() - _last_check_msec >= CHECK_INTERVAL_SEC * 1000:
			check_for_update()

func _is_test_run() -> bool:
	var scene := get_tree().current_scene
	return scene != null and scene.scene_file_path == "res://tests/RunTests.tscn"

static func configured_repo() -> String:
	return str(ProjectSettings.get_setting(REPO_SETTING, "")).strip_edges()

func should_show_banner() -> bool:
	return not dismissed and state in [State.AVAILABLE, State.DOWNLOADING, State.INSTALLING, State.FAILED]

func _set_state(new_state: int) -> void:
	state = new_state
	state_changed.emit(state)

# --- Vérification -----------------------------------------------------------

func check_for_update() -> void:
	var repo := configured_repo()
	if repo.is_empty() or not "/" in repo:
		return  # pas encore de dépôt configuré : silencieux
	if state != State.IDLE:
		return  # déjà en cours, ou une mise à jour est déjà proposée
	_last_check_msec = Time.get_ticks_msec()
	_set_state(State.CHECKING)
	if _check_request == null:
		_check_request = HTTPRequest.new()
		_check_request.timeout = REQUEST_TIMEOUT_SEC
		add_child(_check_request)
		_check_request.request_completed.connect(_on_check_completed)
	var headers := PackedStringArray([
		"Accept: application/vnd.github+json",
		"User-Agent: Hebdi-App",  # exigé par l'API GitHub
	])
	if _check_request.request(API_URL % repo, headers) != OK:
		_set_state(State.IDLE)

func _on_check_completed(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	if result != HTTPRequest.RESULT_SUCCESS or code != 200:
		_set_state(State.IDLE)  # pas de réseau / dépôt sans release / quota : silencieux
		return
	handle_release_payload(body.get_string_from_utf8())

## Point d'entrée testable (et utilisé par la simulation dev) : JSON brut de
## /releases/latest -> état AVAILABLE si la release est plus récente, IDLE sinon.
func handle_release_payload(json_text: String) -> bool:
	var json := JSON.new()  # pas JSON.parse_string : il logue une erreur sur une réponse HTML
	var data: Variant = json.data if json.parse(json_text) == OK else null
	var info := parse_github_release(data)
	if info.is_empty() or not AppVersion.is_newer(info["version"], AppVersion.current()):
		_set_state(State.IDLE)
		return false
	if latest.get("version", "") != info["version"]:
		dismissed = false  # une version encore plus récente se réaffiche
	latest = info
	_set_state(State.AVAILABLE)
	return true

## Extrait {version, apk_url, apk_size, page_url, notes} d'une réponse
## /releases/latest, ou {} si inexploitable (brouillon, pré-version, tag
## illisible, aucun asset .apk).
static func parse_github_release(data: Variant) -> Dictionary:
	if not data is Dictionary:
		return {}
	if data.get("draft", false) or data.get("prerelease", false):
		return {}
	var tag := str(data.get("tag_name", "")).strip_edges()
	if not AppVersion.is_valid(tag):
		return {}
	var version := tag.substr(1) if tag.begins_with("v") or tag.begins_with("V") else tag
	var assets: Variant = data.get("assets", [])
	if not assets is Array:
		return {}
	for asset in assets:
		if not asset is Dictionary:
			continue
		var asset_name := str(asset.get("name", ""))
		var url := str(asset.get("browser_download_url", ""))
		if asset_name.to_lower().ends_with(".apk") and url.begins_with("http"):
			return {
				"version": version,
				"apk_url": url,
				"apk_size": int(asset.get("size", 0)),
				"page_url": str(data.get("html_url", "")),
				"notes": str(data.get("body", "")),
			}
	return {}

# --- Téléchargement + installation --------------------------------------------

## Bouton « Mettre à jour ». Idempotent : ignoré pendant un téléchargement.
func start_update() -> void:
	if latest.is_empty() or state == State.DOWNLOADING:
		return
	if OS.get_name() != "Android":
		# Desktop (éditeur) : pas d'installeur APK, on ouvre simplement la page.
		OS.shell_open(latest["page_url"] if latest["page_url"] != "" else latest["apk_url"])
		return
	_download_path = "%s/hebdi-%s.apk" % [UPDATES_DIR, latest["version"]]
	var expected: int = latest["apk_size"]
	if expected > 0 and FileAccess.file_exists(_download_path) \
			and FileAccess.get_size(_download_path) == expected:
		_launch_installer()  # déjà téléchargé (installeur annulé puis relancé)
		return
	DirAccess.make_dir_recursive_absolute(UPDATES_DIR)
	if _download_request == null:
		_download_request = HTTPRequest.new()
		_download_request.use_threads = true
		add_child(_download_request)
		_download_request.request_completed.connect(_on_download_completed)
	_download_request.download_file = _download_path
	if _download_request.request(latest["apk_url"], PackedStringArray(["User-Agent: Hebdi-App"])) != OK:
		_set_state(State.FAILED)
		return
	_set_state(State.DOWNLOADING)
	download_progress.emit(0.0)

func _process(_delta: float) -> void:
	if state != State.DOWNLOADING or _download_request == null:
		return
	var total := _download_request.get_body_size()
	if total > 0:
		download_progress.emit(clampf(float(_download_request.get_downloaded_bytes()) / total, 0.0, 1.0))

func _on_download_completed(result: int, code: int, _headers: PackedStringArray, _body: PackedByteArray) -> void:
	if result != HTTPRequest.RESULT_SUCCESS or code != 200 or not FileAccess.file_exists(_download_path):
		DirAccess.remove_absolute(_download_path)
		_set_state(State.FAILED)
		return
	download_progress.emit(1.0)
	_launch_installer()

func _launch_installer() -> void:
	var err := OS.shell_open(ProjectSettings.globalize_path(_download_path))
	_set_state(State.INSTALLING if err == OK else State.FAILED)

## Supprime les APK téléchargés pour une version déjà installée (ou plus
## ancienne) : après une mise à jour réussie, l'app redémarre en nouvelle
## version et nettoie son propre installeur.
func _cleanup_old_downloads() -> void:
	var dir := DirAccess.open(UPDATES_DIR)
	if dir == null:
		return
	for file in dir.get_files():
		var version := file.trim_prefix("hebdi-").trim_suffix(".apk")
		if not AppVersion.is_newer(version, AppVersion.current()):
			dir.remove(file)

# --- Outils dev ------------------------------------------------------------------

func dismiss() -> void:
	dismissed = true
	state_changed.emit(state)

## Bouton dev des Réglages : injecte une fausse réponse GitHub (version
## installée + 1 patch, APK servi par DEV_APK_URL) dans le même chemin que la
## vraie vérification, pour tester bannière + téléchargement + installeur sans
## dépôt ni release publiée.
func dev_simulate_update() -> void:
	var parsed := AppVersion.parse(AppVersion.current())
	var nums: Array = parsed.get("nums", [1, 0, 0]).duplicate()
	while nums.size() < 3:
		nums.append(0)
	nums[2] += 1
	var fake_version := "%d.%d.%d" % [nums[0], nums[1], nums[2]]
	if state in [State.DOWNLOADING, State.CHECKING]:
		return
	_set_state(State.IDLE)
	latest = {}
	handle_release_payload(JSON.stringify({
		"tag_name": "v" + fake_version,
		"html_url": "",
		"body": "Mise à jour simulée (mode développeur)",
		"assets": [{"name": "hebdi.apk", "browser_download_url": DEV_APK_URL, "size": 0}],
	}))

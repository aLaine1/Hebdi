extends TestCase

## Tests d'UpdateService (autoload/update_service.gd) sans réseau : lecture
## d'une réponse GitHub /releases/latest, décision « bannière ou silence ».

func _release(tag: String, assets: Array = [], extra: Dictionary = {}) -> Dictionary:
	var data := {"tag_name": tag, "html_url": "https://example.com/r", "body": "notes", "assets": assets}
	data.merge(extra, true)
	return data

func _apk(url: String = "https://example.com/hebdi.apk", size: int = 1234) -> Dictionary:
	return {"name": "hebdi.apk", "browser_download_url": url, "size": size}

func _reset() -> void:
	UpdateService.state = UpdateService.State.IDLE
	UpdateService.latest = {}
	UpdateService.dismissed = false

func test_parse_valid_release() -> void:
	var info := UpdateService.parse_github_release(_release("v1.2.0", [{"name": "notes.txt", "browser_download_url": "https://x/n"}, _apk()]))
	eq(info.get("version"), "1.2.0", "préfixe v retiré")
	eq(info.get("apk_url"), "https://example.com/hebdi.apk", "premier asset .apk retenu")
	eq(info.get("apk_size"), 1234, "taille de l'asset")
	eq(info.get("page_url"), "https://example.com/r", "page de la release")

func test_parse_rejects_unusable() -> void:
	eq(UpdateService.parse_github_release(null), {}, "JSON illisible")
	eq(UpdateService.parse_github_release([]), {}, "pas un objet")
	eq(UpdateService.parse_github_release({"message": "Not Found"}), {}, "dépôt sans release (404)")
	eq(UpdateService.parse_github_release(_release("v1.2.0", [])), {}, "aucun asset")
	eq(UpdateService.parse_github_release(_release("v1.2.0", [{"name": "src.zip", "browser_download_url": "https://x/s.zip"}])), {}, "aucun .apk")
	eq(UpdateService.parse_github_release(_release("nightly", [_apk()])), {}, "tag illisible")
	eq(UpdateService.parse_github_release(_release("v1.2.0", [_apk()], {"draft": true})), {}, "brouillon")
	eq(UpdateService.parse_github_release(_release("v1.2.0", [_apk()], {"prerelease": true})), {}, "pré-version")
	eq(UpdateService.parse_github_release(_release("v1.2.0", [_apk("ftp://x/a.apk")])), {}, "URL non http")

func test_newer_release_shows_banner() -> void:
	_reset()
	var newer := "%s.1" % AppVersion.current()  # ex. 1.0.1 -> 1.0.1.1
	is_true(UpdateService.handle_release_payload(JSON.stringify(_release("v" + newer, [_apk()]))), "version plus récente détectée")
	eq(UpdateService.state, UpdateService.State.AVAILABLE, "état AVAILABLE")
	is_true(UpdateService.should_show_banner(), "bannière affichée")
	UpdateService.dismiss()
	is_true(not UpdateService.should_show_banner(), "✕ masque la bannière")
	_reset()

func test_same_or_older_release_is_silent() -> void:
	_reset()
	is_true(not UpdateService.handle_release_payload(JSON.stringify(_release("v" + AppVersion.current(), [_apk()]))), "même version")
	is_true(not UpdateService.handle_release_payload(JSON.stringify(_release("v0.0.1", [_apk()]))), "version plus ancienne")
	is_true(not UpdateService.handle_release_payload("<html>rate limited</html>"), "réponse non JSON")
	is_true(not UpdateService.handle_release_payload(""), "réponse vide")
	eq(UpdateService.state, UpdateService.State.IDLE, "reste IDLE")
	is_true(not UpdateService.should_show_banner(), "aucune bannière")
	_reset()

func test_unconfigured_repo_is_silent() -> void:
	_reset()
	eq(UpdateService.configured_repo(), "aLaine1/Hebdi", "dépôt par défaut lu depuis project.godot")
	var saved: Variant = ProjectSettings.get_setting(UpdateService.REPO_SETTING)
	for bad in ["", "   ", "pas-de-slash"]:
		ProjectSettings.set_setting(UpdateService.REPO_SETTING, bad)
		UpdateService.check_for_update()
		eq(UpdateService.state, UpdateService.State.IDLE, "dépôt '%s' -> aucune requête lancée" % bad)
	ProjectSettings.set_setting(UpdateService.REPO_SETTING, saved)
	_reset()

func test_dev_simulation_offers_newer_version() -> void:
	_reset()
	UpdateService.dev_simulate_update()
	eq(UpdateService.state, UpdateService.State.AVAILABLE, "bannière simulée")
	is_true(AppVersion.is_newer(UpdateService.latest.get("version", ""), AppVersion.current()), "version simulée > installée")
	eq(UpdateService.latest.get("apk_url"), UpdateService.DEV_APK_URL, "APK de test local")
	_reset()

func test_network_failure_is_silent() -> void:
	_reset()
	UpdateService.state = UpdateService.State.CHECKING
	UpdateService._on_check_completed(HTTPRequest.RESULT_CANT_CONNECT, 0, PackedStringArray(), PackedByteArray())
	eq(UpdateService.state, UpdateService.State.IDLE, "pas de réseau -> IDLE")
	UpdateService.state = UpdateService.State.CHECKING
	UpdateService._on_check_completed(HTTPRequest.RESULT_SUCCESS, 404, PackedStringArray(), "{\"message\":\"Not Found\"}".to_utf8_buffer())
	eq(UpdateService.state, UpdateService.State.IDLE, "404 (dépôt sans release) -> IDLE")
	UpdateService.state = UpdateService.State.CHECKING
	UpdateService._on_check_completed(HTTPRequest.RESULT_SUCCESS, 403, PackedStringArray(), "{\"message\":\"API rate limit exceeded\"}".to_utf8_buffer())
	eq(UpdateService.state, UpdateService.State.IDLE, "quota API dépassé -> IDLE")
	is_true(not UpdateService.should_show_banner(), "aucune bannière")
	_reset()

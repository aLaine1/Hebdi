extends Node

## Runner de test maison, headless :
##   godot --headless res://tests/RunTests.tscn
## Exécute chaque méthode `test_*` de chaque suite, imprime un récap et sort avec
## un code = nombre d'échecs (0 = tout vert), utilisable en CI.

const SUITES: Array = [
	preload("res://tests/iso_week_test.gd"),
	preload("res://tests/app_version_test.gd"),
	preload("res://tests/update_service_test.gd"),
	preload("res://tests/habit_service_test.gd"),
	preload("res://tests/sprite_library_test.gd"),
	preload("res://tests/save_manager_test.gd"),
	preload("res://tests/inventory_service_test.gd"),
	preload("res://tests/market_service_test.gd"),
	preload("res://tests/bouquet_service_test.gd"),
	preload("res://tests/seed_shop_service_test.gd"),
	preload("res://tests/accessory_service_test.gd"),
	preload("res://tests/quest_service_test.gd"),
	preload("res://tests/odd_job_service_test.gd"),
	preload("res://tests/decoration_service_test.gd"),
	preload("res://tests/achievement_service_test.gd"),
	preload("res://tests/tutorial_service_test.gd"),
]

func _ready() -> void:
	# Les tests ne doivent jamais toucher au vrai save.
	SaveManager._persistence_enabled = false

	var total_pass := 0
	var total_fail := 0
	for suite_script in SUITES:
		var suite: TestCase = suite_script.new()
		var suite_name: String = suite_script.resource_path.get_file()
		for m in suite.get_method_list():
			var mname: String = m["name"]
			if not mname.begins_with("test_"):
				continue
			IsoWeek._reset_clock()  # isolation : horloge réelle avant chaque test
			suite._current = "%s::%s" % [suite_name, mname]
			suite.call(mname)
		total_pass += suite.passed
		total_fail += suite.failed
		print("%s : %d/%d" % [suite_name, suite.passed, suite.passed + suite.failed])

	IsoWeek._reset_clock()
	print("=== Tests: %d passés, %d échecs ===" % [total_pass, total_fail])
	get_tree().quit(total_fail)

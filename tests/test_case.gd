class_name TestCase
extends RefCounted

## Base minimale pour les suites de test maison. Chaque suite hérite de cette
## classe et expose des méthodes `test_*` (appelées par tests/run_tests.gd).
## Les assertions incrémentent des compteurs et impriment le premier écart.

var passed: int = 0
var failed: int = 0
var _current: String = ""

func check(condition: bool, message: String) -> void:
	if condition:
		passed += 1
	else:
		failed += 1
		printerr("  FAIL [%s]: %s" % [_current, message])

func eq(actual: Variant, expected: Variant, message: String = "") -> void:
	check(actual == expected, "%s — attendu '%s', obtenu '%s'" % [message, str(expected), str(actual)])

func is_true(condition: bool, message: String = "") -> void:
	check(condition, message)

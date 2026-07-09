class_name IsoWeek
extends RefCounted

## Identifiants de semaine au format ISO 8601 ("2026-W28"), utilisés comme
## clé partout (état de catégorie, historique hebdo, entrées d'herbier).

static func current_week_id() -> String:
	var dt := Time.get_datetime_dict_from_system()
	return week_id_for_date(dt["year"], dt["month"], dt["day"])

static func today_date_string() -> String:
	var dt := Time.get_datetime_dict_from_system()
	return "%04d-%02d-%02d" % [dt["year"], dt["month"], dt["day"]]

## Identifiant de mois calendaire ("2026-07"), pour le cycle des arbres.
static func current_month_id() -> String:
	var dt := Time.get_datetime_dict_from_system()
	return "%04d-%02d" % [dt["year"], dt["month"]]

static func week_id_for_date(year: int, month: int, day: int) -> String:
	var unix := Time.get_unix_time_from_datetime_dict({
		"year": year, "month": month, "day": day, "hour": 12, "minute": 0, "second": 0
	})
	return _week_id_for_unix(unix)

static func _week_id_for_unix(unix: float) -> String:
	var dt := Time.get_datetime_dict_from_unix_time(int(unix))
	var jan1 := Time.get_unix_time_from_datetime_dict({
		"year": dt["year"], "month": 1, "day": 1, "hour": 12, "minute": 0, "second": 0
	})
	var day_of_year := int((unix - jan1) / 86400.0) + 1
	var iso_weekday := _iso_weekday(dt["weekday"])
	var week := int(floor(float(day_of_year - iso_weekday + 10) / 7.0))

	if week < 1:
		# Appartient à la dernière semaine de l'année précédente.
		return _week_id_for_unix(jan1 - 86400.0)

	if week > weeks_in_year(dt["year"]):
		return "%04d-W01" % (dt["year"] + 1)

	return "%04d-W%02d" % [dt["year"], week]

## Nombre de semaines ISO dans une année (52 ou 53).
static func weeks_in_year(iso_year: int) -> int:
	if _iso_weekday_of_jan1(iso_year) == 4 or _iso_weekday_of_dec31(iso_year) == 4:
		return 53
	return 52

static func current_iso_year() -> int:
	return int(current_week_id().split("-W")[0])

static func _iso_weekday(godot_weekday: int) -> int:
	# Godot : Dimanche=0..Samedi=6  ->  ISO : Lundi=1..Dimanche=7
	return 7 if godot_weekday == 0 else godot_weekday

static func _iso_weekday_of_jan1(year: int) -> int:
	var unix := Time.get_unix_time_from_datetime_dict({"year": year, "month": 1, "day": 1, "hour": 12, "minute": 0, "second": 0})
	return _iso_weekday(Time.get_datetime_dict_from_unix_time(int(unix))["weekday"])

static func _iso_weekday_of_dec31(year: int) -> int:
	var unix := Time.get_unix_time_from_datetime_dict({"year": year, "month": 12, "day": 31, "hour": 12, "minute": 0, "second": 0})
	return _iso_weekday(Time.get_datetime_dict_from_unix_time(int(unix))["weekday"])

## Lundi (unix, midi) de la semaine ISO donnée.
static func _monday_of_week(iso_year: int, week: int) -> float:
	var jan4 := Time.get_unix_time_from_datetime_dict({"year": iso_year, "month": 1, "day": 4, "hour": 12, "minute": 0, "second": 0})
	var jan4_iso_weekday := _iso_weekday(Time.get_datetime_dict_from_unix_time(int(jan4))["weekday"])
	var monday_week1 := jan4 - float(jan4_iso_weekday - 1) * 86400.0
	return monday_week1 + float(week - 1) * 7.0 * 86400.0

const MONTH_NAMES_FR := [
	"Janvier", "Février", "Mars", "Avril", "Mai", "Juin",
	"Juillet", "Août", "Septembre", "Octobre", "Novembre", "Décembre",
]

## Étiquette courte et lisible ("Juin - S1" = semaine du premier lundi de
## juin), pour le tableau de suivi plutôt qu'une date en toutes lettres.
static func display_label(week_id: String) -> String:
	var parts := week_id.split("-W")
	var iso_year := int(parts[0])
	var week := int(parts[1])
	var dt := Time.get_datetime_dict_from_unix_time(int(_monday_of_week(iso_year, week)))
	var month: int = dt["month"]

	var first_of_month := Time.get_unix_time_from_datetime_dict({
		"year": dt["year"], "month": month, "day": 1, "hour": 12, "minute": 0, "second": 0
	})
	var first_weekday := _iso_weekday(Time.get_datetime_dict_from_unix_time(int(first_of_month))["weekday"])
	var first_monday_day: int = 1 + ((8 - first_weekday) % 7)
	var week_index := int(round(float(dt["day"] - first_monday_day) / 7.0)) + 1

	return "%s - S%d" % [MONTH_NAMES_FR[month - 1], week_index]

static func next_week_id(week_id: String) -> String:
	var parts := week_id.split("-W")
	var iso_year := int(parts[0])
	var week := int(parts[1])
	var next_monday := _monday_of_week(iso_year, week) + 7.0 * 86400.0
	return _week_id_for_unix(next_monday)

## Identifiants de semaine strictement entre start et end (exclus des deux côtés) —
## sert à combler l'historique quand l'app reste fermée plusieurs semaines.
static func weeks_between_exclusive(start_week_id: String, end_week_id: String) -> Array[String]:
	var result: Array[String] = []
	var cursor := next_week_id(start_week_id)
	var guard := 0
	while cursor != end_week_id and guard < 520:  # ~10 ans de garde-fou anti boucle infinie
		result.append(cursor)
		cursor = next_week_id(cursor)
		guard += 1
	return result

extends TestCase

## Tests de la logique de dates ISO 8601 (scripts/util/iso_week.gd) — la brique la
## plus délicate et la plus critique du jeu. Tout est déterministe (dates figées).

func test_weeks_in_year() -> void:
	# 53 semaines quand le 1er janvier est un jeudi, ou année bissextile démarrant
	# un mercredi.
	eq(IsoWeek.weeks_in_year(2020), 53, "2020 (bissextile, 1er janv mercredi)")
	eq(IsoWeek.weeks_in_year(2021), 52, "2021 (1er janv vendredi)")
	eq(IsoWeek.weeks_in_year(2026), 53, "2026 (1er janv jeudi)")
	eq(IsoWeek.weeks_in_year(2027), 52, "2027 (1er janv vendredi)")

func test_week_id_for_date_year_boundaries() -> void:
	# 2021-01-01 est un vendredi : il appartient à la dernière semaine de 2020.
	eq(IsoWeek.week_id_for_date(2021, 1, 1), "2020-W53", "1er janvier 2021 -> 2020-W53")
	# 2026-01-01 est un jeudi : première semaine de 2026.
	eq(IsoWeek.week_id_for_date(2026, 1, 1), "2026-W01", "1er janvier 2026 -> 2026-W01")
	# 2019-12-30 (lundi) appartient déjà à 2020-W01.
	eq(IsoWeek.week_id_for_date(2019, 12, 30), "2020-W01", "30 déc 2019 -> 2020-W01")

func test_next_week_id() -> void:
	eq(IsoWeek.next_week_id("2026-W01"), "2026-W02", "semaine suivante simple")
	eq(IsoWeek.next_week_id("2020-W53"), "2021-W01", "passage d'année (53 -> W01)")
	eq(IsoWeek.next_week_id("2026-W53"), "2027-W01", "2026 a 53 semaines -> 2027-W01")

func test_weeks_between_exclusive() -> void:
	eq(IsoWeek.weeks_between_exclusive("2026-W01", "2026-W04"), ["2026-W02", "2026-W03"], "3 semaines d'écart -> 2 intermédiaires")
	eq(IsoWeek.weeks_between_exclusive("2026-W01", "2026-W02"), [], "semaines adjacentes -> aucune")
	eq(IsoWeek.weeks_between_exclusive("2026-W52", "2027-W02").size(), 2, "à cheval sur l'année")

func test_current_helpers_with_fixed_clock() -> void:
	IsoWeek._set_fixed_now(2026, 1, 5)  # lundi
	eq(IsoWeek.current_week_id(), "2026-W02", "5 janvier 2026 -> 2026-W02")
	eq(IsoWeek.current_month_id(), "2026-01", "mois courant")
	eq(IsoWeek.today_date_string(), "2026-01-05", "date du jour")
	eq(IsoWeek.current_iso_year(), 2026, "année ISO courante")

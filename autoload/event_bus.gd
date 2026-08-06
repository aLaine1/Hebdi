extends Node

## Bus de signaux global : découple l'UI du moteur de règles (HabitService).

signal habit_completed(category_id: String)
signal plant_stage_changed(category_id: String, stage: int)
signal week_rolled_over(category_id: String, week_state: Dictionary)
signal variety_obtained(herbarium_entry: Dictionary)
signal badge_earned(badge_id: String, new_count: int)
signal tutorial_stage_changed(stage: int)
signal achievement_unlocked(achievement_id: String)
signal harvest_recap_ready(entries: Array)

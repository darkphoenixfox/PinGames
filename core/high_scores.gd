## HighScores autoload: top-10 table per game in user://scores.cfg.
extends Node

const ScoreTable = preload("res://core/util/score_table.gd")
const PATH := "user://scores.cfg"
const SIZE := 10
## D-903: games with a table for each difficulty ("shmup_hard"), and the
## difficulties' names. What such a game had under its own id is kept in the
## file but no longer shown: it mixed every difficulty and starting stage.
const BY_DIFFICULTY := ["shmup", "racer"]   # D-920: Turbo Run's are its cars, and "pursuit"
const DIFFICULTY_NAMES := {"easy": "SS_DIFF_EASY", "normal": "SS_DIFF_NORMAL", "hard": "SS_DIFF_HARD", "pursuit": "RC_PURSUIT"}

var _file := ConfigFile.new()


func _ready() -> void:
	var err := _file.load(PATH)
	if err != OK and err != ERR_FILE_NOT_FOUND:
		push_warning("HighScores: could not read %s (error %d)" % [PATH, err])


## D-903: the table to show for a game: its own, or the last difficulty played's.
func shown_table(game_id: String) -> String:
	return "%s_%s" % [game_id, Config.get_value(game_id, "difficulty", "normal")] if game_id in BY_DIFFICULTY else game_id


## D-903: the name of a table's difficulty, to go with its title ("" for a game with one table).
func table_note(table_id: String) -> String:
	for id in BY_DIFFICULTY:
		if table_id.begins_with(id + "_"):
			return tr(DIFFICULTY_NAMES.get(table_id.trim_prefix(id + "_"), "SS_DIFF_NORMAL"))
	return ""


func get_table(game_id: String) -> Array:
	var t: Variant = _file.get_value("scores", game_id, []) if _file.has_section_key("scores", game_id) else []
	if not (t is Array) or (t as Array).is_empty():
		return ScoreTable.defaults(SIZE)
	return (t as Array).duplicate(true)


func qualifies(game_id: String, score: int) -> bool:
	return ScoreTable.qualifies(get_table(game_id), score, SIZE)


## Returns the 0-based rank, or -1 if not a high score.
func submit(game_id: String, initials: String, score: int) -> int:
	var t := get_table(game_id)
	var rank := ScoreTable.insert(t, initials, score, SIZE)
	if rank >= 0:
		_file.set_value("scores", game_id, t)
		_save()
	return rank


## Resets one game's table, or all of them when game_id is empty.
func reset(game_id: String = "") -> void:
	if game_id.is_empty():
		if _file.has_section("scores"):
			_file.erase_section("scores")
	elif _file.has_section("scores"):
		for key in _file.get_section_keys("scores"):   # D-903: every difficulty's
			if key == game_id or (game_id in BY_DIFFICULTY and key.begins_with(game_id + "_")):
				_file.erase_section_key("scores", key)
	_save()


func _save() -> void:
	var err := _file.save(PATH)
	if err != OK:
		push_error("HighScores: failed to save (error %d)" % err)

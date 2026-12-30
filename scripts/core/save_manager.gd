extends Node
## Persistent progress and statistics (user://save.cfg).

const PATH := "user://save.cfg"

signal unlocked(id: String)

var stats := {
	"wins": 0, "losses": 0, "draws": 0, "played": 0,
	"beaten": [], "highest_difficulty": 0, "best_survival": 0, "solved": [],
	"story": 0, "achievements": [],
}


func _ready() -> void:
	var c := ConfigFile.new()
	if c.load(PATH) != OK:
		return
	for k in stats:
		var v = c.get_value("progress", k, stats[k])
		if typeof(v) == typeof(stats[k]):
			stats[k] = v


func write() -> void:
	var c := ConfigFile.new()
	for k in stats:
		c.set_value("progress", k, stats[k])
	c.save(PATH)


## result: 1 win, 0 draw, -1 loss. difficulty: 1..15.
func record(result: int, opponent: String, difficulty: int) -> void:
	stats.played += 1
	if result > 0:
		stats.wins += 1
		if opponent not in stats.beaten:
			stats.beaten.append(opponent)
		stats.highest_difficulty = maxi(stats.highest_difficulty, difficulty)
	elif result < 0:
		stats.losses += 1
	else:
		stats.draws += 1
	write()


## Marks an achievement as earned and announces it, once.
func unlock(id: String) -> void:
	if id in stats.achievements or Achievements.find(id).is_empty():
		return
	stats.achievements.append(id)
	write()
	unlocked.emit(id)

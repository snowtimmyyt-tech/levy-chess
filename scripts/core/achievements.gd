class_name Achievements
extends RefCounted
## Goals. Some unlock a new board or piece style, listed in BOARDS and PIECES.

const LIST := [
	{"id": "first_win", "name": "First Blood", "text": "Win a game.", "reward": ""},
	{"id": "brilliant", "name": "Brilliance", "text": "Play a Brilliant move.", "reward": ""},
	{"id": "nightmare", "name": "Wide Awake", "text": "Defeat The Nightmare under boss rules.", "reward": "Void board"},
	{"id": "executioner", "name": "Stay of Execution", "text": "Defeat The Executioner under boss rules.", "reward": "Obsidian pieces"},
	{"id": "story", "name": "The Way Out", "text": "Finish the story.", "reward": "Gold board"},
	{"id": "puzzles", "name": "Problem Solver", "text": "Solve every puzzle.", "reward": "Ghost pieces"},
	{"id": "survival", "name": "Still Standing", "text": "Win stage 3 of Survival.", "reward": ""},
	{"id": "flawless", "name": "No Regrets", "text": "Win a game without using Undo.", "reward": ""},
	{"id": "friends", "name": "Across the Table", "text": "Finish a two-player game.", "reward": ""},
	{"id": "voice", "name": "In Your Own Words", "text": "Record or add a voice line.", "reward": ""},
]

## Board theme number / piece style number -> achievement that unlocks it.
const BOARDS := {7: "story", 8: "nightmare"}
const PIECES := {5: "executioner", 6: "puzzles"}


static func find(id: String) -> Dictionary:
	for a in LIST:
		if a.id == id:
			return a
	return {}


static func has(id: String) -> bool:
	return id in Save.stats.achievements

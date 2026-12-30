class_name Story
extends RefCounted
## The story mode chapters. Each is one game against one opponent.

const CHAPTERS := [
	{"opponent": "pudding", "title": "The Open Door", "boss": false, "scene": [
		"The invitation had no name on it. Just a chess square, drawn in red.",
		"The door was already open. On the table, a board. Behind it, something small and pink.",
		"Win, and you may go further in. Nobody said what happens if you lose."]},
	{"opponent": "gambit", "title": "House Rules", "boss": false, "scene": [
		"The next room is lit like a stage. There is applause, but no audience.",
		"A man in a sharp suit is already moving your pieces around.",
		"Watch his hands. The rules here are whatever he can get away with."]},
	{"opponent": "watcher", "title": "Do Not Blink", "boss": false, "scene": [
		"The lamps go out one by one as you walk down the corridor.",
		"At the end, a single eye opens. It has been counting your mistakes since the first room."]},
	{"opponent": "frostbite", "title": "The Cold Room", "boss": false, "scene": [
		"Frost on the walls. Frost on the pieces. Your breath hangs over the board.",
		"Someone has been waiting here a very long time, and is in no hurry at all."]},
	{"opponent": "grandmaster", "title": "The Old Master", "boss": false, "scene": [
		"A library. Ten thousand games written in ledgers, floor to ceiling.",
		"The last page of the newest ledger already has your name on it. The result is blank."]},
	{"opponent": "nightmare", "title": "No Waking", "boss": true, "scene": [
		"You were sure you had left the library. You are lying down. You cannot get up.",
		"The board floats above you, and something behind it is smiling.",
		"There is no taking moves back in a nightmare. Be ready to run."]},
	{"opponent": "executioner", "title": "The Last Square", "boss": true, "scene": [
		"One room left. No door on the far side.",
		"He does not speak until you sit down. He has never needed to stand up.",
		"Finish this, and the house lets you go."]},
]

const ENDING := "The crown rolls off the table and stops at your feet.\n\nThe lamps come back on, all of them at once, and the front door is open again.\n\nYou leave. Behind you, very quietly, someone is setting up the pieces.\n\nTHE END"


## Boss rules apply in boss battles and in the boss chapters.
static func is_boss(cfg: Dictionary) -> bool:
	return cfg.mode == "boss" or (cfg.mode == "story" and CHAPTERS[cfg.chapter].boss)


static func unlocked(chapter: int) -> bool:
	return chapter <= Save.stats.story
